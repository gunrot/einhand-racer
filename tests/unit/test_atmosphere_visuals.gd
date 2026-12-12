extends GutTest
const Atmosphere := preload("res://gfx/atmosphere.gd")
const SkyGraphics := preload("res://gfx/sky.gd")
const Gfx := preload("res://gfx.gd")
const Hud := preload("res://hud.gd")
var original: Array

func before_each() -> void:
	original = [Gfx.biome, Gfx.tod, Gfx.rain, Gfx.sky3d]

func after_each() -> void:
	Gfx.biome = original[0]
	Gfx.set_tod(original[1])
	Gfx.rain = original[2]
	Gfx.sky3d = original[3]

func test_fog_keeps_near_traffic_clear_and_separates_the_distance_in_all_conditions() -> void:
	for biome in Gfx.BIOME_COUNT:
		for tod in 4:
			for wet in [false, true]:
				var p := Atmosphere.profile(biome, tod, wet)
				var density: float = p["density"]
				assert_gt(exp(-density * 50), 0.85, "near-road transmittance")
				assert_lt(exp(-density * 350), 0.75, "distant scenery gets atmosphere")
				var env := Environment.new()
				Atmosphere.apply_fog(env, biome, tod, wet)
				assert_eq(env.fog_height_density, 0.0)
				assert_eq(env.fog_light_color, p["fog"])

func test_twilight_palettes_differ_and_rain_suppresses_stars() -> void:
	var sunrise := Atmosphere.profile(4, 0, false)
	var sunset := Atmosphere.profile(4, 2, false)
	assert_ne(sunrise["upper"], sunset["upper"])
	assert_ne(sunrise["horizon"], sunset["horizon"])
	assert_gt((sunrise["horizon"] as Color).r, (sunrise["horizon"] as Color).b)
	assert_gt((sunset["horizon"] as Color).r, (sunset["horizon"] as Color).b)
	assert_eq(Atmosphere.profile(4, 3, true)["stars"], 0.0)
	assert_lt(Atmosphere.profile(3, 3, false)["stars"], Atmosphere.profile(4, 3, false)["stars"])

func test_horizon_tracks_each_biome_time_and_weather_without_changing_fog_density() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://addons/sky_3d/shaders/SkyMaterial.gdshader")
	for biome in Gfx.BIOME_COUNT:
		for tod in 4:
			for wet in [false, true]:
				var env := Environment.new()
				Atmosphere.apply_fog(env, biome, tod, wet)
				var density := env.fog_density
				Atmosphere.match_horizon(material, env.fog_light_color)
				assert_eq(material.get_shader_parameter("terrain_haze"), env.fog_light_color)
				assert_eq(env.fog_density, density)

func test_fallback_clouds_share_a_soft_mipmapped_texture() -> void:
	var texture := Atmosphere.cloud_texture()
	assert_same(texture, Atmosphere.cloud_texture())
	var image := texture.get_image()
	assert_true(image.has_mipmaps())
	assert_eq(image.get_pixel(0, 0).a, 0.0)
	assert_gt(image.get_pixel(64, 32).a, 0.5)

func test_live_sky_uses_one_fog_layer_and_restrained_clouds_and_stars() -> void:
	Gfx.sky3d = true
	Gfx.biome = 4
	Gfx.set_tod(Gfx.TOD_EVENING)
	Gfx.rain = false
	var root := Node3D.new()
	add_child_autofree(root)
	SkyGraphics.build_sky_and_light(root)
	var sky = root.get_node("Sky3D")
	assert_false(sky.sky.fog_visible)
	assert_true(sky.environment.fog_enabled)
	assert_lt(sky.sky.star_scintillation, 0.25)
	assert_lt(sky.sky.cumulus_coverage, 0.6)
	assert_lt(sky.sky.sun_disk_intensity, 10.0)
	assert_eq(sky.sky.sky_material.get_shader_parameter("terrain_haze"), sky.environment.fog_light_color, "sky and far terrain meet at exactly the same color")

func test_scoring_popups_are_centered_and_clear_of_top_controls() -> void:
	for view in [Vector2(320, 568), Vector2(360, 640), Vector2(1280, 720)]:
		var popup := Hud.scoring_popup_rect(view, 1)
		assert_almost_eq(popup.get_center().x, view.x * 0.5, 0.01)
		assert_true(Rect2(Vector2.ZERO, view).encloses(popup))
		var controls := Hud.layout_rects(view, 1)
		for key in ["health", "actions", "score", "time"]:
			assert_false(popup.intersects(controls[key]), key)
