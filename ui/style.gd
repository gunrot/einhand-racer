extends RefCounted
## Shared typography, vector icons, panels and physical-pixel-aware touch sizing.
const TEXT := Color(0.94, 0.96, 0.98)
const MUTED := Color(0.64, 0.73, 0.78)
const ACCENT := Color(0.98, 0.70, 0.34)
const TEAL := Color(0.30, 0.86, 0.76)
const DANGER := Color(1.0, 0.36, 0.36)
const PANEL := Color(0.035, 0.055, 0.075, 0.91)
const EDGE := Color(0.18, 0.27, 0.32)
static var _cache := {}
const ICONS := {
 "play": '<path d="M8 4l12 8-12 8z"/>',
 "pause": '<path d="M8 5v14M16 5v14"/>',
 "settings": '<circle cx="12" cy="12" r="4"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3M5 5l2 2m10 10l2 2M5 19l2-2M17 7l2-2"/>',
 "sound": '<path d="M3 9h4l5-4v14l-5-4H3zM16 8q5 4 0 8M19 4q8 8 0 16"/>',
 "home": '<path d="M3 11l9-8 9 8M6 9v12h12V9M10 21v-7h4v7"/>',
 "reset": '<path d="M4 10a8 8 0 1 1 1 8M4 4v6h6"/>',
 "close": '<path d="M5 5l14 14M5 19L19 5"/>',
 "sun": '<circle cx="12" cy="12" r="4"/><path d="M12 1v2m0 18v2M1 12h2m18 0h2M4 4l2 2m12 12l2 2M4 20l2-2M18 6l2-2"/>',
 "moon": '<path d="M20 15A9 9 0 0 1 9 3a9 9 0 1 0 11 12z"/>',
 "rain": '<path d="M6 15a5 5 0 1 1 2-9 5 5 0 0 1 10 3 3 3 0 0 1 0 6H6M7 18l-1 3m6-3l-1 3m6-3l-1 3"/>',
 "route": '<path d="M4 20L9 4h6l5 16M12 7v3m0 3v3"/>',
 "flag": '<path d="M5 22V3m0 1q4-3 8 0t7 0v10q-3 3-7 0t-8 0"/>',
 "clock": '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/>',
 "health": '<path d="M12 21L3 12C-2 5 7 0 12 7c5-7 14-2 9 5z"/>',
 "bolt": '<path d="M13 2L4 14h7l-1 8 10-13h-7z"/>',
 "shield": '<path d="M12 2l8 4v6q-1 6-8 10-7-4-8-10V6zM8 12l3 3 5-6"/>',
 "star": '<path d="M12 2l3 6 7 1-5 5 1 8-6-4-6 4 1-8-5-5 7-1z"/>',
 "touch": '<path d="M9 14V5a2 2 0 0 1 4 0v7l3-2 4 3-3 9h-7l-6-7a2 2 0 0 1 3-2z"/>',
 "check": '<path d="M4 12l5 5L21 5"/>',
 "grip": '<circle cx="12" cy="12" r="8" fill="white"/>',
 "toggle_on": '<rect x="2" y="6" width="20" height="12" rx="6"/><circle cx="16" cy="12" r="3" fill="white"/>',
 "toggle_off": '<rect x="2" y="6" width="20" height="12" rx="6"/><circle cx="8" cy="12" r="3"/>',
}

static func font(bold := false) -> Font:
 var key := "font_bold" if bold else "font_regular"
 if not _cache.has(key):
  var f := SystemFont.new()
  f.font_names = PackedStringArray(["Inter", "Segoe UI", "Noto Sans", "sans-serif"])
  f.font_weight = 650 if bold else 400
  _cache[key] = f
 return _cache[key]

static func scale_for(view: Vector2, physical: Vector2 = Vector2.ZERO) -> float:
 var result := clampf(minf(view.x / 1280.0, view.y / 720.0), 1.0, 1.5)
 if physical.x > 0.0 and physical.y > 0.0:
  result = maxf(result, minf(view.x / physical.x, view.y / physical.y))
 return result

static func scale_for_control(control: Control) -> float:
 var physical := Vector2.ZERO
 if control.is_inside_tree() and control.get_viewport() is Window:
  var window := control.get_window()
  var view := window.get_visible_rect().size
  if window.size.x > 0 and window.size.y > 0:
   # Stretch may make a 1280px canvas appear on a 360px phone.
   physical = control.size / maxf(minf(view.x / window.size.x, view.y / window.size.y), 0.01)
 return scale_for(control.size, physical)

static func box(color: Color = PANEL, selected := false, radius := 12.0) -> StyleBoxFlat:
 var key := "box_%s_%s_%s" % [color, selected, radius]
 if not _cache.has(key):
  var b := StyleBoxFlat.new()
  b.bg_color = color
  b.border_color = TEAL if selected else EDGE
  b.set_border_width_all(2 if selected else 1)
  b.set_corner_radius_all(int(radius))
  b.set_content_margin_all(radius)
  _cache[key] = b
 return _cache[key]

static func panel(canvas: CanvasItem, rect: Rect2, selected := false, color: Color = PANEL, radius := 12.0) -> void:
 canvas.draw_style_box(box(color, selected, radius), rect)

static func text(canvas: CanvasItem, value: String, position: Vector2, size: int, color: Color = TEXT, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, bold := false) -> void:
 var f := font(bold)
 var shown := value
 if width > 0.0:
  while shown.length() > 1 and f.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
   shown = shown.left(shown.length() - 2) + "…"
 canvas.draw_string(f, position, shown, align, width, size, color)

static func icon(name: String) -> Texture2D:
 var key := "icon_" + name
 if not _cache.has(key):
  var image := Image.new()
  var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24"><g fill="none" stroke="white" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % ICONS.get(name, ICONS["bolt"])
  if image.load_svg_from_string(svg) != OK:
   return null
  _cache[key] = ImageTexture.create_from_image(image)
 return _cache[key]

static func draw_icon(canvas: CanvasItem, name: String, rect: Rect2, color: Color = TEXT) -> void:
 canvas.draw_texture_rect(icon(name), rect, false, color)

static func theme(k := 1.0) -> Theme:
 var key := "theme_%s" % snappedf(k, 0.05)
 if _cache.has(key):
  return _cache[key]
 var t := Theme.new()
 t.default_font = font()
 t.default_font_size = int(18 * k)
 for type in ["Button", "OptionButton", "LineEdit", "CheckButton"]:
  t.set_font("font", type, font(true))
  t.set_font_size("font_size", type, int(18 * k))
  t.set_color("font_color", type, TEXT)
  t.set_color("font_hover_color", type, TEXT)
  t.set_color("font_pressed_color", type, TEAL)
  t.set_color("font_disabled_color", type, MUTED.darkened(0.2))
  t.set_stylebox("normal", type, box(Color(0.08, 0.12, 0.15), false, 10 * k))
  t.set_stylebox("hover", type, box(Color(0.12, 0.19, 0.22), true, 10 * k))
  t.set_stylebox("pressed", type, box(Color(0.08, 0.22, 0.22), true, 10 * k))
  t.set_stylebox("focus", type, box(Color(0, 0, 0, 0), true, 10 * k))
  t.set_stylebox("disabled", type, box(Color(0.06, 0.08, 0.10), false, 10 * k))
  t.set_constant("icon_max_width", type, int(24 * k))
  t.set_constant("h_separation", type, int(10 * k))
 t.set_color("font_color", "Label", TEXT)
 t.set_stylebox("panel", "PanelContainer", box())
 t.set_stylebox("slider", "HSlider", box(Color(0.13, 0.21, 0.25), false, 3 * k))
 t.set_stylebox("grabber_area", "HSlider", box(TEAL, false, 3 * k))
 t.set_stylebox("grabber_area_highlight", "HSlider", box(TEAL.lightened(0.1), false, 3 * k))
 var thumb := icon("grip").get_image()
 thumb.resize(maxi(1, roundi(28 * k)), maxi(1, roundi(28 * k)))
 for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
  t.set_icon(state, "HSlider", ImageTexture.create_from_image(thumb))
 for state in ["on", "off", "on_disabled", "off_disabled"]:
  var switch_image := icon("toggle_on" if state.begins_with("on") else "toggle_off").get_image()
  switch_image.resize(maxi(1, roundi(32 * k)), maxi(1, roundi(32 * k)))
  t.set_icon(state, "CheckButton", ImageTexture.create_from_image(switch_image))
 _cache[key] = t
 return t

static func button(label: String, symbol: String, k := 1.0) -> Button:
 var b := Button.new()
 b.text = label
 b.theme = theme(k)
 b.custom_minimum_size = Vector2(48 * k, 48 * k)
 b.icon = icon(symbol)
 b.expand_icon = true
 b.mouse_filter = Control.MOUSE_FILTER_STOP
 return b
