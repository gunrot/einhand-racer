extends Control
## Arcade-Anzeige für Spielende und Pause: Titel fällt buchstabenweise ein, Punkte zählen hoch,
## Statistik mit Punktlinien, darunter Knöpfe (NOCHMAL / MENÜ bzw. WEITER / NEUSTART / MENÜ).
## Bedienung: ← → ↑ ↓ wählen, Enter oder Leertaste bestätigt, Tab = Menü, Esc = Pause zu / Menü, Maus und Touch.
## main.gd ruft open_result() oder open_pause() auf und hört auf das Signal chosen(id).

const UI := preload("res://ui/style.gd")
var _touch_id := -1
var _touch_button := -1
var _touch_last := Vector2.ZERO
var _stats_scroll := 0.0
var _stats_max := 0.0
var _stats_area := Rect2()
signal chosen(id: String)

var title := "GAME OVER"
var subtitle := ""
var title_a := Color(1.0, 0.86, 0.25)
var title_b := Color(1.0, 0.30, 0.15)
var score := 0
var show_score := true
var record := false
var extra := ""                 # Zusatzzeile, z. B. NEUE BESTZEIT!
var rank := ""
var stars := -1                 # -1 = keine Sterne anzeigen
var rows: Array = []            # je Eintrag: [Beschriftung, Wert]
var buttons: Array = []         # je Eintrag: {id, label, hint}
var sel := 0
var pause_mode := false
var _t := 0.0
var _shown := 0.0
var _rects: Array[Rect2] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open_result(p_title: String, p_sub: String, p_score: int, p_record: bool, p_rank: String, p_rows: Array, p_stars: int, p_extra: String, good: bool) -> void:
	pause_mode = false
	title = p_title
	subtitle = p_sub
	score = p_score
	show_score = true
	record = p_record
	rank = p_rank
	rows = p_rows
	stars = p_stars
	extra = p_extra
	title_a = Color(0.55, 1.0, 0.55) if good else Color(1.0, 0.86, 0.25)
	title_b = Color(0.95, 1.0, 0.6) if good else Color(1.0, 0.28, 0.12)
	buttons = [
		{"id": "again", "label": "NOCHMAL", "hint": "Leertaste"},
		{"id": "menu", "label": "MENÜ", "hint": "Tab"},
	]
	sel = 0
	_t = 0.0
	_shown = 0.0
	_to_front()
	visible = true
	queue_redraw()


func _to_front() -> void:
	_touch_id = -1
	_touch_button = -1
	_stats_scroll = 0.0
	var p := get_parent()
	if p != null:
		p.move_child(self, -1)   # über allen anderen Anzeigen zeichnen und zuerst Eingaben bekommen


func open_pause() -> void:
	pause_mode = true
	title = "PAUSE"
	subtitle = ""
	show_score = false
	record = false
	rank = ""
	rows = []
	stars = -1
	extra = ""
	title_a = Color(0.65, 0.88, 1.0)
	title_b = Color(0.35, 0.55, 1.0)
	buttons = [
		{"id": "resume", "label": "WEITER", "hint": "Esc"},
		{"id": "settings", "label": "EINSTELLUNGEN", "hint": ""},
		{"id": "again", "label": "NEUSTART", "hint": ""},
		{"id": "menu", "label": "RENNEN ABBRECHEN · MENÜ", "hint": "Tab"},
	]
	sel = 0
	_t = 0.0
	_to_front()
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_shown = move_toward(_shown, float(score), maxf(20.0, float(score)) * 0.9 * delta)
	queue_redraw()


func _choose(id: String) -> void:
	if not pause_mode and _t < 0.7:
		return   # kurz sperren, damit wildes Tastendrücken beim Absturz nicht gleich neu startet
	chosen.emit(id)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var ke := event as InputEventKey
	if ke != null and ke.pressed and ke.keycode == KEY_F11:
		return   # Vollbild-Taste darf durch
	if ke != null and ke.pressed and not ke.echo:
		var n := buttons.size()
		var vp := get_viewport()
		vp.set_input_as_handled()
		match ke.keycode:
			KEY_LEFT, KEY_A, KEY_UP, KEY_W:
				sel = posmod(sel - 1, n)
			KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S:
				sel = posmod(sel + 1, n)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_choose(str(buttons[sel]["id"]))
			KEY_TAB:
				_choose("menu")
			KEY_ESCAPE:
				_choose("resume" if pause_mode else "menu")
		return
	if event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.canceled and _touch_id < 0:
			_touch_id = event.index
			_touch_button = _button_at(event.position)
			_touch_last = event.position
		elif event.index == _touch_id and (not event.pressed or event.canceled):
			var index := _button_at(event.position)
			var activate: bool = not event.canceled and index >= 0 and index == _touch_button
			_touch_id = -1
			_touch_button = -1
			if activate: _choose(str(buttons[index]["id"]))
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if event.index == _touch_id:
			if _stats_area.has_point(_touch_last):
				_stats_scroll = clampf(_stats_scroll - (event.position.y - _touch_last.y), 0, _stats_max)
			if _button_at(event.position) != _touch_button:
				_touch_button = -1
			_touch_last = event.position
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_stats_scroll = clampf(_stats_scroll + (32.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -32.0) * UI.scale_for_control(self), 0, _stats_max)
		get_viewport().set_input_as_handled()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		var hi := _button_at(mm.position)
		if hi >= 0:
			sel = hi
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var bi := _button_at(mb.position)
		get_viewport().set_input_as_handled()
		if bi >= 0:
			sel = bi
			_choose(str(buttons[bi]["id"]))


func _button_at(p: Vector2) -> int:
	for i in _rects.size():
		if _rects[i].has_point(p):
			return i
	return -1


func layout_buttons(view: Vector2, k: float) -> Rect2:
	var width := minf(720 * k, view.x - 24 * k)
	var h := (352.0 if view.y / k < 440 else 384.0) * k if pause_mode else minf(536 * k, view.y - 24 * k)
	var card := Rect2((view.x - width) * 0.5, maxf(12 * k, (view.y - h) * 0.5), width, h)
	var pad := 16 * k if view.x / k < 700 else 24 * k
	var bh := 48 * k if view.y / k < 440 else 56 * k
	_rects.clear()
	for i in buttons.size():
		if pause_mode:
			_rects.append(Rect2(card.position + Vector2(pad, 96 * k + float(i) * (bh + 8 * k)), Vector2(width - 2 * pad, bh)))
		else:
			var bw := (width - 2 * pad - 8 * k) / 2.0
			_rects.append(Rect2(card.position.x + pad + i * (bw + 8 * k), card.end.y - pad - bh, bw, bh))
	return card


func _draw() -> void:
	var k := UI.scale_for_control(self)
	var card := layout_buttons(size, k)
	var pad := 16 * k if size.x / k < 700 else 24 * k
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.025, 0.035, 0.78))
	UI.panel(self, card)
	var title_color := UI.TEXT if pause_mode else (UI.TEAL if title == "ZIEL!" else UI.ACCENT)
	UI.text(self, title, card.position + Vector2(pad, 46 * k), int(32 * k), title_color, card.size.x - 2 * pad, HORIZONTAL_ALIGNMENT_LEFT, true)
	UI.text(self, "Dein Lauf wartet auf dich." if pause_mode else subtitle, card.position + Vector2(pad, 73 * k), int(15 * k), UI.MUTED, card.size.x - 2 * pad)
	if not pause_mode:
		UI.text(self, "NEUER REKORD" if record else "PUNKTE", card.position + Vector2(pad, 106 * k), int(12 * k), UI.ACCENT if record else UI.MUTED)
		UI.text(self, str(roundi(_shown)), card.position + Vector2(pad, 156 * k), int(48 * k), UI.TEXT, card.size.x - 2 * pad, HORIZONTAL_ALIGNMENT_LEFT, true)
		var line_y := card.position.y + 184 * k
		if stars >= 0:
			for i in 3:
				UI.draw_icon(self, "star", Rect2(card.position.x + pad + i * 30 * k, line_y - 18 * k, 24 * k, 24 * k), UI.ACCENT if i < stars else UI.EDGE)
			line_y += 32 * k
		if extra != "" or rank != "":
			UI.text(self, extra if extra != "" else rank, Vector2(card.position.x + pad, line_y), int(15 * k), UI.TEAL, card.size.x - 2 * pad)
			line_y += 28 * k
		_stats_area = Rect2(card.position.x + pad, line_y, card.size.x - 2 * pad, maxf(24 * k, _rects[0].position.y - 16 * k - line_y))
		_stats_max = maxf(0.0, float(rows.size()) * 30 * k - _stats_area.size.y)
		_stats_scroll = clampf(_stats_scroll, 0, _stats_max)
		for i in rows.size():
			var row_y := line_y + float(i) * 30 * k - _stats_scroll
			if row_y < _stats_area.position.y or row_y + 26 * k > _stats_area.end.y:
				continue
			UI.text(self, str(rows[i][0]), Vector2(_stats_area.position.x, row_y + 19 * k), int(14 * k), UI.MUTED, _stats_area.size.x * 0.64)
			UI.text(self, str(rows[i][1]), Vector2(_stats_area.position.x, row_y + 19 * k), int(15 * k), UI.TEXT, _stats_area.size.x, HORIZONTAL_ALIGNMENT_RIGHT, true)
			if i < rows.size() - 1:
				draw_line(Vector2(_stats_area.position.x, row_y + 27 * k), Vector2(_stats_area.end.x, row_y + 27 * k), UI.EDGE, 1)
		if _stats_max > 0:
			UI.text(self, "Wischen für weitere Werte", Vector2(card.position.x + pad, _rects[0].position.y - 5 * k), int(10 * k), UI.MUTED)
	for i in buttons.size():
		var r := _rects[i]
		UI.panel(self, r, i == sel, Color(0.07, 0.21, 0.21) if i == sel else Color(0.07, 0.10, 0.13))
		var id: String = buttons[i]["id"]
		var symbol: String = {"resume": "play", "again": "reset", "menu": "home", "settings": "settings"}.get(id, "play")
		UI.draw_icon(self, symbol, Rect2(r.position + Vector2(12, (r.size.y / k - 22) * 0.5) * k, Vector2(22, 22) * k), UI.TEAL if i == sel else UI.MUTED)
		var label := "ZUR STRECKENWAHL" if pause_mode and id == "menu" else str(buttons[i]["label"])
		UI.text(self, label, r.position + Vector2(46 * k, r.size.y * 0.5 + 6 * k), int(17 * k), UI.TEXT, r.size.x - 58 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
