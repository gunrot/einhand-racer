extends Control
## Startmenü: Strecke wählen (Endlos oder eine der vordefinierten Strecken).
## Gezeichnet wird alles im Code. main.gd reicht Tasten und Mausklicks an handle_input() durch;
## das Menü meldet seine Wünsche über Signale.

const UI := preload("res://ui/style.gd")
const Tracks := preload("res://tracks.gd")
const Records := preload("res://records.gd")
const Gfx := preload("res://gfx.gd")
const Difficulty := preload("res://difficulty.gd")
const Career := preload("res://career.gd")

## Umgebung: Landschaft (← →, nur Endlos), Tageszeit (T) und Wetter (G) gelten für jede Strecke.
const BIOMES := [1, 2, 3, 4, 0, 5, 6, 7, 8]
const BIOME_NAMES := {0: "Wald", 1: "Wüste", 2: "Schnee", 3: "Stadt", 4: "Alpen", 5: "Dorf", 6: "Kleinstadt", 7: "Küste", 8: "Herbst"}
const WEATHER := ["trocken", "Regen"]

signal start_requested(index: int)   # Eintrag 0 = Endlos, 1.. = Strecken
signal config_requested
signal mute_requested

var bio := 0    # Index in BIOMES
var tod := 1        # Tageszeit: 0 Morgen, 1 Tag, 2 Abend, 3 Nacht (Gfx.TOD_*)
var raining := false
var items: Array = []   # je Eintrag: {name, sub, biome, length, cps, diff, best_time, stars, track, stage, locked}
var total_stars := 0
var sel := 0
var _t := 0.0
var _rects: Array[Rect2] = []
var _chips := {}
var _body := Rect2()
var _scroll := 0.0
var _scroll_max := 0.0
var _touch_id := -1
var _touch_origin := Vector2.ZERO
var _touch_last := Vector2.ZERO
var _touch_moved := false
var _locked_flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func setup() -> void:
	items.clear()
	items.append({"name": "ENDLOS", "sub": "so weit du kommst  ·  Zufallsstrecke", "biome": -1, "length": 0.0,
		"cps": 0, "diff": 0.5, "best_time": 0.0, "stars": 0, "best_score": 0})
	total_stars = Career.total_stars()
	for entry in Career.order():   # Karriere-Reihenfolge: Stufe 1 (Einsteiger) zuerst
		var stage: int = entry[0]
		var tr: Dictionary = Tracks.LIST[entry[1]]
		var total := 0.0
		for sec in tr["sections"]:
			total += float(sec[0])
		var res := Tracks.load_result(tr["id"])
		items.append({"name": tr["name"], "sub": tr["sub"], "biome": tr["biome"], "length": total,
			"cps": Tracks.checkpoints(tr, total).size() + 1, "diff": 0.5 * (float(tr["d0"]) + float(tr["d1"])),
			"best_time": res["time"], "stars": res["stars"], "best_score": res["score"],
			"track": entry[1], "stage": stage, "locked": not Career.unlocked(stage, total_stars)})
	items[0]["best_score"] = Records.load_best()   # Endlos-Rekord (derselbe Wert wie im Spiel)
	queue_redraw()


func set_env(biome: int, time_of_day: int, rain: bool) -> void:
	bio = maxi(BIOMES.find(biome), 0)
	tod = clampi(time_of_day, 0, 3)
	raining = rain


func env_biome() -> int:
	return int(BIOMES[bio])


func env_tod() -> int:
	return tod


func env_night() -> bool:
	return tod == 3


func env_rain() -> bool:
	return raining


## Klick auf die Umgebungszeile des Endlos-Eintrags: 1 = Landschaft wechseln, 2 = Tageszeit wechseln, 3 = Wetter wechseln, 0 = nichts.
## Skalierung der Darstellung: bei vielen Strecken etwas kleiner, damit die Hilfszeilen unten noch ins Bild passen.
func _scale(height: float) -> float:
	return clampf(height / maxf(720.0, 216.0 + 94.0 * float(items.size())), 0.75, 2.2)


func env_zone(p: Vector2) -> int:
	if _rects.is_empty():
		return 0
	var r: Rect2 = _rects[0]
	var k := _scale(size.y)
	if p.y < r.position.y + 44.0 * k or p.y > r.position.y + 74.0 * k:
		return 0
	if p.x < r.position.x + r.size.x * 0.28:
		return 1
	if p.x < r.position.x + r.size.x * 0.50:
		return 2
	if p.x < r.position.x + r.size.x * 0.72:
		return 3
	return 0


func entry_at(p: Vector2) -> int:
	for i in _rects.size():
		if _rects[i].has_point(p):
			return i
	return -1


## Keyboard selection is preserved; touch cards select, the large Start button confirms.
func cancel_gesture() -> void:
	_touch_id = -1
	_touch_moved = false


func handle_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var n := items.size()
		if n == 0:
			return
		match event.keycode:
			KEY_UP, KEY_W: sel = posmod(sel - 1, n)
			KEY_DOWN, KEY_S: sel = posmod(sel + 1, n)
			KEY_LEFT, KEY_A:
				if sel == 0: bio = posmod(bio - 1, BIOMES.size())
			KEY_RIGHT, KEY_D:
				if sel == 0: bio = posmod(bio + 1, BIOMES.size())
			KEY_T: tod = (tod + 1) % Gfx.TOD_NAMES.size()
			KEY_G: raining = not raining
			KEY_L:
				Difficulty.set_level(Difficulty.level + 1)
				setup()   # Sterne, Bestzeiten und Freischaltung gelten je Stufe
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _request_start()
			KEY_C:
				cancel_gesture()
				config_requested.emit()
			KEY_M: mute_requested.emit()
			KEY_R:
				if sel > 0:
					Tracks.reset_result(Tracks.LIST[int(items[sel]["track"])]["id"])
					setup()
		_ensure_visible()
		queue_redraw()
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and _touch_id < 0:
			_touch_id = event.index
			_touch_origin = event.position
			_touch_last = event.position
			_touch_moved = false
		elif event.index == _touch_id and (not event.pressed or event.canceled):
			var activate: bool = not _touch_moved and not event.canceled and event.position.distance_to(_touch_origin) <= 8.0 * UI.scale_for_control(self)
			cancel_gesture()
			if activate: _activate_at(event.position)
		return
	if event is InputEventScreenDrag:
		if event.index == _touch_id:
			_touch_moved = _touch_moved or event.position.distance_to(_touch_origin) > 8.0 * UI.scale_for_control(self)
			if _touch_moved and _body.has_point(_touch_origin):
				_scroll = clampf(_scroll - (event.position.y - _touch_last.y), 0.0, _scroll_max)
				queue_redraw()
			_touch_last = event.position
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_activate_at(event.position)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			_scroll = clampf(_scroll + (48.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -48.0) * UI.scale_for_control(self), 0, _scroll_max)
			queue_redraw()


func _activate_at(point: Vector2) -> void:
	for key in _chips:
		if (_chips[key] as Rect2).has_point(point):
			match key:
				"biome":
					if sel == 0: bio = posmod(bio + 1, BIOMES.size())
				"tod": tod = (tod + 1) % Gfx.TOD_NAMES.size()
				"weather": raining = not raining
				"diff":
					Difficulty.set_level(Difficulty.level + 1)
					setup()
				"config": config_requested.emit()
				"mute": mute_requested.emit()
				"start": _request_start()
			queue_redraw()
			return
	if _body.has_point(point):
		var index := entry_at(point)
		if index >= 0:
			sel = index
			queue_redraw()


## Start der gewählten Fahrt; gesperrte Strecken (Karriere-Stufe noch zu) starten nicht.
func _request_start() -> void:
	if sel > 0 and sel < items.size() and bool(items[sel].get("locked", false)):
		_locked_flash = 1.2
		queue_redraw()
		return
	start_requested.emit(sel)


## Menü-Eintrag einer Strecke (Index in Tracks.LIST; -1 = Endlos → Eintrag 0).
func entry_of_track(track: int) -> int:
	for i in range(1, items.size()):
		if int(items[i]["track"]) == track:
			return i
	return 0


## Index in Tracks.LIST für einen Menü-Eintrag (-1 = Endlos).
func track_of(entry: int) -> int:
	if entry <= 0 or entry >= items.size():
		return -1
	return int(items[entry]["track"])


func _process(delta: float) -> void:
	if _locked_flash > 0.0:
		_locked_flash = maxf(_locked_flash - delta, 0.0)
		queue_redraw()


func _ensure_visible() -> void:
	if sel < _rects.size() and _body.has_area():
		var r := _rects[sel]
		if r.position.y < _body.position.y: _scroll -= _body.position.y - r.position.y
		if r.end.y > _body.end.y: _scroll += r.end.y - _body.end.y
		_scroll = clampf(_scroll, 0, _scroll_max)


func layout_cards(view: Vector2, k: float) -> void:
	var compact := view.x / k < 700.0
	var short := view.y / k < 650.0
	var m := (12.0 if short else 20.0) * k
	var header := (44.0 if short else 64.0) * k
	var gap := 6.0 * k if short else 10.0 * k
	var chip_y := m + header + 8 * k
	var chip_w := (view.x - 2 * m - 18 * k) / 4.0
	_chips = {"config": Rect2(view.x - m - 104 * k, m, 48 * k, 48 * k), "mute": Rect2(view.x - m - 48 * k, m, 48 * k, 48 * k)}
	for i in 4:
		_chips[["biome", "tod", "weather", "diff"][i]] = Rect2(m + i * (chip_w + 6 * k), chip_y, chip_w, 48 * k)
	_chips["start"] = Rect2(m, view.y - m - 56 * k, view.x - 2 * m, 56 * k)
	_body = Rect2(m, chip_y + 60 * k, view.x - 2 * m, maxf(56 * k, view.y - m - 64 * k - (chip_y + 60 * k)))
	var columns := 1 if compact else 2
	var row_count := ceili(float(items.size()) / columns)
	var height := clampf((_body.size.y - maxf(row_count - 1, 0) * gap) / maxf(row_count, 1), 56 * k, 104 * k)
	var width := (_body.size.x - (columns - 1) * gap) / columns
	_scroll_max = maxf(0.0, row_count * (height + gap) - gap - _body.size.y)
	_scroll = clampf(_scroll, 0, _scroll_max)
	_rects.clear()
	for i in items.size():
		_rects.append(Rect2(_body.position + Vector2((i % columns) * (width + gap), (i / columns) * (height + gap) - _scroll), Vector2(width, height)))


func _draw() -> void:
	var k := UI.scale_for_control(self)
	layout_cards(size, k)
	var compact := size.x / k < 700.0
	var m := _body.position.x
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.04, 0.06, 0.90))
	UI.text(self, "EINHAND RACER", Vector2(m, m + 29 * k), int(24 * k if compact else 36 * k), UI.TEXT, size.x - 2 * m - 116 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
	if size.y / k >= 650:
		var nxt := Career.open_stage(total_stars) + 1
		var hint := "STERNE %d" % total_stars
		if nxt < Career.STAGES.size():
			hint += "  ·  STUFE %d AB %d STERNEN" % [nxt + 1, int(Career.STAGES[nxt]["need"])]
		UI.text(self, hint, Vector2(m, m + 54 * k), int(12 * k), UI.ACCENT if _locked_flash > 0.0 else UI.MUTED)
	for key in ["config", "mute"]:
		var r: Rect2 = _chips[key]
		UI.panel(self, r)
		UI.draw_icon(self, "settings" if key == "config" else "sound", Rect2(r.position + Vector2(12, 12) * k, Vector2(24, 24) * k))
	var selected_biome := env_biome() if sel == 0 else int(items[sel]["biome"])
	var texts := [BIOME_NAMES[selected_biome], Gfx.TOD_NAMES[tod], "Regen" if raining else "Trocken", Difficulty.label().capitalize()]
	var symbols := ["route", "moon" if tod == Gfx.TOD_NIGHT else "sun", "rain" if raining else "sun", "flag"]
	for i in 4:
		var r: Rect2 = _chips[["biome", "tod", "weather", "diff"][i]]
		UI.panel(self, r)
		UI.draw_icon(self, symbols[i], Rect2(r.position + Vector2(9, 14) * k, Vector2(20, 20) * k), UI.MUTED if i == 0 and sel > 0 else UI.ACCENT)
		UI.text(self, texts[i], r.position + Vector2(35, 30) * k, int(14 * k), UI.TEXT, r.size.x - 43 * k)
	for i in items.size():
		var r := _rects[i]
		if not _body.encloses(r):
			continue
		var item: Dictionary = items[i]
		var locked: bool = bool(item.get("locked", false))
		UI.panel(self, r, i == sel, Color(0.07, 0.15, 0.17, 0.98) if i == sel else UI.PANEL)
		UI.draw_icon(self, "route" if i == 0 else "flag", Rect2(r.position + Vector2(12, 14) * k, Vector2(24, 24) * k), UI.TEAL if i == sel and not locked else UI.MUTED)
		UI.text(self, str(item["name"]), r.position + Vector2(48, 27) * k, int(17 * k if compact else 21 * k), UI.MUTED if locked else UI.TEXT, r.size.x - 62 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
		var description := "Freie Fahrt · Umgebung wählbar" if i == 0 else "Stufe %d · %s · %s · %.1f km" % [int(item["stage"]) + 1, BIOME_NAMES[int(item["biome"])], str(item["sub"]).split("·")[-1].strip_edges(), float(item["length"]) / 1000.0]
		if locked:   # auch auf niedrigen Karten sichtbar
			description = "GESPERRT · STUFE %d AB %d STERNEN" % [int(item["stage"]) + 1, int(Career.STAGES[int(item["stage"])]["need"])]
		UI.text(self, description, r.position + Vector2(48, 46) * k, int(12 * k), (Color(1.0, 0.45, 0.35) if _locked_flash > 0.0 and i == sel else UI.MUTED), r.size.x - 62 * k)
		if r.size.y >= 85 * k:
			var best_text := "REKORD %d" % int(item["best_score"]) if i == 0 else "BESTZEIT %s" % (Tracks.format_time(float(item["best_time"])) if float(item["best_time"]) > 0.0 else "—")
			if i > 0 and not locked:
				best_text += "  ·  %d/3 STERNE" % int(item["stars"])
			if locked:
				best_text = "GESPERRT · %d/%d STERNE" % [total_stars, int(Career.STAGES[int(item["stage"])]["need"])]
			UI.text(self, best_text, r.position + Vector2(48, 78) * k, int(12 * k), (Color(1.0, 0.45, 0.35) if _locked_flash > 0.0 and i == sel else UI.MUTED) if locked else UI.ACCENT, r.size.x - 62 * k)
	var start: Rect2 = _chips["start"]
	UI.panel(self, start, true, Color(0.07, 0.23, 0.22, 0.98))
	UI.draw_icon(self, "play", Rect2(start.position + Vector2(16, 16) * k, Vector2(24, 24) * k), UI.TEAL)
	UI.text(self, "FAHRT STARTEN", start.position + Vector2(52, 36) * k, int(20 * k), UI.TEXT, start.size.x - 68 * k, HORIZONTAL_ALIGNMENT_CENTER, true)
