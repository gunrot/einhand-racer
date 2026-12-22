extends GutTest
const Shutdown := preload("res://tools/preview_shutdown.gd")

func test_preview_release_completes_while_paused_and_game_time_is_stopped() -> void:
	var tree := get_tree()
	var previous_pause := tree.paused
	var previous_scale := Engine.time_scale
	var scene := Node3D.new()
	add_child(scene)
	var particles := CPUParticles3D.new()
	particles.emitting = true
	scene.add_child(particles)
	var audio := AudioStreamPlayer.new()
	audio.stream = AudioStreamWAV.new()
	scene.add_child(audio)
	tree.paused = true
	Engine.time_scale = 0.0
	var started := Time.get_ticks_msec()
	await Shutdown.release_scene(tree, scene)
	var elapsed := Time.get_ticks_msec() - started
	Engine.time_scale = previous_scale
	tree.paused = previous_pause
	assert_false(is_instance_valid(scene))
	assert_false(is_instance_valid(particles))
	assert_lt(elapsed, 1500, "shutdown uses wall time rather than stopped game time")

func test_preview_release_accepts_an_already_freed_scene() -> void:
	await Shutdown.release_scene(get_tree(), null)
	pass_test("an empty preview can still finish")
