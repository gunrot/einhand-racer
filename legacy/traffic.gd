extends RefCounted
## Verkehr: Gegnerautos und Jäger (Aufbau, Spawn, Bewegung, Tempo, Jäger-Verhalten, Wegschleudern).
## Die Folgen eines Kontakts für den Spieler (Leben, Punkte, Tempo) bleiben in main.gd:
## stomp(), on_enemy_contact() und hunter_contact(). `host` ist der Main-Node.

const Vehicles := preload("res://gfx/vehicles.gd")
const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")
const Boost := preload("res://boost.gd")
const Rules := preload("res://traffic_rules.gd")
const Difficulty := preload("res://difficulty.gd")


class Enemy:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var speed := 0.0
	var want := 0.0       # Wunschtempo dieses Autos
	var flung := false
	var vx := 0.0
	var spin := 0.0
	var near_done := false   # Beinahe-Treffer schon gewertet
	var hunter := false      # Jäger: kommt von hinten und rammt dich seitlich
	var phase := 0           # 0 = Anfahrt, 1 = Angriff, 2 = vorbei
	var side := 1.0          # auf welcher Seite des Spielers er auftaucht
	var attack_t := 0.0
	var blink_t := 0.0
	var bar_mat: StandardMaterial3D = null
	var bar_mat2: StandardMaterial3D = null
	var lane_x := 9999.0      # Ziel-Spur (x); 9999 = noch nicht gesetzt
	var passing := false      # gerade beim Überholen
	var pass_from := 0.0      # Spur, in die er nach dem Überholen zurückkehrt
	var pass_ref = null       # das überholte Auto (Enemy)
	var pass_cd := 0.0        # Pause bis zum nächsten Überholversuch
	var obstacle := false     # Baustellen-Absperrung: steht still, Treffer kostet nur Tempo
	var oncoming := false     # Gegenverkehr: fährt dir entgegen


var host   # Main-Node (untypisiert: Konstanten und Zustand werden dynamisch gelesen)
var rng: RandomNumberGenerator
var list: Array = []   # alle Gegnerautos (Enemy)
var headless := false     # Simulation: leere Nodes statt 3D-Modelle (schnell)
var overtaking := true   # Autos überholen sich gegenseitig (für Simulationen abschaltbar)


func _init(h) -> void:
	host = h
	rng = h.rng


func update(delta: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		var e: Enemy = list[i]
		var previous_speed := e.speed
		update_speed(e, delta)
		Vehicles.set_braking(e.node, not e.flung and e.speed < previous_speed - 0.01)
		if overtaking and not e.hunter and not e.flung and not e.obstacle and not e.oncoming:
			update_overtake(e, delta)
		e.z += (host.cur_speed - e.speed) * delta
		if e.hunter and not e.flung:
			update_hunter(e, delta)
		if e.flung:
			e.x += e.vx * delta
			e.node.rotation.y += e.spin * delta
			e.node.rotation.z += e.spin * 0.5 * delta
		var d := -e.z
		var ey: float = host.course.rise_at(d)
		if e.flung:
			ey += 0.8
		else:
			ey += host.ramps.height_at(e.x, e.z)
		e.node.position = Vector3(e.x + host.course.bend_at(d), ey, e.z)
		if not e.flung:
			var steer := 0.0 if (e.hunter or e.lane_x > 999.0) else clampf(e.lane_x - e.x, -1.0, 1.0) * 0.2   # Nase zeigt beim Spurwechsel in Fahrtrichtung
			e.node.rotation = Vector3(atan(host.course.grade_at(d)), -atan(host.course.slope_at(d)) - steer + (PI if e.oncoming else 0.0), 0.0)

		if e.z > (45.0 if e.hunter else 14.0) or e.z < host.SPAWN_Z - 40.0 or absf(e.x) > host.ROAD_HALF + 14.0:
			e.node.queue_free()
			list.remove_at(i)
			continue

		if not e.flung and host.flight.height < 1.3:   # in der Luft fliegt man über Gegner hinweg
			var dx: float = e.x - host.player.position.x
			var dz: float = e.z - host.player.position.z
			var pen_x: float = host.CAR_W - absf(dx)
			var pen_z: float = host.CAR_L - absf(dz)
			if pen_x > 0.0 and pen_z > 0.0:
				e.near_done = true
				if host.flight.airborne and host.flight.height > 0.25:
					host.collisions.stomp(e, dx)   # von oben gelandet: Bonuspunkte statt Schaden
				elif e.obstacle:
					host.collisions.hit_obstacle(e, dx)
				elif e.hunter and e.phase < 2:
					host.collisions.hunter_contact(e, dx)
				else:
					# Seitlicher Kontakt (pen_x < pen_z) = wegschubsen, sonst Auffahren
					host.collisions.on_enemy_contact(e, dx, pen_x < pen_z)
			elif not e.near_done and absf(dz) < (4.5 if e.oncoming else 2.4) and absf(dx) < host.CAR_W + 1.0 and not host.flight.airborne:
				# Beinahe-Treffer: dicht vorbeigefahren, ohne zu berühren
				e.near_done = true
				if e.oncoming:
					host.award(40, "GEGENVERKEHR KNAPP!")
					host.add_boost(Boost.NEAR_MISS * 1.6)
				else:
					host.award(15, "KNAPP!")
					host.add_boost(Boost.NEAR_MISS)
				host.audio.play_sfx("bump", -16.0, 1.9)


## Tempo eines Gegners: Wunschtempo, am Hang angepasst, hinter einem langsameren
## Vordermann in derselben Spur wird abgebremst (kein Durchfahren).
func update_speed(e: Enemy, delta: float) -> void:
	if e.flung:
		return
	if e.obstacle:
		e.speed = 0.0
		return
	if e.oncoming:
		e.speed = -e.want
		return
	if e.hunter:
		var rel := 12.0
		if e.phase < 2:
			rel = 17.0 if e.z > host.player.position.z + 9.0 else 3.0
		e.speed = host.cur_speed + rel
		return
	var target: float = e.want - host.course.grade_at(-e.z) * 40.0   # bergauf langsamer, bergab schneller
	var floor_speed := 8.0
	# rote Ampel (Stadt): vor der Haltelinie anhalten
	var tl = host.get("lights")
	if tl != null:
		var line: float = tl.stop_line()
		if line < INF:
			var to_line: float = line - (host.distance - e.z) - host.CAR_L * 0.5
			if to_line > -1.0 and to_line < 55.0:
				target = minf(target, maxf(to_line, 0.0) * 0.7)
				floor_speed = 0.0
	for o in list:
		var other: Enemy = o
		if other == e or other.flung or other.obstacle or other.oncoming or (absf(other.x - e.x) > 2.5 and absf(other.lane_x - e.x) > 2.5):   # auch Autos, die gerade in meine Spur wechseln
			continue
		if other.z < e.z:   # liegt weiter vorn
			var gap: float = e.z - other.z - host.CAR_L
			if gap < 16.0:
				target = minf(target, other.speed * (0.8 if gap < 6.0 else 1.0))
				if other.speed < 2.0:   # Stau vor der Ampel: dahinter anhalten statt auffahren
					target = minf(target, maxf(gap - 2.0, 0.0) * 0.7)
					floor_speed = 0.0
	target = maxf(target, floor_speed)
	var rate := 14.0 if target > e.speed else 30.0
	e.speed = move_toward(e.speed, target, rate * delta)


## Ist die Spur `lane` für Auto `e` frei? Der nötige Abstand wächst mit der Annäherungsgeschwindigkeit:
## ein schnelles Auto von hinten braucht mehr Platz als ein stehendes. Der Spieler zählt als Auto.
func lane_clear(e: Enemy, lane: float) -> bool:
	var others: Array = []   # [x, Ziel-x, z, Tempo]
	for o in list:
		var oe: Enemy = o
		if oe != e and not oe.flung:
			others.append([oe.x, oe.lane_x if oe.lane_x < 999.0 else oe.x, oe.z, oe.speed])
	others.append([host.player.position.x, host.player.position.x, host.player.position.z, host.cur_speed])
	for o in others:
		if absf(float(o[0]) - lane) > 2.8 and absf(float(o[1]) - lane) > 2.8:
			continue
		var dz: float = float(o[2]) - e.z   # > 0: der andere ist hinter e
		if dz >= 0.0:
			var closing: float = maxf(float(o[3]) - e.speed, 0.0)
			if dz < host.CAR_L + 3.0 + closing * 1.8:
				return false
		else:
			var closing: float = maxf(e.want - float(o[3]), 0.0)
			if -dz < host.CAR_L + 3.0 + closing * 1.5:
				return false
	return true


## Überholen: ein schnelleres Auto hinter einem langsamen wechselt in eine freie Nachbarspur, fährt
## vorbei und kehrt zurück, sobald hinter ihm genug Platz ist. Der Spieler gilt dabei als Hindernis.
func update_overtake(e: Enemy, delta: float) -> void:
	if e.lane_x > 999.0:
		e.lane_x = e.x
	e.pass_cd = maxf(e.pass_cd - delta, 0.0)
	e.x = move_toward(e.x, e.lane_x, 4.0 * delta)
	if e.passing:
		var ref = e.pass_ref
		var gone: bool = ref == null or ref.flung or not list.has(ref)
		var ahead: bool = not gone and e.z < ref.z - host.CAR_L - 3.0
		if (gone or ahead) and lane_clear(e, e.pass_from):
			e.lane_x = e.pass_from
			e.passing = false
			e.pass_ref = null
			e.pass_cd = Rules.pass_pause(Cfg.i("traffic_level"))
		return
	if e.pass_cd > 0.0 or absf(e.x - e.lane_x) > 0.3:
		return
	var blocker = null
	var best := 1e9
	for o in list:
		var oe: Enemy = o
		if oe == e or oe.flung or oe.hunter or absf(oe.x - e.x) > 2.5 or oe.z >= e.z:
			continue
		var gap: float = e.z - oe.z - host.CAR_L
		if gap < best:
			best = gap
			blocker = oe
	if blocker == null or not Rules.wants_overtake(best, e.want, blocker.speed):
		return
	for lx in Rules.neighbour_lanes(host.LANES, e.lane_x, rng.randi() % 2):
		if host.events.lane_blocked(lx):
			continue
		if lane_clear(e, lx):
			e.pass_from = e.lane_x
			e.lane_x = lx
			e.passing = true
			e.pass_ref = blocker
			return
	e.pass_cd = 0.8   # keine freie Spur: später noch einmal prüfen


## Jäger: taucht von hinten auf, fährt neben dich und steuert dann seitlich in dich hinein.
## Lenkst du im richtigen Moment selbst in ihn hinein, schießt du ihn ab.
func update_hunter(e: Enemy, delta: float) -> void:
	e.blink_t += delta
	if e.bar_mat != null:
		var red := int(e.blink_t * 2.5) % 2 == 0
		var on1: Color = e.bar_mat.get_meta("on", Color("f9b357"))
		var on2: Color = e.bar_mat2.get_meta("on", Color("f9b357"))
		var off1: Color = e.bar_mat.get_meta("off", Color("283b44"))
		var off2: Color = e.bar_mat2.get_meta("off", Color("283b44"))
		var c := on1 if red else off1
		var c2 := off2 if red else on2
		e.bar_mat.albedo_color = c
		e.bar_mat.emission = c
		e.bar_mat2.albedo_color = c2
		e.bar_mat2.emission = c2
	var lim: float = host.ROAD_HALF - 1.3
	if e.phase == 0:
		var target := clampf(host.player.position.x + e.side * 3.0, -lim, lim)
		e.x = move_toward(e.x, target, 8.0 * delta)
		if absf(e.z - host.player.position.z) < 6.5:
			e.phase = 1
			e.attack_t = 0.0
	elif e.phase == 1:
		e.attack_t += delta
		var dir := signf(host.player.position.x - e.x)
		e.x = clampf(e.x + dir * 11.0 * delta, -lim, lim)
		if e.z < host.player.position.z - 8.0 or e.attack_t > 1.6:
			e.phase = 2


func fling(e: Enemy, dir: float) -> void:
	e.flung = true
	e.vx = dir * rng.randf_range(14.0, 20.0)
	e.spin = dir * rng.randf_range(4.0, 8.0)


func spawn_hunter() -> void:
	var e := Enemy.new()
	e.hunter = true
	e.side = -1.0 if rng.randf() < 0.5 else 1.0
	var lim: float = host.ROAD_HALF - 1.3
	if absf(host.player.position.x + e.side * 3.0) > lim:
		e.side = -e.side
	e.x = clampf(host.player.position.x + e.side * 3.0, -lim, lim)
	e.z = host.player.position.z + 26.0
	e.speed = host.cur_speed + 17.0
	e.want = e.speed
	e.node = Gfx.build_car(1, Color("344650"), true)
	Vehicles.decorate_hunter(e.node)
	if e.node.has_meta("siren_mats"):   # Polizeimodell: dessen eigenes Blaulicht blinkt rot/blau
		var sm: Array = e.node.get_meta("siren_mats")
		e.bar_mat = sm[0]
		e.bar_mat2 = sm[1]
		e.bar_mat.emission_enabled = true
		e.bar_mat2.emission_enabled = true
	else:   # Warnlicht auf dem Dach (selbstgebaute Autos)
		var bar: MeshInstance3D = host.make_box(Vector3(0.26, 0.07, 0.14), Color("f9b357"), Vector3(-0.17, 1.26, 0.35), true)
		var bar2: MeshInstance3D = host.make_box(Vector3(0.26, 0.07, 0.14), Color("f9b357"), Vector3(0.17, 1.26, 0.35), true)
		e.bar_mat = bar.material_override as StandardMaterial3D
		e.bar_mat2 = bar2.material_override as StandardMaterial3D
		e.node.add_child(bar)
		e.node.add_child(bar2)
	e.node.position = Vector3(e.x, 0.0, e.z)
	host.add_child(e.node)
	list.append(e)
	host.show_banner("ACHTUNG: JÄGER VON %s HINTEN!" % ("LINKS" if e.side < 0.0 else "RECHTS"))
	host.audio.play_sfx("siren", Cfg.f("siren_db"))


func spawn_enemy() -> void:
	var count := 0
	for o in list:
		var oc: Enemy = o
		if not oc.hunter and not oc.flung:
			count += 1
	var jam: bool = host.events.jam_ahead()
	if count >= Rules.max_cars(Cfg.i("traffic_level")) + int(Difficulty.f("cars")) + (6 if jam else 0):
		return
	var lane: int = rng.randi() % host.LANES.size()
	var x: float = host.LANES[lane]
	if host.events.lane_blocked(x):   # Gegenverkehr-Spur: dort kommt niemand in deiner Richtung
		x = host.LANES[(lane + 1 + rng.randi() % 2) % host.LANES.size()]
	for o in list:
		var other: Enemy = o
		if not other.flung and absf(other.z - host.SPAWN_Z) < Rules.spawn_spacing(Cfg.i("traffic_level")) and absf(other.x - x) < 2.5:
			return
	var e := Enemy.new()
	e.x = x
	e.lane_x = x
	e.z = host.SPAWN_Z
	e.want = host.BASE_SPEED * rng.randf_range(0.3, 0.85)   # jedes Auto fährt anders schnell
	e.speed = e.want
	var kr := rng.randf()
	var kind := 0 if kr < 0.26 else (1 if kr < 0.44 else (2 if kr < 0.56 else (3 if kr < 0.80 else 4)))
	# Jede Fahrzeugart hat eigene Farben, Zubehör-Varianten und ein eigenes Tempo
	var pal: Array = host.enemy_colors
	var style := 0
	match kind:
		0:
			pal = [Color(0.06, 0.06, 0.07), Color(0.62, 0.63, 0.66), Color(0.08, 0.12, 0.25), Color(0.35, 0.07, 0.09), Color(0.25, 0.26, 0.28)]
			var sr := rng.randf()
			style = 1 if sr < 0.22 else (2 if sr < 0.45 else 0)
			if style == 1:
				pal = [Color(0.96, 0.74, 0.05)]   # Taxi
		1:
			pal = [Color(0.95, 0.85, 0.08), Color(0.10, 0.45, 0.85), Color(0.35, 0.75, 0.12), Color(0.85, 0.85, 0.86), Color(0.45, 0.10, 0.55)]
			style = 1 if rng.randf() < 0.55 else 0
			e.want = host.BASE_SPEED * rng.randf_range(0.6, 0.95)   # Sportwagen fahren schneller
		2:
			pal = [Color(0.88, 0.88, 0.90), Color(0.92, 0.90, 0.80), Color(0.25, 0.45, 0.70), Color(0.20, 0.50, 0.30)]
			style = rng.randi() % 4   # 0 schlicht, 1 Dachträger, 2 Lieferwagen, 3 Pannenhelfer
			e.want = host.BASE_SPEED * rng.randf_range(0.25, 0.55)   # Transporter sind träge
		3:
			pal = [Color(0.85, 0.30, 0.12), Color(0.15, 0.55, 0.60), Color(0.85, 0.85, 0.86), Color(0.30, 0.32, 0.55), Color(0.60, 0.52, 0.38)]
			style = rng.randi() % 3   # 0 schlicht, 1 Dachbox, 2 Surfbrett
		4:
			pal = [Color(0.55, 0.80, 0.62), Color(0.92, 0.62, 0.72), Color(0.55, 0.75, 0.92), Color(0.95, 0.88, 0.45)]
			style = rng.randi() % 3   # 0 schlicht, 1 Koffer, 2 Wimpel
	if jam:   # Stau: alle kriechen
		e.want = host.BASE_SPEED * rng.randf_range(0.12, 0.28)
	e.speed = e.want
	e.node = Node3D.new() if headless else Gfx.build_car(kind, pal[rng.randi() % pal.size()], false, style)
	e.node.position = Vector3(x, 0.0, host.SPAWN_Z)
	host.add_child(e.node)
	list.append(e)


## Gegenverkehr: ein Auto in Spur x kommt dir entgegen.
func spawn_oncoming(x: float) -> void:
	for o in list:
		var other: Enemy = o
		if not other.flung and absf(other.z - host.SPAWN_Z) < 22.0 and absf(other.x - x) < 2.5:
			return
	var e := Enemy.new()
	e.x = x
	e.lane_x = x
	e.z = host.SPAWN_Z
	e.oncoming = true
	e.want = host.BASE_SPEED * rng.randf_range(0.45, 0.75)
	e.speed = -e.want
	var kind := rng.randi() % 5
	var pal: Array = host.enemy_colors
	e.node = Node3D.new() if headless else Gfx.build_car(kind, pal[rng.randi() % pal.size()], false, 0)
	e.node.position = Vector3(x, 0.0, e.z)
	e.node.rotation.y = PI
	host.add_child(e.node)
	list.append(e)


## Baustelle: eine Absperrung (node) in Spur x, steht still auf der Straße.
func spawn_obstacle(x: float, z: float, node: Node3D) -> void:
	var e := Enemy.new()
	e.x = x
	e.lane_x = x
	e.z = z
	e.obstacle = true
	e.node = node
	e.node.position = Vector3(x, 0.0, z)
	host.add_child(e.node)
	list.append(e)


## Test-Taste: ein Auto knapp vor dir, du springst darauf.
func debug_stomp() -> void:
	var e := Enemy.new()
	e.x = host.player.position.x
	e.z = -3.0
	e.want = host.cur_speed
	e.speed = host.cur_speed
	e.near_done = true
	e.node = Gfx.build_car(0, Color(0.2, 0.45, 0.55))
	e.node.position = Vector3(e.x, 0.0, e.z)
	host.add_child(e.node)
	list.append(e)
	host.jumps.launch(2.0)
	host.flight.height = 2.2


## Test-Taste P: alle Fahrzeugarten mit ihren Varianten (je Reihe 3 Autos).
func debug_lineup() -> void:
	var cols := [Color(0.62, 0.63, 0.66), Color(0.95, 0.85, 0.08), Color(0.88, 0.88, 0.90), Color(0.85, 0.30, 0.12), Color(0.55, 0.80, 0.62)]
	var kinds := []
	for k in 5:
		kinds.append([k, 0])
	kinds.append([0, 1])
	kinds.append([0, 2])
	kinds.append([1, 1])
	kinds.append([2, 1])
	kinds.append([2, 2])
	kinds.append([2, 3])
	kinds.append([3, 1])
	kinds.append([3, 2])
	kinds.append([4, 1])
	kinds.append([4, 2])
	for i in kinds.size():
		var e := Enemy.new()
		e.x = host.LANES[i % 3]
		e.z = -13.0 - 8.0 * float(i / 3)
		e.want = host.cur_speed
		e.speed = host.cur_speed
		e.near_done = true
		var kd: int = kinds[i][0]
		var col: Color = cols[kd]
		if kd == 0 and kinds[i][1] == 1:
			col = Color(0.96, 0.74, 0.05)
		e.node = Gfx.build_car(kd, col, false, kinds[i][1])
		e.node.position = Vector3(e.x, 0.0, e.z)
		host.add_child(e.node)
		list.append(e)
