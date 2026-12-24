class_name World
extends Node3D
## Baut eine Strecke aus den exportierten Daten auf: Netze, Materialien, Himmel, Sonne, Wasser, Wetter.

const TEX := {"rock": "alp_rock_color.jpg", "rockN": "alp_rock_normal.jpg", "asph": "asphalt.jpg", "asphN": "asphalt_n.jpg", "grass": "grass.jpg", "grassN": "grass_n.jpg", "stone": "stone.jpg", "plaster": "plaster.jpg", "roof": "roof.jpg", "bush": "bush.png", "leaf": "leaf_green.png", "fir": "fir_branch.png"}

var track: Track
var props: Node3D
var env := Environment.new()
var sun := DirectionalLight3D.new()
var water := MeshInstance3D.new()
var weather: Array[MultiMeshInstance3D] = []
var lang := "de"          # Sprache der Schilder
var sky_vp: SubViewport
var lut_built := false


static func tex(name: String) -> Texture2D:
	return load("res://tex/" + TEX[name])


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func shader(name: String) -> Shader:
	return load("res://shaders/%s.gdshader" % name)


static func mat(sh: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(sh)
	for p: String in params:
		m.set_shader_parameter(p, params[p])
	return m


static func set_g(name: String, v: Variant) -> void:
	RenderingServer.global_shader_parameter_set(name, v)


func _init() -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 30.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.05
	env.glow_hdr_scale = 1.4
	env.glow_hdr_luminance_cap = 20.0
	env.glow_normalized = false
	for i in 7:
		env.set_glow_level(i, [0.0, 0.7, 0.7, 0.7, 0.6, 0.5, 0.0][i])
	env.glow_intensity = 0.32
	env.glow_strength = 1.0
	env.adjustment_enabled = true
	env.adjustment_color_correction = _grade_lut()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_split_1 = 0.09
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	var pm := PlaneMesh.new()
	pm.size = Vector2(16000, 16000)
	water.mesh = pm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.extra_cull_margin = 16000.0
	add_child(water)
	var noise := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes("res://data/noise.rgba"))
	noise.generate_mipmaps()
	set_g("t_noise", ImageTexture.create_from_image(noise))


## Farbstimmung als 3D-Tabelle: kühle Schatten, warme Lichter, leichte Kontrastkurve
func _grade_lut() -> ImageTexture3D:
	var n := 24
	var slices: Array[Image] = []
	for b in n:
		var im := Image.create(n, n, false, Image.FORMAT_RGB8)
		for g in n:
			for r in n:
				var c := Vector3(r, g, b) / (n - 1.0)
				var l := c.dot(Vector3(0.3, 0.59, 0.11))
				c = Vector3(l, l, l).lerp(c, 1.10) + Vector3(-0.012, 0.002, 0.022) * (1.0 - l) + Vector3(0.022, 0.008, -0.02) * l
				c = c.clamp(Vector3.ZERO, Vector3.ONE)
				c = c.lerp(c * c * (Vector3(3, 3, 3) - 2.0 * c), 0.22)
				im.set_pixel(r, g, Color(c.x, c.y, c.z))
		slices.append(im)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, n, n, n, false, slices)
	return t


func build(t: Track) -> void:
	track = t
	var th := t.th
	var g: Dictionary = th.g
	if props:
		remove_child(props)
		props.free()
	props = Node3D.new()
	add_child(props)
	# gemeinsame Lichtwerte
	var sd := v3(th.sun).normalized()
	set_g("g_sun", sd)
	set_g("g_suncol", v3(th.sunCol))
	set_g("g_a0", v3(th.air[0]))
	set_g("g_a1", v3(th.air[1]))
	set_g("g_c1", v3(th.cloud[1]))
	set_g("g_fogk", float(th.fog))
	var night: float = 1.0 if th.night > 0 else 0.0
	var ice: float = 1.0 if th.ice > 0 else 0.0
	set_g("g_headi", float(th.head))
	var gd := t.grid
	set_g("g_grid", Vector4(gd.x0, gd.z0, 1.0 / (gd.nx * gd.c), 1.0 / (gd.nz * gd.c)))
	set_g("t_bake", ImageTexture.create_from_image(Image.create_from_data(int(gd.nx), int(gd.nz), false, Image.FORMAT_RGBA8, t.part(t.meta.bakes[th.time] if th.time else t.meta.bake))))
	set_g("t_height", ImageTexture.create_from_image(Image.create_from_data(int(gd.nx), int(gd.nz), false, Image.FORMAT_RF, t.part(t.meta.map.cover if t.meta.get("map") else t.meta.height))))
	sun.look_at_from_position(Vector3.ZERO, -sd, Vector3.UP if absf(sd.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = Color(th.light[0], th.light[1], th.light[2]).linear_to_srgb()
	sun.light_energy = float(th.power) / PI
	env.ambient_light_energy = float(th.env)
	env.tonemap_exposure = float(th.exp) / 1.8
	_sky(th, night)
	water.material_override = mat("water", {"ice": 0.0 if th.get("sea") else ice, "night": night})
	_meshes(t, g, night, ice)
	_weather(th)


func _sky(th: Dictionary, night: float) -> void:
	if sky_vp:
		sky_vp.free()
	sky_vp = SubViewport.new()
	sky_vp.size = Vector2i(4096, 2048)
	sky_vp.use_hdr_2d = true
	sky_vp.disable_3d = true
	sky_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var gk := 0.12 if night > 0.0 else 0.55
	var r := ColorRect.new()
	r.size = Vector2(4096, 2048)
	r.material = mat("sky_bake", {"s0": v3(th.sky[0]), "s1": v3(th.sky[1]), "c0": v3(th.cloud[0]), "c1": v3(th.cloud[1]), "cl": float(th.cloudAmt), "night": night * float(th.disc), "ground": v3(th.g.dry) * gk})
	sky_vp.add_child(r)
	add_child(sky_vp)
	env.sky.sky_material = mat("sky", {"pan": sky_vp.get_texture(), "disc": float(th.disc)})
	set_g("t_sky", sky_vp.get_texture())


static func geometry(t_bytes: PackedByteArray, g: Dictionary) -> ArrayMesh:
	var cut := func(b: Array) -> PackedByteArray: return t_bytes.slice(int(b[0]), int(b[0]) + int(b[1]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var s: Dictionary = g.a
	a[Mesh.ARRAY_VERTEX] = cut.call(s.position).to_vector3_array()
	if s.has("normal"):
		a[Mesh.ARRAY_NORMAL] = cut.call(s.normal).to_vector3_array()
	if s.has("uv"):
		a[Mesh.ARRAY_TEX_UV] = cut.call(s.uv).to_vector2_array()
	if s.has("uv2"):
		a[Mesh.ARRAY_TEX_UV2] = cut.call(s.uv2).to_vector2_array()
	if s.has("color"):
		a[Mesh.ARRAY_COLOR] = cut.call(s.color).to_color_array()
	a[Mesh.ARRAY_INDEX] = cut.call(g.i).to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _material(m: Dictionary, g: Dictionary, night: float, ice: float, id: String) -> Material:
	var key: String = m.key
	key = key.substr(key.find("}") + 1)
	var c := v3(m.c)
	if key == "terr":
		var so := v3(g.soil)
		var sa := v3(g.sand)
		var t0 := mat("terrain", {"t_rock": tex("rock"), "t_rock_n": tex("rockN"), "t_grass": tex("grass"), "t_grass_n": tex("grassN"), "rock_a": v3(g.rockA), "rock_b": v3(g.rockB), "dry": v3(g.dry), "grn": v3(g.grn), "soil": so, "sand": sa, "gravel": so * 0.55 + sa * 0.3, "gmix": Vector2(g.gmix[0], g.gmix[1]), "slope": Vector2(g.slope[0], g.slope[1]), "snow": float(g.snow), "banded": 1.0 if g.get("strat") else 0.0, "ice": ice})
		if track.meta.get("map"):
			var gm: Dictionary = track.meta.map
			t0.set_shader_parameter("map", 1.0)
			t0.set_shader_parameter("t_green", ImageTexture.create_from_image(Image.create_from_data(int(gm.gw), int(gm.gh), false, Image.FORMAT_R8, track.part(gm.green))))
		return t0
	if key == "road":
		var r0 := mat("road", {"t_as": tex("asph"), "t_as_n": tex("asphN"), "edge": v3(g.soil) * 0.5 + v3(g.sand) * 0.25, "wet": float(track.th.get("wet", 0.0)), "ice": ice, "night": night if track.th.get("city") else 0.0})
		var mp: Dictionary = track.meta.get("map") if track.meta.get("map") else {}
		if not mp.is_empty():
			var zo := PackedVector2Array()
			for q: Array in mp.zones:
				zo.append(Vector2(q[0], q[1]))
			while zo.size() < 12:
				zo.append(Vector2(-99, -98))
			r0.set_shader_parameter("map", 1.0)
			r0.set_shader_parameter("ped", Vector2(mp.ped[0], mp.ped[1]))
			r0.set_shader_parameter("zones", zo)
			r0.set_shader_parameter("dark", 0.5 if night > 0.0 else 1.0)
		return r0
	if key.begins_with("leaf"):
		return mat("leaf", {"t_map": _map(m.map, id), "tint": c, "cut": float(m.cut), "ice": ice})
	var th := track.th
	var dusk: bool = night > 0.0 or th.power < 4.9
	if key.begins_with("facade"):
		return mat("facade_map" if track.meta.get("map") else "facade", {"dim": 0.34 if night > 0.0 else 1.0, "lamps": 1.0 if night > 0.0 else (0.12 if th.power > 3.0 else 0.55)})
	if key == "glowOff" and dusk:   # Laternen gehen bei Dämmerung an
		m = m.duplicate()
		m.merge({"c": [0, 0, 0], "e": [1.0, 0.434, 0.117], "ei": 5.0}, true)
	var p := {"tint": c, "rough": float(m.r), "metal": float(m.m), "glow": v3(m.e) * float(m.ei), "vc": m.vc > 0, "ice": ice, "mode": 0}
	if key == "plas":
		p.merge({"mode": 1, "t_p": tex("plaster")}, true)
	elif key.begins_with("surf"):
		p.merge({"mode": 2, "t_p": tex({"surf0.42": "roof", "surf0.3": "asph"}.get(key, "stone")), "tscale": float(key.substr(4))}, true)
	elif key in ["neben", "platz"]:   # Asphalt der Nebenstraßen
		p.merge({"mode": 2, "t_p": tex("asph"), "tscale": 0.3, "tint": Vector3(0.456, 0.503, 0.597) if ice > 0.0 else c, "rough": 0.35 if th.get("wet", 0.0) > 0.0 else 0.9}, true)
	elif key == "warn":   # Warnleuchten an den Absperrungen
		p.merge({"glow": v3(m.e) * (4.0 if night > 0.0 else 1.2)}, true)
	elif key in ["uhr", "strschild"]:
		p.merge({"glow": Vector3.ONE * night * (0.8 if key == "uhr" else 0.25)}, true)
	elif key == "arch":
		p.merge({"mode": 3, "t_p": tex("stone")}, true)
	elif key == "rock":
		p.merge({"mode": 4, "t_rock": tex("rock"), "rockc": (v3(g.rockA) + v3(g.rockB)) * 0.5}, true)
	elif key == "cac":
		p.mode = 5
	elif key == "snowb":   # Schneewall, im Sommer ein Grashang
		p.merge({"tint": Vector3(0.485, 0.546, 0.672)} if th.winter else {"mode": 2, "t_p": tex("grass"), "tscale": 0.3, "tint": (v3(g.dry) + v3(g.grn)) * 0.5}, true)
	elif key == "gla":   # dunkle Scheiben, nachts brennt in einem Teil Licht
		p.merge({"mode": 6, "lit": 0.55 if night > 0.0 else (0.38 if th.storm or th.winter else 0.0)}, true)
	elif key == "lit" and not dusk and not th.winter and th.time:
		p.merge({"glow": Vector3.ZERO, "rough": 0.06, "metal": 0.3}, true)
	if m.has("map"):
		p.merge({"has_map": true, "t_map": _map(m.map, id)}, true)
	if key == "sign" or key == "gb":
		var en := "res://data/%s_en_%s.png" % [id, str(m.map).substr(1)]
		p.merge({"glow_map": key == "sign", "t_map": load(en) if lang == "en" else _map(m.map, id), "glow": (Vector3.ONE * 0.35 if key == "sign" else Vector3(0.254, 0.011, 0.007) * 0.8) * night}, true)
	elif m.has("emissiveMap"):
		p.merge({"glow_map": true, "t_map": _map(m.emissiveMap, id)}, true)
	var r := mat("plain_cut" if key in ["bauzaun", "hoehe", "uhr"] else ("plain_ds" if m.ds > 0 else "plain"), p)
	if key == "chk":
		r.render_priority = 0
	return r


func _map(n: String, id: String) -> Texture2D:
	return load("res://data/%s_%s.png" % [id, n.substr(1)]) if n.begins_with("#") else tex(n)


func _meshes(t: Track, g: Dictionary, night: float, ice: float) -> void:
	var meshes: Array[ArrayMesh] = []
	for e: Dictionary in t.meta.geos:
		meshes.append(geometry(t.bytes, e))
	var mats: Array[Material] = []
	for m: Dictionary in t.meta.mats:
		mats.append(_material(m, g, night, ice, t.id))
	for o: Dictionary in t.meta.objs:
		var n: GeometryInstance3D
		if o.has("inst"):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = o.inst[1] > 0
			mm.mesh = meshes[int(o.g)]
			mm.instance_count = int(o.inst[0])
			mm.buffer = t.part([o.inst[2], o.inst[3]]).to_float32_array()
			if t.th.winter and str(t.meta.mats[int(o.m)].key).ends_with("leafgra"):   # unter Schnee schaut kaum Gras heraus
				mm.visible_instance_count = mm.instance_count / 14
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			n = mi
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[int(o.g)]
			n = mi
		n.material_override = mats[int(o.m)]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if o.s > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if o.has("d"):
			n.visibility_range_end = o.d
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		props.add_child(n)


## Regen und Schnee: Kasten um die Kamera, Bewegung komplett im Shader
func _weather(th: Dictionary) -> void:
	for w in weather:
		w.free()
	weather.clear()
	for snow: bool in [false, true]:
		var k: float = th.flakes if snow else th.rain
		if k <= 0.0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		mm.mesh = q
		mm.instance_count = roundi((1500 if snow else 1700) * k)
		var r := RandomNumberGenerator.new()
		r.seed = 3
		for i in mm.instance_count:
			mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf()))
		var w := MultiMeshInstance3D.new()
		w.multimesh = mm
		w.custom_aabb = AABB(Vector3(-20000, -20000, -20000), Vector3(40000, 40000, 40000))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.material_override = mat("weather", {"snow": 1.0 if snow else 0.0})
		add_child(w)
		weather.append(w)


## Im Cockpit fallen die Tropfen erst vor der Scheibe
func set_inside(on: bool) -> void:
	for w in weather:
		(w.material_override as ShaderMaterial).set_shader_parameter("inside", 1.0 if on else 0.0)


func follow(cam: Camera3D) -> void:
	water.position = Vector3(cam.global_position.x, 0, cam.global_position.z)
