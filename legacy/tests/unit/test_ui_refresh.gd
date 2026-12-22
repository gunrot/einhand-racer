extends GutTest

const UI := preload("res://ui/style.gd")
const Menu := preload("res://track_menu.gd")
const Hud := preload("res://hud.gd")
const Results := preload("res://gameover_ui.gd")
const Config := preload("res://config_ui.gd")
const Cfg := preload("res://cfg.gd")
const Main := preload("res://main.gd")

class MainProbe:
	extends Main
	func _ready() -> void:
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(true)

func _touch(point: Vector2, pressed: bool, canceled := false, index := 0) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	event.index = index
	return event

func test_icons_are_valid_cached_resources() -> void:
	for name in UI.ICONS:
		assert_not_null(UI.icon(name), name)
		assert_same(UI.icon(name), UI.icon(name), name + " is shared")
	assert_same(UI.font(true), UI.font(true))

func test_mobile_scaling_preserves_physical_touch_targets() -> void:
	var view := Vector2(1280, 2275)
	var physical := Vector2(360, 640)
	var k := UI.scale_for(view, physical)
	assert_gte(48.0 * k * physical.x / view.x, 47.9)
	assert_gte(48.0 * k * physical.y / view.y, 47.9)

func test_menu_and_pause_targets_fit_small_screens() -> void:
	var menu := Menu.new()
	autofree(menu)
	menu.setup()
	var results := Results.new()
	autofree(results)
	results.pause_mode = true
	results.buttons = [{}, {}, {}, {}]
	for view in [Vector2(320, 568), Vector2(360, 640), Vector2(844, 390), Vector2(1280, 720)]:
		var k := UI.scale_for(view)
		var screen := Rect2(Vector2.ZERO, view)
		menu.layout_cards(view, k)
		for key in menu._chips:
			var target: Rect2 = menu._chips[key]
			assert_true(screen.encloses(target), key)
			assert_gte(target.size.y, 48.0 * k)
		assert_lte(menu._body.end.y, (menu._chips["start"] as Rect2).position.y)
		results.layout_buttons(view, k)
		for target in results._rects:
			assert_true(screen.encloses(target), str(view))
			assert_gte(target.size.y, 48.0 * k)

func test_menu_touch_requires_deliberate_start_and_ignores_emulation() -> void:
	var menu := Menu.new()
	autofree(menu)
	menu.setup()
	menu.layout_cards(Vector2(360, 640), 1.0)
	watch_signals(menu)
	var card := menu._rects[1].get_center()
	menu.handle_input(_touch(card, true))
	menu.handle_input(_touch(card, false))
	assert_eq(menu.sel, 1)
	assert_signal_not_emitted(menu, "start_requested")
	var start: Vector2 = menu._chips["start"].get_center()
	menu.handle_input(_touch(start, true))
	menu.handle_input(_touch(start, false, true))
	assert_signal_not_emitted(menu, "start_requested")
	menu.handle_input(_touch(card, true))
	menu.handle_input(_touch(start, false))
	assert_signal_not_emitted(menu, "start_requested")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = start
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	menu.handle_input(mouse)
	assert_signal_not_emitted(menu, "start_requested")
	menu.handle_input(_touch(start, true))
	menu.handle_input(_touch(start, false, false, 1))
	assert_signal_not_emitted(menu, "start_requested")
	menu.handle_input(_touch(start, false))
	assert_signal_emit_count(menu, "start_requested", 1)
	assert_signal_emitted_with_parameters(menu, "start_requested", [1])

func test_hud_buttons_have_independent_actions_and_can_be_disabled() -> void:
	var hud := Hud.new()
	add_child_autofree(hud)
	await get_tree().process_frame
	watch_signals(hud)
	for i in 3:
		assert_gte(hud._actions[i].size.x, 48.0)
		assert_gte(hud._actions[i].size.y, 48.0)
		hud._actions[i].pressed.emit()
	assert_signal_emit_count(hud, "pause_requested", 1)
	assert_signal_emit_count(hud, "settings_requested", 1)
	assert_signal_emit_count(hud, "mute_requested", 1)
	hud.set_actions_enabled(false)
	for button in hud._actions:
		assert_true(button.disabled)
	hud.set_actions_enabled(true)
	for button in hud._actions:
		assert_false(button.disabled)

func test_config_page_switch_keeps_unsaved_slider_edits() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(360, 640)
	add_child_autofree(viewport)
	var config := Config.new()
	viewport.add_child(config)
	await get_tree().process_frame
	var original: float = Cfg.values["game"]["base_speed"]
	var slider: HSlider = config.rows["base_speed"]["slider"]
	assert_gte(slider.custom_minimum_size.y, 48.0)
	slider.value = 65.0 if original != 65.0 else 60.0
	var changed := slider.value
	assert_eq(float(config.edits["game"]["base_speed"]), changed)
	assert_eq(float(Cfg.values["game"]["base_speed"]), original)
	config._switch_page("quality")
	config._switch_page("game")
	assert_eq(float(config.rows["base_speed"]["slider"].value), changed)
	# Page replacements are freed at the end of the frame.
	await get_tree().process_frame
	await get_tree().process_frame

func test_hud_click_is_consumed_before_driving_input() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(360, 640)
	viewport.gui_disable_input = false
	add_child_autofree(viewport)
	var main := MainProbe.new()
	viewport.add_child(main)
	var hud := Hud.new()
	main.add_child(hud)
	await get_tree().process_frame
	await get_tree().process_frame
	watch_signals(hud)
	var point := hud._actions[0].get_global_rect().get_center()
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	viewport.push_input(event, true)
	assert_false(main.pointer_down)
	event = event.duplicate()
	event.pressed = false
	viewport.push_input(event, true)
	assert_signal_emit_count(hud, "pause_requested", 1)
	assert_false(main.pointer_down)
