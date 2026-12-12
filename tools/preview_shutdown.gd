extends RefCounted
## Preview teardown must not wait for rendered frames or for simulated game time.
## In particular, pausing or slow motion must not prevent a preview from quitting.

static func release_scene(tree: SceneTree, scene: Node) -> void:
	if is_instance_valid(scene):
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		for player in scene.find_children("*", "AudioStreamPlayer", true, false):
			player.stop()
			player.stream = null
		# Let the audio server retire playback objects before destroying the scene.
		for i in 3:
			await tree.create_timer(0.05, true, false, true).timeout
		scene.queue_free()
	# Deferred deletion runs at the frame boundary. This timer keeps advancing
	# while paused and ignores Engine.time_scale; no camera/render signal is needed.
	for i in 3:
		await tree.create_timer(0.05, true, false, true).timeout

static func finish(tree: SceneTree, scene: Node) -> void:
	print("PREVIEW_EXIT release_start ms=", Time.get_ticks_msec(), " paused=", tree.paused, " time_scale=", Engine.time_scale)
	await release_scene(tree, scene)
	print("PREVIEW_EXIT scene_freed=", not is_instance_valid(scene), " quit ms=", Time.get_ticks_msec())
	tree.quit()
