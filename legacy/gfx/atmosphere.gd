extends RefCounted
## Shared sky art direction and a single restrained distance-fog layer.
const Biomes := preload("res://gfx/biomes.gd")
const SkyCommon := preload("res://addons/sky_3d/shaders/Common.gdshaderinc")
static var _cloud: ImageTexture
static var _horizon_shader: Shader

## Match the sky immediately above/below the horizon to the terrain's distance fog.
## Keep this integration in project code rather than changing the Sky3D addon.
static func match_horizon(material: ShaderMaterial, fog: Color) -> void:
	if _horizon_shader == null:
		var code := material.shader.code
		# Runtime shader code has no source path for resolving addon includes.
		code = code.replace('#include "Common.gdshaderinc"', SkyCommon.code)
		code = code.replace("group_uniforms general;", "group_uniforms general;\nuniform vec4 terrain_haze : source_color = vec4(0.69, 0.77, 0.85, 1.0);")
		var tonemap := "col.rgb = apply_photo_tonemap(col.rgb, color_correction.y, color_correction.x);"
		code = code.replace(tonemap, tonemap + "\n\t// Match shallow sky rays behind coarse foothills, then fade above them.\n\t// Sky only: never fogs the nearby road.\n\tcol.rgb = mix(col.rgb, terrain_haze.rgb, 1.0 - smoothstep(0.12, 0.20, world_pos.y));")
		_horizon_shader = Shader.new()
		_horizon_shader.code = code
	material.shader = _horizon_shader
	material.set_shader_parameter("terrain_haze", fog)

static func cloud_texture() -> ImageTexture:
	if _cloud != null:
		return _cloud
	var image := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 827
	noise.frequency = 0.055
	for y in 64:
		for x in 128:
			var radial := Vector2((x - 63.5) / 64.0, (y - 31.5) / 32.0).length()
			var shape := clampf(1.0 - radial, 0, 1)
			var detail := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var alpha := smoothstep(0.06, 0.65, shape * (0.55 + detail))
			var light := lerpf(1.0, 0.67, float(y) / 63.0)
			image.set_pixel(x, y, Color(light, light, light, alpha))
	image.generate_mipmaps()
	_cloud = ImageTexture.create_from_image(image)
	return _cloud

static func profile(biome: int, tod: int, wet: bool) -> Dictionary:
	var night := tod == 3
	var morning := tod == 0
	var evening := tod == 2
	var upper := Color("648da8")
	var horizon := Color("c5d7df")
	if morning:
		upper = Color("728fb9")
		horizon = Color("eac2ac")
	elif evening:
		upper = Color("655c89")
		horizon = Color("e9a07e")
	elif night:
		upper = Color("101b31")
		horizon = Color("35455e") if biome != 3 else Color("494557")
	if wet:
		upper = upper.lerp(Color("394b61") if night else Color("788a98"), 0.7)
		horizon = horizon.lerp(Color("364658") if night else Color("acbcc7"), 0.8)
	var fog: Color = Biomes.style(biome)["fog"]
	if morning or evening:
		fog = fog.lerp(horizon, 0.22)
	if night:
		fog = Color("172637") if biome != 3 else Color("2a2a3b")
	if wet:
		fog = fog.lerp(Color("263747") if night else Color("94a7b5"), 0.55)
	var density := float(Biomes.style(biome)["density"]) * 0.72
	if night: density = 0.0020
	if wet: density += 0.0008
	return {"upper": upper, "horizon": horizon, "fog": fog, "density": density,
		"coverage": 0.88 if wet else [0.46, 0.23, 0.54, 0.38, 0.42, 0.44, 0.40, 0.22, 0.50][clampi(biome, 0, 8)],
		"cloud_light": 0.32 if wet else (0.25 if night else 0.55),
		"mountain_light": 0.6 if morning or evening else (0.8 if wet else 1.0),
		"cirrus": 0.15 if wet else (0.10 if night else 0.26),
		"stars": 0.0 if wet else (0.45 if biome == 3 else 0.8)}

static func apply_fog(env: Environment, biome: int, tod: int, wet: bool) -> void:
	var p := profile(biome, tod, wet)
	env.fog_enabled = true
	env.fog_light_color = p["fog"]
	env.fog_density = p["density"]
	env.fog_sky_affect = 0.12
	# Dense valley haze must not wash out the road at the camera's ground level.
	env.fog_height_density = 0.0
	env.glow_intensity = 0.30 if tod == 3 else 0.22
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	if tod in [0, 2, 3]:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("7c8ea5") if tod != 3 else Color("596f91")
		env.ambient_light_energy = 0.9 if tod != 3 else 0.75
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY

static func configure_sky(node, biome: int, tod: int, wet: bool) -> void:
	var p := profile(biome, tod, wet)
	var dome = node.sky
	match_horizon(dome.sky_material, p["fog"])
	# Godot distance fog replaces the addon's screen-space fog to avoid double haze.
	dome.fog_visible = false
	dome.cumulus_coverage = p["coverage"]
	dome.cumulus_intensity = p["cloud_light"]
	dome.cumulus_thickness = 0.018
	dome.cumulus_absorption = 1.4
	dome.cumulus_noise_freq = 2.2
	dome.cumulus_mie_intensity = 0.45
	dome.cirrus_coverage = p["cirrus"]
	dome.cirrus_intensity = 0.8
	dome.cirrus_thickness = 1.1
	dome.atm_day_tint = Color("c5def2")
	if tod == 0: dome.atm_day_tint = Color("a8bfdc")
	if tod == 2: dome.atm_day_tint = Color("b4a0cc")
	dome.atm_night_tint = Color("26364e")
	dome.atm_horizon_light_tint = p["horizon"]
	dome.sun_horizon_light_color = Color("d2dce3") if wet else p["horizon"]
	dome.sun_disk_size = 0.012
	dome.sun_disk_intensity = 8.0
	dome.atm_sun_mie_intensity = 0.55
	dome.moon_size = 0.035
	dome.moon_color = Color("d4e1ed")
	dome.atm_moon_mie_intensity = 0.3
	dome.starmap_color = Color(0.52, 0.59, 0.72, float(p["stars"]) * 0.55)
	dome.star_field_color = Color(0.55, 0.65, 0.80) * float(p["stars"])
	dome.star_scintillation = 0.18
	dome.star_scintillation_speed = 0.003
	apply_fog(node.environment, biome, tod, wet)
