extends RefCounted
## Vegetation, Felsen, Alpenobjekte und entfernungsabhängige Landschaftsmeshes.

const Signs := preload("res://gfx/signs.gd")
const City := preload("res://gfx/city.gd")
const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Settings := preload("res://gfx/settings.gd")
const Shaders := preload("res://gfx/shaders.gd")
const Village := preload("res://gfx/village.gd")
const Town := preload("res://gfx/town.gd")
const Coast := preload("res://gfx/coast.gd")
const Autumn := preload("res://gfx/autumn.gd")

static var _cache := {}
static var _static_foliage_meshes := {}
static var _static_foliage_materials := {}
static var _static_foliage_shader: Shader


static func _foliage_static_shader() -> Shader:
	if _static_foliage_shader != null:
		return _static_foliage_shader
	var code: String = Shaders.FOLIAGE_SHADER
	var vertex_start := code.find("void vertex() {")
	var fragment_start := code.find("void fragment() {")
	code = code.substr(0, vertex_start) + "void vertex() {\n}\n" + code.substr(fragment_start)
	_static_foliage_shader = Shader.new()
	_static_foliage_shader.code = code
	return _static_foliage_shader


## Distant foliage keeps its full silhouette and texture but skips nearly invisible wind deformation.
static func _static_foliage_mesh(source: Mesh) -> Mesh:
	var key := source.get_instance_id()
	if _static_foliage_meshes.has(key):
		return _static_foliage_meshes[key]
	var copy := source.duplicate() as ArrayMesh
	var changed := false
	for surface in copy.get_surface_count():
		var material := copy.surface_get_material(surface) as ShaderMaterial
		if material == null or material.shader == null or material.shader.code != Shaders.FOLIAGE_SHADER:
			continue
		var material_key := material.get_instance_id()
		if not _static_foliage_materials.has(material_key):
			var static_material := material.duplicate() as ShaderMaterial
			static_material.shader = _foliage_static_shader()
			static_material.set_shader_parameter("tex", material.get_shader_parameter("tex"))
			static_material.set_shader_parameter("snow", material.get_shader_parameter("snow"))
			static_material.set_shader_parameter("cutoff", material.get_shader_parameter("cutoff"))
			static_material.set_shader_parameter("photo", material.get_shader_parameter("photo"))
			static_material.set_shader_parameter("photo_gain", material.get_shader_parameter("photo_gain"))
			_static_foliage_materials[material_key] = static_material
		copy.surface_set_material(surface, _static_foliage_materials[material_key])
		changed = true
	if not changed:
		return source
	_static_foliage_meshes[key] = copy
	return copy


## Kiefer/Fichte: schlanker rotbrauner Stamm, Astkränze aus Nadelzweigen (Karten mit Nadeltextur).
## lod = true: grobe Fernversion mit gleicher Höhe und Breite, aber nur etwa einem Drittel der Dreiecke.
static func _pine_mesh(seed_value: int, tall: bool = false, snowy: bool = false, lod: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := Geometry.MB.new()
	var cards := Geometry.CardMB.new()
	var h := rng.randf_range(10.0, 13.0) if tall else rng.randf_range(6.0, 8.0)
	var whorls := rng.randi_range(11, 13) if tall else rng.randi_range(10, 12)
	var start := 0.30 if tall else 0.16
	var r0 := rng.randf_range(1.8, 2.3)
	if lod:
		whorls = maxi(7, whorls * 3 / 4)   # ein Viertel weniger Astkränze, dafür breitere Zweige (sonst wirkt er in der Ferne zu dünn)
	var trunk_c := Color(0.20, 0.145, 0.10) if snowy else Color(0.22, 0.14, 0.09)
	Geometry._tube(mb, Vector3(0, -0.25, 0), Vector3(0, h * 0.97, 0), 0.24 if tall else 0.2, 0.05, trunk_c, 6, 0.22, trunk_c.darkened(0.2))   # endet im Grün: keine kahle Holzspitze
	for root in (0 if lod else 2):
		var angle := float(root) * TAU / 2.0 + float(seed_value) * 0.1
		Geometry._tube(mb, Vector3(0, 0.3, 0), Vector3(cos(angle) * 0.65, -0.12, sin(angle) * 0.65), 0.12, 0.035, trunk_c, 3)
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
			var tint := Color(0.39, 0.56, 0.43) * shade * rng.randf_range(0.85, 1.1) * (0.82 + 0.3 * f)
			if snowy:
				# Sky3D beleuchtet Nadeln dunkler: dort mehr Schneeanteil, im eigenen Himmel wie bisher
				var snow_share := rng.randf_range(0.40, 0.80) if Settings.sky3d else rng.randf_range(0.20, 0.55)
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
		var tt := Color(0.48, 0.64, 0.48) * shade
		if snowy:
			tt = Color(0.80, 0.86, 0.92)
		tt.a = 1.0
		cards.add_card(Vector3(0, h * 0.88, 0) + tf * tl * 0.5, ts * 0.26, tf * tl * 0.5, crown, 0.4, tt)
	# senkrechter Wipfel aus zwei gekreuzten Nadelkarten: eine geschlossene grüne Spitze
	var wip := Color(0.50, 0.66, 0.50) * shade
	if snowy:
		wip = Color(0.84, 0.90, 0.95)
	wip.a = 1.0
	var wl := h * 0.20
	cards.add_card(Vector3(0, h * 0.86 + wl * 0.5, 0), Vector3(0.24, 0, 0), Vector3(0, wl * 0.5, 0), crown, 0.4, wip)
	cards.add_card(Vector3(0, h * 0.86 + wl * 0.5, 0), Vector3(0, 0, 0.24), Vector3(0, wl * 0.5, 0), crown, 0.4, wip)
	var m := mb.build()
	m.surface_set_material(0, Materials._wood_mat())
	cards.add_to(m, Materials._foliage_mat("photo_fir_snow" if snowy else "photo_fir"))
	return m


## Winzige Nadelbaum-Silhouette für den fernen Wald: 4 Astkränze mit je 4 Karten, kein Stamm (etwa 40 Dreiecke).
## Höhe und Breite wie bei _pine_mesh mit demselben Startwert.
static func _pine_far_mesh(seed_value: int, tall: bool = false, snowy: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cards := Geometry.CardMB.new()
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
				tint = Color(0.14, 0.28, 0.20).lerp(Color(0.97, 0.98, 1.0), 0.65 if Settings.sky3d else 0.45) * (shade / 0.8) * (0.9 + 0.2 * f)
			tint.a = 1.0
			cards.add_card(Vector3(0, y0, 0) + dir * 0.12 + fwd * len * 0.5, side * (1.1 + 0.4 * (1.0 - f)), fwd * len * 0.5, crown, 0.4, tint)
	var tip := Color(0.50, 0.65, 0.42) * shade
	if snowy:
		tip = Color(0.84, 0.90, 0.95)
	tip.a = 1.0
	cards.add_card(Vector3(0, h * 0.9, 0), Vector3(0.35, 0, 0), Vector3(0, h * 0.12, 0), crown, 0.4, tip)
	var m := ArrayMesh.new()
	cards.add_to(m, Materials._foliage_mat("photo_fir_snow" if snowy else "photo_fir"))
	return m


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
	var pines := _variants("spine_lod", Constants.SNOW_PINE_VARIANTS) if snowy else _variants("pine_lod", Constants.PINE_VARIANTS)
	var leafs := _variants("leaf_lod", Constants.LEAF_VARIANTS).slice(0, 9)   # nur grüne (ein Laubmaterial); im Schnee nicht benutzt
	var fars := _variants("spine_far", Constants.SNOW_PINE_VARIANTS) if snowy else _variants("pine_far", Constants.PINE_VARIANTS)
	var parts := []
	for band in 2:
		var range_x: Vector2 = Constants.SLAB_NEAR if band == 0 else Constants.SLAB_FAR
		var step := 7.5 if band == 0 else 11.0
		var cols := maxi(1, roundi((range_x.y - range_x.x) / step))
		var rows := maxi(1, roundi(Constants.SLAB_LEN / step))
		var cw := (range_x.y - range_x.x) / float(cols)
		var rh := Constants.SLAB_LEN / float(rows)
		for cx in cols:
			for rz in rows:
				var px := range_x.x + (float(cx) + 0.5) * cw + rng.randf_range(-0.4, 0.4) * cw
				var pz := -Constants.SLAB_LEN * 0.5 + (float(rz) + 0.5) * rh + rng.randf_range(-0.4, 0.4) * rh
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
	var m := _static_foliage_mesh(Geometry._merge_meshes(parts))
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
		var range_x: Vector2 = Constants.DSLAB_NEAR if band == 0 else Constants.DSLAB_FAR
		var step := 15.0 if band == 0 else 28.0
		var cols := maxi(1, roundi((range_x.y - range_x.x) / step))
		var rows := maxi(1, roundi(Constants.SLAB_LEN / step))
		var cw := (range_x.y - range_x.x) / float(cols)
		var rh := Constants.SLAB_LEN / float(rows)
		for cx in cols:
			for rz in rows:
				var px := range_x.x + (float(cx) + 0.5) * cw + rng.randf_range(-0.4, 0.4) * cw
				var pz := -Constants.SLAB_LEN * 0.5 + (float(rz) + 0.5) * rh + rng.randf_range(-0.4, 0.4) * rh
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
	var m := Geometry._merge_meshes(parts)
	var tmat := Materials.shared("tree_mat", Color.WHITE, 0.0, 0.88)   # Felsen und Kakteen haben keine eigene Oberfläche: Vertexfarben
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
	var mb := Geometry.MB.new()
	var cards := Geometry.CardMB.new()
	var trunk := Color(0.24, 0.16, 0.09)
	var trunk_top := Color(0.20, 0.14, 0.08)
	var greens := [Color("66845c"), Color("78936b"), Color("52735c"), Color("889b69")]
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
	Geometry._tube(mb, Vector3(0, -0.15, 0), Vector3(0.05, height, 0.03), 0.27 if kind != 2 else 0.15, 0.13 if kind != 2 else 0.08, trunk, 8, 0.25 if kind != 2 else 0.1, trunk_top)
	var nb := rng.randi_range(9, 12) if kind != 2 else rng.randi_range(7, 9)
	var spread := 1.5 if kind != 2 else 1.15
	var crown := Vector3(0, height + 0.5, 0)
	for i in nb:
		var ang := rng.randf() * TAU
		var rad := rng.randf_range(0.25, 1.0) * spread
		var cy := height + rng.randf_range(-0.2, 1.4) * (1.0 if kind != 2 else 0.85)
		var cpos := Vector3(cos(ang) * rad, cy, sin(ang) * rad)
		if rad > 0.55 * spread:
			Geometry._tube(mb, Vector3(0, height - 0.3, 0), cpos * 0.8 + Vector3(0, -0.2, 0), 0.12 if kind != 2 else 0.07, 0.05, trunk_top, 5)
		var bsize := rng.randf_range(0.7, 1.1) * (1.0 if kind != 2 else 0.85)
		var card_scale := 1.3 if lod else 1.0   # Fernversion: jede zweite Karte, etwas größer (sieht fast gleich aus)
		for k in 26:
			var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 1.0), rng.randf_range(-1, 1)).limit_length(1.0) * bsize
			var b := Geometry._rand_basis(rng)
			var half := rng.randf_range(0.34, 0.52) * (1.0 if kind != 2 else 0.85)
			var p := cpos + off
			var up_amt := clampf((p.y - height) / 1.8 + 0.4, 0.0, 1.0)
			var v := rng.randf_range(0.85, 1.12) * (0.62 + 0.5 * up_amt)
			var col := Color(base.r * v, base.g * v, base.b * v, 1.0)
			if lod and k % 2 != 0:
				continue
			cards.add_card(p, b.x * half * card_scale, b.y * half * card_scale, crown, 0.5, col)
	var m := mb.build()
	m.surface_set_material(0, Materials._wood_mat())
	var foliage := "photo_leaf2" if kind == 2 else "photo_leaf"   # Birke heller; im Wald nur ein Laubmaterial (Zeichenaufrufe)
	if kind == 1:
		foliage = ["photo_autumn_y", "photo_autumn_o", "photo_autumn_r"][seed_value % 3]
	cards.add_to(m, Materials._foliage_mat(foliage))
	return m


## Grasstreifen neben der Straße: viele senkrechte Karten mit Foto-Grasbüscheln (textures/foliage/grass_strip.png)
## zwischen x0 und x1 (seitlich), über die Länge `length` (z mittig). Die Karten stehen meist quer zur Fahrtrichtung,
## damit man sie aus der Verfolgerkamera sieht; Normalen zeigen nach oben, so ist das Gras so hell wie der Boden.
static func grass_verge_mesh(seed_value: int, x0: float, x1: float, length: float) -> ArrayMesh:
	var key := "gverge_%d_%s_%s_%s" % [seed_value, x0, x1, length]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var lo := minf(x0, x1)
	var hi := maxf(x0, x1)
	var count := int((hi - lo) * length * 1.5)
	for k in count:
		# dichter an der Straße, außen lockerer
		var t := pow(rng.randf(), 1.4)
		var near_x := x0 + (x1 - x0) * t
		var c := Vector3(near_x, 0.0, rng.randf_range(-0.5, 0.5) * length)
		var h := rng.randf_range(0.5, 0.95) * (1.0 - 0.25 * t)
		var w := rng.randf_range(0.9, 1.6)
		var yaw := rng.randf_range(-0.9, 0.9) if rng.randf() < 0.8 else PI * 0.5 + rng.randf_range(-0.4, 0.4)
		var ax := Vector3(cos(yaw), 0.0, sin(yaw)) * w * 0.5
		var lean := Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08))
		var top := Vector3(0, h, 0) + lean
		var u0 := rng.randf()
		var du := (w / h) * 0.25
		var v_bot := rng.randf_range(0.30, 0.38)
		var v_top := v_bot + rng.randf_range(0.12, 0.2)
		var base := verts.size()
		for corner in [[c - ax - Vector3(0, 0.06, 0), Vector2(u0, 1.0), v_bot], [c + ax - Vector3(0, 0.06, 0), Vector2(u0 + du, 1.0), v_bot],
				[c - ax + top, Vector2(u0, 0.0), v_top], [c + ax + top, Vector2(u0 + du, 0.0), v_top]]:
			verts.append(corner[0])
			norms.append(Vector3.UP)
			var b: float = corner[2]
			cols.append(Color(b, b, b, 1.0))
			uvs.append(corner[1])
		idx.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, Materials._foliage_mat("photo_grass"))
	_cache[key] = m
	return m


## Baumstumpf mit Wurzelanlauf und hellem Schnitt oben.
static func _stump_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := Geometry.MB.new()
	var r := rng.randf_range(0.30, 0.52)
	var h := rng.randf_range(0.35, 0.8)
	var bark := Color(0.26, 0.17, 0.10)
	var top := Vector3(rng.randf_range(-0.04, 0.04), h, rng.randf_range(-0.04, 0.04))
	Geometry._tube(mb, Vector3(0, -0.15, 0), top, r, r * 0.88, bark, 9, 0.18, bark)
	Geometry._tube(mb, top - Vector3(0, 0.03, 0), top + Vector3(0, 0.005, 0), r * 0.86, r * 0.86, Color(0.74, 0.56, 0.34), 9)   # heller Schnitt
	return mb.build()


## Umgestürzter Stamm mit hellen Schnittflächen und ein paar Aststummeln.
static func _log_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := Geometry.MB.new()
	var length := rng.randf_range(3.0, 4.4)
	var r := rng.randf_range(0.22, 0.38)
	var bark := Color(0.25, 0.17, 0.11)
	var cut := Color(0.74, 0.56, 0.34)
	var a := Vector3(-length * 0.5, r * 0.85, 0)
	var b := Vector3(length * 0.5, r * 0.85 + rng.randf_range(-0.05, 0.12), rng.randf_range(-0.15, 0.15))
	var mid := (a + b) * 0.5
	Geometry._tube(mb, mid, a, r, r * 0.92, bark, 8, 0.0, bark)
	Geometry._tube(mb, mid, b, r, r * 0.80, bark, 8, 0.0, bark)
	var da := (a - mid).normalized()
	var db := (b - mid).normalized()
	Geometry._tube(mb, a - da * 0.03, a + da * 0.005, r * 0.90, r * 0.90, cut, 8)
	Geometry._tube(mb, b - db * 0.03, b + db * 0.005, r * 0.78, r * 0.78, cut, 8)
	for k in rng.randi_range(1, 3):
		var p := mid + (b - a) * rng.randf_range(-0.35, 0.35) + Vector3(0, r * 0.7, 0)
		Geometry._tube(mb, p, p + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.35, 0.7), rng.randf_range(-0.4, 0.4)), 0.07, 0.03, bark, 5)
	return mb.build()


static func _bush_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cards := Geometry.CardMB.new()
	var base := Color(0.34, 0.54, 0.22).lerp(Color(0.50, 0.66, 0.28), rng.randf())
	var crown := Vector3(0, 0.1, 0)
	for k in 34:
		var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.0, 0.9), rng.randf_range(-0.8, 0.8)).limit_length(1.0)
		off = Vector3(off.x * 1.0, off.y * 0.8, off.z)
		var b := Geometry._rand_basis(rng)
		var half := rng.randf_range(0.35, 0.6)
		var v := rng.randf_range(0.8, 1.1) * (0.6 + 0.5 * off.y)
		cards.add_card(off + Vector3(0, 0.25, 0), b.x * half, b.y * half, crown, 0.5, Color(base.r * v, base.g * v, base.b * v, 1.0))
	var m := ArrayMesh.new()
	cards.add_to(m, Materials._foliage_mat("photo_bush"))
	return m


static func _rock_mesh(seed_value: int, red: bool = false, snowy: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := Geometry._noise(seed_value)
	var mb := Geometry.MB.new()
	var base := Color(0.48, 0.46, 0.43).lerp(Color(0.40, 0.42, 0.45), rng.randf())
	if red:
		base = Color(0.60, 0.34, 0.22).lerp(Color(0.74, 0.50, 0.32), rng.randf())
	var rtop := base.lightened(0.18)
	if snowy:
		rtop = Color(0.94, 0.96, 1.0)
		base = Color(0.52, 0.54, 0.58)
	Geometry._blob(mb, Vector3(0, 0.25, 0), rng.randf_range(0.8, 1.2), 0.62, 0.5, rtop, base.darkened(0.3), nz, 5, 8, true)
	if rng.randf() < 0.7:
		Geometry._blob(mb, Vector3(rng.randf_range(0.8, 1.2), 0.12, rng.randf_range(-0.4, 0.4)), rng.randf_range(0.3, 0.55), 0.7, 0.5, rtop if snowy else base.lightened(0.1), base.darkened(0.3), nz, 5, 7, true)
	for chip in 3:
		var angle := float(chip) * 2.1 + rng.randf_range(-0.3, 0.3)
		var radius := rng.randf_range(0.16, 0.28)
		Geometry._blob(mb, Vector3(cos(angle) * 1.25, -0.02, sin(angle) * 0.85), radius, 0.45, 0.35,
			rtop if snowy else base, base.darkened(0.25), nz, 3, 5, true)
	return mb.build()


## Höhe des Talhangs (ohne Rippen) im Abstand u von der Straßenmitte, bei voller Ausprägung.
static func hill_height(u: float) -> float:
	if u <= float(Constants.HILL_U[0]):
		return 0.0
	for i in range(1, Constants.HILL_U.size()):
		if u <= float(Constants.HILL_U[i]):
			var f := (u - float(Constants.HILL_U[i - 1])) / (float(Constants.HILL_U[i]) - float(Constants.HILL_U[i - 1]))
			return lerpf(float(Constants.HILL_H[i - 1]), float(Constants.HILL_H[i]), f)
	return float(Constants.HILL_H[Constants.HILL_H.size() - 1])


static func _hill_mesh(side: float, idx: int, l: float) -> ArrayMesh:
	var us: Array = Constants.HILL_U
	var hs: Array = Constants.HILL_H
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
			if edge:   # Stoßkante zum Nachbarstück: neutrale Werte, damit die Farben dort lückenlos anschließen
				jit = 1.0
			if hh < 9.0:
				c = Color(0.045, 0.12, 0.02)
			elif hh < 20.0:
				c = Color(0.06, 0.10, 0.04).lerp(Color(0.15, 0.16, 0.15), clampf((hh - 9.0) / 11.0, 0.0, 1.0))
			else:
				var band := 0.80 + 0.30 * float(int(hh / 5.0) % 2)
				c = Color(0.16, 0.17, 0.165) * band
				# Schnee ab etwa 24 m: auf Rippen und Graten früher, in Rinnen später, dazu eine unregelmäßige Schneegrenze
				var sn := 0.5 if edge else float((int(hash(Vector2i(i * 3 + 1, j + idx * 11))) & 255)) / 255.0
				var snow_k := clampf((hh - 24.0 + (sn - 0.5) * 14.0 + rib * 5.0) / 10.0, 0.0, 1.0)
				c = c.lerp(Color(0.64, 0.67, 0.74), snow_k * 0.95)
			var shade := 1.0 + 0.30 * clampf(rib, -1.0, 1.0)   # Rippen heller, Rinnen dunkler
			crow.append(Color(c.r * jit * shade, c.g * jit * shade, c.b * jit * shade, 1.0))
		pts.append(row)
		cols.append(crow)
	# Weiche Schattierung: Normale je Gitterpunkt aus den Nachbarpunkten. An den Stoßkanten (j = 0, nz - 1) nur aus
	# dem Querprofil, das bei allen Stücken gleich ist: so schließen benachbarte Hangstücke ohne Knick an.
	var up_ref := Vector3(-side * 0.5, 1.0, 0.0)
	var nrms: Array = []
	for i in us.size():
		var nrow: Array = []
		for j in nz:
			var ia := maxi(i - 1, 0)
			var ib := mini(i + 1, us.size() - 1)
			var across: Vector3 = (pts[ib][j] as Vector3) - (pts[ia][j] as Vector3)
			var along := Vector3(0.0, 0.0, 1.0)
			if j > 0 and j < nz - 1:
				along = (pts[i][j + 1] as Vector3) - (pts[i][j - 1] as Vector3)
			var n := across.cross(along).normalized()
			if n.dot(up_ref) < 0.0:
				n = -n
			nrow.append(n)
		nrms.append(nrow)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
			var n00: Vector3 = nrms[i][j]
			var n01: Vector3 = nrms[i][j + 1]
			var n10: Vector3 = nrms[i + 1][j]
			var n11: Vector3 = nrms[i + 1][j + 1]
			for tri in [[p00, p10, p11, c00, c10, c11, n00, n10, n11], [p00, p11, p01, c00, c11, c01, n00, n11, n01]]:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var c3: Vector3 = tri[2]
				var nrm := (b - a).cross(c3 - a).normalized()
				if nrm.dot(up_ref) < 0.0:
					nrm = -nrm
				# Godot: Vorderseite = im Uhrzeigersinn gesehen von außen -> (b-a)x(c-a) zeigt dann nach innen
				var ca: Color = tri[3]
				var cb: Color = tri[4]
				var cc: Color = tri[5]
				var na: Vector3 = tri[6]
				var nb: Vector3 = tri[7]
				var nc: Vector3 = tri[8]
				if (b - a).cross(c3 - a).dot(nrm) > 0.0:
					var tmp := b
					b = c3
					c3 = tmp
					var tc := cb
					cb = cc
					cc = tc
					var tn := nb
					nb = nc
					nc = tn
				for k in 3:
					st.set_color([ca, cb, cc][k])
					st.set_normal([na, nb, nc][k])
					st.add_vertex([a, b, c3][k])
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


## Blendet ein Szenerie-Objekt (samt Kindern) am fernen Ende des Rings weich aus, damit es beim Umsetzen nicht aufpoppt.
## Teile mit eigener Sichtgrenze (Fernversion der Bäume, Kleinzeug) bleiben unverändert.
static func apply_ring_fade(n: Node) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		if g.visibility_range_end == 0.0:
			g.visibility_range_end = Constants.RING_FADE_END
			g.visibility_range_end_margin = Constants.RING_FADE_LEN
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for ch in n.get_children():
		apply_ring_fade(ch)


static func make_hill_pair(l: float, idx: int) -> Array:
	var m := Materials._hill_mat()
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
	var mb := Geometry.MB.new()
	var hs := [-3.0, 0.2, 2.5, 7.0, 12.5, 17.5, 22.0, 25.5, 27.0]
	var rxs := [10.0, 8.5, 5.8, 4.8, 4.2, 3.5, 2.8, 2.0, 0.5]
	var rzs := [11.5, 10.0, 8.2, 7.0, 6.5, 5.5, 4.5, 3.0, 0.8]
	var n_pts := 10
	var base := Color(0.24, 0.25, 0.23).lerp(Color(0.20, 0.22, 0.23), rng.randf())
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
	var mb := Geometry.MB.new()
	var col := Color(0.38, 0.44, 0.20).lerp(Color(0.48, 0.48, 0.24), rng.randf())
	var top := col.lightened(0.15)
	var h := rng.randf_range(2.8, 4.6)
	Geometry._tube(mb, Vector3(0, -0.3, 0), Vector3(0, h, 0), 0.24, 0.19, col, 7, 0.1, top)
	for rib in 8:
		var angle := float(rib) * TAU / 8.0
		var offset := Vector3(cos(angle) * 0.20, 0, sin(angle) * 0.20)
		Geometry._tube(mb, offset + Vector3(0, 0.15, 0), offset * 0.84 + Vector3(0, h - 0.12, 0), 0.018, 0.012, col.lightened(0.16), 3)
	var arms := rng.randi_range(0, 3)
	for i in arms:
		var sd := -1.0 if i % 2 == 0 else 1.0
		var y := h * rng.randf_range(0.30, 0.62)
		var out := rng.randf_range(0.65, 1.05)
		var up := rng.randf_range(0.7, 1.4)
		var z := rng.randf_range(-0.12, 0.12)
		Geometry._tube(mb, Vector3(0, y, z), Vector3(sd * out, y + 0.08, z), 0.12, 0.11, col, 6, 0.0, top)
		Geometry._tube(mb, Vector3(sd * out, y - 0.05, z), Vector3(sd * out, y + up, z), 0.115, 0.09, col, 6, 0.0, top)
	var m := mb.build()
	m.surface_set_material(0, Materials._wood_mat())
	return m


## Dornbusch: dürre Zweige und ein paar trockene Blattkarten.
static func _dry_bush_mesh(seed_value: int, snowy: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := Geometry.MB.new()
	var cards := Geometry.CardMB.new()
	var base := Color(0.60, 0.48, 0.28).lerp(Color(0.72, 0.60, 0.34), rng.randf())
	if snowy:   # kahle, dunkle Zweige statt sandfarbener
		base = Color(0.34, 0.28, 0.25).lerp(Color(0.42, 0.35, 0.31), rng.randf())
	for i in 18:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.0), rng.randf_range(-1, 1)).normalized()
		var len := rng.randf_range(0.55, 1.05)
		Geometry._tube(mb, Vector3(0, -0.05, 0), d * len + Vector3(0, 0.1, 0), 0.04, 0.012, base.darkened(0.2), 4, 0.0, base)
	var crown := Vector3(0, 0.1, 0)
	for k in 12:
		var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.1, 0.8), rng.randf_range(-0.8, 0.8)).limit_length(0.9)
		var b := Geometry._rand_basis(rng)
		var half := rng.randf_range(0.25, 0.4)
		var v := rng.randf_range(0.8, 1.1)
		var c := Color(0.95 * v, 0.80 * v, 0.50 * v, 1.0)
		if snowy:   # Schneehauben statt Laub: weißlich, nur etwa die Hälfte der Karten
			if k % 2 == 1:
				continue
			c = Color(0.92 * v, 0.95 * v, 1.0, 1.0)
		cards.add_card(off + Vector3(0, 0.2, 0), b.x * half, b.y * half, crown, 0.5, c)
	var m := mb.build()
	m.surface_set_material(0, Materials._wood_mat())
	cards.add_to(m, Materials._foliage_mat("frond_snow" if snowy else "leaf"))
	return m


## Abgestorbener Baum: kahler, schiefer Stamm mit ein paar Ästen.
static func _dead_tree_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mb := Geometry.MB.new()
	var col := Color(0.44, 0.36, 0.30).lerp(Color(0.52, 0.44, 0.36), rng.randf())
	var top := col.lightened(0.25)
	var h := rng.randf_range(2.6, 3.6)
	var lean := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
	Geometry._tube(mb, Vector3(0, -0.2, 0), Vector3(0, h, 0) + lean, 0.24, 0.07, col, 6, 0.2, top)
	for i in rng.randi_range(3, 5):
		var f := rng.randf_range(0.45, 0.9)
		var a := Vector3(0, h * f, 0) + lean * f
		var ang := rng.randf() * TAU
		var e := a + Vector3(cos(ang) * rng.randf_range(0.6, 1.2), rng.randf_range(0.3, 0.9), sin(ang) * rng.randf_range(0.6, 1.2))
		Geometry._tube(mb, a, e, 0.08, 0.025, col, 5, 0.0, top)
	var m := mb.build()
	m.surface_set_material(0, Materials._wood_mat())
	return m


## Tafelberg: übereinandergestapelte, flach gedrückte Felsplatten in Sandsteinfarben.
static func _butte_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := Geometry._noise(seed_value)
	var mb := Geometry.MB.new()
	var cols := [Color(0.56, 0.28, 0.17), Color(0.78, 0.50, 0.30), Color(0.66, 0.38, 0.22)]
	var layers := rng.randi_range(3, 4)
	for i in layers:
		var r := (3.6 - 0.55 * float(i)) * rng.randf_range(0.9, 1.1)
		var c: Color = cols[(i + rng.randi_range(0, 2)) % cols.size()]
		var ox := rng.randf_range(-0.3, 0.3)
		Geometry._blob(mb, Vector3(ox, 0.9 + 1.5 * float(i), 0), r, 0.62, 0.22, c.lightened(0.12), c.darkened(0.2), nz, 5, 9, true)
	return mb.build()


# ---------------------------------------------------------------- Blumen und Pilze (Wald)
static func _flower_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := Geometry._noise(seed_value)
	var mb := Geometry.MB.new()
	var green := Color(0.24, 0.42, 0.15)
	# Blattrosette am Boden
	for i in 6:
		var a := TAU * float(i) / 6.0 + rng.randf_range(-0.3, 0.3)
		Geometry._slab(mb, Vector3(0, 0.03, 0), Vector3(cos(a), 0, sin(a)), rng.randf_range(0.28, 0.48), 0.07, 0.12, green * rng.randf_range(0.8, 1.15))
	var cnt := rng.randi_range(6, 9)
	for i in cnt:
		var a := rng.randf() * TAU
		var d := 0.5 * sqrt(rng.randf())
		var o := Vector3(cos(a) * d, 0.0, sin(a) * d)
		var h := rng.randf_range(0.30, 0.65)
		var tip := o + Vector3(rng.randf_range(-0.06, 0.06), h, rng.randf_range(-0.06, 0.06))
		Geometry._tube(mb, o, tip, 0.014, 0.010, green, 3)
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
		Geometry._blob(mb, hc + ax * 0.012, 0.03, 0.8, 0.1, Color(1.0, 0.82, 0.15), Color(0.85, 0.6, 0.1), nz, 3, 5, true)
	var m := mb.build()
	m.surface_set_material(0, Materials._lp_mat())
	return m


static func _mushroom_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nz := Geometry._noise(seed_value)
	var mb := Geometry.MB.new()
	for i in rng.randi_range(2, 4):
		var o := Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25))
		var h := rng.randf_range(0.12, 0.26)
		Geometry._tube(mb, o, o + Vector3(0, h, 0), 0.035, 0.028, Color(0.85, 0.80, 0.68), 5)
		Geometry._blob(mb, o + Vector3(0, h, 0), rng.randf_range(0.09, 0.15), 0.55, 0.12, Color(0.90, 0.30, 0.12), Color(0.60, 0.16, 0.08), nz, 4, 7, true)
	return mb.build()


# ---------------------------------------------------------------- Farn und Lichtstrahlen (Wald)
static func _fern_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cards := Geometry.CardMB.new()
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
	cards.add_to(m, Materials._foliage_mat("photo_fern"))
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
	var key := "fogbank_mat_%d_%s" % [Settings.tod, str(Settings.rain)]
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
		img.generate_mipmaps()
		var col := Color(0.68, 0.77, 0.84)
		if Settings.night:
			col = Color(0.14, 0.18, 0.30)
		elif Settings.tod == Constants.TOD_EVENING:
			col = Color(0.64, 0.59, 0.60)
		elif Settings.tod == Constants.TOD_MORNING:
			col = Color(0.95, 0.88, 0.86)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.albedo_texture = ImageTexture.create_from_image(img)
		sm.albedo_color = Color(col.r, col.g, col.b, 0.14)
		sm.disable_fog = true
		sm.proximity_fade_enabled = true
		sm.proximity_fade_distance = 1.8
		sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		sm.distance_fade_min_distance = 3.0
		sm.distance_fade_max_distance = 14.0
		_cache[key] = sm
	var root := Node3D.new()
	for k in 2:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.orientation = PlaneMesh.FACE_Y
		qm.size = Vector2(rng.randf_range(18.0, 28.0), rng.randf_range(12.0, 18.0))
		q.mesh = qm
		q.material_override = _cache[key]
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.rotation.y = rng.randf_range(-0.5, 0.5) + (0.0 if k == 0 else rng.randf_range(-0.3, 0.3))
		q.position = Vector3(rng.randf_range(-6.0, 6.0), 0.45 + float(k) * 0.4, rng.randf_range(-6.0, 6.0))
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
			"aleaf":
				arr.append(_leaf_mesh(1700 + i * 13, 1))
			"aleaf_lod":
				arr.append(_leaf_mesh(1700 + i * 13, 1, true))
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


## Holzschild mit Spruch (selten "Willkommen in ...") und Text auf beiden Seiten, für alle Umgebungen.
static func _sign_node(rng: RandomNumberGenerator) -> Node3D:
	var l1 := "Willkommen in"
	var l2 := "Staubtal"
	if Settings.biome == 0:
		l1 = "Willkommen im"
		l2 = "Tannenwald"
	elif Settings.biome == 2:
		l2 = "Frosttal"
	elif Settings.biome == 3:
		l2 = "Innenstadt"
	elif Settings.biome == 4:
		l2 = "Alpenpass"
	elif Settings.biome == 5:
		l2 = "Kleinhausen"
	elif Settings.biome == 6:
		l1 = "Willkommen in der"
		l2 = "Altstadt"
	elif Settings.biome == 7:
		l1 = "Willkommen an der"
		l2 = "Riviera"
	elif Settings.biome == 8:
		l1 = "Willkommen im"
		l2 = "Weinland"
	if rng.randf() < 0.8:
		var jk: Array = Constants.SIGN_JOKES[rng.randi() % Constants.SIGN_JOKES.size()]
		l1 = jk[0]
		l2 = jk[1]
	return Signs.build(l1, l2, Settings.biome)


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
	var v := _variants(sk, Constants.SNOW_PINE_VARIANTS if sk == "spine" else 4)
	var mi := MeshInstance3D.new()
	var spick := rng.randi() % v.size()
	mi.mesh = v[spick]
	if mi.mesh.surface_get_material(0) == null:
		mi.material_override = tree_mat
	if sk == "srock":
		mi.material_override = Materials.scenery_rock(2)
	if sk == "spine":   # nah die volle Fichte, weiter weg die grobe Version (wie im Wald)
		mi.visibility_range_end = Constants.PINE_LOD_DIST
		mi.visibility_range_end_margin = Constants.LOD_FADE
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var far := MeshInstance3D.new()
		far.mesh = _static_foliage_mesh(_variants("spine_lod", Constants.SNOW_PINE_VARIANTS)[spick])
		far.visibility_range_begin = Constants.PINE_LOD_DIST
		far.visibility_range_begin_margin = Constants.LOD_FADE
		far.visibility_range_end = Constants.RING_FADE_END
		far.visibility_range_end_margin = Constants.RING_FADE_LEN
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


# ---------------------------------------------------------------- Alpen
## Almhütte: weißes Erdgeschoss, Holzobergeschoss mit Balkon, flaches Satteldach mit Giebel, Blumenkästen.
static func _chalet_node(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var wood := Materials.timber(Color("876344"))
	var dark := Materials.timber(Color("453d35"))
	var white := Materials.shared("chalet_white", Color(0.92, 0.90, 0.84), 0.0, 0.85)
	var stone := Materials._rock_mat("chalet_foundation", Color("9b978a"), 0.6)
	var glassm := Materials.shared("chalet_glass", Color(0.12, 0.16, 0.22), 0.0, 0.3)
	n.add_child(Geometry.box(Vector3(6.7, 3.2, 5.3), stone, Vector3(0, -1.5, 0)))   # Sockel reicht tief, damit die Hütte am Hang nicht schwebt
	n.add_child(Geometry.box(Vector3(6.4, 1.8, 5.0), white, Vector3(0, 0.9, 0)))
	n.add_child(Geometry.box(Vector3(6.4, 1.8, 5.0), wood, Vector3(0, 2.7, 0)))
	# Timber framing ties pale plaster to the balcony and roof.
	for x in [-3.05, 0.0, 3.05]:
		n.add_child(Geometry.box(Vector3(0.14, 3.5, 0.12), dark, Vector3(x, 1.75, 2.56)))
	n.add_child(Geometry.box(Vector3(6.4, 0.13, 0.12), dark, Vector3(0, 1.8, 2.56)))
	# Balkon vor dem Obergeschoss
	n.add_child(Geometry.box(Vector3(5.0, 0.12, 1.2), wood, Vector3(0, 1.85, 3.1)))
	n.add_child(Geometry.box(Vector3(5.0, 0.08, 0.08), dark, Vector3(0, 2.6, 3.65)))
	for i in 7:
		n.add_child(Geometry.box(Vector3(0.05, 0.75, 0.05), dark, Vector3(-2.4 + 0.8 * float(i), 2.2, 3.65)))
	# Dach: zwei flache Platten mit Überstand und Giebeldreiecken
	for sz in [-1.0, 1.0]:
		var slab := Geometry.box(Vector3(7.6, 0.16, 3.4), dark, Vector3(0, 4.16, sz * 1.5))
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
	n.add_child(Geometry.box(Vector3(1.0, 1.7, 0.06), dark, Vector3(0, 0.85, 2.52)))
	for wx in [-2.0, 2.0]:
		n.add_child(Geometry.box(Vector3(0.8, 0.8, 0.06), glassm, Vector3(wx, 1.0, 2.52)))
	for wx2 in [-1.8, 1.8]:
		n.add_child(Geometry.box(Vector3(0.8, 0.9, 0.06), glassm, Vector3(wx2, 2.8, 2.52)))
		n.add_child(Geometry.box(Vector3(1.0, 0.22, 0.3), Materials.shared("chalet_flower", Color(0.85, 0.15, 0.22), 0.0, 0.8), Vector3(wx2, 2.3, 2.7)))
	n.add_child(Geometry.box(Vector3(0.6, 1.4, 0.6), stone, Vector3(-2.2, 5.0, -1.0)))
	n.scale = Vector3.ONE * rng.randf_range(0.95, 1.3)
	return n


## Kuh: gerundeter Körper, Flecken, Kopf mit Hörnern und Ohren, Euter, Schwanz, Glocke.
static func _cow_node(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var white := Materials.shared("cow_white", Color(0.94, 0.93, 0.90), 0.0, 0.9)
	var black := Materials.shared("cow_black", Color(0.09, 0.08, 0.08), 0.0, 0.9)
	var brown := Materials.shared("cow_brown", Color(0.45, 0.27, 0.15), 0.0, 0.9)
	var pink := Materials.shared("cow_pink", Color(0.90, 0.66, 0.66), 0.0, 0.9)
	var horn := Materials.shared("cow_horn", Color(0.90, 0.86, 0.72), 0.0, 0.7)
	var brass := Materials.shared("cow_bell", Color(0.85, 0.65, 0.18), 0.6, 0.4)
	var patch: Material = brown if rng.randf() < 0.3 else black
	var body := Geometry.sphere(0.5, white, Vector3(0, 1.15, 0), 1.0, 14, 8)
	body.scale = Vector3(1.9, 1.0, 0.85)
	n.add_child(body)
	for k in rng.randi_range(2, 3):
		var sp := Geometry.sphere(0.5, patch, Vector3(rng.randf_range(-0.55, 0.45), 1.15 + rng.randf_range(-0.03, 0.06), rng.randf_range(-0.04, 0.04)), 1.0, 10, 6)
		sp.scale = Vector3(rng.randf_range(0.35, 0.8), 1.05, 0.9)
		n.add_child(sp)
	# Beine mit Hufen (reichen tief, damit sie am Hang nicht schweben)
	for lx in [-0.65, 0.62]:
		for lz in [-0.26, 0.26]:
			n.add_child(Geometry.cylinder(0.09, 0.065, 1.0, white, Vector3(lx, 0.4, lz), 8))
			n.add_child(Geometry.box(Vector3(0.14, 0.12, 0.14), black, Vector3(lx, -0.06, lz)))
	# Kopf
	var head := Geometry.sphere(0.5, patch if rng.randf() < 0.5 else white, Vector3(1.12, 1.22, 0), 1.0, 12, 7)
	head.scale = Vector3(0.62, 0.62, 0.52)
	head.rotation.z = -0.35
	n.add_child(head)
	var snout := Geometry.sphere(0.5, pink, Vector3(1.37, 1.05, 0), 1.0, 10, 6)
	snout.scale = Vector3(0.3, 0.3, 0.42)
	n.add_child(snout)
	for ez in [-1.0, 1.0]:
		var ear := Geometry.box(Vector3(0.22, 0.07, 0.14), black, Vector3(1.0, 1.45, ez * 0.3))
		ear.rotation.x = ez * 0.4
		n.add_child(ear)
		var hn := Geometry.cylinder(0.01, 0.035, 0.2, horn, Vector3(1.02, 1.5, ez * 0.15), 6)
		hn.rotation.x = ez * 0.5
		n.add_child(hn)
	var udder := Geometry.sphere(0.5, pink, Vector3(-0.35, 0.62, 0), 1.0, 8, 5)
	udder.scale = Vector3(0.38, 0.3, 0.4)
	n.add_child(udder)
	var tail := Geometry.cylinder(0.025, 0.03, 0.75, black, Vector3(-0.98, 1.0, 0), 5)
	tail.rotation.z = 0.15
	n.add_child(tail)
	var bell := Geometry.cylinder(0.07, 0.09, 0.12, brass, Vector3(0.82, 0.88, 0), 8)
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
		var scree_m := Materials.shared("scree_ground", Color(0.22, 0.20, 0.17), 0.0, 0.95)
		var edge_m := Materials.shared("scree_edge", Color(0.20, 0.27, 0.12), 0.0, 0.95)
		cn.add_child(Geometry.box(Vector3(28.4, 0.4, 8.8), scree_m, Vector3(0, 0.25, 0)))
		cn.add_child(Geometry.box(Vector3(3.6, 0.4, 8.8), edge_m, Vector3(-12.4, 0.23, 0)))   # weicher Übergang zum Gras (Straßenseite)
		return cn
	# Felswand: stark gestreckte Felsen, teils mit Schneekappe
	var tree_mat := Materials.shared("tree_mat", Color.WHITE, 0.0, 0.88)
	var v := _variants("cliff" if force == "wall" else ("rock" if force == "scree" else ("srock" if rng.randf() < 0.55 else "rock")), 4)
	var mi := MeshInstance3D.new()
	mi.mesh = v[rng.randi() % v.size()]
	if mi.mesh.surface_get_material(0) == null:
		# Vertexfarbe mal Felstextur: Wände (Netz etwa 20 m breit) mit 5-m-Kachel, Brocken (Netz etwa 2 m, später stark gestreckt) mit 1,5-m-Kachel
		mi.material_override = Materials._rock_mat("wallvc", Color(2.6, 2.6, 2.6), 5.0, true) if force == "wall" else Materials._rock_mat("rockvc", Color(2.6, 2.6, 2.6), 1.5, true)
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


static func scenery_item(rng: RandomNumberGenerator, force: String = "") -> Node3D:
	var tree_mat := Materials.shared("tree_mat", Color.WHITE, 0.0, 0.88)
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
		frmi.visibility_range_end = Constants.SMALL_VIS_DIST
		return frmi
	if force == "flower" or force == "mushroom":
		var fv := _variants(force, 5 if force == "flower" else 3)
		var fmi := MeshInstance3D.new()
		fmi.mesh = fv[rng.randi() % fv.size()]
		fmi.material_override = tree_mat
		fmi.scale = Vector3.ONE * rng.randf_range(1.0, 1.7)
		fmi.rotation.y = rng.randf() * TAU
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmi.visibility_range_end = Constants.SMALL_VIS_DIST
		return fmi
	if force == "stump" or force == "log":
		var sv := _variants(force, 4)
		var smi := MeshInstance3D.new()
		smi.mesh = sv[rng.randi() % sv.size()]
		smi.material_override = tree_mat
		smi.scale = Vector3.ONE * rng.randf_range(0.9, 1.4)
		smi.rotation.y = rng.randf() * TAU
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.visibility_range_end = Constants.SMALL_VIS_DIST * 1.3
		return smi
	if force == "sign":
		return _sign_node(rng)
	if Settings.biome == 3:
		return City._city_item(rng, force)
	if Settings.biome == 8:   # Herbst: eigene Bäume und Weinberg; Winzerhäuser aus dem Dorf
		if force in Autumn.KINDS and force != "atree":
			return Autumn.item(rng, force)
		if force in ["fhouse", "barn", "church"]:
			return Village.item(rng, force)
	if Settings.biome == 7 and force in Coast.KINDS:   # Küste
		return Coast.item(rng, force)
	if Settings.biome == 6 and force in Town.KINDS:   # Kleinstadt
		return Town.item(rng, force)
	if Settings.biome == 5:   # Dorf
		if force in Village.KINDS:
			return Village.item(rng, force)
		if force == "lamp":
			return City._lamp_node()
		if force == "cow":
			return _cow_node(rng)
	if Settings.biome == 4 and force in ["chalet", "cow", "cliff", "wall", "scree", "carpet"]:
		return _alpine_item(rng, force)
	if Settings.biome == 2:
		return _snow_item(rng, force, tree_mat)
	if Settings.biome == 1 and force != "sign":
		var dk := force
		if dk == "":
			var dr := rng.randf()
			dk = "cactus" if dr < 0.3 else ("drybush" if dr < 0.55 else ("drock" if dr < 0.78 else ("deadtree" if dr < 0.9 else "butte")))
		var dv := _variants(dk, 4 if dk != "cactus" else 6)
		var dmi := MeshInstance3D.new()
		dmi.mesh = dv[rng.randi() % dv.size()]
		if dmi.mesh.surface_get_material(0) == null:
			dmi.material_override = tree_mat
		if dk in ["drock", "rock", "butte"]:
			dmi.material_override = Materials.scenery_rock(1)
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
	var leaf_key := "leaf"
	match force:
		"pine": r = 0.1
		"leaf": r = 0.5
		"atree":   # Herbstbaum: Laubbaum aus Foto-Blattbüscheln in Gelb, Orange und Rot, größer
			r = 0.5
			leaf_key = "aleaf"
		"birch": r = 0.66   # (0.68 lag schon im Felsen-Bereich: erzwungene Birken wurden zu Felsen)
		"rock": r = 0.77
		"bush": r = 0.88
		"sign": r = 0.99
	var s := rng.randf_range(0.85, 1.5)
	var mesh: Mesh = null
	var lod_mesh: Mesh = null
	if r < 0.36:
		var v := _variants("pine", Constants.PINE_VARIANTS)
		var pick := rng.randi() % v.size()
		mesh = v[pick]
		lod_mesh = _variants("pine_lod", Constants.PINE_VARIANTS)[pick]
	elif r < 0.64:
		var v2 := _variants(leaf_key, Constants.LEAF_VARIANTS)
		var pick2 := rng.randi() % v2.size()
		mesh = v2[pick2]
		lod_mesh = _variants(leaf_key + "_lod", Constants.LEAF_VARIANTS)[pick2]
		if leaf_key == "aleaf":
			s *= rng.randf_range(1.35, 1.75)
	elif r < 0.68:
		var v3 := _variants("birch", Constants.BIRCH_VARIANTS)
		var pick3 := rng.randi() % v3.size()
		mesh = v3[pick3]
		lod_mesh = _variants("birch_lod", Constants.BIRCH_VARIANTS)[pick3]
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
		if r >= 0.68 and r < 0.82:
			mi.material_override = Materials.scenery_rock(Settings.biome)
		mi.scale = Vector3.ONE * s
		mi.rotation.y = rng.randf() * TAU
		if lod_mesh != null:   # Bäume: nah die volle Version, weiter weg die grobe
			# Laubbäume wechseln später als Nadelbäume: der Wechsel fiel bei Laub (Herbstfarben) stärker auf
			var lod_dist := Constants.PINE_LOD_DIST if r < 0.36 else Constants.LEAF_LOD_DIST
			mi.visibility_range_end = lod_dist
			mi.visibility_range_end_margin = Constants.LOD_FADE
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			var far := MeshInstance3D.new()
			far.mesh = _static_foliage_mesh(lod_mesh)
			far.visibility_range_begin = lod_dist
			far.visibility_range_begin_margin = Constants.LOD_FADE
			# am fernen Ende des Rings blendet die grobe Version aus, statt beim Umsetzen aufzupoppen
			far.visibility_range_end = Constants.RING_FADE_END
			far.visibility_range_end_margin = Constants.RING_FADE_LEN
			far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mi.add_child(far)
		elif r >= 0.82:   # Busch
			mi.visibility_range_end = Constants.SMALL_VIS_DIST * 1.3
		return mi
	# Wegweiser
	var n := Node3D.new()
	var post := Materials.shared("sign_post", Color(0.55, 0.55, 0.58), 0.6, 0.5)
	n.add_child(Geometry.cylinder(0.06, 0.06, 2.6, post, Vector3(0, 1.3, 0), 8))
	var plate := Materials.shared("sign_plate", Color(0.1, 0.45, 0.75), 0.0, 0.4)
	n.add_child(Geometry.box(Vector3(1.5, 0.9, 0.06), plate, Vector3(0, 2.4, 0)))
	n.add_child(Geometry.box(Vector3(1.3, 0.12, 0.07), Materials.shared("sign_line", Color(0.95, 0.95, 0.95), 0.0, 0.4), Vector3(0, 2.4, 0)))
	n.rotation.y = rng.randf_range(-0.3, 0.3)
	return n
