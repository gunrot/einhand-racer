extends GutTest
const Fx := preload("res://fx.gd")
const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")

class Host:
	extends Node3D
	var rng := RandomNumberGenerator.new()
	var player := Node3D.new()
	var cam := Camera3D.new()
	var boom_light := OmniLight3D.new()
	var hud := CanvasLayer.new()
	func _ready() -> void:
		for node in [player, cam, boom_light, hud]: add_child(node)

func test_fatal_crash_is_bounded_and_cleans_transient_geometry() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var fx := Fx.new(host)
	fx.car_explosion(Vector3(0, 0.8, 0))
	assert_eq(fx.boom_fire.size(), 4)
	assert_same(fx.boom_fire[0]["node"].mesh, fx.boom_fire[1]["node"].mesh, "fireballs share their small mesh")
	var fire_mesh: SphereMesh = fx.boom_fire[0]["node"].mesh
	assert_lte(fire_mesh.radial_segments * fire_mesh.rings * 2, 256, "bounded fireball geometry on mobile")
	assert_eq(fx.boom_debris.size(), 8)
	assert_lte(fx.boom_flash.color.a, 0.1)
	var particles := 0
	for node in host.get_children():
		if node is CPUParticles3D:
			particles += node.amount
			assert_lte(node.lifetime, 1.3)
	assert_lte(particles, 58)
	fx.update_car_explosion(0.2, 0.2)
	assert_almost_eq(fx.boom_flash.color.a, 0.0, 0.001)
	assert_lte(absf(host.cam.h_offset), 0.18)
	fx.update_car_explosion(2.0, 0.1)
	fx.finish_car_explosion()
	for node in host.get_children():
		if node is CPUParticles3D: node.finished.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(fx.boom_fire.size(), 0)
	assert_eq(fx.boom_debris.size(), 0)
	assert_null(fx.boom_flash)
	assert_eq(host.get_child_count(), 4, "no persistent scorch, fireballs or debris")
	assert_eq(host.cam.h_offset, 0.0)
	assert_eq(host.boom_light.light_energy, 0.0)

func test_bomb_uses_a_hollow_ring_and_has_no_screen_flash() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var fx := Fx.new(host)
	fx.bomb_wave()
	assert_eq(host.hud.get_child_count(), 0)
	assert_eq(fx.bomb_fx.size(), 4)
	assert_true(fx.bomb_fx[3]["node"].mesh is TorusMesh)
	assert_lte(float(fx.bomb_fx[3]["size"]), 9.0)
	fx.update_bomb_fx(0.15)
	assert_lte(absf(host.cam.h_offset), 0.12)
	fx.update_bomb_fx(0.45)
	assert_true(fx.bomb_fx[1]["node"].visible, "secondary fireball sustains the blast after its initial flash")
	assert_lt(float(fx.bomb_fx[1]["mat"].get_shader_parameter("fade")), 1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	# The next animation tick must tolerate meshes freed by the preceding frame.
	fx.update_bomb_fx(0.1)
	fx.update_bomb_fx(2)
	for node in host.get_children():
		if node is CPUParticles3D: node.finished.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(fx.bomb_fx.size(), 0)
	assert_eq(host.cam.v_offset, 0.0)
	assert_eq(host.boom_light.light_energy, 0.0)

func test_chain_explosions_bound_transient_mesh_count() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var fx := Fx.new(host)
	for i in 35: fx.bomb_blast(Vector3(i, 1, -20), 0)
	assert_lte(fx.bomb_fx.size(), 24)
	var emitters := 0
	for node in host.get_children():
		if node is CPUParticles3D: emitters += 1
	assert_lte(emitters, 16, "dense traffic cannot multiply particle clutter without limit")
	fx.bomb_wave()
	assert_lte(fx.bomb_fx.size(), 24, "activation shares the chain explosion mesh budget")
	fx.update_bomb_fx(3)
	for node in host.get_children():
		if node is CPUParticles3D: node.finished.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(host.get_child_count(), 4)

func test_cockpit_bomb_fire_and_smoke_stay_ahead_of_the_camera() -> void:
	var original := Gfx.cockpit
	Gfx.cockpit = true
	var host := Host.new()
	add_child_autofree(host)
	var fx := Fx.new(host)
	fx.bomb_wave()
	Gfx.cockpit = original
	assert_lt(fx.bomb_fx[0]["node"].position.z, host.player.position.z - 4.0)
	assert_eq(fx.bomb_fx[3]["node"].position.z, host.player.position.z, "shock ring stays at the player")
	for node in host.get_children():
		if node is CPUParticles3D:
			assert_lt(node.position.z, host.player.position.z - 4.0, "no smoke veil around the eyes")
	fx.update_bomb_fx(3)
	for node in host.get_children():
		if node is CPUParticles3D: node.finished.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(host.get_child_count(), 4)

func test_delayed_dense_chains_respect_each_quality_budget() -> void:
	Cfg._ensure()
	var original: Dictionary = Cfg.values["quality"].duplicate(true)
	for preset in [["Niedrig", 12, 10], ["Mittel", 18, 14], ["Hoch", 24, 18]]:
		Cfg.values["quality"] = Cfg.preset_values("quality", preset[0])
		var host := Host.new()
		add_child_autofree(host)
		var fx := Fx.new(host)
		for i in 32: fx.bomb_blast(Vector3(i % 4, 1, -12 - i * 4), 0.2 + i * 0.01)
		assert_eq(fx._blast_emitters.size(), 0, "delayed cars do not emit early")
		fx.bomb_wave()
		assert_lte(fx.bomb_fx.size(), preset[1])
		fx.update_bomb_fx(0.1)
		assert_eq(fx._blast_emitters.size(), 0, "chain waits for its own fireball")
		fx.update_bomb_fx(0.5)
		var particles := 0
		for node in host.get_children():
			if node is CPUParticles3D: particles += 1
		assert_gt(fx._blast_emitters.size(), 0, "chain particles start with the delayed fireballs")
		assert_lte(particles, preset[2], "chain plus player emitters stay bounded")
		fx.update_bomb_fx(3)
		for node in host.get_children():
			if node is CPUParticles3D: node.finished.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(host.get_child_count(), 4)
	Cfg.values["quality"] = original

func test_delayed_chain_fire_starts_at_the_flung_vehicle() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var car := Node3D.new()
	host.add_child(car)
	car.position = Vector3(0, 0, -30)
	var fx := Fx.new(host)
	fx.bomb_blast(car.position, 0.2, car)
	var effect: Dictionary = fx.bomb_fx[0]
	var removed_car := Node3D.new()
	host.add_child(removed_car)
	fx.bomb_blast(Vector3(0, 0, -40), 0.2, removed_car)
	var skipped_node: Node = fx.bomb_fx[1]["node"]
	fx.bomb_wave()
	removed_car.queue_free()
	await get_tree().process_frame
	car.position = Vector3(6, 1, -20)
	fx.update_bomb_fx(0.25)
	assert_eq(effect["node"].position.x, car.position.x)
	assert_eq(effect["node"].position.z, car.position.z)
	car.queue_free()
	await get_tree().process_frame
	assert_false(is_instance_valid(skipped_node), "removed cars leave no floating delayed blast")
	fx.update_bomb_fx(3)
	for node in host.get_children():
		if node is CPUParticles3D: node.finished.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(host.get_child_count(), 4)
