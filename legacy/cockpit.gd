extends Node3D
## Fahrerraum für die Cockpit-Ansicht: gewölbte Motorhaube, Armaturenbrett mit Kombiinstrument (Tacho und
## Drehzahlmesser laufen mit), Lenkrad, A-Holme, Spiegel und Frontscheibe mit Tönungsband.
## Hängt an der Kamera (Blick nach -Z, Auge im Ursprung). Alles wird ohne Tiefentest und in fester
## Reihenfolge gezeichnet, damit nichts aus der Welt durch das Auto ragt.

const GAUGES := preload("res://cockpit_gauges.gd")
const PRIO_BASE := 40   # weit über der Welt (Standard 0): Cockpit wird immer zuletzt gezeichnet
const DRIVER_OFFSET := 0.40

const SURF_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform vec4 col : source_color = vec4(0.05, 0.05, 0.06, 1.0);
uniform float rough = 0.6;
uniform float metal = 0.0;
uniform float coat = 0.0;
uniform float grain = 0.05;
uniform float lum = 1.0;
uniform vec3 sky = vec3(0.85, 0.80, 0.72);
uniform vec3 horizon = vec3(1.0, 0.82, 0.55);
uniform vec3 ground = vec3(0.18, 0.15, 0.12);
varying vec3 surface_position;
void vertex() {
	surface_position = VERTEX;
}
void fragment() {
	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	vec3 L = normalize(vec3(-0.35, 0.80, 0.45));
	float up = N.y * 0.5 + 0.5;
	vec3 amb = mix(ground, sky, up);
	float dif = max(dot(N, L), 0.0);
	vec3 R = reflect(-V, N);
	float fres = pow(1.0 - max(dot(N, V), 0.0), 4.0);
	// Umgebungsspiegelung: Himmel oben, warmer Horizont, dunkler Boden
	vec3 env = mix(ground * 0.6, horizon, smoothstep(-0.25, 0.05, R.y));
	env = mix(env, sky * 1.25, smoothstep(0.05, 0.65, R.y));
	float n = fract(sin(dot(floor(surface_position.xy * 420.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 c = col.rgb * (1.0 - grain + grain * n);
	vec3 diff = c * (amb * 0.75 + vec3(1.0, 0.92, 0.80) * dif * 0.75);
	vec3 mtl = c * env * 1.15;
	vec3 o = mix(diff, mtl, metal);
	float gl = (1.0 - rough);
	o += env * (0.03 + 0.85 * fres) * coat;
	o += vec3(1.0, 0.95, 0.85) * pow(max(dot(R, L), 0.0), mix(10.0, 140.0, gl)) * gl * (0.25 + 0.9 * coat);
	ALBEDO = o * lum;
}
"""

const TINT_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform vec4 tint : source_color = vec4(0.04, 0.10, 0.18, 1.0);
uniform float strength = 0.22;
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = strength * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.8);
}
"""

const MIRROR_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform float dim = 1.0;
void fragment() {
	vec3 sky = mix(vec3(0.11, 0.16, 0.20), vec3(0.23, 0.29, 0.28), UV.y);
	float depth = max(UV.y - 0.42, 0.0);
	float width = 0.10 + depth * 0.65;
	float road = (1.0 - smoothstep(width, width + 0.16, abs(UV.x - 0.5))) * smoothstep(0.36, 0.54, UV.y);
	vec3 reflection = mix(sky, vec3(0.055, 0.075, 0.085), road);
	ALBEDO = reflection * (0.78 + UV.x * 0.22) * dim;
}
"""

var wheel: Node3D
var gauges: Control
var vp: SubViewport
var _shader: Shader
var _mats: Array = []
var _night := false
var _cluster: Node3D
var _display_material: StandardMaterial3D
var _mirror_mats: Array[ShaderMaterial] = []


func _surf(color: Color, prio: int, rough: float = 0.6, metal: float = 0.0, coat: float = 0.0, _unused: Color = Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("col", color)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("coat", coat)
	m.render_priority = prio + PRIO_BASE
	_mats.append(m)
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

## Elliptical padded trim gives thin pillars a soft silhouette and smooth normals.
func _trim_beam(a: Vector3, b: Vector3, width: float, depth: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	var trim := _mi(mesh, mat, (a + b) * 0.5)
	trim.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	trim.scale = Vector3(width, a.distance_to(b), depth)
	return trim

func _rounded_outline(width: float, height: float, radius: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for corner in 4:
		var angle := float(corner) * PI * 0.5
		var center := Vector2(1 if corner in [0, 3] else -1, 1 if corner in [0, 1] else -1) * Vector2(width * 0.5 - radius, height * 0.5 - radius)
		for step in 7:
			var theta := angle + float(step) / 6 * PI * 0.5
			points.append(center + Vector2(cos(theta), sin(theta)) * radius)
	return points

## A shallow rounded housing and continuous fine rim replace square cut-out borders.
func _instrument_surround(rim: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := _rounded_outline(0.798 if rim else 0.838, 0.278 if rim else 0.308, 0.035 if rim else 0.045)
	var inner := _rounded_outline(0.790 if rim else 0.80, 0.270 if rim else 0.28, 0.031 if rim else 0.035)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		for entry in [[outer[i], 0.0 if rim else 0.03], [outer[j], 0.0 if rim else 0.03], [inner[j], 0.0 if rim else 0.035], [outer[i], 0.0 if rim else 0.03], [inner[j], 0.0 if rim else 0.035], [inner[i], 0.0 if rim else 0.035]]:
			var p: Vector2 = entry[0]
			st.set_normal(Vector3.BACK if rim else Vector3(p.x, p.y, 0.5).normalized())
			st.add_vertex(Vector3(p.x, p.y, entry[1]))
		if not rim:
			# Recess walls: the instrument glass sits behind this moulded opening.
			for entry in [[inner[i], 0.035], [inner[j], 0.035], [inner[j], -0.04], [inner[i], 0.035], [inner[j], -0.04], [inner[i], -0.04]]:
				var p: Vector2 = entry[0]
				st.set_normal(Vector3(-p.x, -p.y, 0.10).normalized())
				st.add_vertex(Vector3(p.x, p.y, entry[1]))
	return st.commit()

## One moulded dashboard surface, including the instrument binnacle and vent deck.
func _dashboard_shell() -> ArrayMesh:
	var rows := [Vector3(-1.25, -0.49, 0), Vector3(-1.15, -0.46, 0.06), Vector3(-1.02, -0.44, 0.24), Vector3(-0.90, -0.43, 0.31), Vector3(-0.83, -0.45, 0.34), Vector3(-0.70, -0.57, 0.24), Vector3(-0.50, -0.70, 0.12), Vector3(-0.25, -1.05, 0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows.size() - 1:
		for column in 40:
			for corner in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				var x := lerpf(-1.38, 1.38, float(column + corner.x) / 40) + DRIVER_OFFSET
				var p: Vector3 = rows[row + corner.y]
				var hump := 1.0 - smoothstep(0.32, 0.56, absf(x))
				st.set_smooth_group(0)
				st.add_vertex(Vector3(x, p.y + p.z * hump, p.x))
	st.generate_normals()
	return st.commit()

## Door tops return into the dashboard instead of ending as separate shelves.
func _door_shell(side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]
	if side < 0: corners.reverse()
	for row in 12:
		for edge in 6:
			for corner in corners:
				var t := float(row + corner.x) / 12
				var inner := lerpf(1.27, 1.38, t)
				var section := [Vector2(inner, -0.48), Vector2(inner + 0.03, -0.45), Vector2(1.50, -0.46), Vector2(1.58, -0.60), Vector2(1.58, -1.20), Vector2(inner, -1.20)]
				var p: Vector2 = section[(edge + corner.y) % 6]
				st.set_smooth_group(0)
				st.add_vertex(Vector3(side * p.x + DRIVER_OFFSET, p.y, lerpf(-1.48, 0.15, t)))
	st.generate_normals()
	return st.commit()

func _pillar_mesh() -> ArrayMesh:
	var outline := _rounded_outline(0.034, 0.018, 0.004)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var p: Vector2 = outline[(i + corner.x) % outline.size()]
			var taper := 1.15 if corner.y == 0 else 1.0
			st.set_normal(Vector3(p.x / 0.034, 0, p.y / 0.018).normalized())
			st.add_vertex(Vector3(p.x * taper, float(corner.y) - 0.5, p.y))
	return st.commit()

func _mirror_lens() -> ArrayMesh:
	return _rounded_face(0.22, 0.11, 0.025)

func _rounded_face(width: float, height: float, radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := _rounded_outline(width, height, radius)
	for i in outline.size():
		for p in [Vector2.ZERO, outline[i], outline[(i + 1) % outline.size()]]:
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(p.x / width + 0.5, 0.5 - p.y / height))
			st.add_vertex(Vector3(p.x, p.y, 0))
	return st.commit()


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
				st.set_smooth_group(0)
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

## Conventional closed steering rim with a restrained geometry budget.
func _steering_rim() -> TorusMesh:
	return _torus(0.168, 0.222, 48, 12)


func build(paint_color: Color) -> void:
	_shader = Shader.new()
	_shader.code = SURF_SHADER
	var paint := _surf(paint_color, 0, 0.22, 0.0, 0.28)
	var dash_m := _surf(Color("354047"), 1, 0.94, 0.0, 0.01)
	var dash_top := _surf(Color("29343b"), 1, 0.96, 0.0, 0.01)
	var visor_m := _surf(Color("29343b"), 2, 0.96, 0.0, 0.01)
	var wheel_m := _surf(Color("29343a"), 4, 0.90, 0.0, 0.02)
	var bezel_m := _surf(Color("38454b"), 2, 0.92, 0.10, 0.0)
	var pillar_m := _surf(Color("343f46"), 5, 0.94, 0.0, 0.01)
	var vent_m := _surf(Color("111b22"), 4, 0.94, 0.0, 0.01)
	var louvre_m := _surf(Color("59636a"), 5, 0.96, 0.0, 0.0)
	var black_m := _surf(Color(0.02, 0.02, 0.024), 1, 0.8)

	# Motorhaube
	var hood := _hood_mesh()
	hood.surface_set_material(0, paint)
	hood.surface_set_material(1, _surf(paint_color.darkened(0.35), -1, 0.4, 0.0, 0.1))
	var hmi := MeshInstance3D.new()
	hmi.mesh = hood
	hmi.position.x = DRIVER_OFFSET
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hmi)
	# Wasserkasten, Scheibenwischer
	_box(Vector3(2.3, 0.03, 0.16), black_m, Vector3(DRIVER_OFFSET, -0.495, -1.10))
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.62, 0.012, 0.02), black_m, Vector3(sx * 0.32 - 0.06 + DRIVER_OFFSET, -0.485, -1.10 - 0.04), Vector3(0, sx * 0.10, 0))
	# Armaturenbrett
	_mi(_dashboard_shell(), dash_top, Vector3.ZERO).name = "DashboardShell"
	# Instrumentenhaube über dem Kombiinstrument
	var visor := _mi(_instrument_surround(false), visor_m, Vector3(0, -0.39, -0.82), Vector3(-0.12, 0, 0))
	visor.name = "InstrumentRecess"
	# Kombiinstrument als Textur aus einem SubViewport
	vp = SubViewport.new()
	vp.size = Vector2i(768, 256)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	gauges = GAUGES.new()
	vp.add_child(gauges)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.78, 0.26)
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = vp.get_texture()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.no_depth_test = true
	gm.render_priority = 3 + PRIO_BASE
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_display_material = gm
	var display := _mi(qm, gm, Vector3(0, -0.39, -0.855), Vector3(-0.12, 0, 0))
	display.name = "InstrumentGlass"
	# Chromrahmen um das Kombiinstrument
	var bez := Node3D.new()
	bez.position = Vector3(0, -0.39, -0.855)
	bez.rotation = Vector3(-0.12, 0, 0)
	add_child(bez)
	var rim := MeshInstance3D.new()
	rim.mesh = _instrument_surround(true)
	rim.material_override = bezel_m
	rim.position.z = 0.004
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bez.add_child(rim)
	_cluster = Node3D.new()
	_cluster.name = "InstrumentPod"
	_cluster.position = Vector3(0, -0.39, -0.82)
	add_child(_cluster)
	for item in [visor, display, bez]:
		remove_child(item)
		item.position -= _cluster.position
		_cluster.add_child(item)
	_cluster.position.y += 0.11
	# Lüftungsdüsen
	for sx in [-1.0, 1.0]:
		for off in [0.70]:
			var vx: float = -off if sx < 0 else 0.95
			var vn := Node3D.new()
			vn.position = Vector3(vx, -0.49, -0.78)
			vn.rotation = Vector3(-0.75, 0, 0)
			add_child(vn)
			var housing := MeshInstance3D.new()
			housing.mesh = _rounded_face(0.20, 0.075, 0.015)
			housing.material_override = visor_m
			housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vn.add_child(housing)
			var vring := MeshInstance3D.new()
			vring.mesh = _rounded_face(0.18, 0.055, 0.008)
			vring.material_override = vent_m
			vring.position = Vector3(0, 0, 0.004)
			vring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vn.add_child(vring)
			for k in [-0.018, 0.0, 0.018]:
				_box_in(vn, Vector3(0.16, 0.004, 0.007), louvre_m, Vector3(0, k, 0.009))
	# Zierleisten: Chromkante an der Armaturenbrettvorderkante, roter Akzentstrich
	# rote Ziernaht auf dem Armaturenbrett
	# Türverkleidungen mit Griffleiste, damit an den unteren Ecken nichts durchscheint
	for sx in [-1.0, 1.0]:
		_mi(_door_shell(sx), dash_m, Vector3.ZERO).name = "DoorShellLeft" if sx < 0 else "DoorShellRight"
	# Lenkrad: Kranz, drei Speichen, Nabe mit rotem Ring
	var tilt := Node3D.new()
	tilt.position = Vector3(0, -0.59, -0.93)
	tilt.rotation = Vector3(1.13, 0, 0)
	add_child(tilt)
	wheel = Node3D.new()
	tilt.add_child(wheel)
	var wheel_rim := MeshInstance3D.new()
	wheel_rim.name = "SteeringRim"
	wheel_rim.mesh = _steering_rim()
	wheel_rim.material_override = wheel_m
	wheel_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(wheel_rim)
	var spoke_h := BoxMesh.new()
	spoke_h.size = Vector3(0.15, 0.020, 0.035)
	for sx in [-1.0, 1.0]:
		var sp := MeshInstance3D.new()
		sp.mesh = spoke_h
		sp.material_override = wheel_m
		sp.position = Vector3(sx * 0.105, 0, 0.0)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.add_child(sp)
		_box_in(wheel, Vector3(0.075, 0.005, 0.012), bezel_m, Vector3(sx * 0.12, 0.012, 0))
	var spoke_v := BoxMesh.new()
	spoke_v.size = Vector3(0.06, 0.026, 0.13)
	var spb := MeshInstance3D.new()
	spb.mesh = spoke_v
	spb.material_override = wheel_m
	spb.position = Vector3(0, 0, 0.09)
	spb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(spb)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.060
	hub.bottom_radius = 0.070
	hub.height = 0.05
	hub.radial_segments = 24
	var hubm := MeshInstance3D.new()
	hubm.mesh = hub
	hubm.material_override = wheel_m
	hubm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(hubm)
	# Brüstung: gepolsterte Fensterkante mit Chromleiste
	# 12-Uhr-Markierung am Kranz
	# A-Holme mit Zierleiste und Dachkante
	for sx in [-1.0, 1.0]:
		var lower := Vector3(sx * 1.30 + DRIVER_OFFSET, -0.46, -0.92)
		var upper := Vector3(sx * 0.96 + DRIVER_OFFSET, 1.0, -1.15)
		var pillar := _mi(_pillar_mesh(), pillar_m, (lower + upper) * 0.5)
		pillar.quaternion = Quaternion(Vector3.UP, (upper - lower).normalized())
		pillar.scale.y = lower.distance_to(upper)
		pillar.name = "WindshieldPillarLeft" if sx < 0 else "WindshieldPillarRight"
	_box(Vector3(2.5, 0.50, 0.24), pillar_m, Vector3(DRIVER_OFFSET, 0.99, -0.90))
	# Außenspiegel (Gehäuse in Wagenfarbe), Stiele
	for sx in [-1.0, 1.0]:
		var assembly := Node3D.new()
		assembly.name = "ExteriorMirrorLeft" if sx < 0 else "ExteriorMirrorRight"
		add_child(assembly)
		var parts: Array[Node3D] = []
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 16
		sm.rings = 8
		var mx: float = sx * 1.79 + DRIVER_OFFSET
		assembly.position = Vector3(mx, -0.31, -1.30)
		assembly.rotation.y = -sx * 0.55
		var mh := _mi(sm, paint, Vector3.ZERO)
		mh.scale = Vector3(0.28, 0.17, 0.14)
		parts.append(mh)
				# Spiegelglas: dunkler Verlauf (Himmel/Straße), zum Fahrer gedreht
		var smq := _mirror_lens()
		var smm := ShaderMaterial.new()
		var sms := Shader.new()
		sms.code = MIRROR_SHADER
		smm.shader = sms
		_mirror_mats.append(smm)
		smm.render_priority = 2 + PRIO_BASE
		var glass := _mi(smq, smm, Vector3(0, 0, 0.075))
		glass.name = "Glass"
		parts.append(glass)
		# Fuß am Türblech, Spiegelarm
		_trim_beam(Vector3(sx * 1.50 + DRIVER_OFFSET, -0.46, -1.35), Vector3(mx, -0.34, -1.30), 0.028, 0.028, black_m)
		_box(Vector3(0.08, 0.05, 0.09), black_m, Vector3(sx * 1.50 + DRIVER_OFFSET, -0.46, -1.35))
		for part in parts:
			remove_child(part)
			assembly.add_child(part)
	# Innenspiegel: Gehäuse, Stiel, Glas mit Himmels-Verlauf
	var cap := CapsuleMesh.new()
	cap.radius = 0.026
	cap.height = 0.23
	_mi(cap, visor_m, Vector3(0.12, 0.26, -0.94), Vector3(0, 0, PI * 0.5))
	_box(Vector3(0.014, 0.07, 0.014), black_m, Vector3(0.12, 0.305, -0.96), Vector3(-0.3, 0, 0))
	var gq := QuadMesh.new()
	gq.size = Vector2(0.205, 0.038)
	var gmm := ShaderMaterial.new()
	var gs := Shader.new()
	gs.code = MIRROR_SHADER
	gmm.shader = gs
	_mirror_mats.append(gmm)
	gmm.render_priority = 6 + PRIO_BASE
	_mi(gq, gmm, Vector3(0.12, 0.26, -0.91))
	# Frontscheibe: dunkles Tönungsband oben, läuft nach unten aus
	var tq := QuadMesh.new()
	tq.size = Vector2(6.0, 1.3)
	var tm := ShaderMaterial.new()
	var ts := Shader.new()
	ts.code = TINT_SHADER
	tm.shader = ts
	tm.render_priority = 7 + PRIO_BASE
	_mi(tq, tm, Vector3(0, 0.60, -0.95))
	visible = false
	visibility_changed.connect(_sync_display)
	_sync_display()
	_set_light(false)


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
func update_state(kmh: float, kmh_max: float, steer: float, is_night: bool, braking := false, turbo := false) -> void:
	if is_night != _night:
		_night = is_night
		_set_light(is_night)
	if gauges != null:
		gauges.night = is_night
		gauges.braking = braking
		gauges.turbo = turbo
		gauges.set_values(kmh, kmh_max)
	if wheel != null:
		wheel.rotation.y = lerpf(wheel.rotation.y, clampf(steer, -1, 1) * 1.3, 0.35)


## Tageslicht: warmer Himmel und Horizont; nachts/Regen dunkler und kühl.
func _set_light(dark: bool) -> void:
	var sk := Vector3(0.48, 0.58, 0.70) if dark else Vector3(0.80, 0.88, 0.94)
	var hz := Vector3(0.35, 0.44, 0.54) if dark else Vector3(0.82, 0.85, 0.83)
	var gr := Vector3(0.15, 0.20, 0.25) if dark else Vector3(0.22, 0.26, 0.27)
	for m in _mats:
		m.set_shader_parameter("sky", sk)
		m.set_shader_parameter("horizon", hz)
		m.set_shader_parameter("ground", gr)
		m.set_shader_parameter("lum", 0.85 if dark else 1.0)
	if _display_material != null:
		_display_material.albedo_color = Color(0.82, 0.87, 0.89) if dark else Color.WHITE
	for material in _mirror_mats:
		material.set_shader_parameter("dim", 0.35 if dark else 1.0)

## Keep the cabin visually stable while speed widens the world camera's FOV.
func update_view(fov: float, view: Vector2) -> void:
	var compensation := tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(70) * 0.5)
	scale = Vector3(compensation, compensation, 1)
	if _cluster != null:
		_cluster.scale = Vector3.ONE * clampf(view.x / maxf(view.y, 1) / 0.75, 0.68, 1.0)

func _sync_display() -> void:
	if vp != null:
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
