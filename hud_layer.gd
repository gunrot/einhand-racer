extends CanvasLayer
## Alle Bildschirm-Anzeigen über dem Spiel: Vignette und Turbo-Linien, Arcade-HUD, Meldungen,
## Banner, Kombo-Anzeige, Startanzeige, Streckenmenü, Pause/Game-Over und die FPS-Anzeige.
## `host` ist der Main-Node; er liefert den Spielzustand, das Modul zeichnet ihn.

const Cfg := preload("res://cfg.gd")
const UI := preload("res://ui/style.gd")
const Gfx := preload("res://gfx.gd")
const Tracks := preload("res://tracks.gd")
const ArcadeHud := preload("res://hud.gd")
const GameOverUI := preload("res://gameover_ui.gd")
const IntroUI := preload("res://intro_ui.gd")
const TrackMenu := preload("res://track_menu.gd")

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float speed = 0.0;
uniform float turbo = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float edge = smoothstep(0.32, 0.5, abs(uv.x));
	float speed_strength = smoothstep(0.35, 1.0, speed);
	float angle = atan(uv.y, uv.x * 1.5);
	float lane = floor(angle * 65.0);
	float seed = fract(sin(lane * 12.9898) * 43758.5453);
	float radius = length(uv * vec2(1.5, 1.0));
	float pulse = pow(max(0.0, sin(radius * 48.0 - TIME * (10.0 + speed * 22.0) + seed * 9.0)), 12.0);
	float line = 1.0 - smoothstep(0.02, 0.10, abs(fract(angle * 65.0) - 0.5));
	float streak = step(0.76, seed) * pulse * edge * line;
	float strength = max(speed_strength * 0.16, turbo * 0.30);
	vec3 tint = mix(vec3(0.52, 0.82, 0.79), vec3(0.98, 0.70, 0.34), turbo);
	float vignette = edge * (0.025 + 0.045 * speed_strength);
	COLOR = vec4(mix(vec3(0.02, 0.04, 0.05), tint, step(0.01, streak)), vignette + streak * strength);

}
"""

var host   # Main-Node (untypisiert: Spielzustand wird dynamisch gelesen)
var hud: Label                  # Textzeile (nur noch im Game-Over-Panel)
var hud_panel: PanelContainer
var over_ui: Control            # Arcade-Anzeige für Spielende und Pause
var arcade_hud: Control
var vignette: ColorRect
var msg: Label
var banner: Label
var banner_t := 0.0
var combo_label: Label
var combo_bar: ColorRect
var intro_ui: Control
var track_menu: Control
var fps_label: Label
var turbo_fx := 0.0

var trick_msg := ""             # Meldung zu Tricks (Salto, Überschlag)
var trick_t := 0.0

var intro_t := 7.0              # so lange bleiben LOS! und der Steuerungshinweis (Sekunden)
var intro_age := 0.0
var intro_seen := [false, false, false]   # links, rechts, Gas schon einmal gedrückt?
var intro_gone_t := -1.0                  # läuft, sobald alle drei benutzt wurden: Hinweis blendet aus

var _fps_t := 0.0
var _fps_n := 0
var _fps_worst := 0.0
var _fps_hitches := 0


func setup(h) -> void:
	host = h
	var layer := self
	host.weather.build_flash(layer)   # Blitzlicht bei Regen

	# Vignette (dunkle Ränder) und Tempo-Linien beim Turbo
	vignette = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = shader
	vignette.material = shader_mat
	layer.add_child(vignette)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.06, 0.62)
	sb.set_corner_radius_all(3)
	sb.border_color = Color(0.85, 0.22, 0.12, 0.95)
	sb.border_width_left = 4
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	hud_panel = panel
	panel.visible = false   # nur noch am Spielende sichtbar; im Spiel zeichnet arcade_hud

	arcade_hud = ArcadeHud.new()
	layer.add_child(arcade_hud)
	arcade_hud.pause_requested.connect(host.open_pause)
	arcade_hud.settings_requested.connect(host.open_config)
	arcade_hud.mute_requested.connect(func(): AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0)))
	over_ui = GameOverUI.new()
	layer.add_child(over_ui)

	hud = Label.new()
	_style_label(hud, 24)
	panel.add_child(hud)

	# Bildraten-Anzeige (F3): FPS, längster Frame der letzten Sekunde und Zahl aller Ruckler (Frames über 33 ms) seit Start
	fps_label = Label.new()
	layer.add_child(fps_label)
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	fps_label.offset_left = 16.0
	fps_label.offset_top = -112.0   # drei Zeilen: FPS, Zeichenaufrufe, Aufschlüsselung
	fps_label.offset_right = 1200.0
	fps_label.offset_bottom = -12.0
	_style_label(fps_label, 20)
	fps_label.visible = false

	msg = Label.new()
	layer.add_child(msg)
	msg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(msg, 36)

	# Banner für Treffer/Ereignisse (oben Mitte) und Kombo-Anzeige (oben rechts)
	banner = Label.new()
	layer.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 150.0
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(banner, 52)
	banner.add_theme_constant_override("outline_size", 12)
	banner.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.02))
	banner.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	banner.visible = false

	# Startanzeige im Arcade-Stil: LOS! und Steuerung als Tastenkappen (intro_ui.gd)
	intro_ui = IntroUI.new()
	layer.add_child(intro_ui)

	combo_label = Label.new()
	layer.add_child(combo_label)
	combo_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	combo_label.offset_left = -330.0
	combo_label.offset_right = -22.0
	combo_label.offset_top = host.combo_y0
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(combo_label, 56)
	combo_label.add_theme_constant_override("outline_size", 11)
	combo_label.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.02))
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.15))
	combo_label.visible = false
	combo_bar = ColorRect.new()
	combo_bar.color = Color(1.0, 0.62, 0.15, 0.9)
	combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(combo_bar)
	combo_bar.visible = false

	track_menu = TrackMenu.new()
	layer.add_child(track_menu)
	track_menu.setup()
	track_menu.sel = clampi(Tracks.current + 1, 0, track_menu.items.size() - 1)
	track_menu.set_env(Gfx.biome, Gfx.tod, Gfx.rain)
	track_menu.visible = host.in_menu
	arcade_hud.visible = not host.in_menu


func _style_label(l: Label, font_size: int) -> void:
	var k := UI.scale_for_control(arcade_hud) if is_instance_valid(arcade_hud) else 1.0
	l.add_theme_font_override("font", UI.font(true))
	l.add_theme_font_size_override("font_size", int(mini(font_size, 30) * k))
	l.add_theme_color_override("font_color", UI.TEXT)
	l.add_theme_color_override("font_outline_color", UI.PANEL)
	l.add_theme_constant_override("outline_size", 2)


func update(delta: float) -> void:
	var pedal := "GAS" if host.throttle > 0.0 else ("BREMSE" if host.throttle < 0.0 else "")
	if host.flight.airborne:
		pedal = "SPRUNG!"
	var g: float = host.course.grade_at(0.0)
	if g > 0.05:
		pedal += "  BERGAUF"
	elif g < -0.05:
		pedal += "  BERGAB"
	if host.score > host.best and host.best > 0 and not host.new_record_shown:
		host.new_record_shown = true
		show_banner("NEUER REKORD!")
		host.audio.play_sfx("salto", -2.0)
	var t := "PUNKTE %d    REKORD %d    LEBEN %d/%d    %d km/h    %s" % [host.score, maxi(host.best, host.score), maxi(host.health, 0), host.MAX_HEALTH, int(host.cur_speed * 1.6), pedal]
	_update_overlays(delta)
	turbo_fx = move_toward(turbo_fx, 1.0 if host.power.turbo > 0.0 else 0.0, 4.0 * delta)
	var vm := vignette.material as ShaderMaterial
	vm.set_shader_parameter("speed", clampf((host.speed - host.MIN_SPEED) / (host.MAX_SPEED - host.MIN_SPEED), 0.0, 1.0))
	vm.set_shader_parameter("turbo", turbo_fx)
	if trick_t > 0.0:
		trick_t -= delta
		t += "\n" + trick_msg
	t += host.power.status_text()
	hud.text = t
	arcade_hud.score = host.score
	arcade_hud.best = host.best
	arcade_hud.record_flash = host.new_record_shown
	arcade_hud.health = maxi(host.health, 0)
	arcade_hud.max_health = host.MAX_HEALTH
	arcade_hud.kmh = host.cur_speed * 1.6
	arcade_hud.kmh_max = host.MAX_SPEED * 1.6
	arcade_hud.pedal = pedal
	arcade_hud.turbo_on = host.power.turbo > 0.0
	arcade_hud.boost = host.boost.meter
	arcade_hud.boost_chain = host.boost.chain
	arcade_hud.trick = trick_msg if trick_t > 0.0 else ""
	arcade_hud.trick_a = trick_t
	arcade_hud.safe_t = host.power.safe_time()
	arcade_hud.track = not host.trk.is_empty()
	arcade_hud.gate_hint = host.gates.upcoming_hint() if arcade_hud.track else {}
	if arcade_hud.track:
		arcade_hud.time_left = host.time_left
		arcade_hud.progress = clampf(host.distance / host.trk_len, 0.0, 1.0)
		arcade_hud.marks = host.cp_marks
		arcade_hud.marks_done = host.cp_done
		arcade_hud.sect = host.cp_done + 1
		arcade_hud.sect_n = host.cp_marks.size() + 1
		arcade_hud.diff = Tracks.difficulty(host.trk, host.distance, host.trk_len)
		arcade_hud.track_name = str(host.trk["name"])
		arcade_hud.pop_a = host.time_pop
		arcade_hud.pop_v = host.time_pop_val
		if host.time_pop > 0.0:
			host.time_pop -= delta
	arcade_hud.powers = host.power.bars()
	arcade_hud.queue_redraw()

	if intro_t > 0.0:
		intro_t -= delta
		intro_age += delta
		msg.text = ""
		intro_ui.visible = not host.game_over and banner_t <= 0.0
		intro_ui.age = intro_age
		# Steuerhinweis ausblenden, sobald links, rechts und Gas einmal benutzt wurden
		var vw := get_viewport().get_visible_rect().size.x
		if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A) or Input.get_joy_axis(0, JOY_AXIS_LEFT_X) < -0.4 or (host.pointer_down and host.pointer_x < vw * 0.4):
			intro_seen[0] = true
		if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D) or Input.get_joy_axis(0, JOY_AXIS_LEFT_X) > 0.4 or (host.pointer_down and host.pointer_x > vw * 0.6):
			intro_seen[1] = true
		if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W) or host.pointer_down:
			intro_seen[2] = true
		if intro_gone_t < 0.0 and intro_seen[0] and intro_seen[1] and intro_seen[2]:
			intro_gone_t = 0.0
		var gone := 1.0
		if intro_gone_t >= 0.0:
			intro_gone_t += delta
			gone = clampf(1.0 - intro_gone_t / 0.4, 0.0, 1.0)
		intro_ui.fade = minf(clampf(intro_t / 1.2, 0.0, 1.0), gone)
		intro_ui.endless = host.trk.is_empty()   # B (Umgebung wechseln) gibt es nur im Endlos-Modus
	else:
		intro_ui.visible = false
		msg.text = ""


## Banner und Kombo-Anzeige.
func _update_overlays(delta: float) -> void:
	if banner_t > 0.0:
		banner_t -= delta
	banner.visible = false
	arcade_hud.event_text = banner.text if banner_t > 0.0 and not host.game_over else ""
	var pop := 1.0 + clampf(banner_t - 1.5, 0.0, 0.3) * 1.2
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(pop, pop)
	var show_combo: bool = host.combo.active() and not host.game_over
	combo_label.visible = false
	combo_bar.visible = false
	arcade_hud.combo_text = "KOMBO ×%d" % host.combo.multiplier() if show_combo else ""
	arcade_hud.combo_fraction = host.combo.fraction()
	if show_combo:
		combo_label.text = "KOMBO ×%d" % host.combo.multiplier()
		var vs := get_viewport().get_visible_rect().size
		var w: float = 250.0 * host.combo.fraction()
		combo_bar.position = Vector2(vs.x - 22.0 - w, host.combo_y0 + 78.0)
		combo_bar.size = Vector2(w, 10.0)

## Kurze Meldung im Banner oben in der Mitte (z. B. "GERAMMT!").
func show_banner(text: String) -> void:
	banner.text = text
	banner_t = 1.8


## Großer Schriftzug in der Bildmitte (Takedown).
func show_big(text: String) -> void:
	arcade_hud.big_text = text
	arcade_hud.big_t = 1.2
	arcade_hud.queue_redraw()


## Trick-Meldung (Salto, Überschlag), erscheint im Arcade-HUD und im Textpanel.
func show_msg(text: String) -> void:
	trick_msg = text
	trick_t = 2.0


## Cockpit-Ansicht: Tempo zeigt das Kombiinstrument, die Streckenleiste wandert nach oben.
func set_cockpit(on: bool) -> void:
	arcade_hud.hide_speedo = on
	arcade_hud.cockpit = on


## Turbo-Linien und Vignette sofort zurücksetzen (Explosion).
func reset_vignette() -> void:
	turbo_fx = 0.0
	var vm := vignette.material as ShaderMaterial
	vm.set_shader_parameter("turbo", 0.0)
	vm.set_shader_parameter("speed", 0.0)


## Pause öffnen (Auswahl WEITER / NEUSTART / RENNEN ABBRECHEN).
func open_pause() -> void:
	intro_ui.visible = false
	over_ui.open_pause()


## Spielende: Spiel-Anzeigen weg, Ergebnisbild an.
func show_result(title: String, sub: String, score: int, record: bool, rank: String, rows: Array, stars: int, extra: String, good: bool) -> void:
	hud.text = "Punkte %d" % score
	banner.visible = false
	combo_label.visible = false
	combo_bar.visible = false
	arcade_hud.visible = false
	hud_panel.visible = false
	intro_ui.visible = false
	over_ui.open_result(title, sub, score, record, rank, rows, stars, extra, good)


## Bildrate (F3): zählt Frames und aktualisiert die Anzeige einmal pro Sekunde.
func update_fps(delta: float) -> void:
	_fps_t += delta
	_fps_n += 1
	_fps_worst = maxf(_fps_worst, delta)
	if delta > 0.033:
		_fps_hitches += 1
	if _fps_t >= 1.0:
		if fps_label.visible:
			var calls := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			var objs := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
			var tris := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			fps_label.text = "Qualität: %s   %d FPS   längster Frame %.0f ms   Ruckler gesamt: %d\nZeichenaufrufe %d   Objekte %d   Dreiecke %dk\n%s" % [Cfg.active["quality"], roundi(float(_fps_n) / _fps_t), _fps_worst * 1000.0, _fps_hitches, calls, objs, tris / 1000, _surface_breakdown()]
		_fps_t = 0.0
		_fps_n = 0
		_fps_worst = 0.0


## Dritte Zeile der F3-Anzeige: wie viele sichtbare Mesh-Flächen aus welcher Gruppe stammen (grobe Schätzung ohne
## Schatten- und Vorlauf-Durchgänge: jede Fläche ist ein Zeichenaufruf).
func _surface_breakdown() -> String:
	var cam := get_viewport().get_camera_3d()
	if cam == null or host.world == null:
		return ""
	var w = host.world
	var g := {"Straße": 0, "Bäume": 0, "Kleinzeug": 0, "Felsen+Stämme": 0, "Waldtiefe": 0, "Autos": 0, "Sonstiges": 0}
	for n in w.segments:
		g["Straße"] += _surfaces(n, cam, true)
	for n in w.grass:
		g["Straße"] += _surfaces(n, cam, true)
	for n in w.scenery:
		var kind := str(n.get_meta("kind", ""))
		var key := "Sonstiges"
		if kind in ["pine", "leaf", "birch", "spine"]:
			key = "Bäume"
		elif kind in ["bush", "fern", "flower", "mushroom"]:
			key = "Kleinzeug"
		elif kind in ["rock", "stump", "log"]:
			key = "Felsen+Stämme"
		elif kind == "slab":
			key = "Waldtiefe"
		g[key] += _surfaces(n, cam, kind != "slab")
	for e in host.traffic.list:
		g["Autos"] += _surfaces(e.node, cam, true)
	var parts: PackedStringArray = []
	for k in g:
		parts.append("%s %d" % [k, g[k]])
	return "Sichtbare Flächen: " + "   ".join(parts)


func _surfaces(n: Node, cam: Camera3D, cull: bool) -> int:
	var total := 0
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null:
			var d := cam.global_position.distance_to(mi.global_position)
			var in_range := d >= mi.visibility_range_begin and (mi.visibility_range_end <= 0.0 or d <= mi.visibility_range_end)
			if in_range and (not cull or cam.is_position_in_frustum(mi.global_position)):
				total += mi.mesh.get_surface_count()
	for c in n.get_children():
		total += _surfaces(c, cam, cull)
	return total


func toggle_fps() -> void:
	fps_label.visible = not fps_label.visible

