extends Control
## High-contrast instrument cluster rendered into the cockpit display viewport.
const UI := preload("res://ui/style.gd")
const SIZE_V := Vector2(768, 256)
var kmh := 0.0
var kmh_max := 300.0
var gear := 1
var rev := 0.3
var night := false
var braking := false
var turbo := false

func _ready() -> void:
	custom_minimum_size = SIZE_V
	size = SIZE_V

func set_values(p_kmh: float, p_max: float) -> void:
	kmh_max = maxf(p_max, 1.0) if is_finite(p_max) else 300.0
	kmh = clampf(p_kmh, 0, kmh_max * 2) if is_finite(p_kmh) else 0.0
	var span := maxf(kmh_max / 6, 1.0)
	gear = clampi(int(kmh / span) + 1, 1, 6)
	var within := clampf((kmh - (gear - 1) * span) / span, 0, 1)
	rev = lerpf(rev, 0.28 + 0.62 * within + (0.04 if kmh > 1 else 0.0), 0.35)
	queue_redraw()

func _dial(center: Vector2, value: float, maximum: float, divisions: int, title: String, redline := false) -> void:
	var start := deg_to_rad(135)
	var sweep := deg_to_rad(270)
	draw_circle(center, 110, Color("415159"))
	draw_circle(center, 107, Color("081219"))
	draw_circle(center, 96, Color("101e26"))
	draw_arc(center, 100, start, start + sweep, 72, Color("344951"), 3, true)
	var fraction := clampf(value / maxf(maximum, 1), 0, 1)
	if redline:
		draw_arc(center, 91, start + sweep * 0.83, start + sweep, 16, UI.DANGER, 4, true)
	for i in divisions * 4 + 1:
		var angle := start + sweep * float(i) / (divisions * 4)
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(center + direction * 92, center + direction * 88, Color("70858e"), 1, true)
	for i in divisions + 1:
		var angle := start + sweep * float(i) / divisions
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(center + direction * 92, center + direction * 80, UI.TEXT, 2, true)
		var point := center + direction * 66
		UI.text(self, str(roundi(maximum * i / divisions)), point + Vector2(-22, 7), 19, UI.TEXT, 44, HORIZONTAL_ALIGNMENT_CENTER)
	var angle := start + sweep * fraction
	var direction := Vector2(cos(angle), sin(angle))
	draw_line(center - direction * 12, center + direction * 80, Color("e7d8b9"), 3, true)
	draw_line(center + direction * 66, center + direction * 82, UI.ACCENT, 3, true)
	draw_circle(center, 9, Color("46575f"))
	draw_circle(center, 5, Color("111e26"))
	UI.text(self, title, center + Vector2(-90, 65), 14, UI.MUTED, 180, HORIZONTAL_ALIGNMENT_CENTER, true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE_V), Color("080f15"))
	var speed_max := ceilf(kmh_max / 40) * 40
	_dial(Vector2(130, 130), kmh, speed_max, clampi(roundi(speed_max / 40), 1, 12), "TEMPO")
	_dial(Vector2(638, 130), rev * 8, 8, 8, "×1000 U/min", true)
	draw_line(Vector2(265, 40), Vector2(265, 214), Color("26343b"), 1, true)
	draw_line(Vector2(503, 40), Vector2(503, 214), Color("26343b"), 1, true)
	UI.text(self, "D%d" % gear, Vector2(290, 50), 23, UI.TEXT, 60, HORIZONTAL_ALIGNMENT_LEFT, true)
	var status := "BREMSE" if braking else ("TURBO" if turbo else "")
	UI.text(self, status, Vector2(354, 47), 14, UI.DANGER if braking else UI.ACCENT, 126, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var ink := Color("d3e2e8") if night else UI.TEXT
	UI.text(self, str(roundi(kmh)), Vector2(284, 139), 84, ink, 200, HORIZONTAL_ALIGNMENT_CENTER, true)
	UI.text(self, "km/h", Vector2(284, 165), 18, UI.MUTED, 200, HORIZONTAL_ALIGNMENT_CENTER)
