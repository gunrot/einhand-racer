extends Node
const Main := preload("res://main.gd")
const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")
const Tracks := preload("res://tracks.gd")
class PreviewMain:
	extends Main
	var process_ms := 0.0
	func _process(delta: float) -> void:
		var started := Time.get_ticks_usec()
		super._process(delta)
		process_ms = float(Time.get_ticks_usec() - started) / 1000.0
	func _build_environment():
		rng.seed = 5024
		super._build_environment()

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/alpine-water-" + label + ".png")
	print("CAPTURED ", label)

func _ready() -> void:
	Cfg._ensure()
	Cfg.values["game"] = Cfg.defaults("game")
	Cfg.values["quality"] = Cfg.preset_values("quality", OS.get_environment("ATM_QUALITY") if OS.has_environment("ATM_QUALITY") else "Hoch")
	Gfx.biome = 4
	Gfx.cockpit = OS.get_environment("ATM_COCKPIT") == "1"
	Gfx.rain = OS.get_environment("ATM_WET") == "1"
	Gfx.set_tod(int(OS.get_environment("ATM_TOD")))
	Tracks.current = -1
	Tracks.menu_pending = true
	var main := PreviewMain.new()
	var setup_start := Time.get_ticks_usec()
	add_child(main)
	if OS.get_environment("ATM_BENCH") == "1":
		print("LAKE_SETUP ms=", float(Time.get_ticks_usec() - setup_start) / 1000.0, " meshes=", main.find_children("*", "MeshInstance3D", true, false).size(), " nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if OS.get_environment("ATM_NO_SHADOWS") == "1":
		for light in main.find_children("*", "Light3D", true, false):
			light.shadow_enabled = false
	main.set_process(false)
	main.distance = float(OS.get_environment("ATM_DISTANCE")) if OS.has_environment("ATM_DISTANCE") else 875.0
	main.course.update(main.distance)
	main.world.scroll(0)
	main.in_menu = false
	main.speed = 65
	main.cur_speed = 65
	main.weather.update_rain(0, 65)
	main.camrig.apply_view()
	main.hud.track_menu.hide()
	main.hud.intro_ui.hide()
	main.hud.arcade_hud.event_text = ""
	if OS.get_environment("ATM_LIVE_BENCH") == "1":
		get_window().size = Vector2i(360,640)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		preload("res://debug_tools.gd").immortal = true
		main.warm_done = true
		main.set_process(true)
		var times: Array[float] = []
		var updates: Array[float] = []
		var previous := Time.get_ticks_usec()
		for frame in 1200:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if frame >= 60:
				times.append(float(now - previous) / 1000.0)
				updates.append(main.process_ms)
			previous = now
			if main.distance >= 1000.0 and frame > 120: break
		main.set_process(false)
		times.sort()
		updates.sort()
		print("LAKE_LIVE quality=", OS.get_environment("ATM_QUALITY"), " frames=", times.size(), " distance=", main.distance, " frame_median_ms=", times[times.size()/2], " frame_p95_ms=", times[int(times.size()*0.95)], " simulation_median_ms=", updates[updates.size()/2], " simulation_p95_ms=", updates[int(updates.size()*0.95)])
		await capture(OS.get_environment("ATM_LABEL") + "-live-end")
		await preload("res://tools/preview_shutdown.gd").finish(get_tree(), main)
		return
	if OS.get_environment("ATM_DRIVE") == "1":
		get_window().size = Vector2i(360,640) if OS.get_environment("ATM_PORTRAIT") == "1" else Vector2i(1280,720)
		main.distance = float(OS.get_environment("ATM_DISTANCE")) if OS.has_environment("ATM_DISTANCE") else 800.0
		main.course.update(main.distance)
		main.world.scroll(0)
		for i in 60: main.camrig.update(1.0 / 60.0)
		await get_tree().create_timer(0.3).timeout
		var drive_label := OS.get_environment("ATM_LABEL")
		var drive_frames := int(OS.get_environment("ATM_DRIVE_FRAMES")) if OS.has_environment("ATM_DRIVE_FRAMES") else 240
		var bench := OS.get_environment("ATM_BENCH") == "1"
		var frame_ms: Array[float] = []
		var cpu_ms: Array[float] = []
		var gpu_ms: Array[float] = []
		var draws: Array[float] = []
		if bench:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		var previous_frame := Time.get_ticks_usec()
		for frame in drive_frames:
			var work_start := Time.get_ticks_usec()
			main.distance += 0.75
			main.course.update(main.distance)
			if main.sky3d_link != null: main.sky3d_link.update(1.0 / 60.0)
			main.world.scroll(0.75)
			assert(main.world.lakes.size() == 1, "Lake must not be split into overlapping recycled road pieces")
			main.weather.update_rain(1.0 / 60.0, 45.0)
			main.camrig.update(1.0 / 60.0)
			if OS.get_environment("ATM_LAKE_LOOK") == "1":
				main.hud.hide()
				main.cam.position = Vector3(30, 8, 12)
				main.cam.look_at(Vector3(0, -3, -22))
			if OS.get_environment("ATM_NO_SHADOWS") == "1":
				# SkyDome can re-enable shadows during its process callback.
				await RenderingServer.frame_pre_draw
				if main.sky3d_link != null:
					main.sky3d_link.sky.sun.shadow_enabled = false
					main.sky3d_link.sky.moon.shadow_enabled = false
			var work_ms := float(Time.get_ticks_usec() - work_start) / 1000.0
			await RenderingServer.frame_post_draw
			if bench:
				var now := Time.get_ticks_usec()
				if frame >= 60:
					frame_ms.append(float(now - previous_frame) / 1000.0)
					cpu_ms.append(work_ms)
					gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
					draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				previous_frame = now
			elif frame % 30 == 0 or (OS.get_environment("ATM_DENSE") == "1" and ((frame >= 80 and frame < 110) or (frame >= 245 and frame < 275))):
				await capture(drive_label + "-drive-" + str(frame))
		if bench:
			for sample in [frame_ms, cpu_ms, gpu_ms, draws]: sample.sort()
			print("LAKE_BENCH quality=", OS.get_environment("ATM_QUALITY"), " frame_median_ms=", frame_ms[frame_ms.size()/2], " frame_p95_ms=", frame_ms[int(frame_ms.size()*0.95)], " update_median_ms=", cpu_ms[cpu_ms.size()/2], " update_p95_ms=", cpu_ms[int(cpu_ms.size()*0.95)], " gpu_median_ms=", gpu_ms[gpu_ms.size()/2], " draw_median=", draws[draws.size()/2])
			await capture(drive_label + "-bench-end")
		print("LAKE_DRIVE completed distance=", main.distance)
		await preload("res://tools/preview_shutdown.gd").finish(get_tree(), main)
		return
	get_window().size = Vector2i(1280,720)
	for i in 60: main.camrig.update(0.016)
	await get_tree().create_timer(0.3).timeout
	if main.sky3d_link != null: main.sky3d_link.update(0)
	main.world.scroll(0) # Synchronise lake haze after the sky's lighting update.
	var label := OS.get_environment("ATM_LABEL")
	await capture(label + "-road")
	get_window().size = Vector2i(360,640)
	await get_tree().create_timer(0.1).timeout
	main.camrig.update(0.016)
	if OS.get_environment("PREVIEW_PROFILE") == "1":
		var frames: Array[float] = []
		var previous := Time.get_ticks_usec()
		for i in 120:
			await get_tree().process_frame
			var current := Time.get_ticks_usec()
			if i >= 30: frames.append(float(current - previous) / 1000.0)
			previous = current
		frames.sort()
		print("LAKE_PERF quality=", OS.get_environment("ATM_QUALITY"), " portrait_median_ms=", frames[frames.size() / 2], " p95_ms=", frames[int(frames.size() * 0.95)])
	await capture(label + "-portrait")
	get_window().size = Vector2i(1280,720)
	main.hud.hide()
	main.cam.position = Vector3(30, 8, 12)
	main.cam.look_at(Vector3(0, -3, -22))
	main.cam.fov = 70
	await get_tree().create_timer(0.1).timeout
	await capture(label + "-shore")
	await preload("res://tools/preview_shutdown.gd").finish(get_tree(), main)
