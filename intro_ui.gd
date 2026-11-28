extends Control
## Startanzeige im Arcade-Stil: LOS! poppt groß herein, darunter die Steuerung als Tastenkappen.
## Alles wird in einem Zug gezeichnet und untereinander angeordnet, nichts kann sich überlappen.
## main.gd setzt jeden Frame age (Sekunden seit Start), fade (0..1, am Ende ausblenden) und endless.

var age := 0.0
var fade := 1.0
var endless := true
var head_start := 0.0   # Vorsprung (s) für den Steuerhinweis: war er schon hinter dem schwarzen Bild zu sehen, steht er sofort voll da

const OUTLINE := Color(0.25, 0.05, 0.02)
const GOLD := Color(1.0, 0.86, 0.35)
const WHITE := Color(1.0, 0.97, 0.85)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _w(text: String, fs: int) -> float:
	return ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _txt(text: String, pos: Vector2, fs: int, col: Color, ol: int) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, OUTLINE)
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Tastenkappe mit Beschriftung; liefert die Breite (ohne zu zeichnen, wenn draw_it falsch ist).
func _cap(x: float, y: float, key: String, size: float, draw_it: bool) -> float:
	var fs := int(size * 0.62)
	var w := maxf(size, _w(key, fs) + size * 0.5)
	if draw_it:
		var r := Rect2(x, y - size * 0.78, w, size)
		draw_rect(Rect2(r.position + Vector2(0, size * 0.10), r.size), Color(0.05, 0.02, 0.02, 0.9))
		draw_rect(Rect2(r.position - Vector2(3, 3) * size / 50.0, r.size + Vector2(6, 6) * size / 50.0), OUTLINE)
		draw_rect(r, Color(0.96, 0.93, 0.82))
		draw_rect(Rect2(r.position + Vector2(size * 0.08, size * 0.08), r.size - Vector2(size * 0.16, size * 0.22)), Color(1.0, 0.99, 0.94))
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(x, y - size * 0.78 + size * 0.68), key, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(0.2, 0.08, 0.04))
	return w


## Eine Reihe aus [Tasten..., Beschriftung]-Gruppen, mittig; liefert nichts, zeichnet nur.
func _row(cy: float, groups: Array, cap_size: float, fs: int, col: Color, a: float) -> void:
	var gap := cap_size * 0.55
	var total := 0.0
	for g in groups:
		for kk in g[0]:
			total += _cap(0, 0, kk, cap_size, false) + cap_size * 0.12
		total += _w(g[1], fs) + cap_size * 0.25 + gap
	total -= gap
	var x := get_size().x * 0.5 - total * 0.5
	for g in groups:
		for kk in g[0]:
			x += _cap(x, cy, kk, cap_size, true) + cap_size * 0.12
		x += cap_size * 0.25
		var c := Color(col.r, col.g, col.b, a)
		_txt(g[1], Vector2(x, cy - cap_size * 0.08 + float(fs) * 0.0), fs, c, int(fs * 0.3))
		x += _w(g[1], fs) + gap


func _draw() -> void:
	if age < 0.0:
		return
	var vs := get_size()
	var k := clampf(vs.y / 720.0, 0.7, 2.4)
	var f := ThemeDB.fallback_font

	# LOS! — von groß hereinpoppen, wippen, nach 1,8 s ausblenden
	var la := clampf((1.8 - age) / 0.5, 0.0, 1.0)
	if la > 0.0:
		var gs := 1.0 + clampf(0.40 - age, 0.0, 0.40) * 3.0 + sin(age * 9.0) * 0.02
		var fs := int(150.0 * k * gs)
		var tw := _w("LOS!", fs)
		var pos := Vector2((vs.x - tw) * 0.5, 215.0 * k + (gs - 1.0) * 40.0 * k)
		draw_string(f, pos + Vector2(0, 10.0 * k), "LOS!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.5, 0.1, 0.05, la))
		draw_string_outline(f, pos, "LOS!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(26.0 * k), Color(OUTLINE, la))
		var gold := GOLD.lerp(Color(1.0, 0.55, 0.15), 0.5 + 0.5 * sin(age * 8.0))
		draw_string(f, pos, "LOS!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(gold, la))

	# Steuerung — erscheint nach 0,5 s unter dem LOS!, bleibt bis zum Ende stehen
	var ha := fade * clampf((age + head_start - 0.5) / 0.4, 0.0, 1.0)
	if ha <= 0.0:
		return
	var y := 300.0 * k
	var cs := 50.0 * k
	_row(y, [[["←", "→"], "LENKEN"], [["↑"], "GAS"], [["↓"], "BREMSE"]], cs, int(36.0 * k), WHITE, ha)
	y += 66.0 * k
	_txt_center("ODER MAUS: HALTEN = GAS  ·  UNTEN = BREMSE", y, int(26.0 * k), Color(WHITE, ha * 0.9))
	y += 62.0 * k
	var small: Array = [[["ESC"], "PAUSE"], [["M"], "TON"], [["N"], "MUSIK"]]
	if endless:
		small.append([["B"], "UMGEBUNG"])
	small.append([["V"], "COCKPIT"])
	small.append([["F11"], "VOLLBILD"])
	_row(y, small, 32.0 * k, int(22.0 * k), GOLD, ha)


func _txt_center(text: String, y: float, fs: int, col: Color) -> void:
	_txt(text, Vector2((get_size().x - _w(text, fs)) * 0.5, y), fs, col, int(fs * 0.3))
