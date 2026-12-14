extends RefCounted
## Himmel, Licht, Sky3D-Anbindung, Berge und Wolken.

const Cfg := preload("res://cfg.gd")
const Biomes := preload("res://gfx/biomes.gd")
const City := preload("res://gfx/city.gd")
const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Settings := preload("res://gfx/settings.gd")
const Shaders := preload("res://gfx/shaders.gd")
const Atmosphere := preload("res://gfx/atmosphere.gd")
const MountainBake := preload("res://gfx/mountain_bake.gd")

const HASH_LUT_SIZE := 512
const HASH_LUT_HALF := HASH_LUT_SIZE / 2
static var _mountain_hash_lut: ImageTexture


static func _mountain_hash_texture() -> ImageTexture:
	if _mountain_hash_lut != null:
		return _mountain_hash_lut
	var image := Image.create(HASH_LUT_SIZE, HASH_LUT_SIZE, false, Image.FORMAT_RF)
	for y in HASH_LUT_SIZE:
		for x in HASH_LUT_SIZE:
			var px := fposmod((float(x) - HASH_LUT_HALF) * 123.34, 1.0)
			var py := fposmod((float(y) - HASH_LUT_HALF) * 456.21, 1.0)
			var d := px * (px + 45.32) + py * (py + 45.32)
			px += d
			py += d
			var value := px * py
			image.set_pixel(x, y, Color(value - floorf(value), 0.0, 0.0, 1.0))
	_mountain_hash_lut = ImageTexture.create_from_image(image)
	return _mountain_hash_lut


# ---------------------------------------------------------------- Himmel, Licht, Hintergrund
static func build_sky_and_light(parent: Node3D) -> void:
	if Settings.sky3d and _build_sky3d(parent):
		return
	var desert := Settings.biome == 1
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.56, 0.60) if desert else Color(0.30, 0.48, 0.56)
	sky_mat.sky_horizon_color = Color(0.96, 0.80, 0.60) if desert else Color(0.86, 0.80, 0.62)
	sky_mat.ground_horizon_color = Color(0.93, 0.76, 0.56) if desert else Color(0.80, 0.74, 0.56)
	sky_mat.ground_bottom_color = Color(0.50, 0.37, 0.26) if desert else Color(0.26, 0.29, 0.26)
	sky_mat.sky_curve = 0.22 if desert else 0.16
	var snow := Settings.biome == 2
	if snow:
		sky_mat.sky_top_color = Color(0.52, 0.60, 0.70)
		sky_mat.sky_horizon_color = Color(0.88, 0.90, 0.94)
		sky_mat.ground_horizon_color = Color(0.86, 0.88, 0.92)
		sky_mat.ground_bottom_color = Color(0.72, 0.76, 0.82)
		sky_mat.sky_curve = 0.20
	var city := Settings.biome == 3
	if city:
		sky_mat.sky_top_color = Color(0.30, 0.50, 0.78)
		sky_mat.sky_horizon_color = Color(0.80, 0.87, 0.94)
		sky_mat.ground_horizon_color = Color(0.72, 0.76, 0.80)
		sky_mat.ground_bottom_color = Color(0.30, 0.32, 0.36)
		sky_mat.sky_curve = 0.18
	var alpine := Settings.biome == 4
	if alpine:
		sky_mat.sky_top_color = Color(0.20, 0.44, 0.82)
		sky_mat.sky_horizon_color = Color(0.74, 0.85, 0.96)
		sky_mat.ground_horizon_color = Color(0.65, 0.75, 0.70)
		sky_mat.ground_bottom_color = Color(0.30, 0.36, 0.30)
		sky_mat.sky_curve = 0.15
	if Settings.night:
		sky_mat.sky_top_color = Color(0.015, 0.025, 0.09)
		sky_mat.sky_horizon_color = Color(0.10, 0.15, 0.32)
		sky_mat.ground_horizon_color = Color(0.07, 0.10, 0.22)
		sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.07)
		sky_mat.sky_curve = 0.25
		if city:   # Lichtglocke der Stadt am Horizont
			sky_mat.sky_horizon_color = Color(0.22, 0.17, 0.30)
			sky_mat.ground_horizon_color = Color(0.15, 0.12, 0.22)
	if Settings.rain:   # dichte Wolkendecke
		if Settings.night:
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
		env.ambient_light_energy = 0.65
		env.adjustment_saturation = 1.0
		env.adjustment_contrast = 1.06
		env.glow_intensity = 0.28
		env.fog_light_color = Color(0.72, 0.82, 0.94)
		env.fog_density = Constants.ALPINE_HAZE_BASE
		env.fog_sky_affect = 0.3
		# Talnebel: Senken (alles unterhalb von ALPINE_HAZE_TOP) liegen im dichteren Dunst, Kuppen ragen heraus
		env.fog_height = Constants.ALPINE_HAZE_TOP
		env.fog_height_density = Constants.ALPINE_HAZE_DENSITY
	if Settings.night:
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
	if Settings.rain:
		env.adjustment_saturation = 0.72
		env.glow_intensity = minf(env.glow_intensity, 0.5)
		env.fog_sky_affect = 0.85
		if Settings.night:
			env.ambient_light_energy = 0.8
			env.fog_light_color = Color(0.05, 0.07, 0.11)
			env.fog_density = 0.011
		else:
			env.ambient_light_energy = 0.95
			env.fog_light_color = Color(0.58, 0.61, 0.65)
			env.fog_density = 0.012
	var dusk := Settings.dusk_amount()
	if dusk > 0.0:   # Morgen: kühles Blau oben, rosa-goldener Horizont; Abend: violett oben, orangeroter Horizont
		var ev := Settings.tod == Constants.TOD_EVENING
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
		sun.light_color = Color(1.0, 0.95, 0.87)
		sun.light_energy = 1.75
	if Settings.night:   # Mondlicht: kalt, schwach, von schräg vorn
		sun.rotation_degrees = Vector3(-32.0, -38.0, 0.0)
		sun.light_color = Color(0.55, 0.66, 1.0)
		sun.light_energy = 0.75
	if Settings.rain:   # bedeckt: schwaches, weiches Licht ohne Schattenwurf
		sun.light_energy = 0.4 if Settings.night else 0.55
		sun.shadow_enabled = false
		if not Settings.night:
			sun.light_color = Color(0.78, 0.84, 0.95)
	if dusk > 0.0:   # tiefe, warme Sonne: lange Schatten
		var ev2 := Settings.tod == Constants.TOD_EVENING
		sun.rotation_degrees.x = lerpf(sun.rotation_degrees.x, -6.0 if ev2 else -9.0, dusk)
		sun.light_color = sun.light_color.lerp(Color(1.0, 0.48, 0.24) if ev2 else Color(1.0, 0.72, 0.55), 0.8 * dusk)
		sun.light_energy *= 1.0 - (0.22 if ev2 else 0.12) * dusk
	_apply_biome_lighting(env, sun)
	var atmosphere := Atmosphere.profile(Settings.biome, Settings.tod, Settings.rain)
	sky_mat.sky_top_color = atmosphere["upper"]
	sky_mat.sky_horizon_color = atmosphere["fog"]
	sky_mat.ground_horizon_color = atmosphere["fog"]
	Atmosphere.apply_fog(env, Settings.biome, Settings.tod, Settings.rain)
	parent.add_child(sun)


## The four companion biomes share the same exposure/fog targets as live Sky3D.
static func _apply_biome_lighting(env: Environment, sun: DirectionalLight3D = null) -> void:
	if Settings.biome == 4:
		return
	var dark := 1.0 if Settings.night else 0.0
	var golden := Settings.dusk_amount()
	var light := Biomes.lighting(Settings.biome, dark, golden, golden, Settings.rain)
	env.tonemap_exposure = light["exposure"]
	env.ambient_light_energy = light["ambient"]
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = light["saturation"]
	env.glow_intensity = 0.65 if Settings.night else 0.28
	env.fog_enabled = true
	env.fog_light_color = light["fog"]
	env.fog_density = light["density"]
	if sun != null and not Settings.night and not Settings.rain and golden == 0.0:
		sun.light_color = Biomes.style(Settings.biome)["sun"]
		sun.light_energy *= 0.9


## Himmel, Sonne, Mond und Tageszeit vom Addon Sky3D (nur Test). Ohne das Addon bleibt es bei der eigenen Umgebung.
static func _build_sky3d(parent: Node3D) -> bool:
	var path := Constants.SKY3D_PATH
	if not ResourceLoader.exists(path):
		push_warning("Sky3D-Addon fehlt: eigene Umgebung wird benutzt")
		return false
	var s: WorldEnvironment = (load(path) as GDScript).new()
	s.name = "Sky3D"
	parent.add_child(s)
	s.tod.month = 5   # Frühsommer: hohe Sonne, weißes Licht, langer Tag (Sky3D startet sonst im Januar)
	s.tod.day = 15
	s.current_time = Settings.sky3d_start_time()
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
	_apply_biome_lighting(s.environment)
	if Settings.biome == 4:
		s.environment.adjustment_contrast = 1.06
		_alpine_valley_haze(s.environment)
	Atmosphere.configure_sky(s, Settings.biome, Settings.tod, Settings.rain)
	return true


## Talnebel für die Alpen: Godots Höhennebel auf der Sky3D-Umgebung. Senken (unter ALPINE_HAZE_TOP) liegen im
## dichteren Dunst, Kuppen ragen heraus. Kostet kaum etwas (Nebel wird im Objekt-Shader mitgerechnet).
static func _alpine_valley_haze(env: Environment) -> void:
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.69, 0.77, 0.85)
	env.fog_density = Constants.ALPINE_HAZE_BASE
	env.fog_sky_affect = 0.0
	env.fog_height = Constants.ALPINE_HAZE_TOP
	env.fog_height_density = Constants.ALPINE_HAZE_DENSITY


## Bodenfarbe unter dem Horizont passend zur Umgebung. Sky3D nutzt sie auch als Umgebungslicht von unten
## (Unterseiten von Bäumen und Autos), deshalb nicht zu hell wählen.
static func sky3d_ground() -> Color:
	match Settings.biome:
		1: return Color(0.72, 0.56, 0.38)   # Wüste
		2: return Color(0.70, 0.74, 0.80)   # Schnee
		3: return Color(0.42, 0.44, 0.48)   # Stadt
		4: return Color(0.32, 0.44, 0.22)   # Alpen
		5: return Color(0.28, 0.38, 0.18)   # Dorf
		6: return Color(0.44, 0.42, 0.40)   # Kleinstadt
		7: return Color(0.30, 0.38, 0.30)   # Küste
		8: return Color(0.36, 0.32, 0.18)   # Herbst
	return Color(0.20, 0.28, 0.18)          # Wald


## Größe der Berg-Textur: etwa ein Texel pro Bildpunkt (die Fläche ist 3600 m breit, im Bild sind bei 760 m
## Entfernung rund 1160 m hoch zu sehen).
static func mountain_bake_size() -> Vector2i:
	var h := float(DisplayServer.window_get_size().y) * Cfg.f("render_scale")
	var w := clampi(int(3600.0 * h / 1160.0), 1024, 4096)
	return Vector2i(w, w / 2)


## Berge am Horizont und Wolken. Rückgabe: die Wolkenknoten (werden in main.gd verschoben).
static func build_backdrop(parent: Node3D, rng: RandomNumberGenerator) -> Array:
	var root := Node3D.new()
	parent.add_child(root)
	var mtn_shader := Shader.new()
	mtn_shader.code = Shaders.MOUNTAIN_SHADER
	var mtn_mat := ShaderMaterial.new()
	mtn_mat.shader = mtn_shader
	if Settings.biome != 3:
		mtn_mat.set_shader_parameter("hash_lut", _mountain_hash_texture())
	mtn_mat.set_shader_parameter("desert", 1.0 if Settings.biome == 1 else 0.0)
	mtn_mat.set_shader_parameter("snowy", 1.0 if Settings.biome == 2 else 0.0)
	mtn_mat.set_shader_parameter("alpine", 1.0 if Settings.biome == 4 else 0.0)
	mtn_mat.set_shader_parameter("night", 1.0 if Settings.night else 0.0)
	mtn_mat.set_shader_parameter("rain", 1.0 if Settings.rain else 0.0)
	mtn_mat.set_shader_parameter("live", 1.0 if Settings.sky3d else 0.0)
	mtn_mat.set_shader_parameter("sky_light", Atmosphere.profile(Settings.biome, Settings.tod, Settings.rain)["mountain_light"])
	# Wüste: die großen, hellen Tafelberge kosten viel Bildzeit, grobe Schritte und wenige Schattenschritte sehen dort gleich aus
	# Gebacken (MountainBake): einmal pro Tageszeit/Wetter gerechnet, daher immer in voller Qualität
	mtn_mat.set_shader_parameter("max_steps", 80)
	mtn_mat.set_shader_parameter("sh_steps", 14)
	mtn_mat.set_shader_parameter("step_k", 1.0)
	mtn_mat.set_shader_parameter("haze_c", (Vector3(0.06, 0.08, 0.13) if Settings.rain else Vector3(0.05, 0.08, 0.18)) if Settings.night else (Vector3(0.56, 0.59, 0.63) if Settings.rain else (Vector3(0.84, 0.88, 0.94) if Settings.biome == 2 else (Vector3(0.70, 0.80, 0.92) if Settings.biome == 4 else Vector3(0.78, 0.74, 0.58)))))
	if Settings.dusk_amount() > 0.0 and not Settings.night:   # Dunst in Morgen-/Abendfarbe
		var hz: Vector3 = mtn_mat.get_shader_parameter("haze_c")
		var warm := Vector3(0.95, 0.50, 0.34) if Settings.tod == Constants.TOD_EVENING else Vector3(0.95, 0.74, 0.66)
		mtn_mat.set_shader_parameter("haze_c", hz.lerp(warm, 0.6 * Settings.dusk_amount()))
	if Settings.biome not in [3, 7]:   # Stadt: eigene Skyline; Küste: das Meer reicht bis zum Horizont (Berge davor wirken als weißer Dunststreifen)
		var quad := QuadMesh.new()
		quad.size = Vector2(3600.0, 1800.0)
		var xform := Transform3D(Basis(), Vector3(0.0, 150.0, -760.0))
		var bake := MountainBake.new()
		bake.setup(mtn_mat, quad, xform, mountain_bake_size(), Vector3(0.0, 3.0, 8.2))
		root.add_child(bake)
		var view_shader := Shader.new()
		view_shader.code = Shaders.MOUNTAIN_VIEW_SHADER
		var view_mat := ShaderMaterial.new()
		view_mat.shader = view_shader
		view_mat.set_shader_parameter("baked", bake.get_texture())
		mtn_mat.set_shader_parameter("bake_scale", 0.5)
		view_mat.set_shader_parameter("gain", 2.0)
		var mtn := MeshInstance3D.new()
		mtn.name = "MountainsView"
		mtn.mesh = quad
		mtn.material_override = view_mat
		mtn.transform = xform
		mtn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mtn)
	elif Settings.biome == 3:
		City._build_skyline(root)

	if Settings.biome == 1 and not Settings.night and not Settings.rain and not Settings.sky3d:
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

	if Settings.night and not Settings.rain and not Settings.sky3d:
		# Sternenhimmel: zufällige Punkte in einer Textur, dahinter die Berge; davor der Mond mit Hof
		var stimg := Image.create(2048, 1024, false, Image.FORMAT_RGBA8)
		var srng := RandomNumberGenerator.new()
		srng.seed = 77
		for si in 600:
			var spx := srng.randi_range(2, 2045)
			var spy := int(pow(srng.randf(), 0.8) * 560.0) + 2
			var sb := srng.randf_range(0.3, 0.8)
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
		star_mat.albedo_color = Color(1, 1, 1, float(Atmosphere.profile(Settings.biome, Settings.tod, Settings.rain)["stars"]))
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
	cloud_mat.albedo_color = (Color(0.10, 0.12, 0.18, 0.85) if Settings.rain else Color(0.20, 0.26, 0.44, 0.55)) if Settings.night else (Color(0.42, 0.44, 0.48, 0.92) if Settings.rain else (Color(1.0, 0.93, 0.84, 0.42) if Settings.biome == 1 else (Color(0.93, 0.95, 0.99, 0.88) if Settings.biome == 2 else Color(1.0, 1.0, 1.0, 0.78))))
	if Settings.dusk_amount() > 0.0 and not Settings.night:   # Wolken fangen das warme Licht
		var cw := Color(1.0, 0.62, 0.45) if Settings.tod == Constants.TOD_EVENING else Color(1.0, 0.80, 0.72)
		cloud_mat.albedo_color = cloud_mat.albedo_color.lerp(Color(cw.r, cw.g, cw.b, cloud_mat.albedo_color.a), 0.6 * Settings.dusk_amount())
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.disable_fog = true
	cloud_mat.albedo_texture = Atmosphere.cloud_texture()
	var cloud_quad := QuadMesh.new()
	cloud_quad.size = Vector2(180, 64)
	var cloud_meshes := [cloud_quad]

	for i in (0 if Settings.sky3d else 14 if Settings.rain else (5 if Settings.night else (4 if Settings.biome == 1 else (12 if Settings.biome == 2 else 9)))):
		var cm := MeshInstance3D.new()
		cm.mesh = cloud_meshes[rng.randi() % cloud_meshes.size()]
		cm.material_override = cloud_mat
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cm.position = Vector3(rng.randf_range(-520.0, 520.0), rng.randf_range(95.0, 150.0), rng.randf_range(-480.0, -300.0))
		cm.scale = Vector3(rng.randf_range(1.0, 1.6), 1.0, 1.0)
		root.add_child(cm)
		clouds.append(cm)
	return clouds
