extends RefCounted
## Sprünge: Rampen-Absprung, Flug, Salto-Eingabe, Landung und Überschlag.
## `host` ist der Main-Node (untypisiert: Spielzustand wird dynamisch gelesen).

const Cfg := preload("res://cfg.gd")
const Boost := preload("res://boost.gd")
const Flight := preload("res://flight.gd")
const CREST_VY_MAX := 6.0   # höchste Steiggeschwindigkeit beim Abheben an einer Kuppe
const CREST_LIFT := 1.1   # erst deutlich über der Haftgrenze abheben (keine Mini-Hüpfer)

var host


func _init(h) -> void:
	host = h


func update_ramps(delta: float) -> void:
	if host.ramps.update(delta, host.cur_speed, host.player.position.x, host.flight.airborne):
		host.flight.height = host.ramps.launch_h
		if host.ramps.launch_mega:   # große Schanze: hoch und weit, kurze Zeitlupe beim Abheben
			launch(13.0 + host.cur_speed * 0.12)
			host.mega_jump()
		else:
			launch(6.0 + host.cur_speed * 0.1)   # schneller = weiter und höher


func launch(vy: float) -> void:
	host.flight.launch(vy + road_vy())   # dazu die Steig- oder Fallgeschwindigkeit der Straße: so fliegt man am Hang gleich weit
	host.audio.play_sfx("launch", -5.0)


## Senkrechte Geschwindigkeit der Straße unter dem Auto (m/s, + = Straße steigt).
func road_vy() -> float:
	return host.course.grade_at(0.0) * host.cur_speed


## Kuppe: fällt die Straße schneller weg, als die Schwerkraft das Auto nach unten zieht, hebt es ab.
func check_crest() -> void:
	if host.flight.airborne or host.flight.crashing() or host.ramps.ground_y > 0.01:
		return
	var k: float = host.course.vertical_curvature(host.distance)
	if -k * host.cur_speed * host.cur_speed > host.GRAVITY * CREST_LIFT:
		host.flight.launch(minf(road_vy(), CREST_VY_MAX))   # fliegt mit der Steiggeschwindigkeit der Straße weiter (gedeckelt: Hüpfer, kein Raketenstart)
		host.flight.height = maxf(host.flight.height, 0.05)   # sonst setzt es im selben Bild wieder auf
		host.flight.crest = true
		host.audio.play_sfx("launch", -9.0)


## Salto in der Luft: ↑ = vorwärts, ↓ = rückwärts. Mit Maus/Finger: oberes Viertel
## des Bildschirms = vorwärts, unteres Viertel = rückwärts.
func flip_input() -> float:
	var f := 0.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		f -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		f += 1.0
	if f == 0.0 and host.pointer_down:
		f = host.pointer.flip(host.get_viewport().get_visible_rect())
	return f


func update_air(delta: float) -> void:
	host.flight.tick_crash(delta)
	var extra_rot := 0.0
	var hop := 0.0
	if host.flight.airborne:
		host.flight.height -= road_vy() * delta   # die Straße unter dem Auto steigt oder fällt weiter
		if host.flight.step(delta, host.GRAVITY, host.flight.filter_flip(flip_input()), host.FLIP_RATE):
			if not host.flight.crest:   # Kuppen-Hüpfer zählen nicht als Sprung
				host.award(host.flight.flight_bonus())   # Bonus für die Flugzeit
				host.add_boost(Boost.LANDING)
			host.audio.play_sfx("land", linear_to_db(clampf(host.flight.time, 0.25, 1.0)) - 2.0)
			host.camrig.kick(clampf(host.flight.time * 0.18, 0.05, 0.25))   # je länger der Flug, desto härter die Landung
			land_flip()
		else:
			extra_rot = host.flight.flip_ang
	else:
		host.flight.follow_ground(host.ramps.ground_y)
	if host.flight.crashing():
		extra_rot = host.flight.crash_rotation(host.CRASH_TIME)
		hop = host.flight.crash_hop(host.CRASH_TIME)
	host.player.position.y = host.flight.height + hop
	var pitch: float = atan(host.course.grade_at(0.0)) + host.ramps.pitch
	if host.flight.airborne:
		pitch += clampf(host.flight.vy * 0.03, -0.35, 0.35)   # Nase hoch beim Steigen, runter beim Fallen
	host.player.rotation.x = pitch + extra_rot


func land_flip() -> void:
	var res: Dictionary = host.flight.landing(host.FLIP_TOLERANCE)
	var flips: int = res["flips"]
	if res["clean"]:
		if flips > 0:
			var pts := Flight.salto_points(flips)
			host.award(pts)
			host.add_boost(Boost.SALTO * float(flips))
			host.audio.play_sfx("salto", -3.0)
			if flips > 1:
				host.show_msg("%dFACHER SALTO  +%d" % [flips, pts])
			else:
				host.show_msg("SALTO  +%d" % pts)
	else:
		# schief gelandet: das Auto überschlägt sich
		host.flight.start_crash(host.CRASH_TIME, res["offset"])
		host.audio.play_sfx("crash", 0.0, 0.9)
		if host.power.shield > 0.0:
			host.power.shield = 0.0
			host.show_msg("ÜBERSCHLAG – Schild hat gehalten")
		else:
			host.player_crash(signf(res["offset"]) if res["offset"] != 0.0 else 1.0)
			host.power.invuln = maxf(host.power.invuln, host.invuln_time())
			host.speed = maxf(host.MIN_SPEED, host.speed * 0.4)
			host.show_msg("ÜBERSCHLAG!")
			host.hurt(0.35)   # schief gelandet
