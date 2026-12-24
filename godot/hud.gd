class_name Hud
extends CanvasLayer
## Anzeige während der Fahrt, Menü, Pause und Ergebnis.

signal action(name: String)
signal track_chosen(id: String)
signal diff_chosen(name: String)
signal opt_set(key: String, value: Variant)

const INK := Color("f4efe4")
const DIM := Color(0.957, 0.937, 0.894, 0.74)
const RED := Color("d8402c")
const SAND := Color("e9b872")
const SHADE := Color(0.055, 0.047, 0.055, 0.66)

## Einstellungen: [Gruppe, nur im Hauptmenü, [[Schlüssel, Name, Auswahl oder null für Regler], …]]
const VIEWS := {"nah": "Hinter dem Auto", "hoch": "Übersicht", "cockpit": "Cockpit"}
const ONOFF := {"1": "An", "0": "Aus"}
## Tageszeit, Wetter und Jahreszeit stehen im Hauptmenü und gelten für jede Szene
const WORLD := [["time", "Tageszeit", Mood.TIMES], ["sky", "Wetter", Mood.SKIES], ["land", "Jahreszeit", Mood.LANDS]]
const OPT := [
	["Ton", false, [["all", "Gesamt", null], ["mus", "Musik", null], ["eng", "Motor", null], ["fx", "Geräusche", null]]],
	["Fahren", false, [["cars", "Verkehr", {"0.5": "Wenig", "1": "Normal", "1.4": "Viel"}], ["tl", "Zeit bis zum Tor", {"1.4": "Entspannt", "1": "Normal", "0.85": "Knapp"}], ["steer", "Lenkung", {"0.7": "Ruhig", "1": "Normal", "1.35": "Direkt"}], ["view", "Kamera", VIEWS]]],
	["Bild", false, [["gfx", "Qualität", {"auto": "Automatisch", "low": "Niedrig", "mid": "Mittel", "high": "Hoch"}], ["blur", "Bewegungsunschärfe", {"1": "An", "0.45": "Schwach", "0": "Aus"}], ["shake", "Kamerawackeln", ONOFF], ["mir", "Rückspiegel", ONOFF], ["diag", "Diagnose (F3)", ONOFF]]],
	["Sprache · Language", true, [["lang", "Sprache", {"de": "Deutsch", "en": "English"}]]],
]

var game: Game
var opt := {}
var opt_grid := GridContainer.new()
var opt_groups: Array[Array] = []     # [Kasten, nur im Hauptmenü]
var opt_btns := {}
var opt_sliders := {}
var opt_hint := Label.new()
var cond := Label.new()
var world_btns := {}
var cam_btn := Button.new()
var gear_btn := Button.new()
var diag := Diag.new()
var infos := {}
var f_big: Font = load("res://font/barlow-condensed-latin-700-italic.woff2")
var f_it: Font = load("res://font/barlow-condensed-latin-600-italic.woff2")
var f_sb: Font = load("res://font/barlow-condensed-latin-600-normal.woff2")
var f_md: Font = load("res://font/barlow-condensed-latin-500-normal.woff2")

var draw_c := Control.new()
var tint := ColorRect.new()
var sheets := {}
var pause_btn := Button.new()
var title := Label.new()
var menu_text := Label.new()
var race_laps := 2
var res_head := Label.new()
var song_lbl := Label.new()
var song_t := 0.0
var roll := ScrollContainer.new()   # Abspann
var roll_a := Control.new()
var roll_title: Label
var roll_b := Control.new()
var roll_y := 0.0
var roll_hold := 0.0
var res_sub := Label.new()
var res_pts := Label.new()
var cards := {}
var diffs := {}
var music_btns: Array[Button] = []
var card_scroll := ScrollContainer.new()
var loading := ColorRect.new()
var load_lbl := Label.new()
var state := "load"
var hurt := 0.0

var msg := ""
var msg_style := ""
var msg_t := 0.0
var cnt := ""
var cnt_t := 9.0
var crash_head := ""
var crash_sub := ""
var crash_a := 0.0
var crash_on := false
var add_s := 0.0
var add_t := 9.0
var life_t := 9.0
var life_d := 0
var thumb := Vector2.INF
var thumb_at := Vector2.ZERO
var thumb_state := ""


## Karte für eine Strecke: kleine Farblandschaft plus Name
class Card:
	extends Button
	var cols: Array[Color] = []
	var title := ""
	var sub := ""
	var hud: Hud

	func _draw() -> void:
		var w := size.x
		var k := 1.0 if button_pressed or is_hovered() else 0.78
		for i in 14:
			draw_rect(Rect2(0, i * 3, w, 3), cols[0].lerp(cols[1], i / 13.0) * Color(k, k, k))
		draw_colored_polygon([Vector2(0, 42), Vector2(w * 0.3, 32), Vector2(w * 0.55, 40), Vector2(w * 0.8, 29), Vector2(w, 38), Vector2(w, 62), Vector2(0, 62)], cols[3] * Color(k, k, k))
		draw_colored_polygon([Vector2(0, 50), Vector2(w * 0.4, 44), Vector2(w, 52), Vector2(w, 62), Vector2(0, 62)], cols[2] * Color(k, k, k))
		draw_rect(Rect2(0, 62, w, size.y - 62), Color(0.055, 0.04, 0.04, 0.92))
		draw_string(hud.f_big, Vector2(11, 83), title, HORIZONTAL_ALIGNMENT_LEFT, w - 14, 22, Color.WHITE)
		draw_string(hud.f_md, Vector2(11, 101), sub, HORIZONTAL_ALIGNMENT_LEFT, w - 14, 15, Hud.DIM)
		if button_pressed:
			draw_rect(Rect2(1, 1, w - 2, size.y - 2), Hud.INK, false, 2.0)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	tint.material = World.mat("tint")
	for c: Control in [tint, draw_c, loading]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)
	add_child(draw_c)
	draw_c.draw.connect(_draw_hud)
	_corner(pause_btn, 0, "Pause", "pause", func() -> void:
		pause_btn.draw_rect(Rect2(16, 15, 5, 18), INK)
		pause_btn.draw_rect(Rect2(27, 15, 5, 18), INK))
	_corner(cam_btn, 1, "Kamera wechseln", "view", func() -> void:
		cam_btn.draw_polyline([Vector2(12, 18), Vector2(17, 18), Vector2(20, 14), Vector2(28, 14), Vector2(31, 18), Vector2(36, 18), Vector2(36, 34), Vector2(12, 34), Vector2(12, 17)], INK, 2.0, true)
		cam_btn.draw_arc(Vector2(24, 26), 5, 0, TAU, 24, INK, 2.0, true))
	_corner(gear_btn, 2, "Einstellungen", "opt", func() -> void:
		for q: Array in [[18, 30], [30, 18]]:
			gear_btn.draw_line(Vector2(12, q[0]), Vector2(36, q[0]), INK, 2.0)
			gear_btn.draw_circle(Vector2(q[1], q[0]), 4.5, INK))
	_menu()
	_result()
	_pause()
	_options()
	_credits()
	diag.position = Vector2(20, 0)
	add_child(diag)
	loading.color = Color("17120f")
	loading.mouse_filter = Control.MOUSE_FILTER_STOP
	load_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	load_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style(load_lbl, f_md, 24, INK)
	load_lbl.text = T.t("Das Spiel wird geladen …")
	loading.add_child(load_lbl)
	add_child(loading)
	show_sheet("load")


func _corner(b: Button, i: int, tip: String, act: String, icon: Callable) -> void:
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_right = -20 - i * 56
	b.offset_left = b.offset_right - 48
	b.offset_top = 16
	b.offset_bottom = 64
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = T.t(tip)
	for st: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _box(SHADE))
	b.draw.connect(icon)
	b.pressed.connect(action.emit.bind(act))
	add_child(b)


func _box(c: Color, left := Color.TRANSPARENT) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.content_margin_left = 18
	b.content_margin_right = 18
	b.content_margin_top = 9
	b.content_margin_bottom = 10
	if left.a > 0.0:
		b.border_width_left = 3
		b.border_color = left
	return b


func _style(l: Control, f: Font, size: int, c: Color) -> void:
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)


func _button(text: String, act: String, c: Color, hover: Color, left := Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.text = T.t(text)
	b.custom_minimum_size.y = 46
	_style(b, f_sb, 21, INK)
	for s: String in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(s, INK)
	b.add_theme_stylebox_override("normal", _box(c, left))
	b.add_theme_stylebox_override("hover", _box(hover, left))
	b.add_theme_stylebox_override("pressed", _box(hover, left))
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.set_border_width_all(2)
	f.border_color = SAND
	f.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus", f)
	if act:
		b.pressed.connect(action.emit.bind(act))
	return b


func _sheet(id: String) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.offsets = [0.0, 0.5, 0.75]
	gt.gradient.colors = [Color(0.055, 0.04, 0.04, 0.84), Color(0.055, 0.04, 0.04, 0.32), Color(0.055, 0.04, 0.04, 0.0)]
	gt.fill_from = Vector2(0.05, 1.0)
	gt.fill_to = Vector2(0.85, 0.35)
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(g)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 34
	v.offset_right = -20
	v.offset_top = 14
	v.offset_bottom = -26
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	add_child(root)
	sheets[id] = root
	return v


func _label(v: Container, l: Label, f: Font, size: int, c: Color) -> Label:
	_style(l, f, size, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return l


func _mode(title: String, sub: String, act: String, main_ := false) -> Button:
	var b := _button("", act, RED if main_ else SHADE, Color("ea5340") if main_ else Color(0.235, 0.19, 0.165, 0.88), INK if main_ else SAND)
	b.custom_minimum_size = Vector2(212, 78)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := Color(1, 1, 1, 0.9) if main_ else DIM
	b.draw.connect(func() -> void:
		b.draw_string(f_big, Vector2(20, 36), T.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, INK)
		b.draw_string(f_md, Vector2(20, 60), T.t(sub if act != "race" else "%d Runden gegen fünf Gegner" % race_laps), HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 26, 17, col))
	return b


func _menu() -> void:
	var v := _sheet("menu")
	_label(v, title, f_big, 92, INK).text = "Einhand-Racer"
	_label(v, menu_text, f_md, 19, DIM)
	menu_text.custom_minimum_size.x = 100
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	card_scroll.custom_minimum_size.y = 112
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card_scroll.add_child(h)
	v.add_child(card_scroll)
	var grp := ButtonGroup.new()
	var srgb := func(a: Array) -> Color: return Color(minf(1.0, a[0] * 1.15), minf(1.0, a[1] * 1.15), minf(1.0, a[2] * 1.15)).linear_to_srgb()
	for id: String in Track.ORDER:
		var th: Dictionary = infos[id]
		var c := Card.new()
		c.hud = self
		c.toggle_mode = true
		c.button_group = grp
		c.flat = true
		c.custom_minimum_size = Vector2(152, 110)
		c.cols.assign([srgb.call(th.sky[1]), srgb.call(th.air[1]), srgb.call(th.g.dry), srgb.call(th.g.rockA)])
		c.title = T.t(th.name)
		c.sub = T.t(th.sub)
		c.tooltip_text = c.title + ": " + c.sub
		c.pressed.connect(track_chosen.emit.bind(id))
		h.add_child(c)
		cards[id] = c
	var w := HFlowContainer.new()
	w.add_theme_constant_override("h_separation", 12)
	w.add_theme_constant_override("v_separation", 6)
	w.custom_minimum_size.x = 200
	for e: Array in WORLD:
		var q := HBoxContainer.new()
		q.add_theme_constant_override("separation", 8)
		var n := Label.new()
		_style(n, f_md, 17, DIM)
		n.text = T.t(e[1])
		q.add_child(n)
		var o := OptionButton.new()
		for k: String in e[2]:
			o.add_item(T.t(e[2][k]))
		_style(o, f_sb, 19, INK)
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			o.add_theme_stylebox_override(st, _box(SHADE if st == "normal" else Color(0.235, 0.19, 0.165, 0.88)))
		o.get_popup().add_theme_font_override("font", f_sb)
		o.get_popup().add_theme_font_size_override("font_size", 19)
		o.item_selected.connect(func(i: int) -> void: opt_set.emit(e[0], e[2].keys()[i]))
		q.add_child(o)
		w.add_child(q)
		world_btns[e[0]] = o
	v.add_child(w)
	var m := HFlowContainer.new()
	m.add_theme_constant_override("h_separation", 10)
	m.add_theme_constant_override("v_separation", 8)
	m.add_child(_mode("Rennen", "2 Runden gegen fünf Gegner", "race", true))
	m.add_child(_mode("Jagd", "Abschüsse sammeln, Polizei im Nacken", "jagd"))
	m.add_child(_mode("Endlos", "Fahr, bis alle Leben weg sind", "endlos"))
	m.custom_minimum_size.x = 200
	v.add_child(m)
	var d := HBoxContainer.new()
	d.add_theme_constant_override("separation", 4)
	var dg := ButtonGroup.new()
	for n: Array in [["leicht", "Leicht · 5 Leben"], ["normal", "Normal · 3 Leben"], ["schwer", "Schwer · 2 Leben"]]:
		var b := _button(n[1], "", SHADE, SHADE)
		b.toggle_mode = true
		b.button_group = dg
		_style(b, f_sb, 18, DIM)
		b.add_theme_stylebox_override("pressed", _box(SAND))
		b.add_theme_stylebox_override("hover_pressed", _box(SAND))
		for s: String in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(s, Color("17120f"))
		b.pressed.connect(diff_chosen.emit.bind(n[0]))
		d.add_child(b)
		diffs[n[0]] = b
	v.add_child(d)
	var ob := _button("Einstellungen", "opt", SHADE, Color(0.235, 0.19, 0.165, 0.88))
	var oh := HBoxContainer.new()
	oh.add_theme_constant_override("separation", 14)
	oh.add_child(ob)
	_style(cond, f_md, 18, DIM)
	cond.text = T.t("Ton, Bild, Fahren, Sprache")
	oh.add_child(cond)
	oh.add_child(_button("Abspann", "cred", SHADE, Color(0.235, 0.19, 0.165, 0.88)))
	v.add_child(oh)
	_label(v, Label.new(), f_md, 17, DIM).text = T.t("← → oder Daumen ziehen: lenken   ·   ↑ oder hochschieben: Turbo   ·   ↓ oder runterziehen: bremsen, mit Lenken driften\nRechtzeitig durchs nächste Zeittor   ·   In der Luft ↑ ↓: Salto, rechtzeitig loslassen   ·   C: Sicht wechseln")


func _row(v: VBoxContainer, list: Array) -> void:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 10)
	h.add_theme_constant_override("v_separation", 8)
	for i in list.size():
		var b := _button(list[i][0], list[i][1], RED if i == 0 else SHADE, Color("ea5340") if i == 0 else Color(0.235, 0.19, 0.165, 0.88))
		if list[i][1] == "music":
			music_btns.append(b)
		h.add_child(b)
	v.add_child(h)


func _result() -> void:
	var v := _sheet("result")
	_label(v, res_head, f_big, 96, INK)
	_label(v, res_sub, f_md, 20, DIM)
	_label(v, res_pts, f_md, 26, INK)
	_row(v, [["Nochmal", "again"], ["Menü", "menu"]])


func _pause() -> void:
	var v := _sheet("pause")
	_label(v, Label.new(), f_big, 96, INK).text = T.t("Pause")
	_label(v, Label.new(), f_md, 20, DIM).text = T.t("Hier wird nichts rot. Weiter, wenn du so weit bist.")
	_label(v, song_lbl, f_md, 18, DIM)
	_row(v, [["Weiter", "resume"], ["Neu starten", "again"], ["Einstellungen", "opt"], ["Musik: an", "music"], ["Nächstes Stück", "next"], ["Vollbild", "full"], ["Menü", "menu"]])


func _credits() -> void:
	var v := _sheet("cred")
	var root: Control = sheets.cred
	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.04, 0.04, 0.8)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	root.move_child(bg, 1)
	_row(v, [["Zurück", "credx"]])
	roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	roll.gui_input.connect(func(e: InputEvent) -> void:   # wer selbst blättert, hält das Laufband kurz an
		if e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventScreenDrag:
			roll_hold = 2.5)
	v.add_child(roll)
	v.move_child(roll, 0)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.add_theme_constant_override("separation", 4)
	roll.add_child(c)
	c.add_child(roll_a)
	var line := func(t: String, f: Font, size: int, col: Color) -> void:
		_label(c, Label.new(), f, size, col).text = t
		(c.get_child(-1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap := func(h: float) -> void:
		var g := Control.new()
		g.custom_minimum_size.y = h
		c.add_child(g)
	line.call("Einhand-Racer", f_big, 84, INK)
	roll_title = c.get_child(-1)
	gap.call(40)
	for s: Array in Credits.LIST:
		if Credits.rows(s).is_empty():
			continue
		line.call(T.t(s[0]), f_big, 26, SAND)
		for r: Array in Credits.rows(s):
			var h := HFlowContainer.new()
			h.alignment = FlowContainer.ALIGNMENT_CENTER
			h.add_theme_constant_override("h_separation", 12)
			h.mouse_filter = Control.MOUSE_FILTER_PASS
			var n: Control
			if r[2]:
				var l := LinkButton.new()
				l.text = r[0]
				l.uri = r[2]
				l.mouse_filter = Control.MOUSE_FILTER_PASS
				l.add_theme_color_override("font_hover_color", SAND)
				n = l
			else:
				var l := Label.new()
				l.text = T.t(r[0])
				n = l
			_style(n, f_sb, 25, INK)
			h.add_child(n)
			if r[1]:
				var w := Label.new()
				w.text = r[1] if r[2] else T.t(r[1])
				_style(w, f_md, 19, DIM)
				h.add_child(w)
			c.add_child(h)
		if s[2]:
			line.call(s[2], f_md, 16, DIM)
		gap.call(40)
	line.call(T.t("Danke an alle, die ihre Arbeit verschenken."), f_md, 24, INK)
	line.call(T.t("Und danke fürs Fahren. Mit einer Hand."), f_md, 24, INK)
	c.add_child(roll_b)


func credits() -> void:
	show_sheet("cred")
	roll_y = 0.0
	roll_hold = 0.0
	roll.scroll_vertical = 0


func song(t: String) -> void:   # Welches Stück läuft: kurz im Rennen, dauerhaft in der Pause
	song_lbl.text = t
	song_lbl.visible = t != ""
	song_t = 6.0


func _options() -> void:
	var v := _sheet("opt")
	var root: Control = sheets.opt
	var bg := ColorRect.new()
	bg.color = Color(0.067, 0.047, 0.043, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	root.move_child(bg, 1)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	_label(v, Label.new(), f_big, 54, INK).text = T.t("Einstellungen")
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	v.add_child(sc)
	opt_grid.columns = 2
	opt_grid.add_theme_constant_override("h_separation", 44)
	opt_grid.add_theme_constant_override("v_separation", 16)
	opt_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(opt_grid)
	for g: Array in OPT:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 5)
		_label(box, Label.new(), f_big, 26, SAND).text = T.t(g[0])
		for e: Array in g[2]:
			box.add_child(_option(e))
		opt_grid.add_child(box)
		opt_groups.append([box, g[1]])
	_label(v, opt_hint, f_md, 18, DIM).text = T.t("Tageszeit, Wetter, Jahreszeit und Sprache stellst du im Hauptmenü ein.")
	_row(v, [["Fertig", "optx"], ["Zurücksetzen", "reset"]])


func _option(e: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	_style(l, f_md, 19, INK)
	l.text = T.t(e[1])
	l.custom_minimum_size.x = 146
	h.add_child(l)
	var key: String = e[0]
	if e[2] == null:
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 5
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size = Vector2(110, 40)
		var out := Label.new()
		_style(out, f_md, 19, DIM)
		out.custom_minimum_size.x = 48
		out.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for st: Array in [["slider", Color(1, 1, 1, 0.2)], ["grabber_area", SAND], ["grabber_area_highlight", SAND]]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = st[1]
			sb.content_margin_top = 3
			sb.content_margin_bottom = 3
			s.add_theme_stylebox_override(st[0], sb)
		s.value_changed.connect(func(x: float) -> void:
			out.text = "%d %%" % x
			opt_set.emit(key, x))
		opt_sliders[key] = [s, out]
		h.add_child(s)
		h.add_child(out)
		return h
	var f := HFlowContainer.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_constant_override("h_separation", 4)
	f.add_theme_constant_override("v_separation", 4)
	var grp := ButtonGroup.new()
	for k: String in e[2]:
		var b := _toggle(e[2][k], grp)
		b.pressed.connect(func() -> void: opt_set.emit(key, k))
		f.add_child(b)
		opt_btns[key + "/" + k] = b
	h.add_child(f)
	return h


func _toggle(text: String, grp: ButtonGroup) -> Button:
	var b := _button(text, "", Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.16))
	b.toggle_mode = true
	b.button_group = grp
	b.custom_minimum_size.y = 40
	_style(b, f_sb, 18, DIM)
	for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var q := _box(SAND if st.ends_with("pressed") else Color(1, 1, 1, 0.09 if st == "normal" else 0.16))
		q.content_margin_left = 12
		q.content_margin_right = 12
		q.content_margin_top = 5
		q.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, q)
	for st: String in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, Color("17120f"))
	return b


## Anzeige der Einstellungen an die gespeicherten Werte angleichen
func sync() -> void:
	for k: String in opt_btns:
		var q := k.split("/")
		opt_btns[k].set_pressed_no_signal(str(opt[q[0]]) == q[1])
	for k: String in opt_sliders:
		opt_sliders[k][0].set_value_no_signal(opt[k])
		opt_sliders[k][1].text = "%d %%" % opt[k]
	var own := Mood.own(game.trk.id if game and game.trk.id else "costa")
	for e: Array in WORLD:   # „Vorgabe“ zeigt, was die Szene mitbringt
		var b: OptionButton = world_btns[e[0]]
		b.set_item_text(0, "%s (%s)" % [T.t(own[e[0]]), T.t("Vorgabe")])
		b.select(maxi(0, e[2].keys().find(opt[e[0]])))


func options(from_menu: bool) -> void:
	for g in opt_groups:
		g[0].visible = from_menu or not g[1]
	opt_hint.visible = not from_menu
	sync()
	show_sheet("opt")


func show_sheet(id: String) -> void:   # menu, result, pause, opt, load oder play
	state = id
	for k: String in sheets:
		sheets[k].visible = k == id
	loading.visible = id == "load"
	for b: Button in [pause_btn, cam_btn, gear_btn]:
		b.visible = id == "play"
	if sheets.has(id):
		var b: Button = sheets[id].find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return not x is Card and not x is OptionButton and x.is_visible_in_tree())[0 if id != "opt" else -2]
		b.grab_focus.call_deferred()


func info(th: Dictionary, id: String, diff: String) -> void:
	race_laps = int(th.get("laps", 2))
	menu_text.text = T.t(th.text)
	cards[id].set_pressed_no_signal(true)
	for k: String in cards:
		cards[k].queue_redraw()
	diffs[diff].set_pressed_no_signal(true)
	card_scroll.ensure_control_visible.call_deferred(cards[id])


func bind(g: Game) -> void:
	game = g
	g.message.connect(func(t: String, s: String) -> void:
		msg = T.t(t) if T.EN.has(t) else t
		msg_style = s
		msg_t = 1.7 if s == "big" else 1.1)
	g.counted.connect(count_in)
	g.time_added.connect(func(s: float) -> void:
		add_s = s
		add_t = 0.0)
	g.lives_changed.connect(func(d: int) -> void:
		life_d = d
		life_t = 0.0)
	g.damaged.connect(func(k: float) -> void: hurt = minf(1.0, hurt + k * 5.0))
	g.crashed.connect(func(why: String, lives: int) -> void:
		crash_on = why != ""
		if why:
			msg_t = 0.0
			crash_head = (T.t("Letztes Leben!") if lives == 1 else "") if lives > 0 else T.t("Totalschaden.")
			crash_sub = T.t({"Quer": "Rot heißt: Da kommt einer von der Seite.", "Dach": "Räder nach unten, das war die Aufgabe.", "Frontal": "Der hatte Vorfahrt.", "Mauer": "Die Mauer war zuerst da.", "Schrott": "Mehr Beule als Auto."}.get(why, "Abstand halten wär’s gewesen.")))


func count_in(n: int) -> void:
	cnt = str(n) if n else T.t("LOS!")
	cnt_t = 0.0


func tick(dt: float) -> void:
	title.add_theme_font_size_override("font_size", 92 if draw_c.size.x > draw_c.size.y else 66)
	var tall := draw_c.size.x < draw_c.size.y
	for i in 3:   # hochkant untereinander, sonst liegen sie auf der Uhr
		var b: Button = [pause_btn, cam_btn, gear_btn][i]
		b.offset_right = -20.0 if tall else -20.0 - i * 56
		b.offset_left = b.offset_right - 48
		b.offset_top = 16.0 + i * 56 if tall else 16.0
		b.offset_bottom = b.offset_top + 48
	opt_grid.columns = 1 if tall else 2
	diag.position = Vector2(20, draw_c.size.y - diag.size.y - 18) if state == "play" else Vector2(draw_c.size.x - diag.size.x - 20, 16)
	msg_t -= dt
	song_t -= dt
	if state == "cred":
		roll_title.add_theme_font_size_override("font_size", 52 if tall else 84)
		roll_a.custom_minimum_size.y = roll.size.y * 0.72
		roll_b.custom_minimum_size.y = roll.size.y * 0.46
		roll_hold -= dt
		if roll_hold > 0.0 or absf(roll.scroll_vertical - roll_y) > 3.0:
			roll_y = roll.scroll_vertical
		if roll_hold <= 0.0:
			roll_y = minf(roll_y + dt * 46.0, maxf(0.0, roll.get_v_scroll_bar().max_value - roll.size.y))
			roll.scroll_vertical = int(roll_y)
	cnt_t += dt
	add_t += dt
	life_t += dt
	hurt *= exp(-3.0 * dt)
	crash_a = move_toward(crash_a, 1.0 if crash_on else 0.0, dt * 3.5)
	(tint.material as ShaderMaterial).set_shader_parameter("hurt", hurt * 0.5)
	draw_c.queue_redraw()


func _center(f: Font, y: float, t: String, size: int, c: Color) -> void:
	draw_c.draw_string_outline(f, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, draw_c.size.x, size, 6, Color(0, 0, 0, 0.16 * c.a))
	draw_c.draw_string(f, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, draw_c.size.x, size, c)


func _text(f: Font, p: Vector2, t: String, size: int, c: Color, right := false) -> float:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if right:
		p.x -= w
	draw_c.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.18 * c.a))
	draw_c.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	return w


func _bar(y: float, w: float, h: float, v: float, c: Color) -> void:
	var r := draw_c.size.x - 20.0
	var sk := h * 0.32
	for q: Array in [[w, Color(0.05, 0.04, 0.04, 0.55)], [w * clampf(v, 0.0, 1.0), c]]:
		if q[0] > 1.0:
			draw_c.draw_colored_polygon([Vector2(r - q[0] + sk, y), Vector2(r + sk, y), Vector2(r - sk, y + h), Vector2(r - q[0] - sk, y + h)], q[1])


func _car(p: Vector2, k: float, c: Color) -> void:
	var a := PackedVector2Array([Vector2(2, 13), Vector2(2, 9), Vector2(9, 7), Vector2(15, 2), Vector2(26, 2), Vector2(33, 7), Vector2(38, 9), Vector2(38, 13)])
	for i in a.size():
		a[i] = p + a[i] * k
	draw_c.draw_colored_polygon(a, c)
	draw_c.draw_circle(p + Vector2(9, 13) * k, 3.4 * k, c)
	draw_c.draw_circle(p + Vector2(31, 13) * k, 3.4 * k, c)


static func clock_text(t: float) -> String:
	var q := "%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]
	return q.replace(".", ",") if T.lang == "de" else q


func _draw_hud() -> void:
	if not game or state not in ["play", "pause"]:
		return
	var g := game
	var p := g.p
	var W := draw_c.size.x
	var H := draw_c.size.y
	if state == "play":
		if song_t > 0.0 and song_lbl.text:
			_text(f_md, Vector2(20, H - (diag.size.y + 34 if diag.visible else 22.0)), song_lbl.text, 18, Color(INK, clampf(song_t * 2.0, 0.0, 1.0)))
		# links oben: Platz, Zeit, Leben, Kombo
		var x := 20.0
		var a := T.dots(roundi(g.score / 10.0) * 10) + " " + T.t("Punkte")
		var b := T.num(maxf(0.0, p.prog) / 1000.0) + " km"
		if g.mode == "race":
			x += _text(f_big, Vector2(x, 66), str(g.rank()), 66, INK)
			x += _text(f_big, Vector2(x + 2, 66), "/6", 30, DIM) + 16
			a = clock_text(g.time)
			b = "%s %d %s %d" % [T.t("Runde"), clampi(int(p.prog / g.trk.length) + 1, 1, g.laps), T.t("von"), g.laps]
		elif g.mode == "jagd":
			x += _text(f_big, Vector2(x, 66), str(g.tds), 66, INK) + 14
			b = T.t("Abschüsse")
		_text(f_sb, Vector2(x, 40), a, 27, INK)
		_text(f_md, Vector2(x, 62), b, 19, DIM)
		var pop := maxf(0.0, 1.0 - life_t / 0.9)
		for i in g.max_lives:
			var c := INK if i < g.lives else Color(INK, 0.25)
			if pop > 0.0:
				c = c.lerp(Color(1, 0.25, 0.2) if life_d < 0 else Color(0.6, 1, 0.6), pop)
			_car(Vector2(20 + i * 46 * (1.0 + pop * 0.3) + (sin(life_t * 60.0) * 5.0 * pop if life_d < 0 else 0.0), 82), 1.0 + pop * 0.3, c)
		if g.combo > 1:
			_text(f_big, Vector2(20, 148), "×%d" % g.combo, 44, SAND)
			draw_c.draw_rect(Rect2(20, 156, 70 * clampf(g.combo_t / 6.0, 0, 1), 3), SAND)
		# Mitte oben: Zeit bis zum Tor
		var ck := maxf(0.0, g.clock)
		var low := ck < 6.0 and not g.over
		_center(f_big, 72, T.num(ck) if ck < 10.0 else str(ceili(ck)), 76 + (int(5.0 + 5.0 * sin(g.t * 12.0)) if low else 0), Color("ff6a4a") if low else INK)
		var gd := maxi(0, roundi((g.next_gate() - p.prog) / 10.0) * 10)
		_center(f_md, 95, "%s %d m" % [T.t("Ziel in" if g.gi % g.trk.gates.size() == g.trk.gates.size() - 1 else "Tor in"), gd], 18, DIM)
		if g.xd > -5.0 and g.xd < 340.0:   # Ampel voraus
			draw_c.draw_rect(Rect2(W / 2 - 40, 106, 80, 28), Color(0.05, 0.04, 0.04, 0.6))
			for i in 3:
				var on: bool = "RYG"[i] == g.xst
				var c: Color = [Color("ff3b26"), Color("ffb52e"), Color("46d97a")][i]
				if on:
					draw_c.draw_circle(Vector2(W / 2 - 23 + i * 23, 120), 12, Color(c, 0.3))
				draw_c.draw_circle(Vector2(W / 2 - 23 + i * 23, 120), 7.5, c if on else Color(1, 1, 1, 0.14))
		if add_t < 1.6:
			var q := clampf(add_t / 0.2, 0, 1) * clampf((1.6 - add_t) / 0.5, 0, 1)
			_text(f_big, Vector2(W / 2 + 62, 50 + 12 * (1.0 - clampf(add_t / 0.2, 0, 1))), "+%s s" % T.num(add_s).trim_suffix(",0").trim_suffix(".0"), 34, Color(0.66, 0.88, 0.54, q))
		if msg_t > 0.0:
			var q := clampf(msg_t / 0.16, 0, 1)
			_center(f_big if msg_style == "big" else f_it, H * 0.27, msg, int(minf(68, W * 0.09)) if msg_style == "big" else 32, Color({"cop": Color("a9d0ff"), "red": Color("ff8a6e")}.get(msg_style, INK), q))
		if cnt_t < 0.95:
			_center(f_big, H * 0.48, cnt, int(minf(190, W * 0.34) * (1.0 + 0.25 * maxf(0, 1.0 - cnt_t / 0.12))), Color(INK, clampf(cnt_t / 0.12, 0, 1) * clampf((0.95 - cnt_t) / 0.3, 0, 1)))
		if crash_a > 0.0:
			var y := H * 0.84
			if crash_head:
				_text(f_big, Vector2(20, y - 40), crash_head, int(minf(64, W * 0.12)), Color(INK, crash_a))
			_text(f_it, Vector2(20, y), crash_sub, int(minf(34, W * 0.065)), Color(INK, crash_a * 0.85))
	# rechts unten: Tempo, Turbo, Zustand
	var bw := minf(300, W * 0.46)
	var u := _text(f_md, Vector2(W - 20, H - 72), "km/h", 19, DIM if g.kv != "cockpit" or W < H else Color.TRANSPARENT, true)
	if g.kv != "cockpit" or W < H:
		_text(f_big, Vector2(W - 28 - u, H - 72), str(roundi((absf(p.vs) if p.wreck else p.v) * 3.6)), 100, INK, true)
	_bar(H - 60, bw, 10, p.boost, Color("fff1cf") if p.boosting else SAND)
	_bar(H - 44, bw, 4, 1.0 - p.dmg, RED if p.dmg > 0.6 else DIM)
	_text(f_md, Vector2(W - 20, H - 20), T.t("Turbo / Zustand"), 15, DIM, true)
	# links: Schild, Geist und andere Extras mit Restzeit
	var ey := 166.0
	for e: Array in g.effects():
		var c := Color(e[3], 0.35 if e[1] < 2.5 and fmod(e[1] * 3.0, 1.0) < 0.4 else 1.0)
		draw_c.draw_rect(Rect2(20, ey, 196, 46), Color(0.05, 0.04, 0.04, 0.6))
		draw_c.draw_rect(Rect2(20, ey, 4, 46), c)
		_text(f_it, Vector2(34, ey + 25), T.t(e[0]), 24, c)
		_text(f_it, Vector2(206, ey + 25), str(ceili(e[1])), 24, c, true)
		draw_c.draw_rect(Rect2(34, ey + 34, 172 * clampf(e[1] / e[2], 0, 1), 5), c)
		ey += 55
	if thumb != Vector2.INF:
		draw_c.draw_rect(Rect2(thumb.x - 62, thumb.y - 2, 124, 4), Color(1, 1, 1, 0.22))
		var c: Color = {"b": SAND, "d": RED}.get(thumb_state, Color.WHITE)
		draw_c.draw_circle(thumb_at, 25, Color(c, 0.4 if thumb_state else 0.2))
		draw_c.draw_arc(thumb_at, 25, 0, TAU, 32, Color(c, 0.6), 2.0, true)
