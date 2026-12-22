extends RefCounted
## Strecken-Ereignisse: feste Abschnitte, die eine Strecke unverwechselbar machen (Burnout-artig):
##   jump      große Sprungschanze über die ganze Fahrbahn
##   works     Baustelle: Absperrungen sperren im Wechsel zwei von drei Spuren
##   jam       Stau: dichter, kriechender Verkehr, dazu Boost-Felder
##   pads      Boost-Felder auf der Fahrbahn
##   oncoming  Gegenverkehr in der linken Spur; dort zu fahren füllt die Boost-Leiste
## Strecken legen ihre Ereignisse in Tracks.LIST fest ("events": [[Start in m, Art, Länge in m], ...]),
## im Endlos-Modus werden sie zufällig erzeugt. `host` ist der Main-Node.

const Gfx := preload("res://gfx.gd")
const Boost := preload("res://boost.gd")

const LEAD := 160.0       # so weit vorher wird ein Ereignis angekündigt
const ROW_GAP := 46.0     # Abstand der Absperrungsreihen in der Baustelle
const PAD_GAP := 55.0     # Abstand der Boost-Felder
const PAD_BOOST := 0.20   # so viel füllt ein Boost-Feld
const ONCOMING_BOOST := 0.05   # je Sekunde auf der Gegenspur
const ONCOMING_X := -5.0  # linke Spur kommt entgegen

const TITLES := {"jump": "SCHANZE VORAUS!", "works": "BAUSTELLE!", "jam": "STAU – DURCHSCHLÄNGELN!", "pads": "BOOST-FELDER!", "oncoming": "GEGENVERKEHR LINKS!"}

## Baustellen-Muster: welche Spuren eine Reihe sperrt (eine bleibt immer frei, sie wandert)
const WORK_ROWS := [[-5.0, 0.0], [0.0, 5.0], [-5.0, 5.0], [-5.0, 0.0], [-5.0, 5.0], [0.0, 5.0]]


class Ev:
	var s := 0.0
	var kind := ""
	var span := 0.0
	var announced := false
	var next := 0.0     # nächste Stelle, an der etwas aufgestellt wird
	var row := 0
	var done := false


class Pad:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var used := false


var host
var events: Array = []
var pads: Array = []
var _oncoming_t := 0.0
var _oncoming_note := false


func _init(h) -> void:
	host = h


## Ereignisse für die gewählte Strecke festlegen (oder für den Endlos-Modus erzeugen).
func build(track: Dictionary) -> void:
	events.clear()
	var defs: Array = track.get("events", []) if not track.is_empty() else endless_events(host.rng.randi())
	for d in defs:
		var ev := Ev.new()
		ev.s = float(d[0])
		ev.kind = String(d[1])
		ev.span = float(d[2]) if d.size() > 2 else 0.0
		ev.next = ev.s
		events.append(ev)


## Endlos-Modus: ab 600 m alle 750-1100 m ein Ereignis, die Arten gemischt (keine zwei gleichen hintereinander).
static func endless_events(seed_value: int, count: int = 70) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds := ["jump", "works", "jam", "pads", "oncoming"]
	var lens := {"jump": 0.0, "works": 300.0, "jam": 380.0, "pads": 280.0, "oncoming": 520.0}
	var out: Array = []
	var s := 600.0
	var last := ""
	for i in count:
		var k: String = kinds[rng.randi() % kinds.size()]
		if k == last:
			k = kinds[(kinds.find(k) + 1 + rng.randi() % 4) % kinds.size()]
		out.append([s, k, lens[k]])
		last = k
		s += float(lens[k]) + rng.randf_range(450.0, 750.0)
	return out


## Art des Ereignisses an der Streckenposition s ("" = keins).
func zone_at(s: float) -> String:
	for o in events:
		var ev: Ev = o
		if s >= ev.s - 40.0 and s <= ev.s + maxf(ev.span, 30.0):
			return ev.kind
	return ""


## Spur x gehört gerade dem Gegenverkehr (dort setzt der normale Verkehr keine Autos ein und überholt nicht).
func lane_blocked(x: float) -> bool:
	if absf(x - ONCOMING_X) > 2.5:
		return false
	var d: float = host.distance
	return zone_at(d) == "oncoming" or zone_at(d - host.SPAWN_Z) == "oncoming" or zone_at(d - host.SPAWN_Z * 0.5) == "oncoming"


## Stau voraus (am Einsetzpunkt des Verkehrs).
func jam_ahead() -> bool:
	return zone_at(host.distance - host.SPAWN_Z) == "jam"


## Baustelle oder Schanze voraus: dort keinen normalen Verkehr einsetzen.
func quiet_ahead() -> bool:
	var z := zone_at(host.distance - host.SPAWN_Z)
	return z == "works" or z == "jump"


## Pro Simulationsschritt: ankündigen, aufstellen, Boost-Felder bewegen, Gegenspur belohnen.
func update(delta: float) -> void:
	var d: float = host.distance
	var horizon: float = d - host.SPAWN_Z   # Streckenposition am Einsetzpunkt (SPAWN_Z liegt vorn, negativ)
	for o in events:
		var ev: Ev = o
		if ev.done:
			continue
		if not ev.announced and d >= ev.s - LEAD:
			ev.announced = true
			host.show_banner(TITLES.get(ev.kind, ""))
			host.audio.play_sfx("tick", -4.0, 1.4)
		match ev.kind:
			"jump":
				if horizon >= ev.s:
					host.ramps.spawn_mega(-(ev.s - d))
					ev.done = true
			"works":
				while ev.next <= minf(horizon, ev.s + ev.span):
					_spawn_work_row(ev.next - d, WORK_ROWS[ev.row % WORK_ROWS.size()])
					ev.row += 1
					ev.next += ROW_GAP
				if ev.next > ev.s + ev.span:
					ev.done = true
			"pads", "jam":
				while ev.next <= minf(horizon, ev.s + ev.span):
					_spawn_pad(host.LANES[host.rng.randi() % host.LANES.size()], -(ev.next - d))
					ev.next += PAD_GAP * (1.4 if ev.kind == "jam" else 1.0)
				if ev.next > ev.s + ev.span:
					ev.done = true
			"oncoming":
				if horizon >= ev.s and horizon <= ev.s + ev.span:
					_oncoming_t -= delta
					if _oncoming_t <= 0.0:
						_oncoming_t = host.rng.randf_range(0.55, 1.1)
						host.traffic.spawn_oncoming(ONCOMING_X)
				if d > ev.s + ev.span:
					ev.done = true
	_update_pads(delta)
	# Auf der Gegenspur fahren füllt die Boost-Leiste (riskant, also lohnend)
	if zone_at(d) == "oncoming" and host.player.position.x < ONCOMING_X + 2.5 and not host.flight.airborne:
		host.add_boost(ONCOMING_BOOST * delta)
		if not _oncoming_note:
			_oncoming_note = true
			host.show_banner("GEGENSPUR: BOOST LÄDT!")
	elif zone_at(d) != "oncoming":
		_oncoming_note = false


func _spawn_work_row(z_ahead: float, lanes: Array) -> void:
	for x in lanes:
		host.traffic.spawn_obstacle(float(x), -z_ahead, barrier_node())


func _spawn_pad(x: float, z: float) -> void:
	var p := Pad.new()
	p.x = x
	p.z = z
	p.node = pad_node()
	p.node.position = Vector3(x, 0.03, z)
	host.add_child(p.node)
	pads.append(p)


func _update_pads(delta: float) -> void:
	for i in range(pads.size() - 1, -1, -1):
		var p: Pad = pads[i]
		p.z += host.cur_speed * delta
		var dd := -p.z
		p.node.position = Vector3(p.x + host.course.bend_at(dd), host.course.rise_at(dd) + 0.03, p.z)
		p.node.rotation = Vector3(atan(host.course.grade_at(dd)), -atan(host.course.slope_at(dd)), 0.0)
		if not p.used and absf(p.z - host.player.position.z) < 2.2 and absf(p.x - host.player.position.x) < 2.3 and not host.flight.airborne:
			p.used = true
			p.node.visible = false
			host.add_boost(PAD_BOOST)
			host.boost_flash = maxf(host.boost_flash, 0.6)
			host.camrig.punch(3.0)
			host.audio.play_sfx("turbo", -9.0, 1.6)
		if p.z > 20.0:
			p.node.queue_free()
			pads.remove_at(i)


# ---------------------------------------------------------------- Modelle
static var _mats := {}


static func _mat(key: String, col: Color, glow: float = 0.0) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.6
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


static var _cone_mesh: CylinderMesh = null
static var _board_mesh: BoxMesh = null
static var _post_mesh: BoxMesh = null


## Absperrung für eine Spur: Bake mit Warnstreifen und fünf Pylonen davor.
static func barrier_node() -> Node3D:
	if _cone_mesh == null:
		_cone_mesh = CylinderMesh.new()
		_cone_mesh.top_radius = 0.04
		_cone_mesh.bottom_radius = 0.24
		_cone_mesh.height = 0.75
		_cone_mesh.radial_segments = 10
		_cone_mesh.rings = 1
		_board_mesh = BoxMesh.new()
		_board_mesh.size = Vector3(4.2, 0.42, 0.12)
		_post_mesh = BoxMesh.new()
		_post_mesh.size = Vector3(0.12, 1.1, 0.12)
	var n := Node3D.new()
	var orange := _mat("cone", Color(1.0, 0.42, 0.06), 0.35)
	var white := _mat("cone_band", Color(0.95, 0.95, 0.95), 0.2)
	for i in 5:
		var cx := -1.8 + float(i) * 0.9
		var c := MeshInstance3D.new()
		c.mesh = _cone_mesh
		c.material_override = orange
		c.position = Vector3(cx, 0.38, 1.6)
		n.add_child(c)
		var band := MeshInstance3D.new()
		band.mesh = _cone_mesh
		band.material_override = white
		band.scale = Vector3(0.62, 0.14, 0.62)
		band.position = Vector3(cx, 0.48, 1.6)
		n.add_child(band)
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.mesh = _post_mesh
		post.material_override = _mat("post", Color(0.2, 0.2, 0.22))
		post.position = Vector3(side * 1.9, 0.55, 0)
		n.add_child(post)
	# Bake: orange-weiße Schrägstreifen als Folge kurzer, gekippter Felder
	var board := MeshInstance3D.new()
	board.mesh = _board_mesh
	board.material_override = _mat("board", Color(0.95, 0.95, 0.95), 0.25)
	board.position = Vector3(0, 0.95, 0)
	n.add_child(board)
	for i in 7:
		var stripe := Gfx.Geometry.box(Vector3(0.28, 0.40, 0.13), _mat("board_red", Color(0.95, 0.18, 0.08), 0.4), Vector3(-1.8 + float(i) * 0.6, 0.95, 0))
		stripe.rotation.z = 0.6
		n.add_child(stripe)
	var lamp := Gfx.Geometry.box(Vector3(0.22, 0.22, 0.14), _mat("warn_lamp", Color(1.0, 0.75, 0.1), 3.0), Vector3(0, 1.32, 0))
	n.add_child(lamp)
	for c in n.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static var _pad_mesh: Mesh = null


## Boost-Feld: leuchtende Pfeile auf der Fahrbahn.
static func pad_node() -> Node3D:
	var n := Node3D.new()
	var base := Gfx.Geometry.box(Vector3(3.4, 0.04, 4.2), _mat("pad_base", Color(0.05, 0.25, 0.35), 0.6), Vector3.ZERO)
	n.add_child(base)
	var glow := _mat("pad_arrow", Color(0.2, 0.95, 1.0), 3.0)
	for row in 3:
		for side in [-1.0, 1.0]:
			var a := Gfx.Geometry.box(Vector3(1.5, 0.05, 0.28), glow, Vector3(side * 0.55, 0.03, 1.2 - float(row) * 1.2))
			a.rotation.y = side * 0.62
			n.add_child(a)
	for c in n.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
