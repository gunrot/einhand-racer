extends Control
## Startmenü: Strecke wählen (Endlos oder eine der vordefinierten Strecken).
## Gezeichnet wird alles im Code. main.gd reicht Tasten und Mausklicks an handle_input() durch;
## das Menü meldet seine Wünsche über Signale.

const Tracks := preload("res://tracks.gd")
const Records := preload("res://records.gd")
const Gfx := preload("res://gfx.gd")

## Umgebung: Landschaft (← →, nur Endlos), Tageszeit (T) und Wetter (G) gelten für jede Strecke.
const BIOMES := [1, 2, 3, 4, 0]
const BIOME_NAMES := {0: "Wald", 1: "Wüste", 2: "Schnee", 3: "Stadt", 4: "Alpen"}
const WEATHER := ["trocken", "Regen"]

signal start_requested(index: int)   # Eintrag 0 = Endlos, 1.. = Strecken
signal config_requested
signal mute_requested

var bio := 0    # Index in BIOMES
var tod := 1        # Tageszeit: 0 Morgen, 1 Tag, 2 Abend, 3 Nacht (Gfx.TOD_*)
var raining := false
var items: Array = []   # je Eintrag: {name, sub, biome, length, cps, diff, best_time, stars}
var sel := 0
var _t := 0.0
var _rects: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func setup() -> void:
	items.clear()
	items.append({"name": "ENDLOS", "sub": "so weit du kommst  ·  Zufallsstrecke", "biome": -1, "length": 0.0,
		"cps": 0, "diff": 0.5, "best_time": 0.0, "stars": 0, "best_score": 0})
	for tr in Tracks.LIST:
		var total := 0.0
		for sec in tr["sections"]:
			total += float(sec[0])
		var res := Tracks.load_result(tr["id"])
		items.append({"name": tr["name"], "sub": tr["sub"], "biome": tr["biome"], "length": total,
			"cps": Tracks.checkpoints(tr, total).size() + 1, "diff": 0.5 * (float(tr["d0"]) + float(tr["d1"])),
			"best_time": res["time"], "stars": res["stars"], "best_score": res["score"]})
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


## Tasten und Mausklicks im Menü: wählen, Umgebung ändern, starten, Rekorde löschen.
func handle_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	var n := items.size()
	if ke != null and ke.pressed and not ke.echo:
		match ke.keycode:
			KEY_UP, KEY_W:
				sel = posmod(sel - 1, n)
			KEY_DOWN, KEY_S:
				sel = posmod(sel + 1, n)
			KEY_LEFT, KEY_A:
				if sel == 0:   # Endlos: Landschaft wählen
					bio = posmod(bio - 1, BIOMES.size())
			KEY_RIGHT, KEY_D:
				if sel == 0:
					bio = posmod(bio + 1, BIOMES.size())
			KEY_T:   # Tageszeit: Morgen, Tag, Abend, Nacht
				tod = (tod + 1) % Gfx.TOD_NAMES.size()
			KEY_G:   # Wetter: trocken / Regen
				raining = not raining
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				start_requested.emit(sel)
			KEY_R:
				if sel > 0:
					Tracks.reset_result(Tracks.LIST[sel - 1]["id"])
					setup()
			KEY_C:
				config_requested.emit()
			KEY_M:
				mute_requested.emit()
	var mm := event as InputEventMouseMotion
	if mm != null:
		var hi := entry_at(mm.position)
		if hi >= 0:
			sel = hi
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var ci := entry_at(mb.position)
		var ez := env_zone(mb.position) if ci == 0 else 0
		if ez == 1:
			sel = 0
			bio = posmod(bio + 1, BIOMES.size())
		elif ez == 2:
			sel = 0
			tod = (tod + 1) % Gfx.TOD_NAMES.size()
		elif ez == 3:
			sel = 0
			raining = not raining
		elif ci >= 0:
			sel = ci
			start_requested.emit(ci)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _txt(text: String, pos: Vector2, size: int, col: Color, outline: int = 8, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, pos, text, align, width, size, outline, Color(0.05, 0.03, 0.10, 0.95))
	draw_string(f, pos, text, align, width, size, col)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var vs := size
	var k := _scale(vs.y)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.02, 0.08, 0.62))
	_txt("EINHAND RACER", Vector2(0, 70.0 * k), int(64 * k), Color(1.0, 0.88, 0.3), int(14 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	_txt("STRECKE WÄHLEN", Vector2(0, 108.0 * k), int(26 * k), Color(0.65, 0.85, 1.0), int(8 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

	var cw := minf(760.0 * k, vs.x - 40.0)
	var ch := 84.0 * k
	var gap := 10.0 * k
	var x0 := vs.x * 0.5 - cw * 0.5
	var y0 := 140.0 * k
	_rects.clear()
	var biome_cols := {-1: Color(0.9, 0.35, 0.8), 0: Color(0.30, 0.70, 0.30), 1: Color(0.95, 0.65, 0.25), 2: Color(0.75, 0.88, 1.0), 3: Color(0.55, 0.60, 0.85), 4: Color(0.45, 0.75, 0.95)}
	for i in items.size():
		var it: Dictionary = items[i]
		var r := Rect2(x0, y0 + (ch + gap) * float(i), cw, ch)
		_rects.append(r)
		var on := i == sel
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		var bc: Color = biome_cols[int(it["biome"])]
		var sub_txt := "%s  ·  %s · %s" % [str(it["sub"]), Gfx.TOD_NAMES[tod], WEATHER[1 if raining else 0]]
		var sub_col := Color(0.7, 0.8, 1.0)
		if i == 0:
			bc = biome_cols[env_biome()]
			sub_txt = "◄ %s ►  ·  %s (T)  ·  %s (G)" % [BIOME_NAMES[env_biome()], Gfx.TOD_NAMES[tod], WEATHER[1 if raining else 0]]
			sub_col = Color(1.0, 0.92, 0.55) if on else Color(0.8, 0.85, 1.0)
		draw_rect(Rect2(r.position - Vector2(4, 4), r.size + Vector2(8, 8)),
			Color(1.0, 0.85, 0.3, 0.7 + 0.3 * pulse) if on else Color(0.05, 0.03, 0.10, 0.85))
		draw_rect(r, Color(0.16, 0.12, 0.30, 0.96) if on else Color(0.09, 0.07, 0.18, 0.92))
		draw_rect(Rect2(r.position, Vector2(14.0 * k, r.size.y)), bc)
		_txt(str(it["name"]), r.position + Vector2(34.0 * k, 38.0 * k), int(34 * k), Color.WHITE if on else Color(0.85, 0.85, 0.95), int(9 * k))
		_txt(sub_txt, r.position + Vector2(34.0 * k, 66.0 * k), int(20 * k), sub_col, int(6 * k))
		# rechte Seite: Länge, Checkpoints, Schwierigkeit, Bestzeit
		var rx := r.position.x + r.size.x - 22.0 * k
		if float(it["length"]) > 0.0:
			_txt("%.1f km  ·  %d Etappen" % [float(it["length"]) / 1000.0, int(it["cps"])], Vector2(rx - 330.0 * k, r.position.y + 34.0 * k), int(20 * k), Color(1.0, 0.85, 0.5), int(6 * k), HORIZONTAL_ALIGNMENT_RIGHT, 330.0 * k)
			var bt := float(it["best_time"])
			_txt("BESTZEIT %s" % (Tracks.format_time(bt) if bt > 0.0 else "--"), Vector2(rx - 330.0 * k, r.position.y + 62.0 * k), int(20 * k), Color(0.65, 1.0, 0.75), int(6 * k), HORIZONTAL_ALIGNMENT_RIGHT, 330.0 * k - 125.0 * k)
			for sidx in 3:   # erreichte Sterne
				_star(Vector2(rx - 66.0 * k + 26.0 * k * float(sidx) - 26.0 * k, r.position.y + 56.0 * k), 11.0 * k, Color(1.0, 0.85, 0.2) if sidx < int(it["stars"]) else Color(0.25, 0.22, 0.35))
		else:
			var bs := int(it["best_score"])
			_txt("REKORD %d" % bs, Vector2(rx - 330.0 * k, r.position.y + 48.0 * k), int(22 * k), Color(0.65, 1.0, 0.75), int(6 * k), HORIZONTAL_ALIGNMENT_RIGHT, 330.0 * k)
		# Schwierigkeit als Flammen-Punkte
		var dn := clampi(int(round(float(it["diff"]) * 5.0)) + (1 if float(it["length"]) > 0.0 else 0), 1, 5)
		for d in 5:
			draw_circle(Vector2(r.position.x + 34.0 * k + 18.0 * k * float(d), r.position.y + ch - 8.0 * k), 5.0 * k, Color(1.0, 0.45, 0.15) if d < dn else Color(0.25, 0.22, 0.35))

	var hy := y0 + (ch + gap) * float(items.size()) + 20.0 * k
	_txt("↑ ↓ wählen    ← → Umgebung    T Tageszeit    G Wetter    Enter = Start    C = Einstellungen    R = Rekorde löschen    F11 = Vollbild", Vector2(0, hy), int(20 * k), Color(0.85, 0.9, 1.0), int(7 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	_txt("Auf der Strecke: Checkpoints geben Zeit, Stoppuhren auch. Kommst du vor Zeitablauf ins Ziel?", Vector2(0, hy + 32.0 * k), int(18 * k), Color(0.7, 0.75, 0.9), int(6 * k), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
