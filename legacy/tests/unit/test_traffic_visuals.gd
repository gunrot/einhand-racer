extends GutTest
const Vehicles := preload("res://gfx/vehicles.gd")
const Hud := preload("res://hud.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Cfg := preload("res://cfg.gd")

func _triangle_count(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count(): count += node.mesh.surface_get_array_index_len(i) / 3
	for child in node.get_children(): count += _triangle_count(child)
	return count

func test_quality_tiers_reduce_traffic_geometry_without_changing_lights_or_wheel_anchors() -> void:
	Cfg._ensure()
	var previous: Dictionary = Cfg.values["quality"].duplicate()
	var counts := {}
	for quality in ["Niedrig", "Mittel", "Hoch"]:
		Cfg.values["quality"] = Cfg.preset_values("quality", quality)
		var per_kind := []
		for kind in 5:
			var car := Vehicles.build_car(kind, Color.WHITE)
			per_kind.append(_triangle_count(car))
			assert_eq((car.get_meta("wheels") as Array).size(), 4)
			var tail: StandardMaterial3D = car.get_meta("tail_mat")
			Vehicles.set_braking(car, true)
			assert_almost_eq(tail.emission_energy_multiplier, 3.2, 0.001)
			car.free()
		counts[quality] = per_kind
	Cfg.values["quality"] = previous
	for kind in 5:
		if Vehicles.model_for(kind, 0, false, false) != "":   # Modellautos: feste Geometrie, unabhängig von der Stufe
			assert_eq(counts["Niedrig"][kind], counts["Hoch"][kind])
			continue
		assert_lt(counts["Niedrig"][kind], counts["Mittel"][kind])
		assert_lt(counts["Mittel"][kind], counts["Hoch"][kind])
		assert_lt(float(counts["Niedrig"][kind]), float(counts["Hoch"][kind]) * 0.8)
	print("TRAFFIC_GEOMETRY ",counts)

func test_portrait_speed_card_stays_below_the_chase_car_and_above_route() -> void:
	for view in [Vector2(320, 568), Vector2(360, 640)]:
		var rects := Hud.layout_rects(view, 1.0)
		var speed: Rect2 = rects["speed"]
		var route: Rect2 = rects["route"]
		assert_lte(speed.size.y, 64.0)
		assert_gte(speed.position.x, view.x * 0.69)
		assert_gte(speed.position.y, view.y * 0.77)
		assert_lt(speed.end.y, route.position.y)

func test_high_mounted_brake_lights_share_the_car_brake_material() -> void:
	for kind in [0, 1]:
		var car := Vehicles.build_car(kind, Color.WHITE)
		autofree(car)
		var tail: StandardMaterial3D = car.get_meta("tail_mat")
		var high_vertices := 0
		for child in car.get_children():
			if not child is MeshInstance3D: continue
			for surface in child.mesh.get_surface_count():
				if child.get_active_material(surface) != tail: continue
				for point in child.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					if point.z > 1.0: high_vertices += 1   # Modellautos: Rückleuchten am Heck
		assert_gt(high_vertices, 0, "rear lamps use the shared brake material")
		Vehicles.set_braking(car, true)
		assert_almost_eq(tail.emission_energy_multiplier, 3.2, 0.001)

func test_all_traffic_models_have_low_floors_and_shared_flush_lens_geometry() -> void:
	for kind in 5:
		var mesh: ArrayMesh = Vehicles._car_meshes(kind)[0]
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var floor_y := INF
		for vertex in vertices:
			if absf(vertex.x) < 0.1 and absf(absf(vertex.z) - 1.22) < 0.08:
				floor_y = minf(floor_y, vertex.y)
		assert_lt(floor_y, 0.34, "wheelhouses do not raise the central floor")
		var parent := Node3D.new()
		var first := StandardMaterial3D.new()
		var second := StandardMaterial3D.new()
		for material in [first, second]:
			Vehicles._flush_player_lens(parent, Vector2(0.55, 0.56), Vector2(0.08, 0.04), true, material, 0.008, false, kind)
		assert_same(parent.get_child(0).mesh, parent.get_child(1).mesh)
		assert_ne(parent.get_child(0).material_override, parent.get_child(1).material_override)
		var patch: PackedVector3Array = parent.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var max_gap := 0.0
		for vertex in patch:
			max_gap = maxf(max_gap, absf(vertex.z - Vehicles._player_lamp_surface(vertex.x, vertex.y, true, kind)))
		assert_almost_eq(max_gap, 0.008, 0.0001)
		parent.free()

func test_braking_changes_only_the_correct_car_and_its_rendered_lamps() -> void:
	for kind in 5:
		var a := Vehicles.build_car(kind, Color.WHITE)
		var b := Vehicles.build_car(kind, Color.WHITE)
		var tail_a: StandardMaterial3D = a.get_meta("tail_mat")
		var tail_b: StandardMaterial3D = b.get_meta("tail_mat")
		Vehicles.set_braking(a, true)
		assert_gt(tail_a.emission_energy_multiplier, tail_b.emission_energy_multiplier * 2.0)
		assert_ne(tail_a, tail_b)
		var rendered := false
		for child in a.get_children():
			if child is MeshInstance3D:
				for surface in child.mesh.get_surface_count():
					if child.get_surface_override_material(surface) == tail_a:
						rendered = true
		assert_true(rendered, "the isolated brake material is assigned to the lamp geometry")
		Vehicles.set_braking(a, false)
		assert_eq(tail_a.emission_energy_multiplier, tail_b.emission_energy_multiplier)
		a.free()
		b.free()

func test_hunter_kit_is_distinct_and_preserves_a_compact_collision_silhouette() -> void:
	var car := Vehicles.build_car(1, Color("344650"), true)   # Jäger: Polizeimodell
	autofree(car)
	var original := Geometry.local_bounds(car)
	Vehicles.decorate_hunter(car)
	var bounds := Geometry.local_bounds(car)
	assert_true(car.get_meta("hunter"))
	assert_eq(car.get_meta("model"), "g3d/police-car", "deutlich vom normalen Verkehr zu unterscheiden")
	assert_lt(bounds.size.x, original.size.x + 0.3)
	assert_lt(bounds.size.z, original.size.z + 0.3)

func test_centered_score_does_not_overlap_health_or_touch_toolbar() -> void:
	for size in [Vector2(320, 568), Vector2(360, 640), Vector2(1280, 720)]:
		var rects := Hud.layout_rects(size, 1.0)
		var score: Rect2 = rects["score"]
		var health: Rect2 = rects["health"]
		var actions: Rect2 = rects["actions"]
		assert_almost_eq(score.get_center().x, size.x * 0.5, 0.01)
		assert_false(score.intersects(health))
		assert_false(score.intersects(actions))
		assert_false(health.intersects(actions))
