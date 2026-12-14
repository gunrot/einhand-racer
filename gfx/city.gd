extends RefCounted
## Gebäude, Straßenrand, Kreuzungen, Lampen und Stadt-Requisiten.

const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Settings := preload("res://gfx/settings.gd")
const Vehicles := preload("res://gfx/vehicles.gd")

static var _cache := {}


## Gehweg mit Bordstein, durchgehenden Randlinien und gelegentlichem Zebrastreifen statt Zaun.
static func _city_roadside(n: Node3D, road_half: float, seg_len: float, idx: int) -> void:
	var l := seg_len + 0.6
	var nk := ("n" if Settings.night else "") + ("r" if Settings.rain else "")
	var kerb := Materials.shared("kerb" + nk, Color(0.45, 0.47, 0.58) if Settings.night else Color(0.78, 0.78, 0.80), 0.0, 0.9)
	var pavement := Materials.pavement(l)
	var line := Materials.shared("line", Color(0.80, 0.80, 0.77), 0.0, 0.8)
	# Gehweg und Zebrastreifen liegen in eigenen Gruppen: an einer Kreuzung (World.scroll) werden sie ausgeblendet.
	var sw := Node3D.new()
	for sx in [-1.0, 1.0]:
		sw.add_child(Geometry.box(Vector3(0.3, 0.2, l), kerb, Vector3(sx * (road_half + 1.65), 0.1, 0.0)))
		sw.add_child(Geometry.plane(Vector2(12.35, l), pavement, Vector3(sx * (road_half + 1.8 + 6.175), 0.2, 0.0)))
		n.add_child(Geometry.plane(Vector2(0.15, l), line, Vector3(sx * (road_half - 0.35), 0.03, 0.0)))
	Geometry.merge_static_children(sw)
	n.add_child(sw)
	n.set_meta("sidew", sw)
	if idx % 16 == 5:   # Zebrastreifen (ohne Ampel: Ampeln stehen nur an den Kreuzungen und haben dort eine Funktion)
		var zb := Node3D.new()
		for i in range(-7, 8):
			zb.add_child(Geometry.plane(Vector2(0.5, 4.0), line, Vector3(float(i), 0.035, 0.0)))
		Geometry.merge_static_children(zb, true)
		n.add_child(zb)
		n.set_meta("zebra", zb)
	var xn := _city_crossing(road_half, seg_len, idx)
	n.add_child(xn)
	n.set_meta("xing", xn)


## Kreuzung (Querstraße) für ein Straßenstück: Asphalt nach beiden Seiten, gestrichelte Mittellinie, Ampeln an den
## fernen Ecken. Bleibt verborgen, bis World.scroll das Stück an eine Kreuzung stellt.
static func _city_crossing(road_half: float, seg_len: float, idx: int) -> Node3D:
	var n := Node3D.new()
	var asph := Materials.road_asphalt(Constants.CITY_X_REACH / 2.0, seg_len, 3)
	var line := Materials.shared("line", Color(0.80, 0.80, 0.77), 0.0, 0.8)
	for sx in [-1.0, 1.0]:
		n.add_child(Geometry.plane(Vector2(Constants.CITY_X_REACH, seg_len), asph, Vector3(sx * (road_half + Constants.CITY_X_REACH * 0.5), 0.005, 0.0)))
		for j in 5:   # Mittellinie der Querstraße
			n.add_child(Geometry.plane(Vector2(3.0, 0.18), line, Vector3(sx * (road_half + 3.0 + 7.0 * float(j)), 0.015, 0.0)))
		_traffic_light(n, road_half, sx, true, -(seg_len * 0.5 + 0.8), true)   # Phase kommt von traffic_lights.gd
	Geometry.merge_static_children(n, true)   # auch die runden Ampellampen und Lichthöfe
	return Geometry._feature_finish(n)


static func _pbox(parent: Node3D, size: Vector3, m: Material, pos: Vector3) -> void:
	var b := Geometry.box(size, m, pos + Vector3(0.0, 0.5, 0.0))   # +0.5: Gehwegoberkante liegt über dem Knotenursprung
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(b)


## Geparktes Auto am Bordstein (Kulisse). Der Knoten sitzt 0,3 unter der Straße, das Auto wird darüber angehoben.
static func _parked_car(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var kinds := [0, 0, 1, 3, 3, 4]
	var pal := [Color(0.06, 0.06, 0.07), Color(0.62, 0.63, 0.66), Color(0.08, 0.12, 0.25), Color(0.35, 0.07, 0.09),
		Color(0.85, 0.30, 0.12), Color(0.15, 0.55, 0.60), Color(0.92, 0.88, 0.80), Color(0.30, 0.32, 0.55)]
	var car := Vehicles.build_car(int(kinds[rng.randi() % kinds.size()]), pal[rng.randi() % pal.size()], false, 0)
	car.position = Vector3(0, 0.3, 0)
	n.add_child(car)
	return n


## Ampel am Zebrastreifen: Mast auf dem Gehweg, Ausleger über die Fahrbahn, Signalkopf zum Fahrer.
## Signalkopf wie eine echte Ampel: dunkles Gehäuse mit weißem Kontrastrahmen, drei runde Lampen mit Schirmblenden.
## Die leuchtende Lampe hat satte Farbe (mäßige Emission, damit Rot nicht weiß überstrahlt) und einen weichen,
## farbigen Lichthof davor; die anderen Lampen sind dunkel getönt.
static func _traffic_light(n: Node3D, road_half: float, sx: float, green: bool, z0: float = 0.0, dynamic: bool = false) -> void:
	var metal := Materials.shared("lamp_pole", Color(0.30, 0.32, 0.35), 0.3, 0.5)
	var housing := Materials.shared("tl_head", Color(0.07, 0.075, 0.08), 0.2, 0.5)
	var frame := Materials.shared("tl_frame", Color(0.92, 0.92, 0.90), 0.0, 0.6)
	var px := sx * (road_half + 2.6)
	var hx := px - sx * 5.0
	var parts := [
		[Vector3(0.14, 4.2, 0.14), Vector3(px, 2.3, z0), metal],
		[Vector3(5.0, 0.10, 0.10), Vector3(px - sx * 2.5, 4.3, z0), metal],
		[Vector3(0.52, 1.20, 0.04), Vector3(hx, 3.72, z0 - 0.17), frame],      # weißer Rahmen hinter dem Kopf
		[Vector3(0.36, 1.04, 0.30), Vector3(hx, 3.72, z0), housing]]
	for p in parts:
		var b := Geometry.box(p[0], p[2], p[1])
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(b)
	var cols := [Color(1.0, 0.06, 0.03), Color(1.0, 0.62, 0.05), Color(0.05, 1.0, 0.35)]
	for i in 3:
		var on: bool = (i == 2 and green) or (i == 0 and not green)
		var y := 4.04 - 0.32 * float(i)
		var lamp_mat: Material = _tl_dyn_lamp(i, cols[i]) if dynamic else _tl_lamp_mat(i, cols[i], on)
		var lamp := Geometry.cylinder(0.105, 0.105, 0.04, lamp_mat, Vector3(hx, y, z0 + 0.16), 20)
		lamp.rotation.x = PI * 0.5
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(lamp)
		var visor := Geometry.box(Vector3(0.26, 0.02, 0.16), housing, Vector3(hx, y + 0.125, z0 + 0.23))   # Schirmblende
		visor.rotation.x = -0.18
		visor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(visor)
		if on or dynamic:   # weicher Lichthof um die leuchtende Lampe (Kreuzung: an/aus über set_light_state)
			var q := QuadMesh.new()
			q.size = Vector2(0.95, 0.95)
			var glow := MeshInstance3D.new()
			glow.mesh = q
			glow.material_override = _tl_dyn_glow(i, cols[i]) if dynamic else _tl_glow_mat(i, cols[i])
			glow.position = Vector3(hx, y, z0 + 0.172)   # knapp hinter der Linse: nur der Rand strahlt, die Lampe bleibt satt
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(glow)


## Kreuzungsampeln: gemeinsame Materialien je Lampe, umgeschaltet von traffic_lights.gd (immer nur eine Kreuzung
## ist in Sicht). state: 0 Grün, 1 Gelb, 2 Rot.
const TL_COLORS := [Color(1.0, 0.06, 0.03), Color(1.0, 0.62, 0.05), Color(0.05, 1.0, 0.35)]
static var light_state := 0


static func _tl_dyn_lamp(i: int, c: Color) -> StandardMaterial3D:
	var key := "tl_dyn_lamp_%d_%s" % [i, Settings.night]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.emission_enabled = true
		m.emission = c
		m.roughness = 0.2
		m.set_meta("lamp", i)
		_cache[key] = m
		_apply_lamp(m, i, _lamp_on(i, light_state))
	return _cache[key]


static func _tl_dyn_glow(i: int, c: Color) -> StandardMaterial3D:
	var key := "tl_dyn_glow_%d_%s" % [i, Settings.night]
	if not _cache.has(key):
		var m := _tl_glow_mat(i, c).duplicate() as StandardMaterial3D
		m.set_meta("glow", i)
		m.set_meta("alpha", m.albedo_color.a)
		_cache[key] = m
		_apply_glow(m, _lamp_on(i, light_state))
	return _cache[key]


static func _lamp_on(i: int, state: int) -> bool:
	return (state == 2 and i == 0) or (state == 1 and i == 1) or (state == 0 and i == 2)


static func _apply_lamp(m: StandardMaterial3D, i: int, on: bool) -> void:
	var c: Color = TL_COLORS[i]
	m.albedo_color = c.darkened(0.6) if on else c.darkened(0.82)
	m.emission_energy_multiplier = (0.5 if Settings.night else 1.4) if on else 0.0
	m.metallic_specular = 0.5 if on else 0.7


static func _apply_glow(m: StandardMaterial3D, on: bool) -> void:
	var c := m.albedo_color
	c.a = float(m.get_meta("alpha")) if on else 0.0
	m.albedo_color = c


## Alle Kreuzungsampeln auf eine Phase schalten.
static func set_light_state(state: int) -> void:
	light_state = state
	for key in _cache:
		var k := str(key)
		if k.begins_with("tl_dyn_lamp_"):
			var m: StandardMaterial3D = _cache[key]
			var i: int = m.get_meta("lamp")
			_apply_lamp(m, i, _lamp_on(i, state))
		elif k.begins_with("tl_dyn_glow_"):
			var g: StandardMaterial3D = _cache[key]
			_apply_glow(g, _lamp_on(int(g.get_meta("glow")), state))


static func _tl_lamp_mat(i: int, c: Color, on: bool) -> StandardMaterial3D:
	var key := "tl2_%d_%s_%s" % [i, "on" if on else "off", Settings.night]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	if on:
		m.albedo_color = c.darkened(0.6)   # das Licht kommt aus der Emission; beleuchtete Albedo würde es aufhellen
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.5 if Settings.night else 1.4   # niedrig: sonst bleicht der Tonemapper Rot zu Hautfarbe aus
		m.roughness = 0.3
	else:
		m.albedo_color = c.darkened(0.82)
		m.roughness = 0.15   # dunkles Glas glänzt leicht
		m.metallic_specular = 0.7
	_cache[key] = m
	return m


static func _tl_glow_mat(i: int, c: Color) -> StandardMaterial3D:
	var key := "tl2_glow_%d_%s" % [i, Settings.night]
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("tl_glow_tex"):
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 31.5
				var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.2)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		img.generate_mipmaps()
		_cache["tl_glow_tex"] = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _cache["tl_glow_tex"]
	m.albedo_color = Color(c.r, c.g, c.b, 0.8 if Settings.night else 0.4)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	_cache[key] = m
	return m


static func _prop_node(kind: String) -> Node3D:
	var n := Node3D.new()
	var metal := Materials.shared("prop_metal", Color(0.16, 0.17, 0.19), 0.3, 0.5)
	match kind:
		"bench":   # Rückenlehne zeigt von der Straße weg (-x)
			var wood := Materials.shared("prop_wood", Color(0.45, 0.30, 0.18), 0.0, 0.8)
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
			bm.material_override = Materials.shared("prop_bin", Color(0.14, 0.30, 0.20), 0.0, 0.7)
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
			hi.material_override = Materials.shared("prop_hydrant", Color(0.80, 0.10, 0.08), 0.0, 0.6)
			hi.position = Vector3(0, 0.85, 0)
			n.add_child(hi)
			_pbox(n, Vector3(0.40, 0.12, 0.12), Materials.shared("prop_hydrant", Color(0.80, 0.10, 0.08), 0.0, 0.6), Vector3(0, 0.95, 0))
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
			var wood2 := Materials.shared("prop_wood", Color(0.45, 0.30, 0.18), 0.0, 0.8)
			_pbox(n, Vector3(0.45, 0.06, 2.4), wood2, Vector3(-0.5, 0.5, 0))
			var ad := Materials.shared("prop_ad" + ("n" if Settings.night else ""), Color(1.0, 0.88, 0.62) if Settings.night else Color(0.92, 0.90, 0.86), 0.0, 0.5, 1.6 if Settings.night else 0.0)
			_pbox(n, Vector3(0.9, 1.7, 0.10), ad, Vector3(0.0, 1.1, 1.85))
			_pbox(n, Vector3(0.95, 0.15, 0.14), Materials.shared("prop_adbar", Color(0.85, 0.15, 0.12), 0.0, 0.5), Vector3(0.0, 2.0, 1.85))
	return n


## Eine Wand von p0 nach p1 (p1 liegt von außen gesehen rechts von p0), Uhrzeigersinn.
static func _bq(st: SurfaceTool, p0: Vector3, p1: Vector3, y0: float, y1: float, nrm: Vector3, u0: float, col: Color = Constants.C_WALL) -> void:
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
	_roofq(st, x0, x1, z0, z1, y1, Constants.C_ROOF, true)
	if opt.is_empty() or not opt.get("deco", false):
		return
	var r: RandomNumberGenerator = opt["r"]
	var near := y0 < 0.0   # Erdgeschoss-Block
	if near:
		# Sockelband über dem Erdgeschoss und Markisen über den Schaufenstern
		_abox(st, Vector3(cx, 3.15, cz), Vector3(w + 0.35, 0.3, d + 0.35), Constants.C_TRIM)
		for f in faces:
			var p0: Vector3 = f[0]
			var p1: Vector3 = f[1]
			var ln := (p1 - p0).length()
			var dir := (p1 - p0) / ln
			_fbox(st, p0, dir, f[2], ln * 0.5, 2.75, 0.65, ln * 0.7, 0.14, 1.3, Constants.C_AWN)
			_fbox(st, p0, dir, f[2], ln * 0.5, 1.1, 0.06, 1.45, 2.2, 0.10, Constants.C_METAL)
			for offset in [0.4, ln - 0.4]:
				_fbox(st, p0, dir, f[2], offset, 1.5, 0.10, 0.22, 3.0, 0.16, Constants.C_TRIM)
	if opt.get("cornice", true):
		_abox(st, Vector3(cx, y1 + 0.22, cz), Vector3(w + 0.7, 0.44, d + 0.7), Constants.C_TRIM)
		if opt.get("parapet", false):
			_abox(st, Vector3(cx, y1 + 0.84, cz + d * 0.5 + 0.22), Vector3(w + 0.7, 0.8, 0.26), Constants.C_TRIM)
			_abox(st, Vector3(cx, y1 + 0.84, cz - d * 0.5 - 0.22), Vector3(w + 0.7, 0.8, 0.26), Constants.C_TRIM)
			_abox(st, Vector3(cx + w * 0.5 + 0.22, y1 + 0.84, cz), Vector3(0.26, 0.8, d + 0.2), Constants.C_TRIM)
			_abox(st, Vector3(cx - w * 0.5 - 0.22, y1 + 0.84, cz), Vector3(0.26, 0.8, d + 0.2), Constants.C_TRIM)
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
						_fbox(st, p0b, dirb, f[2], tc, yy + 0.08, 0.5, 1.9, 0.16, 1.0, Constants.C_TRIM)
						_fbox(st, p0b, dirb, f[2], tc, yy + 1.05, 0.97, 1.9, 0.07, 0.06, Constants.C_METAL)
						_fbox(st, p0b, dirb, f[2], tc, yy + 0.55, 0.97, 1.9, 0.05, 0.05, Constants.C_METAL)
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
		_abox(st, Vector3(cx + w * 0.18, ry + 1.4, cz - d * 0.12), Vector3(w * 0.28, 2.8, d * 0.26), Constants.C_TRIM)
		for i in 2:
			_abox(st, Vector3(cx + r.randf_range(-0.3, 0.3) * w, ry + 0.45, cz + r.randf_range(0.1, 0.35) * d), Vector3(1.6, 0.9, 1.1), Constants.C_TRIM)
		if r.randf() < 0.6:
			_abox(st, Vector3(cx - w * 0.25, ry + 2.0, cz + d * 0.15), Vector3(1.8, 1.7, 1.8), Constants.C_METAL)
			_abox(st, Vector3(cx - w * 0.25, ry + 0.6, cz + d * 0.15), Vector3(0.2, 1.2, 0.2), Constants.C_METAL)
		_abox(st, Vector3(cx - w * 0.35, ry + 3.5, cz - d * 0.3), Vector3(0.14, 7.0, 0.14), Constants.C_METAL)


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
				_abox(st, Vector3(0.0, h3 + 5.0, 0.0), Vector3(0.3, 9.0, 0.3), Constants.C_METAL)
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
					_abox(st, Vector3(0.0, yb, 0.0), Vector3(w + 0.3, 0.28, d + 0.3), Constants.C_TRIM)
					yb += 12.0
				_abox(st, Vector3(0.0, h + 0.2, 0.0), Vector3(w + 1.6, 0.4, d + 1.6), Constants.C_TRIM)
				_abox(st, Vector3(w * 0.15, h + 1.6, d * 0.1), Vector3(w * 0.35, 2.4, d * 0.3), Constants.C_TRIM)
				_abox(st, Vector3(-w * 0.3, h + 4.0, -d * 0.3), Vector3(0.14, 7.0, 0.14), Constants.C_METAL)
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


## Nasser Lichtfleck unter der Laterne: kräftiger als der trockene, er wird zum langen Reflex gestreckt.
static func _wet_pool_mat() -> StandardMaterial3D:
	if not _cache.has("lamp_pool_wet"):
		var m: StandardMaterial3D = (_cache["lamp_pool"] as StandardMaterial3D).duplicate()
		m.albedo_color = Color(1.0, 0.80, 0.50, 0.95)
		_cache["lamp_pool_wet"] = m
	return _cache["lamp_pool_wet"]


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
	var pole_mat := Materials.shared("lamp_pole", Color(0.30, 0.32, 0.35), 0.3, 0.5)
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
	var hkey := "lamp_head" + ("n" if Settings.lamps_on() else "")
	if not _cache.has(hkey):
		var hmat := Materials.mat(Color(0.88, 0.88, 0.82), 0.0, 0.5)
		if Settings.lamps_on():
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
	if Settings.lamps_on():   # heller Fleck auf der Straße unter der Lampe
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
		if Settings.rain:   # nasse Straße: der Lichtfleck zieht sich als langer Reflex zur Kamera hin
			pool.scale = Vector3(0.45, 2.6, 1.0)
			pool.material_override = _wet_pool_mat()
			pool.position.z += 9.0
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(pool)
	return n


## Asymmetric, layered crowns replace the single round primitive; mesh variants stay shared.
static func _city_tree(rng: RandomNumberGenerator) -> Node3D:
	var variant := rng.randi() % 4
	var key := "street_tree_%d" % variant
	if not _cache.has(key):
		var mb := Geometry.MB.new()
		var leaves := Geometry.MB.new()
		var noise := Geometry._noise(870 + variant)
		var bark := Color("655445")
		Geometry._tube(mb, Vector3(0, -0.15, 0), Vector3(0.08, 3.4, 0), 0.18, 0.07, bark, 7)
		for i in 5:
			var angle := float(i) * 2.4 + variant
			var center := Vector3(cos(angle) * 0.65, 3.5 + float(i % 3) * 0.4, sin(angle) * 0.65)
			Geometry._tube(mb, Vector3(0, 2.0, 0), center, 0.07, 0.025, bark, 5)
			Geometry._blob(leaves, center, 0.95, 0.85, 0.20, Color("839873"), Color("3f6251"), noise, 5, 8, true)
		var mesh := mb.build()
		mesh.surface_set_material(0, Materials._wood_mat())
		var canopy := leaves.build()
		canopy.surface_set_material(0, Materials._lp_mat())
		_cache[key] = Geometry._merge_meshes([[mesh, Transform3D.IDENTITY], [canopy, Transform3D.IDENTITY]])
	var n := Node3D.new()
	var tree := MeshInstance3D.new()
	tree.mesh = _cache[key]
	n.add_child(tree)
	n.scale = Vector3.ONE * rng.randf_range(0.9, 1.25)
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
	mi.material_override = Materials._city_mat(int(e[3]), float(e[4]))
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
		mi.material_override = Materials._city_mat(int(e[3]), float(e[4]))
		mi.position = Vector3(x, 0.0, -r.randf_range(380.0, 600.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		x += float(e[1]) + r.randf_range(2.0, 36.0)
