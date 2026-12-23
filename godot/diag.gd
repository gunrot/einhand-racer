class_name Diag
extends Control
## Diagnoseanzeige (F3): Bildrate, Verlauf der Bildzeiten, Ruckler mit vermuteter Ursache.

const HITCH := 33.4
const N := 240
var font: Font = load("res://font/barlow-condensed-latin-500-normal.woff2")
var bold: Font = load("res://font/barlow-condensed-latin-600-normal.woff2")
var ring := PackedFloat32Array()
var i := 0
var n := 0
var sum := 0.0
var clock := 0.0
var hits := 0
var win: Array[Vector2] = []   # (Zeitpunkt, Dauer) der letzten Sekunde
var log: Array[Array] = []
var note := ""
var quality := ""
var _pipes := 0
var _next := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(330, 222)
	size = custom_minimum_size
	ring.resize(N)
	visible = false


func toggle(on: bool) -> void:
	visible = on
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	reset()


func reset() -> void:
	ring.fill(0.0)
	n = 0
	sum = 0.0
	clock = 0.0
	hits = 0
	win.clear()
	log.clear()


func frame(dt: float, play: bool) -> void:
	if not visible:
		return
	var ms := dt * 1000.0
	var pipes := 0
	for m: int in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		pipes += int(Performance.get_monitor(m))
	if play:
		i = (i + 1) % N
		ring[i] = ms
		n += 1
		sum += ms
		clock += dt
		win.append(Vector2(clock, ms))
		while win[0].x < clock - 1.0:
			win.remove_at(0)
		if ms > HITCH:
			hits += 1
			var rid := get_viewport().get_viewport_rid()
			var why := "Browser oder System" if OS.has_feature("web") else "System"
			if note:
				why = note
			elif pipes > _pipes:
				why = "Shader übersetzt"
			elif RenderingServer.viewport_get_measured_render_time_gpu(rid) > ms * 0.55:
				why = "Grafikkarte"
			elif Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 + RenderingServer.viewport_get_measured_render_time_cpu(rid) > ms * 0.55:
				why = "Prozessor"
			log.push_front([clock, ms, why])
			log.resize(mini(log.size(), 4))
	_pipes = pipes
	note = ""
	_next -= dt
	if _next < 0.0:
		_next = 0.25
		queue_redraw()


func _line(y: float, s: String, c: Color, f := font, size_ := 15, x := 12.0) -> float:
	draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, c)
	return x + f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.035, 0.04, 0.8))
	var s := 0.0
	var mx := 0.0
	for w in win:
		s += w.y
		mx = maxf(mx, w.y)
	var x := _line(28, str(roundi(win.size() * 1000.0 / s) if s > 0.0 else 0), Hud.INK, bold, 26)
	x = _line(28, "FPS", Hud.INK, font, 15, x + 5)
	x = _line(28, "%s %d" % [T.t("Mittel ").strip_edges(), roundi(n * 1000.0 / sum) if sum > 0.0 else 0], Hud.DIM, font, 15, x + 10)
	x = _line(28, "%s %d ms" % [T.t("längstes Bild"), roundi(mx)], Hud.DIM, font, 15, x + 10)
	_line(28, "%s %d" % [T.t("Ruckler"), hits], Color("ff8a6e") if hits else Hud.DIM, font, 15, x + 10)
	# Verlauf der letzten 240 Bilder, Linien bei 60 und 30 Bildern pro Sekunde
	var w0 := size.x - 24.0
	draw_rect(Rect2(12, 38, w0, 60), Color(1, 1, 1, 0.05))
	for k in N:
		var v := ring[(i + 1 + k) % N]
		if v > 0.0:
			var hh := minf(v, 60.0)
			draw_rect(Rect2(12 + k * w0 / N, 98 - hh, w0 / N, hh), Color("ff5a3c") if v > HITCH else (Color("e9b872") if v > 18.5 else Color("7fcf8f")))
	for q: Array in [[16.7, "60"], [33.3, "30"]]:
		draw_rect(Rect2(12, 98 - q[0], w0, 1), Color(1, 1, 1, 0.45))
		_line(96 - q[0], q[1], Color(1, 1, 1, 0.5), font, 10, 14)
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	_line(116, "%s %s ms · %s %s ms" % [T.t("Prozessor"), T.num(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 + RenderingServer.viewport_get_measured_render_time_cpu(rid)), T.t("Grafikkarte"), T.num(RenderingServer.viewport_get_measured_render_time_gpu(rid))], Hud.DIM)
	var res := Vector2(get_window().size) * vp.scaling_3d_scale
	_line(133, "%d × %d · %s %s" % [res.x, res.y, T.t("Qualität"), quality], Hud.DIM)
	_line(150, "%d %s · %dk %s" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), T.t("Zeichenaufrufe"), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, T.t("Dreiecke")], Hud.DIM)
	if log.is_empty():
		_line(168, T.t("Noch kein Ruckler (Bild länger als 33 ms)"), Hud.INK)
	for k in log.size():
		var l := log[k]
		var ago := roundi(clock - l[0])
		_line(168 + k * 16, "%s: %d ms, %s" % ["vor %d s" % ago if T.lang == "de" else "%d s ago" % ago, roundi(l[1]), T.t(l[2])], Hud.INK)
