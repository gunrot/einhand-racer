extends RefCounted
## Measured typography and a restrained, double-sided roadside sign system.
const UI := preload("res://ui/style.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")

static func fit_text(text: String, font_size: int, maximum: float, preferred: float) -> float:
	var width := 1.0
	for line in text.split("\n"):
		width = maxf(width, UI.font(true).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return minf(preferred, maximum / width)

static func wrap_title(text: String) -> String:
	if UI.font(true).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * 0.0064 <= 3.65:
		return text
	var split := -1
	var narrowest := INF
	for i in text.length():
		if text[i] != " ": continue
		var left := UI.font(true).get_string_size(text.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
		var right := UI.font(true).get_string_size(text.substr(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
		var width := maxf(left, right)
		if width < narrowest:
			narrowest = width
			split = i
	return text if split < 0 else text.left(split) + "\n" + text.substr(split + 1)

static func build(header: String, title: String, biome: int) -> Node3D:
	var node := Node3D.new()
	var main := wrap_title(title)
	var height := 2.15 if main.contains("\n") else 1.65
	var center := 3.0
	var frame := Materials.shared("sign_frame_v2", Color("344850"), 0.35, 0.8)
	var board := Materials.shared("sign_board_v2", Color("122630"), 0.05, 0.9)
	var accent := Materials.shared("sign_accent_v2", Color("4edbc2"), 0, 0.8, 0.15)
	for side in [-1.0, 1.0]:
		node.add_child(Geometry.box(Vector3(0.10, center + height * 0.5, 0.13), frame, Vector3(side * 1.7, (center + height * 0.5) * 0.5, 0)))
	node.add_child(Geometry.box(Vector3(4.4, height, 0.14), frame, Vector3(0, center, 0)))
	node.add_child(Geometry.box(Vector3(4.26, height - 0.14, 0.16), board, Vector3(0, center, 0)))
	for facing in [-1.0, 1.0]:
		var rotation_y := 0.0 if facing > 0 else PI
		node.add_child(Geometry.box(Vector3(3.9, 0.035, 0.018), accent, Vector3(0, center + height * 0.5 - 0.55, facing * 0.09)))
		for row in 2:
			var label := Label3D.new()
			label.text = header.to_upper() if row == 0 else main
			label.font = UI.font(true)
			label.font_size = 64 if row == 0 else 96
			label.pixel_size = fit_text(label.text, label.font_size, 3.75, 0.0045 if row == 0 else 0.0064)
			label.modulate = UI.TEAL if row == 0 else UI.TEXT
			label.outline_size = 0
			label.shaded = false
			label.double_sided = false
			label.no_depth_test = false
			label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			label.position = Vector3(0, center + height * 0.5 - 0.28 if row == 0 else center - 0.24, facing * 0.105)
			label.rotation.y = rotation_y
			node.add_child(label)
	if biome == 2:
		node.add_child(Geometry.box(Vector3(4.5, 0.08, 0.22), Materials.shared("snow_cap", Color("edf3f4"), 0, 0.9), Vector3(0, center + height * 0.5 + 0.02, 0)))
	node.scale = Vector3.ONE * 1.6
	node.set_meta("sign_title", main)
	return node
