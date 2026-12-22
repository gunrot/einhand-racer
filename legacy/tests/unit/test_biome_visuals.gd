extends GutTest

const Gfx := preload("res://gfx.gd")
const Materials := preload("res://gfx/materials.gd")
const Biomes := preload("res://gfx/biomes.gd")
const SkyGraphics := preload("res://gfx/sky.gd")

var _state: Array


func before_each() -> void:
	_state = [Gfx.biome, Gfx.rain, Gfx.tod, Gfx.night, Gfx.sky3d]
	Gfx.rain = false
	Gfx.set_tod(Gfx.TOD_DAY)


func after_each() -> void:
	Gfx.biome = _state[0]
	Gfx.rain = _state[1]
	Gfx.tod = _state[2]
	Gfx.night = _state[3]
	Gfx.sky3d = _state[4]


func _has_material(root: Node, material: Material) -> bool:
	if root is MeshInstance3D:
		for surface in root.mesh.get_surface_count():
			if root.get_active_material(surface) == material:
				return true
	for child in root.get_children():
		if _has_material(child, material):
			return true
	return false


func test_roads_have_distinct_palettes_but_share_maps_without_weather_leaking() -> void:
	var colors: Array = []
	var shared_texture: Texture2D
	for biome in [0, 1, 2, 3, 4, 5]:
		Gfx.biome = biome
		Gfx.rain = false
		var dry := Materials.road_asphalt(7.5, 8.6)
		assert_false(colors.has(dry.albedo_color))
		colors.append(dry.albedo_color)
		assert_true(dry.normal_enabled)
		if shared_texture != null:
			assert_same(dry.albedo_texture, shared_texture)
		shared_texture = dry.albedo_texture
		Gfx.rain = true
		var wet := Materials.road_asphalt(7.5, 8.6)
		assert_ne(wet, dry)
		assert_same(wet.normal_texture, dry.normal_texture)
		assert_lt(wet.roughness, dry.roughness)
		assert_lt(wet.albedo_color.r, dry.albedo_color.r)
		assert_almost_eq(dry.roughness, 0.96, 0.0001)


func test_each_biome_keeps_its_road_and_opaque_shoulders_after_batching() -> void:
	for biome in [0, 1, 2, 3, 5]:
		Gfx.biome = biome
		var road := Gfx.make_road_piece(8.0, 7.5, 5)
		assert_true(_has_material(road, Materials.road_asphalt(7.5, 8.6)))
		var shoulder := Materials.road_shoulder(8.6)
		assert_true(_has_material(road, shoulder))
		assert_false(shoulder.shader.code.contains("ALPHA ="))
		assert_not_null(shoulder.get_shader_parameter("terrain_grain"))
		if biome == 3:
			assert_eq(float(shoulder.get_shader_parameter("edge_drop")), 0.0)
			assert_true(road.has_meta("sidew"))
			assert_true(road.has_meta("zebra"))
		road.free()


func test_ground_surfaces_have_reusable_distinct_mipmapped_normal_maps() -> void:
	var textures: Array = []
	for biome in [0, 1, 2, 3]:
		Gfx.biome = biome
		var p := Biomes.style(biome)
		var ground := Materials.ground_mat("grass_test", p["ground"], Vector2(4, 2))
		assert_true(ground.normal_enabled)
		assert_true(ground.albedo_texture.get_image().has_mipmaps())
		assert_true(ground.normal_texture.get_image().has_mipmaps())
		assert_false(textures.has(ground.albedo_texture))
		textures.append(ground.albedo_texture)
		assert_same(ground, Materials.ground_mat("grass_test", p["ground"], Vector2(4, 2)))
		assert_ne(ground, Materials.ground_mat("grass_test", p["ground"], Vector2(8, 2)), "UV scale belongs in the cache identity")
		if biome == 2:
			Gfx.rain = true
			assert_gt(Materials.ground_mat("grass_test", p["ground"], Vector2(4, 2)).roughness, 0.7, "snow stays rough instead of turning into a mirror")
			Gfx.rain = false


func test_rock_scenery_uses_biome_materials_and_keeps_vertex_colours() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for entry in [[0, "rock"], [1, "drock"], [1, "butte"], [2, "rock"]]:
		Gfx.biome = entry[0]
		var rock := Gfx.scenery_item(rng, entry[1]) as MeshInstance3D
		assert_not_null(rock)
		var material := rock.material_override as StandardMaterial3D
		assert_same(material, Materials.scenery_rock(entry[0]))
		assert_true(material.vertex_color_use_as_albedo)
		assert_true(material.uv1_triplanar)
		assert_not_null(material.normal_texture)
		rock.free()


func test_city_pavement_and_crossings_keep_shared_road_detail() -> void:
	Gfx.biome = 3
	var road := Gfx.make_road_piece(8.0, 7.5, 5)
	autofree(road)
	var pavement := Materials.pavement(8.6)
	assert_true(_has_material(road.get_meta("sidew"), pavement))
	assert_true(pavement.normal_enabled)
	var crossing: Node3D = road.get_meta("xing")
	assert_true(_has_material(crossing, Materials.road_asphalt(Gfx.CITY_X_REACH / 2.0, 8.0, 3)))
	Gfx.rain = true
	var wet := Materials.pavement(8.6)
	assert_ne(wet, pavement)
	assert_same(wet.normal_texture, pavement.normal_texture)
	assert_lt(wet.roughness, pavement.roughness)


func test_city_facades_share_the_shader_but_keep_weather_and_window_states_separate() -> void:
	Gfx.biome = 3
	var day := Materials._city_mat(2, 7.0)
	var other := Materials._city_mat(3, 8.0)
	assert_same(day.shader, other.shader)
	assert_not_null(day.get_shader_parameter("surface_grain"))
	Gfx.rain = true
	Gfx.set_tod(Gfx.TOD_NIGHT)
	var wet_night := Materials._city_mat(2, 7.0)
	assert_ne(day, wet_night)
	assert_same(day.shader, wet_night.shader)
	assert_eq(float(day.get_shader_parameter("wet")), 0.0)
	assert_eq(float(wet_night.get_shader_parameter("wet")), 1.0)
	assert_gt(float(wet_night.get_shader_parameter("night")), float(day.get_shader_parameter("night")))


func test_night_lighting_does_not_duplicate_or_recolour_physical_surface_materials() -> void:
	for biome in [0, 1, 2, 3]:
		Gfx.biome = biome
		Gfx.set_tod(Gfx.TOD_DAY)
		var day := Materials.road_asphalt(7.5, 8.6)
		Gfx.set_tod(Gfx.TOD_NIGHT)
		assert_same(day, Materials.road_asphalt(7.5, 8.6))


func test_both_sky_paths_use_readable_biome_specific_lighting_targets() -> void:
	Gfx.sky3d = false
	for biome in [0, 1, 2, 3]:
		Gfx.biome = biome
		var day := Biomes.lighting(biome, 0.0, 0.0, 0.0, false)
		var night := Biomes.lighting(biome, 1.0, 1.0, 0.0, true)
		assert_gt(float(night["exposure"]), float(day["exposure"]))
		assert_lt(float(night["saturation"]), float(day["saturation"]))
		var root := Node3D.new()
		SkyGraphics.build_sky_and_light(root)
		for node in root.get_children():
			if node is WorldEnvironment:
				assert_almost_eq(node.environment.tonemap_exposure, float(day["exposure"]), 0.0001)
				var atmosphere := preload("res://gfx/atmosphere.gd").profile(biome, Gfx.tod, Gfx.rain)
				assert_almost_eq(node.environment.fog_density, float(atmosphere["density"]), 0.0001)
		root.free()
	assert_gt(Biomes.style(1)["sun"].r, Biomes.style(1)["sun"].b)
	assert_gt(Biomes.style(2)["fog"].b, Biomes.style(2)["fog"].r)


func test_backdrops_release_every_node_including_the_city_mountain_replacement() -> void:
	Gfx.sky3d = true
	var before := Node.get_orphan_node_ids()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for biome in [0, 1, 2, 3, 4]:
		Gfx.biome = biome
		var root := Node3D.new()
		SkyGraphics.build_backdrop(root, rng)
		root.free()
	assert_eq(Node.get_orphan_node_ids(), before)


func test_mountains_are_baked_once_and_shown_as_a_texture() -> void:
	Gfx.biome = 4
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	SkyGraphics.build_backdrop(root, rng)
	var bake := root.find_child("MountainBake", true, false) as SubViewport
	assert_not_null(bake, "Back-Viewport für die Berge")
	assert_true(bake.transparent_bg and bake.own_world_3d, "eigene Welt, durchsichtiger Himmel")
	var raymarch := bake.find_child("Mountains", true, false) as MeshInstance3D
	assert_not_null(raymarch, "Sky3D findet den Raymarcher weiter unter dem Namen Mountains")
	assert_true((raymarch.material_override as ShaderMaterial).get_shader_parameter("bake"), "Raymarcher rechnet in die Textur")
	var view := root.find_child("MountainsView", true, false) as MeshInstance3D
	assert_not_null(view, "sichtbare Fläche")
	assert_same((view.material_override as ShaderMaterial).get_shader_parameter("baked"), bake.get_texture(), "zeigt die gebackene Textur")
	assert_eq(bake.render_target_update_mode, SubViewport.UPDATE_DISABLED, "rechnet nur bei Änderungen")
	root.free()


func test_mountain_bake_size_stays_within_limits() -> void:
	var s: Vector2i = SkyGraphics.mountain_bake_size()
	assert_between(s.x, 1024, 4096)
	assert_eq(s.y, s.x / 2)


func test_light_effects_follow_the_quality_level() -> void:
	const Post := preload("res://gfx/post.gd")
	var env := Environment.new()
	Post.apply(env, 0)
	assert_false(env.ssao_enabled, "Stufe 0: keine Kontaktschatten")
	assert_not_null(env.adjustment_color_correction, "Farb-Grading gehört zum Look: immer an")
	Post.apply(env, 2)
	assert_eq(env.ssao_enabled, Post.available(), "Kontaktschatten nur im Forward+-Renderer")
	Gfx.rain = true
	Post.apply(env, 2)
	assert_false(env.ssr_enabled or env.volumetric_fog_enabled, "keine teuren Spiegelungen/Lichtnebel")
	Gfx.rain = false


func test_grass_gets_large_colour_patches_in_one_pass() -> void:
	Gfx.biome = 4
	var m := Materials.grass_mat("grass_patch_test", Color(0.3, 0.5, 0.2), Vector2(4, 2))
	assert_not_null(m.get_shader_parameter("noise"), "Flecken im Grasmaterial selbst")
	assert_null(m.next_pass, "kein zweiter Durchgang")
	assert_same(m, Materials.grass_mat("grass_patch_test", Color(0.3, 0.5, 0.2), Vector2(4, 2)))
