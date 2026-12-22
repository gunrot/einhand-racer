extends Node
## Messfahrt (kein Test): fährt jede Umgebung in Tag, Abend+Regen und Nacht je Qualitätsstufe und schreibt
## Draw-Calls, Objekte, Dreiecke sowie CPU-/GPU-Zeit pro Bild nach tests/_bench_report.txt.
## Die vertikale Synchronisation ist aus, damit die FPS nicht bei 60 gedeckelt sind.
## Start: Szene res://tests/bench_env.tscn laufen lassen (Fenster nicht verdecken/minimieren).

const MainScene := preload("res://main.tscn")
const Cfg := preload("res://cfg.gd")
const Gfx := preload("res://gfx.gd")
const DebugTools := preload("res://debug_tools.gd")
const Tracks := preload("res://tracks.gd")
const BIOMES := [[1, "Wüste"], [2, "Schnee"], [3, "Stadt"], [0, "Wald"], [4, "Alpen"]]
const CONDS := [[1, false, "Tag"], [2, true, "Abend+Regen"], [3, false, "Nacht"]]
const QUALITIES := ["Hoch", "Niedrig"]
const SETTLE_S := 6.0
const SAMPLE_S := 5.0

var _lines: PackedStringArray = []


func _ready() -> void:
	call_deferred("_run")


func _press(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _run() -> void:
	Cfg._ensure()
	DebugTools.immortal = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # ungedeckelte Bildrate: zeigt, wie viel Luft bleibt
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_lines.append("Qualität | Umgebung | Bedingung | Draw-Calls | Objekte | Dreiecke(k) | FPS | Bild ms (Mittel/schlimmster) | CPU ms | GPU ms")
	for q in QUALITIES:
		Cfg.values["quality"] = Cfg.preset_values("quality", q)
		Cfg.active["quality"] = q
		for b in BIOMES:
			for c in CONDS:
				Gfx.biome = int(b[0])
				Gfx.set_tod(int(c[0]))
				Gfx.rain = bool(c[1])
				Tracks.current = -1
				Tracks.menu_pending = false
				var m := MainScene.instantiate()
				add_child(m)
				_press(KEY_UP, true)
				await get_tree().create_timer(SETTLE_S).timeout
				var n := 0
				var sum_dt := 0.0
				var worst := 0.0
				var cpu := 0.0
				var gpu := 0.0
				var calls := 0
				var objs := 0
				var tris := 0
				var t := 0.0
				while t < SAMPLE_S:
					await get_tree().process_frame
					var dt := get_process_delta_time()
					t += dt
					n += 1
					sum_dt += dt
					worst = maxf(worst, dt)
					cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
					calls += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
					objs += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
					tris += int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
				_press(KEY_UP, false)
				var line := "%s | %s | %s | %d | %d | %d | %d | %.1f / %.1f | %.1f | %.1f" % [q, b[1], c[2], calls / n, objs / n, tris / n / 1000, roundi(float(n) / sum_dt), sum_dt / float(n) * 1000.0, worst * 1000.0, cpu / float(n), gpu / float(n)]
				_lines.append(line)
				print(line)
				m.queue_free()
				await get_tree().process_frame
				await get_tree().process_frame
				var fa := FileAccess.open("res://tests/_bench_report.txt", FileAccess.WRITE)
				fa.store_string("\n".join(_lines) + "\n")
				fa.close()
	_lines.append("FERTIG")
	var fb := FileAccess.open("res://tests/_bench_report.txt", FileAccess.WRITE)
	fb.store_string("\n".join(_lines) + "\n")
	fb.close()
	get_tree().quit()
