extends Control
## Prominent keyboard/touch onboarding with readable key cards.
const UI := preload("res://ui/style.gd")
var age := 0.0
var fade := 1.0
var endless := true
var head_start := 0.0
var touch_mode := OS.has_feature("mobile")
func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 visible = false
func _process(_delta: float) -> void:
 if visible: queue_redraw()
func _input(event: InputEvent) -> void:
 if event is InputEventScreenTouch: touch_mode = true
 elif event is InputEventKey and event.pressed: touch_mode = false

static func hint_rect(view: Vector2, k: float) -> Rect2:
 var compact := view.x / k < 700.0
 if compact:
  var left := minf(140 * k, (view.x - 32 * k) * 0.5) + 20 * k
  return Rect2(left, 122 * k, view.x - left - 12 * k, 80 * k)
 var width := minf(view.x - 24 * k, 360 * k)
 return Rect2(20 * k, 82 * k, width, 88 * k)
func _draw() -> void:
 if age < 0.0: return
 var k := UI.scale_for_control(self)
 var compact := size.x / k < 700.0
 var alpha := fade * clampf((age + head_start - 0.5) / 0.4, 0, 1)
 if age < 1.8 and not compact:
  var w := minf(size.x - 24 * k, 220 * k)
  var start := Rect2((size.x - w) * 0.5, size.y * (0.17 if compact else 0.10), w, 56 * k)
  UI.panel(self, start)
  UI.text(self, "LOS!", start.position + Vector2(12, 39) * k, int(32 * k), UI.ACCENT, w - 24 * k, HORIZONTAL_ALIGNMENT_CENTER, true)
 if alpha <= 0.0: return
 var r := hint_rect(size, k)
 UI.panel(self, r, false, Color(0.025, 0.045, 0.06, 0.94 * alpha))
 if compact:
  _compact_hint(r, k, alpha)
  return
 UI.text(self, "EINHÄNDIG FAHREN", r.position + Vector2(12, 24) * k, int(18 * k), Color(UI.TEXT, alpha), r.size.x - 24 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
 if touch_mode:
  UI.text(self, "Ziehen: Lenken · Halten: Gas", r.position + Vector2(12, 51) * k, int(17 * k), Color(UI.ACCENT, alpha), r.size.x - 24 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
 else:
  for entry in [[12, Vector2.LEFT], [40, Vector2.RIGHT], [130, Vector2.UP], [194, Vector2.DOWN]]:
   _arrow_key(Rect2(r.position + Vector2(entry[0], 33) * k, Vector2(24, 26) * k), entry[1], k, alpha)
  for entry in [[70, "Lenken", 56], [160, "Gas", 28], [224, "Bremse", 60]]:
   UI.text(self, entry[1], r.position + Vector2(entry[0], 51) * k, int(15 * k), Color(UI.TEXT, alpha), entry[2] * k, HORIZONTAL_ALIGNMENT_LEFT, true)
 UI.text(self, "Unten halten: Bremse" if touch_mode else "WASD optional · Esc Pause", r.position + Vector2(12, 75) * k, int(14 * k), Color(UI.TEXT, alpha), r.size.x - 24 * k)

func _compact_hint(r: Rect2, k: float, alpha: float) -> void:
 if touch_mode:
  for entry in [["Ziehen: Lenken", 23], ["Halten: Gas", 47], ["Unten: Bremse", 70]]:
   UI.text(self, entry[0], r.position + Vector2(8, entry[1]) * k, int(13 * k), Color(UI.TEXT, alpha), r.size.x - 16 * k)
  return
 for entry in [[8, 8, Vector2.LEFT], [32, 8, Vector2.RIGHT], [8, 34, Vector2.UP], [60, 34, Vector2.DOWN]]:
  _arrow_key(Rect2(r.position + Vector2(entry[0], entry[1]) * k, Vector2(20, 20) * k), entry[2], k, alpha)
 for entry in [[58, 23, "Lenken", 64], [32, 49, "Gas", 24], [84, 49, "Bremse", 54], [8, 70, "WASD optional", 128]]:
  UI.text(self, entry[2], r.position + Vector2(entry[0], entry[1]) * k, int(13 * k), Color(UI.TEXT, alpha), entry[3] * k, HORIZONTAL_ALIGNMENT_LEFT, true)

func _arrow_key(rect: Rect2, direction: Vector2, k: float, alpha: float) -> void:
 UI.panel(self, rect, false, Color(0.15, 0.21, 0.25, alpha), 4 * k)
 var center := rect.get_center()
 var side := Vector2(-direction.y, direction.x)
 var tip := center + direction * 6 * k
 var color := Color(UI.ACCENT, alpha)
 draw_line(center - direction * 6 * k, tip, color, 2 * k, true)
 draw_polyline(PackedVector2Array([tip - direction * 4 * k + side * 4 * k, tip, tip - direction * 4 * k - side * 4 * k]), color, 2 * k, true)
