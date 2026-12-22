extends RefCounted
## Straßenstücke, Alpenbauwerke, Brücken, See und Ufer.

const Biomes := preload("res://gfx/biomes.gd")
const Town := preload("res://gfx/town.gd")
const Coast := preload("res://gfx/coast.gd")
const City := preload("res://gfx/city.gd")
const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Landscape := preload("res://gfx/landscape.gd")
const Materials := preload("res://gfx/materials.gd")
const Settings := preload("res://gfx/settings.gd")
const Cfg := preload("res://cfg.gd")

static var _cache := {}


# ---------------------------------------------------------------- Straße
static func make_ground_piece(seg_len: float, idx: int) -> Node3D:
	var n := Node3D.new()
	var tint: Color = Biomes.style(Settings.biome)["ground"]
	# Bei Sky3D (dünner Nebel) darf man den Rand des Bodens nicht sehen: sonst steht links und rechts eine Kante
	# über der tiefen Grundfläche. Die eigene Umgebung versteckt sie im Nebel.
	var w := 1400.0 if Settings.sky3d else 160.0
	if Settings.biome == 4:   # Alpen: die Wiese fällt unter der Brücke weg (dort liegt der See); davor und dahinter eine Böschung
		var wc := minf(Constants.LAKE_HALF, w * 0.5 - 10.0)
		var wo := w * 0.5 - wc
		var mc := Materials.grass_mat("grass%d_w%d" % [idx % 2, int(wc * 2.0)], tint, Vector2(wc * 2.0 / 6.0, (seg_len + 0.6) / 6.0))
		var mo := Materials.grass_mat("grass%d_w%d" % [idx % 2, int(wo)], tint, Vector2(wo / 6.0, (seg_len + 0.6) / 6.0))
		var centre := Geometry.plane(Vector2(wc * 2.0, seg_len + 0.6), mc, Vector3(0, -0.34, 0))
		n.add_child(centre)
		n.add_child(Geometry.plane(Vector2(wo, seg_len + 0.6), mo, Vector3(-(wc + wo * 0.5), -0.34, 0)))
		n.add_child(Geometry.plane(Vector2(wo, seg_len + 0.6), mo, Vector3(wc + wo * 0.5, -0.34, 0)))
		n.set_meta("centre", centre)
		_add_grass_verge(centre, seg_len, idx, Vector3(0, -0.34, 0))   # liegt auf der Mitte: fällt mit ihr am See weg
		return n
	var m := Materials.grass_mat("grass%d_w%d" % [idx % 2, int(w)], tint, Vector2(w / 6.0, (seg_len + 0.6) / 6.0))
	n.add_child(Geometry.plane(Vector2(w, seg_len + 0.6), m, Vector3(0, -0.34, 0)))
	if Settings.biome in GRASS_VERGE_BIOMES:
		_add_grass_verge(n, seg_len, idx, Vector3(0, -0.34, 0))
	return n


## Umgebungen mit Grasstreifen neben der Straße (Wald, Alpen, Dorf, Herbst).
const GRASS_VERGE_BIOMES := [0, 4, 5, 8]
const VERGE_ROAD_HALF := 7.5   # halbe Fahrbahnbreite (main.gd ROAD_HALF)


## Hohes Gras links und rechts neben dem Schotterrand, als Kind des Bodenstücks (folgt Höhe und Neigung,
## verschwindet mit dem Boden an Brücken). Vier Varianten je Seite.
static func _add_grass_verge(parent: Node3D, seg_len: float, idx: int, offset: Vector3) -> void:
	var dens := clampf(Cfg.f("plant_density"), 0.3, 1.0)
	for side in [-1.0, 1.0]:
		var x0: float = side * (VERGE_ROAD_HALF + 3.7)
		var x1: float = side * (VERGE_ROAD_HALF + 3.7 + 6.5 * dens)
		var mi := MeshInstance3D.new()
		mi.mesh = Landscape.grass_verge_mesh(4100 + (idx % 4) * 7 + (1 if side > 0.0 else 0), x0, x1, seg_len + 0.6)
		mi.position = offset
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 120.0
		mi.visibility_range_end_margin = 20.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(mi)


## Straßenstück: die vielen einfachen Teile (Fahrbahn, Linien, Schotter, Zaun) werden zu wenigen Meshes verschmolzen.
static func make_road_piece(seg_len: float, road_half: float, idx: int) -> Node3D:
	var n := _build_road_piece(seg_len, road_half, idx)
	Geometry.merge_static_children(n)
	return n


static func _build_road_piece(seg_len: float, road_half: float, idx: int) -> Node3D:
	var n := Node3D.new()
	var l := seg_len + 0.6
	var asphalt := Materials.road_asphalt(road_half, l)
	n.add_child(Geometry.plane(Vector2(road_half * 2.0, l), asphalt, Vector3(0, 0.0, 0)))
	# Abgenutzte Spuren: dunkle Reifenspuren in jeder Fahrspur
	n.add_child(Geometry.plane(Vector2(road_half * 2.0, l), Materials._wear_mat(l), Vector3(0, 0.012, 0)))
	if Settings.rain and idx % 3 == 0:   # Pfützen
		var pr := RandomNumberGenerator.new()
		pr.seed = idx * 17 + 3
		for k in 2:
			n.add_child(Geometry.plane(Vector2(pr.randf_range(2.0, 4.5), pr.randf_range(3.0, 6.5)), Materials._puddle_mat(),
					Vector3(pr.randf_range(-road_half + 2.0, road_half - 2.0), 0.02, pr.randf_range(-1.0, 1.0))))
	# Schotterstreifen neben der Straße
	var roadside := n
	if Settings.biome == 4:
		roadside = Node3D.new()
		n.add_child(roadside)
		n.set_meta("roadside", roadside)
	var shoulder_width := 1.5 if Settings.biome in [3, 6] else 3.6
	for sx in [-1.0, 1.0]:
		var center: float = sx * (road_half + (0.75 if Settings.biome in [3, 6] else 1.15))
		var shoulder := Geometry.plane(Vector2(shoulder_width, l), Materials.road_shoulder(l), Vector3(center, 0.006, 0))
		if sx < 0.0:
			shoulder.rotation.y = PI
		roadside.add_child(shoulder)
	# Randlinien und Mittelstreifen
	var line := Materials.shared("line", Color(0.80, 0.80, 0.77), 0.0, 0.8)
	for sx in [-1.0, 1.0]:
		var ex: float = sx * (road_half - 0.3)
		if Settings.biome == 4:
			n.add_child(Geometry.plane(Vector2(0.22, l), line, Vector3(ex, 0.03, 0)))
		var dx: float = sx * road_half / 3.0
		if Settings.biome == 1:
			var yel := Materials.shared("yellow_line", Color(0.95, 0.72, 0.16), 0.0, 0.7)
			for off in [-0.16, 0.16]:
				n.add_child(Geometry.plane(Vector2(0.13, l), yel, Vector3(dx + float(off), 0.03, 0)))
		else:
			n.add_child(Geometry.plane(Vector2(0.18, 3.0), line, Vector3(dx, 0.03, 0)))
	# Rot-weiße Randsteine (Rumble-Strips)
	if not _cache.has("rumble"):
		var rm := StandardMaterial3D.new()
		rm.albedo_texture = Materials._rumble_texture()
		rm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		rm.uv1_scale = Vector3(1.0, seg_len / 4.0, 1.0)
		rm.roughness = 0.6
		_cache["rumble"] = rm
	var rumble: StandardMaterial3D = _cache["rumble"]
	for sx in [-1.0, 1.0]:
		var rx: float = sx * (road_half + 0.3)
		if false:
			n.add_child(Geometry.plane(Vector2(0.6, seg_len), rumble, Vector3(rx, 0.025, 0)))
	if Settings.biome == 4:   # Alpen: Leitplanke und weiße Leitpfosten
		var steel := Materials.shared("guardrail", Color(0.66, 0.68, 0.70), 0.5, 0.5)
		var gpost := Materials.shared("gr_post", Color(0.45, 0.46, 0.48), 0.3, 0.6)
		var delin := Materials.shared("delineator", Color(0.95, 0.95, 0.92), 0.0, 0.6)
		var dband := Materials.shared("delineator_band", Color(0.08, 0.08, 0.09), 0.0, 0.6)
		for sx in [-1.0, 1.0]:
			var gx3: float = sx * (road_half + 1.5)
			roadside.add_child(Geometry.box(Vector3(0.05, 0.30, seg_len + 0.05), steel, Vector3(gx3, 0.62, 0)))
			for pz in [-3.0, -1.0, 1.0, 3.0]:
				roadside.add_child(Geometry.box(Vector3(0.10, 0.9, 0.10), gpost, Vector3(gx3 + sx * 0.08, 0.35, pz)))
			roadside.add_child(Geometry.box(Vector3(0.12, 1.0, 0.12), delin, Vector3(gx3 + sx * 0.7, 0.5, 2.0)))
			roadside.add_child(Geometry.box(Vector3(0.13, 0.18, 0.13), dband, Vector3(gx3 + sx * 0.7, 0.75, 2.0)))
		Geometry.merge_static_children(roadside)
		var hills := Landscape.make_hill_pair(l, idx)
		for hnode in hills:
			n.add_child(hnode)
		n.set_meta("hills", hills)
		n.set_meta("feat", _alpine_feature_nodes(n, road_half, seg_len))
		return n
	if Settings.biome == 3:   # Stadt: Gehweg statt Zaun
		City._city_roadside(n, road_half, seg_len, idx)
		return n
	if Settings.biome == 6:   # Kleinstadt: Bordstein und Pflaster-Gehweg
		Town.roadside(n, road_half, seg_len)
		return n
	if Settings.biome == 7:   # Küste: Mauer zur Meerseite, Leitpfosten zur Landseite
		Coast.roadside(n, road_half, seg_len)
		return n
	# Holzzaun: zwei Latten zwischen Pfosten (Wald: dunkles Braun, Wüste: ausgebleichtes Holz)
	var wood := Materials.shared("fence_wood_%d%s" % [Settings.biome, "n" if Settings.night else ""], (Color(0.46, 0.40, 0.44) if Settings.night else (Color(0.36, 0.22, 0.15) if Settings.biome == 0 else (Color(0.52, 0.40, 0.30) if Settings.biome == 1 else (Color(0.50, 0.53, 0.57) if Settings.biome == 3 else Color(0.40, 0.31, 0.26))))), 0.0, 0.85)
	for sx in [-1.0, 1.0]:
		var gx2: float = sx * (road_half + 1.7)
		for ry in [0.38, 0.78]:
			n.add_child(Geometry.box(Vector3(0.07, 0.11, seg_len + 0.05), wood, Vector3(gx2, ry, 0)))
		for pz in [-3.0, -1.0, 1.0, 3.0]:
			n.add_child(Geometry.box(Vector3(0.13, 1.20, 0.13), wood, Vector3(gx2 + sx * 0.08, 0.28, pz)))
		if Settings.biome == 2:   # Schneehauben auf Latten und Pfosten
			var cap := Materials.shared("snow_cap", Color(0.95, 0.97, 1.0), 0.0, 0.9)
			for ry2 in [0.44, 0.84]:
				n.add_child(Geometry.box(Vector3(0.10, 0.05, seg_len + 0.05), cap, Vector3(gx2, ry2, 0)))
			for pz2 in [-3.0, -1.0, 1.0, 3.0]:
				n.add_child(Geometry.box(Vector3(0.17, 0.07, 0.17), cap, Vector3(gx2 + sx * 0.08, 0.90, pz2)))
	return n


## Tunnelportal an der Kante z = 0 des Knotens, Blickrichtung +z: Rahmen über der Öffnung und gestufte Stirnflächen.
static func _tunnel_portal(sl: float) -> Node3D:
	var conc := Materials.infrastructure(Color("a3aaa5"))
	var rock := Materials._rock_mat("portal", Color(1.12, 1.14, 1.10), 3.0)
	var n := Node3D.new()
	for sx in [-1.0, 1.0]:
		n.add_child(Geometry.box(Vector3(1.6, Constants.TUN_H + 1.2, 1.0), conc, Vector3(sx * (Constants.TUN_HALF + 0.6), (Constants.TUN_H + 1.2) * 0.5 - 0.3, 0.0)))
		var xs := [11.6, 15.0, 18.4]
		var hs := [5.8, 4.8, 3.8]
		for i in 3:
			n.add_child(Geometry.box(Vector3(3.4, float(hs[i]), 0.6), rock, Vector3(sx * float(xs[i]), float(hs[i]) * 0.5 - 0.3, -0.3)))
	n.add_child(Geometry.box(Vector3(2.0 * (Constants.TUN_HALF + 0.6) + 1.6, 1.3, 1.0), conc, Vector3(0.0, Constants.TUN_H + 0.7, 0.0)))
	var marker := Materials.shared("portal_marker", Color("d8b679"), 0.05, 0.8, 0.2)
	for side in [-1.0, 1.0]:
		n.add_child(Geometry.box(Vector3(0.12, 2.0, 0.04), marker, Vector3(side * (Constants.TUN_HALF + 0.1), 1.5, 0.53)))
	return Geometry._feature_finish(n)


## Erzeugt Tunnelstück, Portale und Brückenstück für ein Straßenstück (alle verborgen) und gibt sie zurück.
static func _alpine_feature_nodes(n: Node3D, road_half: float, seg_len: float) -> Dictionary:
	var sl := seg_len + 0.04
	var conc := Materials.infrastructure()
	var earth := Materials.shared("tunnel_earth", Color(0.30, 0.46, 0.16), 0.0, 0.95)
	var lamp := Materials.shared("tunnel_lamp", Color("e4e8dc"), 0.0, 0.65, 0.8)
	var stripe := Materials.shared("tunnel_stripe", Color("d8b679"), 0.0, 0.8, 0.15)
	# Tunnelstück
	var tun := Node3D.new()
	var wall_h := Constants.TUN_H + 0.9
	var wall_m := Materials.infrastructure(Color("737f81"))
	wall_m.emission_enabled = true
	wall_m.emission = Color(0.10, 0.12, 0.13)
	wall_m.emission_energy_multiplier = 1.0
	for sx in [-1.0, 1.0]:
		tun.add_child(Geometry.box(Vector3(0.8, wall_h, sl), wall_m, Vector3(sx * (Constants.TUN_HALF + 0.4), wall_h * 0.5 - 0.3, 0.0)))
		var lp := Geometry.box(Vector3(0.4, 0.1, 3.0), lamp, Vector3(sx * 3.4, Constants.TUN_H - 0.05, 0.0))
		lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tun.add_child(lp)
		var st := Geometry.box(Vector3(0.06, 0.10, sl), stripe, Vector3(sx * (Constants.TUN_HALF - 0.03), 0.9, 0.0))
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tun.add_child(st)
	var ceil_m := Materials.infrastructure(Color("566367"))
	ceil_m.emission_enabled = true   # Tunnelbeleuchtung: sonst scheint das grüne Bodenlicht von unten durch
	ceil_m.emission = Color(0.12, 0.14, 0.15)
	ceil_m.emission_energy_multiplier = 1.0
	tun.add_child(Geometry.box(Vector3(2.0 * (Constants.TUN_HALF + 0.8), 0.6, sl), ceil_m, Vector3(0.0, Constants.TUN_H + 0.3, 0.0)))
	Geometry._feature_finish(tun)
	n.add_child(tun)
	var mound := MeshInstance3D.new()   # Berg über dem Tunnel (Höhe je Ende per Instanz-Uniform wie bei den Hängen)
	mound.mesh = _mound_mesh(sl)
	mound.material_override = Materials._mound_mat()
	mound.visibility_range_end = Constants.FEAT_FADE_END
	mound.visibility_range_end_margin = 20.0
	mound.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mound.visible = false
	n.add_child(mound)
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
	brg.add_child(Geometry.box(Vector3(2.0 * bw, 0.65, sl), conc, Vector3(0.0, -0.70, 0.0)))
	for side in [-1.0, 1.0]:
		brg.add_child(Geometry.box(Vector3(0.65, 1.0, sl), conc, Vector3(side * 5.2, -1.45, 0.0)))
	for sx in [-1.0, 1.0]:
		brg.add_child(Geometry.box(Vector3(1.9, 0.12, sl), conc, Vector3(sx * (road_half + 0.95), -0.05, 0.0)))
		brg.add_child(Geometry.box(Vector3(0.44, 0.48, sl), conc, Vector3(sx * (bw - 0.2), 0.08, 0.0)))
	var coping := Materials.shared("bridge_coping", Color("536166"), 0.5, 0.48)
	var reflector := Materials.shared("bridge_reflector", Color("c5d9d8"), 0.05, 0.65, 0.25)
	for side in [-1.0, 1.0]:
		for height in [0.58, 0.95]:
			brg.add_child(Geometry.box(Vector3(0.075, 0.065, sl), coping, Vector3(side * (bw - 0.2), height, 0)))
		for z in [-seg_len * 0.25, seg_len * 0.25]:
			brg.add_child(Geometry.box(Vector3(0.09, 0.72, 0.09), coping, Vector3(side * (bw - 0.2), 0.61, z)))
		brg.add_child(Geometry.box(Vector3(0.04, 0.12, 0.30), reflector, Vector3(side * (bw - 0.45), 0.62, 0)))
	Geometry._feature_finish(brg)
	# Projecting the broad deck onto the sloped basin produces near-black
	# rectangular panels at the abutments. Keep its lighting, omit this shadow.
	for child in brg.get_children():
		if child is GeometryInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(brg)
	var cap_in := _mound_cap(pin)    # Stirnseite des Bergs an den Portalen (nur dort, nicht zwischen den Stücken)
	var cap_out := _mound_cap(pout)
	return {"tun": tun, "mound": mound, "pin": pin, "pout": pout, "pin_cap": cap_in, "pout_cap": cap_out, "brg": brg}


static func _mound_col(h: float, jit: float) -> Color:
	var c: Color
	# unten Wiese, darüber Fels, ganz oben Schnee wie die Berge ringsum
	if h < 10.0:
		c = Color(0.10, 0.22, 0.05)
	elif h < 26.0:
		c = Color(0.10, 0.22, 0.05).lerp(Color(0.29, 0.31, 0.29), clampf((h - 10.0) / 16.0, 0.0, 1.0))
	elif h < 36.0:
		c = Color(0.29, 0.31, 0.29).lerp(Color(0.86, 0.89, 0.96), clampf((h - 26.0) / 10.0, 0.0, 1.0))
	else:
		c = Color(0.86, 0.89, 0.96) * (0.90 + 0.10 * jit)
	return Color(c.r, c.g, c.b, 1.0)


## Ganzer Querschnitt des Bergs von links unten über den Scheitel nach rechts unten: [xs, ys].
static func _mound_profile() -> Array:
	var xs: Array = []
	var ys: Array = []
	for i in Constants.MOUND_HX.size():   # linke Hälfte: von außen (-38) zur Mitte (0)
		xs.append(-float(Constants.MOUND_HX[i]))
		ys.append(float(Constants.MOUND_HY[i]))
	for i in range(Constants.MOUND_HX.size() - 2, -1, -1):   # rechte Hälfte: von der Mitte nach außen
		xs.append(float(Constants.MOUND_HX[i]))
		ys.append(float(Constants.MOUND_HY[i]))
	return [xs, ys]


## Berg über dem Tunnel: ein Querschnitt (Bogen von Hang zu Hang) entlang eines Straßenstücks, mit Stirnflächen.
## Alpha der Vertexfarbe 0 = Punkt wird von HILL_SHADER nicht in der Höhe skaliert.
static func _mound_mesh(l: float) -> ArrayMesh:
	if _cache.has("mound_mesh_%d" % int(l * 100.0)):
		return _cache["mound_mesh_%d" % int(l * 100.0)]
	var prof := _mound_profile()
	var xs: Array = prof[0]
	var ys: Array = prof[1]
	var hl := l * 0.5
	var tris: Array = []   # [a, b, c, ca, cb, cc, normal]
	for i in range(xs.size() - 1):
		var a0 := Vector3(xs[i], ys[i], -hl)
		var a1 := Vector3(xs[i], ys[i], hl)
		var b0 := Vector3(xs[i + 1], ys[i + 1], -hl)
		var b1 := Vector3(xs[i + 1], ys[i + 1], hl)
		var cl := _mound_col(0.5 * (float(ys[i]) + float(ys[i + 1])), float(i % 2))
		var nrm := (b0 - a0).cross(a1 - a0).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		tris.append([a0, b0, b1, cl, cl, cl, nrm])
		tris.append([a0, b1, a1, cl, cl, cl, nrm])
	var mesh := Geometry._mesh_from_tris(tris)
	_cache["mound_mesh_%d" % int(l * 100.0)] = mesh
	return mesh


## Uferböschungen des Sees an einem Wiesenstück (nach Bedarf einzeln sichtbar): vorn, hinten, links, rechts.
static func _lake_banks(gr: Node3D, wc: float, seg_len: float, cliff: Material, index: int = 0) -> Dictionary:
	var y0 := -0.38   # Oberfläche der Wiese
	var edge := seg_len * 0.5 + 0.4
	var out := {}
	var defs := {
		"far": [Vector3(0.0, y0, -edge), Vector3(0.0, 0.0, -1.0), 2.0 * wc, 0],
		"near": [Vector3(0.0, y0, edge), Vector3(0.0, 0.0, 1.0), 2.0 * wc, 0],
		"left": [Vector3(-wc - 0.1, y0, 0.0), Vector3(1.0, 0.0, 0.0), seg_len, 1],
		"right": [Vector3(wc + 0.1, y0, 0.0), Vector3(-1.0, 0.0, 0.0), seg_len, 1],
	}
	for k in defs:
		var d: Array = defs[k]
		var holder := Node3D.new()
		var sb := _lake_bank_surface(cliff, d[0], d[1], d[2], index if int(d[3]) == 1 else 0)
		sb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # sonst werfen die Stoßkanten der Stücke dunkle Linien auf die Böschung
		holder.add_child(sb)
		var across := Vector3((d[1] as Vector3).z, 0, -(d[1] as Vector3).x)
		var rng := RandomNumberGenerator.new()
		rng.seed = index * 1297 + String(k).hash()
		var rocks := 8 if float(d[2]) > 50.0 else 2
		for i in rocks:
			var t := (float(i) + rng.randf_range(0.1, 0.9)) / float(rocks) - 0.5
			var depth := rng.randf_range(10.0, 43.0)
			var position: Vector3 = (d[0] as Vector3) + across * (t * float(d[2]) * 0.93) + (d[1] as Vector3) * depth + Vector3(0, -0.5 - depth * 0.14, 0)
			if absf(position.x) < 14.0: continue
			var rock := Geometry.sphere(1.0, cliff, position, 1.0, 9, 5)
			rock.scale = Vector3(rng.randf_range(0.6, 2.3), rng.randf_range(0.25, 0.65), rng.randf_range(0.7, 1.8))
			rock.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-PI, PI), rng.randf_range(-0.2, 0.2))
			rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(rock)
		Geometry.merge_static_children(holder, true)
		Geometry._feature_finish(holder)
		gr.add_child(holder)
		out[k] = holder
	return out

## Broad gravel shallows with low relief and an irregular waterline.
static func _lake_bank_surface(material: Material, start: Vector3, direction: Vector3, width: float, variation: int = 0) -> MeshInstance3D:
	var across := Vector3(direction.z, 0, -direction.x)
	var builder := Geometry.MB.new()
	var rows := []
	var colors := []
	var sections := [[0.0, 0.0], [10.0, -0.7], [23.0, -2.5], [37.0, -5.0], [51.0, -8.0], [64.0, -12.0]]
	var steps := maxi(6, int(ceil(width / 1.5)))
	var noise := FastNoiseLite.new()
	noise.seed = 742 + variation * 131
	noise.frequency = 0.035
	for section in sections:
		var row := []
		var tint := []
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			# Leave an open lake between the two approach shores. The lateral
			# banks have room for a wider beach than the short bridge approaches.
			var depth: float = float(section[0]) * (0.5 if absf(direction.z) > 0.5 else 1.0)
			var coarse := noise.get_noise_2d(t * width, 0.0)
			var detail := noise.get_noise_2d(t * width * 2.3, depth * 1.7)
			var envelope := sin(t * PI) * minf(depth / 5.0, 1.0)
			var shift := (coarse * 6.0 + detail * 0.8) * envelope
			var relief := (coarse * 0.5 + detail * 0.15) * envelope
			if depth == 0.0:
				shift = -maxf(0.0, 1.5 + coarse * 2.0) * sin(t * PI)
				relief = maxf(0.0, 0.15 + coarse * 0.4 + detail * 0.15) * sin(t * PI)
			# Side pieces share a level profile. Broad world-space curves in the
			# material cross their joins without restarting a scallop every segment.
			if absf(direction.x) > 0.5:
				shift = 0.0
				relief = 0.0
			# Transverse banks run beneath both bridge approaches. Keep their
			# raised terrain outside the road and shoulders, including triangle edges.
			var local_x := (start + across * ((t - 0.5) * width)).x
			var clearance := smoothstep(14.0, 24.0, absf(local_x))
			relief *= clearance
			shift *= clearance
			row.append(start + across * ((t - 0.5) * width) + direction * (depth + shift) + Vector3(0, float(section[1]) + relief, 0))
			var damp := smoothstep(5.0, 8.0, -float(section[1]))
			var stone := Color(0.78, 0.72, 0.59).lerp(Color(0.47, 0.48, 0.38), clampf(coarse * 1.5 + 0.5, 0, 1))
			var vegetation := (1.0 - smoothstep(4.0, 28.0, float(section[0]))) * clampf(0.8 + coarse + detail, 0.0, 1.0)
			stone = stone.lerp(Color(0.43, 0.53, 0.28), vegetation)
			tint.append(stone.lerp(Color(0.30, 0.38, 0.34), damp))
		rows.append(row)
		colors.append(tint)
	builder.add_grid(rows, colors, false, false, start + direction * 10.0 - Vector3(0, 30, 0))
	var node := MeshInstance3D.new()
	node.mesh = builder.build()
	node.material_override = material
	return node


## Stirnseite des Bergs (liegt bei z = 0, schaut nach +z): seitlich des Tunnels bis zum Boden, über der Öffnung nur
## bis zu deren Oberkante. Alpha 0 der Vertexfarbe: HILL_SHADER skaliert diesen Rand nicht in der Höhe.
static func _mound_cap_mesh() -> ArrayMesh:
	if _cache.has("mound_cap_mesh"):
		return _cache["mound_cap_mesh"]
	var prof := _mound_profile()
	var xs: Array = prof[0]
	var ys: Array = prof[1]
	var tris: Array = []
	var e := 1.0
	var z := 0.0
	var cc := _mound_col(20.0, 0.5)
	var cap := Color(cc.r, cc.g, cc.b, 1.0)
	var cap_fix := Color(cc.r, cc.g, cc.b, 0.0)
	if true:
		var cn := Vector3(0.0, 0.0, e)
		for i in range(xs.size() - 1):
			var xa: float = xs[i]
			var xb: float = xs[i + 1]
			var pa := Vector3(xa, ys[i], z)
			var pb := Vector3(xb, ys[i + 1], z)
			if xb <= -9.39 or xa >= 9.39:   # seitlich des Tunnels: bis zum Boden
				var qa := Vector3(xa, -1.0, z)
				var qb := Vector3(xb, -1.0, z)
				tris.append([pa, pb, qb, cap, cap, cap, cn])
				tris.append([pa, qb, qa, cap, cap, cap, cn])
			else:   # über der Öffnung: nur bis zur Oberkante der Öffnung
				var qa2 := Vector3(xa, Constants.MOUND_OPEN_Y, z)
				var qb2 := Vector3(xb, Constants.MOUND_OPEN_Y, z)
				tris.append([pa, pb, qb2, cap, cap, cap_fix, cn])
				tris.append([pa, qb2, qa2, cap, cap_fix, cap_fix, cn])
	var mesh := Geometry._mesh_from_tris(tris)
	_cache["mound_cap_mesh"] = mesh
	return mesh


## Hängt die Stirnseite des Bergs an ein Portal (sichtbar, wenn das Portal es ist); gibt sie zurück.
static func _mound_cap(portal: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mound_cap_mesh()
	mi.material_override = Materials._mound_mat()
	mi.visibility_range_end = Constants.FEAT_FADE_END
	mi.visibility_range_end_margin = 20.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	portal.add_child(mi)
	return mi


## Brückenpfeiler: zwei Säulen mit Querträger, hängen von der Fahrbahn bis tief unter die Grundfläche.
static func make_pier() -> Node3D:
	var conc := Materials.infrastructure()
	var n := Node3D.new()
	for sx in [-1.0, 1.0]:
		n.add_child(Geometry.cylinder(0.65, 0.90, 90.0, conc, Vector3(sx * 5.2, -46.0, 0.0), 12))
		n.add_child(Geometry.box(Vector3(2.4, 0.65, 2.4), conc, Vector3(sx * 5.2, -7.2, 0)))
	n.add_child(Geometry.box(Vector3(12.0, 0.8, 2.0), conc, Vector3(0.0, -1.2, 0.0)))
	Geometry.merge_static_children(n, true)
	for child in n.get_children():
		if child is GeometryInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	return n


## Ein Stück See (je drei Straßenstücke lang), verborgen; liegt im Welt-Koordinatensystem (nicht geneigt).
static func make_lake_shore(length: float, course = null, start: float = 0.0) -> MeshInstance3D:
	var builder := Geometry.MB.new()
	var rows := []
	var colors := []
	var shelves := [[-1.0, -0.32], [0.0, 0.0], [0.18, -0.7], [0.45, -2.5], [0.70, -5.0], [0.88, -8.0], [1.0, -12.0]]
	for shelf in shelves:
		var row := []
		var tint := []
		for i in 96:
			var angle := TAU * float(i) / 96.0
			var axis := Vector2(cos(angle), sin(angle))
			# Extend beneath the surrounding terrain: the curving road shifts its
			# grass pieces sideways, so stopping at LAKE_HALF exposes a cut edge.
			var outer := axis / maxf(absf(axis.x), absf(axis.y)) * Vector2(Constants.LAKE_HALF + 64.0, length * 0.5 + 48.0)
			var wobble := 1.0 + sin(angle * 3.0 + 0.7) * 0.08 + sin(angle * 5.0 - 0.4) * 0.035
			var inner := axis * Vector2(30.0, length * 0.27) * wobble
			var point := outer.lerp(inner, float(shelf[0])) if float(shelf[0]) >= 0.0 else axis / maxf(absf(axis.x), absf(axis.y)) * Vector2(700.0, length * 0.5 + 64.0)
			var height := -0.38 + float(shelf[1])
			if course != null:
				var absolute_s := start + length * 0.5 - point.y
				var road_height: float = course.elevation(absolute_s) - course.elevation(start)
				height += road_height * (1.0 - smoothstep(0.0, 8.0, -float(shelf[1])))
				if absolute_s < start + 4.0 or absolute_s > start + length - 4.0:
					height = minf(height, road_height - 1.0)
			row.append(Vector3(point.x, height, point.y))
			tint.append(Color.WHITE)
		rows.append(row)
		colors.append(tint)
	builder.add_grid(rows, colors, false, true, Vector3(0, -30, 0))
	var shore := MeshInstance3D.new()
	shore.mesh = builder.build()
	shore.material_override = Materials.lake_shore()
	shore.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shore.visible = false
	return shore

static func make_lake(length: float) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(Constants.LAKE_W, length)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = Materials._lake_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = Constants.FEAT_FADE_END
	mi.visibility_range_end_margin = 20.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.visible = false
	return mi
