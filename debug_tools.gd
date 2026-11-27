extends RefCounted
## Test-Werkzeuge für den Editor-Lauf (nur Debug-Build): Test-Tasten, Fotomodus und die
## Rundgänge durch Fahrzeuge und Landschaftsobjekte. `host` ist der Main-Node.
##
## Tasten: K Auto sprengen · O Fotomodus · T Landschaft ansehen · I Fahrzeuge ansehen · Y nächstes Objekt ·
## G Goodies aufreihen · H Bombe · U Geist · L kurz vor das Ziel · X Rampe · J auf ein Auto springen ·
## P Autos aufreihen · F4 Darstellung wechseln · Z Unsterblichkeit

const Gfx := preload("res://gfx.gd")

var host   # Main-Node (untypisiert: Zustand und Methoden werden dynamisch genutzt)
static var immortal := false     # (bleibt über Neustarts und F7 bestehen) Unsterblichkeit für Testfahrten (Z): keine Leben verlieren, Zeit läuft nicht ab
var photo_mode := false          # Kamera kreist um das Auto oder das gezeigte Objekt
var show_items: Array = []       # einzelne Objekte zum Anschauen (Fahrzeuge oder Landschaft)
var show_idx := 0
var show_a := 0.0
var photo_a := 0.0


func _init(h) -> void:
	host = h


## Läuft eine Rundgang-Ansicht (Fotomodus oder Objektschau)?
func viewing() -> bool:
	return photo_mode or not show_items.is_empty()


## Verarbeitet eine Test-Taste. Gibt true zurück, wenn die Taste verbraucht wurde.
## Im Release-Build tut sie nichts.
func handle_key(ke: InputEventKey) -> bool:
	if not OS.is_debug_build() or ke == null or not ke.pressed or ke.echo:
		return false
	var running: bool = not host.game_over
	match ke.keycode:
		KEY_K:
			if not running:
				return false
			host.end_game(true)   # Auto sofort explodieren lassen (auch im Unsterblichkeits-Modus)
		KEY_Z:
			immortal = not immortal   # Testfahrt: Leben und Zeit bleiben; Ergebnisse werden dann nicht gespeichert
			host.cheated = host.cheated or immortal
			host.health = host.MAX_HEALTH
			host.show_msg("UNSTERBLICH AN" if immortal else "UNSTERBLICH AUS")
		KEY_O:
			photo_mode = not photo_mode   # Kamera kreist um das Auto
		KEY_T:
			toggle_showcase()   # Bäume, Blumen usw. einzeln anschauen (Y = nächstes Objekt)
		KEY_F4:
			var vp: Viewport = host.get_viewport()   # Darstellung: normal / unshaded / Drahtgitter
			vp.debug_draw = ((vp.debug_draw + 1) % 3) as Viewport.DebugDraw if vp.debug_draw != Viewport.DEBUG_DRAW_WIREFRAME else Viewport.DEBUG_DRAW_DISABLED
			if vp.debug_draw == Viewport.DEBUG_DRAW_LIGHTING:
				vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
		KEY_I:
			toggle_carshow()   # alle Fahrzeugarten und Varianten einzeln umkreisen (Y = nächstes Auto)
		KEY_Y:
			if show_items.is_empty():
				return false
			show_idx = (show_idx + 1) % show_items.size()
		KEY_G:
			if not running:
				return false
			host.goodies.debug_lineup()   # alle Goodie-Arten vor dir aufreihen
		KEY_H:
			if not running:
				return false
			_bomb_demo()   # Bombe auslösen (mit Autos davor)
		KEY_U:
			if not running:
				return false
			host.power.ghost = 15.0   # Geist-Modus
		KEY_F7:
			Gfx.sky3d = not Gfx.sky3d and ResourceLoader.exists(Gfx.SKY3D_PATH)   # Sky3D / eigene Umgebung (lädt die Szene neu)
			host.get_tree().reload_current_scene()
		KEY_PERIOD:
			var s = host.get_node_or_null("Sky3D")   # Sky3D: nächste Tageszeit (Morgen, Tag, Abend, Nacht), nur Himmel
			if s != null:
				var zeiten := [6.6, 14.0, 17.4, 0.5]
				var nah := 0
				for i in zeiten.size():
					if absf(zeiten[i] - s.current_time) < absf(zeiten[nah] - s.current_time):
						nah = i
				var nxt: int = (nah + 1) % zeiten.size()
				s.current_time = zeiten[nxt]
		KEY_COMMA:
			var s2 = host.get_node_or_null("Sky3D")   # Sky3D: Uhrzeit anhalten / weiterlaufen lassen
			if s2 != null:
				if not s2.tod._update_timer.is_stopped():
					s2.pause()
				else:
					s2.resume()
		KEY_L:
			if not running or host.trk.is_empty():
				return false
			_skip_to_finish()
		KEY_X:
			if not running:
				return false
			host.ramps.spawn(host.player.position.x, -60.0)   # Rampe direkt vor dir aufstellen
		KEY_J:
			if not running:
				return false
			host.traffic.debug_stomp()   # von oben auf ein Auto springen
		KEY_P:
			if not running:
				return false
			host.traffic.debug_lineup()   # Autos zum Anschauen vor dich stellen
		_:
			return false
	return true


## Autos aufreihen, Bombe zünden, in Zeitlupe zuschauen.
func _bomb_demo() -> void:
	host.traffic.debug_lineup()
	await host.get_tree().create_timer(0.4).timeout
	host.pickups.bomb()
	Engine.time_scale = 0.15   # Zeitlupe, damit man den Effekt in Ruhe sieht
	await host.get_tree().create_timer(2.5, true, false, true).timeout
	Engine.time_scale = 1.0


## Kurz vor das Ziel springen; alle Checkpoints gelten als erledigt (das Ergebnis wird nicht gespeichert).
func _skip_to_finish() -> void:
	for g in host.gates.list:
		if g["kind"] == "cp" and float(g["s"]) < host.trk_len - 300.0:
			g["done"] = true
	host.cheated = true
	host.cp_done = host.cp_marks.size()
	host.distance = host.trk_len - 300.0
	host.time_left = maxf(host.time_left, 30.0)
	host.power.ghost = 15.0


## Kamera im Fotomodus / bei der Objektschau (wird jeden Frame aufgerufen, tut sonst nichts).
func update_camera(delta: float) -> void:
	if photo_mode:   # Test-Ansicht: langsam um das Spielerauto kreisen
		photo_a += delta * 0.45
		host.power.invuln = 5.0
		host.cam.fov = 55.0
		if not show_items.is_empty():
			var it: Node3D = show_items[show_idx]
			if it.has_meta("dist"):
				for oi in show_items:
					(oi as Node3D).visible = oi == it
				it.position = Vector3(host.course.bend_at(18.0), host.course.rise_at(18.0), -18.0)
				it.rotation = Vector3(atan(host.course.grade_at(18.0)), -atan(host.course.slope_at(18.0)), 0.0)
			var big: bool = bool(it.get_meta("big", false))
			var dist: float = float(it.get_meta("dist", 13.0 if big else 1.5))
			var hgt: float = float(it.get_meta("hgt", 5.0 if big else 0.7))
			show_a += delta * 0.5
			host.cam.position = it.position + Vector3(sin(show_a) * dist, hgt, cos(show_a) * dist)
			host.cam.look_at(it.position + Vector3(0, float(it.get_meta("look", hgt * 0.8 if big else 0.25)), 0))
		else:
			host.cam.position = host.player.position + Vector3(sin(photo_a) * 6.5, 2.6, cos(photo_a) * 6.5)
			host.cam.look_at(host.player.position + Vector3(0, 0.8, 0))

## Rundgang durch alle Fahrzeugarten und Varianten.
func toggle_carshow() -> void:
	if not show_items.is_empty():
		for it in show_items:
			(it as Node).queue_free()
		show_items.clear()
		photo_mode = false
		return
	var list := [[1, 0], [1, 1], [0, 0], [0, 1], [0, 2], [2, 0], [2, 1], [2, 2], [2, 3], [3, 0], [3, 1], [3, 2], [4, 0], [4, 1], [4, 2]]
	var cols := [Color(0.62, 0.63, 0.66), Color(0.95, 0.85, 0.08), Color(0.88, 0.88, 0.90), Color(0.85, 0.30, 0.12), Color(0.55, 0.80, 0.62)]
	for i in list.size():
		var kd: int = list[i][0]
		var st: int = list[i][1]
		var col: Color = cols[kd]
		if kd == 1:
			col = Color(0.62, 0.07, 0.06)
		if kd == 0 and st == 1:
			col = Color(0.96, 0.74, 0.05)
		var car := Gfx.build_car(kd, col, false, st)
		car.position = Vector3(0.0, 0.0, -18.0)
		car.visible = i == 0
		car.set_meta("big", false)
		car.set_meta("dist", 8.0)
		car.set_meta("hgt", 2.6)
		car.set_meta("look", 1.0)
		host.add_child(car)
		show_items.append(car)
	show_idx = 0
	photo_mode = true


func toggle_showcase() -> void:
	if not show_items.is_empty():
		for it in show_items:
			(it as Node).queue_free()
		show_items.clear()
		photo_mode = false
		return
	var kinds := ["pine", "pine", "leaf", "birch", "flower", "fern", "mushroom", "bush", "rock", "sign", "sign"]
	var bigs := [true, true, true, true, false, false, false, false, false, true, true]
	for i in kinds.size():
		var item := Gfx.scenery_item(host.rng, kinds[i])
		item.scale = Vector3.ONE
		item.position = Vector3(-24.0 + 6.0 * float(i), 0.0, -16.0)
		item.set_meta("big", bigs[i])
		host.add_child(item)
		show_items.append(item)
	show_idx = 0
	photo_mode = true
