extends Node3D
## Fahrerraum für die Cockpit-Ansicht: gewölbte Motorhaube, Armaturenbrett mit Kombiinstrument (Tacho und
## Drehzahlmesser laufen mit), Lenkrad, A-Holme, Spiegel und Frontscheibe mit Tönungsband.
## Hängt an der Kamera (Blick nach -Z, Auge im Ursprung). Alles wird ohne Tiefentest und in fester
## Reihenfolge gezeichnet, damit nichts aus der Welt durch das Auto ragt.

const GAUGES := preload("res://cockpit_gauges.gd")

const SURF_SHADER := """
shader_type spatial;
render_mode depth_test_disabled, cull_disabled, diffuse_burley;
uniform vec4 col : source_color = vec4(0.05, 0.05, 0.06, 1.0);
uniform float rough = 0.6;
uniform float metal = 0.0;
uniform vec4 rim_col : source_color = vec4(0.5, 0.6, 0.8, 1.0);
uniform float rim = 0.0;
uniform float grain = 0.06;
void fragment() {
	float n = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = col.rgb * (1.0 - grain + grain * n);
	ROUGHNESS = rough;
	METALLIC = metal;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_col.rgb * f * rim;
}
"""

const TINT_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform vec4 tint : source_color = vec4(0.04, 0.10, 0.18, 1.0);
uniform float strength = 0.6;
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = strength * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.8);
}
"""

const MIRROR_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
void fragment() {
	vec3 sky = mix(vec3(0.09, 0.13, 0.21), vec3(0.20, 0.17, 0.12), smoothstep(0.0, 0.55, UV.y));
	vec3 road = vec3(0.04, 0.04, 0.045);
	ALBEDO = mix(sky, road, smoothstep(0.52, 0.60, UV.y));
}
"""

var wheel: Node3D
var gauges: Control
var vp: SubViewport
var _shader: Shader


func _surf(color: Color, prio: int, rough: float = 0.6, metal: float = 0.0, rim: float = 0.0, rim_col: Color = Color(0.5, 0.6, 0.8)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("col", color)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("rim_col", rim_col)
	m.render_priority = prio
	return m


func _mi(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _box(size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(bm, mat, pos, rot)


## Profil (z, y) entlang der X-Achse ausziehen; weiche Normalen, Endkappen. Profil geschlossen angeben.
func _extrude(profile: Array, x0: float, x1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	var c := Vector2.ZERO
	for p in profile:
		c += p
	c /= float(n)
	var nrm: Array = []
	for i in n:
		var a: Vector2 = profile[(i - 1 + n) % n]
		var b: Vector2 = profile[(i + 1) % n]
		var d := (b - a).normalized()
		var nn := Vector2(-d.y, d.x)
		if nn.dot((profile[i] as Vector2) - c) < 0.0:
			nn = -nn
		nrm.append(nn)
	for i in n:
		var j := (i + 1) % n
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[j]
		var n0: Vector2 = nrm[i]
		var n1: Vector2 = nrm[j]
		var v00 := Vector3(x0, p0.y, p0.x)
		var v01 := Vector3(x1, p0.y, p0.x)
		var v10 := Vector3(x0, p1.y, p1.x)
		var v11 := Vector3(x1, p1.y, p1.x)
		var m0 := Vector3(0, n0.y, n0.x)
		var m1 := Vector3(0, n1.y, n1.x)
		for t in [[v00, m0], [v01, m0], [v11, m1], [v00, m0], [v11, m1], [v10, m1]]:
			st.set_normal(t[1])
			st.add_vertex(t[0])
	for side in [x0, x1]:
		var nx := Vector3(-1.0 if side == x0 else 1.0, 0, 0)
		for i in range(1, n - 1):
			for k in [0, i, i + 1]:
				var p: Vector2 = profile[k]
				st.set_normal(nx)
				st.add_vertex(Vector3(side, p.y, p.x))
	return st.commit()


func _hood_y(x: float, t: float, hw: float) -> float:
	var u := x / hw
	var base := -0.50 - 0.17 * t
	var crown := 0.06 * (1.0 - u * u)
	var humps := 0.05 * exp(-pow((absf(u) - 0.62) / 0.20, 2.0))
	var bulge := 0.035 * exp(-pow(x / 0.28, 2.0)) * smoothstep(0.08, 0.4, t) * (1.0 - smoothstep(0.65, 0.95, t))
	var roll := -0.12 * pow(absf(u), 6.0)
	return base + crown + humps + bulge + roll


func _hood_mesh() -> ArrayMesh:
	var nz := 14
	var nx := 20
	var z0 := -1.08
	var z1 := -3.1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i in nz + 1:
		var t := float(i) / float(nz)
		var hw := lerpf(1.08, 0.84, t)
		var row: Array = []
		for j in nx + 1:
			var x := lerpf(-hw, hw, float(j) / float(nx))
			row.append(Vector3(x, _hood_y(x, t, hw), lerpf(z0, z1, t)))
		pts.append(row)
	for i in nz:
		for j in nx:
			var a: Vector3 = pts[i][j]
			var b: Vector3 = pts[i][j + 1]
			var c: Vector3 = pts[i + 1][j + 1]
			var d: Vector3 = pts[i + 1][j]
			for v in [a, d, c, a, c, b]:
				st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	# Seitenwände, damit unter der Haubenkante nichts durchscheint
	var sw := SurfaceTool.new()
	sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nz:
		for side in [0, nx]:
			var a: Vector3 = pts[i][side]
			var b: Vector3 = pts[i + 1][side]
			var a2 := a + Vector3(0, -0.45, 0)
			var b2 := b + Vector3(0, -0.45, 0)
			for v in [a, a2, b2, a, b2, b]:
				sw.set_normal(Vector3(-1.0 if side == 0 else 1.0, 0, 0))
				sw.add_vertex(v)
	sw.commit(mesh)
	return mesh


func _torus(inner: float, outer: float, rings: int, segs: int) -> TorusMesh:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = rings
	tm.ring_segments = segs
	return tm


func build(paint_color: Color) -> void:
	_shader = Shader.new()
	_shader.code = SURF_SHADER
	var paint := _surf(paint_color, 0, 0.30, 0.25, 0.22, Color(0.95, 0.80, 0.60))
	var dash_m := _surf(Color(0.04, 0.04, 0.05), 1, 0.75, 0.0, 0.08, Color(0.45, 0.50, 0.65))
	var dash_top := _surf(Color(0.035, 0.035, 0.04), 1, 0.55, 0.0, 0.05, Color(0.55, 0.60, 0.75))
	var visor_m := _surf(Color(0.03, 0.03, 0.04), 2, 0.6, 0.0, 0.10, Color(0.5, 0.55, 0.7))
	var wheel_m := _surf(Color(0.03, 0.03, 0.035), 4, 0.45, 0.0, 0.30, Color(0.55, 0.60, 0.75))
	var metal_m := _surf(Color(0.62, 0.64, 0.68), 4, 0.30, 0.9, 0.2, Color(0.8, 0.85, 1.0))
	var accent_m := _surf(Color(0.85, 0.08, 0.05), 4, 0.4, 0.2)
	var pillar_m := _surf(Color(0.04, 0.04, 0.05), 5, 0.65, 0.0, 0.10, Color(0.5, 0.55, 0.7))
	var black_m := _surf(Color(0.01, 0.01, 0.012), 1, 0.8)

	# Motorhaube
	_mi(_hood_mesh(), paint, Vector3.ZERO)
	# Wasserkasten, Scheibenwischer
	_box(Vector3(2.3, 0.03, 0.16), black_m, Vector3(0, -0.495, -1.10))
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.62, 0.012, 0.02), black_m, Vector3(sx * 0.32 - 0.06, -0.485, -1.10 - 0.04), Vector3(0, sx * 0.10, 0))
	# Armaturenbrett
	var dash_prof: Array = [Vector2(-0.28, -0.85), Vector2(-0.28, -0.66), Vector2(-0.36, -0.60), Vector2(-0.55, -0.566), Vector2(-0.85, -0.546), Vector2(-1.02, -0.52), Vector2(-1.08, -0.495), Vector2(-1.13, -0.52), Vector2(-1.13, -0.85)]
	_mi(_extrude(dash_prof, -1.32, 1.32), dash_top, Vector3.ZERO)
	# Instrumentenhaube über dem Kombiinstrument
	var visor_prof: Array = [Vector2(-0.58, -0.52), Vector2(-0.58, -0.43), Vector2(-0.66, -0.355), Vector2(-0.80, -0.325), Vector2(-0.95, -0.345), Vector2(-1.00, -0.40), Vector2(-1.00, -0.52)]
	_mi(_extrude(visor_prof, -0.40, 0.40), visor_m, Vector3.ZERO)
	# Kombiinstrument als Textur aus einem SubViewport
	vp = SubViewport.new()
	vp.size = Vector2i(768, 256)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	gauges = GAUGES.new()
	vp.add_child(gauges)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.62, 0.207)
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = vp.get_texture()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.no_depth_test = true
	gm.render_priority = 3
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mi(qm, gm, Vector3(0, -0.43, -0.74), Vector3(-0.62, 0, 0))
	# Lüftungsdüsen
	for sx in [-1.0, 1.0]:
		for off in [0.62, 1.00]:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.065
			cm.bottom_radius = 0.065
			cm.height = 0.03
			var vx: float = sx * off
			_mi(cm, metal_m, Vector3(vx, -0.575, -0.62), Vector3(PI * 0.5 - 0.55, 0, 0))
			var cm2 := CylinderMesh.new()
			cm2.top_radius = 0.048
			cm2.bottom_radius = 0.048
			cm2.height = 0.034
			_mi(cm2, _surf(Color(0.10, 0.10, 0.12), 4, 0.5), Vector3(vx, -0.572, -0.625), Vector3(PI * 0.5 - 0.55, 0, 0))
	# Zierleisten: Chromkante an der Armaturenbrettvorderkante, roter Akzentstrich
	_box(Vector3(2.2, 0.008, 0.012), accent_m, Vector3(0, -0.585, -0.50), Vector3(0.06, 0, 0))
	# Türverkleidungen mit Griffleiste, damit an den unteren Ecken nichts durchscheint
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.16, 0.70, 1.30), dash_m, Vector3(sx * 1.45, -0.72, -0.55), Vector3(0, 0, sx * 0.30))
		_box(Vector3(0.03, 0.04, 0.9), metal_m, Vector3(sx * 1.37, -0.50, -0.55), Vector3(0, 0, sx * 0.30))
	# Lenkrad: Kranz, drei Speichen, Nabe mit rotem Ring
	var tilt := Node3D.new()
	tilt.position = Vector3(0, -0.52, -0.56)
	tilt.rotation = Vector3(1.13, 0, 0)
	add_child(tilt)
	wheel = Node3D.new()
	tilt.add_child(wheel)
	var rim := MeshInstance3D.new()
	rim.mesh = _torus(0.168, 0.222, 48, 14)
	rim.material_override = wheel_m
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(rim)
	var spoke_h := BoxMesh.new()
	spoke_h.size = Vector3(0.17, 0.026, 0.055)
	for sx in [-1.0, 1.0]:
		var sp := MeshInstance3D.new()
		sp.mesh = spoke_h
		sp.material_override = metal_m
		sp.position = Vector3(sx * 0.105, 0, 0.0)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.add_child(sp)
	var spoke_v := BoxMesh.new()
	spoke_v.size = Vector3(0.06, 0.026, 0.13)
	var spb := MeshInstance3D.new()
	spb.mesh = spoke_v
	spb.material_override = metal_m
	spb.position = Vector3(0, 0, 0.09)
	spb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(spb)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.075
	hub.bottom_radius = 0.085
	hub.height = 0.05
	var hubm := MeshInstance3D.new()
	hubm.mesh = hub
	hubm.material_override = wheel_m
	hubm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(hubm)
	var ring := MeshInstance3D.new()
	ring.mesh = _torus(0.040, 0.056, 24, 8)
	ring.material_override = accent_m
	ring.position = Vector3(0, 0.03, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(ring)
	# 12-Uhr-Markierung am Kranz
	_box_in(wheel, Vector3(0.025, 0.03, 0.03), accent_m, Vector3(0, 0, -0.195))
	# A-Holme mit Zierleiste und Dachkante
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.04, 0.88, 0.05), pillar_m, Vector3(sx * 1.14, 0.05, -0.85), Vector3(0.45, 0, sx * 0.27))
	_box(Vector3(2.5, 0.04, 0.40), pillar_m, Vector3(0, 0.31, -0.30), Vector3(0.10, 0, 0))
	# Außenspiegel (Gehäuse in Wagenfarbe), Stiele
	for sx in [-1.0, 1.0]:
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		_mi(sm, paint, Vector3(sx * 1.30, -0.16, -1.06)).scale = Vector3(0.15, 0.09, 0.10)
		_box(Vector3(0.10, 0.02, 0.025), black_m, Vector3(sx * 1.26, -0.20, -1.00), Vector3(0, 0, sx * -0.25))
	# Innenspiegel: Gehäuse, Stiel, Glas mit Himmels-Verlauf
	var cap := CapsuleMesh.new()
	cap.radius = 0.022
	cap.height = 0.19
	_mi(cap, black_m, Vector3(0, 0.205, -0.55), Vector3(0, 0, PI * 0.5))
	_box(Vector3(0.018, 0.09, 0.018), black_m, Vector3(0, 0.255, -0.56))
	var gq := QuadMesh.new()
	gq.size = Vector2(0.17, 0.034)
	var gmm := ShaderMaterial.new()
	var gs := Shader.new()
	gs.code = MIRROR_SHADER
	gmm.shader = gs
	gmm.render_priority = 6
	_mi(gq, gmm, Vector3(0, 0.205, -0.522))
	# Frontscheibe: dunkles Tönungsband oben, läuft nach unten aus
	var tq := QuadMesh.new()
	tq.size = Vector2(6.0, 1.3)
	var tm := ShaderMaterial.new()
	var ts := Shader.new()
	ts.code = TINT_SHADER
	tm.shader = ts
	tm.render_priority = 7
	_mi(tq, tm, Vector3(0, 0.60, -0.95))
	visible = false


func _box_in(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Jeden Frame: Tempo für die Instrumente, Lenkeinschlag (-1..1, rechts negativ) fürs Lenkrad.
func update_state(kmh: float, kmh_max: float, steer: float, is_night: bool) -> void:
	if gauges != null:
		gauges.night = is_night
		gauges.set_values(kmh, kmh_max)
	if wheel != null:
		wheel.rotation.y = lerpf(wheel.rotation.y, steer * 1.3, 0.35)
