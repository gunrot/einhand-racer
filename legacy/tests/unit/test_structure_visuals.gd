extends GutTest
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Road := preload("res://gfx/road.gd")

func test_bridge_does_not_project_black_panels_onto_the_lake_basin() -> void:
	var root := Node3D.new()
	autofree(root)
	var bridge: Node3D = Road._alpine_feature_nodes(root, 7.5, 8.0)["brg"]
	var pier := Road.make_pier()
	autofree(pier)
	for part in [bridge, pier]:
		for mesh in part.find_children("*", "MeshInstance3D", true, false):
			assert_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

func test_rain_puddles_have_filtered_soft_edges_without_opaque_depth_writes() -> void:
	var material := Materials._puddle_mat()
	assert_true(material.albedo_texture.get_image().has_mipmaps())
	assert_eq(material.depth_draw_mode, BaseMaterial3D.DEPTH_DRAW_DISABLED)
	assert_gte(material.roughness, 0.25)
	assert_lte(material.metallic_specular, 0.4)
	assert_lt(material.albedo_texture.get_image().get_pixel(32, 32).a, 0.4)

func test_shore_triangles_leave_sloped_bridge_approaches_clear() -> void:
	var course := preload("res://course.gd").new()
	course.biome = 4
	for amplitude in [12.0, 40.0]:
		course.hill_amp = amplitude
		var shore := Road.make_lake_shore(104.0, course, 840.0)
		autofree(shore)
		var arrays := shore.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var worst := -INF
		for i in range(0, indices.size(), 3):
			var crossings: Array[Vector3] = []
			for edge in 3:
				var a := vertices[indices[i + edge]]
				var b := vertices[indices[i + (edge + 1) % 3]]
				if a.x * b.x <= 0.0 and absf(a.x - b.x) > 0.001:
					crossings.append(a.lerp(b, a.x / (a.x - b.x)))
			if crossings.size() < 2: continue
			for sample in 5:
				var point := crossings[0].lerp(crossings[1], float(sample) / 4.0)
				var s := 892.0 - point.z
				if s < 836.0 or s > 948.0:
					worst = maxf(worst, point.y - (course.elevation(s) - course.elevation(840.0)))
		assert_lte(worst, -0.25, "triangles across the approach stay below its actual grade")

func test_continuous_lake_shore_is_closed_and_stays_below_the_road() -> void:
	var shore := Road.make_lake_shore(104.0)
	autofree(shore)
	var mesh := shore.mesh
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var highest := -INF
	var finite := true
	for point in points:
		finite = finite and point.is_finite()
		if absf(point.x) <= 14.0: highest = maxf(highest, point.y)
	assert_true(finite)
	assert_lte(highest, -0.379, "the continuous bank stays beneath both bridge approaches")
	assert_eq(mesh.get_surface_count(), 1)
	assert_lt(mesh.surface_get_array_index_len(0) / 3, 1300)
	assert_false(shore.visible)

func test_water_and_shore_follow_the_same_course_offset_during_driving() -> void:
	for distance in [800.0, 875.0, 980.0]:
		Materials.update_lake_weather(Color(0.055, 0.085, 0.15), true, 0.85, distance)
		for material in [Materials.lake_shore(), Materials._lake_mat()]:
			assert_eq(material.get_shader_parameter("course_distance"), distance)
	Materials.update_lake_weather(Color(0.69, 0.77, 0.85), false)

func test_lake_quality_reduces_details_and_restores_them_without_replacing_materials() -> void:
	var water := Materials._lake_mat()
	var shore := Materials.lake_shore()
	for scale in [0.72, 0.85, 1.0, 0.72]:
		Materials.update_lake_weather(Color(0.055, 0.085, 0.15), true, scale)
		assert_same(water, Materials._lake_mat())
		assert_same(shore, Materials.lake_shore())
		for material in [water, shore]:
			assert_eq(material.get_shader_parameter("fine_detail"), scale >= 0.8)
			assert_eq(material.get_shader_parameter("wet"), 1.0)
	Materials.update_lake_weather(Color(0.69, 0.77, 0.85), false)

func test_lake_weather_updates_shared_water_and_shore_without_leaving_rain_state() -> void:
	var night_haze := Color(0.055, 0.085, 0.15)
	Materials.update_lake_weather(night_haze, true)
	for material in [Materials.lake_shore(), Materials._lake_mat()]:
		assert_eq(material.get_shader_parameter("wet"), 1.0)
		assert_eq(material.get_shader_parameter("haze_c"), night_haze)
	Materials.update_lake_weather(Color(0.69, 0.77, 0.85), false)
	for material in [Materials.lake_shore(), Materials._lake_mat()]:
		assert_eq(material.get_shader_parameter("wet"), 0.0)

func test_shore_material_is_shared_and_reuses_mipmapped_grain() -> void:
	var material := Materials.lake_shore()
	assert_same(material, Materials.lake_shore())
	var grain: Texture2D = material.get_shader_parameter("grain")
	assert_not_null(grain)
	assert_true(grain.get_image().has_mipmaps())

func test_shore_relief_does_not_rise_into_the_bridge_approaches() -> void:
	for direction in [Vector3.FORWARD, Vector3.BACK]:
		var bank := Road._lake_bank_surface(StandardMaterial3D.new(), Vector3(0, -0.38, 0), direction, 160.0)
		autofree(bank)
		var highest := -INF
		for point in bank.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if absf(point.x) <= 14.0: highest = maxf(highest, point.y)
		assert_lte(highest, -0.379, "raised shore terrain remains below the carriageway and shoulders")

func test_concrete_is_matte_shared_and_uses_mipmapped_world_projection() -> void:
	var concrete := Materials.infrastructure()
	assert_same(concrete, Materials.infrastructure())
	assert_gte(concrete.roughness, 0.9)
	assert_true(concrete.uv1_world_triplanar)
	assert_true(concrete.albedo_texture.get_image().has_mipmaps())
	var wall := Materials.infrastructure(Color("737f81"))
	assert_ne(concrete, wall)
	assert_same(concrete.albedo_texture, wall.albedo_texture)

func test_tunnel_and_bridge_details_leave_the_driving_corridor_clear() -> void:
	var root := Node3D.new()
	autofree(root)
	var features := Road._alpine_feature_nodes(root, 7.5, 8.6)
	for key in ["tun", "brg", "pin", "pout"]:
		var node: Node3D = features[key]
		assert_false(node.visible)
		for child in node.get_children():
			if child is MeshInstance3D:
				for surface in child.mesh.get_surface_count():
					var vertices: PackedVector3Array = child.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
					var clear := true
					for vertex in vertices:
						var point: Vector3 = child.transform * vertex
						if absf(point.x) < 7.5 and point.y > 0.15 and point.y < 6.0:
							clear = false
					assert_true(clear, key + " leaves lane and camera clearance")

func test_lake_banks_are_shallows_with_a_darker_submerged_band() -> void:
	var material := StandardMaterial3D.new()
	var bank := Road._lake_bank_surface(material, Vector3(-80, -0.38, 0), Vector3.RIGHT, 160.0)
	autofree(bank)
	var arrays := bank.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var finite := true
	var submerged := 0
	var top := 0
	for i in vertices.size():
		finite = finite and vertices[i].is_finite()
		if vertices[i].y < -8.0 and colors[i].r < 0.6: submerged += 1
		if absf(vertices[i].y + 0.38) < 0.001: top += 1
	assert_true(finite)
	assert_gt(submerged, 0)
	assert_gt(top, 0)
	assert_lt(bank.mesh.surface_get_array_index_len(0) / 3, 1200)
	var shallow_waterline := false
	for point in vertices:
		if point.y < -6.0 and point.y > -8.5 and point.x > -45.0:
			shallow_waterline = true
	assert_true(shallow_waterline, "the shore descends gradually over at least 35 metres before reaching lake level")

func test_pier_columns_connect_to_the_deck_and_extend_below_water() -> void:
	var pier := Road.make_pier()
	autofree(pier)
	var bounds := Geometry.local_bounds(pier)
	assert_lte(bounds.position.y, -40.0)
	var top := -INF
	for child in pier.get_children():
		if child is MeshInstance3D: top = maxf(top, (child.transform * child.mesh.get_aabb()).end.y)
	assert_lt(top, -0.5)
	assert_gte(top, -0.9, "pier cap overlaps the longitudinal girders after its world offset")
	assert_false(pier.visible)

func test_lake_reuses_water_material_and_mipmapped_wave_normals() -> void:
	var a := Road.make_lake(24)
	var b := Road.make_lake(32)
	assert_same(a.material_override, b.material_override)
	var waves: Texture2D = a.material_override.get_shader_parameter("waves")
	assert_not_null(waves)
	assert_true(waves.get_image().has_mipmaps())
	assert_false(a.visible)
	assert_false(b.visible)
	assert_eq(a.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	a.free()
	b.free()
