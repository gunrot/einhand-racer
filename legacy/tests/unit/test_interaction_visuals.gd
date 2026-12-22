extends GutTest
const Objects := preload("res://gfx/objects.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Power := preload("res://powerups.gd")
const Fx := preload("res://fx.gd")
const Settings := preload("res://gfx/settings.gd")

class Host:
	extends Node3D
	var rng := RandomNumberGenerator.new()

func test_all_pickups_have_bounded_silhouettes_and_restrained_emission() -> void:
	for type in 11:
		var pickup := Objects.build_goodie(type)
		var bounds := Geometry.local_bounds(pickup)
		assert_lte(bounds.size.x, 1.5)
		assert_lte(bounds.size.y, 1.5)
		assert_eq(pickup.get_meta("pickup_color"), Objects.pickup_color(type))
		for child in pickup.get_children():
			if child is MeshInstance3D:
				assert_eq(child.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				var material: StandardMaterial3D = child.material_override
				if material.emission_enabled:
					assert_lte(material.emission_energy_multiplier, 0.35)
				assert_eq(material.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED)
		pickup.free()

func test_hud_power_colors_match_the_collectible_models() -> void:
	var power := Power.new()
	power.turbo = 2
	power.shield = 2
	power.double_pts = 2
	power.magnet = 2
	power.slow = 2
	power.ghost = 2
	var bars := power.bars()
	var types := [0, 1, 4, 6, 7, 9]
	for i in bars.size():
		assert_eq(bars[i][2], Objects.pickup_color(types[i]))

func test_gate_frame_preserves_road_width_and_overhead_clearance() -> void:
	for finish in [false, true]:
		var gate := Objects.build_gate(finish, 7.5, "ZIEL" if finish else "CHECKPOINT 1")
		for child in gate.get_children():
			if child is Label3D:
				assert_gte(child.position.y, 6.0)
				assert_false(child.no_depth_test)
			elif child is MeshInstance3D:
				var bounds: AABB = child.transform * child.get_aabb()
				if child.mesh is BoxMesh and bounds.size.y > 5:
					assert_lte(maxf(absf(bounds.position.x), absf(bounds.end.x)), 8.6, "uprights stay inside tunnel walls and on bridge shoulders")
				var above := bounds.position.y > 6.0
				var verge := bounds.position.x > 7.5 or bounds.end.x < -7.5
				var marking := bounds.end.y < 0.12 and bounds.size.z < 0.7
				assert_true(above or verge or marking, "no solid geometry blocks the driving corridor")
		gate.free()

func test_ramp_keeps_physical_dimensions_with_visible_edge_markers() -> void:
	for dimensions in [Vector3(2.3, 6.0, 1.2), Vector3(3.0, 8.0, 2.0)]:
		var ramp := Objects.build_ramp(dimensions.x, dimensions.y, dimensions.z)
		var bounds := Geometry.local_bounds(ramp)
		assert_almost_eq(bounds.size.x, dimensions.x * 2, 0.05)
		assert_lte(bounds.end.y, dimensions.z + 0.12)
		assert_gte(bounds.end.y, dimensions.z)
		assert_almost_eq(bounds.size.z, dimensions.y, 0.12)
		assert_eq(ramp.get_meta("ramp_dimensions"), Vector3(dimensions.x * 2, dimensions.z, dimensions.y))
		ramp.free()

func test_gate_text_fits_and_reads_from_both_directions_in_every_biome() -> void:
	var original := Settings.biome
	for biome in 5:
		Settings.biome = biome
		for finish in [false, true]:
			var gate := Objects.build_gate(finish, 7.5, "ZIEL" if finish else "ZEIT +120s · CHECKPOINT 12")
			var labels := 0
			var facings := []
			for node in gate.get_children():
				if node is Label3D:
					labels += 1
					facings.append(signf(node.position.z))
					assert_false(node.shaded, "lettering remains readable at night and inside tunnels")
					assert_false(node.double_sided, "back face has its own non-mirrored text")
					var width: float = node.font.get_string_size(node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, node.font_size).x * node.pixel_size
					assert_lte(width, 11.91, "title clears the clock/checker panels")
			assert_eq(labels, 2)
			assert_has(facings, -1.0)
			assert_has(facings, 1.0)
			assert_eq(gate.get_meta("gate_accent"), Color("f2ce78") if finish else Color("4edbc2"))
			gate.free()
	Settings.biome = original

func test_collection_and_checkpoint_glints_stay_local_and_release_on_finish() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var fx := Fx.new(host)
	fx.pickup(Vector3(2, 1, 0), 1)
	assert_eq(host.get_child_count(), 1)
	var pickup: CPUParticles3D = host.get_child(0)
	assert_eq(pickup.color_ramp.get_color(0), Color(Objects.pickup_color(1), 0.75))
	assert_lt(pickup.initial_velocity_max * pickup.lifetime, 1.0)
	fx.checkpoint(Vector3.ZERO, 7.5)
	assert_eq(host.get_child_count(), 3)
	for i in range(1, 3):
		var particle: CPUParticles3D = host.get_child(i)
		assert_gt(absf(particle.position.x), 7.5)
		assert_lt(particle.lifetime, 0.7)
	for particle in host.get_children():
		particle.finished.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(host.get_child_count(), 0)
