class_name Game
extends Node3D
## Spielablauf: Fahren, Verkehr, Gegner, Unfälle, Rampen, Zeittore, Kamera. Regeln wie in der three.js-Fassung.

signal message(text: String, style: String)
signal counted(n: int)
signal crashed(why: String, lives: int)
signal lives_changed(delta: int)
signal time_added(seconds: float)
signal damaged(amount: float)
signal finished(result: Dictionary)
signal inside_changed(on: bool)

const LANES := [1.9, 5.6]
const EDGE := [9.42, 8.96]   # Innenkante der Wand, im Tunnel der Bordstein
const VMAX := 77.0
const VB := 102.0
const COL := [0x8b1a1a, 0x23405f, 0xb9b5a8, 0x2b3d33, 0x6f7174, 0x16181b, 0xa9713a, 0x4f6a78, 0x7a6d58, 0xd0cdc4]
const DIFF := {
	"leicht": {"red": 0.45, "time": 1.2, "lives": 5, "cars": 15, "dmg": 0.6, "ai": -0.03, "pts": 0.7},
	"normal": {"red": 0.6, "time": 1.0, "lives": 3, "cars": 21, "dmg": 1.0, "ai": 0.0, "pts": 1.0},
	"schwer": {"red": 0.75, "time": 0.9, "lives": 2, "cars": 28, "dmg": 1.45, "ai": 0.03, "pts": 1.5},
}
const RIVALS := [["Krawall-Kalle", 0x1c4fa0, 0xd9d9d9], ["Turbo-Trude", 0xd29a10, 0x17181a], ["Bleifuß-Bernd", 0x1f6b3a, 0xe6dfc6], ["Kurven-Kurt", 0xc9c9c6, 0x1d3c78], ["Schrott-Susi", 0x55307a, 0xd8b23a]]
const ICON_COL := ["3f8fd0", "4fae62", "d8742a", "e0b23a", "c9c4e6", "e58fb0", "7fd0c4"]


class Ent:
	var g: Car
	var blob: MeshInstance3D
	var player := false
	var traffic := false
	var rival := false
	var cop := false
	var name := ""
	var skill := 1.0
	var m := 1.0
	var i := 0
	var active := true
	var wreck := false
	var s := 0.0
	var d := 0.0
	var v := 0.0
	var y := 0.0
	var vy := 0.0
	var vd := 0.0
	var vs := 0.0
	var psi := 0.0
	var th := 0.0
	var roll := 0.0
	var pit := 0.0
	var dir := 1
	var dmg := 0.0
	var last_hit := -9.0
	var spin := 0.0
	var prog := 0.0
	var home := 0.0
	var v0 := 0.0
	var last := 0.0
	var wt := 0.0
	var sp := Vector3.ZERO
	var td := 0.0
	var tt := 0.0
	var lat := 0.0
	var hurt_t := 0.0
	var wait := 0.0
	# nur Querverkehr
	var xdir := 0
	var xs := 0.0
	var xv := 0.0
	var jumped := false
	# nur Spieler
	var boost := 0.35
	var boosting := false
	var brake := false
	var air := false
	var drift := 0
	var drift_t := 0.0
	var inv := 0.0
	var scrape := 0.0
	var rub := 0.0        # wie lange schon an der Mauer
	var rub_t := -99.0
	var idle := 0.0       # wie lange schon ohne jede Eingabe
	var idle_t := -99.0
	var slip := 0.0
	var st_s := 0.0
	var flip := 0.0
	var fr := 0.0
	var free := false
	var at := 0.0
	var jump := 0
	var rh := 0.0
	var ramp := {}
	var brake_l := 0.0
	var box: Solid
	var mine_w := false   # vom Spieler abgeräumt


var trk: Track
var cam: Camera3D
var snd: Sound
var fx: Fx
var p: Ent
var traffic: Array[Ent] = []
var rivals: Array[Ent] = []
var cops: Array[Ent] = []
var act: Array[Ent] = []
var crossing: Array[Ent] = []
var lights: Array[Array] = []   # je Kreuzung die Lampen Rot, Gelb, Grün
var cockpit: Cockpit
var opt := {"cars": 1.0, "time": 1.0, "steer": 1.0, "shake": 1.0}   # Einstellungen
var view := "nah"         # nah, hoch oder cockpit
var items: Array[Dictionary] = []
var flames: Array[MeshInstance3D] = []
var props: Node3D
var gate_mats: Array[ShaderMaterial] = []
var rng := RandomNumberGenerator.new()

var mode := "menu"
var diff := "normal"
var D: Dictionary = DIFF.normal
var inp_st := 0.0
var inp_boost := false
var inp_brake := false
var auto := false
var bot_jump := false
var t := 0.0
var slow := 1.0
var slow_t := 0.0
var slow_g := 0.0
var lives := 3
var max_lives := 3
var combo := 1
var combo_t := 0.0
var ghost := 0.0
var inv_max := 0.0
var ring: MeshInstance3D
var dbl := 0.0
var shield := 0.0
var dead := false
var timeout := false
var over := false
var time := 0.0
var clock := 0.0
var warn := 99
var gi := 0
# Ampel: nächste Kreuzung, Phase G/Y/R, Zeit in Rot, Abstand
var xi := -1
var xst := "G"
var xt := 0.0
var xd := 1e9
var xs := 0.0
var xsp := 0.0
var xred := false
var xhit := false
var xdone := false
var xfill := false
var laps := 2
var score := 0.0
var tds := 0
var count := 0.0
var focus: Ent
var focus_t := 0.0
var siren := 0.0
var grip := 1.0
var shake := 0.0
var cut := true          # Kamera sprang: Bewegungsunschärfe aussetzen
var cam_target: Ent
var cam_p := Vector3.ZERO
var cd := 1.9
var cy := 0.0
var cz := 5.6
var cp := 0.0
var fov := 62.0
var first := true
var kv := ""              # Sicht im letzten Bild
var out_t := 0.0          # so lange bleibt die Kamera nach einem Salto noch draußen
var h := {"x": 0.0, "z": 0.0, "y": 0.0, "p": 0.0, "low": 0.0}
var _a := Track.P.new()
var _e := Track.P.new()
var _l := Track.P.new()
var _ramp := {}


static func damp(a: float, b: float, k: float, dt: float) -> float:
	return lerpf(a, b, 1.0 - exp(-k * dt))


func sg(v: float) -> float:   # Vorzeichen, aber nie 0
	return -1.0 if v < 0.0 else 1.0


func _init(track: Track, camera: Camera3D, sound: Sound) -> void:
	trk = track
	cam = camera
	snd = sound
	rng.randomize()
	fx = Fx.new()
	add_child(fx)
	p = _car("SPORT", 0xa30d0d, {"own": true, "color2": 0xd8d0bc})
	p.player = true
	for x: float in [-0.17, 0.17]:
		var f := Fx.flame()
		f.position = Vector3(x, 0.43, -2.36)
		p.g.body.add_child(f)
		flames.append(f)
	ring = Fx.ring()
	p.g.add_child(ring)
	var kinds := ["SEDAN", "HATCH", "SUV", "VAN", "SEDAN", "HATCH", "TAXI", "SUV"]
	for i in 28:
		var k: String = kinds[i % 8]
		var c: int = 0xc08a10 if k == "TAXI" else ([0xc9c6bd, 0x35506b, 0x9d9a92][i % 3] if k == "VAN" else COL[(i * 7) % 10])
		var e := _car(k, c, {"metal": 0.35})
		e.traffic = true
		e.i = i
		e.m = 1.7 if k == "VAN" else (1.3 if k == "SUV" else 1.0)
		traffic.append(e)
	for i in RIVALS.size():
		var e := _car("SPORT", RIVALS[i][1], {"color2": RIVALS[i][2]})
		e.name = RIVALS[i][0]
		e.rival = true
		e.skill = 0.955 + i * 0.013
		rivals.append(e)
	for i in 2:
		var e := _car("POLICE", 0x0e1012, {"metal": 0.1})
		e.name = "Streife"
		e.cop = true
		e.rival = true
		e.skill = 1.05
		cops.append(e)
	act.assign(rivals + cops)
	var xk := ["SEDAN", "HATCH", "SUV", "TAXI", "VAN", "SEDAN", "HATCH", "SUV"]
	for i in 8:
		var e := _car(xk[i], 0xc08a10 if xk[i] == "TAXI" else COL[(i * 3 + 1) % 10], {"metal": 0.35})
		e.active = false
		e.g.visible = false
		crossing.append(e)
	cockpit = Cockpit.new()
	cockpit.visible = false
	p.g.body.add_child(cockpit)
	for m: VisualInstance3D in p.g.find_children("*", "VisualInstance3D", true, false):
		m.layers = 2   # im Rückspiegel unsichtbar
	var lane := [2.0, 5.6, -1.9, 1.9, -5.6]
	for i in 30:
		var k: int = [3, 0, 5, 1, 2, 3, 4, 1, 6, 3][i % 10]
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.7, 1.7)
		q.mesh = qm
		q.material_override = World.mat("item", {"t_map": load("res://tex/item_%d.png" % k)})
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		items.append({"s": 0.0, "d": lane[i % 5], "k": k, "m": q, "off": 0.0})


func _car(kind: String, color: int, o := {}) -> Ent:
	var e := Ent.new()
	e.g = Car.new(kind, color, o)
	e.box = Solid.of(e.g.spec)
	e.blob = Fx.blob()
	e.g.add_child(e.blob)
	add_child(e.g)
	return e


## nach einem Streckenwechsel: Rampen, Tore und Goodies neu setzen
func load_track() -> void:
	if props:
		props.free()
	props = Node3D.new()
	add_child(props)
	cockpit.hold = Engine.get_frames_drawn()
	_make_ramps()
	_make_gates()
	_make_lights()
	for i in items.size():
		items[i].s = trk.wrap(150.0 + i * trk.length / items.size())
	grip = trk.th.get("grip", 1.0)
	for e: Ent in [p] + traffic + act + crossing:
		e.g.u("uHead", 1.8 if trk.th.head > 0.0 else 1.0)
	setup("menu")


func _box(parent: Node3D, m: Material, pos: Vector3, size: Vector3, shadow := true) -> void:
	var o := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	o.mesh = b
	o.material_override = m
	o.position = pos
	if not shadow:
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(o)


## Zeittor: Portal mit Leuchtband, das nächste Tor leuchtet
func _make_gates() -> void:
	gate_mats.clear()
	var steel := World.mat("plain", {"tint": Car.col(0x1d2024), "rough": 0.5, "metal": 0.6})
	var sign_tex: Texture2D = load("res://tex/%s.png" % ("time" if T.lang == "en" else "zeit"))
	var sm := World.mat("plain", {"has_map": true, "glow_map": true, "t_map": sign_tex, "glow": Vector3.ONE * 1.1, "rough": 0.5})
	for i in trk.gates.size() - 1:
		trk.at(trk.gates[i], _a)
		var g := Node3D.new()
		g.position = Vector3(_a.x, _a.y, _a.z)
		g.rotation = Vector3(0, atan2(-_a.tx, -_a.tz), -_a.bank)
		var lm := World.mat("plain", {"tint": Vector3.ZERO, "glow": Vector3(1.0, 0.32, 0.03)})
		for e: float in [-1.0, 1.0]:
			_box(g, steel, Vector3(e * 10.3, 3.8, 0), Vector3(0.55, 8.4, 0.7))
			_box(g, lm, Vector3(e * 9.98, 3.4, 0.1), Vector3(0.08, 6.6, 0.3), false)
		_box(g, steel, Vector3(0, 7.75, 0), Vector3(21.2, 1.1, 0.7))
		_box(g, lm, Vector3(0, 7.14, 0.1), Vector3(20, 0.1, 0.3), false)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(4.2, 1.02)
		q.mesh = qm
		q.material_override = sm
		q.position = Vector3(0, 7.75, 0.37)
		q.scale.y = -1.0   # der Shader liest Bilder von unten nach oben
		g.add_child(q)
		props.add_child(g)
		gate_mats.append(lm)


## Keil mit gewölbter Fahrfläche, Stahlseiten und Pfeilen
func _make_ramps() -> void:
	var top := World.mat("plain_ds", {"has_map": true, "t_map": load("res://tex/ramp.png"), "rough": 0.6, "metal": 0.25})
	var side := World.mat("plain_ds", {"tint": Car.col(0x8f3a22), "rough": 0.6, "metal": 0.3})
	var lamp := World.mat("plain", {"tint": Vector3.ZERO, "glow": Vector3(1.0, 0.35, 0.05) * 6.0})
	var bulb := SphereMesh.new()
	bulb.radius = 0.09
	bulb.height = 0.18
	bulb.radial_segments = 8
	bulb.rings = 4
	for q in trk.ramps:
		var h := func(u: float) -> float: return q.h * u * (0.55 + 0.45 * u)
		var a := SurfaceTool.new()
		var b := SurfaceTool.new()
		a.begin(Mesh.PRIMITIVE_TRIANGLES)
		b.begin(Mesh.PRIMITIVE_TRIANGLES)
		var prev: Array[Vector3] = []
		for i in 11:
			var u := i / 10.0
			var l := trk.pos(q.s + u * q.len, q.d - q.w)
			var r := trk.pos(q.s + u * q.len, q.d + q.w)
			var up := Vector3(0, h.call(u) + 0.03, 0)
			var dn := Vector3(0, -0.2, 0)
			var now: Array[Vector3] = [l + up, r + up, l + dn, r + dn]
			if i:
				var u0 := (i - 1) / 10.0
				for tri: Array in [[prev[0], now[0], prev[1], 0, u0, 0, u, 1, u0], [prev[1], now[0], now[1], 1, u0, 0, u, 1, u]]:
					for k in 3:
						a.set_uv(Vector2(tri[3 + k * 2], tri[4 + k * 2]))
						a.add_vertex(tri[k])
				for f: Array in [[prev[2], now[2], prev[0], now[0]], [prev[1], now[1], prev[3], now[3]]]:
					for k: int in [0, 1, 2, 2, 1, 3]:
						b.add_vertex(f[k])
			prev = now
			if i % 5 == 0 or i == 3 or i == 8:
				for e: Vector3 in [now[0], now[1]]:
					var m := MeshInstance3D.new()
					m.mesh = bulb
					m.material_override = lamp
					m.position = e + Vector3(0, 0.07, 0)
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					props.add_child(m)
		for k: int in [2, 0, 3, 3, 0, 1]:
			b.add_vertex(prev[k])
		for x: Array in [[a, top], [b, side]]:
			var st: SurfaceTool = x[0]
			st.generate_normals()
			var m := MeshInstance3D.new()
			m.mesh = st.commit()
			m.material_override = x[1]
			props.add_child(m)


func ramp_y(s: float, d: float) -> float:
	_ramp = {}
	for q in trk.ramps:
		var u := trk.rel(s, q.s)
		if u >= 0.0 and u <= q.len and absf(d - q.d) < q.w + 0.35:
			_ramp = q
			var k: float = u / q.len
			return q.h * k * (0.55 + 0.45 * k)
	return 0.0


func setup(m: String) -> void:
	mode = m
	D = DIFF[diff]
	t = 0.0
	max_lives = D.lives
	laps = int(trk.th.get("laps", 2))
	lives = max_lives
	combo = 1
	combo_t = 0.0
	ghost = 0.0
	dbl = 0.0
	slow_g = 0.0
	dead = false
	timeout = false
	over = false
	time = 0.0
	gi = 0
	warn = 99
	clock = roundf((26.0 if m == "jagd" else 22.0) * D.time * opt.time)
	score = 0.0
	tds = 0
	slow = 1.0
	slow_t = 0.0
	focus = null
	shield = 0.0
	count = 0.0 if m == "menu" else 3.2
	_reset(p, -34.0, 1.9, 0.0)
	p.boost = 0.4
	p.st_s = 0.0
	cd = p.d
	first = true
	for i in rivals.size():
		var s := -34.0 + (14.0 + i * 9.0 if i < 3 else -9.0 - (i - 3) * 9.0)
		_reset(rivals[i], s, [5.6, -1.9, 5.2, 5.6, -1.9][i], 0.0)
		rivals[i].td = rivals[i].d
		rivals[i].active = m == "race"
	for e in cops:
		e.active = false
		e.wreck = false
		e.wait = 12.0 + rng.randf() * 10.0
	for e in traffic:
		e.active = false
	for i in traffic.size():
		if i < n_cars():
			spawn(traffic[i], 120.0 + i * 26.0)
	for it in items:
		it.off = 0.0


func _reset(e: Ent, prog: float, d: float, v: float) -> void:
	e.s = trk.wrap(prog)
	e.prog = prog
	e.d = d
	e.v = v
	e.vd = 0.0
	e.vs = 0.0
	e.vy = 0.0
	e.lat = 0.0
	e.psi = 0.0
	e.th = 0.0
	e.roll = 0.0
	e.pit = 0.0
	e.dmg = 0.0
	e.wreck = false
	e.air = false
	e.drift = 0
	e.scrape = 0.0
	e.rub = 0.0
	e.rub_t = -99.0
	e.idle = 0.0
	e.idle_t = -99.0
	e.slip = 0.0
	e.flip = 0.0
	e.rh = 0.0
	e.inv = 0.0
	e.boosting = false
	e.last_hit = -9.0
	e.g.u("uDamage", 0.0)
	e.y = trk.pos(e.s, d).y


func n_cars() -> int:
	return mini(28, roundi(D.cars * opt.cars))


func spawn(e: Ent, ds := -1.0) -> void:
	for k in 12:
		var dir := 1 if rng.randf() < 0.52 else -1
		var s := trk.wrap(p.s + (ds if ds >= 0.0 else 480.0 + rng.randf() * 240.0))
		var d: float = dir * LANES[0 if rng.randf() < 0.5 else 1]
		var free := true
		for o in traffic:
			if o != e and o.active and absf(o.d - d) < 2.0 and absf(trk.rel(o.s, s)) < 24.0:
				free = false
				break
		if not free:
			continue
		_reset(e, s, d, 24.0 + rng.randf() * 9.0 if dir > 0 else 21.0 + rng.randf() * 6.0)
		e.active = true
		e.home = d
		e.dir = dir
		e.v0 = e.v
		e.last = 0.0
		e.g.u("uBrake", 0.0)
		return
	e.active = false


func gain(b: float, pts: int, text := "", style := "") -> void:
	p.boost = minf(1.0, p.boost + b)
	var n := roundi(pts * combo * (2.0 if dbl > 0.0 else 1.0) * D.pts / 10.0) * 10
	score += n
	if text:
		message.emit("%s  +%s" % [text, T.dots(n)], style)
	if pts >= 80:
		combo = mini(8, combo + 1)
		combo_t = 6.0


# ---------------- Unfall ----------------
func wreck(e: Ent, vs: float, vd: float, vy: float, by := false) -> void:
	if e.wreck:
		return
	e.wreck = true
	e.mine_w = by
	e.wt = 0.0
	e.vs = vs
	e.vd = vd
	e.vy = vy
	e.sp = Vector3((rng.randf() - 0.5) * 5.0 - 1.5, (rng.randf() - 0.5) * 6.0, -sg(vd) * (2.5 + rng.randf() * 4.5))
	e.g.u("uDamage", 1.0)
	var g := e.g.position + Vector3(0, 0.6, 0)
	fx.sparks(g, Vector3(0, 3, 0), 26)
	for i in 5:
		fx.smoke(g, 0, 0, 1.0, i & 1 == 1)
	snd.hit(clampf(1.15 - g.distance_to(p.g.position) / 90.0, 0.1, 1.0))
	if by and not e.player:
		if e.rival:
			tds += 1
			gain(0.4, 1000, T.t(e.name) + " " + T.t("abgeräumt!"), "big")
			if mode == "jagd":
				clock += 6.0
				time_added.emit(6.0)
			if focus == null and not p.wreck:
				focus = e
				focus_t = 0.0
				slow_t = 1.35
				p.inv = 2.6
		else:
			gain(0.08, 150, T.t("Weggeräumt!"))


func crash(why: String) -> void:
	if p.wreck or p.inv > 0.0 or over:
		return
	if shield > 0.0:
		shield = 0.0
		p.inv = 1.2
		message.emit("Schild weg!", "")
		snd.hit(0.6)
		return
	wreck(p, p.v * 0.55, p.vd + p.v * sin(p.th) * 0.5, 5.0 + p.v * 0.055)
	slow_t = 1.5
	focus = null
	combo = 1
	combo_t = 0.0
	lives -= 1
	dead = lives <= 0
	lives_changed.emit(-1)
	crashed.emit(why, lives)


## Wrack fliegt, prallt, rutscht
## So weit darf die Wagenmitte zur Seite, je nach Breite und Schrägstellung
func lim(e: Ent) -> float:
	return EDGE[1 if trk.at(e.s, _l).kind == 1 else 0] - e.box.reach(e.psi)


func body(e: Ent, dt: float) -> void:
	e.wt += dt
	trk.at(e.s, _a)
	var kd := _a.kind
	var tx := _a.tx
	var tz := _a.tz
	e.s = trk.wrap(e.s + e.vs * dt)
	e.prog += e.vs * dt
	e.d += e.vd * dt
	e.vy -= 17.0 * dt
	e.y += e.vy * dt
	var q := trk.pos(e.s, e.d)
	var on := absf(e.d) < 10.0
	var gy := q.y if on else trk.h_at(q.x, q.z)
	if kd == 1 and not on:
		gy = -99.0
	var LIM := lim(e)
	if absf(e.d) > LIM and absf(e.d) < EDGE[0] + 0.6 and (e.y - q.y < 1.0 or kd == 1 or (kd == 4 and e.d < 0.0)):
		e.d = sg(e.d) * LIM
		if absf(e.vd) > 2.0:
			fx.sparks(q + Vector3(0, 0.5, 0), Vector3(0, 2, 0), 9)
			snd.hit(0.3)
		e.vd *= -0.35
		e.sp.y *= -0.7
		e.vs *= 0.86
	if gy < 0.0 and e.y < 0.1:
		if e.vy < -3.0:
			for i in 14:
				fx.add(Vector3(q.x, 0.2, q.z), Vector3((randf() - 0.5) * 9.0, 5.0 + randf() * 7.0, (randf() - 0.5) * 9.0), 1.2, 0.3, 1.5, Color(0.6, 0.62, 0.62, 0.5), 9.0)
		e.y = maxf(e.y, -3.0)
		e.vy = -0.8
		e.vs *= 0.9
		e.vd *= 0.9
		e.sp = Vector3(0, 0.2, 0.1)
	elif e.y < gy + 0.02:
		e.y = gy + 0.02
		if e.vy < -2.5:
			fx.sparks(Vector3(q.x, gy + 0.2, q.z), Vector3(tx * e.vs * 0.4, 2, tz * e.vs * 0.4), 10)
			snd.hit(clampf(-e.vy * 0.05, 0.08, 0.5) * (1.0 if e.player else 0.6))
			if e.player:
				shake += 0.3
		e.vy = -e.vy * 0.32 if absf(e.vy) > 2.0 else 0.0
		var f := exp(-1.5 * dt)
		e.vs *= f
		e.vd *= f
		e.sp *= 0.86
		if e.vy == 0.0:
			e.roll = damp(e.roll, roundf(e.roll / PI) * PI, 5.0, dt)
			e.pit = damp(e.pit, 0.0, 5.0, dt)
			e.sp.x = 0.0
			e.sp.z = 0.0
		if absf(e.vs) > 6.0 and randf() < 0.4:
			fx.sparks(Vector3(q.x, gy + 0.1, q.z), Vector3(tx * e.vs * 0.5, 1, tz * e.vs * 0.5), 2)
	e.pit += e.sp.x * dt
	e.psi += e.sp.y * dt
	e.roll += e.sp.z * dt
	if randf() < dt * 22.0 and e.wt < 4.0:
		fx.smoke(Vector3(q.x, e.y + 0.8, q.z), tx * e.vs * 0.6, tz * e.vs * 0.6, 0.8, true)
	place(e)


func place(e: Ent) -> void:
	trk.at(e.s, _e)
	var g := e.g
	var dir := PI if e.dir < 0 else 0.0
	var cp_ := cos(e.psi + dir)
	var o := Vector3(_e.x - _e.tz * e.d, e.y, _e.z + _e.tx * e.d)
	var r := Vector3(e.pit, atan2(_e.tx, _e.tz) - e.psi + dir, e.roll) if e.wreck else Vector3(-atan(_e.gr) * cp_, atan2(_e.tx, _e.tz) - e.psi + dir, _e.bank * cp_)
	if not e.wreck and e.player:
		if e.flip != 0.0:
			r.x += e.flip
		elif e.air:
			r.x -= clampf(e.vy * 0.02, -0.2, 0.24)
		elif e.rh > 0.0 and e.ramp:
			r.x -= atan(e.ramp.h * (0.55 + 0.9 * clampf(trk.rel(e.s, e.ramp.s) / e.ramp.len, 0.0, 1.0)) / e.ramp.len)
	if e.wreck or e.air:   # dreht sich um die Mitte, und kein Blech im Boden, auch nicht auf dem Dach
		var b := Basis.from_euler(r)
		if e.wreck or e.flip != 0.0:
			var f := b * Vector3(0, 0.62, 0)
			o += Vector3(-f.x, 0.62 - f.y, -f.z)
		o.y += e.box.sink(Transform3D(b, o), e.d, _e, _e.y - _e.bank * e.d, trk)
	g.position = o
	g.rotation = r
	g.body.rotation = Vector3.ZERO if e.wreck else Vector3(e.pit, 0, e.roll)
	var dist := o.distance_squared_to(cam.position)
	g.visible = dist < 640.0 * 640.0
	e.blob.visible = not e.wreck and not e.air and dist < 200.0 * 200.0
	if not e.player:
		var wv := dist < 150.0 * 150.0
		for w in g.wheels:
			w.visible = wv


func wheels(e: Ent, dt: float, st := 0.0) -> void:
	e.spin = fposmod(e.spin + e.v * dt / 0.34, TAU)
	for i in 4:
		e.g.spins[i].rotation.x = e.spin
	e.g.wheels[0].rotation.y = st
	e.g.wheels[1].rotation.y = st


# ---------------- Spieler ----------------
func drive(dt: float) -> void:
	var st_in := inp_st
	var i_boost := inp_boost
	var i_brake := inp_brake
	if auto:
		var b := bot()
		st_in = b[0]
		i_boost = b[1]
		i_brake = false
	if mode == "menu" or (count > 0.0 and not over):
		p.v = 0.0
		place(p)
		return
	if over:
		p.v = damp(p.v, 25.0, 0.8, dt)
		st_in = clampf(-p.d * 0.1 + 0.2, -1.0, 1.0)
		i_brake = false
	trk.at(p.s, _a)
	var ak := _a.k
	var tx := _a.tx
	var tz := _a.tz
	p.st_s = damp(p.st_s, st_in, 11.0 * opt.steer, dt)
	var st := p.st_s
	p.brake = i_brake
	p.inv = maxf(0.0, p.inv - dt)
	p.boosting = i_boost and p.boost > 0.01 and not p.air and not over
	if p.boosting:
		p.boost = maxf(0.0, p.boost - dt * 0.2)
	# Längs
	p.idle = 0.0 if st_in != 0.0 or i_boost or i_brake or p.air or count > 0.0 or over else p.idle + dt
	if p.idle > 10.0 and t - p.idle_t > 4.0:   # wer gar nichts tut, rollt aus
		p.idle_t = t
		message.emit("Hand ans Steuer!", "red")
	var top := 20.0 if p.idle > 10.0 else (VB if p.boosting else VMAX * (1.0 - 0.12 * p.dmg))
	if p.v < top:
		p.v += (34.0 if p.boosting else 19.0) * (1.0 - pow(maxf(0.0, p.v) / top, 2.2)) * dt + (9.0 * dt if p.v < 25.0 else 0.0)
	else:
		p.v = damp(p.v, top, 0.7, dt)
	p.v = maxf(0.0, p.v - _a.gr * 7.0 * dt)
	# Drift: Bremse antippen und lenken
	if p.drift == 0 and i_brake and absf(st) > 0.3 and p.v > 24.0 and not p.air:
		p.drift = int(sg(st))
		p.drift_t = 0.0
	if p.drift != 0:
		p.drift_t += dt
		if (not i_brake and st * p.drift < 0.12 and p.drift_t > 0.25) or p.v < 18.0 or p.air:
			if p.drift_t > 0.8:
				gain(minf(0.3, p.drift_t * 0.09), roundi(p.drift_t * 120.0), "Drift %s s" % T.num(p.drift_t))
				p.v += 5.0
			p.drift = 0
	if i_brake and p.drift == 0 and not p.air:
		p.v = maxf(9.0, p.v - 42.0 * dt)
	if p.drift != 0:
		p.v = maxf(18.0, p.v - (9.0 if i_brake else 4.0) * dt)
		p.boost = minf(1.0, p.boost + dt * 0.07)
	var pm := clampf(12.5 / maxf(p.v, 14.0), 0.13, 0.55)
	if not p.air:
		p.psi = damp(p.psi, clampf(st * 0.5 + p.drift * 0.36, -0.85, 0.85) if p.drift else st * pm, 5.0 if p.drift else 7.5, dt)
		p.th = damp(p.th, clampf(st * pm * 1.35 + p.drift * pm * 0.25, -0.4, 0.4) if p.drift else p.psi, (5.0 if p.drift else 10.0) * grip, dt)
	p.vd = damp(p.vd, 0.0, 5.0, dt)
	p.d += (p.v * sin(p.th) - ak * p.v * p.v * (0.03 if p.drift else 0.06) / grip + p.vd) * dt
	var ds := p.v * cos(p.th) / (1.0 - ak * p.d) * dt
	p.s = trk.wrap(p.s + ds)
	p.prog += ds
	p.slip = absf(p.psi) if p.drift else absf(st) * pm * 0.55 + (0.25 if i_brake else 0.0)
	# Wand
	p.scrape = maxf(0.0, p.scrape - dt * 5.0)
	p.rub = minf(3.0, p.rub + dt) if p.scrape > 0.0 and not p.air else maxf(0.0, p.rub - dt * 0.5)
	if p.rub > 0.7 and p.scrape > 0.0 and not over:   # kurz anlehnen ist frei, Dauerschleifen bremst und kostet Blech
		var k := minf(1.0, (p.rub - 0.7) / 1.2)
		p.v = maxf(16.0, p.v - 22.0 * k * dt)
		hurt(0.055 * k * dt)
		if t - p.rub_t > 6.0:
			p.rub_t = t
			message.emit("Weg von der Mauer!", "red")
		if p.wreck:
			return
	var LIM := lim(p)
	if absf(p.d) > LIM:
		var s := sg(p.d)
		p.d = s * LIM
		if p.air:
			p.th = 0.0
			p.psi = 0.0
		else:
			var im := maxf(0.0, s * (p.v * sin(p.th) + p.vd))
			if im > 5.0:
				snd.hit(clampf(im / 26.0, 0.1, 0.7))
				shake += im * 0.02
				hurt(im * 0.006)
				if p.wreck:
					return
				p.v = maxf(0.0, p.v - im * 0.55)
				p.vd = -s * im * 0.35
				p.psi *= -0.3
				p.th *= -0.3
				burst(s, 14, tx, tz)
				if im > 21.0:
					crash("Mauer")
					if p.wreck:
						return
			else:
				p.v = maxf(0.0, p.v - (6.0 + p.v * 0.05) * dt)
				p.psi = damp(p.psi, -s * 0.02, 6.0, dt)
				if s * ak < 0.0 and not over:   # in engen Kurven presst die Fliehkraft an die Mauer
					var press := minf(2.0, maxf(0.0, absf(ak) * p.v * p.v / 26.0 - 1.0)) * minf(1.0, 0.15 + p.rub * 1.8)
					if press > 0.0:
						p.v = maxf(0.0, p.v - 50.0 * press * dt)
						hurt(0.30 * press * dt)
						if p.wreck:
							return
			p.scrape = 1.0
			if randf() < 0.7:
				burst(s, 3, tx, tz)
	# Höhe: Rampen und Kuppen heben das Auto aus, in der Luft gibt es Salti
	var base := trk.pos(p.s, p.d).y
	var rh := ramp_y(p.s, p.d)
	var gy := base + rh
	var gv := trk.grade(p.s) * p.v
	if not p.air and rh - p.rh > 0.7:   # seitlich gegen die Rampe
		var sd := sg(p.d - _ramp.d)
		p.d = _ramp.d + sd * (_ramp.w + 0.5)
		p.vd = sd * 5.0
		p.psi = 0.0
		p.th = 0.0
		p.rh = 0.0
		snd.hit(0.4)
		hurt(0.04)
		burst(-sd, 8, tx, tz)
		if not p.wreck:
			place(p)
		return
	if not p.air and p.rh > 0.8 and rh == 0.0:
		var big: bool = p.ramp.big
		launch(gv + (10.5 + p.v * 0.085 if big else 6.5 + p.v * 0.065), 2 if big else 1)
		p.y = base + p.rh
		if big:
			slow_t = 0.45
			message.emit("Riesensprung!", "")
		p.rh = 0.0
	elif p.air:
		p.vy -= 17.0 * dt
		p.y += p.vy * dt
		p.at += dt
		if not i_boost and not i_brake:
			p.free = true
		var f := (1.0 if i_boost else 0.0) - (1.0 if i_brake else 0.0) if p.free else 0.0
		if f != 0.0:
			p.fr = damp(p.fr, f * 7.6, 12.0, dt)
		else:
			var o := roundf(p.flip / TAU) * TAU - p.flip
			p.fr = damp(p.fr, o * 6.0 if absf(o) < 1.5 else p.fr * 0.9, 8.0, dt)
		p.flip += p.fr * dt
		if p.y <= gy:
			land(gy, rh)
	else:
		p.rh = rh
		if _ramp:
			p.ramp = _ramp
		var ra := (trk.grade(p.s + 7.0) - trk.grade(p.s - 1.0)) / 8.0 * p.v * p.v
		if rh == 0.0 and ra < -19.0 and p.v > 40.0:
			launch(gv + 1.2, 0)
			p.y = gy + p.vy * dt
		else:
			p.y = gy
	if p.wreck:
		return
	if p.d < -0.8 and p.v > 55.0 and not p.air:   # Gegenspur lohnt sich
		p.boost = minf(1.0, p.boost + dt * 0.035)
		score += dt * 40.0 * combo
	# Karosserie
	p.roll = damp(p.roll, clampf(-st * 0.045 * minf(1.0, p.v / 40.0) + (-p.psi * 0.07 if p.drift else 0.0), -0.09, 0.09), 7.0, dt)
	p.pit = damp(p.pit, (0.022 if i_brake else (-0.022 if p.boosting else -0.006)) + (-0.03 if p.air else 0.0), 6.0, dt)
	p.brake_l = damp(p.brake_l, 1.0 if i_brake else 0.0, 20.0, dt)
	p.g.u("uBrake", p.brake_l)
	p.g.u("uDamage", p.dmg * 0.75)
	place(p)
	wheels(p, dt, -(st * 0.3) + (p.psi * 0.75 if p.drift else 0.0))
	# Reifenspuren und Rauch
	var sk := 0.0 if p.air else (clampf(absf(p.psi) * 1.5, 0.0, 0.75) if p.drift else (0.4 if i_brake and p.v > 15.0 else 0.0))
	var tr := p.g.transform
	for i in 2:
		var x := 0.835 if i == 0 else -0.835
		var c := tr * Vector3(x, 0.02, -1.33)
		fx.skid(i, c, tr.basis.x * 0.14, sk)
		if sk > 0.2 and randf() < dt * 55.0:
			fx.smoke(c + Vector3(0, 0.15, 0), tx * p.v * 0.35, tz * p.v * 0.35, sk)
	if (trk.th.rain > 0.0 or trk.th.ice > 0) and not p.air and p.v > 25.0 and randf() < dt * 26.0 * p.v / 77.0 and not trk.kind[int(p.s / trk.ds) % trk.n] in [1, 4, 6]:   # Gischt oder Schneestaub
		fx.smoke(trk.pos(p.s - 2.3, p.d + (-0.8 if randf() < 0.5 else 0.8)) + Vector3(0, 0.25, 0), tx * p.v * 0.55, tz * p.v * 0.55, 0.14 if trk.th.night > 0 else 0.32)
	if p.dmg > 0.6 and randf() < dt * 14.0:
		fx.smoke(tr * Vector3(0, 0.8, 1.4), tx * p.v * 0.6, tz * p.v * 0.6, 0.5, true)


func launch(vy: float, kind: int) -> void:
	p.air = true
	p.at = 0.0
	p.vy = vy
	p.jump = kind
	p.flip = 0.0
	p.fr = 0.0
	p.free = false
	p.drift = 0
	if kind:
		snd.whoosh()
		shake += 0.15


func land(gy: float, rh: float) -> void:
	var turns := roundf(p.flip / TAU)
	var off := absf(p.flip - turns * TAU)
	var n := int(absf(turns))
	var vy := p.vy
	p.y = gy
	p.air = false
	p.rh = rh
	p.flip = 0.0
	p.pit = clampf(-vy * 0.006, 0.0, 0.11)
	shake += clampf(-vy * 0.035, 0.1, 0.6)
	snd.hit(clampf(-vy * 0.028, 0.12, 0.5), 0.3)
	trk.at(p.s, _a)
	for i in 8:
		fx.smoke(trk.pos(p.s, p.d + (0.8 if i & 1 else -0.8)) + Vector3(0, 0.2, 0), _a.tx * p.v * 0.5, _a.tz * p.v * 0.5, 0.6)
	if off > 1.05:
		p.inv = 0.0
		crash("Dach")
	elif off > 0.5:
		p.v *= 0.85
		message.emit("Wackelige Landung", "")
		hurt(0.12)
	elif n:
		gain(0.3 * n, 500 * n * n, str(n) + T.t("facher Salto!") if n > 1 else T.t("Salto!"), "big")
	elif (p.jump and p.at > 0.6) or p.at > 0.9:
		gain(0.12, roundi(p.at * 20.0) * 10, T.t("Sprung") + " %d m" % roundi(p.at * p.v))


func burst(s: float, n: int, tx: float, tz: float) -> void:
	fx.sparks(p.g.transform * Vector3(-s * 0.98, 0.35, rng.randf() * 2.4 - 1.0), Vector3(tx * p.v * 0.7, 1, tz * p.v * 0.7), n)


func hurt(k: float) -> void:
	if p.inv > 0.0 or shield > 0.0 or p.wreck:
		return
	p.dmg = minf(1.0, p.dmg + k * D.dmg)
	damaged.emit(k)
	if p.dmg >= 1.0:
		crash("Schrott")


func bot() -> Array:   # Autopilot für Tests
	var b := p.d
	var bc := 1e9
	for d: float in [1.9, 5.6, -1.9, -5.6]:
		var c := absf(d - p.d) * 0.3 + (2.0 if d < 0.0 else 0.0)
		for e in traffic:
			if e.active and absf(e.d - d) < 2.6:
				var r := trk.rel(e.s, p.s)
				if r > -4.0 and r < 170.0:
					c += (170.0 - r) * 0.2
		if c < bc:
			bc = c
			b = d
	if bot_jump and not p.air:
		for q in trk.ramps:
			var r := trk.rel(q.s, p.s)
			if r > -q.len and r < 130.0 and q.d > 0.0:
				b = q.d
	if p.air:
		return [0.0, bot_jump and p.jump == 2 and p.at > 0.12 and p.flip < 5.2]
	var k := trk.curve(p.s + p.v * 0.2)
	return [clampf((b - p.d) * 0.35 + k * p.v * p.v * 0.06 / 11.0 / grip, -1.0, 1.0), p.boost > 0.5 or (p.boosting and p.boost > 0.05)]


# ---------------- Andere Autos ----------------
func ai(e: Ent, dt: float) -> void:
	if count > 0.0:
		place(e)
		return
	e.hurt_t = maxf(0.0, e.hurt_t - dt)
	var gap := trk.rel(p.s, e.s) if e.cop else p.prog - e.prog   # > 0: Spieler vorn
	var vt: float = VMAX * (e.skill + D.ai) + clampf(gap * 0.06, -9.0, 16.0)
	if e.cop:
		vt = p.v + clampf(gap * 0.5, 2.0, 26.0) if gap > 0.0 else p.v - 7.0
	if p.wreck:
		vt = minf(vt, 58.0)
	# Spur wählen: Verkehr meiden, Spieler auch mal abdrängen
	e.tt -= dt
	if e.tt <= 0.0:
		e.tt = 0.22 + rng.randf() * 0.15
		var bc := 1e9
		var near := absf(gap) < 7.0 and not p.wreck
		var kc := signf(trk.curve(e.s + 60.0))
		for d: float in [-5.8, -3.6, -1.9, 1.9, 3.6, 5.8]:
			var c := absf(d - e.d) * 0.55 + (14.0 if d < 0.0 else 0.0) - kc * d * 0.18
			for o in traffic:
				if not o.active:
					continue
				var og := o.dir < 0
				var r := trk.rel(o.s, e.s)
				var cl := maxf(0.0, e.v - (o.vs if o.wreck else o.v * o.dir))
				var h := 12.0 + cl * (3.4 if og else 2.6)
				if r < -6.0 or r > h:
					continue
				if absf(o.d - d) < 2.5:
					c += 25.0 + (h - r) / h * 40.0 if og else 4.0 + (h - r) / h * 18.0
				elif (o.d - e.d) * (d - o.d) > 0.0 and r < 8.0 + cl * 1.1:
					c += 30.0   # nicht vor jemandem quer rüber
			for o in rivals:
				if o != e and o.active and absf(o.d - d) < 2.3 and absf(trk.rel(o.s, e.s)) < 9.0:
					c += 6.0
			for q in trk.ramps:
				if absf(q.d - d) < 3.2:
					var r := trk.rel(q.s, e.s)
					if r > -18.0 and r < 110.0:
						c += 60.0
			var pd := absf(p.d - d)
			if near and e.hurt_t <= 0.0:
				if e.cop:
					c += pd * 3.0 - 9.0
				elif rng.randf() < 0.4:
					c += pd * 1.2 - 4.0
			elif gap > 0.0 and gap < 28.0 and pd < 2.3 and not e.cop:
				c += 9.0
			if c < bc:
				bc = c
				e.td = d
	var br := false
	for o in traffic:
		if o.active and (o.dir > 0 or o.wreck) and absf(o.d - e.d) < 2.1:
			var r := trk.rel(o.s, e.s)
			var ov := maxf(0.0, o.vs) if o.wreck else o.v
			var dv := e.v - ov
			if r > 0.0 and dv > 0.0 and r < 9.0 + dv * dv / 70.0:
				vt = minf(vt, ov + sqrt(maxf(0.0, r - 7.0) * 70.0) * 0.9)
				br = true
	if e.v < vt:
		e.v = minf(vt, e.v + (30.0 if e.cop else 21.0) * (1.0 - pow(e.v / 112.0, 2.0)) * dt)
	else:
		e.v = maxf(vt, e.v - (45.0 if br else 14.0) * dt)
	e.lat = damp(e.lat, clampf((e.td - e.d) * 1.7, -9.5, 9.5), 6.0, dt)
	e.vd = damp(e.vd, 0.0, 2.6, dt)
	e.d += (e.lat + e.vd) * dt
	e.psi = damp(e.psi, (e.lat + e.vd * 0.3) / maxf(e.v, 20.0) * 1.25, 8.0, dt)
	var ds := e.v / (1.0 - trk.curve(e.s) * e.d) * dt
	e.s = trk.wrap(e.s + ds)
	e.prog += ds
	e.roll = -e.lat * 0.005
	e.g.u("uBrake", 1.0 if br else 0.0)
	edge(e, dt)
	if not e.wreck:
		e.y = trk.pos(e.s, e.d).y
		place(e)
		wheels(e, dt, -e.lat * 0.02)


func edge(e: Ent, dt: float) -> void:
	var LIM := lim(e)
	if absf(e.d) <= LIM:
		return
	var s := sg(e.d)
	var im := s * (e.vd + e.lat)
	e.d = s * LIM
	if im > (7.5 if e.rival else 5.0):
		wreck(e, e.v * e.dir * 0.6, -s * im * 0.3 + (s * im if rng.randf() < 0.5 else 0.0), 4.0 + im * 0.35, t - e.last_hit < 2.2)
	else:
		e.vd = 0.0
		if randf() < 0.5:
			trk.at(e.s, _a)
			fx.sparks(trk.pos(e.s, e.d) + Vector3(0, 0.4, 0), Vector3(_a.tx * e.v * 0.6, 1, _a.tz * e.v * 0.6), 2)
		e.v -= 5.0 * dt


func cars(dt: float) -> void:
	junction(dt)
	var n_on: int = n_cars() + (int(p.prog / 1500.0) if mode == "endlos" else 0)
	for e in traffic:
		var on := e.i < n_on
		if not e.active:
			e.g.visible = false
			if on:
				spawn(e)
			continue
		var r := trk.rel(e.s, p.s)
		if r < -90.0 or r > 760.0:
			if on:
				spawn(e)
			else:
				e.active = false
			continue
		if e.wreck:
			body(e, dt)
			continue
		var hm := e.home
		if absf(e.home) > 4.0:   # Rampe voraus: auf die innere Spur
			for q in trk.ramps:
				if q.d * e.home > 0.0 and trk.rel(q.s + q.len / 2.0, e.s) * e.dir > -14.0 and trk.rel(q.s, e.s) * e.dir < 95.0:
					hm = sg(e.home) * 1.55
					break
		var vt := e.v0
		for o in traffic:
			if o != e and o.active and absf(o.d - e.d) < 1.8:
				var q := trk.rel(o.s, e.s) * e.dir
				if q > 0.0 and q < 20.0:
					vt = minf(vt, 0.0 if o.wreck else o.v - 1.0)
		var hold := false
		if xst != "G" and xd < 1e8:   # rote Ampel: anhalten und in der Mitte eine Gasse lassen
			var q := trk.rel(xs, e.s) * e.dir - 14.2
			if q > -1.5 and q < 85.0:
				hold = true
				vt = minf(vt, maxf(0.0, q * 0.85))
		if hold:
			e.v = minf(e.v + 6.0 * dt, maxf(vt, e.v - 26.0 * dt))
			if absf(hm) < 3.0:
				hm = sg(hm) * 2.75
		else:
			e.v = damp(e.v, maxf(0.0, vt), 2.0, dt)
		e.g.u("uBrake", 1.0 if vt < e.v - 1.0 else 0.0)
		e.vd = damp(e.vd, 0.0, 1.6, dt)
		var back := clampf((hm - e.d) * 1.1, -3.0, 3.0) if absf(e.vd) < 1.0 else 0.0
		e.d += (e.vd + back) * dt
		e.psi = damp(e.psi, (e.vd * 0.9 + back) / 26.0 * e.dir, 5.0, dt)
		e.s = trk.wrap(e.s + e.v * e.dir / (1.0 - trk.curve(e.s) * e.d) * dt)
		edge(e, dt)
		if e.wreck:
			continue
		e.y = trk.pos(e.s, e.d).y
		place(e)
		wheels(e, dt)
		var r2 := trk.rel(e.s, p.s)
		if e.last > 0.0 and r2 <= 0.0 and not p.wreck and not over:
			var g := absf(e.d - p.d)
			if p.air and g < 2.0 and p.y - e.y > 1.4:
				gain(0.12, 250, T.t("Drübergeflogen!"))
			elif not p.air and g < 3.05 and g > 1.8 and p.v - e.v * e.dir > 18.0 and t - e.last_hit > 1.0:
				snd.whoosh()
				if e.dir < 0:
					gain(0.14, 150, T.t("Gegenverkehr!"))
				else:
					gain(0.09, 80, T.t("Haarscharf!"))
		e.last = r2
	for e in act:
		if not e.active:
			e.g.visible = false
		elif e.wreck:
			body(e, dt)
			if e.wt > (4.2 if e.cop or e.mine_w else 2.4):
				if e.cop:
					e.active = false
					e.wreck = false
					e.wait = 9.0 + rng.randf() * 8.0
				else:
					_reset(e, minf(e.prog, p.prog - 45.0) if e.mine_w else e.prog, 1.9, 62.0)   # nur wen du abräumst, der fällt hinter dich
		else:
			ai(e, dt)
	siren = 0.0
	if mode in ["jagd", "endlos"] and not over and count <= 0.0:
		for e in cops:
			if not e.active:
				e.wait -= dt
				if e.wait < 0.0:
					_reset(e, p.s - 70.0, -1.9, p.v + 6.0)
					e.active = true
					e.tt = 0.0
					message.emit("Polizei!", "cop")
			if e.active:
				e.g.u("uSiren", 1.0 if sin(t * 19.0) > 0.0 else -1.0)
				if not e.wreck:
					siren = maxf(siren, 1.0 - absf(trk.rel(e.s, p.s)) / 130.0)
	# Zusammenstöße
	for list: Array[Ent] in [traffic, act]:
		for e in list:
			if not e.active or absf(e.d - p.d) > (1.95 if p.wreck else 6.0):
				continue
			if p.wreck:
				if absf(p.vs) > 6.0 and not e.wreck and absf(trk.rel(e.s, p.s)) < 4.0 and p.y - e.y < 1.6:
					var sd := sg(e.d - p.d)
					wreck(e, (p.vs + e.v * e.dir) * 0.5, sd * 6.0, 5.0, e.rival)
					p.vs *= 0.6
					p.vd -= sd * 3.0
			else:
				hit(e)
	apart()
	for e in act:
		if not e.active or e.wreck:
			continue
		for o in traffic:
			if not o.active or absf(o.d - e.d) > 1.8:
				continue
			var r := trk.rel(o.s, e.s)
			if absf(r) > 4.4:
				continue
			if not o.wreck:
				var rv := e.v - o.v * o.dir
				if rv > 42.0:
					wreck(e, e.v * 0.5, (rng.randf() - 0.5) * 8.0, 6.0, t - e.last_hit < 2.5)
					wreck(o, o.v * o.dir * 0.3 + 8.0, (rng.randf() - 0.5) * 8.0, 5.0)
				else:
					o.vd += sg(o.d - e.d) * 7.0
					e.v = maxf(20.0, e.v - rv * 0.4)
					o.v = maxf(o.v, e.v if o.dir > 0 else 0.0)
			elif o.y - e.y < 1.4 and t - o.last_hit < 3.0:
				wreck(e, e.v * 0.6, (rng.randf() - 0.5) * 8.0, 6.0, true)


## Autos, die sich noch überdecken, auf kürzestem Weg auseinanderschieben: Wracks weichen ganz, sonst jeder zur Hälfte
func apart() -> void:
	var l: Array[Ent] = []
	if ghost <= 0.0:
		l.append(p)
	for list: Array[Ent] in [traffic, act]:
		for e in list:
			if e.active:
				l.append(e)
	for i in l.size():
		for j in range(i + 1, l.size()):
			var a := l[i]
			var b := l[j]
			if absf(b.d - a.d) > 6.0 or absf(a.y - b.y) > 1.2:
				continue
			var r := trk.rel(b.s, a.s)
			if absf(r) > 6.0:
				continue
			var o := Solid.sep(a.box, a.psi, b.box, b.psi, Vector2(r, b.d - a.d))
			if o.z <= 0.0:
				continue
			var k := 0.5 if a.wreck == b.wreck else (1.0 if a.wreck else 0.0)
			var m := o.z + 0.01
			_shift(a, -o.x * m * k, -o.y * m * k)
			_shift(b, o.x * m * (1.0 - k), o.y * m * (1.0 - k))
			if not a.wreck and not b.wreck and absf(o.x) > 0.7 and a.dir == b.dir:
				var a_back := (r > 0.0) == (a.dir > 0)
				var h := a if a_back else b
				h.v = minf(h.v, (b if a_back else a).v + 1.0)


func _shift(e: Ent, ds: float, dd: float) -> void:
	e.s = trk.wrap(e.s + ds)
	e.prog += ds
	e.d += dd
	var m := lim(e)
	if absf(e.d) > m and absf(e.d) < 10.0:
		e.d = sg(e.d) * m
	if not e.wreck and not e.air and e.rh <= 0.0:
		e.y = trk.pos(e.s, e.d).y
	place(e)


func hit(e: Ent) -> void:
	var W2 := p.box.w + e.box.w
	var L2 := p.box.l + e.box.l
	var r := trk.rel(e.s, p.s)
	var dd := e.d - p.d
	if absf(r) > 7.0 or absf(e.y - p.y) > 1.5 or ghost > 0.0 or Solid.sep(p.box, p.psi, e.box, e.psi, Vector2(r, dd)).z <= 0.0:
		return
	var sd := sg(dd)
	if p.air and p.y - e.y > 0.4 and not e.wreck and p.vy < 0.0:
		wreck(e, p.v * 0.7, sd * 5.0, 3.0, true)
		p.vy = 6.0
		p.y += 0.2
		message.emit("Plattgemacht!", "big")
		return
	var rv := p.v * cos(p.th) - (e.vs if e.wreck else e.v * e.dir)
	var rl := p.v * sin(p.th) + p.vd - (e.vd + e.lat)
	var t_s := maxf(0.0, L2 - absf(r)) / maxf(absf(rv), 0.1)
	var t_d := maxf(0.0, W2 - absf(dd)) / maxf(absf(rl), 0.1)
	var now := t - e.last_hit > 0.25
	e.last_hit = t
	trk.at(p.s, _a)
	var f := Vector3(_a.tx, 0, _a.tz)
	var c := trk.pos(p.s, p.d + dd / 2.0) + Vector3(0, 0.5, 0)
	if e.wreck:
		if e.wt > 0.3 and now:
			e.vs = maxf(e.vs, p.v * 0.8)
			e.vd += sd * 7.0
			e.vy += 4.0
			snd.hit(0.4)
			fx.sparks(c, f * 20.0 + Vector3(0, 2, 0), 8)
			hurt(0.04)
		return
	if t_s < t_d and signf(r) == signf(rv):   # von vorn oder hinten
		if e.dir < 0 and absf(dd) < 1.7:
			if shield > 0.0 or p.inv > 0.0:
				shield = 0.0
				wreck(e, p.v * 0.4, sd * 9.0, 9.0, true)
				p.v *= 0.8
				p.inv = maxf(p.inv, 1.0)
			else:
				wreck(e, p.v * 0.25, sd * 6.0, 7.0)
				crash("Frontal")
		elif r > 0.0 and rv > 20.0:
			wreck(e, p.v * 0.92 + 5.0, sd * (4.0 + rng.randf() * 7.0), 4.5 + rv * 0.09, true)
			p.v = maxf(0.0, p.v - rv * 0.32 * e.m)
			shake += 0.5
			hurt(0.05 + rv * 0.0022 * e.m)
			if rv > 62.0 and p.inv <= 0.0:
				crash("Auffahrunfall")
		elif r > 0.0:
			e.v = p.v + 3.0
			p.v = maxf(10.0, p.v - absf(rv) * 0.6 - 1.0)
			if e.rival:
				e.vd += sd * 3.4
				e.hurt_t = 1.0
			p.s = trk.wrap(e.s - L2)
			if now:
				snd.hit(0.3)
				hurt(0.015)
		else:
			p.v = minf(VB, p.v + 2.5)
			e.v = p.v - 6.0
			if now:
				snd.hit(0.3)
				shake += 0.2
				hurt(0.06 if e.cop else 0.02)
	else:   # Seite an Seite
		var pw := clampf(absf(rl), 2.0, 16.0)
		p.d = e.d - sd * W2 - sd * 0.02
		if now:
			snd.hit(clampf(pw / 18.0, 0.15, 0.7))
			shake += pw * 0.015
			fx.sparks(c, f * p.v * 0.7 + Vector3(0, 1, 0), 10)
		if rl * sd > 0.0:
			e.vd += sd * (4.5 + pw * 1.05) / e.m
			p.vd -= sd * (1.0 + pw * 0.18)
			e.hurt_t = 1.1
			e.lat = 0.0
			if e.rival:
				hurt(0.012)
		else:
			p.vd -= sd * (3.0 + pw * 0.5)
			e.vd += sd * 2.0
			hurt(0.03)


func pick(dt: float) -> void:
	for it in items:
		it.off -= dt
		var r := trk.rel(it.s, p.s)
		var v: bool = it.off <= 0.0 and r > -8.0 and r < 420.0 and mode != "menu" and not p.wreck and focus == null
		it.m.visible = v
		if not v:
			continue
		it.m.position = trk.pos(it.s, it.d) + Vector3(0, 1.25 + sin(t * 2.6 + it.s) * 0.12, 0)
		if absf(r) > 3.0 or absf(it.d - p.d) > 2.0:
			continue
		it.off = 25.0
		snd.blip(1.0)
		match it.k:
			0:
				shield = 12.0
				message.emit("Schild", "")
			1:
				var d0 := p.dmg
				p.dmg = maxf(0.0, p.dmg - 0.6)
				if lives < max_lives and d0 < 0.35:
					lives += 1
					lives_changed.emit(1)
					message.emit("Extraleben!", "big")
				else:
					message.emit("Repariert", "")
			2:
				message.emit("Druckwelle!", "big")
				snd.hit(0.9, 0.4)
				shake += 0.8
				for o: Ent in traffic + act + crossing:
					if o.active and not o.wreck:
						var q := trk.rel(o.s, p.s)
						if q > -25.0 and q < 70.0:
							wreck(o, o.v * o.dir * 0.5 + 18.0, sg(o.d - p.d) * (8.0 + rng.randf() * 6.0), 8.0 + rng.randf() * 4.0, not o.rival or absf(q) < 45.0)
			3:
				p.boost = minf(1.0, p.boost + 0.35)
				message.emit("Turbo voll", "")
			4:
				ghost = 7.0
				message.emit("Geist: durch alle durch", "")
			5:
				dbl = 12.0
				message.emit("Doppelte Punkte", "")
			6:
				slow_g = 5.0
				message.emit("Zeitlupe", "")


# ---------------- Ampelkreuzungen ----------------
## Ampeln: Ausleger über der Fahrbahn und Mast am Rand, für beide Richtungen
func _make_lights() -> void:
	lights.clear()
	xi = -1
	var steel := World.mat("plain", {"tint": Car.col(0x17191b), "rough": 0.5, "metal": 0.5})
	var box := BoxMesh.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.13
	pole.height = 1.0
	pole.radial_segments = 10
	var lens := SphereMesh.new()
	lens.radius = 0.25
	lens.height = 0.5
	lens.radial_segments = 14
	lens.rings = 7
	var put := func(st: SurfaceTool, m: Mesh, r: Basis, pos: Vector3, size: Vector3) -> void:
		st.append_from(m, 0, Transform3D(r, Vector3.ZERO) * Transform3D(Basis.from_scale(size), pos))
	for c in trk.cross:
		trk.at(c.s, _a)
		var root := Node3D.new()
		root.position = Vector3(_a.x, c.y, _a.z)
		root.rotation.y = atan2(-_a.tx, -_a.tz)   # lokal: x = rechts, z = gegen die Fahrtrichtung
		var body_ := SurfaceTool.new()
		var glass: Array[SurfaceTool] = [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
		for r: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI)]:
			put.call(body_, pole, r, Vector3(11, 3.5, -10.6), Vector3(1.3, 7, 1.3))
			put.call(body_, box, r, Vector3(6.3, 7.35, -10.6), Vector3(9.6, 0.16, 0.16))
			put.call(body_, pole, r, Vector3(10.9, 1.7, 11.6), Vector3(1, 3.6, 1))
			for q: Array in [[1.95, 5.9, -10.5, 1.45], [5.7, 5.9, -10.5, 1.45], [10.9, 4.1, 11.7, 1.25]]:
				var k: float = q[3]
				put.call(body_, box, r, Vector3(q[0], q[1], q[2]), Vector3(0.78 * k, 2.15 * k, 0.4))
				for i in 3:
					var y: float = q[1] + (1 - i) * 0.66 * k
					put.call(glass[i], lens, r, Vector3(q[0], y, q[2] + 0.2), Vector3(k, k, 0.5))
					put.call(body_, box, r, Vector3(q[0], y + 0.29 * k, q[2] + 0.36), Vector3(0.62 * k, 0.05, 0.36))
		var m := MeshInstance3D.new()
		m.mesh = body_.commit()
		m.material_override = steel
		root.add_child(m)
		var set_: Array[ShaderMaterial] = []
		for i in 3:
			var g := MeshInstance3D.new()
			g.mesh = glass[i].commit()
			g.material_override = World.mat("plain", {"tint": Vector3.ONE * 0.02})
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(g)
			set_.append(g.material_override)
		props.add_child(root)
		lights.append(set_)
	for i in lights.size():
		_set_light(i, "G")


func _set_light(i: int, st: String) -> void:
	for k in 3:
		lights[i][k].set_shader_parameter("glow", [Vector3(1, 0.05, 0.03), Vector3(1, 0.55, 0.05), Vector3(0.08, 1, 0.32)][k] * (7.0 if "RYG"[k] == st else 0.08))


func _hide(e: Ent) -> void:
	e.active = false
	e.g.visible = false


func _cross_car(e: Ent, dir: int, d: float) -> void:
	_reset(e, trk.wrap(xs - dir * (1.9 if rng.randf() < 0.5 else 5.5)), -dir * d, 14.0)
	e.active = true
	e.dir = 1
	e.xdir = dir
	e.xs = xs
	e.xv = 13.0 + rng.randf() * 4.0
	e.jumped = false
	e.psi = dir * PI / 2


func junction(dt: float) -> void:
	if trk.cross.is_empty() or mode == "menu":
		xst = "G"
		xd = 1e9
		for e in crossing:
			_hide(e)
		return
	# Nächste Kreuzung; sie gilt, bis man 24 m dahinter ist
	var bi := -1
	var bd := 1e9
	for i in trk.cross.size():
		var r := trk.rel(trk.cross[i].s, p.s)
		var d := r if r > -24.0 else r + trk.length
		if d < bd:
			bd = d
			bi = i
	if bi != xi:
		xi = bi
		xst = "G"
		xt = 0.0
		xhit = false
		xdone = false
		xfill = false
		xred = rng.randf() < D.red
		xsp = 0.0
		for i in lights.size():
			_set_light(i, "G")
	var c := trk.cross[bi]
	var st0 := xst
	xd = bd
	xs = c.s
	# Phasen: Gelb, Rot und nach 7 s wieder Grün, die letzten Sekunden ist die Kreuzung schon frei. Wer warten will, kann warten.
	if xred and bd > 0.0:
		if st0 == "G" and xt == 0.0 and bd < 340.0:
			xst = "Y"
		elif st0 == "Y" and bd < 245.0:
			xst = "R"
		elif st0 == "R":
			xt += dt
			if xt > 7.0:
				xst = "G"
	if xst != st0:
		_set_light(bi, xst)
		if xst == "R" and not over:
			message.emit("Rot! Querverkehr", "red")
			snd.blip(0.7)
		elif xst == "G":
			message.emit("Grün", "")
	if not xdone and bd <= 0.0:
		xdone = true
		if xst == "R" and not p.wreck and not xhit and not over:
			gain(0.25, 300, T.t("Über Rot geflogen!" if p.air else "Rot überfahren!"), "big")
	# Querverkehr rollt nur bei Rot, sonst wartet er an seiner Haltelinie
	if bd < 420.0 and not xfill:
		xfill = true
		var f := 1 if rng.randf() < 0.5 else -1
		var n := 0
		for e in crossing:
			if not e.active and n < 5:
				_cross_car(e, f if n & 1 else -f, [13.0, 17.0, 33.0, 50.0, 67.0][n] + rng.randf() * 5.0)
				e.v = 0.0
				n += 1
		xsp = 1.0
	if xst == "R" and xt < 2.5:
		xsp -= dt
		if xsp <= 0.0:
			xsp = 0.9 + rng.randf() * 0.8
			for e in crossing:
				if not e.active:
					_cross_car(e, 1 if rng.randf() < 0.5 else -1, 84.0)
					break
	var yield_to := false   # Gegner lässt er durch, dich nicht
	for o in act:
		if o.active and not o.wreck:
			var r := trk.rel(c.s, o.s)
			yield_to = yield_to or (r > -8.0 and r < 75.0)
	for e in crossing:
		if not e.active:
			continue
		if e.wreck:
			body(e, dt)
			if e.wt > 5.0:
				_hide(e)
			continue
		var mine := e.xs == xs
		var q := e.d * e.xdir   # Weg quer zur Straße, 0 = Fahrbahnmitte
		var go := e.xv
		if q < -12.0 and (not mine or xst != "R" or xt > 4.0 or yield_to) and -12.0 - q > e.v * e.v / 56.0 - 0.1:   # anhalten, wer noch kann, sonst räumen
			go = minf(go, maxf(0.0, (-12.6 - q) * 1.6)) if mine and xst == "R" and xt <= 4.0 else 0.0
		for o in crossing:
			if o != e and o.active and not o.wreck and o.xdir == e.xdir and absf(trk.rel(o.s, e.s)) < 2.0:
				var a := o.d * o.xdir - q
				if a > 0.0 and a < 13.0:
					go = minf(go, maxf(0.0, (a - 6.0) * 2.0))
		e.g.u("uBrake", 1.0 if go < e.v - 0.5 or e.v < 0.3 else 0.0)
		e.v = minf(go, e.v + 9.0 * dt) if e.v < go else maxf(go, e.v - 28.0 * dt)
		e.d += e.xdir * e.v * dt
		if q > 86.0 or trk.rel(e.xs, p.s) < -120.0:
			_hide(e)
			continue
		var cc := c
		for k in trk.cross:
			if k.s == e.xs:
				cc = k
		e.y = trk.cross_y(cc, e.d, trk.rel(e.s, e.xs)) + 0.02
		place(e)
		wheels(e, dt)
		if absf(trk.rel(e.s, p.s)) < 3.15 and absf(e.d - p.d) < 3.2 and ghost <= 0.0:
			if p.y - e.y > 1.5:
				if not e.jumped and not p.wreck:
					e.jumped = true
					gain(0.12, 250, T.t("Drübergeflogen!"))
				continue
			var v := p.vs if p.wreck else p.v
			xhit = true
			wreck(e, v * 0.5, e.xdir * 8.0 + sg(e.d - p.d) * 5.0, 5.0 + v * 0.04)
			shake += 0.6
			if p.wreck:
				p.vs *= 0.6
			elif shield > 0.0 or p.inv > 0.0:
				if shield > 0.0:
					message.emit("Schild weg!", "")
				shield = 0.0
				p.v *= 0.8
				p.inv = maxf(p.inv, 1.0)
			else:
				crash("Quer")
			continue
		for o in act:
			if not e.wreck and o.active and not o.wreck and absf(trk.rel(e.s, o.s)) < 3.1 and absf(e.d - o.d) < 3.1:
				var by := t - o.last_hit < 3.0
				wreck(e, o.v * 0.4, e.xdir * 7.0, 6.0)
				wreck(o, o.v * 0.5, e.xdir * 5.0, 6.0, by)


# ---------------- Zeittore ----------------
func next_gate() -> float:
	var n := trk.gates.size()
	return trk.gates[gi % n] + floorf(float(gi) / n) * trk.length


func pass_gate() -> void:
	var n := trk.gates.size()
	var last := gi % n == n - 1
	gi += 1
	if mode == "race" and last and gi >= laps * n:
		finish()
		return
	var b := 14.0 if mode == "jagd" else (maxf(14.0, 16.5 - gi * 0.12) if mode == "endlos" else 15.8)
	var c0 := clock
	clock = maxf(c0, minf(c0 + roundf(b * D.time * opt.time * 2.0) / 2.0, 22.5 * D.time * opt.time))
	warn = 99
	snd.blip(1.25)
	time_added.emit(clock - c0)
	if last:
		if lives < max_lives:
			lives += 1
			lives_changed.emit(1)
			message.emit("Runde geschafft: +1 Leben", "big")
		else:
			message.emit("Runde geschafft", "big")
	else:
		score += 100.0 * combo * D.pts


func rank() -> int:
	var r := 1
	for e in rivals:
		if e.active and e.prog > p.prog:
			r += 1
	return r


func finish() -> void:
	over = true
	finished.emit({"timeout": timeout, "dead": dead, "dist": p.prog, "mode": mode, "rank": rank(), "time": time, "score": roundi(score / 10.0) * 10, "tds": tds})


# ---------------- Takt ----------------
func effects() -> Array:   # laufende Sonderzustände: Name, Restzeit, volle Zeit, Farbe, schützt
	var l := []
	if shield > 0.0:
		l.append(["Schild", shield, 12.0, Color("6fc4ff"), true])
	elif p.inv > 0.05 and not p.wreck:
		l.append(["Unverwundbar", p.inv, maxf(inv_max, p.inv), Color("ffe9a8"), true])
	if ghost > 0.0:
		l.append(["Geist", ghost, 7.0, Color("c9a2ff"), true])
	if dbl > 0.0:
		l.append(["×2 Punkte", dbl, 12.0, Color("ffc34d"), false])
	if slow_g > 0.0:
		l.append(["Zeitlupe", slow_g, 5.0, Color("8df0c8"), false])
	return l


func guard() -> void:
	var b := []
	if not p.wreck and mode != "menu":
		for e: Array in effects():
			if e[4] and (b.is_empty() or e[1] > b[1]):
				b = e
	ring.visible = not b.is_empty()
	if b.is_empty():
		return
	var m: ShaderMaterial = ring.material_override
	var c: Color = b[3].srgb_to_linear()
	m.set_shader_parameter("c", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("k", b[1] / b[2])
	m.set_shader_parameter("a", 0.25 if b[1] < 2.5 and fmod(b[1] * 3.0, 1.0) < 0.4 else 1.0)


func update(real: float) -> void:
	slow_t = maxf(0.0, slow_t - real)
	slow = damp(slow, (0.22 if p.wreck else 0.30) if slow_t > 0.0 else (0.55 if slow_g > 0.0 else 1.0), 9.0, real)
	var dt := real * slow
	t += dt
	if count > 0.0:
		var c0 := ceili(count)
		count -= real
		if ceili(count) != c0 and count < 3.0:
			counted.emit(maxi(ceili(count), 0))
			snd.blip(0.8 if count > 0.0 else 1.6)
	var n := maxi(1, ceili(dt / 0.0125))
	for i in n:
		if p.wreck:
			body(p, dt / n)
			p.boosting = false
		else:
			drive(dt / n)
		cars(dt / n)
	if p.wreck and slow_t <= 0.0:
		if dead:
			if not over and p.wt > 1.1:
				finish()
		elif p.wt > 1.5:
			_reset(p, p.prog, 1.9, 38.0)
			p.inv = 2.5
			for e in traffic:
				if e.active and absf(trk.rel(e.s, p.s) - 25.0) < 70.0:
					spawn(e)
			cd = p.d
			first = true
			crashed.emit("", lives)
	if focus:
		focus_t += real
		if focus_t > 1.5:
			focus = null
			first = true
	pick(dt)
	fx.update(dt)
	for f in flames:
		var m: ShaderMaterial = f.material_override
		var k := damp(m.get_shader_parameter("k"), 1.0 if p.boosting else 0.0, 14.0, real)
		m.set_shader_parameter("k", k)
		f.visible = k > 0.03
	shield = maxf(0.0, shield - dt)
	ghost = maxf(0.0, ghost - dt)
	dbl = maxf(0.0, dbl - dt)
	slow_g = maxf(0.0, slow_g - real)
	inv_max = maxf(inv_max, p.inv) if p.inv > 0.0 else 0.0
	guard()
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0:
			combo = 1
	if count <= 0.0 and mode != "menu" and not over:
		time += dt
		clock -= dt
		if p.v > 60.0:
			score += dt * 10.0 * combo
		if p.prog >= next_gate():
			pass_gate()
		var c := ceili(clock)
		if c <= 5 and c < warn and c > 0:
			warn = c
			snd.blip(0.55)
		if clock <= 0.0 and not over:
			clock = 0.0
			timeout = true
			crashed.emit("", lives)
			message.emit("Zeit abgelaufen!", "big")
			finish()
		for i in gate_mats.size():
			gate_mats[i].set_shader_parameter("glow", Vector3(1.0, 0.32, 0.03) * (5.0 + 2.5 * sin(t * 7.0) if i == gi % trk.gates.size() else 0.25))
	trk.at(p.s, _e)
	var y := atan2(_e.tx, _e.tz) - p.psi
	World.set_g("g_headp", p.g.position + Vector3(sin(y) * 2.0, 0.75, cos(y) * 2.0))
	World.set_g("g_headd", Vector3(sin(y), -0.045 + _e.gr, cos(y)).normalized())
	World.set_g("g_camv", Vector3(_e.tx, _e.gr, _e.tz) * p.v * (0.1 if p.wreck else 1.0))
	snd.update(self, real)
	_camera(real)


func _camera(real: float) -> void:
	shake = minf(1.2, damp(shake, 0.0, 5.0, real))
	var vp := cam.get_viewport().get_visible_rect().size
	var ar := vp.x / vp.y
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	cut = first
	if mode == "menu":
		_inside(false)
		kv = ""
		var a := -1.02 + sin(t * 0.13) * 0.42
		var g := p.g.position
		cam.look_at_from_position(g + Vector3(cos(a) * 7.4, 1.15 + sin(t * 0.2) * 0.35, sin(a) * 7.4), g + Vector3(0, 0.75, 0))
		if ar > 1.2:
			cam.fov = 36.0
			cam.h_offset = -7.4 * tan(deg_to_rad(18.0)) * ar * 0.40
			cam.v_offset = -0.85
		else:
			cam.fov = 58.0
			cam.look_at_from_position(g + Vector3(cos(a) * 7.0, 2.1, sin(a) * 7.0), g + Vector3(0, -1.5, 0))
		return
	var f := p if p.wreck else focus
	# Beim Salto geht die Kamera kurz nach draußen
	if p.air and absf(p.flip) > 0.25:
		out_t = 0.5
	elif not p.air:
		out_t = maxf(0.0, out_t - real)
	var now := "crash" if f else ("nah" if view == "cockpit" and out_t > 0.0 else view)
	if now != kv:
		kv = now
		first = true
		cut = true
	_inside(now == "cockpit")
	if f:
		var g := f.g.position
		var tt := p.wt * 2.4 if p.wreck else focus_t
		trk.at(f.s, _a)
		var s := -1.0 if f.d > 0.0 else 1.0
		var w := 0.5 + tt * 0.32
		var c := Vector3(g.x - _a.tz * s * 5.5 * cos(w * 0.5) - _a.tx * 5.5 * cos(w), maxf(g.y, trk.pos(f.s, 0.0).y) + 1.5 + tt * 0.3, g.z + _a.tx * s * 5.5 * cos(w * 0.5) - _a.tz * 5.5 * cos(w))
		if cam_target != f:
			cam_target = f
			cam_p = c
			cut = true
		cam_p = cam_p.lerp(c, 1.0 - exp(-5.0 * real))
		cam.look_at_from_position(cam_p, g + Vector3(0, 0.5, 0))
		fov = damp(fov, 50.0, 6.0, real)
		cam.fov = fov
		first = true
		return
	cam_target = null
	var sp := p.v / VMAX
	if now == "cockpit":
		return _driver(real, sp, ar)
	if now == "hoch":
		return _high(real, sp, ar)
	var z_to := 5.5 + sp * 0.55 + (0.75 if p.boosting else 0.0) - (0.5 if p.brake and not p.air else 0.0) + (1.6 if p.air else 0.0)
	var f_to := 57.0 + sp * 13.0 + (13.0 if p.boosting else 0.0)
	if first:
		cd = p.d
		cz = 5.6
		cy = p.y
		cp = 0.0
		fov = f_to
	cd = damp(cd, p.d, 10.0, real)
	cz = damp(cz, z_to, 4.0, real)
	cy = damp(cy, p.y, 13.0, real)
	cp = damp(cp, p.psi * (0.55 if p.drift else 0.35), 5.0, real)
	fov = damp(fov, f_to, 3.6, real)
	var yb := trk.pos(p.s, p.d).y
	var c := trk.pos(p.s - cz, cd + cp * 1.7 * (-1.0 if p.drift else -0.6))
	c.y += 1.72 + (cy - yb) * 0.85
	var k: float = (shake * 0.14 + (0.012 if p.boosting else 0.0) + maxf(0.0, sp - 0.8) * 0.012) * opt.shake
	c += Vector3(randf() - 0.5, randf() - 0.5, 0) * k
	var l := trk.pos(p.s + 13.0, lerpf(cd, p.d, 0.7) + p.th * 3.0)
	l.y += 0.55 + (cy - yb) * 0.78
	cam.look_at_from_position(c, l)
	trk.at(p.s, _a)
	cam.rotate_object_local(Vector3.BACK, -p.st_s * 0.022 * minf(1.0, sp) - _a.bank * 0.3)
	cam.fov = minf(98.0, fov * 1.32) if ar < 1.0 else fov
	first = false


func _inside(on: bool) -> void:
	if cockpit.visible != on:
		cockpit.visible = on
		p.g.set_inside(on)
		inside_changed.emit(on)


func _zoom(to: float, real: float, tall: float, ar: float) -> void:
	fov = to if first else damp(fov, to, 3.6, real)
	cam.fov = minf(98.0, fov * tall) if ar < 1.0 else fov
	first = false


func _soft(key: String, to: float, rate: float, real: float) -> float:
	h[key] = to if first else damp(h[key], to, rate, real)
	return h[key]


## Fahrersitz: Der Kopf bewegt sich leicht mit, der Blick geht etwas in die Kurve
func _driver(real: float, sp: float, ar: float) -> void:
	var st := p.st_s
	var hx := _soft("x", st * 0.035 * minf(1.0, sp * 1.5), 5.0, real)
	var hz := _soft("z", 0.035 if p.brake and not p.air else (-0.035 if p.boosting else 0.0), 5.0, real)
	var hy := _soft("y", -st * 0.09 + p.psi * (0.55 if p.drift else 0.3), 6.0, real)
	var hp := _soft("p", 0.05 if p.air else 0.0, 4.0, real)
	var q: float = (shake * 0.05 + (0.0025 if p.boosting else 0.0) + maxf(0.0, sp - 0.8) * 0.003) * opt.shake
	var b := p.g.transform.basis.orthonormalized()
	cam.transform = Transform3D(b * Basis.from_euler(Vector3(-0.10 - hp, PI + hy, -hx * 0.5)), p.g.transform * Vector3(0.36 + hx + (randf() - 0.5) * q, 0.985 + (randf() - 0.5) * q, -0.24 + hz))
	_zoom(60.0 + sp * 3.0 + (6.0 if p.boosting else 0.0), real, 1.22, ar)
	cockpit.update(self, real, ar < 1.0)


## Übersicht: weit oben, über Toren und Ampeln. Vor Tunnel und Galerie sinkt sie rechtzeitig ab.
func _high(real: float, sp: float, ar: float) -> void:
	var low := 0.0
	var u := -20.0
	while u < 20.0 + p.v * 1.7:
		if trk.kind[int(trk.wrap(p.s + u) / trk.ds) % trk.n] in [1, 4, 6]:
			low = 1.0
		u += 6.0
	low = _soft("low", low, 3.2, real)
	var up := lerpf(10.2 + sp * 0.6, 3.9, low)
	var back := lerpf(12.5 + sp * 1.2, 8.5, low)
	cd = p.d if first else damp(cd, p.d, 6.0, real)
	cy = p.y if first else damp(cy, p.y, 6.0, real)
	var yb := trk.pos(p.s, p.d).y
	var c := trk.pos(p.s - back, cd * 0.8)
	c.y = maxf(c.y, yb - 2.0) + up + (cy - yb) * 0.6
	c += Vector3(randf() - 0.5, randf() - 0.5, 0) * shake * 0.1 * opt.shake
	var l := trk.pos(p.s + lerpf(17.0 + sp * 5.0, 16.0, low), cd * 0.8)
	l.y += 0.6 + (cy - yb) * 0.4
	cam.look_at_from_position(c, l)
	_zoom(52.0 + sp * 5.0 + (7.0 if p.boosting else 0.0), real, 1.3, ar)
