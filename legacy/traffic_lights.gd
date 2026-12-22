extends RefCounted
## Ampeln an den Kreuzungen der Stadt (alle CITY_X_PERIOD m eine Querstraße, siehe world.gd).
## - Für jede Kreuzung steht fest (zufällig, aber reproduzierbar), ob sie für dich rot wird.
## - Phasen: Grün, kurz vor der Kreuzung Gelb, dann Rot, bis du durch bist.
## - Bei Rot fährt Querverkehr über die Kreuzung; ein Zusammenstoß ist ein Unfall.
## - Wer unfallfrei bei Rot durchfährt, bekommt Punkte und Boost.
## - Autos in deiner Richtung halten vor der roten Ampel an (traffic.gd fragt stop_line()).
## Gezeichnet wird nur die jeweils nächste Kreuzung: die nächste liegt außer Sichtweite.

const Gfx := preload("res://gfx.gd")
const City := preload("res://gfx/city.gd")
const Boost := preload("res://boost.gd")
const Difficulty := preload("res://difficulty.gd")

enum { GREEN, YELLOW, RED }

const YELLOW_AT := 175.0     # so weit vor der Kreuzung springt eine "rote" Kreuzung auf Gelb
const RED_AT := 125.0        # ... und auf Rot
const PASSED := 18.0         # so weit hinter der Kreuzung gilt sie als überquert
const STOP_BACK := 9.0       # Haltelinie vor der Kreuzungsmitte
const RED_POINTS := 200
const CROSS_SPEED := 15.0    # Querverkehr (m/s)
const CROSS_REACH := 75.0    # Querverkehr erscheint/verschwindet so weit seitlich

var host
var active := false
var state := GREEN
var cross_s := INF           # Lage der nächsten Kreuzung (Strecke)
var cross_k := -1            # ihre Nummer
var red_plan := false        # wird diese Kreuzung für dich rot?
var crashed_here := false
var bonus_done := false
var cars: Array = []         # Querverkehr: [node, x (seitlich), Richtung, Spur-z, getroffen, vx, spin]
var _spawn_t := 0.0
var _rng := RandomNumberGenerator.new()


func _init(h) -> void:
	host = h
	active = Gfx.biome == 3
	_rng.seed = 4711


## Ist die Kreuzung Nummer k für dich rot? (fest je Kreuzung, mit der Schwierigkeit häufiger)
static func plan_red(k: int, chance: float = 0.55) -> bool:
	var h := fposmod(sin(float(k) * 12.9898 + 4.1) * 43758.5453, 1.0)
	return k > 0 and h < chance


## Phase für eine Kreuzung im Abstand dx vor dir.
static func phase_for(dx: float, red: bool) -> int:
	if not red or dx > YELLOW_AT:
		return GREEN
	if dx > RED_AT:
		return YELLOW
	return RED


func update(delta: float) -> void:
	if not active:
		return
	var world = host.world
	var dist: float = host.distance
	var k := maxi(0, int(ceil((dist - PASSED - world.CITY_X_OFF) / world.CITY_X_PERIOD)))
	if k != cross_k:
		cross_k = k
		cross_s = world.CITY_X_OFF + float(k) * world.CITY_X_PERIOD
		red_plan = plan_red(k, clampf(0.45 + 0.1 * float(Difficulty.level), 0.3, 0.7))
		crashed_here = false
		bonus_done = false
	var dx := cross_s - dist
	var prev := state
	state = phase_for(dx, red_plan)
	if state != prev or Engine.get_process_frames() % 30 == 0:
		City.set_light_state(state)
	if state == RED and prev == YELLOW and not host.game_over:
		host.show_banner("ROTE AMPEL – QUERVERKEHR!")
	# Bonus: bei Rot über die Kreuzung, ohne Unfall
	if not bonus_done and dx <= 0.0 and dx > -PASSED:
		bonus_done = true
		if state == RED and not crashed_here and not host.game_over:
			host.award(RED_POINTS, "ROT GEFAHREN!")
			host.add_boost(Boost.TAKEDOWN)
	_update_cross_traffic(delta, dx)


## Haltelinie für Autos in deiner Richtung: Strecke s, vor der sie anhalten müssen (INF = freie Fahrt).
func stop_line() -> float:
	if not active or state == GREEN:
		return INF
	return cross_s - STOP_BACK


# ---------------------------------------------------------------- Querverkehr
func _update_cross_traffic(delta: float, dx: float) -> void:
	var flowing := state == RED and dx > -PASSED and dx < 260.0
	if flowing:
		_spawn_t -= delta
		if _spawn_t <= 0.0 and cars.size() < 6:
			_spawn_t = _rng.randf_range(0.9, 1.6)
			_spawn_cross_car()
	for i in range(cars.size() - 1, -1, -1):
		var c: Array = cars[i]
		var node: Node3D = c[0]
		if c[4]:   # getroffen: rutscht weg und dreht sich
			c[1] = float(c[1]) + float(c[5]) * delta
			node.rotation.y += float(c[6]) * delta
		else:
			c[1] = float(c[1]) + float(c[2]) * CROSS_SPEED * delta
		var d := dx + float(c[3])
		node.position = Vector3(float(c[1]) + host.course.bend_at(d), host.course.rise_at(d), -d)
		if not c[4]:
			_check_hit(c, d)
		if absf(float(c[1])) > CROSS_REACH + 5.0 or dx < -60.0:
			node.queue_free()
			cars.remove_at(i)


func _spawn_cross_car() -> void:
	var dir := 1.0 if _rng.randf() < 0.5 else -1.0
	var kinds := [0, 0, 1, 3, 3, 4, 2]
	var pal := [Color("2f5f9e"), Color("d8d8d0"), Color("e0b020"), Color("2a7a4a"), Color("1c1c1e"), Color("8a1c1c"), Color("c86a1e")]
	var node: Node3D = Gfx.build_car(int(kinds[_rng.randi() % kinds.size()]), pal[_rng.randi() % pal.size()], false, 0)
	node.rotation.y = -PI * 0.5 * dir   # Nase zeigt in Fahrtrichtung (±x)
	host.add_child(node)
	# Rechtsverkehr: wer nach +x fährt, nutzt die dir zugewandte Spur
	var lane_z := -2.6 if dir > 0.0 else 2.6
	cars.append([node, -dir * CROSS_REACH, dir, lane_z, false, 0.0, 0.0])


func _check_hit(c: Array, d: float) -> void:
	if host.game_over or host.flight.height > 1.0:
		return
	var px: float = host.player.position.x
	var cx: float = c[1]
	var half_l: float = host.CAR_L * 0.5
	var half_w: float = host.CAR_W * 0.5
	if absf(cx - px) > half_l + half_w or absf(d) > half_l + half_w:
		return
	c[4] = true
	c[5] = float(c[2]) * CROSS_SPEED * 0.4 + signf(cx - px) * 6.0
	c[6] = _rng.randf_range(-5.0, 5.0)
	var side := signf(cx - px)
	if host.power.shield > 0.0:
		host.power.shield = 0.0
		host.award(10, "SCHILD HÄLT")
		host.audio.play_sfx("bump", 0.0, 0.8)
		return
	if host.power.invuln > 0.0:
		return
	crashed_here = true
	host.collisions._crash(-side, "QUERVERKEHR!", host.collisions.DMG_CRASH)


func clear() -> void:
	for c in cars:
		(c[0] as Node3D).queue_free()
	cars.clear()
