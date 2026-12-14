extends RefCounted
## Küste: Straße an der Steilküste, rechts fällt die Klippe zum Meer ab, links mediterranes Land mit Pinien, Zypressen,
## Olivenbäumen und Agaven, weißen Villen und bunten Fischerdörfern; draußen Leuchttürme, Boote und Felsen im Wasser.
## Das Meer liegt auf fester Höhe SEA_ABS (Streckenhöhe), world.gd hält es beim Fahren auf dieser Höhe.

const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Settings := preload("res://gfx/settings.gd")
const Shaders := preload("res://gfx/shaders.gd")
const Biomes := preload("res://gfx/biomes.gd")

const KINDS := ["upine", "cypress", "olive", "agave", "villa", "fisher", "lighthouse", "boat", "sailboat"]
const SEA_ABS := -14.0           # Meeresspiegel (absolute Streckenhöhe): tiefer als jede Küstenstrecke
const CLIFF_OUT := 9.5           # so weit hinter dem Fahrbahnrand beginnt die Klippe (Meerseite, +x)
const CLIFF_W := 80.0            # Breite der Klippe ...
const CLIFF_DROP := 80.0         # ... und ihr Abfall (45 Grad): reicht auch von hoch gelegener Straße bis unter das Meer
const HOUSE_COLORS := [Color("f4efe4"), Color("f2d38a"), Color("e9a27d"), Color("d9746a"), Color("9fc7d9"), Color("f0c4a0"), Color("c8d7a5")]

static var _cache := {}


static func item(rng: RandomNumberGenerator, kind: String) -> Node3D:
	match kind:
		"upine":
			return umbrella_pine(rng)
		"cypress":
			return cypress(rng)
		"olive":
			return olive(rng)
		"agave":
			return agave(rng)
		"villa":
			return villa(rng)
		"fisher":
			return fisher_house(rng)
		"lighthouse":
			return lighthouse()
		"boat":
			return boat(rng, false)
		"sailboat":
			return boat(rng, true)
	return umbrella_pine(rng)


static func _m(key: String, c: Color, rough: float = 0.85) -> StandardMaterial3D:
	if Settings.rain:
		c = Color(c.r * 0.82, c.g * 0.82, c.b * 0.86)
	return Materials.detailed(key + ("r" if Settings.rain else ""), c, 0.0, rough * (0.65 if Settings.rain else 1.0))


static func _window(lit: bool) -> StandardMaterial3D:
	var key := "cwin_lit" if lit else "cwin"
	if not _cache.has(key):
		var m := Materials.mat(Color(0.10, 0.13, 0.18), 0.0, 0.25)
		if lit:
			m.albedo_color = Color(0.98, 0.80, 0.48)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.76, 0.42)
			m.emission_energy_multiplier = 2.3
		_cache[key] = m
	return _cache[key]


# ---------------------------------------------------------------- Boden, Klippe, Meer
## Bodenstück: links weites Land, rechts ein schmaler Streifen bis zur Klippenkante, dann die Felswand nach unten.
static func ground_piece(seg_len: float, road_half: float) -> Node3D:
	var n := Node3D.new()
	var l := seg_len + 0.6
	var tint: Color = Biomes.style(Settings.biome)["ground"]
	var edge := road_half + CLIFF_OUT
	var land_w := 420.0 + edge
	var gm := Materials.grass_mat("coast_land", tint, Vector2(land_w / 6.0, l / 6.0))
	n.add_child(Geometry.plane(Vector2(land_w, l), gm, Vector3(edge - land_w * 0.5, -0.34, 0)))
	var slope := sqrt(CLIFF_W * CLIFF_W + CLIFF_DROP * CLIFF_DROP)
	var cliff := Geometry.plane(Vector2(slope, l), cliff_mat(), Vector3(edge + CLIFF_W * 0.5, -0.34 - CLIFF_DROP * 0.5, 0))
	cliff.rotation.z = -atan(CLIFF_DROP / CLIFF_W)
	n.add_child(cliff)
	return n


static func cliff_mat() -> StandardMaterial3D:
	var key := "coast_cliff" + ("r" if Settings.rain else "")
	if not _cache.has(key):
		var m := Materials._rock_mat("coast_cliff", Color(0.80, 0.70, 0.58), 4.0).duplicate() as StandardMaterial3D
		m.albedo_color = Color(0.62, 0.54, 0.45)
		m.uv1_triplanar = false
		m.uv1_scale = Vector3(16.0, 1.5, 1.0)
		m.normal_scale = 0.9
		if Settings.rain:
			m.albedo_color = m.albedo_color * 0.75
			m.roughness = 0.5
		_cache[key] = m
	return _cache[key]


## Straßenrand: zur Meerseite eine niedrige weiße Mauer, zur Landseite weiße Leitpfosten.
static func roadside(n: Node3D, road_half: float, seg_len: float) -> void:
	var l := seg_len + 0.6
	var wall := _m("cwall", Color("e9e2d2"), 0.95)
	var cap := _m("cwall_cap", Color("cfc6b2"), 0.9)
	n.add_child(Geometry.box(Vector3(0.5, 0.75, l), wall, Vector3(road_half + 2.2, 0.3, 0)))
	n.add_child(Geometry.box(Vector3(0.62, 0.1, l), cap, Vector3(road_half + 2.2, 0.72, 0)))
	var delin := Materials.shared("delineator", Color(0.95, 0.95, 0.92), 0.0, 0.6)
	var dband := Materials.shared("delineator_band", Color(0.08, 0.08, 0.09), 0.0, 0.6)
	n.add_child(Geometry.box(Vector3(0.12, 1.0, 0.12), delin, Vector3(-road_half - 2.0, 0.5, 2.0)))
	n.add_child(Geometry.box(Vector3(0.13, 0.18, 0.13), dband, Vector3(-road_half - 2.0, 0.75, 2.0)))


## Meer: eine große Wasserfläche (Shader des Alpensees mit Meeresfarben).
static func sea() -> MeshInstance3D:
	if not _cache.has("sea_mat"):
		var base := Materials._lake_mat()
		var m := base.duplicate() as ShaderMaterial
		m.set_shader_parameter("deep", Color("0b3f66"))
		m.set_shader_parameter("shallows", Color("2aa3b3"))
		m.set_shader_parameter("haze_k", 0.0009)
		m.set_shader_parameter("tile", 14.0)
		_cache["sea_mat"] = m
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000.0, 3000.0)
	pm.subdivide_width = 0
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _cache["sea_mat"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func sea_mat() -> ShaderMaterial:
	return _cache.get("sea_mat")


# ---------------------------------------------------------------- Pflanzen
## Schirmpinie: hoher, leicht geneigter Stamm, flache breite Krone aus mehreren Polstern.
static func umbrella_pine(rng: RandomNumberGenerator) -> Node3D:
	var v := rng.randi() % 4
	var key := "upine_%d" % v
	if not _cache.has(key):
		var r := RandomNumberGenerator.new()
		r.seed = 900 + v
		var tmp := Node3D.new()
		var bark := Materials.shared("cbark", Color("5b4636"), 0.0, 0.95)
		var green := Materials.shared("cpine_green", Color("3d5a2a"), 0.0, 0.95)
		var green2 := Materials.shared("cpine_green2", Color("4a6a31"), 0.0, 0.95)
		var lean := r.randf_range(-0.12, 0.12)
		var h := r.randf_range(8.5, 11.0)
		var t := Geometry.cylinder(0.18, 0.32, h, bark, Vector3(lean * h * 0.5, h * 0.5, 0), 7)
		t.rotation.z = -lean
		tmp.add_child(t)
		var top := Vector3(lean * h, h, 0)
		for k in 5:
			var off := Vector3(r.randf_range(-2.2, 2.2), r.randf_range(-0.3, 0.5), r.randf_range(-2.2, 2.2))
			tmp.add_child(Geometry.sphere(r.randf_range(2.2, 3.0), green if k % 2 == 0 else green2, top + off, 0.32, 10, 5))
		var parts: Array = []
		for c in tmp.get_children():
			var mi := c as MeshInstance3D
			parts.append([mi.mesh, mi.transform, mi.material_override])
		_cache[key] = Geometry._merge_meshes(parts)
		tmp.free()
	var out := MeshInstance3D.new()
	out.mesh = _cache[key]
	out.rotation.y = rng.randf() * TAU
	out.scale = Vector3.ONE * rng.randf_range(0.85, 1.2)
	var n := Node3D.new()
	n.add_child(out)
	return n


## Zypresse: schlanke, hohe dunkle Säule.
static func cypress(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var green := Materials.shared("ccypress", Color("26401f"), 0.0, 0.95)
	var h := rng.randf_range(7.0, 11.0)
	n.add_child(Geometry.sphere(1.0, green, Vector3(0, h * 0.5 + 0.3, 0), h * 0.5, 8, 8))
	n.add_child(Geometry.cylinder(0.12, 0.15, 1.0, Materials.shared("cbark", Color("5b4636"), 0.0, 0.95), Vector3(0, 0.5, 0), 6))
	Geometry.merge_static_children(n, true)
	return n


## Olivenbaum: knorriger kurzer Stamm, silbergrüne lockere Krone.
static func olive(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var bark := Materials.shared("cobark", Color("6a5a4a"), 0.0, 0.95)
	var leaf := Materials.shared("coleaf", Color("7f8f64"), 0.0, 0.95)
	var t := Geometry.cylinder(0.18, 0.3, 2.2, bark, Vector3(0, 1.1, 0), 6)
	t.rotation.z = rng.randf_range(-0.25, 0.25)
	n.add_child(t)
	for k in 4:
		n.add_child(Geometry.sphere(rng.randf_range(1.0, 1.5), leaf, Vector3(rng.randf_range(-1.2, 1.2), 2.6 + rng.randf_range(-0.2, 0.6), rng.randf_range(-1.2, 1.2)), 0.7, 8, 5))
	Geometry.merge_static_children(n, true)
	return n


static func agave(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var g := Materials.shared("cagave", Color("6f8f7a"), 0.0, 0.8)
	for k in 9:
		var leaf := Geometry.box(Vector3(0.22, 1.4, 0.06), g, Vector3(0, 0.65, 0))
		leaf.rotation = Vector3(0.55, TAU * float(k) / 9.0, 0)
		leaf.position = Vector3(sin(TAU * float(k) / 9.0) * 0.35, 0.65, cos(TAU * float(k) / 9.0) * 0.35)
		n.add_child(leaf)
	Geometry.merge_static_children(n)
	n.scale = Vector3.ONE * rng.randf_range(0.9, 1.4)
	return n


# ---------------------------------------------------------------- Häuser
## Weiße Villa: Kubus, flaches Walmdach aus Terrakotta, blaue Läden, Bogenfenster, Terrasse mit Pergola.
static func villa(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(9.0, 12.0)
	var d := rng.randf_range(7.0, 9.0)
	var h := rng.randf_range(5.5, 7.0)
	var white := _m("cvilla_w", Color("f4f0e6"), 0.9)
	var terra := _m("cterra", Color("b8583a"), 0.8)
	var blue := _m("cshut_%d" % (rng.randi() % 2), [Color("2f6fa8"), Color("3b8f8a")][rng.randi() % 2], 0.8)
	var wood := _m("cpergola", Color("8a6a4a"), 0.9)
	n.add_child(Geometry.box(Vector3(w, h + 1.5, d), white, Vector3(0, h * 0.5 - 0.75, 0)))
	var roof := Geometry.cylinder(0.0, maxf(w, d) * 0.72, 2.2, terra, Vector3(0, h + 1.1, 0), 4)
	roof.rotation_degrees = Vector3(0, 45, 0)
	roof.scale = Vector3(w / maxf(w, d), 1.0, d / maxf(w, d))
	n.add_child(roof)
	var fz := d * 0.5 + 0.03
	var lit := Settings.night and rng.randf() < 0.7
	for row in 2:
		for c in 3:
			var wx := -w * 0.32 + w * 0.32 * float(c)
			var wy := 1.6 + row * 2.8
			n.add_child(Geometry.box(Vector3(1.0, 1.4, 0.1), _window(lit and rng.randf() < 0.6), Vector3(wx, wy, fz)))
			for sx in [-1.0, 1.0]:
				n.add_child(Geometry.box(Vector3(0.45, 1.45, 0.08), blue, Vector3(wx + sx * 0.75, wy, fz + 0.04)))
	# Terrasse mit Pergola vor dem Haus
	n.add_child(Geometry.box(Vector3(w * 0.8, 0.3, 3.0), white, Vector3(0, 0.0, fz + 1.5)))
	for px in [-w * 0.38, 0.0, w * 0.38]:
		n.add_child(Geometry.box(Vector3(0.18, 2.6, 0.18), wood, Vector3(px, 1.3, fz + 2.8)))
	for k in 6:
		n.add_child(Geometry.box(Vector3(w * 0.8, 0.1, 0.12), wood, Vector3(0, 2.65, fz + 0.4 + 0.45 * float(k))))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5 + 3.0)
	n.set_meta("hd", w)
	return n


## Fischerhaus: schmaler bunter Turm mit flachem Dach oder Ziegeldach, kleine Fenster mit grünen Läden.
static func fisher_house(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(4.5, 6.5)
	var d := rng.randf_range(6.0, 8.0)
	var h := rng.randf_range(7.0, 12.0)
	var ci := rng.randi() % HOUSE_COLORS.size()
	var wall := _m("cfish_%d" % ci, HOUSE_COLORS[ci], 0.9)
	var green := _m("cfish_shut", Color("3a6b43"), 0.8)
	var terra := _m("cterra", Color("b8583a"), 0.8)
	n.add_child(Geometry.box(Vector3(w, h + 1.5, d), wall, Vector3(0, h * 0.5 - 0.75, 0)))
	if rng.randf() < 0.5:
		var roof := Geometry.cylinder(0.0, maxf(w, d) * 0.72, 1.6, terra, Vector3(0, h + 0.8, 0), 4)
		roof.rotation_degrees = Vector3(0, 45, 0)
		roof.scale = Vector3(w / maxf(w, d), 1.0, d / maxf(w, d))
		n.add_child(roof)
	else:
		n.add_child(Geometry.box(Vector3(w + 0.2, 0.3, d + 0.2), _m("cfish_top", Color("d8cfbf"), 0.9), Vector3(0, h + 0.15, 0)))
	var fz := d * 0.5 + 0.03
	var lit := Settings.night and rng.randf() < 0.7
	var floors := int(h / 2.8)
	for f in floors:
		var wx := rng.randf_range(-w * 0.2, w * 0.2)
		var wy := 1.5 + float(f) * 2.8
		n.add_child(Geometry.box(Vector3(0.8, 1.1, 0.1), _window(lit and rng.randf() < 0.5), Vector3(wx, wy, fz)))
		for sx in [-1.0, 1.0]:
			n.add_child(Geometry.box(Vector3(0.38, 1.15, 0.08), green, Vector3(wx + sx * 0.6, wy, fz + 0.04)))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5)
	n.set_meta("hd", w)
	return n


## Leuchtturm: weiß-rot geringelter Turm mit Galerie und Laterne (nachts hell), kleines Wärterhaus.
static func lighthouse() -> Node3D:
	var n := Node3D.new()
	var white := _m("clh_w", Color("f3f1ec"), 0.8)
	var red := _m("clh_r", Color("b52f2a"), 0.8)
	var dark := _m("clh_d", Color("2a2b2e"), 0.6)
	for i in 6:
		var r0 := 2.2 - float(i) * 0.18
		n.add_child(Geometry.cylinder(r0 - 0.18, r0, 3.0, white if i % 2 == 0 else red, Vector3(0, 1.5 + 3.0 * i, 0), 14))
	n.add_child(Geometry.cylinder(1.6, 1.6, 0.25, dark, Vector3(0, 18.1, 0), 14))
	var lamp := Materials.mat(Color(1.0, 0.95, 0.75), 0.0, 0.2)
	if Settings.night or Settings.rain:
		lamp.emission_enabled = true
		lamp.emission = Color(1.0, 0.92, 0.65)
		lamp.emission_energy_multiplier = 8.0
	n.add_child(Geometry.cylinder(0.9, 0.9, 1.6, lamp, Vector3(0, 19.0, 0), 12))
	n.add_child(Geometry.cylinder(0.0, 1.2, 1.2, red, Vector3(0, 20.4, 0), 12))
	n.add_child(Geometry.box(Vector3(5.0, 3.0, 4.0), white, Vector3(3.5, 1.5, 0)))
	n.add_child(Geometry.box(Vector3(5.4, 0.3, 4.4), red, Vector3(3.5, 3.1, 0)))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", 3.0)
	return n


## Boot: Rumpf mit spitzem Bug und Kajüte; Segelboot mit Mast und weißem Dreieckssegel.
static func boat(rng: RandomNumberGenerator, sail: bool) -> Node3D:
	var n := Node3D.new()
	var hull := _m("chull_%d" % (rng.randi() % 3), [Color("f2f2ee"), Color("2f5f8f"), Color("b5352c")][rng.randi() % 3], 0.6)
	var l := rng.randf_range(6.0, 9.0) if sail else rng.randf_range(4.0, 6.5)
	n.add_child(Geometry.box(Vector3(1.8, 0.9, l * 0.75), hull, Vector3(0, 0.25, -l * 0.12)))
	var bow := Geometry.box(Vector3(1.27, 0.9, 1.27), hull, Vector3(0, 0.25, l * 0.25))
	bow.rotation_degrees = Vector3(0, 45, 0)
	n.add_child(bow)
	n.add_child(Geometry.box(Vector3(1.4, 0.7, l * 0.3), _m("ccabin", Color("e9e4d8"), 0.7), Vector3(0, 0.95, -l * 0.15)))
	if sail:
		n.add_child(Geometry.cylinder(0.06, 0.06, l * 1.1, _m("cmast", Color("cfcfcf"), 0.5), Vector3(0, l * 0.55 + 0.7, 0), 5))
		var pm := PrismMesh.new()
		pm.left_to_right = 0.0
		pm.size = Vector3(l * 0.55, l * 0.95, 0.04)
		var s := MeshInstance3D.new()
		s.mesh = pm
		s.material_override = _m("csail", Color("fbfaf5"), 0.7)
		s.position = Vector3(0, l * 0.55 + 0.9, -l * 0.28)
		s.rotation_degrees = Vector3(0, 90, 0)
		n.add_child(s)
	Geometry.merge_static_children(n, true)
	n.rotation.y = rng.randf() * TAU
	var root := Node3D.new()
	root.add_child(n)
	return root
