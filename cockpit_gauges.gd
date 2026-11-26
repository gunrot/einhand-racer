extends Control
## Kombiinstrument des Cockpits: Tacho links, Drehzahlmesser rechts, in der Mitte Gang und digitale Anzeige.
## Wird in einen SubViewport gezeichnet und als Textur auf den Armaturenträger gelegt.

var kmh := 0.0
var kmh_max := 300.0
var gear := 1
var rev := 0.3        # 0..1
var night := false

const SIZE_V := Vector2(768, 256)
const AMBER := Color(1.0, 0.62, 0.12)
const WHITE := Color(0.92, 0.95, 1.0)
const RED := Color(1.0, 0.12, 0.08)


func _ready() -> void:
	custom_minimum_size = SIZE_V
	size = SIZE_V


func set_values(p_kmh: float, p_max: float) -> void:
	kmh = p_kmh
	kmh_max = p_max
	# Gänge nach Tempo: jeder Gang deckt einen Bereich ab, die Drehzahl steigt darin und fällt beim Schalten
	var span := maxf(p_max / 6.0, 1.0)
	var g := clampi(int(p_kmh / span) + 1, 1, 6)
	var within := clampf((p_kmh - float(g - 1) * span) / span, 0.0, 1.0)
	gear = g
	rev = lerpf(rev, 0.28 + 0.62 * within + (0.04 if p_kmh > 1.0 else 0.0), 0.35)
	queue_redraw()


func _gauge(c: Vector2, r: float, value: float, vmax: float, step: float, label_step: float, unit: String, redline: float) -> void:
	var f := ThemeDB.fallback_font
	# Zifferblatt: dunkle Scheibe mit feinem Ring
	draw_circle(c, r + 6.0, Color(0.02, 0.02, 0.03))
	draw_circle(c, r, Color(0.04, 0.05, 0.07))
	draw_arc(c, r - 2.0, 0.0, TAU, 64, Color(0.22, 0.25, 0.32), 2.0, true)
	var a0 := deg_to_rad(135.0)
	var sweep := deg_to_rad(270.0)
	# Rotbereich
	if redline > 0.0:
		draw_arc(c, r - 12.0, a0 + sweep * redline, a0 + sweep, 24, Color(RED, 0.9), 6.0, true)
	# Skalenstriche und Zahlen
	var n := int(round(vmax / step))
	for i in n + 1:
		var t := float(i) / float(n)
		var ang := a0 + sweep * t
		var dir := Vector2(cos(ang), sin(ang))
		var major := (i * int(step)) % int(label_step) == 0 if label_step >= 1.0 else true
		var col := RED if (redline > 0.0 and t >= redline) else WHITE
		draw_line(c + dir * (r - 8.0), c + dir * (r - (24.0 if major else 15.0)), col, 3.0 if major else 1.5, true)
		if major:
			var txt := str(int(float(i) * step / (1.0 if label_step >= 1.0 else 1.0)))
			var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
			var tp := c + dir * (r - 42.0) - Vector2(ts.x * 0.5, -ts.y * 0.3)
			draw_string(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
	# Einheit
	var us := f.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	draw_string(f, c + Vector2(-us.x * 0.5, r * 0.55), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.55, 0.62, 0.78))
	# Zeiger
	var tv := clampf(value / vmax, 0.0, 1.0)
	var na := a0 + sweep * tv
	var nd := Vector2(cos(na), sin(na))
	var perp := Vector2(-nd.y, nd.x)
	var tip := c + nd * (r - 10.0)
	var tail := c - nd * 18.0
	draw_colored_polygon(PackedVector2Array([tip, c + perp * 4.0, tail, c - perp * 4.0]), AMBER)
	draw_circle(c, 9.0, Color(0.08, 0.08, 0.10))
	draw_circle(c, 5.0, AMBER)


func _draw() -> void:
	var f := ThemeDB.fallback_font
	# Hintergrund: matt dunkle Tafel mit leichtem Verlauf
	draw_rect(Rect2(Vector2.ZERO, SIZE_V), Color(0.02, 0.02, 0.03))
	_gauge(Vector2(172, 128), 112.0, kmh, ceilf(kmh_max / 20.0) * 20.0, 20.0, 40.0, "km/h", 0.88)
	_gauge(Vector2(596, 128), 112.0, rev * 8.0, 8.0, 1.0, 1.0, "x1000 U/min", 0.82)
	# Mitte: Gang und digitale Geschwindigkeit
	var mid := SIZE_V.x * 0.5
	draw_rect(Rect2(mid - 70, 54, 140, 148), Color(0.03, 0.05, 0.08), true)
	draw_rect(Rect2(mid - 70, 54, 140, 148), Color(0.20, 0.24, 0.32), false, 2.0)
	var g := "D%d" % gear
	var gs := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 52)
	draw_string(f, Vector2(mid - gs.x * 0.5, 112), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, AMBER)
	var kt := "%d" % int(kmh)
	var ks := f.get_string_size(kt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40)
	draw_string(f, Vector2(mid - ks.x * 0.5, 160), kt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, WHITE)
	var us := f.get_string_size("KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	draw_string(f, Vector2(mid - us.x * 0.5, 186), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.55, 0.62, 0.78))
	# Kontrollleuchten oben in der Mitte
	draw_circle(Vector2(mid - 24, 38), 6.0, Color(0.15, 1.0, 0.35) if kmh > 5.0 else Color(0.08, 0.2, 0.1))
	draw_circle(Vector2(mid + 24, 38), 6.0, Color(0.2, 0.6, 1.0) if night else Color(0.06, 0.12, 0.2))
