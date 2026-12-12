extends CanvasLayer
## Einstellungsfenster (Taste C). Das Spiel pausiert, solange es offen ist.
## Zwei Seiten mit je eigenen Presets: "Spiel" (Fahren, Strecke, Sprünge, Gegner, Ton) und "Qualität".
## »Übernehmen & Neustart« speichert alles und startet die Runde neu, Esc/Abbrechen verwirft die Änderungen.

const UI := preload("res://ui/style.gd")
const Cfg := preload("res://cfg.gd")

signal apply_requested
signal closed

const PAGES := {"game": "Spiel", "quality": "Qualität"}

var _surface: Control
var _k := 1.0
var _compact := false
var _resize_queued := false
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
	Cfg._ensure()
	for p in PAGES:
		edits[p] = Cfg.values[p].duplicate()
		names[p] = Cfg.active[p]
	_build()
	_switch_page("game")


# ---------------------------------------------------------------- Aufbau
func _lbl(text: String, font_size: int = 18, color: Color = UI.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UI.font())
	label.add_theme_font_size_override("font_size", int(font_size * _k))
	label.add_theme_color_override("font_color", color)
	return label


func _btn(text: String, font_size: int = 18, symbol := "check") -> Button:
	var button := UI.button(text, symbol, _k)
	button.add_theme_font_size_override("font_size", int(font_size * _k))
	return button


func _build() -> void:
	_surface = Control.new()
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_k = UI.scale_for_control(_surface)
	_compact = _surface.size.x / _k < 900
	_surface.theme = UI.theme(_k)
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.025, 0.035, 0.90)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int((12 if _compact else 24) * _k))
	_surface.add_child(margin)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, false, 12 * _k))
	margin.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", int(10 * _k))
	panel.add_child(root)
	var head := HBoxContainer.new()
	var title := _lbl("Einstellungen", 23, UI.TEXT)
	title.add_theme_font_override("font", UI.font(true))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := _btn("", 18, "close")
	close.tooltip_text = "Schließen und Änderungen verwerfen"
	close.pressed.connect(_close)
	head.add_child(close)
	root.add_child(head)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", int(8 * _k))
	var group := ButtonGroup.new()
	tab_btns.clear()
	for p in PAGES:
		var tab := _btn(PAGES[p], 18, "route" if p == "game" else "sun")
		tab.toggle_mode = true
		tab.button_group = group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_switch_page.bind(p))
		tabs.add_child(tab)
		tab_btns[p] = tab
	root.add_child(tabs)
	var presets_box := VBoxContainer.new()
	presets_box.visible = not _compact
	var preset_toggle := _btn("Presets verwalten", 16, "star")
	preset_toggle.toggle_mode = true
	preset_toggle.button_pressed = not _compact
	preset_toggle.toggled.connect(func(on): presets_box.visible = on)
	root.add_child(preset_toggle)
	root.add_child(presets_box)
	var preset_flow := HFlowContainer.new()
	preset_flow.add_theme_constant_override("h_separation", int(8 * _k))
	preset_flow.add_theme_constant_override("v_separation", int(8 * _k))
	presets_box.add_child(preset_flow)
	preset_opt = OptionButton.new()
	preset_opt.custom_minimum_size = Vector2(160 if _compact else 200, 48) * _k
	preset_opt.tooltip_text = "Preset auswählen"
	preset_flow.add_child(preset_opt)
	var load_button := _btn("Laden", 16, "check")
	load_button.pressed.connect(_on_load)
	preset_flow.add_child(load_button)
	delete_btn = _btn("Löschen", 16, "close")
	delete_btn.pressed.connect(_on_delete)
	preset_flow.add_child(delete_btn)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Neuer Presetname"
	name_edit.custom_minimum_size = Vector2(160 if _compact else 200, 48) * _k
	preset_flow.add_child(name_edit)
	var save_button := _btn("Speichern", 16, "star")
	save_button.pressed.connect(_on_save)
	preset_flow.add_child(save_button)
	var reset_button := _btn("Standardwerte", 16, "reset")
	reset_button.pressed.connect(_on_reset_all)
	preset_flow.add_child(reset_button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", int(12 * _k))
	scroll.add_child(content)
	var foot: BoxContainer = VBoxContainer.new() if _compact else HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(8 * _k))
	status = _lbl("", 13, UI.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(status)
	var apply := _btn("Übernehmen & Neustart", 17, "play")
	apply.custom_minimum_size.y = 56 * _k
	apply.pressed.connect(_on_apply)
	foot.add_child(apply)
	var cancel := _btn("Abbrechen", 17, "close")
	cancel.pressed.connect(_close)
	foot.add_child(cancel)
	root.add_child(foot)
	_surface.resized.connect(_queue_resize)


func _queue_resize() -> void:
	if not _resize_queued:
		_resize_queued = true
		call_deferred("_rebuild")


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var preset_text := name_edit.text
	var editing := name_edit.has_focus()
	_surface.free()
	_build()
	_switch_page(page)
	name_edit.text = preset_text
	if editing: name_edit.call_deferred("grab_focus")
	_resize_queued = false


# ---------------------------------------------------------------- Seiten und Zeilen
func _switch_page(p: String) -> void:
	page = p
	tab_btns[p].set_pressed_no_signal(true)
	_refresh_presets()
	_populate()


func _populate() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	rows.clear()
	var defs := Cfg.defaults(page)
	var last_group := ""
	for entry in Cfg.table(page):
		if entry["g"] != last_group:
			last_group = entry["g"]
			var heading := _lbl(last_group.to_upper(), 14, UI.ACCENT)
			heading.add_theme_font_override("font", UI.font(true))
			content.add_child(heading)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.09, 0.12), false, 10 * _k))
		content.add_child(card)
		var row_box: BoxContainer = VBoxContainer.new() if _compact else HBoxContainer.new()
		row_box.add_theme_constant_override("separation", int(10 * _k))
		card.add_child(row_box)
		var labels := VBoxContainer.new()
		labels.custom_minimum_size.x = 0 if _compact else 260 * _k
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_label := _lbl(entry["t"], 17)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		labels.add_child(name_label)
		var description := _lbl(entry.get("h", ""), 13, UI.MUTED)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if description.text != "": labels.add_child(description)
		else: description.free()
		row_box.add_child(labels)
		var controls := HBoxContainer.new()
		controls.add_theme_constant_override("separation", int(8 * _k))
		controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_box.add_child(controls)
		var key: String = entry["k"]
		var row := {}
		if entry.get("bool", false):
			var check := CheckButton.new()
			check.custom_minimum_size = Vector2(72, 48) * _k
			check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			check.button_pressed = float(edits[page][key]) >= 0.5
			check.toggled.connect(_on_check.bind(key))
			controls.add_child(check)
			row["check"] = check
		else:
			var slider := HSlider.new()
			slider.min_value = entry["min"]
			slider.max_value = entry["max"]
			slider.step = entry["step"]
			slider.value = float(edits[page][key])
			slider.custom_minimum_size = Vector2(80 if _compact else 180, 48) * _k
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.scrollable = false
			slider.value_changed.connect(_on_slider.bind(key))
			controls.add_child(slider)
			row["slider"] = slider
		var value := _lbl("", 15, UI.TEAL)
		value.custom_minimum_size.x = 68 * _k
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		controls.add_child(value)
		row["value"] = value
		var reset := _btn("", 16, "reset")
		reset.tooltip_text = "Standard: %s" % _fmt(entry, float(defs[key]))
		reset.pressed.connect(_on_reset_one.bind(key))
		controls.add_child(reset)
		rows[key] = row
		_update_value_label(entry, key)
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
