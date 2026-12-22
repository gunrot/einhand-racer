extends GutTest
const Cockpit := preload("res://cockpit.gd")
const Gauges := preload("res://cockpit_gauges.gd")

func test_gauges_keep_speed_gear_and_revs_in_valid_ranges() -> void:
	var gauges := Gauges.new()
	autofree(gauges)
	for speed in [0.0, 50.0, 128.0, 240.0, 400.0]:
		gauges.set_values(speed, 240)
		assert_eq(gauges.kmh, speed)
		assert_between(gauges.gear, 1, 6)
		assert_between(gauges.rev, 0.0, 1.0)
	gauges.set_values(NAN, 0)
	assert_eq(gauges.kmh, 0.0)
	assert_gt(gauges.kmh_max, 0.0)
	gauges.set_values(-50, INF)
	assert_eq(gauges.kmh, 0.0)
	assert_true(is_finite(gauges.kmh_max))

func test_cockpit_stops_display_rendering_when_hidden_and_resumes_when_shown() -> void:
	var cockpit := Cockpit.new()
	add_child_autofree(cockpit)
	cockpit.build(Color.RED)
	assert_eq(cockpit.vp.render_target_update_mode, SubViewport.UPDATE_DISABLED)
	cockpit.show()
	assert_eq(cockpit.vp.render_target_update_mode, SubViewport.UPDATE_ALWAYS)
	cockpit.hide()
	assert_eq(cockpit.vp.render_target_update_mode, SubViewport.UPDATE_DISABLED)

func test_cockpit_shows_driving_status_and_keeps_dim_materials_readable() -> void:
	var cockpit := Cockpit.new()
	add_child_autofree(cockpit)
	cockpit.build(Color.RED)
	cockpit.show()
	cockpit.update_state(128, 240, 4, true, true, false)
	assert_eq(cockpit.gauges.kmh, 128.0)
	assert_true(cockpit.gauges.night)
	assert_true(cockpit.gauges.braking)
	assert_false(cockpit.gauges.turbo)
	assert_lte(absf(cockpit.wheel.rotation.y), 1.3)
	for material in cockpit._mats:
		assert_gte(float(material.get_shader_parameter("lum")), 0.8)
	for material in cockpit._mirror_mats:
		assert_lte(float(material.get_shader_parameter("dim")), 0.4, "night mirrors do not glare")
	cockpit.update_state(160, 240, 0, false, false, true)
	assert_true(cockpit.gauges.turbo)
	assert_false(cockpit.gauges.braking)
	assert_false(cockpit.gauges.night)
	for material in cockpit._mirror_mats:
		assert_eq(float(material.get_shader_parameter("dim")), 1.0)

func test_instruments_fit_portrait_and_stay_stable_when_turbo_widens_the_world() -> void:
	for view in [Vector2i(1280, 720), Vector2i(360, 640), Vector2i(320, 568)]:
		var viewport := SubViewport.new()
		viewport.size = view
		viewport.own_world_3d = true
		add_child_autofree(viewport)
		var camera := Camera3D.new()
		viewport.add_child(camera)
		var cockpit := Cockpit.new()
		camera.add_child(cockpit)
		cockpit.build(Color.RED)
		var display := cockpit.get_node("InstrumentPod/InstrumentGlass") as MeshInstance3D
		var original: Array[Vector2] = []
		for fov in [70.0, 96.0]:
			camera.fov = fov
			cockpit.update_view(fov, Vector2(view))
			var index := 0
			for x in [-0.39, 0.39]:
				for y in [-0.13, 0.13]:
					var pixel := camera.unproject_position(display.global_transform * Vector3(x, y, 0))
					assert_true(Rect2(Vector2.ZERO, Vector2(view)).grow(-6).has_point(pixel), "whole cluster stays on screen")
					if fov == 70:
						original.append(pixel)
					else:
						assert_lt(pixel.distance_to(original[index]), 0.1, "speed FOV does not shrink the cockpit")
					index += 1
			for name in ["WindshieldPillarLeft", "WindshieldPillarRight"]:
				var pillar := cockpit.get_node(name) as MeshInstance3D
				assert_lte(pillar.mesh.get_faces().size() / 3, 200, "shaped pillar trim stays lightweight")
				var nearest_to_center := 0.0 if name.ends_with("Left") else float(view.x)
				for point in pillar.mesh.get_faces():
					var pixel := camera.unproject_position(pillar.global_transform * point)
					if pixel.y < view.y * 0.25 or pixel.y > view.y * 0.7: continue
					if name.ends_with("Left"):
						nearest_to_center = maxf(nearest_to_center, pixel.x)
					else:
						nearest_to_center = minf(nearest_to_center, pixel.x)
				assert_true(nearest_to_center < view.x * 0.25 or nearest_to_center > view.x * 0.75, "pillars clear the central road view")
			var wheel_rim := cockpit.wheel.get_node("SteeringRim") as MeshInstance3D
			var wheel_top := INF
			for point in wheel_rim.mesh.get_faces():
				wheel_top = minf(wheel_top, camera.unproject_position(wheel_rim.global_transform * point).y)
			for texture_point in [Vector2(320, 38), Vector2(384, 110), Vector2(384, 160)]:
				var local := Vector3((texture_point.x / 768 - 0.5) * 0.78, (0.5 - texture_point.y / 256) * 0.26, 0)
				var pixel := camera.unproject_position(display.global_transform * local)
				assert_lt(pixel.y, wheel_top - 2, "gear, speed and units remain above the round steering rim")

func test_standard_wheel_is_round_closed_and_lightweight() -> void:
	var cockpit := Cockpit.new()
	autofree(cockpit)
	var mesh := cockpit._steering_rim()
	assert_lte(mesh.get_faces().size() / 3, 1200)
	var bounds := mesh.get_aabb()
	assert_almost_eq(bounds.size.x, bounds.size.z, 0.001, "circular rim in the steering plane")
	assert_lt(bounds.position.z, -0.21, "upper arc is present")
	assert_gt(bounds.end.z, 0.21, "lower arc is present")

func test_instrument_glass_is_recessed_behind_dashboard_lip() -> void:
	var cockpit := Cockpit.new()
	add_child_autofree(cockpit)
	cockpit.build(Color.RED)
	var glass := cockpit.get_node("InstrumentPod/InstrumentGlass") as MeshInstance3D
	var recess := cockpit.get_node("InstrumentPod/InstrumentRecess") as MeshInstance3D
	assert_lt(glass.position.z, recess.position.z - 0.025)
	assert_gt(recess.mesh.get_aabb().end.z, 0.025, "moulded hood projects ahead of the instrument glass")

func test_cabin_shell_connects_doors_dashboard_and_pillar_feet() -> void:
	var cockpit := Cockpit.new()
	add_child_autofree(cockpit)
	cockpit.build(Color.RED)
	var dashboard := cockpit.get_node("DashboardShell") as MeshInstance3D
	var faces := dashboard.mesh.get_faces()
	for side in ["Left", "Right"]:
		var door := cockpit.get_node("DoorShell" + side) as MeshInstance3D
		assert_true(dashboard.get_aabb().intersects(door.get_aabb()), "door return overlaps the dashboard instead of floating beside it")
		var pillar := cockpit.get_node("WindshieldPillar" + side) as MeshInstance3D
		var foot := pillar.transform * Vector3(0, -0.5, 0)
		var gap := INF
		for i in range(0, faces.size(), 3):
			for edge in 3:
				var point := Geometry3D.get_closest_point_to_segment(foot, faces[i + edge], faces[i + (edge + 1) % 3])
				gap = minf(gap, foot.distance_to(point))
		assert_lt(gap, 0.04, "pillar foot lands on the moulded dashboard")

func test_driver_mirror_is_visible_from_a_left_hand_driving_position() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	add_child_autofree(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	var cockpit := Cockpit.new()
	camera.add_child(cockpit)
	cockpit.build(Color.RED)
	for fov in [70.0, 96.0]:
		camera.fov = fov
		cockpit.update_view(fov, Vector2(1280, 720))
		for side in ["Left"]:
			var glass := cockpit.get_node("ExteriorMirror" + side + "/Glass") as MeshInstance3D
			var minimum := INF
			var maximum := -INF
			for x in [-0.11, 0.11]:
				for y in [-0.055, 0.055]:
					var pixel := camera.unproject_position(glass.global_transform * Vector3(x, y, 0))
					assert_true(Rect2(6, 6, 1268, 708).has_point(pixel), "mirror lens stays inside the frame")
					minimum = minf(minimum, pixel.x)
					maximum = maxf(maximum, pixel.x)
			assert_gte(maximum - minimum, 80.0, "no tiny mirror sliver")
			assert_true(maximum < 320 or minimum > 960, "mirror leaves the central road clear")
		var passenger := cockpit.get_node("ExteriorMirrorRight/Glass") as MeshInstance3D
		assert_gt(camera.unproject_position(passenger.global_position).x, 1280.0, "passenger mirror stays at the side of the car instead of on the bonnet")
