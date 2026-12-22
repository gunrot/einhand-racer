extends RefCounted
## Kleinstadt (europäische Altstadt): schmale bunte Giebelhäuser in geschlossener Zeile mit Läden und Markisen,
## Gehweg mit Kopfsteinpflaster, Laternen, Wimpelketten über der Straße, Marktplatz mit Rathaus, Brunnen,
## Marktständen und Café-Schirmen, dazu Stadttore über der Fahrbahn.
## Häuser: Giebelseite zeigt nach +z (zur Straße); world.gd dreht sie. Pro Haus wenige Meshes (verschmolzen).

const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Settings := preload("res://gfx/settings.gd")

const KINDS := ["thouse", "rathaus", "fountain", "stall", "cafe", "lantern", "bunting", "plaza", "planter", "tchurch"]
const FACADES := [Color("e8c27a"), Color("e59a7c"), Color("a9cfb8"), Color("9cc0dd"), Color("f1e6cf"), Color("e7b2b8"),
	Color("d9d36e"), Color("c9a6d4"), Color("f0d9a8"), Color("b7c9a0")]
const AWNINGS := [[Color("b5352c"), Color("f3efe6")], [Color("2f6b4f"), Color("f3efe6")], [Color("2b4f86"), Color("f3efe6")],
	[Color("d9a12a"), Color("f3efe6")], [Color("6b2f5a"), Color("efe3cf")]]

static var _cache := {}


static func item(rng: RandomNumberGenerator, kind: String) -> Node3D:
	match kind:
		"thouse":
			return townhouse(rng)
		"rathaus":
			return rathaus()
		"tchurch":
			return church()
		"fountain":
			return fountain()
		"stall":
			return stall(rng)
		"cafe":
			return cafe(rng)
		"lantern":
			return lantern()
		"bunting":
			return bunting(rng)
		"plaza":
			return plaza()
		"planter":
			return planter(rng)
	return townhouse(rng)


static func _m(key: String, c: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	if Settings.rain:
		c = Color(c.r * 0.82, c.g * 0.82, c.b * 0.86)
	return Materials.detailed(key + ("r" if Settings.rain else ""), c, metal, rough * (0.65 if Settings.rain else 1.0))


static func _window(lit: bool) -> StandardMaterial3D:
	var key := "twin_lit" if lit else "twin"
	if not _cache.has(key):
		var m := Materials.mat(Color(0.12, 0.15, 0.20), 0.0, 0.2)
		if lit:
			m.albedo_color = Color(0.98, 0.78, 0.46)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.74, 0.40)
			m.emission_energy_multiplier = 2.4
		_cache[key] = m
	return _cache[key]


## Kopfsteinpflaster: runde Steine in versetzten Reihen mit dunklen Fugen (geteilte Textur).
static func cobble_texture() -> ImageTexture:
	if _cache.has("cobble_tex"):
		return _cache["cobble_tex"]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var mortar := Color(0.30, 0.29, 0.27)
	img.fill(mortar)
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var rows := 8
	var cell := float(n) / float(rows)
	for row in rows:
		for col in rows + 1:
			var cx := (float(col) + (0.5 if row % 2 == 1 else 0.0)) * cell
			var cy := (float(row) + 0.5) * cell
			var shade := r.randf_range(0.62, 0.86)
			var tint := Color(shade, shade * 0.97, shade * 0.92)
			var rad := cell * 0.46
			for y in range(int(cy - rad) - 1, int(cy + rad) + 2):
				for x in range(int(cx - rad) - 1, int(cx + rad) + 2):
					var d := Vector2((float(x) - cx) / rad, (float(y) - cy) / (rad * 0.92)).length()
					if d < 1.0:
						var hl := 1.0 + 0.12 * (1.0 - d) - 0.10 * smoothstep(0.7, 1.0, d)
						img.set_pixel(posmod(x, n), posmod(y, n), Color(tint.r * hl, tint.g * hl, tint.b * hl))
	img.generate_mipmaps()
	_cache["cobble_tex"] = ImageTexture.create_from_image(img)
	return _cache["cobble_tex"]


## Pflastermaterial; `tile`: Meter je Texturkachel.
static func cobble_mat(key: String, tint: Color, size: Vector2, tile: float = 2.4) -> StandardMaterial3D:
	var k := "cobble_%s_%s_%s" % [key, size, Settings.rain]
	if _cache.has(k):
		return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = cobble_texture()
	m.albedo_color = tint * (0.72 if Settings.rain else 1.0)
	m.roughness = 0.35 if Settings.rain else 0.9
	m.uv1_scale = Vector3(size.x / tile, size.y / tile, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[k] = m
	return m


## Straßenrand der Altstadt: Bordstein und breiter gepflasterter Gehweg (statt Zaun).
static func roadside(n: Node3D, road_half: float, seg_len: float) -> void:
	var l := seg_len + 0.6
	var kerb := _m("tkerb", Color(0.70, 0.68, 0.64), 0.9)
	var walk := cobble_mat("walk", Color(1.05, 1.0, 0.94), Vector2(9.0, l))
	for sx in [-1.0, 1.0]:
		n.add_child(Geometry.box(Vector3(0.3, 0.2, l), kerb, Vector3(sx * (road_half + 1.65), 0.1, 0.0)))
		n.add_child(Geometry.plane(Vector2(9.0, l), walk, Vector3(sx * (road_half + 1.8 + 4.5), 0.2, 0.0)))


## Schmales Giebelhaus: Treppen-, Spitz- oder Schweifgiebel zur Straße, Fensterraster, Laden mit Markise im Erdgeschoss.
static func townhouse(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(5.5, 8.0)        # Breite entlang der Straße (lokal x)
	var d := rng.randf_range(10.0, 13.0)      # Tiefe (lokal z, Giebel zeigt nach +z)
	var floors := rng.randi_range(3, 4)
	var fh := 3.0
	var h := fh * float(floors) + 0.6
	var ci := rng.randi() % FACADES.size()
	var facade := _m("tfac_%d" % ci, FACADES[ci], 0.9)
	var trim := _m("ttrim", Color("f6f2ea"), 0.8)
	var roof := _m("troof_%d" % (rng.randi() % 3), [Color("8a3a28"), Color("6d3326"), Color("4a4a50")][rng.randi() % 3], 0.75)
	var dark := _m("tdark", Color("2d2a28"), 0.8)
	n.add_child(Geometry.box(Vector3(w, h + 1.0, d), facade, Vector3(0, h * 0.5 - 0.5, 0)))
	var fz := d * 0.5 + 0.03
	# Gesims zwischen Erdgeschoss und oberen Stockwerken, Dachkante
	n.add_child(Geometry.box(Vector3(w + 0.1, 0.22, 0.25), trim, Vector3(0, fh + 0.4, fz + 0.08)))
	n.add_child(Geometry.box(Vector3(w + 0.15, 0.25, 0.3), trim, Vector3(0, h, fz + 0.1)))
	var lit_house := Settings.night and rng.randf() < 0.75
	var cols := 2 if w < 6.5 else 3
	for f in range(1, floors):
		for c in cols:
			var wx := -w * 0.5 + w * (float(c) + 0.5) / float(cols)
			var wy := fh * float(f) + 1.9
			n.add_child(Geometry.box(Vector3(1.1, 1.6, 0.1), trim, Vector3(wx, wy, fz)))
			n.add_child(Geometry.box(Vector3(0.86, 1.36, 0.12), _window(lit_house and rng.randf() < 0.5), Vector3(wx, wy, fz + 0.01)))
			n.add_child(Geometry.box(Vector3(1.2, 0.12, 0.2), trim, Vector3(wx, wy - 0.85, fz + 0.06)))
	# Erdgeschoss: Laden mit großem Schaufenster, Tür und gestreifter Markise
	var shop_lit := Settings.night and rng.randf() < 0.6
	n.add_child(Geometry.box(Vector3(w * 0.58, 2.1, 0.12), _window(shop_lit), Vector3(-w * 0.14, 1.35, fz + 0.01)))
	n.add_child(Geometry.box(Vector3(1.0, 2.3, 0.12), dark, Vector3(w * 0.33, 1.15, fz + 0.01)))
	if rng.randf() < 0.75:
		var aw: Array = AWNINGS[rng.randi() % AWNINGS.size()]
		var stripes := int(w / 0.6)
		for i in stripes:
			var col: Color = aw[i % 2]
			var sm := _m("tawn_%s" % col.to_html(false), col, 0.85)
			var s := Geometry.box(Vector3(w / float(stripes), 0.06, 1.6), sm, Vector3(-w * 0.5 + w * (float(i) + 0.5) / float(stripes), 2.85, fz + 0.72))
			s.rotation_degrees = Vector3(-18, 0, 0)
			n.add_child(s)
		n.add_child(Geometry.box(Vector3(w, 0.25, 0.04), _m("tawn_%s" % (aw[0] as Color).to_html(false), aw[0], 0.85), Vector3(0, 2.5, fz + 1.5)))
	# Giebel zur Straße
	var style := rng.randi() % 3
	var gh := w * 0.75
	if style == 0:   # Treppengiebel
		var steps := 4
		for i2 in steps:
			var sw := w * (1.0 - float(i2) / float(steps))
			n.add_child(Geometry.box(Vector3(sw, gh / float(steps), 0.5), facade, Vector3(0, h + gh / float(steps) * (float(i2) + 0.5), fz - 0.25)))
			n.add_child(Geometry.box(Vector3(sw + 0.1, 0.12, 0.6), trim, Vector3(0, h + gh / float(steps) * float(i2 + 1), fz - 0.25)))
	else:   # Spitzgiebel (1: schlicht, 2: mit Zierband)
		var pm := PrismMesh.new()
		pm.size = Vector3(w, gh, 0.5)
		var g := MeshInstance3D.new()
		g.mesh = pm
		g.material_override = facade
		g.position = Vector3(0, h + gh * 0.5, fz - 0.25)
		n.add_child(g)
		if style == 2:
			n.add_child(Geometry.box(Vector3(w * 0.5, 0.14, 0.56), trim, Vector3(0, h + gh * 0.5, fz - 0.24)))
	n.add_child(Geometry.box(Vector3(0.8, 1.0, 0.1), _window(lit_house), Vector3(0, h + gh * 0.32, fz + 0.01)))
	# Satteldach (First quer zur Straße, also entlang z)
	var run := w * 0.5 + 0.3
	var slab_len := run / cos(atan(gh / (w * 0.5)))
	var ang := rad_to_deg(atan(gh / (w * 0.5)))
	for sx in [-1.0, 1.0]:
		var slab := Geometry.box(Vector3(slab_len, 0.2, d - 0.3), roof, Vector3(sx * w * 0.25, h + gh * 0.5 + 0.1, -0.15))
		slab.rotation_degrees = Vector3(0, 0, -ang * sx)
		n.add_child(slab)
	if rng.randf() < 0.4:   # Gaube
		n.add_child(Geometry.box(Vector3(1.4, 1.2, 1.6), facade, Vector3(w * 0.22, h + gh * 0.45, -d * 0.2)))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5)
	n.set_meta("hd", w)
	return n


## Rathaus: breiter Bau mit Laubengang, Fensterreihen und Mittelturm mit Uhr.
static func rathaus() -> Node3D:
	var n := Node3D.new()
	var w := 22.0
	var d := 14.0
	var h := 11.0
	var wall := _m("trath", Color("e9d7b0"), 0.9)
	var trim := _m("ttrim", Color("f6f2ea"), 0.8)
	var roof := _m("troof_rath", Color("7a3526"), 0.7)
	var stone := _m("tstone", Color("9c9282"), 0.95)
	n.add_child(Geometry.box(Vector3(w, h + 1.0, d), wall, Vector3(0, h * 0.5 - 0.5, 0)))
	var fz := d * 0.5 + 0.03
	for i in 7:   # Laubengang
		var ax := -w * 0.5 + 1.6 + float(i) * (w - 3.2) / 6.0
		n.add_child(Geometry.box(Vector3(0.7, 3.6, 0.7), stone, Vector3(ax, 1.8, fz + 0.3)))
	n.add_child(Geometry.box(Vector3(w, 0.5, 1.2), stone, Vector3(0, 3.85, fz + 0.3)))
	n.add_child(Geometry.box(Vector3(w - 1.0, 3.2, 0.1), _m("tarcade", Color("3b3430"), 0.9), Vector3(0, 1.6, fz - 0.05)))
	for row in 2:
		for c in 8:
			var wx := -w * 0.5 + 1.8 + float(c) * (w - 3.6) / 7.0
			n.add_child(Geometry.box(Vector3(1.2, 2.0, 0.12), _window(Settings.night), Vector3(wx, 5.6 + row * 3.0, fz)))
			n.add_child(Geometry.box(Vector3(1.5, 0.18, 0.25), trim, Vector3(wx, 4.5 + row * 3.0, fz + 0.05)))
	for sz in [-1.0, 1.0]:
		var slab := Geometry.box(Vector3(w + 0.8, 0.25, d * 0.5 / cos(deg_to_rad(40.0)) + 0.5), roof, Vector3(0, h + d * 0.21, sz * d * 0.25))
		slab.rotation_degrees = Vector3(40.0 * sz, 0, 0)
		n.add_child(slab)
	n.add_child(Geometry.box(Vector3(4.2, 9.0, 4.2), wall, Vector3(0, h + 4.5, fz - 2.2)))
	var clock := _m("tclock", Color("f5efdc"), 0.6)
	var c2 := Geometry.cylinder(1.3, 1.3, 0.1, clock, Vector3(0, h + 6.5, fz - 0.05), 18)
	c2.rotation_degrees = Vector3(90, 0, 0)
	n.add_child(c2)
	n.add_child(Geometry.box(Vector3(0.12, 1.0, 0.05), _m("tdark", Color("2d2a28"), 0.8), Vector3(0, h + 6.8, fz + 0.02)))
	var helm := Geometry.cylinder(0.0, 3.0, 6.0, _m("tcopper", Color("5f9c86"), 0.6), Vector3(0, h + 12.0, fz - 2.2), 8)
	n.add_child(helm)
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5)
	n.set_meta("hd", w)
	return n


## Stadtkirche: hohes Schiff, Doppelfenster, großer Turm mit Kupferhelm (steht in der zweiten Reihe).
static func church() -> Node3D:
	var n := Node3D.new()
	var wall := _m("tchurch", Color("d8cbb0"), 0.9)
	var roof := _m("troof_church", Color("4b4b52"), 0.7)
	var copper := _m("tcopper", Color("5f9c86"), 0.6)
	n.add_child(Geometry.box(Vector3(12.0, 16.0, 26.0), wall, Vector3(0, 7.5, 0)))
	for sx in [-1.0, 1.0]:
		var slab := Geometry.box(Vector3(8.6, 0.3, 27.0), roof, Vector3(sx * 3.0, 18.5, 0))
		slab.rotation_degrees = Vector3(0, 0, -50.0 * sx)
		n.add_child(slab)
	n.add_child(Geometry.box(Vector3(7.0, 34.0, 7.0), wall, Vector3(0, 16.5, 15.5)))
	n.add_child(Geometry.cylinder(0.0, 4.8, 14.0, copper, Vector3(0, 40.5, 15.5), 8))
	n.add_child(Geometry.cylinder(2.2, 2.2, 0.15, _m("tclock", Color("f5efdc"), 0.6), Vector3(0, 27.0, 19.05), 16))
	n.get_child(n.get_child_count() - 1).rotation_degrees = Vector3(90, 0, 0)
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", 6.0)
	n.set_meta("hd", 26.0)
	return n


## Marktplatz-Boden: große Pflasterfläche (auf Gehweghöhe), folgt der Steigung.
static func plaza() -> Node3D:
	var n := Node3D.new()
	n.add_child(Geometry.plane(Vector2(30.0, 30.0), cobble_mat("plaza", Color(1.0, 0.95, 0.88), Vector2(30.0, 30.0), 2.0), Vector3(0, 0.52, 0)))
	n.set_meta("pitch", true)
	return n


static func fountain() -> Node3D:
	var n := Node3D.new()
	var stone := _m("tstone", Color("9c9282"), 0.95)
	var water := Materials.shared("twater", Color(0.32, 0.52, 0.62), 0.2, 0.08)
	n.add_child(Geometry.cylinder(3.0, 3.2, 0.9, stone, Vector3(0, 0.75, 0), 16))
	n.add_child(Geometry.cylinder(2.7, 2.7, 0.1, water, Vector3(0, 1.15, 0), 16))
	n.add_child(Geometry.cylinder(0.45, 0.55, 3.2, stone, Vector3(0, 2.4, 0), 10))
	n.add_child(Geometry.cylinder(1.1, 0.6, 0.35, stone, Vector3(0, 3.9, 0), 12))
	n.add_child(Geometry.sphere(0.45, _m("tgold", Color(0.80, 0.64, 0.28), 0.4, 0.6), Vector3(0, 4.5, 0)))
	Geometry.merge_static_children(n, true)
	return n


## Marktstand: Tisch mit Waren unter gestreiftem Dach.
static func stall(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var wood := _m("tstallwood", Color("7a5636"), 0.9)
	var aw: Array = AWNINGS[rng.randi() % AWNINGS.size()]
	n.add_child(Geometry.box(Vector3(3.2, 0.9, 1.6), wood, Vector3(0, 0.95, 0)))
	for px in [-1.5, 1.5]:
		for pz in [-0.75, 0.75]:
			n.add_child(Geometry.box(Vector3(0.1, 2.6, 0.1), wood, Vector3(px, 1.8, pz)))
	for i in 6:
		var col: Color = aw[i % 2]
		n.add_child(Geometry.box(Vector3(3.6 / 6.0, 0.06, 2.2), _m("tawn_%s" % col.to_html(false), col, 0.85), Vector3(-1.8 + 0.3 + 0.6 * float(i), 3.1, 0)))
	var goods := [Color("d23b2a"), Color("f0a020"), Color("6aa339"), Color("e8d24a"), Color("7b3f8c")]
	for g in 5:
		n.add_child(Geometry.box(Vector3(0.5, 0.3, 0.5), _m("tgood_%d" % g, goods[g], 0.8), Vector3(-1.2 + 0.6 * float(g), 1.55, rng.randf_range(-0.3, 0.3))))
	Geometry.merge_static_children(n, true)
	return n


## Café: zwei Tische mit Stühlen unter einem Sonnenschirm.
static func cafe(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var metal := _m("tcafe_metal", Color("2c2c2e"), 0.5, 0.4)
	var top := _m("tcafe_top", Color("e9e4d9"), 0.6)
	var aw: Array = AWNINGS[rng.randi() % AWNINGS.size()]
	n.add_child(Geometry.cylinder(0.05, 0.05, 2.6, metal, Vector3(0, 1.8, 0), 6))
	n.add_child(Geometry.cylinder(0.05, 1.7, 0.6, _m("tawn_%s" % (aw[0] as Color).to_html(false), aw[0], 0.85), Vector3(0, 3.0, 0), 8))
	for t in 2:
		var tx := -0.9 + 1.8 * float(t)
		n.add_child(Geometry.cylinder(0.45, 0.45, 0.05, top, Vector3(tx, 1.25, 0), 10))
		n.add_child(Geometry.cylinder(0.04, 0.04, 0.75, metal, Vector3(tx, 0.85, 0), 6))
		for cz in [-0.65, 0.65]:
			n.add_child(Geometry.box(Vector3(0.42, 0.06, 0.42), metal, Vector3(tx, 0.95, cz)))
			n.add_child(Geometry.box(Vector3(0.42, 0.5, 0.05), metal, Vector3(tx, 1.2, cz + signf(cz) * 0.2)))
	Geometry.merge_static_children(n, true)
	return n


## Alte Laterne: dunkler Mast mit Laternenkopf, nachts mit warmem Lichtfleck auf dem Gehweg.
static func lantern() -> Node3D:
	var n := Node3D.new()
	var iron := Materials.shared("tiron", Color(0.12, 0.12, 0.13), 0.5, 0.5)
	n.add_child(Geometry.cylinder(0.07, 0.12, 4.6, iron, Vector3(0, 2.8, 0), 6))
	n.add_child(Geometry.box(Vector3(0.9, 0.08, 0.08), iron, Vector3(0.35, 5.0, 0)))
	var key := "tlantern" + ("n" if Settings.lamps_on() else "")
	if not _cache.has(key):
		var gm := Materials.mat(Color(0.95, 0.88, 0.70), 0.0, 0.3)
		if Settings.lamps_on():
			gm.emission_enabled = true
			gm.emission = Color(1.0, 0.75, 0.42)
			gm.emission_energy_multiplier = 5.0
		_cache[key] = gm
	n.add_child(Geometry.box(Vector3(0.45, 0.6, 0.45), _cache[key], Vector3(0.75, 4.6, 0)))
	n.add_child(Geometry.cylinder(0.0, 0.38, 0.3, iron, Vector3(0.75, 5.05, 0), 4))
	for c in n.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if Settings.lamps_on():
		if not _cache.has("tpool"):
			var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for py in 64:
				for px in 64:
					var dd := Vector2(float(px) - 31.5, float(py) - 31.5).length() / 32.0
					img.set_pixel(px, py, Color(1, 1, 1, pow(clampf(1.0 - dd, 0.0, 1.0), 1.8)))
			var pm := StandardMaterial3D.new()
			pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pm.albedo_texture = ImageTexture.create_from_image(img)
			pm.albedo_color = Color(1.0, 0.76, 0.44, 0.55)
			_cache["tpool"] = pm
		var q := QuadMesh.new()
		q.size = Vector2(8.0, 8.0)
		var pool := MeshInstance3D.new()
		pool.mesh = q
		pool.material_override = _cache["tpool"]
		pool.rotation_degrees = Vector3(-90, 0, 0)
		pool.position = Vector3(1.2, 0.56, 0)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(pool)
	Geometry.merge_static_children(n)
	return n


## Wimpelkette quer über die Straße (bx = 0): bunte Dreiecke an einem durchhängenden Seil.
static func bunting(rng: RandomNumberGenerator) -> Node3D:
	if not _cache.has("bunting_mesh"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cols := [Color("d23b2a"), Color("f0c020"), Color("2b6cb5"), Color("3a9a4a"), Color("f3efe6")]
		var span := 30.0
		var k := 36
		for i in k:
			var x0 := -span * 0.5 + span * float(i) / float(k)
			var x1 := x0 + span / float(k) * 0.8
			var sag0 := 1.6 * (1.0 - pow(x0 / (span * 0.5), 2.0))
			var sag1 := 1.6 * (1.0 - pow(x1 / (span * 0.5), 2.0))
			var c: Color = cols[i % cols.size()]
			st.set_color(c)
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(Vector3(x0, -sag0, 0))
			st.add_vertex(Vector3(x1, -sag1, 0))
			st.add_vertex(Vector3((x0 + x1) * 0.5, -(sag0 + sag1) * 0.5 - 0.55, 0))
		_cache["bunting_mesh"] = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.8
		_cache["bunting_mat"] = m
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _cache["bunting_mesh"]
	mi.material_override = _cache["bunting_mat"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 8.2 + rng.randf_range(-0.4, 0.4), 0)
	n.add_child(mi)
	return n


## Baum im Pflanzkübel (Platz und Gehweg).
static func planter(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var box := _m("tplanter", Color("6f665a"), 0.9)
	n.add_child(Geometry.box(Vector3(1.4, 0.8, 1.4), box, Vector3(0, 0.9, 0)))
	var trunk := _m("ttrunk", Color("4a3626"), 0.9)
	n.add_child(Geometry.cylinder(0.1, 0.14, 2.2, trunk, Vector3(0, 2.3, 0), 6))
	var leaf := _m("tleaf_%d" % (rng.randi() % 2), [Color("4f7a2f"), Color("5d8a36")][rng.randi() % 2], 0.95)
	n.add_child(Geometry.sphere(1.3, leaf, Vector3(0, 3.9, 0), 0.9, 10, 6))
	Geometry.merge_static_children(n, true)
	return n


## Stadttor über der Fahrbahn: zwei Türme mit Spitzdach, Torbogen-Mauer mit Zinnen und Wappen.
static func gate(road_half: float) -> Node3D:
	var n := Node3D.new()
	var stone := _m("tgate", Color("b9ab92"), 0.95)
	var dark := _m("tgate_dark", Color("8a7d68"), 0.95)
	var roof := _m("troof_gate", Color("6d3326"), 0.75)
	var tx := road_half + 4.2
	for sx in [-1.0, 1.0]:
		n.add_child(Geometry.box(Vector3(6.5, 20.0, 7.0), stone, Vector3(sx * tx, 9.0, 0)))
		n.add_child(Geometry.box(Vector3(6.9, 0.5, 7.4), dark, Vector3(sx * tx, 18.8, 0)))
		var r := Geometry.cylinder(0.0, 5.0, 7.0, roof, Vector3(sx * tx, 22.5, 0), 4)
		r.rotation_degrees = Vector3(0, 45, 0)
		n.add_child(r)
		for wy in [8.0, 13.5]:
			n.add_child(Geometry.box(Vector3(0.7, 1.4, 0.1), _window(Settings.night), Vector3(sx * tx, wy, 3.53)))
	var span := tx * 2.0
	n.add_child(Geometry.box(Vector3(span, 4.0, 5.0), stone, Vector3(0, 12.0, 0)))   # Mauer über dem Tor (Unterkante 10 m)
	n.add_child(Geometry.box(Vector3(span, 0.4, 5.4), dark, Vector3(0, 10.0, 0)))
	for i in 9:   # Zinnen
		n.add_child(Geometry.box(Vector3(1.0, 1.0, 5.0), stone, Vector3(-span * 0.5 + 1.5 + float(i) * (span - 3.0) / 8.0, 14.5, 0)))
	n.add_child(Geometry.box(Vector3(1.6, 2.0, 0.1), _m("tcrest_r", Color("b5352c"), 0.7), Vector3(0, 12.0, 2.53)))
	n.add_child(Geometry.box(Vector3(0.8, 1.0, 0.11), _m("tcrest_y", Color("e7c440"), 0.7), Vector3(0, 12.2, 2.54)))
	Geometry.merge_static_children(n, true)
	return n
