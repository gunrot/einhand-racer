extends GutTest
const Vehicles := preload("res://gfx/vehicles.gd")
const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")

func test_rear_lip_stays_close_to_deck_and_plate_uses_readable_text() -> void:
	var parent := Node3D.new()
	autofree(parent)
	Vehicles._player_rear_details(parent, StandardMaterial3D.new())
	var lip := parent.get_child(0) as MeshInstance3D
	var vertices: PackedVector3Array = lip.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var max_rise := 0.0
	var edge_rise := 0.0
	for vertex in vertices:
		var rise := vertex.y - Vehicles._player_skin_at(Vector2(vertex.x, vertex.z), true).y
		max_rise = maxf(max_rise, rise)
		if absf(vertex.x) > 0.62: edge_rise = maxf(edge_rise, rise)
	assert_gt(max_rise, 0.025)
	assert_lt(max_rise, 0.055)   # Abrisskante (Ducktail), aber kein Flügel
	assert_lt(edge_rise, 0.001)
	var labels := 0
	var lights := 0
	for child in parent.get_children():
		if child is Light3D: lights += 1
		if child is Label3D:
			labels += 1
			assert_eq(child.text, "ER 2048")
			assert_true(child.shaded)
	assert_eq(labels, 1)
	assert_eq(lights, 0, "plate does not add another real-time light")

func test_panel_seams_follow_top_and_both_door_surfaces() -> void:
	var parent := Node3D.new()
	autofree(parent)
	var material := StandardMaterial3D.new()
	for top in [true, false]:
		for side in [-1.0, 1.0]:
			var path := [Vector2(-0.5, -0.7), Vector2(-0.5, -1.4)] if top else [Vector2(0.8, 0.34), Vector2(0.49, 0.34), Vector2(0.37, 0.25)]
			Vehicles._player_panel_seam(parent, path, top, side, 0.0035, material)
			var node := parent.get_child(parent.get_child_count() - 1) as MeshInstance3D
			var vertices: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var gap := 0.0
			var finite := true
			for point in vertices:
				finite = finite and point.is_finite()
				var uv := Vector2(point.x if top else point.y, point.z)
				var skin := Vehicles._player_skin_at(uv, top)
				if not top: skin.x *= side
				gap = maxf(gap, skin.distance_to(point))
			assert_true(finite)
			assert_lt(gap, 0.0001, "seam stays on the projected skin on both vehicle sides")

func test_player_bumper_caps_are_painted_without_underside_wedges() -> void:
	var mesh: ArrayMesh = Vehicles._car_meshes(1, true)[0]
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var dark_caps := 0
	var samples := 0
	for i in vertices.size():
		if absf(vertices[i].z) <= 1.75: continue
		samples += 1
		if colors[i].r < 0.99: dark_caps += 1
	assert_gt(samples, 100)
	assert_eq(dark_caps, 0, "bumper caps do not fan dark underside colours across the paint")

func test_player_window_seals_follow_one_cross_section_without_hooks() -> void:
	for height in [0.0, 0.04, 0.1, 0.2, 0.4]:
		var station := [0.1, 0.92, 0.24, 0.82, 0.82 + height, 1, 0]
		var profile := Vehicles._half_profile(station)
		Vehicles._player_glazing(profile, station)
		var lower := Vector2(profile[10][0], profile[10][1])
		var upper := Vector2(profile[14][0], profile[14][1])
		for i in [11, 12, 13]:
			var point := Vector2(profile[i][0], profile[i][1])
			assert_almost_eq((point - lower).cross(upper - lower), 0.0, 0.00001)

func test_lamp_lenses_follow_body_curvature_with_only_a_small_clearance() -> void:
	var parent := Node3D.new()
	autofree(parent)
	var material := StandardMaterial3D.new()
	for front in [true, false]:
		for side in [-1.0, 1.0]:
			Vehicles._flush_player_lens(parent, Vector2(side * 0.55, 0.51 if front else 0.625), Vector2(0.171, 0.052), front, material, 0.003)
			var node := parent.get_child(parent.get_child_count() - 1) as MeshInstance3D
			var vertices: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var min_z := INF
			var max_z := -INF
			var max_gap := 0.0
			for vertex in vertices:
				min_z = minf(min_z, vertex.z)
				max_z = maxf(max_z, vertex.z)
				max_gap = maxf(max_gap, absf(vertex.z - Vehicles._player_lamp_surface(vertex.x, vertex.y, front)))
			assert_lt(max_gap, 0.0031, "lens follows the skin rather than a protruding box")
			assert_gt(max_z - min_z, 0.01, "lens wraps around the curved body end")

func test_player_lamps_keep_brightness_bounded_and_brake_material_bound() -> void:
	var player := Vehicles.build_player_car(Color.RED)
	var second := Vehicles.build_player_car(Color.RED)
	autofree(player)
	autofree(second)
	var tail: StandardMaterial3D = player.get_meta("tail_mat")
	var second_tail: StandardMaterial3D = second.get_meta("tail_mat")
	var tail_surfaces := 0
	var head_surfaces := 0
	for child in player.get_children():
		if not child is MeshInstance3D: continue
		for i in child.mesh.get_surface_count():
			var material: Material = child.get_active_material(i)
			if material == tail: tail_surfaces += 1
			if material is StandardMaterial3D:
				if material.emission_enabled and material.albedo_color.b > 0.8:
					head_surfaces += 1
					assert_lte(material.emission_energy_multiplier, 1.2)
	assert_gt(tail_surfaces, 0, "merged rear clusters retain the instanced brake material")
	assert_gt(head_surfaces, 0, "projector lenses remain visible emissive surfaces")
	Vehicles.set_braking(player, true)
	assert_almost_eq(tail.emission_energy_multiplier, 3.2, 0.001)
	assert_almost_eq(second_tail.emission_energy_multiplier, 1.1, 0.0001)

func test_player_wheels_keep_rolling_radius_and_fit_the_arches() -> void:
	var player := Vehicles.build_player_car(Color.RED)
	autofree(player)
	# Modellauto (Quaternius): runde Räder, die sich um ihre eigene Achse drehen und auf der Straße stehen
	for wheel in player.get_meta("wheels"):
		var bounds := Geometry.local_bounds(wheel)
		assert_almost_eq(bounds.size.y, bounds.size.z, 0.01, "rund")
		assert_between(bounds.size.y * 0.5, 0.18, 0.34, "plausibler Radius")
		assert_lt(bounds.size.x, 0.30, "Radbreite")
		assert_almost_eq(bounds.get_center().y, 0.0, 0.01, "Drehpunkt in der Radmitte")
		assert_almost_eq(bounds.get_center().z, 0.0, 0.01)
		assert_almost_eq((wheel as Node3D).position.y, bounds.size.y * 0.5, 0.03, "steht auf der Straße")

func test_rear_window_ends_before_the_lower_rear_deck() -> void:
	var stations := Vehicles._player_stations()
	assert_eq(float(Vehicles._station_at(stations, 0.9)[6]), 1.0)
	assert_eq(float(Vehicles._station_at(stations, 1.2)[6]), 0.0)

func test_player_glazing_separates_panes_and_keeps_painted_roof_rails() -> void:
	var stations := Vehicles._player_stations()
	for z in [0.1, 0.295, 0.7, 1.1]:
		var station := Vehicles._station_at(stations, z)
		var profile := Vehicles._half_profile(station)
		Vehicles._player_glazing(profile, station)
		assert_eq(profile[17][2], Color.WHITE)
		assert_eq(profile[18][2], Color.WHITE)
		var side: Color = profile[13][2]
		if z == 0.295:
			assert_lt(absf(side.b - side.r), 0.01, "B pillar is trim, not glass")
		elif z > 1.0:
			assert_eq(side, Color.WHITE, "C pillar separates rear and side glass")
		else:
			assert_gt(side.b - side.r, 0.07, "side panes retain the glass shader marker")
			assert_lt(side.b, 0.15, "glass tint stays restrained")

func test_player_body_has_its_own_cached_geometry_without_changing_traffic() -> void:
	var traffic_before := Vehicles._car_meshes(1)[0] as ArrayMesh
	var player := Vehicles.build_player_car(Color("9e120f"))
	var player_mesh := Vehicles._car_meshes(1, true)[0] as ArrayMesh
	var second := Vehicles.build_player_car(Color.WHITE)
	var traffic := Vehicles.build_car(1, Color.WHITE)
	for node in [player, second, traffic]: autofree(node)
	assert_true(player.get_meta("player_body"))
	assert_false(traffic.get_meta("player_body"))
	assert_same(traffic_before, Vehicles._car_meshes(1)[0])
	assert_ne(traffic_before, Vehicles._car_meshes(1, true)[0])
	assert_same(player_mesh, Vehicles._car_meshes(1, true)[0])
	assert_ne(player.get_meta("tail_mat"), second.get_meta("tail_mat"), "brake lights remain instanced")
	var bounds := Geometry.local_bounds(player)
	var old_bounds := Geometry.local_bounds(traffic)
	assert_lte(player_mesh.get_aabb().size.x, traffic_before.get_aabb().size.x + 0.05)
	assert_lte(bounds.size.x, 2.1, "door-mounted mirrors remain compact")
	assert_lte(bounds.size.z, old_bounds.size.z + 0.05)

func test_player_wheelhouses_clear_the_tyres_and_keep_a_low_central_floor() -> void:
	var mesh := Vehicles._car_meshes(1, true)[0] as ArrayMesh
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for axle in [-Constants.WHEEL_Z, Constants.WHEEL_Z]:
		var clearance := INF
		var floor_height := INF
		var samples := 0
		for v in vertices:
			if absf(v.z - axle) < 0.08 and absf(v.x) < 0.2:
				floor_height = minf(floor_height, v.y)
			if absf(v.x) >= 0.665 and absf(v.z - axle) <= 0.31 and v.y >= Constants.WHEEL_R:
				clearance = minf(clearance, Vector2(v.z - axle, v.y - Constants.WHEEL_R).length())
				samples += 1
		assert_gt(samples, 50)
		assert_gte(clearance, Constants.WHEEL_R + 0.015, "painted outer arch stays off the tyre")
		assert_lt(floor_height, 0.27, "wheel opening does not lift the whole underside")

func test_body_geometry_and_wheel_anchors_stay_bounded() -> void:
	var mesh := Vehicles._car_meshes(1, true)[0] as ArrayMesh
	assert_eq(mesh.get_surface_count(), 1)
	assert_lt(mesh.surface_get_array_index_len(0) / 3, 16000)
	var finite := true
	for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: finite = finite and (v as Vector3).is_finite()
	assert_true(finite)
	var player := Vehicles.build_player_car(Color.RED)
	autofree(player)
	var wheels: Array = player.get_meta("wheels")
	assert_eq(wheels.size(), 4)
	assert_eq(player.scale, Vector3.ONE * Constants.CAR_SCALE)
	var zs: Array = []
	for wheel in wheels:
		assert_gt(absf(wheel.position.z), 0.8, "Achsen vorn und hinten")
		zs.append(snappedf(wheel.position.z, 0.05))
	assert_eq(zs.count(zs.min()), 2, "zwei Räder je Achse")
	assert_eq(zs.count(zs.max()), 2)
