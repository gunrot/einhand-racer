extends Control
## Arcade-Anzeige für Spielende und Pause: Titel fällt buchstabenweise ein, Punkte zählen hoch,
## Statistik mit Punktlinien, darunter Knöpfe (NOCHMAL / MENÜ bzw. WEITER / NEUSTART / MENÜ).
## Bedienung: ← → ↑ ↓ wählen, Enter oder Leertaste bestätigt, Tab = Menü, Esc = Pause zu / Menü, Maus und Touch.
## main.gd ruft open_result() oder open_pause() auf und hört auf das Signal chosen(id).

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


func _txt(text: String, pos: Vector2, fsize: int, col: Color, outline: int = 8, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, pos, text, align, width, fsize, outline, Color(0.05, 0.02, 0.10, 0.95))
	draw_string(f, pos, text, align, width, fsize, col)


func _draw() -> void:
	var vs := size
	var k := clampf(vs.y / 720.0, 0.75, 2.2)
	var f := ThemeDB.fallback_font
	var fade := clampf(_t / 0.35, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.01, 0.06, (0.86 if pause_mode else 0.66) * fade))
	# Bildschirmrand dunkler und feine Rasterlinien wie bei einem Spielautomaten
	for e in 6:
		var a := 0.07 * float(6 - e)
		draw_rect(Rect2(0, float(e) * 14.0 * k, vs.x, 14.0 * k), Color(0, 0, 0, a * fade))
		draw_rect(Rect2(0, vs.y - float(e + 1) * 14.0 * k, vs.x, 14.0 * k), Color(0, 0, 0, a * fade))
	var ly := 0.0
	while ly < vs.y:
		draw_rect(Rect2(0, ly, vs.x, 1.0), Color(0, 0, 0, 0.16 * fade))
		ly += 4.0

	# Titel: Buchstaben fallen nacheinander ein, Farbe blinkt zwischen zwei Tönen
	var tsize := int(120.0 * k)
	var tw := 0.0
	for i in title.length():
		tw += f.get_string_size(title.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x
	if tw > vs.x * 0.92:
		tsize = int(float(tsize) * vs.x * 0.92 / tw)
		tw = vs.x * 0.92
	var tx := (vs.x - tw) * 0.5
	var ty := (170.0 if show_score else 220.0) * k
	var blink := 0.5 + 0.5 * sin(_t * 9.0)
	var tcol := title_a.lerp(title_b, blink)
	for i in title.length():
		var ch := title.substr(i, 1)
		var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x
		var u := clampf((_t - float(i) * 0.06) / 0.32, 0.0, 1.0)
		var drop := (1.0 - u) * (1.0 - u) * 320.0 * k
		var bounce := 0.0
		if u >= 1.0:
			var since := _t - float(i) * 0.06 - 0.32
			bounce = -absf(sin(since * 12.0)) * 16.0 * k * exp(-since * 5.0)
		var p := Vector2(tx, ty - drop + bounce)
		draw_string(f, p + Vector2(0, 9.0 * k), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, Color(0.5, 0.05, 0.05, u))
		draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, int(16.0 * k), Color(0.12, 0.03, 0.08, u))
		draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, Color(tcol.r, tcol.g, tcol.b, u))
		tx += cw
	var y := ty + 44.0 * k
	if subtitle != "":
		_txt(subtitle, Vector2(0, y), int(30.0 * k), Color(0.65, 0.88, 1.0), int(8.0 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		y += 20.0 * k
	var appear := clampf((_t - 0.5) / 0.4, 0.0, 1.0)

	if show_score:
		y += 34.0 * k
		_txt("SCORE", Vector2(0, y), int(26.0 * k), Color(0.5, 0.9, 1.0, appear), int(7.0 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		y += 76.0 * k
		var sc_txt := "%06d" % int(_shown)
		var sc_col := Color(1.0, 0.92, 0.3, appear)
		if record and int(_shown) >= score and fmod(_t, 0.5) < 0.28:
			sc_col = Color(1.0, 1.0, 1.0, appear)
		_txt(sc_txt, Vector2(0, y), int(84.0 * k), sc_col, int(14.0 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		y += 38.0 * k
		if record and int(_shown) >= score:
			var rc := Color(1.0, 0.35, 0.85) if fmod(_t, 0.6) < 0.3 else Color(1.0, 0.92, 0.3)
			_txt("★  NEUER REKORD  ★", Vector2(0, y), int(34.0 * k), rc, int(9.0 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			y += 38.0 * k
		if extra != "" and int(_shown) >= score:
			var xc := Color(1.0, 0.35, 0.85) if fmod(_t, 0.6) < 0.3 else Color(0.55, 1.0, 0.7)
			_txt(extra, Vector2(0, y), int(30.0 * k), xc, int(8.0 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			y += 36.0 * k
		if stars >= 0:
			var sx := vs.x * 0.5 - 60.0 * k
			for si in 3:
				_star(Vector2(sx + 60.0 * k * float(si), y - 6.0 * k), 22.0 * k, Color(1.0, 0.85, 0.2) if si < stars else Color(0.3, 0.26, 0.4))
			y += 40.0 * k
		if rank != "":
			_txt("RANG:  %s" % rank.to_upper(), Vector2(0, y), int(28.0 * k), Color(0.85, 0.9, 1.0, appear), int(7.0 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			y += 22.0 * k
	y += 10.0 * k

	# Statistik: Beschriftung ........ Wert
	if not rows.is_empty():
		var rw := minf(560.0 * k, vs.x - 60.0)
		var rx := vs.x * 0.5 - rw * 0.5
		for i in rows.size():
			y += 34.0 * k
			var lab := str(rows[i][0])
			var val := str(rows[i][1])
			var rcol := Color(0.8, 0.88, 1.0, appear)
			var lw := f.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, int(24.0 * k)).x
			var vw := f.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, int(24.0 * k)).x
			_txt(lab, Vector2(rx, y), int(24.0 * k), rcol, int(6.0 * k))
			_txt(val, Vector2(rx + rw - vw, y), int(24.0 * k), Color(1.0, 0.92, 0.5, appear), int(6.0 * k))
			if rx + lw + 16.0 * k < rx + rw - vw - 16.0 * k:
				draw_dashed_line(Vector2(rx + lw + 14.0 * k, y - 6.0 * k), Vector2(rx + rw - vw - 14.0 * k, y - 6.0 * k), Color(0.5, 0.55, 0.8, 0.7 * appear), 2.0 * k, 5.0 * k)
		y += 14.0 * k

	# Knöpfe
	_rects.clear()
	var n := buttons.size()
	var bh := 64.0 * k
	var by := maxf(y + 30.0 * k, vs.y - 150.0 * k) if not pause_mode else y + 40.0 * k
	if pause_mode:
		by = vs.y * 0.5 - (float(n) * (bh + 14.0 * k)) * 0.5 + 40.0 * k
		var bwp := minf(620.0 * k, vs.x - 60.0)
		for i in n:
			_rects.append(Rect2(vs.x * 0.5 - bwp * 0.5, by + (bh + 14.0 * k) * float(i), bwp, bh))
	else:
		var bw := minf(300.0 * k, (vs.x - 80.0) * 0.5)
		var total := bw * float(n) + 24.0 * k * float(n - 1)
		for i in n:
			_rects.append(Rect2(vs.x * 0.5 - total * 0.5 + (bw + 24.0 * k) * float(i), by, bw, bh))
	for i in n:
		var r := _rects[i]
		var on := i == sel
		var pulse := 0.5 + 0.5 * sin(_t * 8.0)
		draw_rect(Rect2(r.position - Vector2(4, 4) * k, r.size + Vector2(8, 8) * k),
			Color(1.0, 0.85, 0.3, 0.7 + 0.3 * pulse) if on else Color(0.05, 0.03, 0.10, 0.9))
		draw_rect(r, Color(0.20, 0.14, 0.38, 0.97) if on else Color(0.09, 0.07, 0.18, 0.94))
		var bl := str(buttons[i]["label"])
		var fs := int(32.0 * k)
		if f.get_string_size(bl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 30.0 * k:
			fs = int(float(fs) * (r.size.x - 30.0 * k) / f.get_string_size(bl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		_txt(bl, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + float(fs) * 0.35), fs, Color.WHITE if on else Color(0.8, 0.82, 0.95), int(8.0 * k), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if on:
			_txt("►", Vector2(r.position.x + 12.0 * k, r.position.y + r.size.y * 0.5 + 10.0 * k), int(26.0 * k), Color(1.0, 0.85, 0.3), int(5.0 * k))
		var hint := str(buttons[i]["hint"])
		if hint != "":
			_txt(hint, Vector2(r.position.x, r.position.y + r.size.y + 22.0 * k), int(18.0 * k), Color(0.6, 0.7, 0.95, 0.9), int(5.0 * k), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.1, 0.05, 0.15), 2.0)
