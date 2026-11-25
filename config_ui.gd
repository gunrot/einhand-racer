extends CanvasLayer
## Einstellungsfenster (Taste C). Das Spiel pausiert, solange es offen ist.
## Zwei Seiten mit je eigenen Presets: "Spiel" (Fahren, Strecke, Sprünge, Gegner, Ton) und "Qualität".
## »Übernehmen & Neustart« speichert alles und startet die Runde neu, Esc/Abbrechen verwirft die Änderungen.

const Cfg := preload("res://cfg.gd")

signal apply_requested
signal closed

const PAGES := {"game": "Spiel", "quality": "Qualität"}

var page := "game"
var edits := {"game": {}, "quality": {}}     # bearbeitete Werte je Seite (gehen beim Seitenwechsel nicht verloren)
var names := {"game": "", "quality": ""}      # zuletzt geladenes Preset je Seite
var rows := {}                                # Schlüssel -> {slider, value, check}
var content: VBoxContainer
var preset_opt: OptionButton
var name_edit: LineEdit
var status: Label
var tab_btns := {}
var delete_btn: Button


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	for p in PAGES:
		edits[p] = Cfg.values[p].duplicate()
		names[p] = Cfg.active[p]
	_build()
	_switch_page("game")


# ---------------------------------------------------------------- Aufbau
func _lbl(text: String, size: int = 18, color: Color = Color(0.92, 0.93, 0.95)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _btn(text: String, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	add_child(margin)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.10, 0.98)
	sb.set_corner_radius_all(6)
	sb.border_color = Color(0.85, 0.22, 0.12, 0.95)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	# Kopfzeile: Titel, Seiten, Schließen
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(_lbl("EINSTELLUNGEN", 28, Color(1.0, 0.78, 0.30)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var grp := ButtonGroup.new()
	for p in PAGES:
		var tb := _btn(PAGES[p], 20)
		tb.toggle_mode = true
		tb.button_group = grp
		tb.custom_minimum_size = Vector2(130, 0)
		tb.pressed.connect(_switch_page.bind(p))
		head.add_child(tb)
		tab_btns[p] = tb
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp2)
	var x := _btn("✕", 20)
	x.pressed.connect(_close)
	head.add_child(x)
	root.add_child(head)

	# Preset-Leiste
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 8)
	pr.add_child(_lbl("Preset:", 18))
	preset_opt = OptionButton.new()
	preset_opt.custom_minimum_size = Vector2(220, 0)
	preset_opt.add_theme_font_size_override("font_size", 18)
	preset_opt.focus_mode = Control.FOCUS_NONE
	pr.add_child(preset_opt)
	var load_b := _btn("Laden")
	load_b.pressed.connect(_on_load)
	pr.add_child(load_b)
	delete_btn = _btn("Löschen")
	delete_btn.pressed.connect(_on_delete)
	pr.add_child(delete_btn)
	var sp3 := Control.new()
	sp3.custom_minimum_size = Vector2(18, 0)
	pr.add_child(sp3)
	pr.add_child(_lbl("Speichern als:", 18))
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Name des Presets"
	name_edit.custom_minimum_size = Vector2(220, 0)
	name_edit.add_theme_font_size_override("font_size", 18)
	pr.add_child(name_edit)
	var save_b := _btn("Speichern")
	save_b.pressed.connect(_on_save)
	pr.add_child(save_b)
	var sp4 := Control.new()
	sp4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.add_child(sp4)
	var reset_b := _btn("Alles auf Standard")
	reset_b.pressed.connect(_on_reset_all)
	pr.add_child(reset_b)
	root.add_child(pr)

	# Parameter (scrollbar)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)

	# Fußzeile
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	status = _lbl("", 17, Color(0.70, 0.78, 0.86))
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(status)
	var ok := _btn("Übernehmen & Neustart", 20)
	ok.pressed.connect(_on_apply)
	foot.add_child(ok)
	var cancel := _btn("Abbrechen", 20)
	cancel.pressed.connect(_close)
	foot.add_child(cancel)
	root.add_child(foot)


# ---------------------------------------------------------------- Seiten und Zeilen
func _switch_page(p: String) -> void:
	page = p
	tab_btns[p].set_pressed_no_signal(true)
	_refresh_presets()
	_populate()


func _populate() -> void:
	for c in content.get_children():
		c.queue_free()
	rows.clear()
	var defs := Cfg.defaults(page)
	var last_group := ""
	var grid: GridContainer = null
	for e in Cfg.table(page):
		if e["g"] != last_group:
			last_group = e["g"]
			var hdr := _lbl(last_group.to_upper(), 20, Color(1.0, 0.78, 0.30))
			var pad := MarginContainer.new()
			pad.add_theme_constant_override("margin_top", 14)
			pad.add_child(hdr)
			content.add_child(pad)
			content.add_child(HSeparator.new())
			grid = GridContainer.new()
			grid.columns = 5
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 6)
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			content.add_child(grid)
		var k: String = e["k"]
		var name_l := _lbl(e["t"], 18)
		name_l.custom_minimum_size = Vector2(250, 0)
		grid.add_child(name_l)
		var row := {}
		if e.get("bool", false):
			var cb := CheckButton.new()
			cb.button_pressed = float(edits[page][k]) >= 0.5
			cb.focus_mode = Control.FOCUS_NONE
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.toggled.connect(_on_check.bind(k))
			grid.add_child(cb)
			row["check"] = cb
			var vl := _lbl("", 17, Color(0.80, 0.88, 0.80))
			vl.custom_minimum_size = Vector2(110, 0)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(vl)
			row["value"] = vl
		else:
			var sl := HSlider.new()
			sl.min_value = e["min"]
			sl.max_value = e["max"]
			sl.step = e["step"]
			sl.value = float(edits[page][k])
			sl.custom_minimum_size = Vector2(340, 26)
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sl.focus_mode = Control.FOCUS_NONE
			sl.scrollable = false   # Mausrad / Touchpad-Wischen scrollt nur die Liste, verstellt keine Regler
			sl.value_changed.connect(_on_slider.bind(k))
			grid.add_child(sl)
			row["slider"] = sl
			var vl2 := _lbl("", 17, Color(0.80, 0.88, 0.80))
			vl2.custom_minimum_size = Vector2(110, 0)
			vl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(vl2)
			row["value"] = vl2
		var rb := _btn("↺", 17)
		rb.tooltip_text = "auf Standard (%s)" % _fmt(e, float(defs[k]))
		rb.pressed.connect(_on_reset_one.bind(k))
		grid.add_child(rb)
		var hint := _lbl(e.get("h", ""), 15, Color(0.58, 0.62, 0.68))
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(hint)
		rows[k] = row
		_update_value_label(e, k)
	_update_status()


func _entry(k: String) -> Dictionary:
	for e in Cfg.table(page):
		if e["k"] == k:
			return e
	return {}


func _fmt(e: Dictionary, v: float) -> String:
	if e.get("bool", false):
		return "an" if v >= 0.5 else "aus"
	if e["k"] == "msaa":
		return "aus" if v < 1.0 else "%d×" % int(round(v))
	var step: float = e.get("step", 1.0)
	var dec := 0
	if step < 1.0:
		dec = clampi(ceili(-log(step) / log(10.0) - 0.0001), 1, 4)
	return String.num(v, dec).replace(".", ",") + str(e.get("u", ""))


func _update_value_label(e: Dictionary, k: String) -> void:
	var row: Dictionary = rows[k]
	var l: Label = row["value"]
	l.text = _fmt(e, float(edits[page][k]))


func _on_slider(v: float, k: String) -> void:
	edits[page][k] = v
	_update_value_label(_entry(k), k)
	_update_status()


func _on_check(on: bool, k: String) -> void:
	edits[page][k] = 1.0 if on else 0.0
	_update_value_label(_entry(k), k)
	_update_status()


func _on_reset_one(k: String) -> void:
	var d: float = float(Cfg.defaults(page)[k])
	edits[page][k] = d
	var row: Dictionary = rows[k]
	if row.has("slider"):
		var sl: HSlider = row["slider"]
		sl.set_value_no_signal(d)
	if row.has("check"):
		var cb: CheckButton = row["check"]
		cb.set_pressed_no_signal(d >= 0.5)
	_update_value_label(_entry(k), k)
	_update_status()


# ---------------------------------------------------------------- Presets
func _refresh_presets() -> void:
	preset_opt.clear()
	var list := Cfg.preset_names(page)
	for n in list:
		preset_opt.add_item(n)
	var sel := list.find(names[page])
	preset_opt.select(maxi(sel, 0))
	delete_btn.disabled = Cfg.is_builtin(page, preset_opt.get_item_text(maxi(sel, 0)))
	if not preset_opt.item_selected.is_connected(_on_preset_selected):
		preset_opt.item_selected.connect(_on_preset_selected)


func _on_preset_selected(idx: int) -> void:
	delete_btn.disabled = Cfg.is_builtin(page, preset_opt.get_item_text(idx))


func _selected_name() -> String:
	return preset_opt.get_item_text(preset_opt.selected)


func _on_load() -> void:
	var n := _selected_name()
	edits[page] = Cfg.preset_values(page, n)
	names[page] = n
	_populate()
	_say("Preset »%s« geladen." % n)


func _on_save() -> void:
	var n := name_edit.text.strip_edges()
	if n == "":
		_say("Bitte erst einen Namen eingeben.")
		return
	if Cfg.is_builtin(page, n):
		_say("»%s« ist ein eingebautes Preset und kann nicht überschrieben werden." % n)
		return
	Cfg.save_preset(page, n, edits[page])
	names[page] = n
	name_edit.text = ""
	_refresh_presets()
	_update_status()
	_say("Preset »%s« gespeichert." % n)


func _on_delete() -> void:
	var n := _selected_name()
	if Cfg.is_builtin(page, n):
		return
	Cfg.delete_preset(page, n)
	if names[page] == n:
		names[page] = Cfg.GAME_DEFAULT_NAME if page == "game" else "Niedrig"
	_refresh_presets()
	_say("Preset »%s« gelöscht." % n)


func _on_reset_all() -> void:
	edits[page] = Cfg.defaults(page)
	names[page] = Cfg.GAME_DEFAULT_NAME if page == "game" else "Niedrig"
	_refresh_presets()
	_populate()
	_say("Alle Werte dieser Seite auf Standard gesetzt.")


func _modified(p: String) -> bool:
	var ref := Cfg.preset_values(p, names[p])
	for k in ref:
		if absf(float(ref[k]) - float(edits[p].get(k, ref[k]))) > 0.00001:
			return true
	return false


func _say(text: String) -> void:
	status.text = text


func _update_status() -> void:
	var parts: Array = []
	for p in PAGES:
		var t: String = "%s: %s" % [PAGES[p], names[p]]
		if _modified(p):
			t += " (geändert)"
		parts.append(t)
	status.text = "   |   ".join(parts) + "      Änderungen gelten nach »Übernehmen & Neustart«."


# ---------------------------------------------------------------- Abschluss
func _on_apply() -> void:
	for p in PAGES:
		Cfg.apply_page(p, edits[p], names[p])
	apply_requested.emit()


func _close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and (ke.keycode == KEY_ESCAPE or ke.keycode == KEY_C) and not name_edit.has_focus():
		get_viewport().set_input_as_handled()
		_close()
