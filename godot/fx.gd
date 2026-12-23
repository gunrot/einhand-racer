class_name Fx
extends Node3D
## Effekte: Rauch, Funken, Reifenspuren, Bodenschatten, Turboflammen.

const N := 600
const NS := 500
var _pos: PackedVector3Array
var _vel: PackedVector3Array
var _t: PackedFloat32Array
var _l: PackedFloat32Array
var _s0: PackedFloat32Array
var _s1: PackedFloat32Array
var _g: PackedFloat32Array
var _r: PackedVector2Array
var _c: PackedColorArray
var _i := 0
var _mm := MultiMesh.new()
var _buf: PackedFloat32Array
var _sk := MultiMesh.new()
var _si := 0
var _last := [null, null]


func _init() -> void:
	for a: Variant in [_pos, _vel, _t, _l, _s0, _s1, _g, _r, _c]:
		pass
	_pos.resize(N)
	_vel.resize(N)
	_t.resize(N)
	_t.fill(1.0)
	_l.resize(N)
	_l.fill(1.0)
	_s0.resize(N)
	_s1.resize(N)
	_g.resize(N)
	_r.resize(N)
	_c.resize(N)
	_buf.resize(N * 16)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = q
	_mm.instance_count = N
	_mm.visible_instance_count = 0
	_add(_mm, "particle", 2)
	var p := PlaneMesh.new()
	p.size = Vector2(1, 1)
	_sk.transform_format = MultiMesh.TRANSFORM_3D
	_sk.use_colors = true
	_sk.mesh = p
	_sk.instance_count = NS
	for i in NS:
		_sk.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
	_add(_sk, "skid", 0)


func _add(m: MultiMesh, sh: String, prio: int) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.material_override = World.mat(sh)
	n.material_override.render_priority = prio
	n.custom_aabb = AABB(Vector3(-20000, -20000, -20000), Vector3(40000, 40000, 40000))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## Farbe mit a > 0 = Rauch (Deckkraft), a < 0 = Funke (Leuchtkraft)
func add(pos: Vector3, vel: Vector3, life: float, s0: float, s1: float, c: Color, grav := 0.0) -> void:
	_i = (_i + 1) % N
	_pos[_i] = pos
	_vel[_i] = vel
	_t[_i] = 0.0
	_l[_i] = life
	_s0[_i] = s0
	_s1[_i] = s1
	_g[_i] = grav
	_r[_i] = Vector2(randf(), randf() - 0.5)
	_c[_i] = c


func smoke(pos: Vector3, vx: float, vz: float, k := 1.0, dark := false) -> void:
	var c := 0.05 + randf() * 0.04 if dark else 0.55
	add(pos, Vector3(vx + (randf() - 0.5) * 2.0, 0.7 + randf() * 1.3, vz + (randf() - 0.5) * 2.0), 1.6 if dark else 1.1, 0.35, 2.0 + randf() * 1.5, Color(c * 1.1, c, c * 0.95, 0.42 * k + (0.3 if dark else 0.0)), -0.2)


func sparks(pos: Vector3, vel: Vector3, n := 6) -> void:
	for i in n:
		add(pos, vel + Vector3((randf() - 0.5) * 13.0, randf() * 6.0, (randf() - 0.5) * 13.0), 0.25 + randf() * 0.55, 0.028, 0.012, Color(1, 0.52, 0.16, -9), 14.0)


func update(dt: float) -> void:
	var k := 0
	var f := exp(-1.8 * dt)
	for i in N:
		var tt := _t[i]
		if tt >= 1.0:
			continue
		tt += dt / _l[i]
		_t[i] = tt
		if tt >= 1.0:
			continue
		var c := _c[i]
		var v := _vel[i]
		v.y -= _g[i] * dt
		if c.a > 0.0:
			v.x *= f
			v.z *= f
		_vel[i] = v
		var q := _pos[i] + v * dt
		_pos[i] = q
		# Spalten der Matrix tragen Daten: x = Tempo, y = (Größe, Drehung, Drehsinn), z = Alter
		var o := k * 16
		_buf[o] = v.x
		_buf[o + 1] = lerpf(_s0[i], _s1[i], sqrt(tt))
		_buf[o + 2] = tt
		_buf[o + 3] = q.x
		_buf[o + 4] = v.y
		_buf[o + 5] = _r[i].x
		_buf[o + 7] = q.y
		_buf[o + 8] = v.z
		_buf[o + 9] = _r[i].y
		_buf[o + 11] = q.z
		_buf[o + 12] = c.r
		_buf[o + 13] = c.g
		_buf[o + 14] = c.b
		_buf[o + 15] = c.a
		k += 1
	_mm.visible_instance_count = k
	if k:
		_mm.buffer = _buf


func skid(id: int, c: Vector3, side: Vector3, a: float) -> void:
	if a < 0.02:
		_last[id] = null
		return
	if _last[id] != null:
		var d: Vector3 = c - _last[id]
		if d.length_squared() < 0.09:
			return
		_sk.set_instance_transform(_si, Transform3D(Basis(side * 2.0, Vector3.UP, d * 1.08), (c + _last[id]) * 0.5))
		_sk.set_instance_color(_si, Color(0, 0, 0, a))
		_si = (_si + 1) % NS
	_last[id] = c


static var _blob_mat: ShaderMaterial


static func blob() -> MeshInstance3D:
	if not _blob_mat:
		_blob_mat = World.mat("blob")
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(2.7, 5.4)
	m.mesh = p
	m.material_override = _blob_mat
	m.position.y = 0.035
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func flame() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.085
	c.bottom_radius = 0.004
	c.height = 1.0
	c.radial_segments = 14
	c.rings = 6
	c.cap_top = false
	c.cap_bottom = false
	m.mesh = c
	m.rotation.x = PI / 2
	m.material_override = World.mat("flame", {"k": 0.0})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func ring() -> MeshInstance3D:   # Schutzring, läuft mit der Restzeit ab
	var m := MeshInstance3D.new()
	var c := PlaneMesh.new()
	c.size = Vector2(4.6, 7.4)
	m.mesh = c
	m.position.y = 0.07
	m.material_override = World.mat("ring", {"k": 1.0})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	return m
