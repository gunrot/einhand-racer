extends RefCounted
## Alle Grafik wird im Code erzeugt (keine externen Dateien nötig):
## Himmel, Licht, Autos, Straße, Landschaft, Goodies, Rampen.
## Aufruf aus main.gd über: const Gfx := preload("res://gfx.gd")

static var _cache := {}
## Umgebung: 0 = Wald und Berge, 1 = staubige Wüste. Wird in main.gd vor dem Aufbau gesetzt.
static var biome := 1
static var night := false   # Nachtvariante der jeweiligen Umgebung (Mond, Sterne, Scheinwerfer); immer tod == TOD_NIGHT
## Tageszeit: 0 Morgen, 1 Tag, 2 Abend, 3 Nacht. `night` folgt daraus (set_tod), der Rest des Codes fragt weiter nur `night`.
const TOD_MORNING := 0
const TOD_DAY := 1
const TOD_EVENING := 2
const TOD_NIGHT := 3
const TOD_NAMES := ["Morgen", "Tag", "Abend", "Nacht"]
static var tod := TOD_DAY
static var cockpit := false  # Ansicht aus dem Fahrerraum statt Verfolgerkamera (Taste V)
static var rain := false    # Regen in der jeweiligen Umgebung (grauer Himmel, nasse Straße, Regenstriche, Blitze)
const SKY3D_PATH := "res://addons/sky_3d/src/Sky3D.gd"
## Himmel und Licht vom Addon Sky3D (Standard, wenn das Addon vorhanden ist), sonst die eigene Umgebung.
## Debug-Taste F7 wechselt zwischen beiden.
static var sky3d := ResourceLoader.exists(SKY3D_PATH)
## Tageszeit setzen (hält `night` in Takt).
static func set_tod(t: int) -> void:
	tod = clampi(t, TOD_MORNING, TOD_NIGHT)
	night = tod == TOD_NIGHT


## Uhrzeit bei Sky3D passend zur Tageszeit (Morgen 6:35, Tag 14:00, Abend 17:25, Nacht 0:30). Die Uhr läuft nicht:
## die Tageszeit gehört zur Auswahl im Menü und soll sich im Rennen nicht ändern.
static func sky3d_start_time() -> float:
	return [6.6, 14.0, 17.4, 0.5][clampi(tod, 0, 3)]


## Straßenlaternen brennen abends und nachts, die Fenster der Stadt leuchten abends halb und nachts voll.
static func lamps_on() -> bool:
	return tod == TOD_EVENING or tod == TOD_NIGHT


static func window_glow() -> float:
	return 1.0 if night else (0.55 if tod == TOD_EVENING else 0.0)


## Wie stark die Morgen-/Abendstimmung der eigenen Umgebung wirkt (0 = Tag oder Nacht, bei Regen schwächer).
static func dusk_amount() -> float:
	if tod != TOD_MORNING and tod != TOD_EVENING:
		return 0.0
	return 0.5 if rain else 1.0
const Cfg := preload("res://cfg.gd")


# ---------------------------------------------------------------- Material-Helfer
static func mat(color: Color, metallic: float = 0.0, rough: float = 0.7, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	return m


## Gemeinsam genutztes Material (spart Speicher): wird nur einmal angelegt.
static func shared(key: String, color: Color, metallic: float = 0.0, rough: float = 0.7, emit: float = 0.0) -> StandardMaterial3D:
	if not _cache.has(key):
		_cache[key] = mat(color, metallic, rough, emit)
	return _cache[key]


static func _noise_texture() -> ImageTexture:
	if _cache.has("noise_tex"):
		return _cache["noise_tex"]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.05
	n.seed = 7
	var size := 128
	var base := n.get_seamless_image(size, size)
	var grain := RandomNumberGenerator.new()
	grain.seed = 11
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := base.get_pixel(x, y).r            # 0..1
			var g := 0.78 + (v - 0.5) * 0.35 + grain.randf_range(-0.07, 0.07)
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["noise_tex"] = tex
	return tex


## Boden-/Straßenmaterial: graue Rauschtextur, mit `tint` eingefärbt.
static func ground_mat(key: String, tint: Color, uv_scale: Vector2, rough: float = 0.95) -> StandardMaterial3D:
	key = key + "_b%d%s%s" % [biome, "n" if night else "", "r" if rain else ""]
	if _cache.has(key):
		return _cache[key]
	if rain:   # nass: dunkler und glänzend
		tint = Color(tint.r * 0.70, tint.g * 0.70, tint.b * 0.72)
		rough = rough * 0.4
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _noise_texture()
	m.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = rough
	_cache[key] = m
	return m


static func _hazard_texture() -> ImageTexture:
	if _cache.has("hazard_tex"):
		return _cache["hazard_tex"]
	var size := 64
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var stripe := int((x + y) / 16) % 2 == 0
			img.set_pixel(x, y, Color(1.0, 0.78, 0.05) if stripe else Color(0.08, 0.08, 0.08))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["hazard_tex"] = tex
	return tex


static func _rumble_texture() -> ImageTexture:
	if _cache.has("rumble_tex"):
		return _cache["rumble_tex"]
	var img := Image.create(1, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.60, 0.12, 0.10))
	img.set_pixel(0, 1, Color(0.80, 0.80, 0.78))
	var tex := ImageTexture.create_from_image(img)
	_cache["rumble_tex"] = tex
	return tex


static func _wear_mat(seg_l: float) -> StandardMaterial3D:
	if _cache.has("wear_mat"):
		return _cache["wear_mat"]
	var w := 128
	var h := 64
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for x in w:
		var u := float(x) / float(w)
		var a := 0.0
		for lane in [0.1667, 0.5, 0.8333]:
			for off in [-0.067, 0.067]:
				var d := (u - float(lane) - float(off)) / 0.024
				a += exp(-d * d)
		a = clampf(a, 0.0, 1.0) * 0.32
		for y in h:
			img.set_pixel(x, y, Color(0.02, 0.02, 0.02, a * rng.randf_range(0.5, 1.0)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.uv1_scale = Vector3(1.0, seg_l / 5.0, 1.0)
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache["wear_mat"] = m
	return m


static func plane(size: Vector2, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func box(size: Vector3, m: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	return mi


static func cylinder(top_r: float, bottom_r: float, h: float, m: Material, pos: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	return mi


static func sphere(r: float, m: Material, pos: Vector3 = Vector3.ZERO, squash: float = 1.0, segs: int = 12, rings: int = 6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0 * squash
	sm.radial_segments = segs
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	return mi


# ---------------------------------------------------------------- Eigene Körper (flach schattiert)
## Konvexer Körper aus Punkten und Flächen (Indexlisten). Normalen zeigen nach außen.
static func poly(verts: Array, faces: Array, m: Material) -> MeshInstance3D:
	var center := Vector3.ZERO
	for v in verts:
		center += v as Vector3
	center /= float(verts.size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var order: Array = (f as Array).duplicate()
		var a: Vector3 = verts[order[0]]
		var b: Vector3 = verts[order[1]]
		var c: Vector3 = verts[order[2]]
		var n := (b - a).cross(c - a).normalized()
		var centroid := Vector3.ZERO
		for idx in order:
			centroid += verts[idx] as Vector3
		centroid /= float(order.size())
		if n.dot(centroid - center) > 0.0:
			order.reverse()   # Normale zeigt schon nach außen = gegen den Uhrzeigersinn; Godot will im Uhrzeigersinn
		else:
			n = -n            # Normale für die Beleuchtung nach außen drehen
		for k in range(1, order.size() - 1):
			for idx in [order[0], order[k], order[k + 1]]:
				st.set_normal(n)
				st.add_vertex(verts[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	return mi


## Kasten, der oben einen anderen (z. B. kleineren, verschobenen) Querschnitt hat als unten.
static func frustum(by: float, ty: float, bz0: float, bz1: float, bhw: float,
		tz0: float, tz1: float, thw: float, m: Material) -> MeshInstance3D:
	var verts := [
		Vector3(-bhw, by, bz0), Vector3(bhw, by, bz0), Vector3(bhw, by, bz1), Vector3(-bhw, by, bz1),
		Vector3(-thw, ty, tz0), Vector3(thw, ty, tz0), Vector3(thw, ty, tz1), Vector3(-thw, ty, tz1),
	]
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [3, 2, 6, 7], [0, 3, 7, 4], [1, 2, 6, 5]]
	return poly(verts, faces, m)


# ---------------------------------------------------------------- Mesh-Baukasten
## Sammelt Dreiecke (mit Normalen und Vertexfarben) zu einem einzigen Mesh.
class MB:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	## rows: Liste von Ringen (jeder Ring = Liste von Punkten, geschlossen). colors: gleiche Form.
	## flat = true: Kanten bleiben hart (Felsen), sonst glatte Schattierung.
	func add_grid(rows: Array, colors: Array, flat: bool = false, closed: bool = true, center_override: Vector3 = Vector3.INF) -> void:
		var nr := rows.size()
		var nc := (rows[0] as Array).size()
		var ncq := nc if closed else nc - 1   # Zahl der Vierecke je Ring
		var mid := nr / 2
		var center := Vector3.ZERO
		for p in rows[mid]:
			center += p as Vector3
		center /= float(nc)
		if center_override != Vector3.INF:
			center = center_override
		# Ausrichtung an einer Stelle prüfen, die nicht entartet ist (doppelte Ringe/Punkte erlaubt)
		var oi := mid
		for i0 in range(nr - 1):
			var ii := (mid + i0) % (nr - 1)
			if ((rows[ii + 1][0] as Vector3) - (rows[ii][0] as Vector3)).length() > 1e-4 and ((rows[ii][1] as Vector3) - (rows[ii][0] as Vector3)).length() > 1e-4:
				oi = ii
				break
		var a: Vector3 = rows[oi][0]
		var b: Vector3 = rows[oi + 1][0]
		var c: Vector3 = rows[oi + 1][1]
		# s = +1: (a,b,c) läuft gegen den Uhrzeigersinn von außen gesehen (Godot will im Uhrzeigersinn)
		var s := 1.0 if (b - a).cross(c - a).dot(a - center) > 0.0 else -1.0
		var base := verts.size()
		var acc := PackedVector3Array()
		acc.resize(nr * nc)
		for i in range(nr - 1):
			for j in range(ncq):
				var j1 := (j + 1) % nc
				var p00: Vector3 = rows[i][j]
				var p01: Vector3 = rows[i][j1]
				var p10: Vector3 = rows[i + 1][j]
				var p11: Vector3 = rows[i + 1][j1]
				var n1 := (p10 - p00).cross(p11 - p00) * s
				var n2 := (p11 - p00).cross(p01 - p00) * s
				if flat:
					_tri(p00, p11, p10, n1, colors[i][j], colors[i + 1][j1], colors[i + 1][j], s)
					_tri(p00, p01, p11, n2, colors[i][j], colors[i][j1], colors[i + 1][j1], s)
				else:
					acc[i * nc + j] += n1 + n2
					acc[(i + 1) * nc + j] += n1
					acc[(i + 1) * nc + j1] += n1 + n2
					acc[i * nc + j1] += n2
		if flat:
			return
		for i in range(nr):
			for j in range(nc):
				verts.append(rows[i][j])
				norms.append(acc[i * nc + j].normalized())
				cols.append(colors[i][j])
		for i in range(nr - 1):
			for j in range(ncq):
				var j1 := (j + 1) % nc
				var q00 := base + i * nc + j
				var q01 := base + i * nc + j1
				var q10 := base + (i + 1) * nc + j
				var q11 := base + (i + 1) * nc + j1
				if s > 0.0:
					idx.append_array([q00, q11, q10, q00, q01, q11])
				else:
					idx.append_array([q00, q10, q11, q00, q11, q01])

	func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color, s: float) -> void:
		var base := verts.size()
		var nn := n.normalized()
		var col := Color((ca.r + cb.r + cc.r) / 3.0, (ca.g + cb.g + cc.g) / 3.0, (ca.b + cb.b + cc.b) / 3.0)
		if s > 0.0:
			verts.append_array([a, b, c])
		else:
			verts.append_array([a, c, b])
		for k in 3:
			norms.append(nn)
			cols.append(col)
		idx.append_array([base, base + 1, base + 2])

	func build() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m


## Weiche Zwischenwerte aus Stützpunkten [[t, wert], ...].
static func _interp(keys: Array, t: float) -> float:
	if t <= (keys[0] as Array)[0]:
		return (keys[0] as Array)[1]
	for i in range(1, keys.size()):
		var kb: Array = keys[i]
		if t <= kb[0]:
			var ka: Array = keys[i - 1]
			var u: float = (t - float(ka[0])) / (float(kb[0]) - float(ka[0]))
			u = u * u * (3.0 - 2.0 * u)
			return lerpf(float(ka[1]), float(kb[1]), u)
	return (keys[keys.size() - 1] as Array)[1]


static func _interp_lin(keys: Array, t: float) -> float:
	if t <= (keys[0] as Array)[0]:
		return (keys[0] as Array)[1]
	for i in range(1, keys.size()):
		var kb: Array = keys[i]
		if t <= kb[0]:
			var ka: Array = keys[i - 1]
			var u: float = (t - float(ka[0])) / (float(kb[0]) - float(ka[0]))
			return lerpf(float(ka[1]), float(kb[1]), u)
	return (keys[keys.size() - 1] as Array)[1]


## Karosserie-Körper: Querschnitte (abgerundete Rechtecke) entlang der Fahrzeuglänge.
## p: z0, z1, top, bot (Stützpunkte über t=0..1), w (halbe Breite), wpow (Rundung der Enden),
## n (2 = Ellipse, größer = kantiger), colfn (optional: Color(t, sn, y)).
static func _loft(mb: MB, p: Dictionary) -> void:
	var z0: float = p["z0"]
	var z1: float = p["z1"]
	var top: Array = p["top"]
	var bot: Array = p["bot"]
	var w: float = p["w"]
	var wpow: float = p.get("wpow", 3.0)
	var wexp: float = p.get("wexp", 0.45)
	var n: float = p.get("n", 3.0)
	var stations: int = p.get("stations", 18)
	var ncols: int = p.get("cols", 24)
	var colfn: Callable = p.get("colfn", Callable())
	var rows := []
	var colrows := []
	for s in range(stations + 1):
		var t := float(s) / float(stations)
		var z := lerpf(z0, z1, t)
		var wt := w * pow(maxf(0.0, 1.0 - pow(absf(2.0 * t - 1.0), wpow)), wexp)
		var yt := _interp(top, t)
		var yb := _interp(bot, t)
		var yc := (yt + yb) * 0.5
		var hb := maxf((yt - yb) * 0.5, 0.005)
		var ring := []
		var cring := []
		for k in range(ncols):
			var ang := TAU * float(k) / float(ncols)
			var cs := cos(ang)
			var sn := sin(ang)
			var x := wt * signf(cs) * pow(absf(cs), 2.0 / n)
			var y := yc + hb * signf(sn) * pow(absf(sn), 2.0 / n)
			ring.append(Vector3(x, y, z))
			cring.append(colfn.call(t, sn, y) if colfn.is_valid() else Color.WHITE)
		rows.append(ring)
		colrows.append(cring)
	mb.add_grid(rows, colrows)


# ---------------------------------------------------------------- Autos
const PAINT_SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(1.0);
void fragment() {
	vec3 vc = COLOR.rgb;
	// Scheiben sind in den Vertexfarben dunkelblau codiert: dort glänzt es wie Glas
	float gl = smoothstep(0.025, 0.07, vc.b - vc.r);
	vec3 paint = base_color * vc;
	vec3 glass = vc * 0.9;
	ALBEDO = mix(paint, glass, gl);
	METALLIC = mix(0.12, 0.15, gl);
	ROUGHNESS = mix(0.50, 0.42, gl);
	CLEARCOAT = 0.35 * (1.0 - gl);
	CLEARCOAT_ROUGHNESS = 0.15;
	// Flachwinkel-Reflexion: Scheiben und Lack bekommen einen hellen Rand
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.30, 0.34, 0.40) * fr * mix(0.05, 0.04, gl);
}
"""

static func _paint_mat(color: Color) -> Material:
	var key := "paint2_%s" % color.to_html()
	if _cache.has(key):
		return _cache[key]
	# Alle Lackfarben teilen EIN Shader-Objekt (nur der Parameter base_color unterscheidet sich): ein eigenes Shader-Objekt
	# je Farbe wurde jeweils neu übersetzt, das gab einen Ruckler, sobald eine neue Farbe zum ersten Mal im Bild war.
	if not _cache.has("paint_shader"):
		var sh0 := Shader.new()
		sh0.code = PAINT_SHADER
		_cache["paint_shader"] = sh0
		var gsh0 := Shader.new()
		gsh0.code = PAINT_SHADER.replace("shader_type spatial;", "shader_type spatial;\nrender_mode blend_mix, depth_draw_opaque;\nuniform float alpha = 1.0;").replace("ROUGHNESS = mix(0.50, 0.42, gl);", "ROUGHNESS = mix(0.50, 0.42, gl);\n\tALPHA = alpha;")
		_cache["paint_shader_ghost"] = gsh0
	var m := ShaderMaterial.new()
	m.shader = _cache["paint_shader"]
	m.set_shader_parameter("base_color", color)
	# Variante für den Geist-Modus (durchsichtig), wird von main.gd bei Bedarf eingesetzt
	var gm := ShaderMaterial.new()
	gm.shader = _cache["paint_shader_ghost"]
	gm.set_shader_parameter("base_color", color)
	gm.set_shader_parameter("alpha", 0.35)
	m.set_meta("ghost", gm)
	_cache[key] = m
	return m


static func _body_col(t: float, sn: float, _y: float) -> Color:
	var sill := smoothstep(-0.45, -0.85, sn)
	var ends := smoothstep(0.10, 0.03, t) + smoothstep(0.90, 0.97, t)
	var d := clampf(maxf(sill, ends * (1.0 if sn < 0.15 else 0.0)), 0.0, 1.0)
	return Color.WHITE.lerp(Color(0.12, 0.12, 0.14), d)


static func _cabin_col(t: float, sn: float, _y: float) -> Color:
	var roof := smoothstep(0.66, 0.86, sn) * smoothstep(0.14, 0.28, t) * smoothstep(0.80, 0.70, t)
	return Color(0.05, 0.08, 0.13).lerp(Color.WHITE, roof)


## Karosserie im Low-Poly-Stil: wenige Querschnitte an den Knicklinien der Silhouette, flache
## Schattierung, scharfe Kanten. Fenster sind dunkle Flächen im Blech (Vertexfarbe), keine Aufsätze.
## Stationen: [z, halbe Breite, Unterkante, Höhe Motorhaube/Kofferraum, Dachhöhe, Seitenfenster, Frontscheibe/Heckfenster]
## Wichtig sind die Silhouette, die Proportionen und die Farben, nicht glatte Rundungen.
const WHEEL_Z := 1.22      # Achsabstand: Räder bei z = ±WHEEL_Z
const WHEEL_R := 0.29      # Reifenradius (Mittelpunkt liegt in derselben Höhe)
const ARCH_R := 0.36       # Radausschnitt in der Karosserie


## Parameter einer Station bei beliebigem z (linear zwischen den Nachbarn, Flags vom vorderen Nachbarn).
static func _station_at(sts: Array, z: float) -> Array:
	for i in range(sts.size() - 1):
		var s0: Array = sts[i]
		var s1: Array = sts[i + 1]
		var z0: float = s0[0]
		var z1: float = s1[0]
		if z >= z0 and z <= z1 and z1 > z0:
			var t := (z - z0) / (z1 - z0)
			return [z, lerpf(float(s0[1]), float(s1[1]), t), lerpf(float(s0[2]), float(s1[2]), t),
				lerpf(float(s0[3]), float(s1[3]), t), lerpf(float(s0[4]), float(s1[4]), t), s0[5], s0[6]]
	return sts[sts.size() - 1]


## Halbes Querschnittsprofil (rechte Seite, von der Bodenmitte über die Seite bis zur Dachmitte).
## Rund geführte Punkte; doppelte Punkte ("d") sorgen für scharfe Farbwechsel bei weicher Schattierung.
static func _half_profile(st: Array, y0: float = -1.0) -> Array:
	var wb: float = st[1]
	var yb: float = st[2]
	var dk: float = st[3]
	var rf: float = st[4]
	var gs: float = st[5]
	var gt: float = st[6]
	var gh := maxf(rf - dk, 0.0)
	var k := smoothstep(0.0, 0.10, gh)
	var kx := smoothstep(0.0, 0.012, gh)   # Breite der Scheiben sofort voll, damit der Scheibenrand unten nicht nach innen knickt
	var kt := smoothstep(0.0, 0.45, gh)   # Scheiben unten breit (Ecken nach außen), oben schmaler wie bei einem echten Auto
	var kp := smoothstep(0.0, 0.30, gh)   # eine gemeinsame Größe für Breite UND Höhe der Scheibenkante: sonst macht der A-Pfosten unten einen Haken
	var top := dk + gh
	var hs := maxf(dk - yb, 0.05)
	if y0 < 0.0:
		y0 = yb
	var cl_top := maxf(y0 + maxf(dk - y0, 0.05) * 0.42 + 0.002, yb + hs * 0.42 + 0.002)   # Sockelband, am Radlauf als gleichmäßige dunkle Leiste um den Ausschnitt
	var white := Color.WHITE
	var glass := Color(0.15, 0.21, 0.29)
	var under := Color(0.07, 0.07, 0.08)
	var clad := Color(0.16, 0.16, 0.18)
	var frame := Color(0.10, 0.10, 0.11)
	var f_s := gs >= 1.5   # Rahmen-Station: nur dort Rahmen, wo sich das jeweilige Glas wirklich ändert
	var f_t := gt >= 1.5
	var gse := gs - 2.0 if gs >= 1.5 else gs
	var gte := gt - 2.0 if gt >= 1.5 else gt
	var fr := white.lerp(frame, gse)
	var gl := white.lerp(frame if f_s else glass, gse)
	var rc := white.lerp(frame if f_t else glass, gte)
	var fr_side := white.lerp(frame, maxf(gse, gte)) if absf(gse - gte) > 0.01 else rc
	if gse > 0.5 and gte > 0.5:
		fr_side = white   # Front-/Heckscheibe und Seitenfenster: dazwischen eine lackierte A-/C-Säule
	var sx := lerpf(0.86, 0.84, k)
	var sy := dk + lerpf(0.015, 0.0, k)
	var pa := Vector2(wb * lerpf(0.76, 0.70, kp), lerpf(dk + 0.055, dk + gh * 0.89, kp))   # Ende des Seitenglases
	var pb := Vector2(wb * lerpf(0.72, 0.645, kp), lerpf(dk + 0.065, dk + gh * 0.94, kp))   # Anfang des Dach-/Frontglases
	var frame_edge := white.lerp(frame, maxf(gse, gte))   # schmale dunkle Dichtung beidseitig der lackierten Säule
	var pts := [
		[0.0, yb, under],
		[wb * 0.80, yb, under],
		[wb * 0.95, yb + hs * 0.08, under],
		[wb * 0.95, yb + hs * 0.08, clad if yb + hs * 0.08 <= cl_top else white],
		[wb * 0.995, yb + hs * 0.25, clad if yb + hs * 0.25 <= cl_top else white],
		[wb, yb + hs * 0.42, clad if yb + hs * 0.42 <= cl_top else white],
		[wb, yb + hs * 0.42, white],
		[wb * 0.985, yb + hs * 0.82, white],
		[wb * 0.95, yb + hs * 0.95, white],
		[wb * sx, sy, white],
		[wb * sx, sy, fr],
		[lerpf(wb * sx, wb * lerpf(0.80, 0.74, kp), 0.09), lerpf(sy, lerpf(dk + 0.045, dk + gh * 0.40, kp), 0.09), fr],
		[lerpf(wb * sx, wb * lerpf(0.80, 0.74, kp), 0.09), lerpf(sy, lerpf(dk + 0.045, dk + gh * 0.40, kp), 0.09), gl],
		[wb * lerpf(0.80, 0.74, kp), lerpf(dk + 0.045, dk + gh * 0.40, kp), gl],
		[wb * lerpf(0.76, 0.70, kp), lerpf(dk + 0.055, dk + gh * 0.89, kp), gl],
		[pa.x, pa.y, frame_edge],
		[lerpf(pa.x, pb.x, 0.22), lerpf(pa.y, pb.y, 0.22), frame_edge],
		[lerpf(pa.x, pb.x, 0.22), lerpf(pa.y, pb.y, 0.22), fr_side],
		[lerpf(pa.x, pb.x, 0.78), lerpf(pa.y, pb.y, 0.78), fr_side],
		[lerpf(pa.x, pb.x, 0.78), lerpf(pa.y, pb.y, 0.78), frame_edge],
		[pb.x, pb.y, frame_edge],
		[pb.x, pb.y, rc],
		[wb * lerpf(0.30, 0.52, kx), lerpf(dk + 0.075, top - 0.008, k), rc],
		[wb * lerpf(0.14, 0.28, kx), lerpf(dk + 0.08, top + 0.012, k), rc],
		[0.0, lerpf(dk + 0.082, top + 0.016, k), rc],
	]
	return pts


## Rundet die Silhouette: zwischen den Stationen werden Zwischenstationen mit weich verlaufenden Werten
## (Breite, Unterkante, Haube, Dach) eingefügt. Doppelte z-Werte bleiben harte Absätze (Scheibenwechsel).
static func _smooth_stations(stations: Array) -> Array:
	var n := stations.size()
	var out: Array = []
	for i in range(n - 1):
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		out.append(a)
		var za: float = a[0]
		var zb: float = b[0]
		var gap := zb - za
		if gap < 0.12:
			continue
		var steps := clampi(int(round(gap / 0.07)), 2, 12)   # dichter unterteilt: Rahmen- und Glaskanten laufen sonst als Polygonzug mit Knicken
		var has_prev := i > 0 and za - float((stations[i - 1] as Array)[0]) > 0.015
		var has_next := i + 2 < n and float((stations[i + 2] as Array)[0]) - zb > 0.015
		for q in range(1, steps):
			var u := float(q) / float(steps)
			var vals := [0.0, 0.0, 0.0, 0.0]
			for k in 4:
				var idx := k + 1
				var p0: float = a[idx]
				var p1: float = b[idx]
				var d := p1 - p0
				var m0 := 0.0
				var m1 := 0.0
				if has_prev:
					var pp: Array = stations[i - 1]
					var dl: float = (p0 - float(pp[idx])) / (za - float(pp[0]))
					var dc := d / gap
					if dl * dc > 0.0:
						m0 = 2.0 * dl * dc / (dl + dc)
				if has_next:
					var pn: Array = stations[i + 2]
					var dr: float = (float(pn[idx]) - p1) / (float(pn[0]) - zb)
					var dc2 := d / gap
					if dr * dc2 > 0.0:
						m1 = 2.0 * dr * dc2 / (dr + dc2)
				var u2 := u * u
				var u3 := u2 * u
				vals[k] = (2.0 * u3 - 3.0 * u2 + 1.0) * p0 + (u3 - 2.0 * u2 + u) * m0 * gap + (-2.0 * u3 + 3.0 * u2) * p1 + (u3 - u2) * m1 * gap
			out.append([lerpf(za, zb, u), vals[0], vals[1], vals[2], vals[3], a[5], a[6]])
	out.append(stations[n - 1])
	return out


## Fensterrahmen entlang der Länge: Wo an einem z-Wert das Glas beginnt oder endet, kommt ein schmales
## dunkles Band (Rahmen/Säule) davor oder dahinter. Rahmen-Stationen tragen Flags + 2.
static func _add_frames(sts: Array) -> Array:
	var out: Array = []
	var n := sts.size()
	var i := 0
	var w := 0.018
	while i < n:
		var a: Array = sts[i]
		if i + 1 < n and absf(float((sts[i + 1] as Array)[0]) - float(a[0])) < 0.015:
			var b: Array = sts[i + 1]
			var sa := float(a[5]) + float(a[6])
			var sb := float(b[5]) + float(b[6])
			if absf(sa - sb) > 0.01 or float(a[5]) != float(b[5]) or float(a[6]) != float(b[6]):
				var z: float = a[0]
				var uf: float = float(a[5])
				if float(a[5]) != float(b[5]):
					uf = maxf(float(a[5]), float(b[5])) + 2.0
				var ut: float = float(a[6])
				if float(a[6]) != float(b[6]):
					ut = maxf(float(a[6]), float(b[6])) + 2.0
				if sb >= sa:   # Glas beginnt: Rahmen dahinter
					var zn := z + w
					if i + 2 < n:
						zn = minf(zn, z + 0.45 * (float((sts[i + 2] as Array)[0]) - z))
					out.append(a)
					out.append([z, b[1], b[2], b[3], b[4], uf, ut])
					var m := _station_at(sts, zn)
					out.append([zn, m[1], m[2], m[3], m[4], uf, ut])
					out.append([zn, m[1], m[2], m[3], m[4], b[5], b[6]])
				else:   # Glas endet: Rahmen davor
					var zp := z - w
					if i > 0:
						zp = maxf(zp, z - 0.45 * (z - float((sts[i - 1] as Array)[0])))
					var m2 := _station_at(sts, zp)
					out.append([zp, m2[1], m2[2], m2[3], m2[4], a[5], a[6]])
					out.append([zp, m2[1], m2[2], m2[3], m2[4], uf, ut])
					out.append([z, a[1], a[2], a[3], a[4], uf, ut])
					out.append(b)
				i += 2
				continue
		out.append(a)
		i += 1
	return out


## Karosserie: runde Querschnitte entlang der Länge, Radausschnitte, Enden als abgerundete Kappen.
## Stationen: [z, halbe Breite, Unterkante, Höhe Motorhaube/Kofferraum, Dachhöhe, Seitenfenster, Front-/Heckscheibe]
static func _car_loft(mb: MB, stations: Array, lid: Array = []) -> void:
	# Zusatzstationen für die Radausschnitte
	var sts: Array = _smooth_stations(stations)
	sts = _add_frames(sts)
	for wz in [-WHEEL_Z, WHEEL_Z]:
		for dz in [-0.36, -0.345, -0.31, -0.25, -0.17, -0.09, 0.0, 0.09, 0.17, 0.25, 0.31, 0.345, 0.36]:
			var z: float = wz + dz
			var near := false
			for s in sts:
				if absf(float(s[0]) - z) < 0.015:
					near = true
			if near:
				continue
			var ns := _station_at(sts, z)
			var at := sts.size()
			for i in sts.size():
				if float(sts[i][0]) > z:
					at = i
					break
			sts.insert(at, ns)
	var rings := []
	var colrings := []
	var hps := []   # Profile je Station, für die Kofferraum-Fugen
	for st in sts:
		var s: Array = (st as Array).duplicate()
		var z: float = s[0]
		var yb: float = s[2]
		for wz in [-WHEEL_Z, WHEEL_Z]:
			var dz := absf(z - float(wz))
			if dz < ARCH_R:
				yb = maxf(yb, WHEEL_R + sqrt(ARCH_R * ARCH_R - dz * dz))
		var y_orig: float = s[2]
		s[2] = minf(yb, float(s[3]) - 0.10)
		var hp := _half_profile(s, y_orig)
		var ring := []
		var cr := []
		for q in hp.size():
			var pt: Array = hp[q]
			ring.append(Vector3(pt[0], pt[1], z))
			cr.append(pt[2])
		for q in range(hp.size() - 2, 0, -1):
			var pt2: Array = hp[q]
			ring.append(Vector3(-float(pt2[0]), pt2[1], z))
			cr.append(pt2[2])
		rings.append(ring)
		colrings.append(cr)
		hps.append([z, hp, float(s[1]), float(s[3])])
	# Abgerundete Enden: Ringe schrumpfen zu einem Punkt
	var caps := [1.0, 0.96, 0.85, 0.65, 0.35]
	var cap_e := 0.10
	var rows := []
	var colrows := []
	for ci in caps.size():
		var r: float = caps[ci]
		var f := pow(maxf(1.0 - pow(r, 2.5), 0.0), 0.4)
		rows.append(_shrink_ring(rings[0], f, (rings[0][0] as Vector3).z - cap_e * r))
		colrows.append(colrings[0])
	for i in rings.size():
		rows.append(rings[i])
		colrows.append(colrings[i])
	for ci in range(caps.size() - 1, -1, -1):
		var r2: float = caps[ci]
		var f2 := pow(maxf(1.0 - pow(r2, 2.5), 0.0), 0.4)
		var last: Array = rings[rings.size() - 1]
		rows.append(_shrink_ring(last, f2, (last[0] as Vector3).z + cap_e * r2))
		colrows.append(colrings[colrings.size() - 1])
	mb.add_grid(rows, colrows)
	if lid.size() == 2:
		_trunk_lid(mb, sts, hps, float(lid[0]), float(lid[1]))


## Kofferraumdeckel: dünne dunkle Fugen quer an der Scharnierkante (z_h) und links/rechts bis zum Heck (z_e),
## dicht über der Karosserie, folgen dem Querschnitt der Station.
static func _trunk_lid(mb: MB, sts: Array, hps: Array, z_h: float, z_e: float) -> void:
	var dark := Color(0.03, 0.03, 0.04)
	var lift := Vector3(0.0, 0.012, 0.0)
	var hw := 0.011
	for sgn in [-1.0, 1.0]:
		var ra := []
		var rb := []
		for e in hps:
			var z: float = e[0]
			if z < z_h or z > z_e:
				continue
			var wb: float = e[2]
			var dk: float = e[3]
			for pt in e[1]:
				if absf(float(pt[0]) - wb * 0.76) < 1e-4 and float(pt[1]) > dk + 0.04:
					var p := Vector3(sgn * float(pt[0]), float(pt[1]), z) + lift
					ra.append(p + Vector3(-sgn * hw, 0.0, 0.0))
					rb.append(p + Vector3(sgn * hw, 0.0, 0.0))
					break
		if ra.size() > 1:
			var cc := []
			for i in ra.size():
				cc.append(dark)
			mb.add_grid([ra, rb], [cc, cc.duplicate()], false, false, Vector3(0, 0.3, (z_h + z_e) * 0.5))
	# Querfuge an der Scharnierkante
	var m := _station_at(sts, z_h)
	var hp := _half_profile(m)
	var wbm: float = m[1]
	var dkm: float = m[3]
	var half := []
	for pt in hp:
		if float(pt[0]) <= wbm * 0.78 + 1e-4 and float(pt[1]) >= dkm + 0.04:
			if half.is_empty() or absf(float(pt[0]) - float((half[half.size() - 1] as Vector2).x)) > 1e-4 or absf(float(pt[1]) - float((half[half.size() - 1] as Vector2).y)) > 1e-4:
				half.append(Vector2(pt[0], pt[1]))
	var full := []
	for i in range(half.size()):
		full.append(Vector2(-(half[i] as Vector2).x, (half[i] as Vector2).y))
	full.reverse()
	for i in range(1, half.size()):
		full.append(half[i])
	var rfa := []
	var rfb := []
	var cf := []
	for v in full:
		var p2 := Vector3((v as Vector2).x, (v as Vector2).y, z_h) + lift
		rfa.append(p2 + Vector3(0, 0, -hw))
		rfb.append(p2 + Vector3(0, 0, hw))
		cf.append(dark)
	if rfa.size() > 1:
		mb.add_grid([rfa, rfb], [cf, cf.duplicate()], false, false, Vector3(0, 0.3, z_h))


static func _shrink_ring(ring: Array, f: float, z: float) -> Array:
	var cy := 0.0
	for p in ring:
		cy += (p as Vector3).y
	cy /= float(ring.size())
	var out := []
	for p in ring:
		var v: Vector3 = p
		out.append(Vector3(v.x * f, cy + (v.y - cy) * f, z))
	return out


## Abgerundeter Quader (Superellipsoid): für den Kastenaufbau des Transporters.
static func _rbox(mb: MB, half: Vector3, c: Vector3, n: float = 8.0) -> void:
	var e := 2.0 / n
	var rows := []
	var cols := []
	var nr := 16
	var nc := 32
	for i in range(nr + 1):
		var phi := -PI * 0.5 + PI * float(i) / float(nr)
		var sp := sin(phi)
		var cp := cos(phi)
		var z := half.z * signf(sp) * pow(absf(sp), e)
		var sc := pow(absf(cp), e)
		var ring := []
		var cring := []
		for j in nc:
			var th := TAU * float(j) / float(nc)
			var ct := cos(th)
			var st := sin(th)
			ring.append(c + Vector3(half.x * sc * signf(ct) * pow(absf(ct), e), half.y * sc * signf(st) * pow(absf(st), e), z))
			cring.append(Color.WHITE)
		rows.append(ring)
		cols.append(cring)
	mb.add_grid(rows, cols)


## Die Formen jeder Fahrzeugart werden einmal berechnet und dann geteilt.
static func _car_meshes(kind: int) -> Array:
	var key := "car_mesh5_%d" % kind
	if _cache.has(key):
		return _cache[key]
	var body := MB.new()
	match kind:
		1:   # Sportwagen: flach, breit, lange Haube, Fließheck
			_car_loft(body, [
				[-1.74, 0.72, 0.30, 0.56, 0.56, 0, 0], [-1.56, 0.90, 0.27, 0.76, 0.76, 0, 0],
				[-1.00, 0.95, 0.26, 0.82, 0.82, 0, 0], [-0.52, 0.95, 0.26, 0.86, 0.86, 0, 0],
				[-0.52, 0.95, 0.26, 0.86, 0.86, 1, 1], [-0.08, 0.95, 0.26, 0.88, 1.22, 1, 1],
				[-0.08, 0.95, 0.26, 0.88, 1.22, 1, 0], [0.62, 0.95, 0.26, 0.90, 1.24, 1, 0],
				[0.62, 0.95, 0.26, 0.90, 1.24, 1, 1], [1.32, 0.95, 0.26, 0.92, 0.92, 1, 1],
				[1.32, 0.95, 0.26, 0.92, 0.92, 0, 0], [1.62, 0.93, 0.27, 0.90, 0.90, 0, 0],
				[1.74, 0.80, 0.32, 0.80, 0.80, 0, 0]], [1.40, 1.66])
		2:   # Transporter: Fahrerhaus vorn, dahinter kommt ein Kasten
			_car_loft(body, [
				[-1.74, 0.74, 0.32, 0.60, 0.60, 0, 0], [-1.56, 0.90, 0.28, 0.84, 0.84, 0, 0],
				[-1.32, 0.92, 0.27, 1.03, 1.03, 0, 0], [-1.32, 0.92, 0.27, 1.03, 1.03, 1, 1],
				[-0.72, 0.92, 0.27, 1.05, 1.92, 1, 1], [-0.72, 0.92, 0.27, 1.05, 1.92, 1, 0],
				[-0.40, 0.92, 0.27, 1.06, 1.92, 1, 0], [-0.40, 0.92, 0.27, 1.06, 1.06, 0, 0],
				[1.62, 0.92, 0.27, 1.06, 1.06, 0, 0], [1.74, 0.84, 0.30, 1.00, 1.00, 0, 0]])
		3:   # Kompaktwagen mit steilem Heck (Fließheck, kurze Haube)
			_car_loft(body, [
				[-1.74, 0.72, 0.30, 0.58, 0.58, 0, 0], [-1.56, 0.90, 0.28, 0.80, 0.80, 0, 0],
				[-1.00, 0.93, 0.27, 0.86, 0.86, 0, 0], [-0.85, 0.93, 0.27, 0.88, 0.88, 0, 0],
				[-0.85, 0.93, 0.27, 0.88, 0.88, 1, 1], [-0.30, 0.93, 0.27, 0.90, 1.36, 1, 1],
				[-0.30, 0.93, 0.27, 0.90, 1.36, 1, 0], [0.42, 0.93, 0.27, 0.91, 1.36, 1, 0], [0.42, 0.93, 0.27, 0.91, 1.36, 0, 0],
				[0.50, 0.93, 0.27, 0.92, 1.36, 0, 0], [0.50, 0.93, 0.27, 0.92, 1.36, 1, 0], [1.50, 0.93, 0.27, 0.94, 1.36, 1, 0],
				[1.50, 0.93, 0.27, 0.94, 1.36, 1, 1], [1.64, 0.93, 0.27, 0.94, 0.94, 1, 1],
				[1.64, 0.93, 0.27, 0.94, 0.94, 0, 0], [1.74, 0.84, 0.30, 0.88, 0.88, 0, 0]])
		4:   # kleiner, hoher Rundling
			_car_loft(body, [
				[-1.74, 0.70, 0.30, 0.62, 0.62, 0, 0], [-1.56, 0.88, 0.28, 0.84, 0.84, 0, 0],
				[-1.10, 0.92, 0.27, 0.90, 0.90, 0, 0], [-0.80, 0.92, 0.27, 0.92, 0.92, 0, 0],
				[-0.80, 0.92, 0.27, 0.92, 0.92, 1, 1], [-0.40, 0.92, 0.27, 0.94, 1.50, 1, 1],
				[-0.40, 0.92, 0.27, 0.94, 1.50, 1, 0], [0.30, 0.92, 0.27, 0.95, 1.50, 1, 0], [0.30, 0.92, 0.27, 0.95, 1.50, 0, 0],
				[0.38, 0.92, 0.27, 0.95, 1.50, 0, 0], [0.38, 0.92, 0.27, 0.95, 1.50, 1, 0], [1.05, 0.92, 0.27, 0.96, 1.50, 1, 0],
				[1.05, 0.92, 0.27, 0.96, 1.50, 1, 1], [1.50, 0.92, 0.27, 0.96, 0.96, 1, 1],
				[1.50, 0.92, 0.27, 0.96, 0.96, 0, 0], [1.62, 0.90, 0.28, 0.90, 0.90, 0, 0],
				[1.74, 0.78, 0.32, 0.80, 0.80, 0, 0]])
		_:   # Limousine
			_car_loft(body, [
				[-1.74, 0.72, 0.30, 0.60, 0.60, 0, 0], [-1.56, 0.90, 0.28, 0.78, 0.78, 0, 0],
				[-0.95, 0.93, 0.27, 0.84, 0.84, 0, 0], [-0.60, 0.93, 0.27, 0.88, 0.88, 0, 0],
				[-0.60, 0.93, 0.27, 0.88, 0.88, 1, 1], [-0.02, 0.93, 0.27, 0.90, 1.40, 1, 1],
				[-0.02, 0.93, 0.27, 0.90, 1.40, 1, 0], [0.36, 0.93, 0.27, 0.90, 1.40, 1, 0], [0.36, 0.93, 0.27, 0.90, 1.40, 0, 0],
				[0.44, 0.93, 0.27, 0.90, 1.40, 0, 0], [0.44, 0.93, 0.27, 0.90, 1.40, 1, 0], [0.82, 0.93, 0.27, 0.90, 1.40, 1, 0],
				[0.82, 0.93, 0.27, 0.90, 1.40, 1, 1], [1.22, 0.93, 0.27, 0.90, 0.90, 1, 1],
				[1.22, 0.93, 0.27, 0.90, 0.90, 0, 0], [1.60, 0.93, 0.28, 0.88, 0.88, 0, 0],
				[1.74, 0.80, 0.32, 0.78, 0.78, 0, 0]], [1.30, 1.66])
	var res := [body.build(), null, null]
	if kind == 2:
		var cargo := MB.new()
		_rbox(cargo, Vector3(0.92, 0.78, 1.11), Vector3(0, 1.40, 0.69), 8.0)
		res[1] = cargo.build()
	_cache[key] = res
	return res


## kind: 0 = Limousine, 1 = Sportwagen, 2 = Transporter. Vorne ist -z, die Rücklichter bei +z.
const CAR_SCALE := 1.45


## Auto: Das verschmolzene Modell gibt es je Art und Stil nur einmal als Vorlage (mit einem Platzhalter-Lack), jedes
## Auto ist eine Kopie, die Meshes und Materialien teilt und nur den Lack tauscht. Das Verschmelzen kostet beim Bauen
## einige Millisekunden und darf nicht bei jedem neuen Gegner passieren (siehe prewarm_cars).
static func build_car(kind: int, color: Color, _stripes: bool = false, style: int = 0) -> Node3D:
	var key := "car_tpl_%d_%d" % [kind, style]
	if not _cache.has(key):
		_cache[key] = _build_car_uncached(kind, _paint_mat(Color(0.5, 0.5, 0.5)), style)
	var tpl: Node3D = _cache[key]
	var car := tpl.duplicate() as Node3D
	var placeholder: Material = tpl.get_meta("paint")
	var paint := _paint_mat(color)
	var wheels: Array = []
	for c in car.get_children():
		if c.name.begins_with("Wheel"):
			wheels.append(c)
		elif c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var mi := c as MeshInstance3D
			for k in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_material(k) == placeholder:
					mi.set_surface_override_material(k, paint)
	car.set_meta("wheels", wheels)
	car.set_meta("tail_mat", tpl.get_meta("tail_mat"))
	return car


static var warmed := {}   # Kombinationen, die in dieser Sitzung schon einmal angewärmt wurden (siehe main.gd)


## Zeichnet jede Fahrzeugart (und den Geist-Lack), alle Goodies und eine Rampe einmal winzig vor der Kamera, solange der Rennstart noch hinter dem
## schwarzen Bild läuft: so werden die Pipelines jetzt übersetzt und nicht erst, wenn das erste Auto erscheint.
static func warmup_cars(cam: Node3D) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(0.0, 0.0, -4.0)
	cam.add_child(holder)
	for kind in 6:
		var car := build_car(mini(kind, 4), Color(0.8, 0.2, 0.2), false, 0)
		car.scale *= 0.02
		car.position = Vector3((float(kind) - 2.5) * 0.06, 0.0, 0.0)
		if kind == 5:   # Geist-Lack
			for c in car.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
					var mi := c as MeshInstance3D
					for k in mi.mesh.get_surface_count():
						var m := mi.get_active_material(k)
						if m != null and m.has_meta("ghost"):
							mi.set_surface_override_material(k, m.get_meta("ghost"))
		holder.add_child(car)
	# Goodies und Rampe: sonst ruckelt das Bild beim ersten Erscheinen (nach ca. 3 s und ca. 7 s)
	for gt in 11:
		var goodie := build_goodie(gt)
		goodie.scale *= 0.02
		goodie.position = Vector3((float(gt) - 5.0) * 0.06, 0.12, 0.0)
		holder.add_child(goodie)
	var ramp := build_ramp(2.3, 6.0, 1.6)
	ramp.scale *= 0.02
	ramp.position = Vector3(0.0, -0.12, 0.0)
	holder.add_child(ramp)
	cam.get_tree().create_timer(1.0).timeout.connect(holder.queue_free)


## Baut alle Fahrzeugvorlagen im Voraus (beim Streckenstart), damit sie nicht mitten im Rennen ruckeln.
static func prewarm_cars() -> void:
	for ks in [[0, 3], [1, 2], [2, 4], [3, 3], [4, 3]]:
		for st in int(ks[1]):
			build_car(int(ks[0]), Color(0.5, 0.5, 0.5), false, st).free()


static func _build_car_uncached(kind: int, paint: Material, style: int = 0) -> Node3D:
	var car := Node3D.new()
	car.set_meta("paint", paint)
	var meshes := _car_meshes(kind)
	var body := MeshInstance3D.new()
	body.mesh = meshes[0]
	body.material_override = paint
	car.add_child(body)
	if kind == 2:   # Kastenaufbau mit runden Kanten
		var cargo := MeshInstance3D.new()
		cargo.mesh = meshes[1]
		cargo.material_override = shared("cargo", Color(0.90, 0.90, 0.92) if style != 2 else Color(0.93, 0.88, 0.74), 0.15, 0.5)
		car.add_child(cargo)
		car.add_child(box(Vector3(0.025, 1.0, 0.03), shared("seam", Color(0.25, 0.25, 0.27), 0.0, 0.6), Vector3(0, 1.55, 1.805)))
	var dark := shared("plastic", Color(0.07, 0.07, 0.08), 0.0, 0.55)
	var head := shared("head", Color(1.0, 0.95, 0.78), 0.0, 0.3, 0.8)
	var tail_mat := mat(Color(1.0, 0.05, 0.04), 0.0, 0.3, 1.6)
	car.set_meta("tail_mat", tail_mat)

	if kind == 1:   # dezenter Heckspoiler auf dem Kofferraum
		var lip := box(Vector3(1.20, 0.035, 0.16), paint, Vector3(0, 0.975, 1.62))
		lip.rotation.x = -0.10
		car.add_child(lip)

	# Scheinwerfer und Rücklichter, Kühlergrill, Stoßfänger, Außenspiegel
	var fy := 0.50
	match kind:
		1: fy = 0.44
		2: fy = 0.56
		3: fy = 0.52
		4: fy = 0.54
	var ry := 0.62 if kind != 2 else 1.20
	var bump := shared("bumper", Color(0.10, 0.10, 0.11), 0.0, 0.6)
	for sx in [-1.0, 1.0]:
		var hx: float = sx * (0.52 if kind < 3 else 0.58)
		if kind >= 3:
			var hl := cylinder(0.12, 0.12, 0.07, head, Vector3(hx, fy, -1.80), 16)   # runde Scheinwerfer
			hl.rotation.x = PI * 0.5
			car.add_child(hl)
		else:
			car.add_child(box(Vector3(0.28, 0.08, 0.05), head, Vector3(hx, fy, -1.80)))
		if kind == 2:
			var tvx: float = sx * 0.80
			car.add_child(box(Vector3(0.12, 0.42, 0.04), tail_mat, Vector3(tvx, ry, 1.815)))
		else:
			var tx: float = sx * 0.52
			car.add_child(box(Vector3(0.40, 0.15, 0.05), tail_mat, Vector3(tx, ry, 1.80)))
		# Außenspiegel
		var mz := -0.42
		var my := 0.92
		match kind:
			1: mz = -0.36
			2: mz = -1.08
			3: mz = -0.66
			4: mz = -0.62
		if kind == 2:
			my = 1.10
		var dkv := 0.88
		match kind:
			2: dkv = 1.06
			4: dkv = 0.92
		var mbx := 0.80 if kind != 2 else 0.79   # Türkante am Gürtellinienrand
		var my2 := dkv + 0.065
		# Sockel: kurzer, kräftiger Block in Wagenfarbe, geht direkt in die Tür über (kein sichtbarer Stiel)
		var base := box(Vector3(0.16, 0.10, 0.22), paint, Vector3(sx * (mbx + 0.01), dkv + 0.03, mz + 0.03))
		base.rotation.z = sx * 0.15
		car.add_child(base)
		var housing := sphere(1.0, paint, Vector3(sx * (mbx + 0.06), my2 + 0.005, mz), 1.0, 16, 8)
		housing.scale = Vector3(0.10, 0.075, 0.15)
		housing.rotation.y = sx * 0.10
		car.add_child(housing)
		var glass := sphere(1.0, shared("mirror_glass", Color(0.10, 0.12, 0.15), 0.6, 0.15), Vector3(sx * (mbx + 0.06), my2 + 0.005, mz + 0.128), 1.0, 12, 6)
		glass.scale = Vector3(0.082, 0.056, 0.022)
		glass.rotation.y = sx * 0.10
		car.add_child(glass)
	if kind != 2:
		# durchgehendes Leuchtenband: rote Leiste verbindet die beiden Leuchten (folgt der Rundung des Hecks), darunter dunkles Heckblech
		var panel_mat := shared("rear_panel", Color(0.06, 0.06, 0.07), 0.0, 0.6)
		for seg in [[0.0, 0.36, 1.862], [0.27, 0.12, 1.838], [-0.27, 0.12, 1.838]]:
			car.add_child(box(Vector3(seg[1], 0.06, 0.03), tail_mat, Vector3(seg[0], ry + 0.045, seg[2])))
			car.add_child(box(Vector3(seg[1], 0.06, 0.03), panel_mat, Vector3(seg[0], ry - 0.03, seg[2])))
	if kind != 1:
		car.add_child(box(Vector3(0.62, 0.15, 0.04), bump, Vector3(0, fy, -1.81)))   # Kühlergrill
	car.add_child(box(Vector3(1.50, 0.10, 0.10), bump, Vector3(0, 0.40, -1.80)))   # Stoßfänger vorn
	car.add_child(box(Vector3(1.50, 0.10, 0.10), bump, Vector3(0, 0.40, 1.80)))    # Stoßfänger hinten
	# Kennzeichen
	car.add_child(box(Vector3(0.40, 0.11, 0.02), shared("plate", Color(0.92, 0.92, 0.88), 0.0, 0.6), Vector3(0, ry - 0.20 if kind != 2 else 0.62, 1.84 if kind != 2 else 1.88)))

	_car_details(car, kind, paint, bump, ry, fy)
	if style > 0:
		_car_style(car, kind, style, paint)

	# Räder (drehen sich: Pivot-Knoten werden in main.gd gedreht)
	var rubber := shared("rubber", Color(0.03, 0.03, 0.035), 0.0, 0.92)
	var rim := shared("rim", Color(0.88, 0.89, 0.91), 0.2, 0.45)
	var chrome_cap := shared("chrome", Color(0.80, 0.82, 0.86), 0.9, 0.22)
	var wheels: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.name = "Wheel%d" % wheels.size()
			pivot.position = Vector3(sx * 0.79, WHEEL_R, sz * WHEEL_Z)
			var tire := cylinder(WHEEL_R, WHEEL_R, 0.25, rubber, Vector3.ZERO, 28)
			tire.rotation.z = PI * 0.5
			pivot.add_child(tire)
			var lip := cylinder(0.205, 0.205, 0.256, rim, Vector3.ZERO, 24)   # Felgenhorn
			lip.rotation.z = PI * 0.5
			pivot.add_child(lip)
			var dish := cylinder(0.172, 0.172, 0.262, dark, Vector3.ZERO, 24)   # dunkles Felgenbett zwischen den Speichen
			dish.rotation.z = PI * 0.5
			pivot.add_child(dish)
			for sp in 5:
				var an := float(sp) * TAU / 5.0
				var spoke := box(Vector3(0.02, 0.04, 0.17), rim, Vector3(sx * 0.134, 0.095 * cos(an), 0.095 * sin(an)))
				spoke.rotation.x = an - PI * 0.5   # Speiche zeigt von der Nabe nach außen
				pivot.add_child(spoke)
			var cap := cylinder(0.06, 0.06, 0.275, chrome_cap, Vector3.ZERO, 14)   # Nabenkappe
			cap.rotation.z = PI * 0.5
			pivot.add_child(cap)
			merge_static_children(pivot, true)   # 9 Teile je Rad -> eine Fläche je Material
			car.add_child(pivot)
			wheels.append(pivot)
	car.set_meta("wheels", wheels)
	merge_static_children(car, true)   # ~80 Einzelteile -> eine Fläche je Material (Räder bleiben eigene Knoten)
	car.scale = Vector3.ONE * CAR_SCALE   # alle Autos etwas größer
	return car


## Kleinteile: Auspuff, Diffusor, Blinker, Rückfahrlicht, Kennzeichen mit Rahmen und Ziffern, Türgriffe,
## Nebelscheinwerfer, Kühlerlamellen, Dachantenne, Schlammlappen und Türgriffe am Transporter.
static func _car_details(car: Node3D, kind: int, paint: Material, bump: Material, ry: float, fy: float) -> void:
	var chrome := shared("chrome", Color(0.80, 0.82, 0.86), 0.9, 0.22)
	var black := shared("plastic", Color(0.07, 0.07, 0.08), 0.0, 0.55)
	var amber := mat(Color(1.0, 0.52, 0.06), 0.0, 0.4, 0.5)
	var rev := mat(Color(0.95, 0.95, 0.90), 0.0, 0.3, 0.35)
	var refl := mat(Color(0.8, 0.05, 0.04), 0.0, 0.3, 0.4)
	var fog := shared("head", Color(1.0, 0.95, 0.78), 0.0, 0.3, 0.8)
	var plate_dark := shared("plate_dark", Color(0.10, 0.10, 0.12), 0.0, 0.6)
	# --- Heck
	if kind != 2:
		# Blinker (orange) außen, Rückfahrlicht (weiß) innen, über den roten Leuchten
		for sx in [-1.0, 1.0]:
			car.add_child(box(Vector3(0.14, 0.045, 0.012), amber, Vector3(sx * 0.62, ry - 0.045, 1.832)))
			car.add_child(box(Vector3(0.09, 0.045, 0.012), rev, Vector3(sx * 0.40, ry - 0.045, 1.832)))
			car.add_child(box(Vector3(0.40, 0.012, 0.012), black, Vector3(sx * 0.52, ry + 0.02, 1.836)))   # Trennsteg in der Leuchte
		# Diffusor und Auspuff
		car.add_child(box(Vector3(1.0, 0.05, 0.16), black, Vector3(0, 0.30, 1.78)))
		var pipes: Array = []
		match kind:
			1: pipes = [-0.46, 0.46]
			0: pipes = [0.56]
			_: pipes = [-0.56]
		for px in pipes:
			var pr := 0.055 if kind == 1 else 0.045
			var pipe := cylinder(pr, pr, 0.16, chrome, Vector3(px, 0.27, 1.83), 14)
			pipe.rotation.x = PI * 0.5
			car.add_child(pipe)
			var hole := cylinder(pr * 0.65, pr * 0.65, 0.165, black, Vector3(px, 0.27, 1.835), 12)
			hole.rotation.x = PI * 0.5
			car.add_child(hole)
		# Reflektoren im hinteren Stoßfänger
		for sx in [-1.0, 1.0]:
			car.add_child(box(Vector3(0.10, 0.04, 0.012), refl, Vector3(sx * 0.66, 0.40, 1.856)))
		# drittes Bremslicht (Limousine, Coupé)
		if kind == 0:
			car.add_child(box(Vector3(0.34, 0.022, 0.03), mat(Color(1.0, 0.05, 0.04), 0.0, 0.3, 1.4), Vector3(0, 0.935, 1.30)))
		elif kind == 1:
			car.add_child(box(Vector3(0.34, 0.022, 0.03), mat(Color(1.0, 0.05, 0.04), 0.0, 0.3, 1.4), Vector3(0, 0.945, 1.38)))
	else:
		# Transporter: Türgriffe und Riegel hinten, Rücklicht-Details, Schlammlappen, Trittstufe
		for sx in [-1.0, 1.0]:
			car.add_child(box(Vector3(0.03, 0.20, 0.03), chrome, Vector3(sx * 0.07, 1.22, 1.825)))
			car.add_child(box(Vector3(0.07, 0.04, 0.012), amber, Vector3(sx * 0.80, ry - 0.30, 1.832)))
			car.add_child(box(Vector3(0.07, 0.04, 0.012), rev, Vector3(sx * 0.80, ry + 0.28, 1.832)))
			var flap := box(Vector3(0.26, 0.30, 0.02), black, Vector3(sx * 0.78, 0.30, WHEEL_Z + 0.44))
			car.add_child(flap)
		car.add_child(box(Vector3(1.0, 0.05, 0.16), black, Vector3(0, 0.30, 1.80)))   # Trittstufe
		var pipe2 := cylinder(0.045, 0.045, 0.16, chrome, Vector3(-0.55, 0.27, 1.85), 14)
		pipe2.rotation.x = PI * 0.5
		car.add_child(pipe2)
	# Kennzeichen: Rahmen und Ziffern
	var pz := 1.84 if kind != 2 else 1.88
	var py := ry - 0.20 if kind != 2 else 0.62
	car.add_child(box(Vector3(0.45, 0.16, 0.014), plate_dark, Vector3(0, py, pz - 0.006)))
	for ci in 6:
		var cw := 0.035 if ci % 3 != 2 else 0.022
		car.add_child(box(Vector3(cw, 0.06, 0.006), plate_dark, Vector3(-0.15 + 0.06 * float(ci), py, pz + 0.012)))
	# --- Front: Nebelscheinwerfer, Lufteinlässe, Kühlerlamellen
	for sx in [-1.0, 1.0]:
		var fl := cylinder(0.045, 0.045, 0.04, fog, Vector3(sx * 0.66, 0.34, -1.84), 12)
		fl.rotation.x = PI * 0.5
		car.add_child(fl)
		if kind != 1:
			car.add_child(box(Vector3(0.20, 0.06, 0.03), black, Vector3(sx * 0.40, 0.34, -1.84)))   # Lufteinlass
	# Kühlergrill: Chromrahmen, dunkles Gitter mit senkrechten Chromstäben und Emblem (Sportwagen: breiter, flacher Lufteinlass)
	if kind != 1:
		car.add_child(box(Vector3(0.76, 0.23, 0.03), chrome, Vector3(0, fy, -1.842)))
		car.add_child(box(Vector3(0.68, 0.15, 0.035), black, Vector3(0, fy, -1.852)))
		for li in 7:
			car.add_child(box(Vector3(0.016, 0.15, 0.03), chrome, Vector3(-0.30 + 0.10 * float(li), fy, -1.866)))
		car.add_child(box(Vector3(0.68, 0.014, 0.03), chrome, Vector3(0, fy, -1.866)))
		var emb := cylinder(0.04, 0.04, 0.02, chrome, Vector3(0, fy + 0.15, -1.86), 14)
		emb.rotation.x = PI * 0.5
		car.add_child(emb)
	else:
		car.add_child(box(Vector3(0.74, 0.13, 0.03), chrome, Vector3(0, 0.385, -1.842)))
		car.add_child(box(Vector3(0.67, 0.07, 0.035), black, Vector3(0, 0.385, -1.852)))
		for li in 3:
			car.add_child(box(Vector3(0.67, 0.012, 0.03), chrome, Vector3(0, 0.36 + 0.025 * float(li), -1.866)))
	# --- Seiten: Türgriffe und Tankklappe
	var door_z := -0.60
	match kind:
		1: door_z = -0.30
		2: door_z = -1.05
		3: door_z = -0.45
		4: door_z = -0.45
	var hy := 0.74 if kind != 2 else 0.88
	for sx in [-1.0, 1.0]:
		car.add_child(box(Vector3(0.025, 0.030, 0.13), chrome, Vector3(sx * 0.935, hy, door_z + 0.55)))
		if kind != 1 and kind != 2:
			car.add_child(box(Vector3(0.025, 0.030, 0.13), chrome, Vector3(sx * 0.935, hy, door_z + 1.25)))
	var cap := cylinder(0.055, 0.055, 0.02, black, Vector3(0.925, 0.80 if kind != 2 else 0.9, 1.25 if kind != 2 else 1.1), 12)
	cap.rotation.z = PI * 0.5
	car.add_child(cap)
	# --- Dach: Antenne (Limousine, Fließheck, Rundling) bzw. Haifischflosse
	match kind:
		0:
			car.add_child(box(Vector3(0.06, 0.05, 0.18), black, Vector3(0, 1.47, 0.62)))
		1:
			car.add_child(box(Vector3(0.05, 0.035, 0.14), black, Vector3(0, 1.26, 0.50)))
		3:
			car.add_child(box(Vector3(0.05, 0.04, 0.16), black, Vector3(0, 1.42, 1.15)))
		4:
			var ant := cylinder(0.008, 0.008, 0.40, black, Vector3(0.28, 1.70, 1.00), 6)
			car.add_child(ant)



## Varianten je Fahrzeugart (style 1, 2 ...): Taxi, Dachgepäck, Heckflügel, Dachträger, Lieferwagen mit Streifen,
## Warnleuchte, Surfbrett, Dachbox, Koffer, Wimpel. So sieht man Gegner schon von weitem an.
static func _car_style(car: Node3D, kind: int, style: int, paint: Material) -> void:
	var black := shared("plastic", Color(0.07, 0.07, 0.08), 0.0, 0.55)
	var chrome := shared("chrome", Color(0.80, 0.82, 0.86), 0.9, 0.22)
	var rail := shared("rack", Color(0.12, 0.12, 0.13), 0.5, 0.4)
	match kind:
		0:
			if style == 1:   # Taxi: Dachschild und Schachbrett-Streifen
				car.add_child(box(Vector3(0.44, 0.14, 0.20), mat(Color(1.0, 0.92, 0.55), 0.0, 0.4, 0.9), Vector3(0, 1.52, 0.30)))
				car.add_child(box(Vector3(0.46, 0.035, 0.22), black, Vector3(0, 1.445, 0.30)))
				var chk := mat(Color(1.0, 0.92, 0.55), 0.0, 0.5)
				for sx in [-1.0, 1.0]:
					car.add_child(box(Vector3(0.012, 0.075, 2.0), black, Vector3(sx * 0.951, 0.70, 0.0)))
					for ci in 10:
						for ri in 2:
							if (ci + ri) % 2 == 0:
								car.add_child(box(Vector3(0.014, 0.037, 0.2), chk, Vector3(sx * 0.952, 0.6815 + 0.037 * float(ri), -0.9 + 0.2 * float(ci))))
			else:   # Dachgepäck
				for sx in [-1.0, 1.0]:
					car.add_child(box(Vector3(0.035, 0.035, 1.0), rail, Vector3(sx * 0.34, 1.47, 0.35)))
				for zz in [0.10, 0.60]:
					car.add_child(box(Vector3(0.74, 0.03, 0.05), rail, Vector3(0, 1.47, zz)))
				car.add_child(box(Vector3(0.74, 0.22, 0.46), shared("luggage", Color(0.45, 0.28, 0.14), 0.0, 0.7), Vector3(0, 1.60, 0.30)))
				car.add_child(box(Vector3(0.76, 0.04, 0.06), black, Vector3(0, 1.60, 0.30)))
		1:
			# Heckflügel auf Stützen (Sportwagen)
			var wing_c := shared("carbon", Color(0.05, 0.05, 0.06), 0.4, 0.35)
			for sx in [-1.0, 1.0]:
				car.add_child(box(Vector3(0.03, 0.22, 0.05), wing_c, Vector3(sx * 0.48, 1.0, 1.55)))
				car.add_child(box(Vector3(0.04, 0.16, 0.34), paint, Vector3(sx * 0.80, 1.14, 1.60)))
			car.add_child(box(Vector3(1.60, 0.05, 0.32), wing_c, Vector3(0, 1.12, 1.60)))
			car.add_child(box(Vector3(1.56, 0.02, 0.05), paint, Vector3(0, 1.145, 1.50)))
		2:
			var cargo_top := 2.20
			if style == 1:   # Dachträger mit Leiter
				for sx in [-1.0, 1.0]:
					car.add_child(box(Vector3(0.04, 0.04, 1.9), rail, Vector3(sx * 0.55, cargo_top + 0.03, 0.85)))
				for ci in 5:
					car.add_child(box(Vector3(1.12, 0.03, 0.04), rail, Vector3(0, cargo_top + 0.03, 0.05 + 0.4 * float(ci))))
				for sx in [-1.0, 1.0]:
					car.add_child(box(Vector3(0.03, 0.03, 1.7), chrome, Vector3(sx * 0.18, cargo_top + 0.09, 0.85)))
				for ci in 6:
					car.add_child(box(Vector3(0.36, 0.025, 0.025), chrome, Vector3(0, cargo_top + 0.09, 0.1 + 0.3 * float(ci))))
			elif style == 2:   # Lieferwagen: farbiges Band um den Kasten
				var band := shared("band", Color(0.85, 0.12, 0.10), 0.0, 0.5)
				for sx in [-1.0, 1.0]:
					car.add_child(box(Vector3(0.02, 0.30, 1.5), band, Vector3(sx * 0.922, 1.45, 0.80)))
				car.add_child(box(Vector3(1.3, 0.30, 0.02), band, Vector3(0, 1.45, 1.812)))
			else:   # Pannenhelfer: orange Rundumleuchte auf dem Fahrerhaus
				var lamp := cylinder(0.08, 0.10, 0.10, mat(Color(1.0, 0.55, 0.05), 0.0, 0.3, 2.2), Vector3(0, 1.16, -0.95), 12)
				car.add_child(lamp)
				car.add_child(box(Vector3(0.30, 0.04, 0.16), black, Vector3(0, 1.10, -0.95)))
		3:
			if style == 1:   # Dachbox
				for sx in [-1.0, 1.0]:
					car.add_child(box(Vector3(0.03, 0.04, 1.2), rail, Vector3(sx * 0.40, 1.44, 0.6)))
				for zz in [0.25, 0.95]:
					car.add_child(box(Vector3(0.84, 0.03, 0.05), rail, Vector3(0, 1.46, zz)))
				car.add_child(box(Vector3(0.70, 0.18, 1.00), shared("roofbox", Color(0.10, 0.11, 0.13), 0.3, 0.4), Vector3(0, 1.56, 0.6)))
				car.add_child(box(Vector3(0.68, 0.02, 0.04), chrome, Vector3(0, 1.65, 0.6)))
			else:   # Surfbrett längs auf dem Dach, vorn und hinten spitz, mit Finne und Gurten
				var bmat := shared("board", Color(0.95, 0.95, 0.90), 0.0, 0.4)
				var board := sphere(1.0, bmat, Vector3(0, 1.53, 0.55), 1.0, 14, 8)
				board.scale = Vector3(0.20, 0.035, 1.20)
				board.rotation.x = 0.04
				car.add_child(board)
				var bstripe := sphere(1.0, shared("boardstripe", Color(0.12, 0.55, 0.85), 0.0, 0.4), Vector3(0, 1.545, 0.55), 1.0, 14, 8)
				bstripe.scale = Vector3(0.07, 0.03, 0.95)
				bstripe.rotation.x = 0.04
				car.add_child(bstripe)
				car.add_child(box(Vector3(0.02, 0.10, 0.14), bmat, Vector3(0, 1.47, 1.45)))   # Finne
				for zz in [0.1, 1.0]:
					car.add_child(box(Vector3(0.62, 0.03, 0.04), rail, Vector3(0, 1.465, zz)))
					car.add_child(box(Vector3(0.30, 0.012, 0.035), shared("strap", Color(0.9, 0.35, 0.1), 0.0, 0.6), Vector3(0, 1.563, zz)))
		4:
			if style == 1:   # bunte Koffer auf dem Dach
				for sx in [-1.0, 1.0]:
					car.add_child(box(Vector3(0.035, 0.035, 0.95), rail, Vector3(sx * 0.32, 1.52, 0.35)))
				for zz in [-0.05, 0.75]:
					car.add_child(box(Vector3(0.72, 0.03, 0.04), rail, Vector3(0, 1.52, zz)))
				car.add_child(box(Vector3(0.70, 0.22, 0.46), shared("case1", Color(0.80, 0.15, 0.15), 0.0, 0.6), Vector3(0, 1.66, 0.35)))
				car.add_child(box(Vector3(0.56, 0.20, 0.40), shared("case2", Color(0.15, 0.45, 0.80), 0.0, 0.6), Vector3(0.02, 1.87, 0.33)))
				car.add_child(box(Vector3(0.74, 0.04, 0.06), black, Vector3(0, 1.66, 0.35)))
			else:   # Wimpel an der Antenne
				var flag := box(Vector3(0.02, 0.14, 0.26), mat(Color(1.0, 0.85, 0.1), 0.0, 0.5, 0.3), Vector3(0.28, 2.0, 1.12))
				car.add_child(flag)


# ---------------------------------------------------------------- Himmel, Licht, Hintergrund
static func build_sky_and_light(parent: Node3D) -> void:
	if sky3d and _build_sky3d(parent):
		return
	var desert := biome == 1
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.56, 0.60) if desert else Color(0.30, 0.48, 0.56)
	sky_mat.sky_horizon_color = Color(0.96, 0.80, 0.60) if desert else Color(0.86, 0.80, 0.62)
	sky_mat.ground_horizon_color = Color(0.93, 0.76, 0.56) if desert else Color(0.80, 0.74, 0.56)
	sky_mat.ground_bottom_color = Color(0.50, 0.37, 0.26) if desert else Color(0.26, 0.29, 0.26)
	sky_mat.sky_curve = 0.22 if desert else 0.16
	var snow := biome == 2
	if snow:
		sky_mat.sky_top_color = Color(0.52, 0.60, 0.70)
		sky_mat.sky_horizon_color = Color(0.88, 0.90, 0.94)
		sky_mat.ground_horizon_color = Color(0.86, 0.88, 0.92)
		sky_mat.ground_bottom_color = Color(0.72, 0.76, 0.82)
		sky_mat.sky_curve = 0.20
	var city := biome == 3
	if city:
		sky_mat.sky_top_color = Color(0.30, 0.50, 0.78)
		sky_mat.sky_horizon_color = Color(0.80, 0.87, 0.94)
		sky_mat.ground_horizon_color = Color(0.72, 0.76, 0.80)
		sky_mat.ground_bottom_color = Color(0.30, 0.32, 0.36)
		sky_mat.sky_curve = 0.18
	var alpine := biome == 4
	if alpine:
		sky_mat.sky_top_color = Color(0.20, 0.44, 0.82)
		sky_mat.sky_horizon_color = Color(0.74, 0.85, 0.96)
		sky_mat.ground_horizon_color = Color(0.65, 0.75, 0.70)
		sky_mat.ground_bottom_color = Color(0.30, 0.36, 0.30)
		sky_mat.sky_curve = 0.15
	if night:
		sky_mat.sky_top_color = Color(0.015, 0.025, 0.09)
		sky_mat.sky_horizon_color = Color(0.10, 0.15, 0.32)
		sky_mat.ground_horizon_color = Color(0.07, 0.10, 0.22)
		sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.07)
		sky_mat.sky_curve = 0.25
		if city:   # Lichtglocke der Stadt am Horizont
			sky_mat.sky_horizon_color = Color(0.22, 0.17, 0.30)
			sky_mat.ground_horizon_color = Color(0.15, 0.12, 0.22)
	if rain:   # dichte Wolkendecke
		if night:
			sky_mat.sky_top_color = Color(0.02, 0.03, 0.05)
			sky_mat.sky_horizon_color = Color(0.16, 0.13, 0.20) if city else Color(0.09, 0.10, 0.14)
			sky_mat.ground_horizon_color = Color(0.07, 0.08, 0.11)
		else:
			sky_mat.sky_top_color = Color(0.40, 0.43, 0.48)
			sky_mat.sky_horizon_color = Color(0.62, 0.64, 0.67)
			sky_mat.ground_horizon_color = Color(0.55, 0.57, 0.60)
			sky_mat.ground_bottom_color = Color(0.25, 0.26, 0.28)
			sky_mat.sky_curve = 0.2
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7 if desert else 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0 if desert else 0.9
	env.adjustment_contrast = 1.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.90, 0.72, 0.52) if desert else Color(0.62, 0.62, 0.46)
	env.fog_density = 0.0064 if desert else 0.0085
	env.fog_sky_affect = 0.18 if desert else 0.3
	if snow:
		env.ambient_light_energy = 0.80
		env.glow_intensity = 0.3
		env.adjustment_saturation = 0.92
		env.fog_light_color = Color(0.74, 0.79, 0.87)
		env.fog_density = 0.0045
		env.fog_sky_affect = 0.45
	if city:
		env.ambient_light_energy = 0.75
		env.glow_intensity = 0.4
		env.adjustment_saturation = 0.95
		env.fog_light_color = Color(0.74, 0.80, 0.88)
		env.fog_density = 0.0038
		env.fog_sky_affect = 0.35
	if alpine:
		env.ambient_light_energy = 0.7
		env.adjustment_saturation = 1.1
		env.glow_intensity = 0.45
		env.fog_light_color = Color(0.72, 0.82, 0.94)
		env.fog_density = 0.0032
		env.fog_sky_affect = 0.3
		# Talnebel: Senken (alles unterhalb von ALPINE_HAZE_TOP) liegen im dichteren Dunst, Kuppen ragen heraus
		env.fog_height = ALPINE_HAZE_TOP
		env.fog_height_density = ALPINE_HAZE_DENSITY
	if night:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.22, 0.28, 0.52)
		env.ambient_light_energy = 1.0
		env.glow_intensity = 0.9
		env.glow_hdr_threshold = 0.8
		env.adjustment_saturation = 1.05
		env.fog_light_color = Color(0.05, 0.08, 0.18)
		env.fog_density = 0.0075
		env.fog_sky_affect = 0.55
		if city:
			env.fog_light_color = Color(0.10, 0.10, 0.22)
			env.fog_density = 0.0040
	if rain:
		env.adjustment_saturation = 0.72
		env.glow_intensity = minf(env.glow_intensity, 0.5)
		env.fog_sky_affect = 0.85
		if night:
			env.ambient_light_energy = 0.8
			env.fog_light_color = Color(0.05, 0.07, 0.11)
			env.fog_density = 0.011
		else:
			env.ambient_light_energy = 0.95
			env.fog_light_color = Color(0.58, 0.61, 0.65)
			env.fog_density = 0.012
	var dusk := dusk_amount()
	if dusk > 0.0:   # Morgen: kühles Blau oben, rosa-goldener Horizont; Abend: violett oben, orangeroter Horizont
		var ev := tod == TOD_EVENING
		sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(Color(0.26, 0.22, 0.46) if ev else Color(0.36, 0.50, 0.78), 0.55 * dusk)
		sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(Color(1.0, 0.50, 0.26) if ev else Color(1.0, 0.76, 0.64), 0.85 * dusk)
		sky_mat.ground_horizon_color = sky_mat.ground_horizon_color.lerp(Color(0.85, 0.42, 0.30) if ev else Color(0.92, 0.72, 0.62), 0.65 * dusk)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.95, 0.50, 0.32) if ev else Color(0.95, 0.78, 0.66), 0.6 * dusk)
		env.ambient_light_energy *= 1.0 - (0.28 if ev else 0.15) * dusk
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-26.0, -38.0, 0.0) if desert else Vector3(-23.0, -38.0, 0.0)
	sun.light_color = Color(1.0, 0.80, 0.55) if desert else Color(1.0, 0.80, 0.52)
	sun.light_energy = 2.0 if desert else 1.9
	sun.shadow_enabled = Cfg.b("shadows")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = Cfg.f("shadow_dist")
	sun.directional_shadow_pancake_size = 160.0   # auch Bäume weit hinter/neben dem Bild werfen ihren Schatten auf die Straße
	sun.shadow_normal_bias = 1.5
	if snow:
		sun.rotation_degrees = Vector3(-21.0, -38.0, 0.0)
		sun.light_color = Color(1.0, 0.90, 0.78)
		sun.light_energy = 1.45
	if city:
		sun.rotation_degrees = Vector3(-36.0, -38.0, 0.0)
		sun.light_color = Color(1.0, 0.95, 0.86)
		sun.light_energy = 1.7
	if alpine:
		sun.rotation_degrees = Vector3(-30.0, -38.0, 0.0)
		sun.light_color = Color(1.0, 0.94, 0.82)
		sun.light_energy = 2.0
	if night:   # Mondlicht: kalt, schwach, von schräg vorn
		sun.rotation_degrees = Vector3(-32.0, -38.0, 0.0)
		sun.light_color = Color(0.55, 0.66, 1.0)
		sun.light_energy = 0.75
	if rain:   # bedeckt: schwaches, weiches Licht ohne Schattenwurf
		sun.light_energy = 0.4 if night else 0.55
		sun.shadow_enabled = false
		if not night:
			sun.light_color = Color(0.78, 0.84, 0.95)
	if dusk > 0.0:   # tiefe, warme Sonne: lange Schatten
		var ev2 := tod == TOD_EVENING
		sun.rotation_degrees.x = lerpf(sun.rotation_degrees.x, -6.0 if ev2 else -9.0, dusk)
		sun.light_color = sun.light_color.lerp(Color(1.0, 0.48, 0.24) if ev2 else Color(1.0, 0.72, 0.55), 0.8 * dusk)
		sun.light_energy *= 1.0 - (0.22 if ev2 else 0.12) * dusk
	parent.add_child(sun)


## Himmel, Sonne, Mond und Tageszeit vom Addon Sky3D (nur Test). Ohne das Addon bleibt es bei der eigenen Umgebung.
static func _build_sky3d(parent: Node3D) -> bool:
	var path := SKY3D_PATH
	if not ResourceLoader.exists(path):
		push_warning("Sky3D-Addon fehlt: eigene Umgebung wird benutzt")
		return false
	var s: WorldEnvironment = (load(path) as GDScript).new()
	s.name = "Sky3D"
	parent.add_child(s)
	s.tod.month = 5   # Frühsommer: hohe Sonne, weißes Licht, langer Tag (Sky3D startet sonst im Januar)
	s.tod.day = 15
	s.current_time = sky3d_start_time()
	s.game_time_enabled = false   # feste Tageszeit, die Uhr läuft nicht weiter
	s.sun.shadow_enabled = Cfg.b("shadows")
	s.sun.directional_shadow_max_distance = Cfg.f("shadow_dist")
	s.sun.directional_shadow_pancake_size = 160.0
	s.sky.ground_color = sky3d_ground()   # sonst scheint unter dem Horizont ein dunkles Blau durch
	s.sky.horizon_offset = 0.0
	# gleiche Nachbearbeitung wie in der eigenen Umgebung: leichter Kontrast, etwas weniger Sättigung
	s.environment.adjustment_enabled = true
	s.environment.adjustment_contrast = 1.12
	s.environment.adjustment_saturation = 0.95
	if biome == 4:
		_alpine_valley_haze(s.environment)
	return true


## Talnebel für die Alpen: Godots Höhennebel auf der Sky3D-Umgebung. Senken (unter ALPINE_HAZE_TOP) liegen im
## dichteren Dunst, Kuppen ragen heraus. Kostet kaum etwas (Nebel wird im Objekt-Shader mitgerechnet).
static func _alpine_valley_haze(env: Environment) -> void:
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.78, 0.85, 0.94)
	env.fog_density = ALPINE_HAZE_BASE
	env.fog_sky_affect = 0.0
	env.fog_height = ALPINE_HAZE_TOP
	env.fog_height_density = ALPINE_HAZE_DENSITY


## Bodenfarbe unter dem Horizont passend zur Umgebung. Sky3D nutzt sie auch als Umgebungslicht von unten
## (Unterseiten von Bäumen und Autos), deshalb nicht zu hell wählen.
static func sky3d_ground() -> Color:
	match biome:
		1: return Color(0.72, 0.56, 0.38)   # Wüste
		2: return Color(0.70, 0.74, 0.80)   # Schnee
		3: return Color(0.42, 0.44, 0.48)   # Stadt
		4: return Color(0.32, 0.44, 0.22)   # Alpen
	return Color(0.20, 0.28, 0.18)          # Wald


## Gebirge am Horizont: ein Shader rechnet pro Pixel ein echtes 3D-Gelände aus (Raymarching).
## Dadurch gibt es Grate, Täler, Schattenwurf, Wald, Fels, Schnee und Dunst, ohne ein einziges Dreieck.
const MOUNTAIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float desert = 0.0;
uniform float snowy = 0.0;
uniform float alpine = 0.0;
uniform float night = 0.0;
uniform float rain = 0.0;
uniform float live = 0.0;   // 1 = Farben folgen Sky3D (night stufenlos, Dunst immer aus haze_c)
uniform int max_steps = 80;
uniform int sh_steps = 14;
uniform float step_k = 1.0;
uniform vec3 haze_c = vec3(0.66, 0.73, 0.82);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float terrain(vec2 p, int oct) {
	float m = (alpine > 0.5 || desert > 0.5) ? smoothstep(520.0, 2000.0, length(p)) : smoothstep(900.0, 3300.0, length(p));   // Alpen: Flanken beginnen viel näher
	vec2 q = p + vec2(137.0, 311.0);
	float massif = 0.25 + 0.75 * smoothstep(0.25, 0.75, vnoise(q * 0.0006));
	float h = 0.0;
	float a = 0.5;
	float f = 0.0011;
	float prev = 1.0;
	for (int i = 0; i < oct; i++) {
		float n = vnoise(q * f + float(i) * 7.3);
		float r = 1.0 - abs(2.0 * n - 1.0);
		r = r * r;
		h += a * r * prev;
		prev = clamp(r * 2.0, 0.3, 1.0);   // Feinheiten vor allem auf den Graten
		f *= 2.07;
		a *= 0.5;
	}
	if (desert > 0.5) {
		// Tafelberge: Höhe in Stufen mit steilen Kanten
		float hh = 640.0 * m * massif * h;
		float st = hh / 55.0;
		hh = (floor(st) + smoothstep(0.55, 1.0, fract(st))) * 55.0;
		return -6.0 + hh;
	}
	return -6.0 + (alpine > 0.5 ? 1150.0 : 820.0) * m * massif * h;
}

vec3 srgb(vec3 c) {
	return pow(c, vec3(2.2));
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	float t = 500.0;
	float mind = 1e9;
	float tmin = t;
	bool hit = false;
	for (int i = 0; i < 80; i++) {
		if (i >= max_steps) {
			break;
		}
		vec3 p = ro + rd * t;
		float d = p.y - terrain(p.xz, 4);
		float rel = d / t;
		if (rel < mind) {
			mind = rel;
			tmin = t;
		}
		if (d < t * 0.0008) {
			hit = true;
			break;
		}
		if (p.y > 1000.0 && rd.y > 0.0) {
			break;
		}
		t += max(d * 0.45, t * 0.004) * step_k;
		if (t > 9000.0) {
			break;
		}
	}
	float tt = hit ? t : tmin;
	vec3 p = ro + rd * tt;
	float e = max(tt * 0.0022, 6.0);
	vec3 n = normalize(vec3(
		terrain(p.xz - vec2(e, 0.0), 5) - terrain(p.xz + vec2(e, 0.0), 5),
		2.0 * e,
		terrain(p.xz - vec2(0.0, e), 5) - terrain(p.xz + vec2(0.0, e), 5)));
	float alt = p.y;
	float slope = 1.0 - n.y;
	float nz = vnoise(p.xz * 0.012) * 0.5 + vnoise(p.xz * 0.05) * 0.3 + vnoise(p.xz * 0.2) * 0.2;
	vec3 forest = srgb(vec3(0.10, 0.16, 0.12));
	vec3 meadow = srgb(alpine > 0.5 ? vec3(0.30, 0.46, 0.17) : vec3(0.27, 0.33, 0.19));
	vec3 rock = srgb(vec3(0.40, 0.36, 0.33));
	vec3 snow = srgb((snowy > 0.5 || alpine > 0.5) ? vec3(0.92, 0.95, 0.99) : vec3(0.80, 0.83, 0.88));
	vec3 alb = mix(meadow, forest, smoothstep(10.0, 90.0, alt + (nz - 0.5) * 80.0));
	float rock_amt = max(smoothstep(210.0, 340.0, alt + (nz - 0.5) * 150.0), smoothstep(0.30, 0.55, slope + (nz - 0.5) * 0.25));
	alb = mix(alb, rock * (0.75 + 0.5 * nz), clamp(rock_amt, 0.0, 1.0));
	float s_lo = snowy > 0.5 ? 15.0 : (alpine > 0.5 ? 190.0 : 360.0);
	float s_hi = snowy > 0.5 ? 140.0 : (alpine > 0.5 ? 330.0 : 430.0);
	float snow_amt = smoothstep(s_lo, s_hi, alt + (nz - 0.5) * 110.0) * (1.0 - smoothstep(0.45, 0.85, slope + (nz - 0.5) * 0.2));
	alb = mix(alb, snow, snow_amt);
	if (desert > 0.5) {
		// Sandstein in Schichten: rotbraun, orange und helle Sandkanten auf den Plateaus
		float band = 0.5 + 0.5 * sin(alt * 0.19 + nz * 4.0);
		vec3 c1 = srgb(vec3(0.58, 0.27, 0.16));
		vec3 c2 = srgb(vec3(0.84, 0.55, 0.32));
		vec3 c3 = srgb(vec3(0.80, 0.68, 0.46));
		alb = mix(c1, c2, band) * (0.8 + 0.4 * nz);
		alb = mix(alb, c3, smoothstep(0.30, 0.05, slope));
	}

	vec3 L = normalize(vec3(-0.55, 0.42, 0.40));
	float diff = max(dot(n, L), 0.0);
	float sh = 1.0;
	for (int i = 1; i < 14; i++) {
		if (i > sh_steps) {
			break;
		}
		float s = 25.0 + float(i) * 55.0;
		vec3 sp = p + L * s;
		float dh = sp.y - terrain(sp.xz, 3);
		sh = min(sh, clamp(5.0 * dh / s, 0.0, 1.0));
	}
	vec3 sun = desert > 0.5 ? vec3(1.0, 0.80, 0.58) : vec3(1.0, 0.92, 0.78);
	vec3 amb = (desert > 0.5 ? srgb(vec3(0.78, 0.62, 0.50)) : srgb(vec3(0.50, 0.58, 0.72))) * (0.55 + 0.45 * n.y);
	vec3 col = alb * (amb * 0.9 + sun * diff * sh * 1.25);
	vec3 ncol = alb * (srgb(vec3(0.07, 0.10, 0.22)) + srgb(vec3(0.30, 0.40, 0.70)) * diff * sh * 0.30);
	col = mix(col, ncol, clamp(night, 0.0, 1.0));

	// Dunst: je weiter weg und je tiefer, desto dichter (Talnebel)
	col = mix(col, vec3(dot(col, vec3(0.333))) * 0.8, rain * 0.6);
	float fogamt = 1.0 - exp(-tt * (0.00035 + 0.0022 * exp(-max(alt, 0.0) * 0.012)) * (desert > 0.5 ? 0.55 : 1.0) * (1.0 + rain * 2.5));
	vec3 haze = (night > 0.5 || live > 0.5) ? srgb(haze_c) : (desert > 0.5 ? srgb(vec3(0.90, 0.70, 0.50)) : srgb(haze_c));
	col = mix(col, haze, clamp(fogamt, 0.0, 1.0));

	ALBEDO = col;
	ALPHA = hit ? 1.0 : (1.0 - smoothstep(0.0, 0.0016, mind));
	if (live > 0.5) {
		// Sky3D: die flache Ebene am Bergfuß ausblenden, dort steht der Sky3D-Dunst (sonst dunkler Streifen)
		ALPHA *= smoothstep(-5.0, 45.0, alt);
	}
}
"""


## Berge am Horizont und Wolken. Rückgabe: die Wolkenknoten (werden in main.gd verschoben).
static func build_backdrop(parent: Node3D, rng: RandomNumberGenerator) -> Array:
	var root := Node3D.new()
	parent.add_child(root)
	var mtn_shader := Shader.new()
	mtn_shader.code = MOUNTAIN_SHADER
	var mtn_mat := ShaderMaterial.new()
	mtn_mat.shader = mtn_shader
	mtn_mat.set_shader_parameter("desert", 1.0 if biome == 1 else 0.0)
	mtn_mat.set_shader_parameter("snowy", 1.0 if biome == 2 else 0.0)
	mtn_mat.set_shader_parameter("alpine", 1.0 if biome == 4 else 0.0)
	mtn_mat.set_shader_parameter("night", 1.0 if night else 0.0)
	mtn_mat.set_shader_parameter("rain", 1.0 if rain else 0.0)
	mtn_mat.set_shader_parameter("live", 1.0 if sky3d else 0.0)
	# Wüste: die großen, hellen Tafelberge kosten viel Bildzeit, grobe Schritte und wenige Schattenschritte sehen dort gleich aus
	var desert_mtn := biome == 1
	mtn_mat.set_shader_parameter("max_steps", mini(Cfg.i("mtn_steps"), 56) if desert_mtn else Cfg.i("mtn_steps"))
	mtn_mat.set_shader_parameter("sh_steps", mini(Cfg.i("mtn_sh_steps"), 6) if desert_mtn else Cfg.i("mtn_sh_steps"))
	mtn_mat.set_shader_parameter("step_k", maxf(Cfg.f("mtn_step_k"), 1.4) if desert_mtn else Cfg.f("mtn_step_k"))
	mtn_mat.set_shader_parameter("haze_c", (Vector3(0.06, 0.08, 0.13) if rain else Vector3(0.05, 0.08, 0.18)) if night else (Vector3(0.56, 0.59, 0.63) if rain else (Vector3(0.84, 0.88, 0.94) if biome == 2 else (Vector3(0.70, 0.80, 0.92) if biome == 4 else Vector3(0.78, 0.74, 0.58)))))
	if dusk_amount() > 0.0 and not night:   # Dunst in Morgen-/Abendfarbe
		var hz: Vector3 = mtn_mat.get_shader_parameter("haze_c")
		var warm := Vector3(0.95, 0.50, 0.34) if tod == TOD_EVENING else Vector3(0.95, 0.74, 0.66)
		mtn_mat.set_shader_parameter("haze_c", hz.lerp(warm, 0.6 * dusk_amount()))
	var mtn := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3600.0, 1800.0)
	mtn.mesh = quad
	mtn.name = "Mountains"
	mtn.material_override = mtn_mat
	mtn.position = Vector3(0.0, 150.0, -760.0)
	mtn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if biome != 3:
		root.add_child(mtn)
	else:
		_build_skyline(root)

	if biome == 1 and not night and not rain and not sky3d:
		# große, tiefstehende Sonne am Horizont mit weichem Hof
		var simg := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for sy in 128:
			for sx in 128:
				var d := Vector2(float(sx) - 63.5, float(sy) - 63.5).length() / 64.0
				var core := 1.0 - smoothstep(0.20, 0.24, d)
				var halo := pow(clampf(1.0 - d, 0.0, 1.0), 2.2) * 0.75
				var a := clampf(core + halo, 0.0, 1.0)
				simg.set_pixel(sx, sy, Color(1.0, 0.96 - 0.1 * d, 0.84 - 0.3 * d, a))
		var sun_mat := StandardMaterial3D.new()
		sun_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sun_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sun_mat.albedo_texture = ImageTexture.create_from_image(simg)
		sun_mat.disable_fog = true
		var sun_q := MeshInstance3D.new()
		var sq := QuadMesh.new()
		sq.size = Vector2(520.0, 520.0)
		sun_q.mesh = sq
		sun_q.material_override = sun_mat
		sun_q.position = Vector3(-150.0, 95.0, -775.0)
		sun_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sun_q)

	if night and not rain and not sky3d:
		# Sternenhimmel: zufällige Punkte in einer Textur, dahinter die Berge; davor der Mond mit Hof
		var stimg := Image.create(2048, 1024, false, Image.FORMAT_RGBA8)
		var srng := RandomNumberGenerator.new()
		srng.seed = 77
		for si in 900:
			var spx := srng.randi_range(2, 2045)
			var spy := int(pow(srng.randf(), 0.8) * 560.0) + 2
			var sb := srng.randf_range(0.45, 1.0)
			var stc := Color(0.85 + 0.15 * srng.randf(), 0.90, 1.0, sb)
			stimg.set_pixel(spx, spy, stc)
			if sb > 0.8:
				for dd in [Vector2i(1, 0), Vector2i(0, 1)]:
					stimg.set_pixel(spx + dd.x, spy + dd.y, Color(stc.r, stc.g, stc.b, sb * 0.6))
		var star_mat := StandardMaterial3D.new()
		star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		star_mat.albedo_texture = ImageTexture.create_from_image(stimg)
		star_mat.disable_fog = true
		var star_q := MeshInstance3D.new()
		var stq := QuadMesh.new()
		stq.size = Vector2(3600.0, 1800.0)
		star_q.mesh = stq
		star_q.material_override = star_mat
		star_q.position = Vector3(0.0, 150.0, -800.0)
		star_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(star_q)
		var mimg := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for my in 128:
			for mx in 128:
				var md := Vector2(float(mx) - 63.5, float(my) - 63.5).length() / 64.0
				var mcore := 1.0 - smoothstep(0.26, 0.29, md)
				var mhalo := pow(clampf(1.0 - md, 0.0, 1.0), 2.6) * 0.55
				mimg.set_pixel(mx, my, Color(0.93, 0.96, 1.0, clampf(mcore + mhalo, 0.0, 1.0)))
		var moon_mat := StandardMaterial3D.new()
		moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		moon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		moon_mat.albedo_texture = ImageTexture.create_from_image(mimg)
		moon_mat.disable_fog = true
		var moon_q := MeshInstance3D.new()
		var mq := QuadMesh.new()
		mq.size = Vector2(380.0, 380.0)
		moon_q.mesh = mq
		moon_q.material_override = moon_mat
		moon_q.position = Vector3(170.0, 215.0, -770.0)
		moon_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(moon_q)

	var clouds: Array = []
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.vertex_color_use_as_albedo = true
	cloud_mat.albedo_color = (Color(0.10, 0.12, 0.18, 0.85) if rain else Color(0.20, 0.26, 0.44, 0.55)) if night else (Color(0.42, 0.44, 0.48, 0.92) if rain else (Color(1.0, 0.93, 0.84, 0.42) if biome == 1 else (Color(0.93, 0.95, 0.99, 0.88) if biome == 2 else Color(1.0, 1.0, 1.0, 0.78))))
	if dusk_amount() > 0.0 and not night:   # Wolken fangen das warme Licht
		var cw := Color(1.0, 0.62, 0.45) if tod == TOD_EVENING else Color(1.0, 0.80, 0.72)
		cloud_mat.albedo_color = cloud_mat.albedo_color.lerp(Color(cw.r, cw.g, cw.b, cloud_mat.albedo_color.a), 0.6 * dusk_amount())
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.disable_fog = true
	var cloud_meshes := []
	for v in 6:
		var mb := MB.new()
		var nz := _noise(900 + v * 13)
		var puffs := rng.randi_range(6, 9)
		for j in puffs:
			var rr := rng.randf_range(14.0, 30.0)
			var cx := (float(j) - float(puffs) * 0.5) * 22.0 + rng.randf_range(-6.0, 6.0)
			_blob(mb, Vector3(cx, rng.randf_range(-3.0, 6.0), rng.randf_range(-8.0, 8.0)), rr, 0.42, 0.28,
					Color(0.97, 0.97, 0.99), Color(0.58, 0.62, 0.70), nz, 8, 14)
		cloud_meshes.append(mb.build())
	for i in (0 if sky3d else 14 if rain else (5 if night else (4 if biome == 1 else (12 if biome == 2 else 9)))):
		var cm := MeshInstance3D.new()
		cm.mesh = cloud_meshes[rng.randi() % cloud_meshes.size()]
		cm.material_override = cloud_mat
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cm.position = Vector3(rng.randf_range(-520.0, 520.0), rng.randf_range(95.0, 150.0), rng.randf_range(-480.0, -300.0))
		cm.scale = Vector3(rng.randf_range(1.0, 1.6), 1.0, 1.0)
		root.add_child(cm)
		clouds.append(cm)
	return clouds


# ---------------------------------------------------------------- Straße
static func make_ground_piece(seg_len: float, idx: int) -> Node3D:
	var n := Node3D.new()
	var tint := Color(0.17, 0.22, 0.10) if idx % 2 == 0 else Color(0.15, 0.20, 0.09)
	if biome == 1:
		tint = Color(0.80, 0.58, 0.34) if idx % 2 == 0 else Color(0.76, 0.55, 0.32)
	elif biome == 2:
		tint = Color(1.0, 1.0, 1.04) if idx % 2 == 0 else Color(0.95, 0.97, 1.02)
	elif biome == 3:
		tint = Color(0.55, 0.56, 0.58) if idx % 2 == 0 else Color(0.51, 0.52, 0.54)
	elif biome == 4:
		tint = Color(0.32, 0.52, 0.16) if idx % 2 == 0 else Color(0.30, 0.49, 0.15)
	if night:   # im Mondlicht: bläulich und dunkler, Schnee bleibt hell
		if biome == 0:
			tint = Color(0.16, 0.22, 0.30) if idx % 2 == 0 else Color(0.14, 0.20, 0.28)
		elif biome == 1:
			tint = Color(0.48, 0.42, 0.40) if idx % 2 == 0 else Color(0.45, 0.40, 0.38)
		elif biome == 3:
			tint = Color(0.26, 0.28, 0.38) if idx % 2 == 0 else Color(0.24, 0.26, 0.35)
		elif biome == 4:
			tint = Color(0.12, 0.21, 0.24) if idx % 2 == 0 else Color(0.11, 0.19, 0.22)
	# Bei Sky3D (dünner Nebel) darf man den Rand des Bodens nicht sehen: sonst steht links und rechts eine Kante
	# über der tiefen Grundfläche. Die eigene Umgebung versteckt sie im Nebel.
	var w := 1400.0 if sky3d else 160.0
	var m := ground_mat("grass%d_w%d" % [idx % 2, int(w)], tint, Vector2(w / 6.0, (seg_len + 0.6) / 6.0))
	n.add_child(plane(Vector2(w, seg_len + 0.6), m, Vector3(0, -0.34, 0)))
	return n


static func _puddle_mat() -> StandardMaterial3D:
	if _cache.has("puddle_mat"):
		return _cache["puddle_mat"]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var nz := _noise(321)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			d += nz.get_noise_2d(float(x) * 0.9, float(y) * 0.9) * 0.25
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, (1.0 - smoothstep(0.55, 0.95, d)) * 0.9))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(0.03, 0.04, 0.06)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.02
	m.metallic_specular = 1.0
	_cache["puddle_mat"] = m
	return m


## Straßenstück: die vielen einfachen Teile (Fahrbahn, Linien, Schotter, Zaun) werden zu wenigen Meshes verschmolzen.
static func make_road_piece(seg_len: float, road_half: float, idx: int) -> Node3D:
	var n := _build_road_piece(seg_len, road_half, idx)
	merge_static_children(n)
	return n


## Fasst alle einfachen Kinder (mit eigenem Material, ohne eigene Kinder) zusammen: ein Mesh ohne Schatten, eines mit
## Schatten, je eine Fläche pro Material. Ohne `any_mesh` nur Ebenen und Boxen; Hügel mit Shader-Parametern und
## Knoten mit Kindern (Radnaben) bleiben unverändert.
static func merge_static_children(n: Node3D, any_mesh: bool = false) -> void:
	var parts := {false: [], true: []}   # Schlüssel: wirft Schatten?
	var merged: Array[Node] = []
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.get_child_count() > 0 or mi.material_override == null or not mi.visible:
			continue
		if mi.mesh == null or not (any_mesh or mi.mesh is PlaneMesh or mi.mesh is BoxMesh):
			continue
		var casts: bool = mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parts[casts].append([mi.mesh, mi.transform, mi.material_override])
		merged.append(mi)
	for c in merged:
		n.remove_child(c)
		c.free()
	for casts in [false, true]:
		var list: Array = parts[casts]
		if list.is_empty():
			continue
		var out := MeshInstance3D.new()
		out.mesh = _merge_meshes(list)
		if not casts:
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(out)


static func _build_road_piece(seg_len: float, road_half: float, idx: int) -> Node3D:
	var n := Node3D.new()
	var l := seg_len + 0.6
	var tint := Color(0.19, 0.19, 0.20) if idx % 2 == 0 else Color(0.175, 0.175, 0.185)
	if biome == 1:
		tint = Color(0.27, 0.25, 0.24) if idx % 2 == 0 else Color(0.25, 0.235, 0.225)
	elif biome == 2:
		tint = Color(0.27, 0.28, 0.31) if idx % 2 == 0 else Color(0.25, 0.26, 0.29)
	elif biome == 3:
		tint = Color(0.16, 0.16, 0.18) if idx % 2 == 0 else Color(0.15, 0.15, 0.17)
	if night:   # nachts etwas heller und bläulicher, damit man die Straße sieht
		tint = Color(0.30, 0.31, 0.38) if idx % 2 == 0 else Color(0.28, 0.29, 0.36)
	n.add_child(plane(Vector2(road_half * 2.0, l), ground_mat("asphalt%d" % (idx % 2), tint, Vector2(4.0, l / 3.0), 0.8), Vector3(0, 0.0, 0)))
	# Abgenutzte Spuren: dunkle Reifenspuren in jeder Fahrspur
	n.add_child(plane(Vector2(road_half * 2.0, l), _wear_mat(l), Vector3(0, 0.012, 0)))
	if rain and idx % 3 == 0:   # Pfützen
		var pr := RandomNumberGenerator.new()
		pr.seed = idx * 17 + 3
		for k in 2:
			n.add_child(plane(Vector2(pr.randf_range(2.0, 4.5), pr.randf_range(3.0, 6.5)), _puddle_mat(),
					Vector3(pr.randf_range(-road_half + 2.0, road_half - 2.0), 0.02, pr.randf_range(-1.0, 1.0))))
	# Schotterstreifen neben der Straße
	var gravel_tint := Color(0.66, 0.50, 0.34) if biome == 1 else (Color(0.95, 0.97, 1.0) if biome == 2 else (Color(0.36, 0.36, 0.38) if biome == 3 else (Color(0.58, 0.56, 0.52) if biome == 4 else Color(0.34, 0.28, 0.20))))
	if night and biome != 2:
		gravel_tint = Color(0.42, 0.44, 0.54)
	var gravel := ground_mat("gravel", gravel_tint, Vector2(0.5, l / 3.0))
	for sx in [-1.0, 1.0]:
		var gx: float = sx * (road_half + 0.75)
		n.add_child(plane(Vector2(1.5, l), gravel, Vector3(gx, -0.02, 0)))
	# Randlinien und Mittelstreifen
	var line := shared("line", Color(0.80, 0.80, 0.77), 0.0, 0.8)
	for sx in [-1.0, 1.0]:
		var ex: float = sx * (road_half - 0.3)
		if false:
			n.add_child(plane(Vector2(0.22, l), line, Vector3(ex, 0.03, 0)))
		var dx: float = sx * road_half / 3.0
		if biome == 1:
			var yel := shared("yellow_line", Color(0.95, 0.72, 0.16), 0.0, 0.7)
			for off in [-0.16, 0.16]:
				n.add_child(plane(Vector2(0.13, l), yel, Vector3(dx + float(off), 0.03, 0)))
		else:
			n.add_child(plane(Vector2(0.18, 3.0), line, Vector3(dx, 0.03, 0)))
	# Rot-weiße Randsteine (Rumble-Strips)
	if not _cache.has("rumble"):
		var rm := StandardMaterial3D.new()
		rm.albedo_texture = _rumble_texture()
		rm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		rm.uv1_scale = Vector3(1.0, seg_len / 4.0, 1.0)
		rm.roughness = 0.6
		_cache["rumble"] = rm
	var rumble: StandardMaterial3D = _cache["rumble"]
	for sx in [-1.0, 1.0]:
		var rx: float = sx * (road_half + 0.3)
		if false:
			n.add_child(plane(Vector2(0.6, seg_len), rumble, Vector3(rx, 0.025, 0)))
	if biome == 4:   # Alpen: Leitplanke und weiße Leitpfosten
		var steel := shared("guardrail", Color(0.66, 0.68, 0.70), 0.5, 0.5)
		var gpost := shared("gr_post", Color(0.45, 0.46, 0.48), 0.3, 0.6)
		var delin := shared("delineator", Color(0.95, 0.95, 0.92), 0.0, 0.6)
		var dband := shared("delineator_band", Color(0.08, 0.08, 0.09), 0.0, 0.6)
		for sx in [-1.0, 1.0]:
			var gx3: float = sx * (road_half + 1.5)
			n.add_child(box(Vector3(0.05, 0.30, seg_len + 0.05), steel, Vector3(gx3, 0.62, 0)))
			for pz in [-3.0, -1.0, 1.0, 3.0]:
				n.add_child(box(Vector3(0.10, 0.9, 0.10), gpost, Vector3(gx3 + sx * 0.08, 0.35, pz)))
			n.add_child(box(Vector3(0.12, 1.0, 0.12), delin, Vector3(gx3 + sx * 0.7, 0.5, 2.0)))
			n.add_child(box(Vector3(0.13, 0.18, 0.13), dband, Vector3(gx3 + sx * 0.7, 0.75, 2.0)))
		var hills := make_hill_pair(l, idx)
		for hnode in hills:
			n.add_child(hnode)
		n.set_meta("hills", hills)
		n.set_meta("feat", _alpine_feature_nodes(n, road_half, seg_len))
		return n
	if biome == 3:   # Stadt: Gehweg statt Zaun
		_city_roadside(n, road_half, seg_len, idx)
		return n
	# Holzzaun: zwei Latten zwischen Pfosten (Wald: dunkles Braun, Wüste: ausgebleichtes Holz)
	var wood := shared("fence_wood_%d%s" % [biome, "n" if night else ""], (Color(0.46, 0.40, 0.44) if night else (Color(0.36, 0.22, 0.15) if biome == 0 else (Color(0.52, 0.40, 0.30) if biome == 1 else (Color(0.50, 0.53, 0.57) if biome == 3 else Color(0.40, 0.31, 0.26))))), 0.0, 0.85)
	for sx in [-1.0, 1.0]:
		var gx2: float = sx * (road_half + 1.7)
		for ry in [0.38, 0.78]:
			n.add_child(box(Vector3(0.07, 0.11, seg_len + 0.05), wood, Vector3(gx2, ry, 0)))
		for pz in [-3.0, -1.0, 1.0, 3.0]:
			n.add_child(box(Vector3(0.13, 1.20, 0.13), wood, Vector3(gx2 + sx * 0.08, 0.28, pz)))
		if biome == 2:   # Schneehauben auf Latten und Pfosten
			var cap := shared("snow_cap", Color(0.95, 0.97, 1.0), 0.0, 0.9)
			for ry2 in [0.44, 0.84]:
				n.add_child(box(Vector3(0.10, 0.05, seg_len + 0.05), cap, Vector3(gx2, ry2, 0)))
			for pz2 in [-3.0, -1.0, 1.0, 3.0]:
				n.add_child(box(Vector3(0.17, 0.07, 0.17), cap, Vector3(gx2 + sx * 0.08, 0.90, pz2)))
	return n


# ---------------------------------------------------------------- Alpen: Tunnel, Brücke (Bauteile je Straßenstück)
const TUN_HALF := 8.6      # halbe lichte Breite des Tunnels
const TUN_H := 6.4         # lichte Höhe
const FEAT_FADE_END := 215.0   # Bauteile blenden zwischen 195 und 215 m weich ein und aus


## Fertiges Bauteil: Boxen zusammenfassen, weiche Sichtgrenze setzen, zunächst verborgen.
static func _feature_finish(n: Node3D) -> Node3D:
	merge_static_children(n)
	for c in n.get_children():
		var g := c as GeometryInstance3D
		if g != null:
			g.visibility_range_end = FEAT_FADE_END
			g.visibility_range_end_margin = 20.0
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	n.visible = false
	return n


## Fels mit echter Textur (dreiseitig projiziert, braucht keine UV-Koordinaten). tile = Kantenlänge einer Kachel in m.
static func _rock_mat(key: String, tint: Color, tile: float, vertex_colors: bool = false) -> StandardMaterial3D:
	var k := "rockmat_%s_%d" % [key, int(tile * 10.0)]
	if _cache.has(k):
		return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/alp_rock_color.jpg")
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = vertex_colors   # Farbe der Vertices mal Textur
	m.normal_enabled = true
	m.normal_texture = load("res://textures/alp_rock_normal.jpg")
	m.normal_scale = 1.0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.95
	_cache[k] = m
	return m


static func _rot_box(size: Vector3, m: Material, pos: Vector3, rz: float) -> MeshInstance3D:
	var mi := box(size, m, pos)
	mi.rotation.z = rz
	return mi


## Tunnelportal an der Kante z = 0 des Knotens, Blickrichtung +z: Rahmen über der Öffnung und gestufte Stirnflächen.
static func _tunnel_portal(sl: float) -> Node3D:
	var conc := shared("tunnel_concrete_lt", Color(0.66, 0.66, 0.64), 0.0, 0.9)
	var rock := _rock_mat("portal", Color(1.5, 1.45, 1.4), 3.0)
	var n := Node3D.new()
	for sx in [-1.0, 1.0]:
		n.add_child(box(Vector3(1.6, 7.6, 1.0), conc, Vector3(sx * (TUN_HALF + 0.6), 3.5, 0.0)))
		var xs := [11.6, 15.0, 18.4]
		var hs := [5.8, 4.8, 3.8]
		for i in 3:
			n.add_child(box(Vector3(3.4, float(hs[i]), 0.6), rock, Vector3(sx * float(xs[i]), float(hs[i]) * 0.5 - 0.3, -0.3)))
	n.add_child(box(Vector3(2.0 * (TUN_HALF + 0.6) + 1.6, 1.3, 1.0), conc, Vector3(0.0, 7.1, 0.0)))
	return _feature_finish(n)


## Erzeugt Tunnelstück, Portale und Brückenstück für ein Straßenstück (alle verborgen) und gibt sie zurück.
static func _alpine_feature_nodes(n: Node3D, road_half: float, seg_len: float) -> Dictionary:
	var sl := seg_len + 0.04
	var conc := shared("tunnel_concrete", Color(0.52, 0.52, 0.53), 0.0, 0.9)
	var earth := shared("tunnel_earth", Color(0.30, 0.46, 0.16), 0.0, 0.95)
	var lamp := shared("tunnel_lamp", Color(1.0, 0.92, 0.72), 0.0, 0.5, 3.0)
	var stripe := shared("tunnel_stripe", Color(0.95, 0.62, 0.12), 0.0, 0.6, 0.6)
	# Tunnelstück
	var tun := Node3D.new()
	var wall_h := TUN_H + 0.9
	var wall_m := shared("tunnel_wall", Color(0.55, 0.55, 0.57), 0.0, 0.9, 0.0)
	wall_m.emission_enabled = true
	wall_m.emission = Color(0.22, 0.22, 0.24)
	wall_m.emission_energy_multiplier = 1.0
	for sx in [-1.0, 1.0]:
		tun.add_child(box(Vector3(0.8, wall_h, sl), wall_m, Vector3(sx * (TUN_HALF + 0.4), wall_h * 0.5 - 0.3, 0.0)))
		tun.add_child(_rot_box(Vector3(12.06, 0.4, sl), earth, Vector3(sx * 15.2, 5.05, 0.0), -sx * 0.277))   # Erdhügel über dem Tunnel, läuft in den Hang aus
		var lp := box(Vector3(0.4, 0.1, 3.0), lamp, Vector3(sx * 3.4, TUN_H - 0.05, 0.0))
		lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tun.add_child(lp)
		var st := box(Vector3(0.06, 0.28, sl), stripe, Vector3(sx * (TUN_HALF - 0.03), 1.3, 0.0))
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tun.add_child(st)
	var ceil_m := shared("tunnel_ceiling", Color(0.50, 0.50, 0.52), 0.0, 0.9, 0.0)
	ceil_m.emission_enabled = true   # Tunnelbeleuchtung: sonst scheint das grüne Bodenlicht von unten durch
	ceil_m.emission = Color(0.36, 0.36, 0.38)
	ceil_m.emission_energy_multiplier = 1.0
	tun.add_child(box(Vector3(2.0 * (TUN_HALF + 0.8), 0.6, sl), ceil_m, Vector3(0.0, TUN_H + 0.3, 0.0)))
	_feature_finish(tun)
	n.add_child(tun)
	var pin := _tunnel_portal(sl)
	pin.position = Vector3(0.0, 0.0, seg_len * 0.5)
	n.add_child(pin)
	var pout := _tunnel_portal(sl)
	pout.position = Vector3(0.0, 0.0, -seg_len * 0.5)
	pout.rotation.y = PI
	n.add_child(pout)
	# Brückenstück: Fahrbahnplatte mit Brüstung; die Wiese darunter wird ausgeblendet
	var brg := Node3D.new()
	var bw := road_half + 1.9
	brg.add_child(box(Vector3(2.0 * bw, 1.0, sl), conc, Vector3(0.0, -0.9, 0.0)))
	brg.add_child(box(Vector3(5.0, 1.0, sl), conc, Vector3(0.0, -1.9, 0.0)))
	for sx in [-1.0, 1.0]:
		brg.add_child(box(Vector3(0.45, 1.0, sl), conc, Vector3(sx * (bw - 0.2), 0.3, 0.0)))
	_feature_finish(brg)
	n.add_child(brg)
	# Widerlager: Felswand an der Kante der Wiese zur Schlucht (vorn und hinten)
	var cliff := _rock_mat("gorge", Color(1.4, 1.35, 1.3), 6.0)
	var abut_far := Node3D.new()
	abut_far.add_child(box(Vector3(1400.0, 70.0, 0.6), cliff, Vector3(0.0, -35.34, -seg_len * 0.5 - 0.6)))
	_feature_finish(abut_far)
	n.add_child(abut_far)
	var abut_near := Node3D.new()
	abut_near.add_child(box(Vector3(1400.0, 70.0, 0.6), cliff, Vector3(0.0, -35.34, seg_len * 0.5 + 0.6)))
	_feature_finish(abut_near)
	n.add_child(abut_near)
	return {"tun": tun, "pin": pin, "pout": pout, "brg": brg, "abut_far": abut_far, "abut_near": abut_near}


## Brückenpfeiler: zwei Säulen mit Querträger, hängen von der Fahrbahn bis tief unter die Grundfläche.
static func make_pier() -> Node3D:
	var conc := shared("tunnel_concrete", Color(0.52, 0.52, 0.53), 0.0, 0.9)
	var n := Node3D.new()
	for sx in [-1.0, 1.0]:
		n.add_child(box(Vector3(1.8, 90.0, 1.8), conc, Vector3(sx * 4.6, -45.0, 0.0)))
	n.add_child(box(Vector3(11.0, 1.2, 1.8), conc, Vector3(0.0, -1.0, 0.0)))
	merge_static_children(n)
	n.visible = false
	return n



# ---------------------------------------------------------------- Landschaft
static func _tube(mb: MB, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, ncols: int = 7, flare: float = 0.0, col_top: Color = Color(-1, 0, 0)) -> void:
	var axis := b - a
	var dir := axis.normalized()
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var u := dir.cross(up).normalized()
	var v := dir.cross(u).normalized()
	var rows := []
	var colrows := []
	var steps := [0.0, 0.12, 0.45, 0.8, 1.0, 1.0]
	for si in steps.size():
		var sv: float = steps[si]
		var c := a + axis * sv
		var r := lerpf(r0, r1, sv) + flare * maxf(0.0, 1.0 - sv * 6.0)
		if si == steps.size() - 1:
			r = 0.001   # oberes Ende schließen
		var ring := []
		var cring := []
		for k in ncols:
			var ang := TAU * float(k) / float(ncols)
			ring.append(c + (u * cos(ang) + v * sin(ang)) * r)
			var cc := col
			if col_top.r >= 0.0:
				cc = col.lerp(col_top, sv)
			cring.append(cc.darkened(0.35 * maxf(0.0, 1.0 - sv * 4.0)))
		rows.append(ring)
		colrows.append(cring)
	mb.add_grid(rows, colrows)


static func _blob(mb: MB, c: Vector3, r: float, squash: float, amp: float, col_top: Color, col_bot: Color,
		nz: FastNoiseLite, rows_n: int = 7, cols_n: int = 10, flat: bool = false) -> void:
	var rows := []
	var colrows := []
	for i in range(rows_n + 1):
		var phi := PI * float(i) / float(rows_n)
		var ring := []
		var cring := []
		for j in cols_n:
			var th := TAU * float(j) / float(cols_n)
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var f := 1.0 + nz.get_noise_3d(dir.x * 1.8 + c.x * 0.37, dir.y * 1.8 + c.y * 0.37, dir.z * 1.8 + c.z * 0.37) * amp
			ring.append(c + Vector3(dir.x * r * f, dir.y * r * f * squash, dir.z * r * f))
			var cc := col_bot.lerp(col_top, smoothstep(-0.7, 0.9, dir.y))
			var vv := 1.0 + nz.get_noise_3d(dir.x * 4.0 + 9.0, dir.y * 4.0, dir.z * 4.0) * 0.24
			cring.append(Color(cc.r * vv, cc.g * vv, cc.b * vv))
		rows.append(ring)
		colrows.append(cring)
	mb.add_grid(rows, colrows, flat)


static func _noise(seed_value: int) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = seed_value
	nz.frequency = 1.0
	return nz


# ---------------------------------------------------------------- Laub und Nadeln aus Karten
## Bäume bestehen aus Stamm/Ästen (Fläche 0, Vertexfarben) und vielen Karten mit Blatt- bzw. Nadeltextur
## (Fläche 1). Die Beleuchtung der Karten folgt einer Kugel um die Krone: dadurch wirkt sie weich und rund.
const FOLIAGE_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float cutoff = 0.42;
uniform float snow = 0.0;
uniform float wind = 1.0;
// Windschwanken auf der GPU: der Wipfel schwingt stärker als der Fuß, die Blätter flattern zusätzlich.
// Die Phase hängt nur von x ab (z wandert mit dem Laufband und würde flimmern).
void vertex() {
	float h = max(VERTEX.y, 0.0);
	float ph = TIME * 1.6 + NODE_POSITION_WORLD.x * 0.31;
	float sway = sin(ph) * 0.6 + sin(ph * 2.3 + 1.7) * 0.4;
	VERTEX.x += sway * h * 0.018 * wind;
	VERTEX.z += sin(ph * 0.8 + 0.9) * h * 0.010 * wind;
	float rad = length(VERTEX.xz);
	float flutter = sin(TIME * 4.2 + VERTEX.x * 3.1 + VERTEX.z * 2.7 + VERTEX.y * 1.9);
	VERTEX += vec3(flutter, flutter * 0.6, -flutter) * 0.014 * rad * wind;
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 lum = vec3(dot(t.rgb, vec3(0.3, 0.5, 0.2)));
	ALBEDO = mix(t.rgb * COLOR.rgb, COLOR.rgb * (0.34 + lum * 0.62), snow);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ROUGHNESS = 0.9;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = ALBEDO * 0.3;
}
"""


## Sammelt die Eckpunkte aller Teile mit demselben Material (für _merge_meshes).
class MergeGroup:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var i := PackedInt32Array()
	var has_color := false


class CardMB:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()

	## Karte mit Mittelpunkt c, halber Breite ax und halber Länge ay (ay zeigt zur Spitze, uv.y = 0).
	func add_card(c: Vector3, ax: Vector3, ay: Vector3, crown: Vector3, up_bias: float, col: Color) -> void:
		var base := verts.size()
		var corners := [c - ax - ay, c + ax - ay, c - ax + ay, c + ax + ay]
		var cuv := [Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 0)]
		for i in 4:
			var p: Vector3 = corners[i]
			var n := ((p - crown) + Vector3(0, up_bias, 0)).normalized()
			verts.append(p)
			norms.append(n)
			cols.append(col)
			uvs.append(cuv[i])
		idx.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])

	func add_to(m: ArrayMesh, mat: Material) -> void:
		if verts.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(m.get_surface_count() - 1, mat)


static func _stamp(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


## Blattbüschel: viele kleine, sich überlappende Blätter in einem unregelmäßigen Kreis.
static func _leaf_tex() -> ImageTexture:
	if _cache.has("leaf_tex"):
		return _cache["leaf_tex"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.45, 0.6, 0.25, 0.0))
	for i in 95:
		var a := rng.randf() * TAU
		var d := 56.0 * sqrt(rng.randf())
		var cx := 64.0 + cos(a) * d
		var cy := 64.0 + sin(a) * d
		var ang := rng.randf() * PI
		var rx := rng.randf_range(4.5, 7.0)
		var ry := rng.randf_range(9.0, 14.0)
		var v := rng.randf_range(0.5, 1.0)
		var base := Color(0.55 * v + 0.2, 0.80 * v + 0.12, 0.38 * v + 0.05)
		var ca := cos(ang)
		var sa := sin(ang)
		for py in range(int(cy) - 16, int(cy) + 17):
			for px in range(int(cx) - 16, int(cx) + 17):
				var dx := float(px) - cx
				var dy := float(py) - cy
				var lx := dx * ca + dy * sa
				var ly := -dx * sa + dy * ca
				var e := (lx / rx) * (lx / rx) + (ly / ry) * (ly / ry)
				if e <= 1.0:
					var shade := 0.82 + 0.28 * (-ly / ry) * 0.5 + 0.1
					if absf(lx) < 0.8:
						shade *= 0.82   # Mittelrippe
					var c := Color(base.r * shade, base.g * shade, base.b * shade, 1.0)
					_stamp(img, px, py, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache["leaf_tex"] = t
	return t


## Nadelzweig: Mittelrippe mit vielen schräg nach vorn stehenden Nadeln.
static func _frond_tex() -> ImageTexture:
	if _cache.has("frond_tex"):
		return _cache["frond_tex"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.3, 0.5, 0.3, 0.0))
	for k in 58:
		var t := float(k) / 57.0
		var y := 122.0 - t * 116.0
		var len := 52.0 * (1.0 - t * 0.8) + rng.randf_range(-3.0, 3.0)
		for side in [-1.0, 1.0]:
			var a := deg_to_rad(rng.randf_range(38.0, 58.0))
			var v := rng.randf_range(0.55, 1.0)
			var col := Color(0.30 * v + 0.12, 0.62 * v + 0.14, 0.34 * v + 0.10, 1.0)
			var steps := int(len)
			for st in steps:
				var f := float(st)
				var px := 64.0 + float(side) * f * cos(a)
				var py := y - f * sin(a)
				var shade := 0.75 + 0.35 * (f / len)
				var c := Color(col.r * shade, col.g * shade, col.b * shade, 1.0)
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						if absi(ox) + absi(oy) <= 1:
							_stamp(img, int(px) + ox, int(py) + oy, c)
	for yy in range(4, 124):
		for ox in range(-1, 2):
			_stamp(img, 64 + ox, yy, Color(0.28, 0.20, 0.12, 1.0))
	img.generate_mipmaps()
	var tx := ImageTexture.create_from_image(img)
	_cache["frond_tex"] = tx
	return tx


static func _foliage_mat(kind: String) -> ShaderMaterial:
	var key := "foliage_" + kind
	if _cache.has(key):
		return _cache[key]
	var sh := Shader.new()
	sh.code = FOLIAGE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", _leaf_tex() if kind == "leaf" else _frond_tex())
	m.set_shader_parameter("snow", 1.0 if kind == "frond_snow" else 0.0)
	_cache[key] = m
	return m


static func _wood_mat() -> StandardMaterial3D:
	var m := shared("tree_mat", Color.WHITE, 0.0, 0.88)
	(m as StandardMaterial3D).vertex_color_use_as_albedo = true
	return m as StandardMaterial3D


static func _rand_basis(rng: RandomNumberGenerator) -> Basis:
	var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
	return Basis(axis, rng.randf() * TAU)


## Material für Low-Poly-Pflanzen: Vertexfarben, beidseitig sichtbar (Blätter sind dünne Flächen).
static func _lp_mat() -> StandardMaterial3D:
	var m := shared("lp_mat", Color.WHITE, 0.0, 0.85) as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Einzelnes Dreieck mit flacher Schattierung; die Vorderseite zeigt zur Seite von `hint`.
static func _ftri(mb: MB, a: Vector3, b: Vector3, c: Vector3, col: Color, hint: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length() < 0.000001:
		return
	var bb := b
	var cc := c
	if n.dot(hint) < 0.0:
		bb = c
		cc = b
		n = -n
	mb._tri(a, bb, cc, n, col, col, col, 1.0)


## Blattbüschel/Zweig: gefaltete, spitze Raute (4 Dreiecke) von `root` nach außen, Spitze hängt durch.
static func _slab(mb: MB, root: Vector3, dir: Vector3, length: float, width: float, droop: float, col: Color) -> void:
	var tip := root + dir * length + Vector3(0, -droop * length, 0)
	var side := Vector3.UP.cross(dir).normalized()
	var mid := root + dir * length * 0.42 + Vector3(0, -droop * length * 0.30, 0)
	var ridge := mid + Vector3(0, width * 0.30, 0)
	var ml := mid + side * width
	var mr := mid - side * width
	var lt := Color(col.r * 1.10, col.g * 1.10, col.b * 1.10)
	var dk := Color(col.r * 0.88, col.g * 0.88, col.b * 0.88)
	_ftri(mb, root, ml, ridge, lt, Vector3.UP)
	_ftri(mb, ml, tip, ridge, col, Vector3.UP)
	_ftri(mb, tip, mr, ridge, dk, Vector3.UP)
	_ftri(mb, mr, root, ridge, col, Vector3.UP)


## Kiefer/Fichte: schlanker rotbrauner Stamm, Astkränze aus Nadelzweigen (Karten mit Nadeltextur).
## lod = true: grobe Fernversion mit gleicher Höhe und Breite, aber nur etwa einem Drittel der Dreiecke.
static func _pine_mesh(seed_value: int, tall: bool = false, snowy: bool = false, lod: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var cards := CardMB.new()
	var h := rng.randf_range(10.0, 13.0) if tall else rng.randf_range(6.0, 8.0)
	var whorls := rng.randi_range(11, 13) if tall else rng.randi_range(10, 12)
	var start := 0.30 if tall else 0.16
	var r0 := rng.randf_range(1.8, 2.3)
	if lod:
		whorls = maxi(7, whorls * 3 / 4)   # ein Viertel weniger Astkränze, dafür breitere Zweige (sonst wirkt er in der Ferne zu dünn)
	var trunk_c := Color(0.20, 0.145, 0.10) if snowy else Color(0.22, 0.14, 0.09)
	_tube(mb, Vector3(0, -0.25, 0), Vector3(0, h * 0.97, 0), 0.24 if tall else 0.2, 0.05, trunk_c, 6, 0.22, trunk_c.darkened(0.2))   # endet im Grün: keine kahle Holzspitze
	var shade := rng.randf_range(0.85, 1.12)
	var crown := Vector3(0, h * 0.5 + 0.6, 0)
	for w in whorls:
		var f := float(w) / float(whorls - 1)
		var y0 := h * (start + (0.97 - start) * f)
		var r := r0 * (1.0 - f * 0.93) + 0.10
		var nb := (8 if f < 0.85 else 5) if lod else (9 if f < 0.85 else 6)
		var twist := rng.randf() * TAU
		for j in nb:
			var ang := twist + TAU * float(j) / float(nb) + rng.randf_range(-0.2, 0.2)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var len := r * rng.randf_range(0.85, 1.15) + 0.35
			var droop := rng.randf_range(0.30, 0.55) * (1.0 - f * 0.4)
			droop -= smoothstep(0.68, 1.0, f) * 1.0   # oben zeigen die Zweige nach oben: ergibt eine Spitze
			var fwd := (dir + Vector3(0, -droop, 0)).normalized()
			var st := Vector3(0, y0 + rng.randf_range(-0.1, 0.25), 0) + dir * 0.12
			var side := Vector3.UP.cross(fwd).normalized()
			var half_w := (0.42 + 0.22 * (1.0 - f) - 0.12 * smoothstep(0.7, 1.0, f)) * (1.22 if lod else 1.0)
			var tint := Color(0.50, 0.66, 0.42) * shade * rng.randf_range(0.85, 1.1) * (0.82 + 0.3 * f)
			if snowy:
				# Sky3D beleuchtet Nadeln dunkler: dort mehr Schneeanteil, im eigenen Himmel wie bisher
				var snow_share := rng.randf_range(0.40, 0.80) if sky3d else rng.randf_range(0.20, 0.55)
				tint = Color(0.14, 0.28, 0.20).lerp(Color(0.97, 0.98, 1.0), snow_share) * rng.randf_range(0.92, 1.05)
			tint.a = 1.0
			var mid := st + fwd * len * 0.5
			# flacher Zweig und ein zweiter, schräg gedrehter Zweig für Volumen
			cards.add_card(mid, side * half_w, fwd * len * 0.5, crown, 0.4, tint)
			var tilt := side.rotated(fwd, deg_to_rad(rng.randf_range(50.0, 70.0)))
			cards.add_card(mid + Vector3(0, 0.05, 0), tilt * half_w * 0.9, fwd * len * 0.46, crown, 0.4, tint * 0.95)
	# Gipfeltrieb: steil nach oben stehende Nadelzweige bilden die Spitze
	var spikes := 5 if lod else 9
	for k in spikes:
		var tang := TAU * float(k) / float(spikes) + rng.randf_range(-0.3, 0.3)
		var tdir := Vector3(cos(tang), 0.0, sin(tang))
		var tf := (tdir * 0.16 + Vector3.UP).normalized()
		var tl := h * 0.11 + rng.randf_range(0.0, 0.3)
		var ts := Vector3.UP.cross(tf).normalized()
		var tt := Color(0.56, 0.72, 0.46) * shade
		if snowy:
			tt = Color(0.80, 0.86, 0.92)
		tt.a = 1.0
		cards.add_card(Vector3(0, h * 0.88, 0) + tf * tl * 0.5, ts * 0.26, tf * tl * 0.5, crown, 0.4, tt)
	# senkrechter Wipfel aus zwei gekreuzten Nadelkarten: eine geschlossene grüne Spitze
	var wip := Color(0.58, 0.74, 0.48) * shade
	if snowy:
		wip = Color(0.84, 0.90, 0.95)
	wip.a = 1.0
	var wl := h * 0.20
	cards.add_card(Vector3(0, h * 0.86 + wl * 0.5, 0), Vector3(0.24, 0, 0), Vector3(0, wl * 0.5, 0), crown, 0.4, wip)
	cards.add_card(Vector3(0, h * 0.86 + wl * 0.5, 0), Vector3(0, 0, 0.24), Vector3(0, wl * 0.5, 0), crown, 0.4, wip)
	var m := mb.build()
	m.surface_set_material(0, _wood_mat())
	cards.add_to(m, _foliage_mat("frond_snow" if snowy else "frond"))
	return m


## Winzige Nadelbaum-Silhouette für den fernen Wald: 4 Astkränze mit je 4 Karten, kein Stamm (etwa 40 Dreiecke).
## Höhe und Breite wie bei _pine_mesh mit demselben Startwert.
static func _pine_far_mesh(seed_value: int, tall: bool = false, snowy: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cards := CardMB.new()
	var h := rng.randf_range(10.0, 13.0) if tall else rng.randf_range(6.0, 8.0)
	var whorls_unused := rng.randi_range(11, 13) if tall else rng.randi_range(10, 12)   # verbraucht dieselben Zufallszahlen
	var start := 0.30 if tall else 0.16
	var r0 := rng.randf_range(1.8, 2.3)
	var crown := Vector3(0, h * 0.5 + 0.6, 0)
	var shade := rng.randf_range(0.85, 1.12) * 0.8
	for w in 4:
		var f := float(w) / 3.0
		var y0 := h * (start + (0.97 - start) * f)
		var r := r0 * (1.0 - f * 0.93) + 0.10
		var twist := rng.randf() * TAU
		for j in 4:
			var ang := twist + TAU * float(j) / 4.0
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var len := r + 0.5
			var droop := 0.4 - smoothstep(0.6, 1.0, f) * 0.9
			var fwd := (dir + Vector3(0, -droop, 0)).normalized()
			var side := Vector3.UP.cross(fwd).normalized()
			var tint := Color(0.40, 0.55, 0.36) * shade * (0.85 + 0.3 * f)
			if snowy:   # verschneit: dunkles Grün mit viel Schneeanteil, wie die Nahversion
				tint = Color(0.14, 0.28, 0.20).lerp(Color(0.97, 0.98, 1.0), 0.65 if sky3d else 0.45) * (shade / 0.8) * (0.9 + 0.2 * f)
			tint.a = 1.0
			cards.add_card(Vector3(0, y0, 0) + dir * 0.12 + fwd * len * 0.5, side * (1.1 + 0.4 * (1.0 - f)), fwd * len * 0.5, crown, 0.4, tint)
	var tip := Color(0.50, 0.65, 0.42) * shade
	if snowy:
		tip = Color(0.84, 0.90, 0.95)
	tip.a = 1.0
	cards.add_card(Vector3(0, h * 0.9, 0), Vector3(0.35, 0, 0), Vector3(0, h * 0.12, 0), crown, 0.4, tip)
	var m := ArrayMesh.new()
	cards.add_to(m, _foliage_mat("frond_snow" if snowy else "frond"))
	return m


## Verschmilzt mehrere Meshes zu einem: parts = Liste von [Mesh, Transform3D]. Teile mit demselben Material
## landen in derselben Fläche, die Zeichenaufrufe hängen also nur an der Zahl der Materialien, nicht der Bäume.
static func _merge_meshes(parts: Array) -> ArrayMesh:
	var groups := {}
	for part in parts:
		var mesh: Mesh = part[0]
		var xf: Transform3D = part[1]
		for si in mesh.get_surface_count():
			var mat: Material = part[2] if part.size() > 2 else mesh.surface_get_material(si)
			var arr: Array = mesh.surface_get_arrays(si)
			if not groups.has(mat):
				groups[mat] = MergeGroup.new()
			var g: MergeGroup = groups[mat]
			var base := g.v.size()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			g.v.append_array(xf * verts)
			var norms = arr[Mesh.ARRAY_NORMAL]
			if norms != null:
				var nb := xf.basis.inverse().transposed()   # stimmt auch bei ungleichmäßiger Skalierung
				var nt: PackedVector3Array = Transform3D(nb, Vector3.ZERO) * (norms as PackedVector3Array)
				if not nb.get_scale().is_equal_approx(Vector3.ONE):
					for ni in nt.size():
						nt[ni] = nt[ni].normalized()
				g.n.append_array(nt)
			var cols = arr[Mesh.ARRAY_COLOR]
			if cols != null:
				g.c.append_array(cols as PackedColorArray)
				g.has_color = true
			else:
				var white := PackedColorArray()
				white.resize(verts.size())
				white.fill(Color.WHITE)
				g.c.append_array(white)   # Teile ohne Vertexfarbe: weiß, damit die Felder gleich lang bleiben
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			if uvs != null:
				g.u.append_array(uvs as PackedVector2Array)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX].duplicate()
			for ii in idx.size():
				idx[ii] += base
			g.i.append_array(idx)
	var out := ArrayMesh.new()
	for mat in groups:
		var g: MergeGroup = groups[mat]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		if g.n.size() == g.v.size():
			arrays[Mesh.ARRAY_NORMAL] = g.n
		if g.has_color and g.c.size() == g.v.size():
			arrays[Mesh.ARRAY_COLOR] = g.c
		if g.u.size() == g.v.size():
			arrays[Mesh.ARRAY_TEX_UV] = g.u
		arrays[Mesh.ARRAY_INDEX] = g.i
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## Wald in der Tiefe: ein 24,5 m langes Stück Wald hinter dem Baumstreifen am Straßenrand, aus vielen groben
## Bäumen zu einem einzigen Mesh verschmolzen. x läuft von der Straßenmitte nach rechts (links wird gespiegelt).
## Nah (SLAB_NEAR) stehen grobe Nadel- und Laubbäume, dahinter (SLAB_FAR) nur noch winzige Nadelbaum-Silhouetten.
## density (0..1) lichtet den Wald aus (Einstellung "Bewuchsdichte").
static func forest_slab_mesh(seed_value: int, density: float = 1.0, snowy: bool = false) -> ArrayMesh:
	var key := "slab_%d_%d%s" % [seed_value, int(density * 100.0), "s" if snowy else ""]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pines := _variants("spine_lod", SNOW_PINE_VARIANTS) if snowy else _variants("pine_lod", PINE_VARIANTS)
	var leafs := _variants("leaf_lod", LEAF_VARIANTS)   # im Schnee nicht benutzt
	var fars := _variants("spine_far", SNOW_PINE_VARIANTS) if snowy else _variants("pine_far", PINE_VARIANTS)
	var parts := []
	for band in 2:
		var range_x: Vector2 = SLAB_NEAR if band == 0 else SLAB_FAR
		var step := 7.5 if band == 0 else 11.0
		var cols := maxi(1, roundi((range_x.y - range_x.x) / step))
		var rows := maxi(1, roundi(SLAB_LEN / step))
		var cw := (range_x.y - range_x.x) / float(cols)
		var rh := SLAB_LEN / float(rows)
		for cx in cols:
			for rz in rows:
				var px := range_x.x + (float(cx) + 0.5) * cw + rng.randf_range(-0.4, 0.4) * cw
				var pz := -SLAB_LEN * 0.5 + (float(rz) + 0.5) * rh + rng.randf_range(-0.4, 0.4) * rh
				var roll := rng.randf()
				var pick := rng.randi()
				var s := rng.randf_range(0.85, 1.5) if band == 0 else rng.randf_range(1.0, 1.8)
				var yaw := rng.randf() * TAU
				if rng.randf() > density:
					continue
				var mesh: Mesh
				if band == 1:
					mesh = fars[pick % fars.size()]
				elif roll < 0.3 and not snowy:
					mesh = leafs[pick % leafs.size()]
				else:
					mesh = pines[pick % pines.size()]
				var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
				parts.append([mesh, Transform3D(basis, Vector3(px, 0.0, pz))])
	var m := _merge_meshes(parts)
	_cache[key] = m
	return m


## Wüste in der Tiefe: hinter dem Straßenrand locker verstreute Kakteen, Dornbüsche und kleine Felsen.
## Wie der Wald (forest_slab_mesh): ein verschmolzenes Mesh je Stück, SLAB_LEN lang, 8 je Seite.
static func desert_slab_mesh(seed_value: int, density: float = 1.0) -> ArrayMesh:
	var key := "dslab_%d_%d" % [seed_value, int(density * 100.0)]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cacti := _variants("cactus", 6)
	var rocks := _variants("drock", 4)
	var bushes := _variants("drybush", 4)
	var parts := []
	# Nur Kleinzeug (Kakteen, Dornbüsche, flache Felsen) und locker gestreut: große Brocken würden am Ringende sichtbar
	# aufpoppen, weil die verschmolzenen Stücke nicht einzeln ausblenden können. Tafelberge stehen als Einzelobjekte (mit Fade).
	for band in 2:
		var range_x: Vector2 = DSLAB_NEAR if band == 0 else DSLAB_FAR
		var step := 15.0 if band == 0 else 28.0
		var cols := maxi(1, roundi((range_x.y - range_x.x) / step))
		var rows := maxi(1, roundi(SLAB_LEN / step))
		var cw := (range_x.y - range_x.x) / float(cols)
		var rh := SLAB_LEN / float(rows)
		for cx in cols:
			for rz in rows:
				var px := range_x.x + (float(cx) + 0.5) * cw + rng.randf_range(-0.4, 0.4) * cw
				var pz := -SLAB_LEN * 0.5 + (float(rz) + 0.5) * rh + rng.randf_range(-0.4, 0.4) * rh
				var roll := rng.randf()
				var pick := rng.randi()
				var s := rng.randf_range(0.9, 1.3)
				var yaw := rng.randf() * TAU
				if rng.randf() > density * 0.65:
					continue
				var mesh: Mesh
				if roll < 0.45:
					mesh = cacti[pick % cacti.size()]
					s *= 1.25 if band == 1 else 1.0
				elif roll < 0.75:
					mesh = bushes[pick % bushes.size()]
				else:
					mesh = rocks[pick % rocks.size()]
					s *= 0.8 if band == 0 else 1.2
				var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
				parts.append([mesh, Transform3D(basis, Vector3(px, 0.0, pz))])
	var m := _merge_meshes(parts)
	var tmat := shared("tree_mat", Color.WHITE, 0.0, 0.88)   # Felsen und Kakteen haben keine eigene Oberfläche: Vertexfarben
	(tmat as StandardMaterial3D).vertex_color_use_as_albedo = true
	for si in m.get_surface_count():
		if m.surface_get_material(si) == null:
			m.surface_set_material(si, tmat)
	_cache[key] = m
	return m


## Laubbaum mit gegabeltem Stamm und einer Krone aus vielen Blattkarten.
## kind: 0 = Grün, 1 = Herbst, 2 = Birke
## lod = true: grobe Fernversion. Krone und Äste bleiben identisch (die Zufallszahlen werden gleich verbraucht),
## nur jede dritte Blattkarte wird gezeichnet, dafür größer.
static func _leaf_mesh(seed_value: int, kind: int, lod: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var cards := CardMB.new()
	var trunk := Color(0.24, 0.16, 0.09)
	var trunk_top := Color(0.20, 0.14, 0.08)
	var greens := [Color(0.42, 0.62, 0.28), Color(0.50, 0.68, 0.30), Color(0.36, 0.56, 0.26), Color(0.58, 0.70, 0.30)]
	var base := Color(0.45, 0.62, 0.28)
	if kind == 1:
		var autumn := [Color(0.95, 0.55, 0.20), Color(0.85, 0.35, 0.15), Color(0.95, 0.75, 0.25)]
		base = autumn[rng.randi() % autumn.size()]
	elif kind == 2:
		base = Color(0.62, 0.74, 0.32)
		trunk = Color(0.50, 0.48, 0.44)
		trunk_top = Color(0.36, 0.34, 0.31)
	else:
		base = greens[rng.randi() % greens.size()]
	var height := rng.randf_range(2.3, 3.1) if kind != 2 else rng.randf_range(3.2, 4.0)
	_tube(mb, Vector3(0, -0.15, 0), Vector3(0.05, height, 0.03), 0.27 if kind != 2 else 0.15, 0.13 if kind != 2 else 0.08, trunk, 8, 0.25 if kind != 2 else 0.1, trunk_top)
	var nb := rng.randi_range(9, 12) if kind != 2 else rng.randi_range(7, 9)
	var spread := 1.5 if kind != 2 else 1.15
	var crown := Vector3(0, height + 0.5, 0)
	for i in nb:
		var ang := rng.randf() * TAU
		var rad := rng.randf_range(0.25, 1.0) * spread
		var cy := height + rng.randf_range(-0.2, 1.4) * (1.0 if kind != 2 else 0.85)
		var cpos := Vector3(cos(ang) * rad, cy, sin(ang) * rad)
		if rad > 0.55 * spread:
			_tube(mb, Vector3(0, height - 0.3, 0), cpos * 0.8 + Vector3(0, -0.2, 0), 0.12 if kind != 2 else 0.07, 0.05, trunk_top, 5)
		var bsize := rng.randf_range(0.7, 1.1) * (1.0 if kind != 2 else 0.85)
		var card_scale := 1.6 if lod else 1.0
		for k in 26:
			var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 1.0), rng.randf_range(-1, 1)).limit_length(1.0) * bsize
			var b := _rand_basis(rng)
			var half := rng.randf_range(0.34, 0.52) * (1.0 if kind != 2 else 0.85)
			var p := cpos + off
			var up_amt := clampf((p.y - height) / 1.8 + 0.4, 0.0, 1.0)
			var v := rng.randf_range(0.85, 1.12) * (0.62 + 0.5 * up_amt)
			var col := Color(base.r * v, base.g * v, base.b * v, 1.0)
			if lod and k % 3 != 0:
				continue
			cards.add_card(p, b.x * half * card_scale, b.y * half * card_scale, crown, 0.5, col)
	var m := mb.build()
	m.surface_set_material(0, _wood_mat())
	cards.add_to(m, _foliage_mat("leaf"))
	return m


## Baumstumpf mit Wurzelanlauf und hellem Schnitt oben.
static func _stump_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var r := rng.randf_range(0.30, 0.52)
	var h := rng.randf_range(0.35, 0.8)
	var bark := Color(0.26, 0.17, 0.10)
	var top := Vector3(rng.randf_range(-0.04, 0.04), h, rng.randf_range(-0.04, 0.04))
	_tube(mb, Vector3(0, -0.15, 0), top, r, r * 0.88, bark, 9, 0.18, bark)
	_tube(mb, top - Vector3(0, 0.03, 0), top + Vector3(0, 0.005, 0), r * 0.86, r * 0.86, Color(0.74, 0.56, 0.34), 9)   # heller Schnitt
	return mb.build()


## Umgestürzter Stamm mit hellen Schnittflächen und ein paar Aststummeln.
static func _log_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var length := rng.randf_range(3.0, 4.4)
	var r := rng.randf_range(0.22, 0.38)
	var bark := Color(0.25, 0.17, 0.11)
	var cut := Color(0.74, 0.56, 0.34)
	var a := Vector3(-length * 0.5, r * 0.85, 0)
	var b := Vector3(length * 0.5, r * 0.85 + rng.randf_range(-0.05, 0.12), rng.randf_range(-0.15, 0.15))
	var mid := (a + b) * 0.5
	_tube(mb, mid, a, r, r * 0.92, bark, 8, 0.0, bark)
	_tube(mb, mid, b, r, r * 0.80, bark, 8, 0.0, bark)
	var da := (a - mid).normalized()
	var db := (b - mid).normalized()
	_tube(mb, a - da * 0.03, a + da * 0.005, r * 0.90, r * 0.90, cut, 8)
	_tube(mb, b - db * 0.03, b + db * 0.005, r * 0.78, r * 0.78, cut, 8)
	for k in rng.randi_range(1, 3):
		var p := mid + (b - a) * rng.randf_range(-0.35, 0.35) + Vector3(0, r * 0.7, 0)
		_tube(mb, p, p + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.35, 0.7), rng.randf_range(-0.4, 0.4)), 0.07, 0.03, bark, 5)
	return mb.build()


static func _bush_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cards := CardMB.new()
	var base := Color(0.34, 0.54, 0.22).lerp(Color(0.50, 0.66, 0.28), rng.randf())
	var crown := Vector3(0, 0.1, 0)
	for k in 34:
		var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.0, 0.9), rng.randf_range(-0.8, 0.8)).limit_length(1.0)
		off = Vector3(off.x * 1.0, off.y * 0.8, off.z)
		var b := _rand_basis(rng)
		var half := rng.randf_range(0.35, 0.6)
		var v := rng.randf_range(0.8, 1.1) * (0.6 + 0.5 * off.y)
		cards.add_card(off + Vector3(0, 0.25, 0), b.x * half, b.y * half, crown, 0.5, Color(base.r * v, base.g * v, base.b * v, 1.0))
	var m := ArrayMesh.new()
	cards.add_to(m, _foliage_mat("leaf"))
	return m


static func _rock_mesh(seed_value: int, red: bool = false, snowy: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := _noise(seed_value)
	var mb := MB.new()
	var base := Color(0.48, 0.46, 0.43).lerp(Color(0.40, 0.42, 0.45), rng.randf())
	if red:
		base = Color(0.60, 0.34, 0.22).lerp(Color(0.74, 0.50, 0.32), rng.randf())
	var rtop := base.lightened(0.18)
	if snowy:
		rtop = Color(0.94, 0.96, 1.0)
		base = Color(0.52, 0.54, 0.58)
	_blob(mb, Vector3(0, 0.25, 0), rng.randf_range(0.8, 1.2), 0.62, 0.5, rtop, base.darkened(0.3), nz, 5, 8, true)
	if rng.randf() < 0.7:
		_blob(mb, Vector3(rng.randf_range(0.8, 1.2), 0.12, rng.randf_range(-0.4, 0.4)), rng.randf_range(0.3, 0.55), 0.7, 0.5, rtop if snowy else base.lightened(0.1), base.darkened(0.3), nz, 5, 7, true)
	return mb.build()


# ---------------------------------------------------------------- Alpen: Berghang
## Ein 8-m-Stück Berghang neben der Straße. Alle Stücke haben an den Z-Rändern dasselbe Querprofil und
## schließen daher nahtlos aneinander. Der Hang steigt direkt aus der Wiese auf: Gras -> Geröll -> Fels -> Schnee.
## Querprofil des Talhangs: Abstand von der Straßenmitte (m) und Höhe (m). Sanfter Fuß mit Wiese, dann Geröll, Fels, Schnee.
const HILL_U := [10.2, 14.0, 19.0, 25.0, 32.0, 40.0, 49.0, 58.0, 68.0, 79.0, 91.0, 104.0, 120.0]
const HILL_H := [-0.1, 0.8, 2.6, 6.0, 11.0, 18.0, 27.0, 37.0, 47.0, 55.0, 58.0, 48.0, -8.0]
const ALPINE_HAZE_TOP := 2.0        # Höhe (m, relativ zur Kamera), unter der der Talnebel dichter wird
const ALPINE_FOGBANK_CHANCE := 0.22   # Wahrscheinlichkeit je Gelände-Gruppe und Seite für eine Nebelbank
const ALPINE_HAZE_BASE := 0.0025     # Grunddichte des Talnebels
const ALPINE_HAZE_DENSITY := 0.025  # Zunahme der Nebeldichte je Meter unter der Obergrenze
const HILL_TREE_LINE := 11.5   # bis zu dieser Hanghöhe (m) wachsen Bäume


## Höhe des Talhangs (ohne Rippen) im Abstand u von der Straßenmitte, bei voller Ausprägung.
static func hill_height(u: float) -> float:
	if u <= float(HILL_U[0]):
		return 0.0
	for i in range(1, HILL_U.size()):
		if u <= float(HILL_U[i]):
			var f := (u - float(HILL_U[i - 1])) / (float(HILL_U[i]) - float(HILL_U[i - 1]))
			return lerpf(float(HILL_H[i - 1]), float(HILL_H[i]), f)
	return float(HILL_H[HILL_H.size() - 1])


static func _hill_mesh(side: float, idx: int, l: float) -> ArrayMesh:
	var us: Array = HILL_U
	var hs: Array = HILL_H
	var nz := 7
	var waves: Array = [[0.0, 1.0, -0.6, 1.0, -0.6, 1.0, 0.0], [0.0, -0.6, 1.0, -0.6, 1.0, -0.6, 0.0], [0.0, 0.8, -0.5, -0.5, 0.9, -0.4, 0.0]]
	var wave: Array = waves[idx % 3]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9000 + idx * 31
	var pts: Array = []
	var cols: Array = []
	for i in us.size():
		var row: Array = []
		var crow: Array = []
		for j in nz:
			var z := -l * 0.5 + l * float(j) / float(nz - 1)
			var u: float = us[i]
			var h: float = hs[i]
			var edge := (j == 0 or j == nz - 1)
			var rib := 0.0
			if not edge and i > 0 and i < us.size() - 1:
				var f := clampf((h - 4.0) / 16.0, 0.0, 1.0)
				rib = float(wave[j]) * rng.randf_range(0.7, 1.3) * f
				u += -rib * 3.5 + rng.randf_range(-1.2, 1.2) * f
				h += rng.randf_range(-3.0, 3.0) * f + rib * 1.0
				z += rng.randf_range(-0.4, 0.4)
			row.append(Vector3(side * u, h, z))
			# Farben (linear): Gras am Fuß, Geröll, geschichteter Fels, Schnee ganz oben
			var c: Color
			var hh := float(hs[i])
			var jit := 0.88 + 0.24 * float((int(hash(Vector2i(i, j + idx * 7))) & 255)) / 255.0
			if hh < 9.0:
				c = Color(0.045, 0.12, 0.02)
			elif hh < 20.0:
				c = Color(0.06, 0.10, 0.04).lerp(Color(0.10, 0.09, 0.075), clampf((hh - 9.0) / 11.0, 0.0, 1.0))
			else:
				var band := 0.80 + 0.30 * float(int(hh / 5.0) % 2)
				c = Color(0.115, 0.10, 0.085) * band
				# Schnee ab etwa 24 m: auf Rippen und Graten früher, in Rinnen später, dazu eine unregelmäßige Schneegrenze
				var sn := float((int(hash(Vector2i(i * 3 + 1, j + idx * 11))) & 255)) / 255.0
				var snow_k := clampf((hh - 24.0 + (sn - 0.5) * 14.0 + rib * 5.0) / 10.0, 0.0, 1.0)
				c = c.lerp(Color(0.64, 0.67, 0.74), snow_k * 0.95)
			var shade := 1.0 + 0.30 * clampf(rib, -1.0, 1.0)   # Rippen heller, Rinnen dunkler
			crow.append(Color(c.r * jit * shade, c.g * jit * shade, c.b * jit * shade, 1.0))
		pts.append(row)
		cols.append(crow)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up_ref := Vector3(-side * 0.5, 1.0, 0.0)
	for i in range(us.size() - 1):
		for j in range(nz - 1):
			var p00: Vector3 = pts[i][j]
			var p01: Vector3 = pts[i][j + 1]
			var p10: Vector3 = pts[i + 1][j]
			var p11: Vector3 = pts[i + 1][j + 1]
			var c00: Color = cols[i][j]
			var c01: Color = cols[i][j + 1]
			var c10: Color = cols[i + 1][j]
			var c11: Color = cols[i + 1][j + 1]
			for tri in [[p00, p10, p11, c00, c10, c11], [p00, p11, p01, c00, c11, c01]]:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var c3: Vector3 = tri[2]
				var nrm := (b - a).cross(c3 - a).normalized()
				if nrm.dot(up_ref) < 0.0:
					nrm = -nrm
				# Godot: Vorderseite = im Uhrzeigersinn gesehen von außen -> (b-a)x(c-a) zeigt dann nach innen
				if (b - a).cross(c3 - a).dot(nrm) > 0.0:
					var tmp := b
					b = c3
					c3 = tmp
					var tc: Color = tri[4]
					tri[4] = tri[5]
					tri[5] = tc
				var avg: Color = ((tri[3] as Color) + (tri[4] as Color) + (tri[5] as Color)) / 3.0
				for v in [a, b, c3]:
					st.set_color(avg)
					st.set_normal(nrm)
					st.add_vertex(v)
	# Stirnseiten schließen (sonst sieht man am Anfang eines Hangabschnitts in den hohlen Hang hinein)
	var cap_col := Color(0.07, 0.06, 0.05, 1.0)
	for e in [0, nz - 1]:
		var cn := Vector3(0.0, 0.0, -1.0 if e == 0 else 1.0)
		for i in range(us.size() - 1):
			var a0: Vector3 = pts[i][e]
			var b0: Vector3 = pts[i + 1][e]
			var a1 := Vector3(a0.x, -7.0, a0.z)
			var b1 := Vector3(b0.x, -7.0, b0.z)
			for t2 in [[a0, b0, b1], [a0, b1, a1]]:
				var pa: Vector3 = t2[0]
				var pb: Vector3 = t2[1]
				var pc: Vector3 = t2[2]
				if (pb - pa).cross(pc - pa).dot(cn) > 0.0:
					var swap := pb
					pb = pc
					pc = swap
				for v2 in [pa, pb, pc]:
					st.set_color(cap_col)
					st.set_normal(cn)
					st.add_vertex(v2)
	return st.commit()


const HILL_SHADER := """
shader_type spatial;
render_mode cull_disabled;
instance uniform float k_far = 1.0;
instance uniform float k_near = 1.0;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_strength = 1.0;
varying vec3 lpos;
varying vec3 lnrm;
void vertex() {
	float t = clamp((VERTEX.z + 4.3) / 8.6, 0.0, 1.0);
	VERTEX.y *= mix(k_far, k_near, t);
	lpos = VERTEX;
	lnrm = NORMAL;
}
void fragment() {
	// Felsstruktur: Farbe der Vertices bleibt, die Textur liefert nur die Struktur darauf (um 1 gemittelt).
	// Koordinaten im Stück (Kachel 4 m, teilt die 8-m-Stücke): Nachbarstücke schließen ohne Naht aneinander.
	vec3 wn = abs(normalize(lnrm));
	wn = wn * wn;
	vec3 tx = texture(rock_tex, lpos.zy * 0.25).rgb;
	vec3 ty = texture(rock_tex, lpos.xz * 0.25).rgb;
	vec3 tz = texture(rock_tex, lpos.xy * 0.25).rgb;
	vec3 tex = (tx * wn.x + ty * wn.y + tz * wn.z) / max(wn.x + wn.y + wn.z, 0.001);
	vec3 avg = textureLod(rock_tex, vec2(0.5), 9.0).rgb;
	vec3 detail = clamp(tex / max(avg, vec3(0.05)), 0.35, 2.2);
	// Nur auf Fels: Gras (grünlich) und Schnee (hell, bläulich) behalten ihre Farbe
	float grass = smoothstep(0.0, 0.04, COLOR.g - COLOR.r * 1.35);
	float snow = smoothstep(0.30, 0.55, COLOR.b);
	float amt = (1.0 - grass) * (1.0 - snow) * rock_strength;
	ALBEDO = COLOR.rgb * mix(vec3(1.0), detail, amt);
	ROUGHNESS = 0.95;
}
"""


## Blendet ein Szenerie-Objekt (samt Kindern) am fernen Ende des Rings weich aus, damit es beim Umsetzen nicht aufpoppt.
## Teile mit eigener Sichtgrenze (Fernversion der Bäume, Kleinzeug) bleiben unverändert.
static func apply_ring_fade(n: Node) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		if g.visibility_range_end == 0.0:
			g.visibility_range_end = RING_FADE_END
			g.visibility_range_end_margin = RING_FADE_LEN
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for ch in n.get_children():
		apply_ring_fade(ch)


## Berghang-Stück. k_far/k_near (pro Instanz) skalieren die Höhe am hinteren/vorderen Rand,
## damit der Hang an den Enden stufenlos auf Geländehöhe ausläuft.
static func make_hill_pair(l: float, idx: int) -> Array:
	if not _cache.has("hill_shader_mat"):
		var sh := Shader.new()
		sh.code = HILL_SHADER
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("rock_tex", load("res://textures/alp_rock_color.jpg"))
		_cache["hill_shader_mat"] = sm
	var m: ShaderMaterial = _cache["hill_shader_mat"]
	var out: Array = []
	for sx in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = _hill_mesh(sx, idx, l)
		mi.material_override = m
		mi.visible = false
		out.append(mi)
	return out


# ---------------------------------------------------------------- Alpen
## Hohe Felswand: geschichtetes Gestein, neigt sich oben von der Straße weg (lokales +x), Schneekappe.
static func _cliff_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var hs := [-3.0, 0.2, 2.5, 7.0, 12.5, 17.5, 22.0, 25.5, 27.0]
	var rxs := [10.0, 8.5, 5.8, 4.8, 4.2, 3.5, 2.8, 2.0, 0.5]
	var rzs := [11.5, 10.0, 8.2, 7.0, 6.5, 5.5, 4.5, 3.0, 0.8]
	var n_pts := 10
	var base := Color(0.22, 0.19, 0.16).lerp(Color(0.19, 0.19, 0.21), rng.randf())
	var rows: Array = []
	var cols: Array = []
	for i in hs.size():
		var ring: Array = []
		var cr: Array = []
		var lean: float = 5.0 * pow(clampf((float(hs[i]) + 3.0) / 30.0, 0.0, 1.0), 1.5)
		for j in n_pts:
			var a := TAU * float(j) / float(n_pts)
			var jr := rng.randf_range(0.8, 1.18)
			ring.append(Vector3(cos(a) * float(rxs[i]) * jr + lean, float(hs[i]), sin(a) * float(rzs[i]) * jr))
			var band := 0.88 + 0.22 * float(i % 2)
			var v := band * rng.randf_range(0.9, 1.08)
			var c := Color(base.r * v, base.g * v, base.b * v, 1.0)
			if i == 0:
				c = base.darkened(0.4)
			elif i == 1:   # Geröllfuß: geht weich ins Gras über
				c = Color(0.20, 0.26, 0.12).lerp(Color(base.r * 0.9, base.g * 0.7, base.b * 0.7, 1.0), rng.randf_range(0.2, 0.7))
			elif i == 2:
				c = Color(base.r * 0.6, base.g * 0.6, base.b * 0.58, 1.0)
			if (i >= 7 and rng.randf() < 0.5 + 0.3 * float(i - 7)) or i == 8:
				c = Color(0.80, 0.82, 0.88)
			cr.append(c)
		rows.append(ring)
		cols.append(cr)
	mb.add_grid(rows, cols, true)
	return mb.build()


# ---------------------------------------------------------------- Wüste
## Saguaro-Kaktus: Stamm mit 0-3 Armen, die erst seitwärts und dann nach oben wachsen.
static func _cactus_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var col := Color(0.38, 0.44, 0.20).lerp(Color(0.48, 0.48, 0.24), rng.randf())
	var top := col.lightened(0.15)
	var h := rng.randf_range(2.8, 4.6)
	_tube(mb, Vector3(0, -0.3, 0), Vector3(0, h, 0), 0.24, 0.19, col, 7, 0.1, top)
	var arms := rng.randi_range(0, 3)
	for i in arms:
		var sd := -1.0 if i % 2 == 0 else 1.0
		var y := h * rng.randf_range(0.30, 0.62)
		var out := rng.randf_range(0.65, 1.05)
		var up := rng.randf_range(0.7, 1.4)
		var z := rng.randf_range(-0.12, 0.12)
		_tube(mb, Vector3(0, y, z), Vector3(sd * out, y + 0.08, z), 0.12, 0.11, col, 6, 0.0, top)
		_tube(mb, Vector3(sd * out, y - 0.05, z), Vector3(sd * out, y + up, z), 0.115, 0.09, col, 6, 0.0, top)
	var m := mb.build()
	m.surface_set_material(0, _wood_mat())
	return m


## Dornbusch: dürre Zweige und ein paar trockene Blattkarten.
static func _dry_bush_mesh(seed_value: int, snowy: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var cards := CardMB.new()
	var base := Color(0.60, 0.48, 0.28).lerp(Color(0.72, 0.60, 0.34), rng.randf())
	if snowy:   # kahle, dunkle Zweige statt sandfarbener
		base = Color(0.34, 0.28, 0.25).lerp(Color(0.42, 0.35, 0.31), rng.randf())
	for i in 18:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.0), rng.randf_range(-1, 1)).normalized()
		var len := rng.randf_range(0.55, 1.05)
		_tube(mb, Vector3(0, -0.05, 0), d * len + Vector3(0, 0.1, 0), 0.04, 0.012, base.darkened(0.2), 4, 0.0, base)
	var crown := Vector3(0, 0.1, 0)
	for k in 12:
		var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.1, 0.8), rng.randf_range(-0.8, 0.8)).limit_length(0.9)
		var b := _rand_basis(rng)
		var half := rng.randf_range(0.25, 0.4)
		var v := rng.randf_range(0.8, 1.1)
		var c := Color(0.95 * v, 0.80 * v, 0.50 * v, 1.0)
		if snowy:   # Schneehauben statt Laub: weißlich, nur etwa die Hälfte der Karten
			if k % 2 == 1:
				continue
			c = Color(0.92 * v, 0.95 * v, 1.0, 1.0)
		cards.add_card(off + Vector3(0, 0.2, 0), b.x * half, b.y * half, crown, 0.5, c)
	var m := mb.build()
	m.surface_set_material(0, _wood_mat())
	cards.add_to(m, _foliage_mat("frond_snow" if snowy else "leaf"))
	return m


## Abgestorbener Baum: kahler, schiefer Stamm mit ein paar Ästen.
static func _dead_tree_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := MB.new()
	var col := Color(0.44, 0.36, 0.30).lerp(Color(0.52, 0.44, 0.36), rng.randf())
	var top := col.lightened(0.25)
	var h := rng.randf_range(2.6, 3.6)
	var lean := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
	_tube(mb, Vector3(0, -0.2, 0), Vector3(0, h, 0) + lean, 0.24, 0.07, col, 6, 0.2, top)
	for i in rng.randi_range(3, 5):
		var f := rng.randf_range(0.45, 0.9)
		var a := Vector3(0, h * f, 0) + lean * f
		var ang := rng.randf() * TAU
		var e := a + Vector3(cos(ang) * rng.randf_range(0.6, 1.2), rng.randf_range(0.3, 0.9), sin(ang) * rng.randf_range(0.6, 1.2))
		_tube(mb, a, e, 0.08, 0.025, col, 5, 0.0, top)
	var m := mb.build()
	m.surface_set_material(0, _wood_mat())
	return m


## Tafelberg: übereinandergestapelte, flach gedrückte Felsplatten in Sandsteinfarben.
static func _butte_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := _noise(seed_value)
	var mb := MB.new()
	var cols := [Color(0.56, 0.28, 0.17), Color(0.78, 0.50, 0.30), Color(0.66, 0.38, 0.22)]
	var layers := rng.randi_range(3, 4)
	for i in layers:
		var r := (3.6 - 0.55 * float(i)) * rng.randf_range(0.9, 1.1)
		var c: Color = cols[(i + rng.randi_range(0, 2)) % cols.size()]
		var ox := rng.randf_range(-0.3, 0.3)
		_blob(mb, Vector3(ox, 0.9 + 1.5 * float(i), 0), r, 0.62, 0.22, c.lightened(0.12), c.darkened(0.2), nz, 5, 9, true)
	return mb.build()


# ---------------------------------------------------------------- Blumen und Pilze (Wald)
static func _flower_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := _noise(seed_value)
	var mb := MB.new()
	var green := Color(0.24, 0.42, 0.15)
	# Blattrosette am Boden
	for i in 6:
		var a := TAU * float(i) / 6.0 + rng.randf_range(-0.3, 0.3)
		_slab(mb, Vector3(0, 0.03, 0), Vector3(cos(a), 0, sin(a)), rng.randf_range(0.28, 0.48), 0.07, 0.12, green * rng.randf_range(0.8, 1.15))
	var cnt := rng.randi_range(6, 9)
	for i in cnt:
		var a := rng.randf() * TAU
		var d := 0.5 * sqrt(rng.randf())
		var o := Vector3(cos(a) * d, 0.0, sin(a) * d)
		var h := rng.randf_range(0.30, 0.65)
		var tip := o + Vector3(rng.randf_range(-0.06, 0.06), h, rng.randf_range(-0.06, 0.06))
		_tube(mb, o, tip, 0.014, 0.010, green, 3)
		var red := rng.randf() < 0.22
		var pet := Color(0.86, 0.14, 0.10) if red else Color(0.98, 0.97, 0.92)
		var np := rng.randi_range(9, 11)
		var pl := rng.randf_range(0.11, 0.14)
		var ax := (Vector3.UP + Vector3(rng.randf_range(-0.25, 0.25), 0.0, 0.85)).normalized()   # Blüte schaut leicht zur Kamera
		var ub := ax.cross(Vector3.RIGHT).normalized()
		var vb := ax.cross(ub).normalized()
		var ph := rng.randf() * TAU
		var hc := tip + ax * 0.01
		for k in np:
			var pa := ph + TAU * float(k) / float(np)
			var pd := ub * cos(pa) + vb * sin(pa)
			var psd := ax.cross(pd).normalized()
			var pc := pet.darkened(0.05) if k % 2 == 0 else pet
			var p1 := hc + pd * pl * 0.30
			var p2 := hc + pd * pl * 0.72 + ax * 0.012
			var pt := hc + pd * pl + ax * 0.02
			var w1 := pl * 0.30
			var w2 := pl * 0.26
			var a1 := p1 + psd * w1
			var b1 := p1 - psd * w1
			var a2 := p2 + psd * w2
			var b2 := p2 - psd * w2
			# gleichmäßige Normale: alle Blütenblätter einer Blüte gleich hell
			var nn := (ax * 0.85 + pd * 0.15)
			mb._tri(hc, a1, b1, nn, pc, pc, pc, 1.0)
			mb._tri(a1, a2, b2, nn, pc, pc, pc, 1.0)
			mb._tri(a1, b2, b1, nn, pc, pc, pc, 1.0)
			mb._tri(a2, pt, b2, nn, pc, pc, pc, 1.0)
		_blob(mb, hc + ax * 0.012, 0.03, 0.8, 0.1, Color(1.0, 0.82, 0.15), Color(0.85, 0.6, 0.1), nz, 3, 5, true)
	var m := mb.build()
	m.surface_set_material(0, _lp_mat())
	return m


static func _mushroom_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := _noise(seed_value)
	var mb := MB.new()
	for i in rng.randi_range(2, 4):
		var o := Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25))
		var h := rng.randf_range(0.12, 0.26)
		_tube(mb, o, o + Vector3(0, h, 0), 0.035, 0.028, Color(0.85, 0.80, 0.68), 5)
		_blob(mb, o + Vector3(0, h, 0), rng.randf_range(0.09, 0.15), 0.55, 0.12, Color(0.90, 0.30, 0.12), Color(0.60, 0.16, 0.08), nz, 4, 7, true)
	return mb.build()


# ---------------------------------------------------------------- Farn und Lichtstrahlen (Wald)
static func _fern_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cards := CardMB.new()
	var crown := Vector3(0, 0.3, 0)
	var shade := rng.randf_range(0.85, 1.15)
	for i in 11:
		var ang := TAU * float(i) / 11.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var len := rng.randf_range(0.8, 1.25)
		var fwd := (dir + Vector3(0, rng.randf_range(0.35, 0.8), 0)).normalized()
		var side := Vector3.UP.cross(fwd).normalized()
		var tint := Color(0.40, 0.58, 0.26) * shade * rng.randf_range(0.8, 1.1)
		tint.a = 1.0
		cards.add_card(dir * 0.08 + fwd * len * 0.5 + Vector3(0, 0.05, 0), side * 0.24, fwd * len * 0.5, crown, 0.3, tint)
	var m := ArrayMesh.new()
	cards.add_to(m, _foliage_mat("frond"))
	return m


## Schräger, weicher Lichtstrahl: zwei gekreuzte Flächen mit additivem Verlauf, Richtung wie die Sonne.
static func _shaft_node(rng: RandomNumberGenerator) -> Node3D:
	if not _cache.has("shaft_mat"):
		var img := Image.create(32, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			var v := float(y) / 127.0
			var along := pow(sin(PI * v), 1.2)
			for x in 32:
				var u := absf(float(x) / 31.0 * 2.0 - 1.0)
				var across := pow(1.0 - u, 1.6)
				var a := along * across
				img.set_pixel(x, y, Color(1.0, 0.86, 0.58, a))
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.albedo_texture = ImageTexture.create_from_image(img)
		sm.albedo_color = Color(1.0, 1.0, 1.0, 0.16)
		sm.no_depth_test = false
		_cache["shaft_mat"] = sm
	var root := Node3D.new()
	var light_dir := Basis.from_euler(Vector3(deg_to_rad(-23.0), deg_to_rad(-38.0), 0.0)) * Vector3(0, 0, -1)
	var up := -light_dir
	var bx := Vector3.UP.cross(up).normalized()
	var bz := bx.cross(up).normalized()
	var length := rng.randf_range(22.0, 32.0)
	var width := rng.randf_range(2.0, 4.0)
	for k in 2:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(width, length)
		q.mesh = qm
		q.material_override = _cache["shaft_mat"]
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bs := Basis(bx, up, bz)
		if k == 1:
			bs = Basis(bz, up, -bx)
		q.basis = bs
		q.position = up * length * 0.5 + Vector3(0, 0.2, 0)
		root.add_child(q)
	return root


## Nebelbank (Alpen): ein paar flache, weiche Schwaden knapp über dem Talgrund. Wenige große Flächen mit Rauschtextur;
## Näherungsblende zum Boden (keine harten Kanten an Gras und Bäumen) und Distanzblende (man fährt hindurch, ohne dass es zuhält).
static func _fogbank_node(rng: RandomNumberGenerator) -> Node3D:
	var key := "fogbank_mat_%d_%s" % [tod, str(rain)]
	if not _cache.has(key):
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var u := float(x) / 63.0 * 2.0 - 1.0
				var v := float(y) / 63.0 * 2.0 - 1.0
				var r := sqrt(u * u + v * v)
				var edge := 1.0 - smoothstep(0.20, 0.88, r)
				var n := 0.5 + 0.25 * sin(u * 5.3 + v * 2.1) + 0.25 * sin(u * 2.7 - v * 6.1 + 1.3)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(edge * (0.55 + 0.6 * n), 0.0, 1.0)))
		var col := Color(0.86, 0.91, 0.97)
		if night:
			col = Color(0.14, 0.18, 0.30)
		elif tod == TOD_EVENING:
			col = Color(0.98, 0.82, 0.72)
		elif tod == TOD_MORNING:
			col = Color(0.95, 0.88, 0.86)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.albedo_texture = ImageTexture.create_from_image(img)
		sm.albedo_color = Color(col.r, col.g, col.b, 0.55)
		sm.disable_fog = true
		sm.proximity_fade_enabled = true
		sm.proximity_fade_distance = 1.8
		sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		sm.distance_fade_min_distance = 3.0
		sm.distance_fade_max_distance = 14.0
		_cache[key] = sm
	var root := Node3D.new()
	for k in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.orientation = PlaneMesh.FACE_Y
		qm.size = Vector2(rng.randf_range(24.0, 38.0), rng.randf_range(18.0, 28.0))
		q.mesh = qm
		q.material_override = _cache[key]
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.rotation.y = rng.randf_range(-0.5, 0.5) + (0.0 if k == 0 else rng.randf_range(-0.3, 0.3))
		q.position = Vector3(rng.randf_range(-6.0, 6.0), 0.9 + float(k) * 0.9, rng.randf_range(-6.0, 6.0))
		root.add_child(q)
	return root


static func _variants(kind: String, count: int) -> Array:
	var key := "var_" + kind
	if _cache.has(key):
		return _cache[key]
	var arr := []
	for i in count:
		match kind:
			"pine":
				arr.append(_pine_mesh(100 + i * 17, i % 2 == 0))
			"pine_lod":
				arr.append(_pine_mesh(100 + i * 17, i % 2 == 0, false, true))
			"spine":
				arr.append(_pine_mesh(150 + i * 17, i % 2 == 0, true))
			"spine_lod":
				arr.append(_pine_mesh(150 + i * 17, i % 2 == 0, true, true))
			"spine_far":
				arr.append(_pine_far_mesh(150 + i * 17, i % 2 == 0, true))
			"cliff":
				arr.append(_cliff_mesh(700 + i * 13))
			"srock":
				arr.append(_rock_mesh(550 + i * 5, false, true))
			"leaf":
				arr.append(_leaf_mesh(200 + i * 13, 0 if i < 9 else 1))
			"birch":
				arr.append(_leaf_mesh(300 + i * 11, 2))
			"pine_far":
				arr.append(_pine_far_mesh(100 + i * 17, i % 2 == 0))
			"stump":
				arr.append(_stump_mesh(900 + i * 7))
			"log":
				arr.append(_log_mesh(950 + i * 11))
			"leaf_lod":
				arr.append(_leaf_mesh(200 + i * 13, 0 if i < 9 else 1, true))
			"birch_lod":
				arr.append(_leaf_mesh(300 + i * 11, 2, true))
			"bush":
				arr.append(_bush_mesh(400 + i * 7))
			"fern":
				arr.append(_fern_mesh(1300 + i * 9))
			"flower":
				arr.append(_flower_mesh(1100 + i * 7))
			"mushroom":
				arr.append(_mushroom_mesh(1200 + i * 5))
			"cactus":
				arr.append(_cactus_mesh(700 + i * 9))
			"drybush":
				arr.append(_dry_bush_mesh(800 + i * 7))
			"sbush":
				arr.append(_dry_bush_mesh(800 + i * 7, true))
			"deadtree":
				arr.append(_dead_tree_mesh(900 + i * 11))
			"butte":
				arr.append(_butte_mesh(1000 + i * 13))
			"drock":
				arr.append(_rock_mesh(600 + i * 5, true))
			_:
				arr.append(_rock_mesh(500 + i * 5))
	_cache[key] = arr
	return arr


## Sprüche auf den Schildern: kleine, freundliche Frechheiten an den Fahrer (obere Zeile klein, untere groß).
const SIGN_JOKES := [
	["Fahrschule Müller:", "Nicht bestanden"],
	["Na, Rennfahrer?", "Lenkrad ist rund"],
	["Tipp des Tages:", "Lenk mal richtig"],
	["Noch ein Crash?", "Bravo, Profi"],
	["Blinker erfunden", "seit 1920"],
	["Gas ist rechts", "Bremse links"],
	["Der Jäger lacht", "über dich"],
	["Dein Fahrstil:", "wie Oma beim Parken"],
	["Gratulation:", "wieder daneben"],
	["Deine Reifen", "weinen schon"],
	["Wir haben Mitleid", "mit deinem Auto"],
	["Kurve kommt", "überraschend, oder?"],
	["Kleiner Tipp:", "Wände bremsen nie"],
	["Führerschein", "aus der Tüte?"],
	["Dein Navi sagt:", "Such dir ein Hobby"],
	["Das Lenkrad ist", "kein Deko-Artikel"],
	["Rückspiegel?", "Nie gehört, was?"],
	["Der Hintermann:", "hat Mitleid"],
	["Du fährst wie", "ein Sack Kartoffeln"],
	["Dein Gaspedal", "hat Heimweh"],
	["Schneller als Oma?", "Fast."],
	["Bremsen kosten", "extra, oder?"],
	["Achtung:", "Fahrer im Anmarsch"],
	["Das Auto kann das", "Du leider nicht"],
	["Fahrstunde 47:", "wieder nix"],
	["Gruß von", "der Leitplanke"],
	["Der Baum war", "zuerst da"],
	["Schilder lesen", "kannst du auch nicht"],
	["Hupen hilft", "dir auch nicht"],
	["Dein Auto will", "den Fahrer wechseln"],
	["Koffein wirkt", "bei dir nicht"],
	["Kurven sind", "nicht optional"],
	["Nur Mut,", "Lenken kommt noch"],
	["Dein Fahrstil", "ist Kunst. Schlechte."],
	["Hier könnte", "dein Können stehen"],
	["Fahrverhalten:", "experimentell"],
	["Danke für", "die Show"],
	["Tipp vom Schild:", "schau nach vorn"],
	["Schnell fahren", "kann jeder. Du nicht."],
	["Rennfahrer wirst du", "in der Fahrschule"],
	["Wer hat dir", "das Lenken erklärt?"],
	["Noch jemand da?", "Ach, nur du"],
	["Dein Auto fragt:", "Wer fährt hier?"],
	["Pssst:", "Die Straße ist links"],
	["Rechts, links, egal", "Du triffst eh"],
	["Seit wann fährst du", "mit geschlossenen Augen?"],
	["Ich bin ein Schild", "und fahre besser"],
	["Dein Fahrlehrer", "hat gekündigt"],
]


## Holzschild mit Spruch (selten "Willkommen in ...") und Text auf beiden Seiten, für alle Umgebungen.
static func _sign_node(rng: RandomNumberGenerator) -> Node3D:
	var l1 := "Willkommen in"
	var l2 := "Staubtal"
	if biome == 0:
		l1 = "Willkommen im"
		l2 = "Tannenwald"
	elif biome == 2:
		l2 = "Frosttal"
	elif biome == 3:
		l2 = "Innenstadt"
	elif biome == 4:
		l2 = "Alpenpass"
	if rng.randf() < 0.8:
		var jk: Array = SIGN_JOKES[rng.randi() % SIGN_JOKES.size()]
		l1 = jk[0]
		l2 = jk[1]
	# Schriftgröße an die Textlänge anpassen, damit nichts über das Brett ragt
	var ps1 := minf(0.0072, 3.4 / (float(l1.length()) * 0.58 * 64.0))
	# lange untere Zeile: auf zwei Zeilen umbrechen (am Leerzeichen nahe der Mitte), das Brett wird dann höher
	var two := false
	if l2.length() > 13 and l2.contains(" "):
		var best := -1
		var bestd := 999
		for ci in l2.length():
			if l2[ci] == " " and absi(ci - l2.length() / 2) < bestd:
				bestd = absi(ci - l2.length() / 2)
				best = ci
		l2 = l2.substr(0, best) + "\n" + l2.substr(best + 1)
		two = true
	var maxlen := 1
	for part in l2.split("\n"):
		maxlen = maxi(maxlen, part.length())
	var ps2 := minf(0.0062 if two else 0.0075, 3.4 / (float(maxlen) * 0.58 * 96.0))
	var bh := 1.75 if two else 1.30
	var by := 3.1 - bh * 0.5
	var sn := Node3D.new()
	var wood := shared("sign_wood", Color(0.30, 0.18, 0.12), 0.0, 0.8)
	for px in [-1.75, 1.75]:
		sn.add_child(box(Vector3(0.16, 3.2, 0.16), wood, Vector3(px, 1.6, 0)))
	sn.add_child(box(Vector3(4.0, bh, 0.10), shared("sign_board", Color(0.26, 0.15, 0.10), 0.0, 0.7), Vector3(0, by, 0)))
	sn.add_child(box(Vector3(3.8, 0.72, 0.12), shared("sign_top", Color(0.90, 0.86, 0.78), 0.0, 0.7), Vector3(0, 3.38, 0)))
	if biome == 2:
		sn.add_child(box(Vector3(4.1, 0.10, 0.18), shared("snow_cap", Color(0.95, 0.97, 1.0), 0.0, 0.9), Vector3(0, 3.78, 0)))
	for sd2 in [0.08, -0.08]:
		var t1 := Label3D.new()
		t1.text = l1
		t1.font_size = 64
		t1.pixel_size = ps1
		t1.modulate = Color(0.50, 0.14, 0.10)
		t1.outline_size = 0
		t1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t1.position = Vector3(0, 3.38, sd2)
		t1.rotation.y = 0.0 if sd2 > 0.0 else PI
		sn.add_child(t1)
		var t2 := Label3D.new()
		t2.text = l2
		t2.font_size = 96
		t2.pixel_size = ps2
		t2.modulate = Color(0.95, 0.88, 0.72)
		t2.outline_size = 0
		t2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t2.position = Vector3(0, by, sd2)
		t2.rotation.y = 0.0 if sd2 > 0.0 else PI
		sn.add_child(t2)
	sn.scale = Vector3.ONE * 2.0   # große Schilder, auch bei hohem Tempo lesbar
	sn.rotation.y = rng.randf_range(-0.30, 0.10)
	return sn


## Schnee-Umgebung: verschneite Fichten, weiße Felsen, kahle Büsche und Bäume.
static func _snow_item(rng: RandomNumberGenerator, force: String, tree_mat: Material) -> Node3D:
	var sk := force
	match force:
		"pine", "leaf", "birch":
			sk = "spine"
		"rock":
			sk = "srock"
		"bush", "drybush":
			sk = "sbush"   # kahler Busch mit Schneehauben (der Wüsten-Dornbusch wäre im Schnee grün)
	if sk == "":
		var r := rng.randf()
		sk = "spine" if r < 0.62 else ("srock" if r < 0.78 else ("sbush" if r < 0.92 else "deadtree"))
	var v := _variants(sk, SNOW_PINE_VARIANTS if sk == "spine" else 4)
	var mi := MeshInstance3D.new()
	var spick := rng.randi() % v.size()
	mi.mesh = v[spick]
	if mi.mesh.surface_get_material(0) == null:
		mi.material_override = tree_mat
	if sk == "spine":   # nah die volle Fichte, weiter weg die grobe Version (wie im Wald)
		mi.visibility_range_end = PINE_LOD_DIST
		mi.visibility_range_end_margin = LOD_FADE
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var far := MeshInstance3D.new()
		far.mesh = _variants("spine_lod", SNOW_PINE_VARIANTS)[spick]
		far.visibility_range_begin = PINE_LOD_DIST
		far.visibility_range_begin_margin = LOD_FADE
		far.visibility_range_end = RING_FADE_END
		far.visibility_range_end_margin = RING_FADE_LEN
		far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.add_child(far)
	var sc := rng.randf_range(0.85, 1.5)
	if sk == "srock":
		sc = rng.randf_range(0.6, 1.7)
	elif sk == "sbush":
		sc = rng.randf_range(0.8, 1.2)
	mi.scale = Vector3.ONE * sc
	mi.rotation.y = rng.randf() * TAU
	return mi


# ---------------------------------------------------------------- Stadt: Straßenrand
static func _pavement_texture() -> ImageTexture:
	if _cache.has("pave_tex"):
		return _cache["pave_tex"]
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	var pr := RandomNumberGenerator.new()
	pr.seed = 31
	var shade := [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		shade[i] = pr.randf_range(-0.06, 0.06)
	for y in 64:
		for x in 64:
			var tile := (y / 32) * 2 + (x / 32)
			var v := 0.86 + float(shade[tile]) + pr.randf_range(-0.025, 0.025)
			if x % 32 < 2 or y % 32 < 2:
				v = 0.58
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["pave_tex"] = tex
	return tex


const CITY_X_REACH := 40.0   # Länge der Querstraße ab dem Fahrbahnrand (bis vor die zweite Häuserreihe)


## Gehweg mit Bordstein, durchgehenden Randlinien und gelegentlichem Zebrastreifen statt Zaun.
static func _city_roadside(n: Node3D, road_half: float, seg_len: float, idx: int) -> void:
	var l := seg_len + 0.6
	var nk := ("n" if night else "") + ("r" if rain else "")
	var kerb := shared("kerb" + nk, Color(0.45, 0.47, 0.58) if night else Color(0.78, 0.78, 0.80), 0.0, 0.9)
	var pk := "pave_mat" + nk
	if not _cache.has(pk):
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = _pavement_texture()
		pm.albedo_color = Color(0.40, 0.42, 0.54) if night else Color(0.64, 0.64, 0.66)
		if rain:
			pm.albedo_color = pm.albedo_color * 0.72
		pm.uv1_scale = Vector3(12.35 / 1.6, l / 1.6, 1.0)
		pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		pm.roughness = 0.35 if rain else 0.9
		_cache[pk] = pm
	var line := shared("line", Color(0.80, 0.80, 0.77), 0.0, 0.8)
	# Gehweg und Zebrastreifen liegen in eigenen Gruppen: an einer Kreuzung (World.scroll) werden sie ausgeblendet.
	var sw := Node3D.new()
	for sx in [-1.0, 1.0]:
		sw.add_child(box(Vector3(0.3, 0.2, l), kerb, Vector3(sx * (road_half + 1.65), 0.1, 0.0)))
		sw.add_child(plane(Vector2(12.35, l), _cache[pk], Vector3(sx * (road_half + 1.8 + 6.175), 0.2, 0.0)))
		n.add_child(plane(Vector2(0.15, l), line, Vector3(sx * (road_half - 0.35), 0.03, 0.0)))
	merge_static_children(sw)
	n.add_child(sw)
	n.set_meta("sidew", sw)
	if idx % 16 == 5:   # Zebrastreifen mit Ampeln (abwechselnd Grün und Rot)
		var zb := Node3D.new()
		for i in range(-7, 8):
			zb.add_child(plane(Vector2(0.5, 4.0), line, Vector3(float(i), 0.035, 0.0)))
		for sx2 in [-1.0, 1.0]:
			_traffic_light(zb, road_half, sx2, idx % 32 == 5)
		merge_static_children(zb)
		n.add_child(zb)
		n.set_meta("zebra", zb)
	var xn := _city_crossing(road_half, seg_len, idx)
	n.add_child(xn)
	n.set_meta("xing", xn)


## Kreuzung (Querstraße) für ein Straßenstück: Asphalt nach beiden Seiten, gestrichelte Mittellinie, Ampeln an den
## fernen Ecken. Bleibt verborgen, bis World.scroll das Stück an eine Kreuzung stellt.
static func _city_crossing(road_half: float, seg_len: float, idx: int) -> Node3D:
	var n := Node3D.new()
	var tint := Color(0.30, 0.31, 0.38) if night else Color(0.16, 0.16, 0.18)
	var asph := ground_mat("xasphalt", tint, Vector2(CITY_X_REACH / 3.0, seg_len / 3.0), 0.8)
	var line := shared("line", Color(0.80, 0.80, 0.77), 0.0, 0.8)
	for sx in [-1.0, 1.0]:
		n.add_child(plane(Vector2(CITY_X_REACH, seg_len), asph, Vector3(sx * (road_half + CITY_X_REACH * 0.5), 0.005, 0.0)))
		for j in 5:   # Mittellinie der Querstraße
			n.add_child(plane(Vector2(3.0, 0.18), line, Vector3(sx * (road_half + 3.0 + 7.0 * float(j)), 0.015, 0.0)))
		_traffic_light(n, road_half, sx, idx % 2 == 0, -(seg_len * 0.5 + 0.8))
	return _feature_finish(n)


static func _pbox(parent: Node3D, size: Vector3, m: Material, pos: Vector3) -> void:
	var b := box(size, m, pos + Vector3(0.0, 0.5, 0.0))   # +0.5: Gehwegoberkante liegt über dem Knotenursprung
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(b)


## Geparktes Auto am Bordstein (Kulisse). Der Knoten sitzt 0,3 unter der Straße, das Auto wird darüber angehoben.
static func _parked_car(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var kinds := [0, 0, 1, 3, 3, 4]
	var pal := [Color(0.06, 0.06, 0.07), Color(0.62, 0.63, 0.66), Color(0.08, 0.12, 0.25), Color(0.35, 0.07, 0.09),
		Color(0.85, 0.30, 0.12), Color(0.15, 0.55, 0.60), Color(0.92, 0.88, 0.80), Color(0.30, 0.32, 0.55)]
	var car := build_car(int(kinds[rng.randi() % kinds.size()]), pal[rng.randi() % pal.size()], false, 0)
	car.position = Vector3(0, 0.3, 0)
	n.add_child(car)
	return n


## Ampel am Zebrastreifen: Mast auf dem Gehweg, Ausleger über die Fahrbahn, Signalkopf zum Fahrer.
static func _traffic_light(n: Node3D, road_half: float, sx: float, green: bool, z0: float = 0.0) -> void:
	var metal := shared("lamp_pole", Color(0.30, 0.32, 0.35), 0.3, 0.5)
	var px := sx * (road_half + 2.6)
	var parts := [
		[Vector3(0.14, 4.2, 0.14), Vector3(px, 2.3, z0), metal],
		[Vector3(5.0, 0.10, 0.10), Vector3(px - sx * 2.5, 4.3, z0), metal],
		[Vector3(0.38, 1.05, 0.34), Vector3(px - sx * 5.0, 3.7, z0), shared("tl_head", Color(0.10, 0.10, 0.11), 0.0, 0.6)]]
	for p in parts:
		var b := box(p[0], p[2], p[1])
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(b)
	var cols := [Color(1.0, 0.10, 0.05), Color(1.0, 0.75, 0.10), Color(0.10, 1.0, 0.30)]
	for i in 3:
		var on: bool = (i == 2 and green) or (i == 0 and not green)
		var key := "tl_%d_%s" % [i, "on" if on else "off"]
		var lm := shared(key, (cols[i] as Color) if on else (cols[i] as Color).darkened(0.8), 0.0, 0.4, 3.0 if on else 0.0)
		var lb := box(Vector3(0.22, 0.22, 0.06), lm, Vector3(px - sx * 5.0, 4.05 - 0.32 * float(i), z0 + 0.19))
		lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(lb)


static func _prop_node(kind: String) -> Node3D:
	var n := Node3D.new()
	var metal := shared("prop_metal", Color(0.16, 0.17, 0.19), 0.3, 0.5)
	match kind:
		"bench":   # Rückenlehne zeigt von der Straße weg (-x)
			var wood := shared("prop_wood", Color(0.45, 0.30, 0.18), 0.0, 0.8)
			_pbox(n, Vector3(0.5, 0.08, 1.8), wood, Vector3(0, 0.45, 0))
			_pbox(n, Vector3(0.06, 0.45, 1.8), wood, Vector3(-0.25, 0.75, 0))
			for lz in [-0.75, 0.75]:
				_pbox(n, Vector3(0.5, 0.42, 0.06), metal, Vector3(0, 0.21, lz))
		"bin":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.30
			cm.bottom_radius = 0.27
			cm.height = 0.9
			cm.radial_segments = 8
			cm.rings = 1
			var bm := MeshInstance3D.new()
			bm.mesh = cm
			bm.material_override = shared("prop_bin", Color(0.14, 0.30, 0.20), 0.0, 0.7)
			bm.position = Vector3(0, 0.95, 0)
			n.add_child(bm)
			_pbox(n, Vector3(0.64, 0.08, 0.64), metal, Vector3(0, 1.42, 0))
		"hydrant":
			var hm := CylinderMesh.new()
			hm.top_radius = 0.12
			hm.bottom_radius = 0.15
			hm.height = 0.7
			hm.radial_segments = 8
			hm.rings = 1
			var hi := MeshInstance3D.new()
			hi.mesh = hm
			hi.material_override = shared("prop_hydrant", Color(0.80, 0.10, 0.08), 0.0, 0.6)
			hi.position = Vector3(0, 0.85, 0)
			n.add_child(hi)
			_pbox(n, Vector3(0.40, 0.12, 0.12), shared("prop_hydrant", Color(0.80, 0.10, 0.08), 0.0, 0.6), Vector3(0, 0.95, 0))
		"busstop":   # offen zur Straße (+x), Rückwand und Seiten aus Glas, beleuchtete Werbetafel
			var gk := "prop_glass"
			if not _cache.has(gk):
				var gm := StandardMaterial3D.new()
				gm.albedo_color = Color(0.70, 0.85, 1.0, 0.28)
				gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				gm.roughness = 0.1
				_cache[gk] = gm
			var glass_m: Material = _cache[gk]
			_pbox(n, Vector3(0.05, 2.2, 3.2), glass_m, Vector3(-0.85, 1.1, 0))
			for gz in [-1.6, 1.6]:
				_pbox(n, Vector3(1.7, 2.2, 0.05), glass_m, Vector3(0, 1.1, gz))
			_pbox(n, Vector3(1.9, 0.12, 3.5), metal, Vector3(0, 2.28, 0))
			for pz in [-1.6, 1.6]:
				_pbox(n, Vector3(0.08, 2.2, 0.08), metal, Vector3(0.85, 1.1, pz))
			var wood2 := shared("prop_wood", Color(0.45, 0.30, 0.18), 0.0, 0.8)
			_pbox(n, Vector3(0.45, 0.06, 2.4), wood2, Vector3(-0.5, 0.5, 0))
			var ad := shared("prop_ad" + ("n" if night else ""), Color(1.0, 0.88, 0.62) if night else Color(0.92, 0.90, 0.86), 0.0, 0.5, 1.6 if night else 0.0)
			_pbox(n, Vector3(0.9, 1.7, 0.10), ad, Vector3(0.0, 1.1, 1.85))
			_pbox(n, Vector3(0.95, 0.15, 0.14), shared("prop_adbar", Color(0.85, 0.15, 0.12), 0.0, 0.5), Vector3(0.0, 2.0, 1.85))
	return n


# ---------------------------------------------------------------- Stadt
## Häuserwände: Fensterraster mit Rahmen, Sprossen, Fensterbank, Geschossbändern und Pilastern.
## UV = Meter (u entlang der Wand, v = Höhe). Vertexfarbe als Kennung: r = Dach, g = 1 Markise / 0.5 Leuchtreklame
## (b = Farbton), b = Gesims/Zierleiste, a = 0 dunkles Metall (Geländer, Antenne).
## Nachts leuchtet ein Teil der Fenster, das Erdgeschoss hat durchgehende Schaufenster.
const CITY_SHADER := """
shader_type spatial;

uniform vec3 wall : source_color = vec3(0.7, 0.7, 0.7);
uniform vec3 glass : source_color = vec3(0.3, 0.4, 0.5);
uniform vec3 awn : source_color = vec3(0.75, 0.15, 0.12);
uniform float night = 0.0;
uniform float seed = 0.0;

float h21(vec2 p) {
	return fract(sin(dot(p + vec2(seed * 3.1, seed * 1.7), vec2(127.1, 311.7))) * 43758.5453);
}

vec3 hue(float h) {
	return clamp(abs(fract(vec3(h) + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec3 alb = wall;
	float rough = 0.9;
	float spec = 0.2;
	vec3 em = vec3(0.0);
	if (COLOR.a < 0.5) {
		alb = vec3(0.07, 0.07, 0.08);
		rough = 0.5;
	} else if (COLOR.g > 0.9) {
		float stp = mod(floor(UV.x / 0.7), 2.0);
		alb = mix(awn, vec3(0.88), stp);
	} else if (COLOR.g > 0.3) {
		vec3 c = hue(COLOR.b);
		alb = mix(c, vec3(1.0), 0.3);
		em = c * night * 2.4;
	} else if (COLOR.b > 0.5) {
		alb = wall * 1.12 + 0.03;
	} else if (COLOR.r > 0.5) {
		alb = vec3(0.20, 0.20, 0.22);
	} else {
		vec2 cell = UV / vec2(2.3, 3.0);
		vec2 id = floor(cell);
		vec2 f = fract(cell);
		bool shop = abs(id.y) < 0.5;
		vec2 lo = shop ? vec2(0.05, 0.14) : vec2(0.20, 0.20);
		vec2 hi = shop ? vec2(0.95, 0.80) : vec2(0.80, 0.80);
		vec2 q = (f - lo) / (hi - lo);
		bool inw = q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0;
		float r = h21(id);
		alb = wall * (0.92 + 0.14 * h21(id + vec2(7.0, 3.0)));
		// Geschossband und Pilaster
		if (f.y < 0.05) { alb *= 0.80; }
		if (!shop && mod(id.x, 4.0) < 0.5 && f.x < 0.10) { alb = wall * 1.10 + 0.02; }
		if (!inw) {
			// Fensterbank
			if (f.x > lo.x - 0.03 && f.x < hi.x + 0.03 && f.y > lo.y - 0.07 && f.y < lo.y) {
				alb = wall * 1.20 + 0.04;
			}
		} else {
			float fw = shop ? 0.04 : 0.10;
			bool frame = q.x < fw || q.x > 1.0 - fw || q.y < fw * 0.8 || q.y > 1.0 - fw * 0.8;
			bool mull = abs(q.x - 0.5) < 0.03 || (!shop && abs(q.y - 0.62) < 0.025);
			vec3 fcol = seed < 2.0 ? vec3(0.10, 0.10, 0.12) : vec3(0.86, 0.86, 0.84);
			if (frame || mull) {
				alb = fcol;
				rough = 0.6;
			} else {
				vec3 gl = glass * (0.70 + 0.5 * r) * mix(1.25, 0.65, q.y);
				if (q.y > 0.90) { gl *= 0.6; }
				if (q.x < 0.12) { gl *= 0.8; }
				alb = gl;
				rough = 0.18;
				spec = 0.8;
				float lit = step(shop ? 0.15 : 0.58, r) * night;
				float br = 0.5 + 0.9 * h21(id + vec2(5.0, 2.0));
				vec3 warm = vec3(1.0, 0.76, 0.42);
				vec3 cool = vec3(0.68, 0.84, 1.0);
				em = (h21(id + vec2(3.0, 9.0)) > 0.82 ? cool : warm) * lit * br * 1.1;
			}
		}
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = em;
}
"""

const C_WALL := Color(0, 0, 0, 1)
const C_ROOF := Color(1, 0, 0, 1)
const C_TRIM := Color(0, 0, 1, 1)
const C_AWN := Color(0, 1, 0, 1)
const C_METAL := Color(0, 0, 0, 0)


static func _city_mat(pal: int, sd: float) -> ShaderMaterial:
	var key := "city_mat2_%d_%d_%d" % [pal, int(sd), int(window_glow() * 100.0)]
	if _cache.has(key):
		return _cache[key]
	var walls := [Color(0.74, 0.71, 0.66), Color(0.56, 0.59, 0.64), Color(0.62, 0.38, 0.30), Color(0.80, 0.80, 0.82), Color(0.26, 0.34, 0.46), Color(0.72, 0.64, 0.50)]
	var awns := [Color(0.75, 0.14, 0.12), Color(0.14, 0.50, 0.25), Color(0.16, 0.30, 0.65), Color(0.88, 0.50, 0.12), Color(0.50, 0.20, 0.55)]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CITY_SHADER
	m.shader = sh
	m.set_shader_parameter("wall", walls[pal % walls.size()])
	m.set_shader_parameter("glass", Color(0.26, 0.36, 0.48) if pal % 6 == 4 else Color(0.30, 0.42, 0.54))
	m.set_shader_parameter("awn", awns[int(sd) % awns.size()])
	m.set_shader_parameter("night", window_glow())
	m.set_shader_parameter("seed", sd)
	_cache[key] = m
	return m


## Eine Wand von p0 nach p1 (p1 liegt von außen gesehen rechts von p0), Uhrzeigersinn.
static func _bq(st: SurfaceTool, p0: Vector3, p1: Vector3, y0: float, y1: float, nrm: Vector3, u0: float, col: Color = C_WALL) -> void:
	var ln := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	var pts := [Vector3(p0.x, y0, p0.z), Vector3(p0.x, y1, p0.z), Vector3(p1.x, y1, p1.z), Vector3(p1.x, y0, p1.z)]
	var uvs := [Vector2(u0, y0), Vector2(u0, y1), Vector2(u0 + ln, y1), Vector2(u0 + ln, y0)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_normal(nrm)
		st.set_uv(uvs[k])
		st.add_vertex(pts[k])


static func _roofq(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, col: Color, along_x: bool) -> void:
	var pts := [Vector3(x0, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1)]
	for k in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = pts[k]
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p.x if along_x else p.z, 0.0))
		st.add_vertex(p)


## Achsenparalleler Quader (ohne Boden) für Zierleisten, Balkone, Dachaufbauten.
static func _abox(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, along_x: bool = true) -> void:
	var x0 := c.x - s.x * 0.5
	var x1 := c.x + s.x * 0.5
	var z0 := c.z - s.z * 0.5
	var z1 := c.z + s.z * 0.5
	var y0 := c.y - s.y * 0.5
	var y1 := c.y + s.y * 0.5
	_bq(st, Vector3(x0, 0, z1), Vector3(x1, 0, z1), y0, y1, Vector3(0, 0, 1), 0.0, col)
	_bq(st, Vector3(x1, 0, z1), Vector3(x1, 0, z0), y0, y1, Vector3(1, 0, 0), 0.0, col)
	_bq(st, Vector3(x1, 0, z0), Vector3(x0, 0, z0), y0, y1, Vector3(0, 0, -1), 0.0, col)
	_bq(st, Vector3(x0, 0, z0), Vector3(x0, 0, z1), y0, y1, Vector3(-1, 0, 0), 0.0, col)
	_roofq(st, x0, x1, z0, z1, y1, col, along_x)


## Quader auf einer Hauswand: t = Abstand vom Wandanfang, o = Abstand von der Wand nach außen.
static func _fbox(st: SurfaceTool, p0: Vector3, dir: Vector3, nrm: Vector3, t: float, y: float, o: float, along: float, hh: float, depth: float, col: Color) -> void:
	var c := p0 + dir * t + nrm * o
	c.y = y
	var ax := absf(dir.x) > 0.5
	_abox(st, c, Vector3(along, hh, depth) if ax else Vector3(depth, hh, along), col, ax)


static func _bldg_block(st: SurfaceTool, w: float, d: float, y0: float, y1: float, cx: float, cz: float, uoff: float, opt: Dictionary = {}) -> void:
	var x0 := cx - w * 0.5
	var x1 := cx + w * 0.5
	var z0 := cz - d * 0.5
	var z1 := cz + d * 0.5
	var faces := [
		[Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(0, 0, 1), uoff],
		[Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(1, 0, 0), uoff + 40.0],
		[Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(0, 0, -1), uoff + 80.0],
		[Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(-1, 0, 0), uoff + 120.0]]
	for f in faces:
		_bq(st, f[0], f[1], y0, y1, f[2], f[3])
	_roofq(st, x0, x1, z0, z1, y1, C_ROOF, true)
	if opt.is_empty() or not opt.get("deco", false):
		return
	var r: RandomNumberGenerator = opt["r"]
	var near := y0 < 0.0   # Erdgeschoss-Block
	if near:
		# Sockelband über dem Erdgeschoss und Markisen über den Schaufenstern
		_abox(st, Vector3(cx, 3.15, cz), Vector3(w + 0.35, 0.3, d + 0.35), C_TRIM)
		for f in faces:
			var p0: Vector3 = f[0]
			var p1: Vector3 = f[1]
			var ln := (p1 - p0).length()
			var dir := (p1 - p0) / ln
			_fbox(st, p0, dir, f[2], ln * 0.5, 2.75, 0.75, ln * 0.7, 0.14, 1.5, C_AWN)
	if opt.get("cornice", true):
		_abox(st, Vector3(cx, y1 + 0.22, cz), Vector3(w + 0.7, 0.44, d + 0.7), C_TRIM)
		if opt.get("parapet", false):
			_abox(st, Vector3(cx, y1 + 0.84, cz + d * 0.5 + 0.22), Vector3(w + 0.7, 0.8, 0.26), C_TRIM)
			_abox(st, Vector3(cx, y1 + 0.84, cz - d * 0.5 - 0.22), Vector3(w + 0.7, 0.8, 0.26), C_TRIM)
			_abox(st, Vector3(cx + w * 0.5 + 0.22, y1 + 0.84, cz), Vector3(0.26, 0.8, d + 0.2), C_TRIM)
			_abox(st, Vector3(cx - w * 0.5 - 0.22, y1 + 0.84, cz), Vector3(0.26, 0.8, d + 0.2), C_TRIM)
	if opt.get("balc", false) and near:
		var nf := int((y1 - 3.0) / 3.0)
		for f in faces:
			if r.randf() < 0.3:
				continue
			var p0b: Vector3 = f[0]
			var p1b: Vector3 = f[1]
			var lnb := (p1b - p0b).length()
			var dirb := (p1b - p0b) / lnb
			var u0b: float = f[3]
			var tc := fposmod(0.5 * 2.3 - u0b, 2.3)
			var col_i := 0
			while tc < lnb - 1.3:
				if tc > 1.3 and col_i % 2 == 0:
					for k in range(1, nf, 2):
						var yy := 3.0 * float(k)
						_fbox(st, p0b, dirb, f[2], tc, yy + 0.08, 0.5, 1.9, 0.16, 1.0, C_TRIM)
						_fbox(st, p0b, dirb, f[2], tc, yy + 1.05, 0.97, 1.9, 0.07, 0.06, C_METAL)
						_fbox(st, p0b, dirb, f[2], tc, yy + 0.55, 0.97, 1.9, 0.05, 0.05, C_METAL)
				tc += 2.3
				col_i += 1
	if opt.get("neon", false) and near and y1 > 10.0:
		var fi := r.randi() % 4
		var fn: Array = faces[fi]
		var q0: Vector3 = fn[0]
		var q1: Vector3 = fn[1]
		var lnn := (q1 - q0).length()
		var neon_col := Color(0.0, 0.5, r.randf(), 1.0)
		_fbox(st, q0, (q1 - q0) / lnn, fn[2], lnn - 1.0, r.randf_range(6.0, 9.0), 0.7, 0.28, 4.5, 1.4, neon_col)
	if opt.get("top", false):
		# Dachaufbauten: Technikhäuschen, Klimageräte, Wassertank, Antenne
		var ry := y1 + (1.0 if opt.get("parapet", false) else 0.44)
		_abox(st, Vector3(cx + w * 0.18, ry + 1.4, cz - d * 0.12), Vector3(w * 0.28, 2.8, d * 0.26), C_TRIM)
		for i in 2:
			_abox(st, Vector3(cx + r.randf_range(-0.3, 0.3) * w, ry + 0.45, cz + r.randf_range(0.1, 0.35) * d), Vector3(1.6, 0.9, 1.1), C_TRIM)
		if r.randf() < 0.6:
			_abox(st, Vector3(cx - w * 0.25, ry + 2.0, cz + d * 0.15), Vector3(1.8, 1.7, 1.8), C_METAL)
			_abox(st, Vector3(cx - w * 0.25, ry + 0.6, cz + d * 0.15), Vector3(0.2, 1.2, 0.2), C_METAL)
		_abox(st, Vector3(cx - w * 0.35, ry + 3.5, cz - d * 0.3), Vector3(0.14, 7.0, 0.14), C_METAL)


static func _bldg_mesh(w: float, d: float, h: float, base: float, uoff: float, style: int, sd: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var deco := base > -10.0   # nur nahe Häuser bekommen Details, die Skyline nicht
	var o := {"r": r, "deco": deco, "balc": deco and style < 2 and r.randf() < 0.75, "neon": deco and r.randf() < 0.5, "top": false, "cornice": style != 3, "parapet": style == 0}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match style:
		0:   # klassisch: Gesims, Brüstung, Dachaufbauten
			o["top"] = true
			_bldg_block(st, w, d, base, h, 0.0, 0.0, uoff, o)
		1:   # gestaffelt wie ein Hochhaus mit Absätzen und Spitze
			_bldg_block(st, w, d, base, h, 0.0, 0.0, uoff, o)
			var o2 := o.duplicate()
			o2["balc"] = false
			o2["neon"] = false
			var h2 := h + h * 0.20
			_bldg_block(st, w * 0.74, d * 0.74, h + 0.44, h2, 0.0, 0.0, uoff + 17.0, o2)
			var h3 := h2 + h * 0.12
			o2["top"] = true
			_bldg_block(st, w * 0.48, d * 0.48, h2 + 0.44, h3, 0.0, 0.0, uoff + 31.0, o2)
			if deco:
				_abox(st, Vector3(0.0, h3 + 5.0, 0.0), Vector3(0.3, 9.0, 0.3), C_METAL)
		2:   # L-förmig mit niedrigerem Seitenflügel
			o["top"] = true
			_bldg_block(st, w, d * 0.55, base, h, 0.0, -d * 0.225, uoff, o)
			var o3 := o.duplicate()
			o3["top"] = false
			o3["neon"] = false
			_bldg_block(st, w * 0.5 - 0.1, d * 0.96, base, h * 0.72, -w * 0.25, 0.0, uoff + 23.0, o3)
		_:   # modern: Glasfassade mit Deckenbändern und überstehendem Dach
			_bldg_block(st, w, d, base, h, 0.0, 0.0, uoff, o)
			if deco:
				var yb := 12.0
				while yb < h - 3.0:
					_abox(st, Vector3(0.0, yb, 0.0), Vector3(w + 0.3, 0.28, d + 0.3), C_TRIM)
					yb += 12.0
				_abox(st, Vector3(0.0, h + 0.2, 0.0), Vector3(w + 1.6, 0.4, d + 1.6), C_TRIM)
				_abox(st, Vector3(w * 0.15, h + 1.6, d * 0.1), Vector3(w * 0.35, 2.4, d * 0.3), C_TRIM)
				_abox(st, Vector3(-w * 0.3, h + 4.0, -d * 0.3), Vector3(0.14, 7.0, 0.14), C_METAL)
	return st.commit()


## Fester Vorrat an Hausformen: [Mesh, Breite, Tiefe, Farbe, Muster]
static func _city_variants(kind: String) -> Array:
	var key := "city_v2_" + kind
	if _cache.has(key):
		return _cache[key]
	var r := RandomNumberGenerator.new()
	r.seed = 5150 + kind.length() * 11
	var arr := []
	var count := 16 if kind == "bldg" else (8 if kind == "tower" else 10)
	for i in count:
		var w := 0.0
		var d := 0.0
		var h := 0.0
		var base := -3.0
		var style := i % 4
		match kind:
			"bldg":
				w = r.randf_range(9.0, 16.0)
				d = r.randf_range(9.0, 15.0)
				h = r.randf_range(12.0, 38.0)
			"tower":
				w = r.randf_range(12.0, 19.0)
				d = r.randf_range(12.0, 18.0)
				h = r.randf_range(40.0, 90.0)
				style = 1 if i % 2 == 0 else 3
			_:
				w = r.randf_range(24.0, 44.0)
				d = r.randf_range(24.0, 40.0)
				h = r.randf_range(40.0, 150.0)
				base = -70.0
				style = 1 if i % 2 == 0 else 3
		var pal: int = [0, 1, 2, 3, 5][i % 5]
		if style == 3:
			pal = 4
		arr.append([_bldg_mesh(w, d, h, base, r.randf_range(0.0, 30.0), style, 7000 + i * 31 + kind.length()), w, d, pal, float(i % 5)])
	_cache[key] = arr
	return arr


static func _lamp_node() -> Node3D:
	if not _cache.has("lamp_parts"):
		var pm := CylinderMesh.new()
		pm.top_radius = 0.07
		pm.bottom_radius = 0.12
		pm.height = 7.0
		pm.radial_segments = 6
		pm.rings = 1
		var am := BoxMesh.new()
		am.size = Vector3(3.2, 0.12, 0.12)
		var hm := BoxMesh.new()
		hm.size = Vector3(1.0, 0.16, 0.42)
		var qm := QuadMesh.new()
		qm.size = Vector2(12.0, 12.0)
		_cache["lamp_parts"] = [pm, am, hm, qm]
	var parts: Array = _cache["lamp_parts"]
	var n := Node3D.new()
	var pole_mat := shared("lamp_pole", Color(0.30, 0.32, 0.35), 0.3, 0.5)
	var pole := MeshInstance3D.new()
	pole.mesh = parts[0]
	pole.material_override = pole_mat
	pole.position = Vector3(0, 3.5, 0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(pole)
	var arm := MeshInstance3D.new()
	arm.mesh = parts[1]
	arm.material_override = pole_mat
	arm.position = Vector3(1.6, 6.95, 0)
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(arm)
	var hkey := "lamp_head" + ("n" if lamps_on() else "")
	if not _cache.has(hkey):
		var hmat := mat(Color(0.88, 0.88, 0.82), 0.0, 0.5)
		if lamps_on():
			hmat.emission_enabled = true
			hmat.emission = Color(1.0, 0.82, 0.50)
			hmat.emission_energy_multiplier = 4.0
		_cache[hkey] = hmat
	var head := MeshInstance3D.new()
	head.mesh = parts[2]
	head.material_override = _cache[hkey]
	head.position = Vector3(3.1, 6.86, 0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(head)
	if lamps_on():   # heller Fleck auf der Straße unter der Lampe
		if not _cache.has("lamp_pool"):
			var pimg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for py in 64:
				for px in 64:
					var dd := Vector2(float(px) - 31.5, float(py) - 31.5).length() / 32.0
					var a := pow(clampf(1.0 - dd, 0.0, 1.0), 1.8)
					pimg.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
			var pm2 := StandardMaterial3D.new()
			pm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pm2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			pm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pm2.albedo_texture = ImageTexture.create_from_image(pimg)
			pm2.albedo_color = Color(1.0, 0.78, 0.46, 0.50)
			_cache["lamp_pool"] = pm2
		var pool := MeshInstance3D.new()
		pool.mesh = parts[3]
		pool.material_override = _cache["lamp_pool"]
		pool.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		pool.position = Vector3(3.1, 0.56, 0)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(pool)
	return n


static func _city_tree(rng: RandomNumberGenerator) -> Node3D:
	if not _cache.has("ctree_parts"):
		var tm := CylinderMesh.new()
		tm.top_radius = 0.10
		tm.bottom_radius = 0.17
		tm.height = 2.4
		tm.radial_segments = 6
		tm.rings = 1
		var cm := SphereMesh.new()
		cm.radius = 1.5
		cm.height = 3.0
		cm.radial_segments = 10
		cm.rings = 5
		_cache["ctree_parts"] = [tm, cm]
	var parts: Array = _cache["ctree_parts"]
	var n := Node3D.new()
	var trunk := MeshInstance3D.new()
	trunk.mesh = parts[0]
	trunk.material_override = shared("ctree_trunk", Color(0.30, 0.20, 0.14), 0.0, 0.9)
	trunk.position = Vector3(0, 1.2, 0)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(trunk)
	var crown := MeshInstance3D.new()
	crown.mesh = parts[1]
	crown.material_override = shared("ctree_crown" + ("n" if night else ""), Color(0.10, 0.20, 0.22) if night else Color(0.24, 0.44, 0.20), 0.0, 0.9)
	crown.position = Vector3(0, 3.3, 0)
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(crown)
	n.scale = Vector3.ONE * rng.randf_range(0.9, 1.4)
	n.rotation.y = rng.randf() * TAU
	return n


static func _city_item(rng: RandomNumberGenerator, force: String) -> Node3D:
	if force == "lamp":
		return _lamp_node()
	if force == "ctree":
		return _city_tree(rng)
	if force in ["bench", "bin", "hydrant", "busstop"]:
		return _prop_node(force)
	if force == "parked":
		return _parked_car(rng)
	var v := _city_variants("tower" if force == "tower" else "bldg")
	var e: Array = v[rng.randi() % v.size()]
	var mi := MeshInstance3D.new()
	mi.mesh = e[0]
	mi.material_override = _city_mat(int(e[3]), float(e[4]))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("hw", float(e[1]) * 0.5)
	mi.set_meta("hd", float(e[2]))
	return mi


## Skyline weit hinten (steht fest, mit Dunst davor).
static func _build_skyline(root: Node3D) -> void:
	var v := _city_variants("sky")
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var x := -900.0
	while x < 900.0:
		var e: Array = v[r.randi() % v.size()]
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.material_override = _city_mat(int(e[3]), float(e[4]))
		mi.position = Vector3(x, 0.0, -r.randf_range(380.0, 600.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		x += float(e[1]) + r.randf_range(2.0, 36.0)


# ---------------------------------------------------------------- Alpen
## Almhütte: weißes Erdgeschoss, Holzobergeschoss mit Balkon, flaches Satteldach mit Giebel, Blumenkästen.
static func _chalet_node(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var wood := shared("chalet_wood", Color(0.50, 0.32, 0.18), 0.0, 0.85)
	var dark := shared("chalet_dark", Color(0.28, 0.19, 0.14), 0.0, 0.8)
	var white := shared("chalet_white", Color(0.92, 0.90, 0.84), 0.0, 0.85)
	var stone := shared("chalet_stone", Color(0.58, 0.56, 0.54), 0.0, 0.9)
	var glassm := shared("chalet_glass", Color(0.12, 0.16, 0.22), 0.0, 0.3)
	n.add_child(box(Vector3(6.7, 3.2, 5.3), stone, Vector3(0, -1.5, 0)))   # Sockel reicht tief, damit die Hütte am Hang nicht schwebt
	n.add_child(box(Vector3(6.4, 1.8, 5.0), white, Vector3(0, 0.9, 0)))
	n.add_child(box(Vector3(6.4, 1.8, 5.0), wood, Vector3(0, 2.7, 0)))
	# Balkon vor dem Obergeschoss
	n.add_child(box(Vector3(5.0, 0.12, 1.2), wood, Vector3(0, 1.85, 3.1)))
	n.add_child(box(Vector3(5.0, 0.08, 0.08), dark, Vector3(0, 2.6, 3.65)))
	for i in 7:
		n.add_child(box(Vector3(0.05, 0.75, 0.05), dark, Vector3(-2.4 + 0.8 * float(i), 2.2, 3.65)))
	# Dach: zwei flache Platten mit Überstand und Giebeldreiecken
	for sz in [-1.0, 1.0]:
		var slab := box(Vector3(7.6, 0.16, 3.4), dark, Vector3(0, 4.16, sz * 1.5))
		slab.rotation_degrees = Vector3(25.0 * sz, 0.0, 0.0)
		n.add_child(slab)
	var pm := PrismMesh.new()
	pm.size = Vector3(5.0, 1.17, 0.12)
	for gx in [-3.1, 3.1]:
		var g := MeshInstance3D.new()
		g.mesh = pm
		g.material_override = wood
		g.position = Vector3(gx, 4.18, 0)
		g.rotation_degrees = Vector3(0, 90, 0)
		n.add_child(g)
	# Fenster, Tür, Blumenkästen
	n.add_child(box(Vector3(1.0, 1.7, 0.06), dark, Vector3(0, 0.85, 2.52)))
	for wx in [-2.0, 2.0]:
		n.add_child(box(Vector3(0.8, 0.8, 0.06), glassm, Vector3(wx, 1.0, 2.52)))
	for wx2 in [-1.8, 1.8]:
		n.add_child(box(Vector3(0.8, 0.9, 0.06), glassm, Vector3(wx2, 2.8, 2.52)))
		n.add_child(box(Vector3(1.0, 0.22, 0.3), shared("chalet_flower", Color(0.85, 0.15, 0.22), 0.0, 0.8), Vector3(wx2, 2.3, 2.7)))
	n.add_child(box(Vector3(0.6, 1.4, 0.6), stone, Vector3(-2.2, 5.0, -1.0)))
	n.scale = Vector3.ONE * rng.randf_range(0.95, 1.3)
	return n


## Kuh: gerundeter Körper, Flecken, Kopf mit Hörnern und Ohren, Euter, Schwanz, Glocke.
static func _cow_node(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var white := shared("cow_white", Color(0.94, 0.93, 0.90), 0.0, 0.9)
	var black := shared("cow_black", Color(0.09, 0.08, 0.08), 0.0, 0.9)
	var brown := shared("cow_brown", Color(0.45, 0.27, 0.15), 0.0, 0.9)
	var pink := shared("cow_pink", Color(0.90, 0.66, 0.66), 0.0, 0.9)
	var horn := shared("cow_horn", Color(0.90, 0.86, 0.72), 0.0, 0.7)
	var brass := shared("cow_bell", Color(0.85, 0.65, 0.18), 0.6, 0.4)
	var patch: Material = brown if rng.randf() < 0.3 else black
	var body := sphere(0.5, white, Vector3(0, 1.15, 0), 1.0, 14, 8)
	body.scale = Vector3(1.9, 1.0, 0.85)
	n.add_child(body)
	for k in rng.randi_range(2, 3):
		var sp := sphere(0.5, patch, Vector3(rng.randf_range(-0.55, 0.45), 1.15 + rng.randf_range(-0.03, 0.06), rng.randf_range(-0.04, 0.04)), 1.0, 10, 6)
		sp.scale = Vector3(rng.randf_range(0.35, 0.8), 1.05, 0.9)
		n.add_child(sp)
	# Beine mit Hufen (reichen tief, damit sie am Hang nicht schweben)
	for lx in [-0.65, 0.62]:
		for lz in [-0.26, 0.26]:
			n.add_child(cylinder(0.09, 0.065, 1.0, white, Vector3(lx, 0.4, lz), 8))
			n.add_child(box(Vector3(0.14, 0.12, 0.14), black, Vector3(lx, -0.06, lz)))
	# Kopf
	var head := sphere(0.5, patch if rng.randf() < 0.5 else white, Vector3(1.12, 1.22, 0), 1.0, 12, 7)
	head.scale = Vector3(0.62, 0.62, 0.52)
	head.rotation.z = -0.35
	n.add_child(head)
	var snout := sphere(0.5, pink, Vector3(1.37, 1.05, 0), 1.0, 10, 6)
	snout.scale = Vector3(0.3, 0.3, 0.42)
	n.add_child(snout)
	for ez in [-1.0, 1.0]:
		var ear := box(Vector3(0.22, 0.07, 0.14), black, Vector3(1.0, 1.45, ez * 0.3))
		ear.rotation.x = ez * 0.4
		n.add_child(ear)
		var hn := cylinder(0.01, 0.035, 0.2, horn, Vector3(1.02, 1.5, ez * 0.15), 6)
		hn.rotation.x = ez * 0.5
		n.add_child(hn)
	var udder := sphere(0.5, pink, Vector3(-0.35, 0.62, 0), 1.0, 8, 5)
	udder.scale = Vector3(0.38, 0.3, 0.4)
	n.add_child(udder)
	var tail := cylinder(0.025, 0.03, 0.75, black, Vector3(-0.98, 1.0, 0), 5)
	tail.rotation.z = 0.15
	n.add_child(tail)
	var bell := cylinder(0.07, 0.09, 0.12, brass, Vector3(0.82, 0.88, 0), 8)
	n.add_child(bell)
	n.rotation.y = rng.randf() * TAU
	n.scale = Vector3.ONE * rng.randf_range(1.0, 1.2)
	return n


static func _alpine_item(rng: RandomNumberGenerator, force: String) -> Node3D:
	if force == "chalet":
		return _chalet_node(rng)
	if force == "cow":
		return _cow_node(rng)
	if force == "carpet":   # steiniger Boden unter der Felswand (folgt der Steigung der Straße)
		var cn := Node3D.new()
		var scree_m := shared("scree_ground", Color(0.22, 0.20, 0.17), 0.0, 0.95)
		var edge_m := shared("scree_edge", Color(0.20, 0.27, 0.12), 0.0, 0.95)
		cn.add_child(box(Vector3(28.4, 0.4, 8.8), scree_m, Vector3(0, 0.25, 0)))
		cn.add_child(box(Vector3(3.6, 0.4, 8.8), edge_m, Vector3(-12.4, 0.23, 0)))   # weicher Übergang zum Gras (Straßenseite)
		return cn
	# Felswand: stark gestreckte Felsen, teils mit Schneekappe
	var tree_mat := shared("tree_mat", Color.WHITE, 0.0, 0.88)
	var v := _variants("cliff" if force == "wall" else ("rock" if force == "scree" else ("srock" if rng.randf() < 0.55 else "rock")), 4)
	var mi := MeshInstance3D.new()
	mi.mesh = v[rng.randi() % v.size()]
	if mi.mesh.surface_get_material(0) == null:
		# Vertexfarbe mal Felstextur: Wände (Netz etwa 20 m breit) mit 5-m-Kachel, Brocken (Netz etwa 2 m, später stark gestreckt) mit 1,5-m-Kachel
		mi.material_override = _rock_mat("wallvc", Color(2.6, 2.6, 2.6), 5.0, true) if force == "wall" else _rock_mat("rockvc", Color(2.6, 2.6, 2.6), 1.5, true)
	if force == "wall":
		mi.scale = Vector3(rng.randf_range(0.9, 1.25), rng.randf_range(0.8, 1.35), rng.randf_range(0.9, 1.3))
		return mi
	if force == "scree":   # flache, breite Felsbrocken: Geröllfeld am Wandfuß
		mi.scale = Vector3(rng.randf_range(3.5, 5.5), rng.randf_range(0.55, 1.0), rng.randf_range(3.5, 5.5))
		mi.rotation.y = rng.randf() * TAU
		return mi
	else:
		mi.scale = Vector3(rng.randf_range(3.5, 6.0), rng.randf_range(5.0, 10.0), rng.randf_range(3.5, 6.0))
	mi.rotation.y = rng.randf() * TAU
	return mi


## Entfernung (m), ab der Kiefern durch ihre grobe Fernversion ersetzt werden, und Sichtgrenze fürs Kleinzeug
## (Farne, Blumen, Pilze, Büsche): dahinter ist es auf dem Bild nur ein paar Pixel groß.
const PINE_LOD_DIST := 70.0
const SNOW_PINE_VARIANTS := 6   # Zahl der verschneiten Fichten (Nah-, LOD- und Fernversion)
const LOD_FADE := 10.0   # Überblendzone (m) zwischen Nah- und Fernversion
const RING_FADE_END := 170.0   # ab hier blenden Bäume am fernen Ende des Szenerie-Rings aus ...
const RING_FADE_LEN := 26.0   # ... und sind bei 196 m (Umsetzpunkt) unsichtbar
const SLAB_LEN := 24.5   # Länge eines Waldstücks; 8 davon ergeben den Szenerie-Ring von 196 m
const SLAB_NEAR := Vector2(56.0, 100.0)   # Abstand von der Straßenmitte: grobe Bäume
const SLAB_FAR := Vector2(100.0, 150.0)   # dahinter: nur Silhouetten
const DSLAB_NEAR := Vector2(48.0, 110.0)   # Wüste: Abstand von der Straßenmitte, Kakteen/Büsche/Felsen
const DSLAB_FAR := Vector2(110.0, 230.0)   # dahinter: nur noch vereinzelt Kakteen und Felsen
const PINE_VARIANTS := 10   # Anzahl verschiedener Kiefern, Laubbäume und Birken im Wald
const LEAF_VARIANTS := 12
const BIRCH_VARIANTS := 5
const SMALL_VIS_DIST := 95.0


static func scenery_item(rng: RandomNumberGenerator, force: String = "") -> Node3D:
	var tree_mat := shared("tree_mat", Color.WHITE, 0.0, 0.88)
	(tree_mat as StandardMaterial3D).vertex_color_use_as_albedo = true
	if force == "shaft":
		return _shaft_node(rng)
	if force == "fogbank":
		return _fogbank_node(rng)
	if force == "fern":
		var frv := _variants("fern", 5)
		var frmi := MeshInstance3D.new()
		frmi.mesh = frv[rng.randi() % frv.size()]
		frmi.scale = Vector3.ONE * rng.randf_range(1.0, 1.8)
		frmi.rotation.y = rng.randf() * TAU
		frmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frmi.visibility_range_end = SMALL_VIS_DIST
		return frmi
	if force == "flower" or force == "mushroom":
		var fv := _variants(force, 5 if force == "flower" else 3)
		var fmi := MeshInstance3D.new()
		fmi.mesh = fv[rng.randi() % fv.size()]
		fmi.material_override = tree_mat
		fmi.scale = Vector3.ONE * rng.randf_range(1.0, 1.7)
		fmi.rotation.y = rng.randf() * TAU
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmi.visibility_range_end = SMALL_VIS_DIST
		return fmi
	if force == "stump" or force == "log":
		var sv := _variants(force, 4)
		var smi := MeshInstance3D.new()
		smi.mesh = sv[rng.randi() % sv.size()]
		smi.material_override = tree_mat
		smi.scale = Vector3.ONE * rng.randf_range(0.9, 1.4)
		smi.rotation.y = rng.randf() * TAU
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.visibility_range_end = SMALL_VIS_DIST * 1.3
		return smi
	if force == "sign":
		return _sign_node(rng)
	if biome == 3:
		return _city_item(rng, force)
	if biome == 4 and force in ["chalet", "cow", "cliff", "wall", "scree", "carpet"]:
		return _alpine_item(rng, force)
	if biome == 2:
		return _snow_item(rng, force, tree_mat)
	if biome == 1 and force != "sign":
		var dk := force
		if dk == "":
			var dr := rng.randf()
			dk = "cactus" if dr < 0.3 else ("drybush" if dr < 0.55 else ("drock" if dr < 0.78 else ("deadtree" if dr < 0.9 else "butte")))
		var dv := _variants(dk, 4 if dk != "cactus" else 6)
		var dmi := MeshInstance3D.new()
		dmi.mesh = dv[rng.randi() % dv.size()]
		if dmi.mesh.surface_get_material(0) == null:
			dmi.material_override = tree_mat
		var ds := rng.randf_range(0.85, 1.4)
		if dk == "drock":
			ds *= rng.randf_range(0.7, 1.5)
		elif dk == "drybush":
			ds *= rng.randf_range(0.8, 1.2)
		elif dk == "butte":
			ds = rng.randf_range(1.2, 2.2)
		dmi.scale = Vector3.ONE * ds
		dmi.rotation.y = rng.randf() * TAU
		return dmi
	var r := rng.randf()
	match force:
		"pine": r = 0.1
		"leaf": r = 0.5
		"birch": r = 0.66   # (0.68 lag schon im Felsen-Bereich: erzwungene Birken wurden zu Felsen)
		"rock": r = 0.77
		"bush": r = 0.88
		"sign": r = 0.99
	var s := rng.randf_range(0.85, 1.5)
	var mesh: Mesh = null
	var lod_mesh: Mesh = null
	if r < 0.36:
		var v := _variants("pine", PINE_VARIANTS)
		var pick := rng.randi() % v.size()
		mesh = v[pick]
		lod_mesh = _variants("pine_lod", PINE_VARIANTS)[pick]
	elif r < 0.64:
		var v2 := _variants("leaf", LEAF_VARIANTS)
		var pick2 := rng.randi() % v2.size()
		mesh = v2[pick2]
		lod_mesh = _variants("leaf_lod", LEAF_VARIANTS)[pick2]
	elif r < 0.68:
		var v3 := _variants("birch", BIRCH_VARIANTS)
		var pick3 := rng.randi() % v3.size()
		mesh = v3[pick3]
		lod_mesh = _variants("birch_lod", BIRCH_VARIANTS)[pick3]
	elif r < 0.82:
		var v4 := _variants("rock", 4)
		mesh = v4[rng.randi() % v4.size()]
		s *= rng.randf_range(0.6, 1.3)
	elif r < 0.94:
		var v5 := _variants("bush", 4)
		mesh = v5[rng.randi() % v5.size()]
		s *= rng.randf_range(0.8, 1.2)
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if mesh.surface_get_material(0) == null:
			mi.material_override = tree_mat
		mi.scale = Vector3.ONE * s
		mi.rotation.y = rng.randf() * TAU
		if lod_mesh != null:   # Bäume: nah die volle Version, weiter weg die grobe
			mi.visibility_range_end = PINE_LOD_DIST
			mi.visibility_range_end_margin = LOD_FADE
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			var far := MeshInstance3D.new()
			far.mesh = lod_mesh
			far.visibility_range_begin = PINE_LOD_DIST
			far.visibility_range_begin_margin = LOD_FADE
			# am fernen Ende des Rings blendet die grobe Version aus, statt beim Umsetzen aufzupoppen
			far.visibility_range_end = RING_FADE_END
			far.visibility_range_end_margin = RING_FADE_LEN
			far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mi.add_child(far)
		elif r >= 0.82:   # Busch
			mi.visibility_range_end = SMALL_VIS_DIST * 1.3
		return mi
	# Wegweiser
	var n := Node3D.new()
	var post := shared("sign_post", Color(0.55, 0.55, 0.58), 0.6, 0.5)
	n.add_child(cylinder(0.06, 0.06, 2.6, post, Vector3(0, 1.3, 0), 8))
	var plate := shared("sign_plate", Color(0.1, 0.45, 0.75), 0.0, 0.4)
	n.add_child(box(Vector3(1.5, 0.9, 0.06), plate, Vector3(0, 2.4, 0)))
	n.add_child(box(Vector3(1.3, 0.12, 0.07), shared("sign_line", Color(0.95, 0.95, 0.95), 0.0, 0.4), Vector3(0, 2.4, 0)))
	n.rotation.y = rng.randf_range(-0.3, 0.3)
	return n


# ---------------------------------------------------------------- Goodies
## Schwebende, leuchtende Symbole: Turbo = Pfeil, Schild = Kugel, Reparatur = Kreuz, Münze, x2, Bombe, Magnet.
static var _goodie_tpl := {}
static var _ramp_tpl := {}


## Goodie einer Art. Die Vorlage wird nur einmal gebaut (das kostet je Art bis zu 40 ms, sichtbar als Ruckler beim ersten
## Erscheinen und danach bei jedem Spawn); jedes Goodie ist eine Kopie, die Meshes und Materialien mit der Vorlage teilt.
static func build_goodie(type: int) -> Node3D:
	if not _goodie_tpl.has(type):
		_goodie_tpl[type] = _build_goodie_uncached(type)
	return (_goodie_tpl[type] as Node3D).duplicate() as Node3D


static func _build_goodie_uncached(type: int) -> Node3D:
	var n := Node3D.new()
	match type:
		0:   # Turbo (orange): zwei Pfeilspitzen nach vorn
			var m := mat(Color(0.90, 0.42, 0.10), 0.2, 0.3, 1.1)
			for k in 2:
				var cone := cylinder(0.0, 0.38, 0.55, m, Vector3(0, 0, 0.32 - k * 0.5), 10)
				cone.rotation.x = -PI * 0.5
				n.add_child(cone)
		1:   # Schild (blau): leuchtende Kugel mit Hülle
			n.add_child(sphere(0.3, mat(Color(0.7, 0.95, 1.0), 0.0, 0.3, 1.5), Vector3.ZERO, 1.0, 12, 6))
			var shell := StandardMaterial3D.new()
			shell.albedo_color = Color(0.3, 0.8, 1.0, 0.35)
			shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			shell.emission_enabled = true
			shell.emission = Color(0.3, 0.8, 1.0)
			shell.emission_energy_multiplier = 1.2
			n.add_child(sphere(0.55, shell, Vector3.ZERO, 1.0, 14, 8))
		3:   # Münze (gold): stehende Scheibe, dreht sich mit dem Goodie
			var gold := mat(Color(1.0, 0.78, 0.15), 0.6, 0.25, 0.9)
			var coin := cylinder(0.42, 0.42, 0.1, gold, Vector3.ZERO, 20)
			coin.rotation.x = PI * 0.5
			n.add_child(coin)
			var inner := cylinder(0.30, 0.30, 0.13, mat(Color(1.0, 0.92, 0.45), 0.5, 0.3, 1.2), Vector3.ZERO, 20)
			inner.rotation.x = PI * 0.5
			n.add_child(inner)
		4:   # Doppelte Punkte (violett): Schriftzug x2
			var lb := Label3D.new()
			lb.text = "x2"
			lb.font_size = 120
			lb.pixel_size = 0.009
			lb.modulate = Color(0.85, 0.55, 1.0)
			lb.outline_modulate = Color(0.25, 0.05, 0.4)
			lb.outline_size = 24
			lb.double_sided = true
			lb.shaded = false
			n.add_child(lb)
		5:   # Bombe (schwarz): Kugel mit brennender Lunte
			n.add_child(sphere(0.38, mat(Color(0.10, 0.10, 0.12), 0.4, 0.35, 0.0), Vector3.ZERO, 1.0, 14, 8))
			n.add_child(cylinder(0.07, 0.09, 0.16, mat(Color(0.5, 0.5, 0.55), 0.6, 0.4, 0.0), Vector3(0, 0.40, 0), 8))
			n.add_child(sphere(0.09, mat(Color(1.0, 0.55, 0.1), 0.0, 0.3, 2.5), Vector3(0.0, 0.58, 0.0), 1.0, 8, 4))
		6:   # Magnet (rot, weiße Spitzen): Hufeisen
			var red := mat(Color(0.85, 0.12, 0.12), 0.3, 0.35, 0.8)
			var tip := mat(Color(0.95, 0.95, 0.97), 0.5, 0.3, 0.9)
			n.add_child(box(Vector3(0.18, 0.62, 0.18), red, Vector3(-0.28, 0.0, 0.0)))
			n.add_child(box(Vector3(0.18, 0.62, 0.18), red, Vector3(0.28, 0.0, 0.0)))
			n.add_child(box(Vector3(0.74, 0.18, 0.18), red, Vector3(0.0, -0.22, 0.0)))
			n.add_child(box(Vector3(0.18, 0.16, 0.18), tip, Vector3(-0.28, 0.38, 0.0)))
			n.add_child(box(Vector3(0.18, 0.16, 0.18), tip, Vector3(0.28, 0.38, 0.0)))
		7:   # Zeitlupe (türkis): Sanduhr
			var glass := mat(Color(0.55, 0.95, 0.95), 0.0, 0.3, 0.9)
			var sand := mat(Color(1.0, 0.85, 0.35), 0.0, 0.4, 1.3)
			n.add_child(cylinder(0.30, 0.03, 0.34, glass, Vector3(0, 0.18, 0), 14))
			n.add_child(cylinder(0.03, 0.30, 0.34, glass, Vector3(0, -0.18, 0), 14))
			n.add_child(cylinder(0.10, 0.02, 0.14, sand, Vector3(0, 0.22, 0), 10))
			n.add_child(cylinder(0.02, 0.14, 0.14, sand, Vector3(0, -0.28, 0), 10))
			var capm := mat(Color(0.85, 0.85, 0.9), 0.6, 0.3, 0.6)
			n.add_child(cylinder(0.36, 0.36, 0.06, capm, Vector3(0, 0.37, 0), 14))
			n.add_child(cylinder(0.36, 0.36, 0.06, capm, Vector3(0, -0.37, 0), 14))
		8:   # Sprungfeder (hellgrün): gestapelte Federwindungen
			var spm := mat(Color(0.55, 1.0, 0.30), 0.5, 0.3, 1.0)
			for k in 4:
				var coil := MeshInstance3D.new()
				var ct := TorusMesh.new()
				ct.inner_radius = 0.20
				ct.outer_radius = 0.34
				ct.rings = 16
				ct.ring_segments = 6
				coil.mesh = ct
				coil.material_override = spm
				coil.position = Vector3(0, -0.30 + 0.2 * k, 0)
				coil.rotation = Vector3(0.0, 0.0, 0.18 * (1.0 if k % 2 == 0 else -1.0))
				coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(coil)
			n.add_child(cylinder(0.40, 0.40, 0.06, mat(Color(0.9, 0.9, 0.95), 0.6, 0.3, 0.6), Vector3(0, -0.40, 0), 14))
		9:   # Geist (weiß): Gespenst mit dunklen Augen
			var gm := mat(Color(0.92, 0.95, 1.0), 0.0, 0.4, 1.0)
			n.add_child(sphere(0.34, gm, Vector3(0, 0.12, 0), 1.0, 14, 8))
			n.add_child(cylinder(0.34, 0.34, 0.40, gm, Vector3(0, -0.12, 0), 14))
			var eye := mat(Color(0.08, 0.08, 0.15), 0.0, 0.5, 0.0)
			n.add_child(sphere(0.07, eye, Vector3(-0.12, 0.18, 0.28), 1.0, 8, 4))
			n.add_child(sphere(0.07, eye, Vector3(0.12, 0.18, 0.28), 1.0, 8, 4))
		10:   # Zeit (blau): Stoppuhr, gibt Sekunden auf der Strecke
			var rim := cylinder(0.48, 0.48, 0.12, mat(Color(0.20, 0.50, 1.0), 0.5, 0.3, 1.0), Vector3.ZERO, 22)
			rim.rotation.x = PI * 0.5
			n.add_child(rim)
			var face := cylinder(0.38, 0.38, 0.14, mat(Color(0.96, 0.97, 1.0), 0.0, 0.4, 0.8), Vector3(0, 0, 0.01), 22)
			face.rotation.x = PI * 0.5
			n.add_child(face)
			var hand := mat(Color(0.08, 0.10, 0.25), 0.0, 0.5, 0.0)
			n.add_child(box(Vector3(0.06, 0.30, 0.03), hand, Vector3(0.0, 0.11, 0.09)))
			var h2 := box(Vector3(0.05, 0.22, 0.03), hand, Vector3(0.10, -0.03, 0.09))
			h2.rotation.z = 1.2
			n.add_child(h2)
			var knob := cylinder(0.09, 0.09, 0.14, mat(Color(0.20, 0.50, 1.0), 0.5, 0.3, 1.0), Vector3(0, 0.56, 0), 10)
			n.add_child(knob)
		_:   # Reparatur (grün): Kreuz
			var m2 := mat(Color(0.30, 0.75, 0.38), 0.0, 0.3, 1.1)
			n.add_child(box(Vector3(0.7, 0.22, 0.22), m2))
			n.add_child(box(Vector3(0.22, 0.7, 0.22), m2))
	# Leuchtring
	var ring_cols := [Color(1.0, 0.7, 0.2), Color(0.4, 0.9, 1.0), Color(0.4, 1.0, 0.5), Color(1.0, 0.85, 0.25), Color(0.75, 0.45, 1.0), Color(1.0, 0.35, 0.2), Color(1.0, 0.4, 0.4), Color(0.3, 0.95, 0.9), Color(0.55, 1.0, 0.3), Color(0.85, 0.9, 1.0), Color(0.35, 0.75, 1.0)]
	var ring_col: Color = ring_cols[clampi(type, 0, ring_cols.size() - 1)]
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.66
	tm.outer_radius = 0.76
	tm.rings = 20
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = mat(ring_col, 0.0, 0.4, 1.0)
	ring.rotation.x = PI * 0.5
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ring)
	return n


# ---------------------------------------------------------------- Checkpoint- und Zielbogen
static func _checker_mat(cols: int, rows: int) -> StandardMaterial3D:
	var img := Image.create(cols, rows, false, Image.FORMAT_RGBA8)
	for y in rows:
		for x in cols:
			img.set_pixel(x, y, Color(0.05, 0.05, 0.06) if (x + y) % 2 == 0 else Color(0.97, 0.97, 0.97))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## Bogen quer über die Straße. finish = true: Zielbogen mit Zielflagge-Muster, sonst Checkpoint.
## Vorderseite zeigt nach +z (zum Spieler). Lokale Koordinaten: Straßenmitte bei x = 0.
static func build_gate(finish: bool, half_w: float, text: String) -> Node3D:
	var n := Node3D.new()
	var span := half_w + 1.1
	var post_c := Color(0.92, 0.12, 0.12) if finish else Color(0.15, 0.85, 0.70)
	var post_m := mat(post_c, 0.2, 0.4, 0.9)
	for sx in [-1.0, 1.0]:
		n.add_child(box(Vector3(0.9, 8.0, 0.9), post_m, Vector3(sx * span, 4.0, 0.0)))
	if finish:
		var beam := box(Vector3(span * 2.0 + 0.9, 1.8, 0.7), _checker_mat(24, 2), Vector3(0, 8.1, 0))
		n.add_child(beam)
		var line := plane(Vector2(half_w * 2.0, 2.0), _checker_mat(14, 2), Vector3(0, 0.09, 0))
		n.add_child(line)
	else:
		var bm := mat(Color(0.10, 0.55, 0.45), 0.2, 0.4, 1.0)
		n.add_child(box(Vector3(span * 2.0 + 0.9, 1.8, 0.7), bm, Vector3(0, 8.1, 0)))
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 140 if finish else 110
	lb.pixel_size = 0.012
	lb.modulate = Color(1.0, 0.95, 0.3) if finish else Color(1.0, 1.0, 1.0)
	lb.outline_modulate = Color(0.10, 0.02, 0.02)
	lb.outline_size = 28
	lb.shaded = false
	lb.double_sided = true
	lb.no_depth_test = false
	lb.position = Vector3(0, 10.4 if finish else 8.1, 0.45 if not finish else 0.0)
	n.add_child(lb)
	return n


# ---------------------------------------------------------------- Rampe
## Keil mit Warnstreifen. Lokale Koordinaten: Rampenmitte bei (0, 0, 0), das hohe Ende liegt bei -z.
static func build_ramp(half_w: float, length: float, height: float) -> Node3D:
	var key := "%.2f_%.2f_%.2f" % [half_w, length, height]
	if not _ramp_tpl.has(key):
		_ramp_tpl[key] = _build_ramp_uncached(half_w, length, height)
	return (_ramp_tpl[key] as Node3D).duplicate() as Node3D


static func _build_ramp_uncached(half_w: float, length: float, height: float) -> Node3D:
	var n := Node3D.new()
	var hl := length * 0.5
	var verts := [
		Vector3(-half_w, 0.0, hl), Vector3(half_w, 0.0, hl),
		Vector3(-half_w, height, -hl), Vector3(half_w, height, -hl),
		Vector3(-half_w, 0.0, -hl), Vector3(half_w, 0.0, -hl),
	]
	var faces := [[0, 1, 3, 2], [4, 5, 3, 2], [0, 1, 5, 4], [0, 4, 2], [1, 5, 3]]
	n.add_child(poly(verts, faces, mat(Color(0.95, 0.5, 0.08), 0.3, 0.45)))

	var slope_len := sqrt(length * length + height * height)
	var hz := StandardMaterial3D.new()
	hz.albedo_texture = _hazard_texture()
	hz.uv1_scale = Vector3(half_w * 2.0 / 1.2, slope_len / 1.2, 1.0)
	hz.roughness = 0.5
	hz.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var top := plane(Vector2(half_w * 2.0 - 0.3, slope_len - 0.2), hz, Vector3(0, height * 0.5 + 0.03, 0))
	top.rotation.x = atan(height / length)
	n.add_child(top)
	return n
