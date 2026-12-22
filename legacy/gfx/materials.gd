extends RefCounted
## Gemeinsame Materialien, Texturen und Shader-Materialien mit Ressourcen-Cache.

const Biomes := preload("res://gfx/biomes.gd")
const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Settings := preload("res://gfx/settings.gd")
const Shaders := preload("res://gfx/shaders.gd")

static var _cache := {}

const ALPINE_ROCK_TINT := Color(1.18, 1.20, 1.16)


## Small seamless aggregate maps, generated once and shared by every road piece.
static func _asphalt_textures() -> Dictionary:
	if _cache.has("asphalt_maps"):
		return _cache["asphalt_maps"]
	var noise := FastNoiseLite.new()
	noise.seed = 4261
	noise.frequency = 0.085
	var base := noise.get_seamless_image(128, 128)
	var height := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var color := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rough := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7163
	for y in 128:
		for x in 128:
			var grain := rng.randf()
			var broad := base.get_pixel(x, y).r
			var value := 0.64 + (broad - 0.5) * 0.16 + (grain - 0.5) * 0.18
			color.set_pixel(x, y, Color(value * 0.96, value * 0.98, value))
			height.set_pixel(x, y, Color.from_hsv(0.0, 0.0, 0.45 + grain * 0.15 + broad * 0.25))
			rough.set_pixel(x, y, Color.from_hsv(0.0, 0.0, 0.72 + grain * 0.22))
	height.bump_map_to_normal_map(1.4)
	for img in [height, color, rough]:
		img.generate_mipmaps()
	var maps := {"color": ImageTexture.create_from_image(color), "normal": ImageTexture.create_from_image(height), "roughness": ImageTexture.create_from_image(rough)}
	_cache["asphalt_maps"] = maps
	return maps


static func lake_shore() -> ShaderMaterial:
	if _cache.has("lake_shore"):
		return _cache["lake_shore"]
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = Shaders.LAKE_SHORE_SHADER
	material.shader = shader
	material.set_shader_parameter("grain", _asphalt_textures()["color"])
	_cache["lake_shore"] = material
	return material

## Wiese (großflächige Bodenstücke): Textur wie ground_mat, dazu große trockenere und sattere Flecken direkt im
## Shader (Shaders.GRASS_SHADER). An der Strecke verankert, damit die Flecken mit der Landschaft vorbeiziehen.
static func grass_mat(key: String, tint: Color, uv_scale: Vector2) -> ShaderMaterial:
	key = "grass_sh_%s_b%d%s_%s_%s" % [key, Settings.biome, "r" if Settings.rain else "", tint, uv_scale]
	if _cache.has(key):
		return _cache[key]
	var rough := 0.95
	if Settings.rain:   # nass: dunkler und glänzender
		tint = Color(tint.r * 0.70, tint.g * 0.70, tint.b * 0.72)
		rough *= 0.4
	if Settings.biome == 2:
		rough = 0.80 if Settings.rain else 0.98
	var maps := _terrain_textures(Biomes.style(Settings.biome)["terrain"])
	if not _cache.has("grass_shader"):
		var sh := Shader.new()
		sh.code = Shaders.GRASS_SHADER
		_cache["grass_shader"] = sh
	var m := ShaderMaterial.new()
	m.shader = _cache["grass_shader"]
	m.set_shader_parameter("albedo_tex", maps["color"])
	m.set_shader_parameter("normal_tex", maps["normal"])
	m.set_shader_parameter("rough_tex", maps["roughness"])
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("uv_scale", uv_scale)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("normal_depth", 0.10 if Settings.biome == 2 else 0.20)
	m.set_shader_parameter("noise", _patch_noise())
	var strength: float = [1.0, 0.55, 0.30, 0.25, 0.9, 1.0, 0.25, 0.8, 1.0][clampi(Settings.biome, 0, 8)]
	m.set_shader_parameter("strength", strength * (0.6 if Settings.rain else 1.0))
	if Settings.biome == 8:   # Herbst: Flecken aus rotbraunem Laub und gelbem Gras
		m.set_shader_parameter("dry", Vector3(1.20, 0.95, 0.62))
		m.set_shader_parameter("lush", Vector3(0.95, 0.62, 0.42))
	elif Settings.biome == 1:   # Wüste: rötliche und helle Sandflächen
		m.set_shader_parameter("dry", Vector3(1.10, 1.04, 0.95))
		m.set_shader_parameter("lush", Vector3(0.90, 0.80, 0.70))
	elif Settings.biome in [2, 3, 6]:   # Schnee, Stadt: nur hell und dunkel
		m.set_shader_parameter("dry", Vector3(1.05, 1.05, 1.05))
		m.set_shader_parameter("lush", Vector3(0.88, 0.90, 0.93))
	if not _cache.has("grass_list"):
		_cache["grass_list"] = []
	(_cache["grass_list"] as Array).append(m)
	_cache[key] = m
	return m


static func _patch_noise() -> ImageTexture:
	if _cache.has("patch_noise"):
		return _cache["patch_noise"]
	var nz := FastNoiseLite.new()
	nz.seed = 911
	nz.frequency = 0.02
	nz.fractal_octaves = 3
	var img := nz.get_seamless_image(256, 256)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["patch_noise"] = tex
	return tex


## Strecke weiterschieben: die Bodenflecken ziehen mit der Landschaft vorbei.
static func update_ground(distance: float) -> void:
	update_paint(distance)
	if _cache.has("grass_list"):
		for m in _cache["grass_list"]:
			(m as ShaderMaterial).set_shader_parameter("course_distance", distance)


static func update_lake_weather(haze: Color, raining: bool, render_scale: float = 1.0, distance: float = 0.0) -> void:
	for material in [lake_shore(), _lake_mat()]:
		material.set_shader_parameter("haze_c", haze)
		material.set_shader_parameter("wet", 1.0 if raining else 0.0)
		material.set_shader_parameter("fine_detail", render_scale >= 0.8)
		material.set_shader_parameter("course_distance", distance)

static func alpine_asphalt(half_width: float, length: float) -> StandardMaterial3D:
	return road_asphalt(half_width, length, 4)


static func road_asphalt(half_width: float, length: float, biome: int = -1) -> StandardMaterial3D:
	var bio := Settings.biome if biome < 0 else biome
	var key := "road_asphalt_%s_%s_%s_%s" % [bio, half_width, length, Settings.rain]
	if _cache.has(key):
		return _cache[key]
	var maps := _asphalt_textures()
	var tint: Color = Biomes.style(bio)["road"]
	var m := StandardMaterial3D.new()
	# Fotoasphalt (Poly Haven asphalt_02, CC0): graues Detail mit Rissen, Mittel 0,75 statt 0,64 -> Farbe angleichen
	m.albedo_texture = load("res://textures/surfaces/asphalt.jpg")
	m.albedo_color = (tint * 0.72 if Settings.rain else tint) * 0.86
	m.albedo_color.a = 1.0
	m.normal_enabled = true
	m.normal_texture = load("res://textures/surfaces/asphalt_n.jpg")
	m.normal_scale = 0.35 if bio == 2 else 0.5
	m.roughness_texture = maps["roughness"]
	m.roughness = (0.20 if bio in [3, 6] else 0.24) if Settings.rain else 0.96   # nass: glatt genug für Spiegelungen (SSR)
	m.uv1_scale = Vector3(half_width * 2.0 / 4.0, length / 4.0, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func _linear_rgb(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


static func alpine_shoulder(length: float) -> ShaderMaterial:
	return road_shoulder(length, 4)


## All shoulders stay opaque and share one shader; city gutters meet raised kerbs.
static func road_shoulder(length: float, biome: int = -1) -> ShaderMaterial:
	var bio := Settings.biome if biome < 0 else biome
	var key := "road_shoulder_%s_%s_%s" % [bio, length, Settings.rain]
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("shoulder_shader"):
		var shader := Shader.new()
		shader.code = Shaders.ROAD_SHOULDER_SHADER
		_cache["shoulder_shader"] = shader
	var p := Biomes.style(bio)
	var m := ShaderMaterial.new()
	m.shader = _cache["shoulder_shader"]
	m.set_shader_parameter("asphalt", _asphalt_textures()["color"])
	m.set_shader_parameter("grain", _noise_texture())
	m.set_shader_parameter("terrain_grain", _terrain_textures(p["terrain"])["color"])
	m.set_shader_parameter("road_tint", _linear_rgb(p["road"]))
	m.set_shader_parameter("wet_road_tint", _linear_rgb(p["road"] * 0.72))
	m.set_shader_parameter("gravel_tint", _linear_rgb(p["gravel"]))
	m.set_shader_parameter("terrain_tint", _linear_rgb(p["ground"]))
	m.set_shader_parameter("shoulder_width", 1.5 if bio in [3, 6] else 3.6)
	m.set_shader_parameter("edge_drop", 0.0 if bio in [3, 6] else 0.32)
	m.set_shader_parameter("segment_length", length)
	m.set_shader_parameter("wet", 1.0 if Settings.rain else 0.0)
	_cache[key] = m
	return m


## Deterministic, reusable ground maps: sand ripples, soft snow, soil and paving.
static func _terrain_textures(kind: String) -> Dictionary:
	var key := "terrain_maps_" + kind
	if _cache.has(key):
		return _cache[key]
	var nz := FastNoiseLite.new()
	nz.seed = 3197
	nz.frequency = 0.065
	var base := nz.get_seamless_image(128, 128)
	var color := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var height := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rough := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var n := base.get_pixel(x, y).r
			var ripple := sin(TAU * (float(y) * 8.0 / 128.0 + sin(TAU * float(x) / 128.0) * 0.22))
			var v := 0.73 + n * 0.16
			var h := n * 0.25 + 0.4
			if kind == "sand":
				v += ripple * 0.035
				h += ripple * 0.10
			elif kind == "snow":
				v = 0.91 + n * 0.07
				h = 0.48 + n * 0.08
			elif kind == "soil" or kind == "grass":
				v = 0.66 + n * 0.22
			elif kind == "paving":
				var grout := x % 32 < 2 or y % 32 < 2
				v = 0.55 if grout else 0.84 + n * 0.10
				h = 0.42 if grout else 0.52 + n * 0.02
			color.set_pixel(x, y, Color(v, v, v))
			height.set_pixel(x, y, Color(h, h, h))
			var r := 0.80 + n * 0.17
			rough.set_pixel(x, y, Color(r, r, r))
	height.bump_map_to_normal_map(1.3)
	for image in [color, height, rough]:
		image.generate_mipmaps()
	var maps := {"color": ImageTexture.create_from_image(color), "normal": ImageTexture.create_from_image(height), "roughness": ImageTexture.create_from_image(rough)}
	if kind == "grass" or kind == "soil":   # Fotoboden (Poly Haven leafy_grass / forest_leaves_02, CC0)
		maps["color"] = load("res://textures/surfaces/%s.jpg" % kind)
		maps["normal"] = load("res://textures/surfaces/%s_n.jpg" % kind)
	_cache[key] = maps
	return maps


static func scenery_rock(biome: int) -> StandardMaterial3D:
	var key := "scenery_rock_%s_%s" % [biome, Settings.rain]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/alp_rock_color.jpg")
	m.albedo_color = Biomes.style(biome)["rock"]
	m.vertex_color_use_as_albedo = true
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 3.0
	m.normal_enabled = true
	m.normal_texture = load("res://textures/alp_rock_normal.jpg")
	m.normal_scale = 0.22
	m.roughness = 0.75 if Settings.rain else 0.94
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func pavement(length: float) -> StandardMaterial3D:
	return ground_mat("paving", Color(0.58, 0.59, 0.61), Vector2(6.175, length / 2.0), 0.92)


# ---------------------------------------------------------------- Material-Helfer
static func mat(color: Color, metallic: float = 0.0, rough: float = 0.7, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	return m


## Gemeinsam genutztes Material (spart Speicher): wird nur einmal angelegt.
static func shared(key: String, color: Color, metallic: float = 0.0, rough: float = 0.7, emit: float = 0.0) -> StandardMaterial3D:
	if not _cache.has(key):
		_cache[key] = mat(color, metallic, rough, emit)
	return _cache[key]


## Fotostrukturen für Gebäude (Poly Haven, CC0; siehe textures/surfaces/LICENSE.txt).
## Schlüsselanfang -> [Textur, Wiederholungen je Meter, Stärke der Normalenkarte]. Die Texturen sind graue Details
## (mittlere Helligkeit 0,75), die Spielfarbe färbt sie ein.
const SURFACE_KEYS := [
	["vplaster", "plaster", 0.35, 0.6], ["tfac", "plaster", 0.35, 0.6], ["trath", "plaster", 0.35, 0.6],
	["tchurch", "plaster", 0.35, 0.6], ["vchurch", "plaster", 0.35, 0.6], ["cvilla_w", "plaster", 0.35, 0.6],
	["cfish_top", "plaster", 0.35, 0.6], ["cfish_", "plaster", 0.35, 0.6], ["cwall", "plaster", 0.35, 0.6],
	["tgate", "stone", 0.45, 1.0], ["vroof", "roof", 0.55, 1.0], ["troof", "roof", 0.55, 1.0], ["cterra", "roof", 0.55, 1.0],
	["vstone", "stone", 0.45, 1.0], ["tstone", "stone", 0.45, 1.0], ["vchimney", "stone", 0.6, 1.0],
	["vbarn_", "planks", 0.45, 1.0], ["vbarndoor", "planks", 0.6, 1.0], ["vdoor", "planks", 0.8, 1.0],
	["vbeam", "planks", 0.8, 0.6], ["vfence", "planks", 0.8, 0.8], ["tstallwood", "planks", 0.6, 0.8],
	["cpergola", "planks", 0.8, 0.8], ["vpost", "planks", 0.8, 0.8],
	["vleaf2", "leaves", 1.1, 0.9], ["vhedge", "leaves", 1.1, 0.9], ["tleaf", "leaves", 0.9, 0.9],
]


static func _surface_entry(key: String) -> Array:
	if key.begins_with("cwall_cap"):
		return []
	for e in SURFACE_KEYS:
		if key.begins_with(e[0]):
			return e
	return []


## Wie shared(), aber Wände, Dächer, Stein und Holz bekommen eine Fotostruktur mit Relief (objektbezogenes Triplanar,
## damit die Struktur auf den wandernden Häusern nicht schwimmt).
static func detailed(key: String, color: Color, metallic: float = 0.0, rough: float = 0.7) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := mat(color, metallic, rough)
	var e := _surface_entry(key)
	if not e.is_empty():
		m.albedo_texture = load("res://textures/surfaces/%s.jpg" % e[1])
		m.albedo_color = Color(minf(color.r / 0.75, 1.6), minf(color.g / 0.75, 1.6), minf(color.b / 0.75, 1.6), color.a)
		m.normal_enabled = true
		m.normal_texture = load("res://textures/surfaces/%s_n.jpg" % e[1])
		m.normal_scale = e[3]
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE * float(e[2])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func _noise_texture() -> ImageTexture:
	if _cache.has("noise_tex"):
		return _cache["noise_tex"]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.05
	n.seed = 7
	var size := 128
	var base := n.get_seamless_image(size, size)
	var grain := RandomNumberGenerator.new()
	grain.seed = 11
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := base.get_pixel(x, y).r            # 0..1
			var g := 0.78 + (v - 0.5) * 0.35 + grain.randf_range(-0.07, 0.07)
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["noise_tex"] = tex
	return tex


## Boden-/Straßenmaterial: graue Rauschtextur, mit `tint` eingefärbt.
static func ground_mat(key: String, tint: Color, uv_scale: Vector2, rough: float = 0.95) -> StandardMaterial3D:
	var terrain := key.begins_with("grass") or key == "paving"
	key = key + "_b%d%s_%s_%s_%s" % [Settings.biome, "r" if Settings.rain else "", tint, uv_scale, rough]
	if _cache.has(key):
		return _cache[key]
	if Settings.rain:   # nass: dunkler und glänzend
		tint = Color(tint.r * 0.70, tint.g * 0.70, tint.b * 0.72)
		rough = rough * 0.4
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _noise_texture()
	if terrain:
		var maps := _terrain_textures(Biomes.style(Settings.biome)["terrain"])
		m.albedo_texture = maps["color"]
		m.normal_enabled = true
		m.normal_texture = maps["normal"]
		m.normal_scale = 0.10 if Settings.biome == 2 else 0.20
		m.roughness_texture = maps["roughness"]
		if Settings.biome == 2:
			rough = 0.80 if Settings.rain else 0.98
	m.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = rough
	_cache[key] = m
	return m


static func _hazard_texture() -> ImageTexture:
	if _cache.has("hazard_tex"):
		return _cache["hazard_tex"]
	var size := 64
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var stripe := int((x + y) / 16) % 2 == 0
			img.set_pixel(x, y, Color(1.0, 0.78, 0.05) if stripe else Color(0.08, 0.08, 0.08))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["hazard_tex"] = tex
	return tex


static func _rumble_texture() -> ImageTexture:
	if _cache.has("rumble_tex"):
		return _cache["rumble_tex"]
	var img := Image.create(1, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.60, 0.12, 0.10))
	img.set_pixel(0, 1, Color(0.80, 0.80, 0.78))
	var tex := ImageTexture.create_from_image(img)
	_cache["rumble_tex"] = tex
	return tex


static func _wear_mat(seg_l: float) -> StandardMaterial3D:
	if _cache.has("wear_mat"):
		return _cache["wear_mat"]
	var w := 128
	var h := 64
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for x in w:
		var u := float(x) / float(w)
		var a := 0.0
		for lane in [0.1667, 0.5, 0.8333]:
			for off in [-0.067, 0.067]:
				var d := (u - float(lane) - float(off)) / 0.024
				a += exp(-d * d)
		a = clampf(a, 0.0, 1.0) * 0.32
		for y in h:
			img.set_pixel(x, y, Color(0.02, 0.02, 0.02, a * rng.randf_range(0.5, 1.0)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.uv1_scale = Vector3(1.0, seg_l / 5.0, 1.0)
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache["wear_mat"] = m
	return m


## Farben der vorgetäuschten Lackspiegelung passend zu Umgebung, Tageszeit und Wetter.
static func _paint_env(m: ShaderMaterial) -> void:
	var st: Dictionary = Biomes.style(Settings.biome)
	var fog: Color = st["fog"]
	var ground: Color = st["ground"]
	var k := 1.0
	if Settings.night:
		k = 0.10
	elif Settings.rain:
		k = 0.55
	elif Settings.tod != Constants.TOD_DAY:
		k = 0.75
	var sky := fog.lerp(Color(0.55, 0.70, 0.95), 0.45)
	m.set_shader_parameter("env_sky", sky * k)
	m.set_shader_parameter("env_horizon", fog.lightened(0.12) * k)
	m.set_shader_parameter("env_ground", Color(0.07, 0.07, 0.08) * (0.5 + 0.5 * k))
	var sil := ground.darkened(0.55)
	if Settings.biome in [1, 2]:   # Wüste, Schnee: Felsen und dunkle Fichten
		sil = Color(0.25, 0.22, 0.20)
	elif Settings.biome in [3, 6, 7]:   # Stadt, Kleinstadt, Küste: Häuserreihen
		sil = Color(0.32, 0.30, 0.30)
	m.set_shader_parameter("env_sil", sil * k)
	m.set_shader_parameter("env_strength", 0.35 if Settings.night else 0.6)


## Strecke weiterschieben: die gespiegelte Silhouette auf dem Lack zieht mit.
static func update_paint(distance: float) -> void:
	if _cache.has("paint_list"):
		for m in _cache["paint_list"]:
			(m as ShaderMaterial).set_shader_parameter("env_scroll", distance)


## Lack für die grab3d-Modelle: derselbe Lack-Shader, aber Farbe, Normalen und Rauheit aus den Texturen des Modells;
## nur die Lackflächen (Maske) bekommen die Spielfarbe. Gleiche Farbe + Modell = gleiches Material (Cache).
static func g3d_paint(model: String, color: Color, body_src: StandardMaterial3D, mask: Texture2D, template: ShaderMaterial = null) -> ShaderMaterial:
	var key := "g3dpaint_%s_%s_b%d_t%d_%s%s" % [model, color.to_html(), Settings.biome, Settings.tod, Settings.night, Settings.rain]
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("g3d_shader"):
		var code := Shaders.PAINT_SHADER.replace("uniform float glass_amount = 0.0;", """uniform float glass_amount = 0.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_disable;
uniform float recolor = 1.0;""")
		code = code.replace("	vec3 paint = base_color * vc;", """	vec3 mk = texture(mask_tex, UV).rgb;
	float pm = mk.r * recolor;
	vec4 orm = texture(orm_tex, UV);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	vec3 paint = mix(texture(albedo_tex, UV).rgb * 0.82, base_color * min(mk.g * 2.0, 1.0) * 0.92, pm);""")
		code = code.replace("	METALLIC = mix(0.18, 0.0, gl);", "	METALLIC = mix(mix(orm.b, 0.18, pm), 0.0, gl);")
		code = code.replace("	ROUGHNESS = mix(0.32, 0.04, gl);", "	ROUGHNESS = mix(mix(orm.g, 0.32, pm), 0.04, gl);")
		code = code.replace("	CLEARCOAT = (1.0 - gl) * (1.0 - down);", "	CLEARCOAT = (1.0 - gl) * (1.0 - down) * pm;")
		code = code.replace("	float refl = mix(min(0.05 + 0.40 * fres, 0.38), 0.22 + 0.70 * fr, gl);", "	float refl = mix(min(0.05 + 0.40 * fres, 0.38) * mix(0.2, 1.0, pm), 0.22 + 0.70 * fr, gl);")
		code = code.replace("env * refl * env_strength", "env * refl * env_strength * 0.7")   # Textur trägt schon Licht und Glanz: weniger Zusatzspiegelung
		var sh := Shader.new()
		sh.code = code
		var gsh := Shader.new()
		gsh.code = code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode blend_mix, depth_draw_opaque;\nuniform float alpha = 1.0;").replace("// GHOST_ALPHA", "ALPHA = alpha;")
		_cache["g3d_shader"] = sh
		_cache["g3d_shader_ghost"] = gsh
	var m := ShaderMaterial.new()
	m.shader = _cache["g3d_shader"]
	var gm := ShaderMaterial.new()
	gm.shader = _cache["g3d_shader_ghost"]
	gm.set_shader_parameter("alpha", 0.35)
	for mat in [m, gm]:
		if template != null:
			for p in ["albedo_tex", "mask_tex", "normal_tex", "orm_tex"]:
				mat.set_shader_parameter(p, template.get_shader_parameter(p))
		else:
			mat.set_shader_parameter("albedo_tex", body_src.albedo_texture if body_src != null else null)
			mat.set_shader_parameter("normal_tex", body_src.normal_texture if body_src != null else null)
			mat.set_shader_parameter("orm_tex", body_src.roughness_texture if body_src != null else null)
			mat.set_shader_parameter("mask_tex", mask)
		mat.set_shader_parameter("base_color", color)
		_paint_env(mat)
	m.set_meta("ghost", gm)
	if not _cache.has("paint_list"):
		_cache["paint_list"] = []
	(_cache["paint_list"] as Array).append(m)
	(_cache["paint_list"] as Array).append(gm)
	_cache[key] = m
	return m


## Scheiben der Modellautos: Lack-Shader im Glasmodus (dunkel, spiegelt Himmel und Horizont, Glanzstreifen).
static func glass_mat() -> Material:
	var key := "glass2_b%d_t%d_%s%s" % [Settings.biome, Settings.tod, Settings.night, Settings.rain]
	if _cache.has(key):
		return _cache[key]
	var m := (_paint_mat(Color(0.5, 0.5, 0.5)) as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("glass_amount", 1.0)
	var gm := (m.get_meta("ghost") as ShaderMaterial).duplicate() as ShaderMaterial
	gm.set_shader_parameter("glass_amount", 1.0)
	m.set_meta("ghost", gm)
	(_cache["paint_list"] as Array).append(m)
	(_cache["paint_list"] as Array).append(gm)
	_cache[key] = m
	return m


static func _paint_mat(color: Color) -> Material:
	var key := "paint3_%s_b%d_t%d_%s%s" % [color.to_html(), Settings.biome, Settings.tod, Settings.night, Settings.rain]
	if _cache.has(key):
		return _cache[key]
	# Alle Lackfarben teilen EIN Shader-Objekt (nur der Parameter base_color unterscheidet sich): ein eigenes Shader-Objekt
	# je Farbe wurde jeweils neu übersetzt, das gab einen Ruckler, sobald eine neue Farbe zum ersten Mal im Bild war.
	if not _cache.has("paint_shader"):
		var sh0 := Shader.new()
		sh0.code = Shaders.PAINT_SHADER
		_cache["paint_shader"] = sh0
		var gsh0 := Shader.new()
		gsh0.code = Shaders.PAINT_SHADER.replace("shader_type spatial;", "shader_type spatial;\nrender_mode blend_mix, depth_draw_opaque;\nuniform float alpha = 1.0;").replace("// GHOST_ALPHA", "ALPHA = alpha;")
		_cache["paint_shader_ghost"] = gsh0
	var m := ShaderMaterial.new()
	m.shader = _cache["paint_shader"]
	m.set_shader_parameter("base_color", color)
	# Variante für den Geist-Modus (durchsichtig), wird von main.gd bei Bedarf eingesetzt
	var gm := ShaderMaterial.new()
	gm.shader = _cache["paint_shader_ghost"]
	gm.set_shader_parameter("base_color", color)
	gm.set_shader_parameter("alpha", 0.35)
	_paint_env(m)
	_paint_env(gm)
	m.set_meta("ghost", gm)
	if not _cache.has("paint_list"):
		_cache["paint_list"] = []
	(_cache["paint_list"] as Array).append(m)
	(_cache["paint_list"] as Array).append(gm)
	_cache[key] = m
	return m


static func _puddle_mat() -> StandardMaterial3D:
	if _cache.has("puddle_mat"):
		return _cache["puddle_mat"]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var nz := Geometry._noise(321)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			d += nz.get_noise_2d(float(x) * 0.9, float(y) * 0.9) * 0.25
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, (1.0 - smoothstep(0.40, 0.98, d)) * 0.32))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(0.10, 0.12, 0.14)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.30
	m.metallic_specular = 0.35
	_cache["puddle_mat"] = m
	return m


## Fels mit echter Textur (dreiseitig projiziert, braucht keine UV-Koordinaten). tile = Kantenlänge einer Kachel in m.
static func _rock_mat(key: String, tint: Color, tile: float, vertex_colors: bool = false) -> StandardMaterial3D:
	var k := "rockmat_%s_%s_%s_%s" % [key, tint, tile, vertex_colors]
	if _cache.has(k):
		return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/alp_rock_color.jpg")
	m.albedo_color = tint.lerp(ALPINE_ROCK_TINT, 0.65)
	m.vertex_color_use_as_albedo = vertex_colors   # Farbe der Vertices mal Textur
	m.normal_enabled = true
	m.normal_texture = load("res://textures/alp_rock_normal.jpg")
	m.normal_scale = 0.42
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.90
	_cache[k] = m
	return m


## Wasser: dunkel, glatt, spiegelt den Himmel; feine Wellen nur als Normalenkarte, Dunst nach Entfernung.
## Matte, fine-grained concrete shared by bridge decks, piers and tunnel portals.
static func infrastructure(tint: Color = Color("929990")) -> StandardMaterial3D:
	var key := "infrastructure_%s" % tint
	if _cache.has(key): return _cache[key]
	if not _cache.has("concrete_grain"):
		var noise := FastNoiseLite.new()
		noise.seed = 604
		noise.frequency = 0.3
		var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var grain := 0.86 + noise.get_noise_2d(x, y) * 0.13
				image.set_pixel(x, y, Color(grain, grain, grain))
		image.generate_mipmaps()
		_cache["concrete_grain"] = ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = _cache["concrete_grain"]
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.55
	material.roughness = 0.92
	material.metallic_specular = 0.18
	_cache[key] = material
	return material

static func _lake_mat() -> ShaderMaterial:
	if _cache.has("lake_mat"):
		return _cache["lake_mat"]
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.045
	nz.seed = 23
	var img := nz.get_seamless_image(128, 128)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(1.4)
	img.generate_mipmaps()
	var sh := Shader.new()
	sh.code = Shaders.LAKE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("waves", ImageTexture.create_from_image(img))
	_cache["lake_mat"] = m
	return m


static func _stamp(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


## Blattbüschel: viele kleine, sich überlappende Blätter in einem unregelmäßigen Kreis.
static func _leaf_tex() -> ImageTexture:
	if _cache.has("leaf_tex"):
		return _cache["leaf_tex"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.45, 0.6, 0.25, 0.0))
	for i in 95:
		var a := rng.randf() * TAU
		var d := 56.0 * sqrt(rng.randf())
		var cx := 64.0 + cos(a) * d
		var cy := 64.0 + sin(a) * d
		var ang := rng.randf() * PI
		var rx := rng.randf_range(4.5, 7.0)
		var ry := rng.randf_range(9.0, 14.0)
		var v := rng.randf_range(0.5, 1.0)
		var base := Color(0.55 * v + 0.2, 0.80 * v + 0.12, 0.38 * v + 0.05)
		var ca := cos(ang)
		var sa := sin(ang)
		for py in range(int(cy) - 16, int(cy) + 17):
			for px in range(int(cx) - 16, int(cx) + 17):
				var dx := float(px) - cx
				var dy := float(py) - cy
				var lx := dx * ca + dy * sa
				var ly := -dx * sa + dy * ca
				var e := (lx / rx) * (lx / rx) + (ly / ry) * (ly / ry)
				if e <= 1.0:
					var shade := 0.82 + 0.28 * (-ly / ry) * 0.5 + 0.1
					if absf(lx) < 0.8:
						shade *= 0.82   # Mittelrippe
					var c := Color(base.r * shade, base.g * shade, base.b * shade, 1.0)
					_stamp(img, px, py, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache["leaf_tex"] = t
	return t


## Nadelzweig: Mittelrippe mit vielen schräg nach vorn stehenden Nadeln.
static func _frond_tex() -> ImageTexture:
	if _cache.has("frond_tex"):
		return _cache["frond_tex"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.3, 0.5, 0.3, 0.0))
	for k in 58:
		var t := float(k) / 57.0
		var y := 122.0 - t * 116.0
		var len := 52.0 * (1.0 - t * 0.8) + rng.randf_range(-3.0, 3.0)
		for side in [-1.0, 1.0]:
			var a := deg_to_rad(rng.randf_range(38.0, 58.0))
			var v := rng.randf_range(0.55, 1.0)
			var col := Color(0.30 * v + 0.12, 0.62 * v + 0.14, 0.34 * v + 0.10, 1.0)
			var steps := int(len)
			for st in steps:
				var f := float(st)
				var px := 64.0 + float(side) * f * cos(a)
				var py := y - f * sin(a)
				var shade := 0.75 + 0.35 * (f / len)
				var c := Color(col.r * shade, col.g * shade, col.b * shade, 1.0)
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						if absi(ox) + absi(oy) <= 1:
							_stamp(img, int(px) + ox, int(py) + oy, c)
	for yy in range(4, 124):
		for ox in range(-1, 2):
			_stamp(img, 64 + ox, yy, Color(0.28, 0.20, 0.12, 1.0))
	img.generate_mipmaps()
	var tx := ImageTexture.create_from_image(img)
	_cache["frond_tex"] = tx
	return tx


## Laub aus Fototexturen (Poly Haven, CC0; siehe textures/foliage/LICENSE.txt): Textur und Helligkeitsfaktor.
const PHOTO_FOLIAGE := {
	"photo_leaf": ["leaf_green", 2.0],
	"photo_leaf2": ["leaf_green2", 2.0],
	"photo_autumn_y": ["leaf_autumn_yellow", 2.3],
	"photo_autumn_o": ["leaf_autumn_orange", 2.4],
	"photo_autumn_r": ["leaf_autumn_red", 2.5],
	"photo_bush": ["bush", 2.1],
	"photo_fir": ["fir_branch", 2.0],
	"photo_fir_snow": ["fir_branch", 2.0],
	"photo_fern": ["fern", 2.1],
	"photo_grass": ["grass_strip", 2.0],
}


static func _foliage_mat(kind: String) -> ShaderMaterial:
	var key := "foliage_" + kind
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("foliage_shader"):
		var shader := Shader.new()
		shader.code = Shaders.FOLIAGE_SHADER
		_cache["foliage_shader"] = shader
	var m := ShaderMaterial.new()
	m.shader = _cache["foliage_shader"]
	if PHOTO_FOLIAGE.has(kind):
		var entry: Array = PHOTO_FOLIAGE[kind]
		m.set_shader_parameter("tex", load("res://textures/foliage/%s.png" % entry[0]))
		m.set_shader_parameter("photo", 1.0)
		m.set_shader_parameter("photo_gain", entry[1])
		m.set_shader_parameter("cutoff", 0.38)
	else:
		m.set_shader_parameter("tex", _leaf_tex() if kind == "leaf" else _frond_tex())
	m.set_shader_parameter("snow", 1.0 if kind.ends_with("_snow") else 0.0)
	_cache[key] = m
	return m


## Shared subtle bark/plank grain. World projection also works on merged tree meshes.
static func timber(tint: Color, vertex_colors: bool = false) -> StandardMaterial3D:
	var key := "timber_%s_%s" % [tint, vertex_colors]
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("bark_grain"):
		var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.seed = 314
		noise.frequency = 0.16
		for y in 64:
			for x in 64:
				var value := 0.84 + 0.10 * noise.get_noise_2d(x * 2.0, y * 0.18) + 0.04 * sin(float(x) * 1.7)
				image.set_pixel(x, y, Color(value, value, value))
		image.generate_mipmaps()
		_cache["bark_grain"] = ImageTexture.create_from_image(image)
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = vertex_colors
	m.albedo_texture = _cache["bark_grain"]
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.6, 0.5, 1.6)
	m.roughness = 0.92
	m.metallic_specular = 0.18
	_cache[key] = m
	return m

static func _wood_mat() -> StandardMaterial3D:
	return timber(Color.WHITE, true)


## Material für Low-Poly-Pflanzen: Vertexfarben, beidseitig sichtbar (Blätter sind dünne Flächen).
static func _lp_mat() -> StandardMaterial3D:
	var m := shared("lp_mat", Color.WHITE, 0.0, 0.85) as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Berghang-Stück. k_far/k_near (pro Instanz) skalieren die Höhe am hinteren/vorderen Rand,
## damit der Hang an den Enden stufenlos auf Geländehöhe ausläuft.
static func _hill_mat() -> ShaderMaterial:
	if not _cache.has("hill_shader_mat"):
		var sh := Shader.new()
		sh.code = Shaders.HILL_SHADER
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("rock_tex", load("res://textures/alp_rock_color.jpg"))
		_cache["hill_shader_mat"] = sm
	return _cache["hill_shader_mat"]


## Material des Bergs über dem Tunnel: wie die Hänge, aber mit Rückseitenauswahl: die Kamera kann bei steiler Straße
## durch das Dach rutschen und soll dann nach draußen sehen statt ins dunkle Innere.
static func _mound_mat() -> ShaderMaterial:
	if not _cache.has("mound_shader_mat"):
		var sh := Shader.new()
		sh.code = Shaders.HILL_SHADER.replace("cull_disabled", "cull_back")
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("rock_tex", load("res://textures/alp_rock_color.jpg"))
		_cache["mound_shader_mat"] = sm
	return _cache["mound_shader_mat"]


# ---------------------------------------------------------------- Stadt: Straßenrand
static func _pavement_texture() -> ImageTexture:
	if _cache.has("pave_tex"):
		return _cache["pave_tex"]
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	var pr := RandomNumberGenerator.new()
	pr.seed = 31
	var shade := [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		shade[i] = pr.randf_range(-0.06, 0.06)
	for y in 64:
		for x in 64:
			var tile := (y / 32) * 2 + (x / 32)
			var v := 0.86 + float(shade[tile]) + pr.randf_range(-0.025, 0.025)
			if x % 32 < 2 or y % 32 < 2:
				v = 0.58
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["pave_tex"] = tex
	return tex


static func _city_mat(pal: int, sd: float) -> ShaderMaterial:
	var key := "city_mat3_%d_%d_%d_%s" % [pal, int(sd), int(Settings.window_glow() * 100.0), Settings.rain]
	if _cache.has(key):
		return _cache[key]
	var walls := [Color(0.74, 0.71, 0.66), Color(0.56, 0.59, 0.64), Color(0.62, 0.38, 0.30), Color(0.80, 0.80, 0.82), Color(0.26, 0.34, 0.46), Color(0.72, 0.64, 0.50)]
	var awns := [Color("a76a52"), Color("466e67"), Color("51677c"), Color("b18d57"), Color("736674")]
	var m := ShaderMaterial.new()
	if not _cache.has("city_shader"):
		var sh := Shader.new()
		sh.code = Shaders.CITY_SHADER
		_cache["city_shader"] = sh
	m.shader = _cache["city_shader"]
	m.set_shader_parameter("surface_grain", _terrain_textures("paving")["color"])
	m.set_shader_parameter("wet", 1.0 if Settings.rain else 0.0)
	m.set_shader_parameter("wall", walls[pal % walls.size()])
	m.set_shader_parameter("glass", Color(0.26, 0.36, 0.48) if pal % 6 == 4 else Color(0.30, 0.42, 0.54))
	m.set_shader_parameter("awn", awns[int(sd) % awns.size()])
	m.set_shader_parameter("night", Settings.window_glow())
	m.set_shader_parameter("seed", sd)
	_cache[key] = m
	return m


# ---------------------------------------------------------------- Checkpoint- und Zielbogen
static func _checker_mat(cols: int, rows: int) -> StandardMaterial3D:
	var img := Image.create(cols, rows, false, Image.FORMAT_RGBA8)
	for y in rows:
		for x in cols:
			img.set_pixel(x, y, Color(0.05, 0.05, 0.06) if (x + y) % 2 == 0 else Color(0.97, 0.97, 0.97))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
