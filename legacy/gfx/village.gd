extends RefCounted
## Dorf-Umgebung: Fachwerkhäuser, Scheunen, Kirche, Maibaum, Felder, Maisfelder, Heuballen, Hecken und Ortsschilder.
## Die Bauten sind aus Boxen zusammengesetzt und je Haus zu wenigen Meshes verschmolzen (Geometry.merge_static_children).
## Vorderseite (Traufseite mit Fenstern) zeigt nach +z; world.gd dreht sie zur Straße.

const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Settings := preload("res://gfx/settings.gd")
const UI := preload("res://ui/style.gd")

const KINDS := ["fhouse", "barn", "church", "maypole", "haybale", "field", "maize", "hedge", "fence", "ortsschild"]
const PLASTER := [Color("efe6d2"), Color("f2dfb0"), Color("e9d3c4"), Color("f4f1ea"), Color("dfe3d0"), Color("efcfa8")]
const ROOFS := [Color("8e3b26"), Color("a5482c"), Color("6e3226"), Color("4a4b52"), Color("7b4a34")]
const SHUTTERS := [Color("2f5d3a"), Color("2d4f73"), Color("7a2b23"), Color("5b4a36")]
const NAMES := ["Kleinhausen", "Obermühl", "Birkenried", "Hasenfeld", "Lindenau", "Steinbach", "Wiesental", "Rotheim",
	"Eichendorf", "Mühlberg"]

static var _cache := {}


static func item(rng: RandomNumberGenerator, kind: String) -> Node3D:
	match kind:
		"fhouse":
			return house(rng)
		"barn":
			return barn(rng)
		"church":
			return church()
		"maypole":
			return maypole()
		"haybale":
			return haybale(rng)
		"field":
			return field(rng)
		"maize":
			return maize()
		"hedge":
			return hedge(rng)
		"fence":
			return garden_fence(rng)
	return house(rng)


static func _m(key: String, c: Color, rough: float = 0.85) -> StandardMaterial3D:
	var k := key + ("r" if Settings.rain else "")
	if Settings.rain:
		c = Color(c.r * 0.82, c.g * 0.82, c.b * 0.85)
	return Materials.detailed(k, c, 0.0, rough * (0.7 if Settings.rain else 1.0))


## Fenster: nachts in manchen Häusern warm erleuchtet.
static func _window(lit: bool) -> StandardMaterial3D:
	var key := "vwin_lit" if lit else "vwin"
	if not _cache.has(key):
		var m := Materials.mat(Color(0.10, 0.13, 0.17), 0.0, 0.25)
		if lit:
			m.albedo_color = Color(0.95, 0.72, 0.40)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.70, 0.36)
			m.emission_energy_multiplier = 2.2
		_cache[key] = m
	return _cache[key]


static func _gable(parent: Node3D, width: float, height: float, m: Material, pos: Vector3) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(width, height, 0.25)
	var g := MeshInstance3D.new()
	g.mesh = pm
	g.material_override = m
	g.position = pos
	g.rotation_degrees = Vector3(0, 90, 0)
	parent.add_child(g)


## Satteldach über einem Baukörper der Tiefe d (First entlang x), Traufhöhe h, Neigung 45 Grad.
static func _roof(parent: Node3D, w: float, d: float, h: float, m: Material, over: float = 0.6) -> void:
	var run := d * 0.5 + over
	var slab_len := run / cos(deg_to_rad(45.0))
	for sz in [-1.0, 1.0]:
		var slab := Geometry.box(Vector3(w + over * 2.0, 0.22, slab_len), m, Vector3(0, h + d * 0.25 - over * 0.5 + 0.1, sz * (d * 0.25 + over * 0.5)))
		slab.rotation_degrees = Vector3(45.0 * sz, 0.0, 0.0)
		parent.add_child(slab)


## Fachwerkhaus: verputzte Gefache mit dunklem Balkenwerk, Fensterläden, Blumenkästen, steiles Ziegeldach, Kamin.
static func house(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(8.5, 12.0)
	var d := rng.randf_range(7.0, 8.4)
	var floors := 2 if rng.randf() < 0.8 else 3
	var fh := 2.8
	var h := fh * float(floors)
	var plaster := _m("vplaster_%d" % (rng.randi() % PLASTER.size()), PLASTER[rng.randi() % PLASTER.size()], 0.9)
	var beam := _m("vbeam", Color("3b2a1e"), 0.9)
	var roof := _m("vroof_%d" % (rng.randi() % ROOFS.size()), ROOFS[rng.randi() % ROOFS.size()], 0.75)
	var stone := _m("vstone", Color("8d8679"), 0.95)
	var shutter := _m("vshut_%d" % (rng.randi() % SHUTTERS.size()), SHUTTERS[rng.randi() % SHUTTERS.size()], 0.8)
	var flowers := _m("vflower", Color(0.86, 0.17, 0.20), 0.8)
	var timbered := rng.randf() < 0.75
	n.add_child(Geometry.box(Vector3(w + 0.2, 2.2, d + 0.2), stone, Vector3(0, -0.6, 0)))   # Sockel reicht in den Boden (Hang)
	n.add_child(Geometry.box(Vector3(w, h, d), plaster, Vector3(0, h * 0.5 + 0.5, 0)))
	var y0 := 0.5
	var fz := d * 0.5 + 0.04
	if timbered:
		for f in floors + 1:
			if f == 0:
				continue
			for sz in [-1.0, 1.0]:
				n.add_child(Geometry.box(Vector3(w + 0.05, 0.2, 0.08), beam, Vector3(0, y0 + fh * f - (0.1 if f == floors else 0.0), sz * fz)))
		var posts := int(w / 2.2) + 1
		for i in posts:
			var px := -w * 0.5 + w * float(i) / float(posts - 1)
			for sz2 in [-1.0, 1.0]:
				n.add_child(Geometry.box(Vector3(0.2, h, 0.08), beam, Vector3(px, y0 + h * 0.5, sz2 * fz)))
		# Streben (Mann-Figur) in den äußeren Feldern jedes Obergeschosses
		for f2 in range(1, floors):
			for side in [-1.0, 1.0]:
				var cx: float = side * (w * 0.5 - w / float(posts - 1) * 0.5)
				var br := Geometry._rot_box(Vector3(0.16, fh * 1.15, 0.08), beam, Vector3(cx, y0 + fh * (float(f2) + 0.5), fz), side * 0.6)
				n.add_child(br)
		for gx in [-1.0, 1.0]:   # Giebelseiten: Eckpfosten und Stockwerksbalken
			for f3 in range(1, floors + 1):
				n.add_child(Geometry.box(Vector3(0.08, 0.2, d + 0.05), beam, Vector3(gx * (w * 0.5 + 0.04), y0 + fh * f3 - 0.1, 0)))
	# Fenster mit Läden und Blumenkästen, unten eine Tür
	var lit_house := Settings.night and rng.randf() < 0.7
	var cols := maxi(int(w / 2.4), 3)
	for f4 in floors:
		for i2 in cols:
			var wx := -w * 0.5 + w * (float(i2) + 0.5) / float(cols)
			var wy := y0 + fh * float(f4) + 1.5
			if f4 == 0 and i2 == cols / 2:
				n.add_child(Geometry.box(Vector3(1.1, 2.1, 0.1), _m("vdoor", Color("5a3a24"), 0.8), Vector3(wx, y0 + 1.05, fz + 0.02)))
				continue
			var lit := lit_house and rng.randf() < 0.55
			n.add_child(Geometry.box(Vector3(0.9, 1.1, 0.1), _window(lit), Vector3(wx, wy, fz + 0.02)))
			for sx in [-1.0, 1.0]:
				n.add_child(Geometry.box(Vector3(0.42, 1.15, 0.08), shutter, Vector3(wx + sx * 0.68, wy, fz + 0.05)))
			if f4 >= 1 and rng.randf() < 0.6:
				n.add_child(Geometry.box(Vector3(1.0, 0.24, 0.3), flowers, Vector3(wx, wy - 0.68, fz + 0.15)))
			# auch nach hinten Fenster (sieht man in Kurven)
			n.add_child(Geometry.box(Vector3(0.9, 1.1, 0.1), _window(lit and rng.randf() < 0.5), Vector3(wx, wy, -fz - 0.02)))
	_roof(n, w, d, h + y0, roof)
	_gable(n, d, d * 0.5, plaster, Vector3(-w * 0.5, h + y0 + d * 0.25, 0))
	_gable(n, d, d * 0.5, plaster, Vector3(w * 0.5, h + y0 + d * 0.25, 0))
	n.add_child(Geometry.box(Vector3(0.7, 2.4, 0.7), _m("vchimney", Color("8a5b44"), 0.9), Vector3(w * 0.25, h + y0 + d * 0.4, -d * 0.12)))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5 + 0.7)   # halbe Breite quer zur Straße (nach dem Drehen)
	n.set_meta("hd", w + 1.2)          # Länge entlang der Straße
	return n


## Scheune: dunkles Holz, großes Tor mit Andreaskreuz, Heuluke, breites Dach.
static func barn(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var w := rng.randf_range(12.0, 16.0)
	var d := rng.randf_range(9.0, 11.0)
	var h := 5.0
	var wood := _m("vbarn_%d" % (rng.randi() % 2), [Color("6b3d2a"), Color("5a4634")][rng.randi() % 2], 0.95)
	var dark := _m("vbeam", Color("3b2a1e"), 0.9)
	var roof := _m("vroof_barn", Color("4d3a30"), 0.85)
	n.add_child(Geometry.box(Vector3(w, h + 1.2, d), wood, Vector3(0, h * 0.5 - 0.1, 0)))
	for i in int(w / 0.9):   # senkrechte Bretterfugen
		n.add_child(Geometry.box(Vector3(0.06, h, 0.04), dark, Vector3(-w * 0.5 + 0.45 + 0.9 * float(i), h * 0.5, d * 0.5 + 0.02)))
	var door := _m("vbarndoor", Color("7c4b31"), 0.9)
	n.add_child(Geometry.box(Vector3(4.2, 4.0, 0.12), door, Vector3(0, 2.0, d * 0.5 + 0.06)))
	for s in [-1.0, 1.0]:
		n.add_child(Geometry._rot_box(Vector3(0.18, 5.6, 0.06), dark, Vector3(0, 2.0, d * 0.5 + 0.14), s * 0.81))
	n.add_child(Geometry.box(Vector3(4.4, 0.18, 0.1), dark, Vector3(0, 4.05, d * 0.5 + 0.14)))
	n.add_child(Geometry.box(Vector3(1.4, 1.2, 0.1), _window(false), Vector3(-w * 0.3, 3.4, d * 0.5 + 0.05)))
	_roof(n, w, d, h + 0.5, roof, 0.9)
	_gable(n, d, d * 0.5, wood, Vector3(-w * 0.5, h + 0.5 + d * 0.25, 0))
	_gable(n, d, d * 0.5, wood, Vector3(w * 0.5, h + 0.5 + d * 0.25, 0))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5 + 1.0)
	n.set_meta("hd", w + 1.8)
	return n


## Dorfkirche: weißes Schiff mit Rundbogenfenstern, Turm mit Uhr und spitzem Helm.
static func church() -> Node3D:
	var n := Node3D.new()
	var white := _m("vchurch", Color("f1ede4"), 0.9)
	var roof := _m("vroof_church", Color("51525a"), 0.7)
	var stone := _m("vstone", Color("8d8679"), 0.95)
	var w := 18.0
	var d := 9.0
	var h := 7.5
	n.add_child(Geometry.box(Vector3(w, h + 1.5, d), white, Vector3(0, h * 0.5 - 0.25, 0)))
	for i in 4:
		var wx := -w * 0.5 + 3.5 + float(i) * 3.4
		n.add_child(Geometry.box(Vector3(1.1, 3.0, 0.1), _window(Settings.night), Vector3(wx, 3.6, d * 0.5 + 0.03)))
		n.add_child(Geometry.cylinder(0.55, 0.55, 0.1, _window(Settings.night), Vector3(wx, 5.1, d * 0.5 + 0.03), 10))
		n.get_child(n.get_child_count() - 1).rotation_degrees = Vector3(90, 0, 0)
	_roof(n, w, d, h, roof, 0.5)
	_gable(n, d, d * 0.5, white, Vector3(w * 0.5, h + d * 0.25, 0))
	# Turm an der Westseite
	var tx := -w * 0.5 - 2.2
	n.add_child(Geometry.box(Vector3(5.0, 1.6, 5.0), stone, Vector3(tx, 0.0, 0)))
	n.add_child(Geometry.box(Vector3(4.6, 17.0, 4.6), white, Vector3(tx, 8.5, 0)))
	n.add_child(Geometry.box(Vector3(4.8, 0.3, 4.8), stone, Vector3(tx, 13.2, 0)))
	var clock := _m("vclock", Color("f6efd8"), 0.6)
	var gold := Materials.shared("vgold", Color(0.85, 0.66, 0.25), 0.7, 0.35)
	for f in [[Vector3(0, 0, 2.32), Vector3(90, 0, 0)], [Vector3(2.32, 0, 0), Vector3(0, 0, 90)]]:
		var c := Geometry.cylinder(0.85, 0.85, 0.08, clock, Vector3(tx, 14.6, 0) + f[0], 16)
		c.rotation_degrees = f[1]
		n.add_child(c)
		var hand := Geometry.box(Vector3(0.08, 0.7, 0.04), gold, Vector3(tx, 14.85, 0) + f[0] * 1.02)
		hand.rotation_degrees = Vector3(0, 90 if f[0].x > 0 else 0, 0)
		n.add_child(hand)
	n.add_child(Geometry.box(Vector3(1.0, 1.6, 0.1), _window(false), Vector3(tx, 11.3, 2.33)))
	var spire := Geometry.cylinder(0.0, 3.4, 8.0, roof, Vector3(tx, 21.0, 0), 4)
	spire.rotation_degrees = Vector3(0, 45, 0)
	n.add_child(spire)
	n.add_child(Geometry.box(Vector3(0.1, 1.6, 0.1), gold, Vector3(tx, 25.7, 0)))
	n.add_child(Geometry.box(Vector3(0.7, 0.1, 0.1), gold, Vector3(tx, 25.9, 0)))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", d * 0.5 + 0.8)
	n.set_meta("hd", w + 6.0)
	return n


## Maibaum: weiß-blau gestreifter Stamm, Kranz, Zunftschilder.
static func maypole() -> Node3D:
	var n := Node3D.new()
	var white := _m("vmay_w", Color("f4f2ec"), 0.6)
	var blue := _m("vmay_b", Color("3c6eb4"), 0.6)
	for i in 12:
		n.add_child(Geometry.cylinder(0.2 - 0.008 * i, 0.21 - 0.008 * i, 1.6, white if i % 2 == 0 else blue, Vector3(0, 0.8 + 1.6 * i, 0), 8))
	var green := _m("vmay_g", Color("2e5a22"), 0.9)
	var wreath := Geometry.cylinder(1.2, 1.2, 0.35, green, Vector3(0, 15.0, 0), 12)
	n.add_child(wreath)
	for k in 3:
		var sign := Geometry.box(Vector3(1.1, 0.7, 0.06), _m("vmay_s%d" % k, [Color("b9473a"), Color("e1c15a"), Color("5c8d4e")][k], 0.7), Vector3(0.75, 6.0 + 2.4 * k, 0))
		n.add_child(sign)
	Geometry.merge_static_children(n, true)
	return n


static func haybale(rng: RandomNumberGenerator) -> Node3D:
	var hay := _m("vhay", Color("c9a254"), 1.0)
	var mi := Geometry.cylinder(0.75, 0.75, 1.2, hay, Vector3(0, 0.75, 0), 12)
	mi.rotation_degrees = Vector3(0, rng.randf() * 180.0, 90)
	var n := Node3D.new()
	n.add_child(mi)
	n.scale = Vector3.ONE * rng.randf_range(0.9, 1.1)
	return n


## Feld: flache Fläche mit Reihen (Weizen, Raps, Acker, junge Saat, Stoppeln). Folgt der Steigung (world.gd: "pitch").
static func field(rng: RandomNumberGenerator) -> Node3D:
	var crop := rng.randi() % 5
	var w := rng.randf_range(16.0, 26.0)
	var l := rng.randf_range(18.0, 24.0)
	var n := Node3D.new()
	var p := Geometry.plane(Vector2(w, l), _field_mat(crop, w, l), Vector3(0, 0.36, 0))
	n.add_child(p)
	if crop == 0 or crop == 4:   # Weizen/Stoppeln: leicht erhabene Ähren-Kante zur Straße
		n.add_child(Geometry.box(Vector3(0.5, 0.5, l), _m("vwheat_edge", Color("c6a24e"), 1.0), Vector3(w * 0.5 - 0.25, 0.4, 0)))
	n.set_meta("pitch", true)
	n.set_meta("crop", crop)
	return n


static func _field_mat(crop: int, w: float, l: float) -> StandardMaterial3D:
	var key := "vfield_%d%s" % [crop, "r" if Settings.rain else ""]
	if not _cache.has(key):
		var base: Color = [Color("c9a44f"), Color("e2c42a"), Color("6a4a32"), Color("6f9a3a"), Color("b59a63")][crop]
		var alt: Color = [Color("a9853a"), Color("a8a032"), Color("4c3322"), Color("4e7a2a"), Color("8f7a4d")][crop]
		var img := Image.create(32, 8, false, Image.FORMAT_RGB8)
		for x in 32:
			var t := 0.5 + 0.5 * sin(float(x) / 32.0 * TAU * 4.0)
			for y in 8:
				var c := base.lerp(alt, t * 0.8)
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.roughness = 0.75 if Settings.rain else 0.97
		if Settings.rain:
			m.albedo_color = Color(0.72, 0.72, 0.75)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache[key] = m
	var mat: StandardMaterial3D = _cache[key]
	var dup := mat.duplicate() as StandardMaterial3D
	dup.uv1_scale = Vector3(w / 4.0, l / 8.0, 1.0)   # 4 Reihen je 4 m, längs zur Straße
	return dup


## Maisfeld-Block: Reihen hoher grüner Pflanzen (ein verschmolzenes Mesh, geteilt).
static func maize() -> Node3D:
	if not _cache.has("maize_mesh"):
		var tmp := Node3D.new()
		var stalk := Materials.shared("vmaize", Color("5f8a2e"), 0.0, 0.9)
		var top := Materials.shared("vmaize_top", Color("b8a453"), 0.0, 0.9)
		var r := RandomNumberGenerator.new()
		r.seed = 77
		for row in 9:
			for k in 14:
				var x := -8.0 + row * 2.0 + r.randf_range(-0.2, 0.2)
				var z := -9.0 + k * 1.3 + r.randf_range(-0.3, 0.3)
				var hh := r.randf_range(2.0, 2.6)
				tmp.add_child(Geometry.box(Vector3(0.55, hh, 0.55), stalk, Vector3(x, hh * 0.5, z)))
				tmp.add_child(Geometry.box(Vector3(0.3, 0.35, 0.3), top, Vector3(x, hh + 0.15, z)))
		var parts: Array = []
		for c in tmp.get_children():
			var mi := c as MeshInstance3D
			parts.append([mi.mesh, mi.transform, mi.material_override])
		_cache["maize_mesh"] = Geometry._merge_meshes(parts)
		tmp.free()
	var out := MeshInstance3D.new()
	out.mesh = _cache["maize_mesh"]
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := Node3D.new()
	n.add_child(out)
	return n


static func hedge(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var l := rng.randf_range(8.0, 16.0)
	var g := _m("vhedge", Color("33522a"), 0.95)
	var g2 := _m("vhedge2", Color("3f6331"), 0.95)
	var z := -l * 0.5
	while z < l * 0.5:
		var s := rng.randf_range(1.3, 2.0)
		n.add_child(Geometry.box(Vector3(1.6, s, 1.9), g if rng.randf() < 0.5 else g2, Vector3(rng.randf_range(-0.15, 0.15), s * 0.5 + 0.2, z + 0.9)))
		z += 1.6
	Geometry.merge_static_children(n)
	return n


## Gartenzaun (Staketen) entlang der Straße vor den Häusern.
static func garden_fence(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var l := rng.randf_range(6.0, 10.0)
	var paint := _m("vfence_%d" % (rng.randi() % 2), [Color("e9e4d8"), Color("7a5a3c")][rng.randi() % 2], 0.85)
	for y in [0.55, 1.0]:
		n.add_child(Geometry.box(Vector3(0.05, 0.08, l), paint, Vector3(0, y + 0.3, 0)))
	var k := int(l / 0.18)
	for i in k:
		n.add_child(Geometry.box(Vector3(0.04, 1.2, 0.09), paint, Vector3(0.04, 0.9, -l * 0.5 + float(i) * 0.18)))
	Geometry.merge_static_children(n)
	n.set_meta("hd", l)
	return n


## Ortsschild (gelb, schwarzer Rand). `leaving`: Ortsende mit rotem Schrägbalken.
static func ortsschild(name: String, leaving: bool) -> Node3D:
	var n := Node3D.new()
	var post := Materials.shared("vsign_post", Color(0.62, 0.63, 0.66), 0.5, 0.5)
	var yellow := Materials.shared("vsign_y", Color(0.98, 0.80, 0.10), 0.0, 0.5, 0.05 if Settings.night else 0.0)
	var black := Materials.shared("vsign_k", Color(0.05, 0.05, 0.05), 0.0, 0.5)
	for sx in [-0.65, 0.65]:
		n.add_child(Geometry.cylinder(0.05, 0.05, 2.6, post, Vector3(sx, 1.3, -0.06), 6))
	n.add_child(Geometry.box(Vector3(1.9, 1.15, 0.05), black, Vector3(0, 2.6, 0)))
	n.add_child(Geometry.box(Vector3(1.8, 1.05, 0.06), yellow, Vector3(0, 2.6, 0)))
	n.add_child(Geometry.box(Vector3(1.72, 0.97, 0.065), black, Vector3(0, 2.6, 0)))
	n.add_child(Geometry.box(Vector3(1.66, 0.91, 0.07), yellow, Vector3(0, 2.6, 0)))
	if leaving:
		var bar := Geometry._rot_box(Vector3(2.0, 0.12, 0.08), Materials.shared("vsign_r", Color(0.80, 0.08, 0.08), 0.0, 0.5), Vector3(0, 2.6, 0.01), 0.5)
		n.add_child(bar)
	for row in 2:
		var lb := Label3D.new()
		lb.text = name if row == 0 else "Landkreis Einhand"
		lb.font = UI.font(true)
		lb.font_size = 72 if row == 0 else 36
		lb.pixel_size = minf(0.0042 if row == 0 else 0.0032, 1.5 / maxf(UI.font(true).get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lb.font_size).x, 1.0))
		lb.modulate = Color(0.04, 0.04, 0.04)
		lb.outline_size = 0
		lb.shaded = true
		lb.double_sided = false
		lb.position = Vector3(0, 2.72 if row == 0 else 2.34, 0.04)
		lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(lb)
	Geometry.merge_static_children(n, true)
	n.scale = Vector3.ONE * 1.5
	return n
