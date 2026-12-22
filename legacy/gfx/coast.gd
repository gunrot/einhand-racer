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

const KINDS := ["upine", "cypress", "olive", "agave", "villa", "fisher", "lighthouse", "boat", "sailboat", "drywall"]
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
		"drywall":
			return dry_wall(rng, rng.randf_range(14.0, 24.0))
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
	var tint := Color(0.60, 0.54, 0.31)   # trockenes, gelbliches Mittelmeergras statt sattem Rasen
	var edge := road_half + CLIFF_OUT
	var land_w := 420.0 + edge
	var gm := Materials.grass_mat("coast_land", tint, Vector2(land_w / 6.0, l / 6.0))
	gm.set_shader_parameter("dry", Vector3(1.28, 1.05, 0.66))   # viel ausgedörrte, sandige Stellen
	gm.set_shader_parameter("lush", Vector3(0.80, 0.86, 0.62))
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
## Box an einer Fassade: `yaw` dreht die Fassade (0 = Vorderseite +z), `local` ist die Lage auf ihr
## (x quer, y Höhe, z nach außen ab Fassadenebene `face`).
static func _fbox(n: Node3D, size: Vector3, m: Material, face: float, yaw: float, local: Vector3) -> void:
	var b := Geometry.box(size, m, Basis(Vector3.UP, yaw) * Vector3(local.x, local.y, face + local.z))
	b.rotation.y = yaw
	n.add_child(b)


## Fenster mit Steinrahmen, Sims, Glas und Klappläden; `arch` setzt einen Bogenstein oben drauf.
static func _cwindow(n: Node3D, face: float, yaw: float, x: float, y: float, w: float, h: float, lit: bool,
		frame: Material, shutter: Material, arch: bool = false) -> void:
	_fbox(n, Vector3(w + 0.3, h + 0.3, 0.08), frame, face, yaw, Vector3(x, y, 0.02))
	_fbox(n, Vector3(w, h, 0.1), _window(lit), face, yaw, Vector3(x, y, 0.04))
	_fbox(n, Vector3(w + 0.5, 0.12, 0.3), frame, face, yaw, Vector3(x, y - h * 0.5 - 0.16, 0.12))   # Sims
	if arch:
		_fbox(n, Vector3(w + 0.3, 0.35, 0.14), frame, face, yaw, Vector3(x, y + h * 0.5 + 0.22, 0.05))
	for sx in [-1.0, 1.0]:   # Läden, leicht schräg aufgeklappt
		_fbox(n, Vector3(w * 0.5, h, 0.06), shutter, face, yaw, Vector3(x + sx * (w * 0.75 + 0.12), y, 0.1))
		for k in 3:   # Lamellen-Andeutung
			_fbox(n, Vector3(w * 0.42, 0.04, 0.05), frame if k == 1 else shutter, face, yaw, Vector3(x + sx * (w * 0.75 + 0.12), y - h * 0.3 + h * 0.3 * float(k), 0.14))


## Balkon: Platte, schmiedeeisernes Geländer und Fenstertür dahinter.
static func _balcony(n: Node3D, face: float, yaw: float, x: float, y: float, w: float, lit: bool, slab: Material, iron: Material,
		frame: Material) -> void:
	_fbox(n, Vector3(w + 0.4, 2.2, 0.08), frame, face, yaw, Vector3(x, y + 1.15, 0.02))
	_fbox(n, Vector3(w * 0.7, 2.0, 0.1), _window(lit), face, yaw, Vector3(x, y + 1.1, 0.05))
	_fbox(n, Vector3(w + 0.6, 0.16, 1.1), slab, face, yaw, Vector3(x, y - 0.05, 0.55))
	_fbox(n, Vector3(w + 0.6, 0.06, 0.06), iron, face, yaw, Vector3(x, y + 1.0, 1.07))
	var bars := int((w + 0.6) / 0.16)
	for k in bars + 1:
		_fbox(n, Vector3(0.03, 0.95, 0.03), iron, face, yaw, Vector3(x - (w + 0.6) * 0.5 + float(k) * (w + 0.6) / float(bars), y + 0.5, 1.07))
	for sx in [-1.0, 1.0]:
		_fbox(n, Vector3(0.06, 0.95, 1.0), iron, face, yaw, Vector3(x + sx * (w * 0.5 + 0.3), y + 0.5, 0.57))


## Walmdach mit Traufbrett: flach geneigt (mediterran), Ziegel in Terrakotta.
static func _hip_roof(n: Node3D, w: float, d: float, h: float, rise: float, terra: Material, fascia: Material, pos: Vector3 = Vector3.ZERO) -> void:
	n.add_child(Geometry.box(Vector3(w + 1.1, 0.22, d + 1.1), fascia, pos + Vector3(0, h + 0.11, 0)))
	var roof := Geometry.cylinder(0.0, maxf(w, d) * 0.78, rise, terra, pos + Vector3(0, h + 0.22 + rise * 0.5, 0), 4)
	roof.rotation_degrees = Vector3(0, 45, 0)
	roof.scale = Vector3((w + 0.9) / maxf(w, d), 1.0, (d + 0.9) / maxf(w, d))
	n.add_child(roof)


## Bodenfläche knapp über dem Gelände (Häuser stehen auf y = 0, das Gelände liegt 0,34 tiefer).
static func _pad(n: Node3D, size: Vector2, m: Material, center: Vector3) -> void:
	n.add_child(Geometry.plane(size, m, Vector3(center.x, -0.30 + center.y, center.z)))


static func _paving() -> StandardMaterial3D:
	return _m("tstone_cpave", Color("d8ccb4"), 0.95)


static func _gravel() -> StandardMaterial3D:
	return Materials.ground_mat("cgravel", Color(0.74, 0.66, 0.52), Vector2(2.0, 4.0), 0.98)


## Trockenmauer aus Bruchstein (für Felder und Haine), `length` entlang z.
static func dry_wall(rng: RandomNumberGenerator, length: float) -> Node3D:
	var n := Node3D.new()
	var stone := _m("vstone_dry", Color("b9a888"), 0.95)
	var z := -length * 0.5
	while z < length * 0.5:
		var seg := rng.randf_range(1.2, 2.4)
		var hh := rng.randf_range(0.7, 1.0)
		var b := Geometry.box(Vector3(0.7, hh, minf(seg, length * 0.5 - z)), stone, Vector3(rng.randf_range(-0.05, 0.05), hh * 0.5 - 0.3, z + seg * 0.5))
		b.rotation.y = rng.randf_range(-0.03, 0.03)
		n.add_child(b)
		z += seg
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", 0.4)
	n.set_meta("hd", length)
	return n


## Bougainvillea: magentafarbene Blütenpolster an Wand oder Pergola.
static func _bougain(n: Node3D, rng: RandomNumberGenerator, pos: Vector3, spread: Vector3) -> void:
	var pink := _m("cbougain_%d" % (rng.randi() % 2), [Color("c2266f"), Color("d9478a")][rng.randi() % 2], 0.9)
	var leaf := _m("vleaf2_coast", Color("3f6a34"), 0.9)
	for k in 7:
		var off := Vector3(rng.randf_range(-1, 1) * spread.x, rng.randf_range(-1, 1) * spread.y, rng.randf_range(-1, 1) * spread.z)
		n.add_child(Geometry.sphere(rng.randf_range(0.45, 0.8), pink if k % 3 != 2 else leaf, pos + off, 0.7, 8, 5))


## Terrakotta-Topf mit Pflanze.
static func _pot(n: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var terra := _m("cpot", Color("b8653f"), 0.9)
	var leaf := _m("vleaf2_coast", Color("3f6a34"), 0.9)
	n.add_child(Geometry.cylinder(0.32, 0.24, 0.55, terra, pos + Vector3(0, 0.27, 0), 8))
	n.add_child(Geometry.sphere(rng.randf_range(0.4, 0.6), leaf, pos + Vector3(0, 0.85, 0), 0.9, 8, 5))


## Weiße Villa: Hauptbau mit Steinsockel und Walmdach, niedrigerer Seitenflügel mit Dachterrasse, Fenster mit Rahmen
## und Läden auf drei Seiten, Balkon, Haustür mit Steinrahmen, Terrasse mit Pergola und Bougainvillea, Gartenmauer.
static func villa(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(9.0, 11.5)
	var d := rng.randf_range(7.0, 8.5)
	var h := rng.randf_range(6.0, 7.0)
	var white := _m("cvilla_w", Color("f4f0e6"), 0.9)
	var stone := _m("vstone_coast", Color("c9b89a"), 0.95)
	var frame := _m("cvilla_frame", Color("e2d6bf"), 0.9)
	var terra := _m("cterra", Color("b8583a"), 0.8)
	var blue := _m("cshut_%d" % (rng.randi() % 3), [Color("2f6fa8"), Color("3b8f8a"), Color("5a7d3a")][rng.randi() % 3], 0.8)
	var wood := _m("cpergola", Color("8a6a4a"), 0.9)
	var iron := Materials.shared("cvilla_iron", Color(0.12, 0.12, 0.13), 0.4, 0.6)
	var door := _m("vdoor_coast", Color("6b4a2e"), 0.85)
	var lit := Settings.night and rng.randf() < 0.7
	var fz := d * 0.5
	# Baukörper: Sockel, Wand, Gesims
	n.add_child(Geometry.box(Vector3(w + 0.2, 1.2, d + 0.2), stone, Vector3(0, -0.15, 0)))
	n.add_child(Geometry.box(Vector3(w, h + 1.0, d), white, Vector3(0, h * 0.5 - 0.5, 0)))
	n.add_child(Geometry.box(Vector3(w + 0.3, 0.25, d + 0.3), frame, Vector3(0, h - 0.1, 0)))
	_hip_roof(n, w, d, h, rng.randf_range(1.6, 2.2), terra, frame)
	# Kamin
	n.add_child(Geometry.box(Vector3(0.7, 2.0, 0.7), white, Vector3(w * 0.28, h + 1.6, -d * 0.15)))
	n.add_child(Geometry.box(Vector3(0.95, 0.2, 0.95), terra, Vector3(w * 0.28, h + 2.65, -d * 0.15)))
	# Vorderseite: unten Bogenfenster und Tür, oben Fenster und ein Balkon in der Mitte
	var cols := [-w * 0.33, 0.0, w * 0.33]
	for c in 3:
		var x: float = cols[c]
		if c == 1:
			_fbox(n, Vector3(1.6, 2.6, 0.1), frame, fz, 0.0, Vector3(x, 1.2, 0.02))
			_fbox(n, Vector3(1.2, 2.3, 0.12), door, fz, 0.0, Vector3(x, 1.1, 0.05))
			_fbox(n, Vector3(1.8, 0.4, 0.2), frame, fz, 0.0, Vector3(x, 2.6, 0.08))
			_balcony(n, fz, 0.0, x, 3.4, 1.4, lit and rng.randf() < 0.6, frame, iron, frame)
		else:
			_cwindow(n, fz, 0.0, x, 1.5, 1.0, 1.5, lit and rng.randf() < 0.6, frame, blue, true)
			_cwindow(n, fz, 0.0, x, 4.3, 0.9, 1.3, lit and rng.randf() < 0.6, frame, blue)
	# Seiten: je zwei Fenster pro Stockwerk
	for sx in [-1.0, 1.0]:
		var yaw: float = sx * PI * 0.5
		for c in 2:
			var x := (float(c) - 0.5) * d * 0.45
			_cwindow(n, w * 0.5, yaw, x, 1.5, 0.9, 1.3, lit and rng.randf() < 0.5, frame, blue)
			_cwindow(n, w * 0.5, yaw, x, 4.3, 0.9, 1.3, lit and rng.randf() < 0.5, frame, blue)
	# Seitenflügel mit Dachterrasse
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var ww := w * 0.45
	var wh := h * 0.55
	var wx := side * (w * 0.5 + ww * 0.5 - 0.1)
	n.add_child(Geometry.box(Vector3(ww, wh + 1.0, d * 0.75), white, Vector3(wx, wh * 0.5 - 0.5, -d * 0.12)))
	n.add_child(Geometry.box(Vector3(ww + 0.2, 0.2, d * 0.75 + 0.2), frame, Vector3(wx, wh + 0.05, -d * 0.12)))
	for k in 2:
		_cwindow(n, d * 0.75 * 0.5 - d * 0.12, 0.0, wx + (float(k) - 0.5) * ww * 0.5, 1.5, 0.8, 1.2, lit and rng.randf() < 0.5, frame, blue)
	var rail_y := wh + 0.6
	n.add_child(Geometry.box(Vector3(ww, 0.08, 0.08), frame, Vector3(wx, rail_y + 0.45, -d * 0.12 + d * 0.375)))
	for k in 7:
		n.add_child(Geometry.box(Vector3(0.12, 0.9, 0.12), frame, Vector3(wx - ww * 0.45 + ww * 0.15 * float(k), rail_y, -d * 0.12 + d * 0.375)))
	_pot(n, rng, Vector3(wx - ww * 0.3, wh + 0.15, 0.0))
	_pot(n, rng, Vector3(wx + ww * 0.3, wh + 0.15, -d * 0.3))
	# Terrasse mit Pergola und Bougainvillea
	n.add_child(Geometry.box(Vector3(w * 0.85, 0.3, 3.2), stone, Vector3(0, 0.0, fz + 1.6)))
	for px in [-w * 0.38, w * 0.38]:
		n.add_child(Geometry.box(Vector3(0.22, 2.8, 0.22), wood, Vector3(px, 1.4, fz + 3.0)))
	n.add_child(Geometry.box(Vector3(w * 0.85, 0.18, 0.2), wood, Vector3(0, 2.85, fz + 3.0)))
	for k in 7:
		n.add_child(Geometry.box(Vector3(0.12, 0.12, 3.2), wood, Vector3(-w * 0.38 + w * 0.76 * float(k) / 6.0, 2.95, fz + 1.6)))
	_bougain(n, rng, Vector3(-w * 0.3 * side, 2.9, fz + 2.0), Vector3(1.4, 0.3, 1.0))
	_bougain(n, rng, Vector3(w * 0.38 * side, 1.4, fz + 3.0), Vector3(0.3, 1.2, 0.3))
	_pot(n, rng, Vector3(-w * 0.15, 0.15, fz + 2.6))
	_pot(n, rng, Vector3(w * 0.15, 0.15, fz + 2.6))
	# Gartenmauer mit Pforte
	var gz := fz + 5.0
	for sx in [-1.0, 1.0]:
		n.add_child(Geometry.box(Vector3(w * 0.42, 1.0, 0.35), white, Vector3(sx * w * 0.29, 0.5, gz)))
		n.add_child(Geometry.box(Vector3(w * 0.42 + 0.1, 0.12, 0.45), frame, Vector3(sx * w * 0.29, 1.06, gz)))
		n.add_child(Geometry.box(Vector3(0.45, 1.5, 0.45), white, Vector3(sx * w * 0.08, 0.75, gz)))
	# Grundstück: gepflasterter Hof um Haus und Terrasse, Kiesweg von der Pforte Richtung Straße
	var z0 := -d * 0.5 - 1.5
	var z1 := gz
	_pad(n, Vector2(w + ww + 3.0, z1 - z0), _paving(), Vector3(side * ww * 0.5, 0.0, (z0 + z1) * 0.5))
	_pad(n, Vector2(2.6, 9.0), _gravel(), Vector3(0.0, 0.0, z1 + 4.5))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5 + 5.3)
	n.set_meta("hd", w + ww)
	return n


## Fischerhaus: schmales, buntes Haus über mehrere Stockwerke mit Steinsockel, Fenstern mit Rahmen und Läden auf
## Vorder- und Seitenwand, kleinem Balkon, Tür, Ziegel- oder Flachdach mit Brüstung; manchmal Außentreppe.
static func fisher_house(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(4.5, 6.5)
	var d := rng.randf_range(6.0, 8.0)
	var floors := rng.randi_range(2, 4)
	var h := 0.8 + float(floors) * 2.8
	var ci := rng.randi() % HOUSE_COLORS.size()
	var wall := _m("cfish_%d" % ci, HOUSE_COLORS[ci], 0.9)
	var frame := _m("cfish_frame", Color("ece6da"), 0.9)
	var stone := _m("vstone_coast", Color("c9b89a"), 0.95)
	var shut_cols := [Color("3a6b43"), Color("2f5f8a"), Color("8a3b2e"), Color("3b8f8a")]
	var si := rng.randi() % shut_cols.size()
	var shutter := _m("cfish_shut_%d" % si, shut_cols[si], 0.8)
	var terra := _m("cterra", Color("b8583a"), 0.8)
	var iron := Materials.shared("cvilla_iron", Color(0.12, 0.12, 0.13), 0.4, 0.6)
	var door := _m("vdoor_coast2_%d" % si, shut_cols[si].darkened(0.2), 0.85)
	var lit := Settings.night and rng.randf() < 0.7
	var fz := d * 0.5
	n.add_child(Geometry.box(Vector3(w + 0.15, 1.3, d + 0.15), stone, Vector3(0, -0.1, 0)))
	n.add_child(Geometry.box(Vector3(w, h + 1.0, d), wall, Vector3(0, h * 0.5 - 0.5, 0)))
	# Gesims zwischen den Stockwerken
	for f in range(1, floors):
		n.add_child(Geometry.box(Vector3(w + 0.12, 0.12, d + 0.12), frame, Vector3(0, 0.6 + float(f) * 2.8, 0)))
	if rng.randf() < 0.55:
		_hip_roof(n, w, d, h, rng.randf_range(1.2, 1.7), terra, frame)
	else:   # Flachdach mit Brüstung und Dachaufbau
		n.add_child(Geometry.box(Vector3(w + 0.2, 0.25, d + 0.2), frame, Vector3(0, h + 0.1, 0)))
		for sz in [-1.0, 1.0]:
			n.add_child(Geometry.box(Vector3(w + 0.2, 0.7, 0.18), wall, Vector3(0, h + 0.55, sz * (d * 0.5 + 0.01))))
		for sx in [-1.0, 1.0]:
			n.add_child(Geometry.box(Vector3(0.18, 0.7, d + 0.2), wall, Vector3(sx * (w * 0.5 + 0.01), h + 0.55, 0)))
		n.add_child(Geometry.box(Vector3(w * 0.4, 1.4, d * 0.35), wall, Vector3(-w * 0.2, h + 0.9, -d * 0.2)))
	# Erdgeschoss: Tür und ein Fenster
	var dx := -w * 0.22 if rng.randf() < 0.5 else w * 0.22
	_fbox(n, Vector3(1.4, 2.5, 0.1), frame, fz, 0.0, Vector3(dx, 1.15, 0.02))
	_fbox(n, Vector3(1.0, 2.2, 0.12), door, fz, 0.0, Vector3(dx, 1.05, 0.05))
	_cwindow(n, fz, 0.0, -dx, 1.6, 0.8, 1.1, lit and rng.randf() < 0.5, frame, shutter)
	var balcony_floor := rng.randi_range(1, floors - 1)
	for f in range(1, floors):
		var y := 1.6 + float(f) * 2.8
		if f == balcony_floor:
			_balcony(n, fz, 0.0, 0.0, y - 1.0, 1.1, lit and rng.randf() < 0.5, frame, iron, frame)
		else:
			for x in [-w * 0.22, w * 0.22]:
				_cwindow(n, fz, 0.0, x, y, 0.75, 1.1, lit and rng.randf() < 0.5, frame, shutter)
	for sx in [-1.0, 1.0]:   # Seitenfenster
		for f in floors:
			if rng.randf() < 0.65:
				_cwindow(n, w * 0.5, sx * PI * 0.5, rng.randf_range(-d * 0.2, d * 0.2), 1.6 + float(f) * 2.8, 0.7, 1.0, lit and rng.randf() < 0.4, frame, shutter)
	# Blumen am Balkon oder Topf an der Tür
	if rng.randf() < 0.6:
		_bougain(n, rng, Vector3(dx + 0.9 * signf(-dx), 2.2, fz + 0.4), Vector3(0.3, 0.9, 0.2))
	_pot(n, rng, Vector3(dx + 0.9, 0.15, fz + 0.5))
	# Pflaster ums Haus und als Gasse davor (benachbarte Häuser schließen aneinander an)
	_pad(n, Vector2(w + 0.4, d + 5.5), _paving(), Vector3(0.0, 0.0, 2.25))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5 + 1.2)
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
