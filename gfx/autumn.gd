extends RefCounted
## Herbstwald und Weinberge: Laubbäume in Rot, Orange und Gelb mit Laub am Boden, Rebzeilen in Herbstfarben,
## Weinfässer, Lesekisten und Wegkapellen. Winzerdörfer nutzen die Fachwerkhäuser des Dorfs (village.gd).

const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Settings := preload("res://gfx/settings.gd")

const KINDS := ["atree", "vines", "barrels", "crates", "chapel", "leaves"]
const FOLIAGE := [Color("b8371f"), Color("d9631e"), Color("e39b26"), Color("d9b93a"), Color("9e2a1c"), Color("7d8a2e")]

static var _cache := {}


static func item(rng: RandomNumberGenerator, kind: String) -> Node3D:
	match kind:
		"atree":
			return autumn_tree(rng)
		"vines":
			return vines(rng)
		"barrels":
			return barrels(rng)
		"crates":
			return crates(rng)
		"chapel":
			return chapel()
		"leaves":
			return leaves(rng)
	return autumn_tree(rng)


static func _m(key: String, c: Color, rough: float = 0.9) -> StandardMaterial3D:
	if Settings.rain:
		c = Color(c.r * 0.8, c.g * 0.8, c.b * 0.84)
	return Materials.detailed(key + ("r" if Settings.rain else ""), c, 0.0, rough * (0.7 if Settings.rain else 1.0))


## Alle Kinder von `tmp` zu einem Mesh verschmelzen und `tmp` freigeben.
static func _merge(tmp: Node3D) -> Mesh:
	var parts: Array = []
	for c in tmp.get_children():
		var mi := c as MeshInstance3D
		parts.append([mi.mesh, mi.transform, mi.material_override])
	var out := Geometry._merge_meshes(parts)
	tmp.free()
	return out


## Laubbaum im Herbst: kräftiger Stamm, Krone aus mehreren Ballen in einer Herbstfarbe mit helleren Spitzen.
static func autumn_tree(rng: RandomNumberGenerator) -> Node3D:
	var v := rng.randi() % 8
	var key := "atree_%d%s" % [v, "r" if Settings.rain else ""]
	if not _cache.has(key):
		var r := RandomNumberGenerator.new()
		r.seed = 1700 + v
		var tmp := Node3D.new()
		var bark := _m("abark", Color("4a3b30"))
		var col: Color = FOLIAGE[v % FOLIAGE.size()]
		var leaf := _m("aleaf_%d" % (v % FOLIAGE.size()), col)
		var leaf2 := _m("aleaf2_%d" % (v % FOLIAGE.size()), col.lightened(0.18))
		var h := r.randf_range(4.0, 6.0)
		tmp.add_child(Geometry.cylinder(0.22, 0.38, h, bark, Vector3(0, h * 0.5, 0), 7))
		for k in 6:
			var off := Vector3(r.randf_range(-1.8, 1.8), r.randf_range(-0.6, 1.6), r.randf_range(-1.8, 1.8))
			tmp.add_child(Geometry.sphere(r.randf_range(1.5, 2.3), leaf if k % 3 != 0 else leaf2, Vector3(0, h + 0.8, 0) + off, 0.85, 9, 6))
		_cache[key] = _merge(tmp)
	var mesh: Mesh = _cache[key]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation.y = rng.randf() * TAU
	mi.scale = Vector3.ONE * rng.randf_range(0.85, 1.3)
	mi.visibility_range_end = 185.0
	var n := Node3D.new()
	n.add_child(mi)
	return n


## Rebzeilen: Block aus sechs Reihen (18 × 20 m). Je Reihe Pfähle mit zwei Spanndrähten, knorrige Rebstöcke,
## darüber unregelmäßige Laubbüschel in Herbstfarben mit Lücken und dunkle Trauben darunter; unter den Reihen Erde,
## dazwischen Grasstreifen. Drei Varianten, je ein verschmolzenes Mesh.
static func vines(rng: RandomNumberGenerator) -> Node3D:
	var v := rng.randi() % 3
	var key := "vines3_%d%s" % [v, "r" if Settings.rain else ""]
	if not _cache.has(key):
		var r := RandomNumberGenerator.new()
		r.seed = 2300 + v
		var tmp := Node3D.new()
		var post := _m("vpost", Color("8a7458"))
		var wire := Materials.shared("vwire", Color(0.55, 0.56, 0.58), 0.6, 0.4)
		var stem := _m("vstem", Color("4a3626"))
		var soil := _m("vsoil", Color("6b5238"))
		var grass := _m("vgrass", Color("7d7a3a"))
		var grape := _m("vgrape", Color("3a1d3f"), 0.5)
		# Laubfarben: meist gelbgrün und gold, einzelne rostrote Büschel
		var leaf_cols := [Color("9aa53a"), Color("c8a83a"), Color("d38a2c"), Color("a8422a")]
		var leaf_w := [0.38, 0.32, 0.18, 0.12]
		var leaf_m: Array = []
		for c in leaf_cols:
			leaf_m.append(_m("vleaf2_%s" % (c as Color).to_html(false), c))
		var length := 20.0
		for row in 6:
			var x := -7.5 + float(row) * 3.0
			tmp.add_child(Geometry.box(Vector3(1.1, 0.06, length), soil, Vector3(x, 0.33, 0)))
			if row < 5:
				tmp.add_child(Geometry.box(Vector3(1.9, 0.05, length), grass, Vector3(x + 1.5, 0.32, 0)))
			for pz in range(-10, 11, 5):
				tmp.add_child(Geometry.box(Vector3(0.09, 1.9, 0.09), post, Vector3(x, 1.25, float(pz))))
			for wy in [1.15, 1.6]:
				tmp.add_child(Geometry.box(Vector3(0.025, 0.025, length), wire, Vector3(x, wy, 0)))
			var sz := -length * 0.5 + 0.6
			while sz < length * 0.5:
				var sh := Geometry.cylinder(0.04, 0.07, 0.9, stem, Vector3(x + r.randf_range(-0.05, 0.05), 0.75, sz), 5)
				sh.rotation.z = r.randf_range(-0.15, 0.15)
				tmp.add_child(sh)
				sz += r.randf_range(1.0, 1.4)
			var z := -length * 0.5 + 0.3
			while z < length * 0.5 - 0.2:
				if r.randf() > 0.05:   # selten eine Lücke
					var roll := r.randf()
					var ci := 0
					var acc := 0.0
					for i in leaf_w.size():
						acc += leaf_w[i]
						if roll <= acc:
							ci = i
							break
					var rad := r.randf_range(0.42, 0.56)
					var clump := Geometry.sphere(rad, leaf_m[ci], Vector3(x + r.randf_range(-0.08, 0.08), r.randf_range(1.32, 1.48), z), r.randf_range(0.95, 1.2), 7, 4)
					clump.scale = Vector3(r.randf_range(0.85, 1.0), 1.0, r.randf_range(1.3, 1.7))   # längs gestreckt: wächst zur Laubwand zusammen
					tmp.add_child(clump)
					if r.randf() < 0.35:   # Traube unter dem Laub
						tmp.add_child(Geometry.sphere(0.12, grape, Vector3(x + r.randf_range(-0.2, 0.2), 0.98, z), 1.5, 6, 4))
				z += r.randf_range(0.38, 0.5)
		_cache[key] = _merge(tmp)
	var mesh: Mesh = _cache[key]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 185.0
	var n := Node3D.new()
	n.add_child(mi)
	n.set_meta("pitch", true)
	return n


## Gestapelte Weinfässer auf einem Holzgestell.
static func barrels(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var wood := _m("barrel", Color("7a4e2c"))
	var hoop := Materials.shared("barrel_hoop", Color(0.25, 0.25, 0.27), 0.6, 0.5)
	var count := rng.randi_range(2, 4)
	for i in count:
		var b := Geometry.cylinder(0.55, 0.55, 1.2, wood, Vector3(-1.2 + 1.2 * float(i), 0.95, 0), 12)
		b.rotation_degrees = Vector3(90, 0, 0)
		n.add_child(b)
		for hz in [-0.4, 0.4]:
			var h := Geometry.cylinder(0.57, 0.57, 0.06, hoop, Vector3(-1.2 + 1.2 * float(i), 0.95, hz), 12)
			h.rotation_degrees = Vector3(90, 0, 0)
			n.add_child(h)
	if count >= 3:
		var top := Geometry.cylinder(0.55, 0.55, 1.2, wood, Vector3(-0.6, 1.95, 0), 12)
		top.rotation_degrees = Vector3(90, 0, 0)
		n.add_child(top)
	n.add_child(Geometry.box(Vector3(float(count) * 1.2 + 0.4, 0.3, 1.3), _m("barrel_rack", Color("4f3a28")), Vector3(-1.2 + 0.6 * float(count - 1), 0.35, 0)))
	Geometry.merge_static_children(n, true)
	return n


## Lesekisten voller Trauben am Feldrand.
static func crates(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var box := _m("crate", Color("b08a5a"))
	var grape := _m("grape_%d" % (rng.randi() % 2), [Color("4a2350"), Color("a5b04a")][rng.randi() % 2], 0.6)
	for i in rng.randi_range(3, 6):
		var p := Vector3(rng.randf_range(-1.2, 1.2), 0.55 + 0.5 * float(i / 3), rng.randf_range(-1.0, 1.0))
		n.add_child(Geometry.box(Vector3(0.7, 0.4, 0.5), box, p))
		n.add_child(Geometry.box(Vector3(0.6, 0.1, 0.42), grape, p + Vector3(0, 0.22, 0)))
	Geometry.merge_static_children(n)
	return n


## Wegkapelle: kleines weißes Haus mit Dachreiter und Glocke.
static func chapel() -> Node3D:
	var n := Node3D.new()
	var white := _m("chapel_w", Color("f0ebe0"))
	var roof := _m("chapel_r", Color("7a3a2a"), 0.8)
	n.add_child(Geometry.box(Vector3(3.6, 4.0, 5.0), white, Vector3(0, 1.5, 0)))
	for sz in [-1.0, 1.0]:
		var slab := Geometry.box(Vector3(2.9, 0.18, 5.4), roof, Vector3(sz * 1.0, 4.4, 0))
		slab.rotation_degrees = Vector3(0, 0, -45.0 * sz)
		n.add_child(slab)
	n.add_child(Geometry.box(Vector3(0.9, 1.4, 0.9), white, Vector3(0, 5.6, 1.6)))
	n.add_child(Geometry.cylinder(0.0, 0.75, 1.3, roof, Vector3(0, 6.95, 1.6), 4))
	n.add_child(Geometry.box(Vector3(1.0, 1.8, 0.1), _m("chapel_door", Color("5a3a24")), Vector3(0, 0.9, 2.53)))
	Geometry.merge_static_children(n, true)
	n.set_meta("hw", 2.5)
	n.set_meta("hd", 4.5)
	return n


## Laubhaufen am Boden (flach, bunt).
static func leaves(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	for k in rng.randi_range(3, 6):
		var c: Color = FOLIAGE[rng.randi() % FOLIAGE.size()]
		var s := Geometry.sphere(rng.randf_range(0.5, 1.0), _m("aleaf_%s" % c.to_html(false), c), Vector3(rng.randf_range(-1.5, 1.5), 0.3, rng.randf_range(-1.5, 1.5)), 0.25, 8, 4)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(s)
	Geometry.merge_static_children(n, true)
	return n
