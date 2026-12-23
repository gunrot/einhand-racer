class_name Cockpit
extends Node3D
## Innenraum des Spielerautos: Lenkrad mit einer Hand, Instrumente, Rückspiegel mit eigenem Bild nach hinten.
## Die Netze stammen aus web3d/js/cockpit.js. Achsen wie beim Auto: +z vorn, +y oben, +x links.

var wheel: Node3D
var wrist: Node3D
var arm: Node3D
var mirror: Node3D
var gauges := SubViewport.new()
var dial := Dial.new()
var rear := SubViewport.new()
var rear_cam := Camera3D.new()
var rear_on := true
var glass := World.mat("screen", {"hdr": 1.0, "tint": Vector3(0.80, 0.83, 0.86)})
var t := 0.0
var n := 0
var hold := 0   # Bildnummer beim Laden: Der Spiegel wartet, bis der neue Himmel fertig ist


## Die Instrumente hinter dem Lenkrad
class Dial:
	extends Control
	var big: Font = load("res://font/barlow-condensed-latin-700-italic.woff2")
	var mid: Font = load("res://font/barlow-condensed-latin-600-italic.woff2")
	var rpm := 0.0
	var gear := 1
	var p: Game.Ent

	func _put(f: Font, c: Vector2, s: String, size_: int, col: Color) -> void:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
		draw_string(f, Vector2(c.x - w / 2.0, c.y + size_ * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, col)

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 768, 384), Color("090a0c"))
		if not p:
			return
		var c := Vector2(384, 214)
		var a0 := PI * 0.8
		var a1 := PI * 2.2
		draw_arc(c, 158, a0, a1, 64, Color("2b2d31"), 9.0, true)
		draw_arc(c, 158, lerpf(a0, a1, 0.86), a1, 16, Color("d8402c"), 9.0, true)
		for i in 9:
			var d := Vector2.from_angle(lerpf(a0, a1, i / 8.0))
			var col := Color("ff7a62") if i > 6 else Color("f4efe4")
			draw_line(c + d * 163, c + d * 143, col, 5.0, true)
			_put(mid, c + d * 121, str(i), 29, col)
		var q := Vector2.from_angle(lerpf(a0, a1, rpm))
		draw_line(c + q * 92, c + q * 154, Color("ff5a36"), 9.0, true)
		_put(big, c + Vector2(-4, 2), str(roundi(p.v * 3.6)), 108, Color("fbf6ea"))
		_put(mid, c + Vector2(0, 66), "km/h", 28, Color("a9a69d"))
		_put(big, c + Vector2(0, 118), str(gear), 48, Color("e9b872"))
		var z := 1.0 - p.dmg
		_col(92, p.boost, T.t("TURBO"), Color("fff1cf") if p.boosting else Color("a9a69d"), Color("fff1cf") if p.boosting else Color("e9b872"))
		_col(676, z, T.t("ZUSTAND"), Color("ff7a62") if z < 0.4 else Color("a9a69d"), Color("ff5a36") if z < 0.4 else Color("cfd3d8"))

	func _col(x: float, v: float, name_: String, col: Color, fill: Color) -> void:
		for i in 12:
			var w := 78 - i * 1.5
			draw_rect(Rect2(x - w / 2.0, 300 - i * 18, w, 12), fill if i / 12.0 < v - 0.01 else Color("24262a"))
		_put(mid, Vector2(x, 338), name_, 29, col)


func _init() -> void:
	gauges.size = Vector2i(768, 384)
	gauges.disable_3d = true
	gauges.render_target_update_mode = SubViewport.UPDATE_DISABLED
	dial.size = Vector2(768, 384)
	gauges.add_child(dial)
	add_child(gauges)
	rear.size = Vector2i(448, 128)
	rear.use_hdr_2d = true
	rear.msaa_3d = Viewport.MSAA_2X
	rear.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rear_cam.fov = 17.0
	rear_cam.near = 0.5
	rear_cam.far = 1600.0
	rear_cam.cull_mask = 1   # ohne das eigene Auto (Ebene 2)
	rear.add_child(rear_cam)
	add_child(rear)
	glass.set_shader_parameter("pic", rear.get_texture())
	_build(Car.data.cockpit, self, true)


func _build(e: Dictionary, parent: Node3D, root := false) -> void:
	var o: Node3D = self if root else (MeshInstance3D.new() if e.has("g") else Node3D.new())
	if not root:
		var m: Array = e.t
		o.transform = Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14]))
		parent.add_child(o)
	if e.has("g"):
		var mi: MeshInstance3D = o
		mi.mesh = World.geometry(Car.data.bytes, e.g)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match e.get("k", ""):
			"screen":
				mi.material_override = World.mat("screen", {"pic": gauges.get_texture()})
			"glass":
				mi.material_override = glass
			_:
				mi.material_override = World.mat("cockpit", {"tint": World.v3(e.c), "rough": e.r, "metal": e.m})
	match e.n:
		"wheel": wheel = o
		"wrist": wrist = o
		"arm": arm = o
		"mirror": mirror = o
	for c: Dictionary in e.ch:
		_build(c, o)


## eigenes Bild für den Spiegel: gleicher Himmel, aber ohne Belichtung, die kommt erst im Hauptbild dazu
func setup(world: World) -> void:
	var env: Environment = world.env.duplicate()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.adjustment_enabled = false
	rear_cam.environment = env


func update(g: Game, real: float, tall: bool) -> void:
	var p := g.p
	t += real
	wheel.rotation.z = p.st_s * 0.95 + (-p.psi * 0.6 if p.drift else 0.0)
	var k := p.v / 77.0
	position = Vector3(sin(t * 61.0) * 0.0006 * k, (sin(t * 47.0) + sin(t * 80.0)) * 0.0008 * k + p.scrape * sin(t * 141.0) * 0.002, 0)
	mirror.position.x = 0.20 if tall else -0.02
	mirror.rotation.y = -0.14 if tall else -0.32
	var at := global_transform.affine_inverse() * wrist.global_position
	arm.transform = Transform3D(Basis(Quaternion(Vector3.BACK, (Vector3(0.06, 0.44, -0.28) - at).normalized())), at)
	# Gang und Drehzahl
	var lim := [0.0, 14.0, 25.0, 38.0, 52.0, 66.0, 112.0]
	var i := 1
	while i < 6 and p.v > lim[i]:
		i += 1
	var lo: float = 0.0 if i == 1 else lim[i - 1] * 0.62
	dial.rpm = Game.damp(dial.rpm, clampf(0.12 + 0.82 * (p.v - lo) / (lim[i] - lo), 0.1, 1.0), 14.0, real)
	n += 1
	if n % 3 == 0:
		dial.gear = i
		dial.p = p
		dial.queue_redraw()
		gauges.render_target_update_mode = SubViewport.UPDATE_ONCE
	if rear_on and n % 2 == 0 and Engine.get_frames_drawn() > hold + 3:
		var c := p.g.global_transform
		rear_cam.look_at_from_position(c * Vector3(0, 1.28, -2.5), c * Vector3(0, 1.0, -14))
		rear.render_target_update_mode = SubViewport.UPDATE_ONCE


func set_rear(on: bool) -> void:
	rear_on = on
	glass.set_shader_parameter("tint", Vector3(0.80, 0.83, 0.86) if on else Vector3.ZERO)
