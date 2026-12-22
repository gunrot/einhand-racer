extends GutTest
const Intro := preload("res://intro_ui.gd")
const Hud := preload("res://hud.gd")

func test_desktop_hint_leaves_the_center_of_the_road_clear() -> void:
	var view := Vector2(1280, 720)
	var rect := Intro.hint_rect(view, 1)
	assert_lte(rect.size.y, 88.0)
	assert_false(rect.intersects(Rect2(400, 180, 480, 400)))

func test_narrow_hint_does_not_cover_top_hud_controls() -> void:
	for view in [Vector2(320, 568), Vector2(360, 640), Vector2(405, 720)]:
		var rect := Intro.hint_rect(view, 1)
		var hud := Hud.layout_rects(view, 1)
		for key in ["score", "health", "actions", "time"]:
			assert_false(rect.intersects(hud[key]), key)
		assert_lte(rect.end.y, 208.0, "clear of route card and portrait windshield horizon")
		assert_gte(rect.size.x, 148.0, "room for four keycaps and complete labels")
		assert_true(Rect2(Vector2.ZERO, view).encloses(rect))

func test_keyboard_and_touch_instructions_follow_input_instead_of_window_width() -> void:
	var hint := Intro.new()
	autofree(hint)
	var touch := InputEventScreenTouch.new()
	hint._input(touch)
	assert_true(hint.touch_mode)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_UP
	hint._input(key)
	assert_false(hint.touch_mode)

func test_portrait_cockpit_route_strip_clears_windshield_and_instruments() -> void:
	for view in [Vector2(320, 568), Vector2(360, 640), Vector2(405, 720)]:
		var route := Hud.track_route_rect(view, 1, true)
		assert_true(Rect2(Vector2.ZERO, view).encloses(route))
		assert_gte(route.position.y, view.y * 0.92, "strip stays below the instruments")
		assert_false(route.intersects(Rect2(0, view.y * 0.3, view.x, view.y * 0.42)), "approaching gate stays visible")
