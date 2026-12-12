extends GutTest

const PointerInput := preload("res://pointer_input.gd")
const Main := preload("res://main.gd")
const Jumps := preload("res://jumps.gd")

class MainProbe:
	extends Main
	func _ready() -> void:
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)

class PauseHud:
	extends CanvasLayer
	func open_pause() -> void:
		pass

var pointer: PointerInput


func before_each() -> void:
	pointer = PointerInput.new()


func _touch(index: int, position: Vector2, pressed := true, canceled := false) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	event.canceled = canceled
	return event


func _drag(index: int, position: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	return event


func _mouse(position: Vector2, pressed := true, emulated := false) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = pressed
	if emulated:
		event.device = InputEvent.DEVICE_ID_EMULATION
	return event


func _motion(position: Vector2, held := true, emulated := false) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	if emulated:
		event.device = InputEvent.DEVICE_ID_EMULATION
	return event


func _main() -> MainProbe:
	var main := MainProbe.new()
	add_child_autofree(main)
	return main


func test_native_touch_press_drag_and_release() -> void:
	pointer.handle(_touch(3, Vector2(20, 30)))
	assert_true(pointer.down)
	assert_eq(pointer.touch_index, 3)
	pointer.handle(_drag(3, Vector2(80, 90)))
	assert_eq(pointer.position, Vector2(80, 90))
	pointer.handle(_touch(3, Vector2(80, 90), false))
	assert_false(pointer.down)
	assert_eq(pointer.touch_index, -1)


func test_other_fingers_cannot_steer_or_release_the_active_finger() -> void:
	pointer.handle(_touch(0, Vector2(30, 40)))
	pointer.handle(_touch(1, Vector2(500, 600)))
	pointer.handle(_drag(1, Vector2(600, 700)))
	pointer.handle(_touch(1, Vector2.ZERO, false, true))
	assert_true(pointer.down)
	assert_eq(pointer.touch_index, 0)
	assert_eq(pointer.position, Vector2(30, 40))


func test_remaining_finger_is_not_promoted_without_a_new_press() -> void:
	pointer.handle(_touch(0, Vector2.ZERO))
	pointer.handle(_touch(1, Vector2.ONE))
	pointer.handle(_touch(0, Vector2.ZERO, false))
	pointer.handle(_drag(1, Vector2(40, 50)))
	assert_false(pointer.down)
	pointer.handle(_touch(2, Vector2(70, 80)))
	assert_eq(pointer.touch_index, 2)
	assert_true(pointer.down)


func test_canceled_touch_releases_even_when_pressed_is_true() -> void:
	pointer.handle(_touch(4, Vector2.ONE))
	pointer.handle(_touch(4, Vector2.ONE, true, true))
	assert_false(pointer.down)
	pointer.handle(_drag(4, Vector2(100, 100)))
	assert_false(pointer.down)


func test_emulated_mouse_cannot_start_change_or_restart_touch() -> void:
	pointer.handle(_mouse(Vector2.ONE, true, true))
	assert_false(pointer.down)
	pointer.handle(_touch(2, Vector2(10, 20)))
	pointer.handle(_motion(Vector2(900, 900), true, true))
	pointer.handle(_mouse(Vector2.ZERO, false, true))
	assert_true(pointer.down)
	assert_eq(pointer.position, Vector2(10, 20))
	pointer.handle(_touch(2, Vector2.ZERO, false))
	pointer.handle(_mouse(Vector2.ONE, true, true))
	assert_false(pointer.down)


func test_physical_mouse_and_touch_cannot_take_over_each_others_gesture() -> void:
	pointer.handle(_touch(0, Vector2(20, 30)))
	pointer.handle(_mouse(Vector2(600, 600)))
	pointer.handle(_motion(Vector2(700, 700)))
	pointer.handle(_mouse(Vector2.ZERO, false))
	assert_true(pointer.down)
	assert_eq(pointer.position, Vector2(20, 30))
	pointer.reset()
	pointer.handle(_mouse(Vector2(40, 50)))
	pointer.handle(_touch(1, Vector2(800, 800)))
	assert_eq(pointer.touch_index, -1)
	assert_eq(pointer.position, Vector2(40, 50))


func test_physical_mouse_keeps_working_and_missing_release_is_recovered() -> void:
	pointer.handle(_mouse(Vector2(20, 30)))
	pointer.handle(_motion(Vector2(40, 50)))
	assert_eq(pointer.position, Vector2(40, 50))
	pointer.handle(_mouse(Vector2.ZERO, false))
	assert_false(pointer.down)
	pointer.handle(_mouse(Vector2.ONE))
	pointer.handle(_motion(Vector2(90, 90), false))
	assert_false(pointer.down)


func test_steering_pedals_and_flips_match_in_portrait_and_landscape() -> void:
	for size in [Vector2(1280, 720), Vector2(720, 1280)]:
		var rect := Rect2(Vector2(10, 20), size)
		pointer.reset()
		pointer.handle(_touch(0, rect.position + size * Vector2(0.5, 0.5)))
		assert_eq(pointer.steering(rect), 0.0)
		assert_eq(pointer.pedal(rect), 1.0)
		assert_eq(pointer.flip(rect), 0.0)
		pointer.handle(_drag(0, rect.position + size * Vector2(0.0, 0.1)))
		assert_eq(pointer.steering(rect), -1.0)
		assert_eq(pointer.flip(rect), -1.0)
		pointer.handle(_drag(0, rect.position + size * Vector2(1.0, 0.9)))
		assert_eq(pointer.steering(rect), 1.0)
		assert_eq(pointer.pedal(rect), -1.0)
		assert_eq(pointer.flip(rect), 1.0)
		pointer.handle(_drag(0, rect.position + size * Vector2(2.0, 0.5)))
		assert_eq(pointer.steering(rect), 1.0, "außerhalb des Viewports begrenzt")


func test_invalid_viewport_or_position_does_not_produce_control_input() -> void:
	pointer.handle(_touch(0, Vector2.ONE))
	for rect in [Rect2(), Rect2(0, 0, 100, 0), Rect2(0, 0, -1, 100)]:
		assert_true(is_nan(pointer.steering(rect)))
		assert_eq(pointer.pedal(rect), 0.0)
		assert_eq(pointer.flip(rect), 0.0)
	pointer.handle(_drag(0, Vector2(INF, NAN)))
	assert_true(is_nan(pointer.steering(Rect2(0, 0, 100, 100))))


func test_main_routes_native_touch_and_existing_jump_input() -> void:
	var main := _main()
	var size := main.get_viewport().get_visible_rect().size
	main._unhandled_input(_touch(3, size * Vector2(0.4, 0.1)))
	assert_true(main.pointer_down)
	assert_almost_eq(main.pointer_x, size.x * 0.4, 0.0001)
	assert_eq(main.read_pedals(), 1.0)
	var jumps := Jumps.new(main)
	assert_eq(jumps.flip_input(), -1.0)
	main._unhandled_input(_drag(3, size * Vector2(0.8, 0.9)))
	assert_eq(main.read_pedals(), -1.0)
	assert_eq(jumps.flip_input(), 1.0)
	main._unhandled_input(_touch(3, Vector2.ZERO, false))
	assert_false(main.pointer_down)
	assert_eq(jumps.flip_input(), 0.0)


func test_main_rejects_pointer_input_during_menu_warmup_gameover_and_explosion() -> void:
	var main := _main()
	for property in ["in_menu", "game_over"]:
		main.set(property, true)
		main._unhandled_input(_touch(0, Vector2.ONE))
		assert_false(main.pointer_down)
		main.set(property, false)
	main.warm_done = false
	main._unhandled_input(_touch(0, Vector2.ONE))
	assert_false(main.pointer_down)
	main.warm_done = true
	main.boom_t = 0.0
	main._unhandled_input(_touch(0, Vector2.ONE))
	assert_false(main.pointer_down)


func test_focus_loss_and_mobile_suspension_clear_touch_and_ignore_old_drags() -> void:
	var main := _main()
	for notification in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		main._unhandled_input(_touch(0, Vector2.ONE))
		assert_true(main.pointer_down)
		main._notification(notification)
		assert_false(main.pointer_down)
		main._unhandled_input(_drag(0, Vector2(20, 20)))
		assert_false(main.pointer_down)


func test_pause_and_config_block_touch_until_a_fresh_gesture() -> void:
	var main := _main()
	var hud := PauseHud.new()
	main.add_child(hud)
	main.hud = hud
	main._unhandled_input(_touch(0, Vector2.ONE))
	main.open_pause()
	var released := not main.pointer_down
	main._unhandled_input(_touch(1, Vector2.ONE))
	var blocked := not main.pointer_down
	get_tree().paused = false
	assert_true(released)
	assert_true(blocked)
	main.cfg_ui = CanvasLayer.new()
	main.add_child(main.cfg_ui)
	main._unhandled_input(_touch(0, Vector2.ONE))
	assert_false(main.pointer_down)
	main.cfg_ui = null
	main._unhandled_input(_drag(0, Vector2.ONE))
	assert_false(main.pointer_down)
	main._unhandled_input(_touch(2, Vector2.ONE))
	assert_true(main.pointer_down)


func test_gui_mouse_emulation_is_explicitly_enabled_without_reverse_emulation() -> void:
	assert_true(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"))
	assert_false(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse"))


func test_gui_consumed_touch_does_not_reach_driving_through_the_viewport() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(200, 200)
	viewport.gui_disable_input = false
	add_child_autofree(viewport)
	var main := MainProbe.new()
	viewport.add_child(main)
	main.set_process_unhandled_input(true)
	var blocker := Control.new()
	blocker.size = Vector2(200, 200)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	main.add_child(blocker)
	var received: Array = []
	blocker.gui_input.connect(func(event):
		if event is InputEventScreenTouch:
			received.append(event)
			blocker.accept_event())
	await get_tree().process_frame
	viewport.push_input(_touch(0, Vector2(100, 100)), true)
	assert_eq(received.size(), 1, "Touch erreicht zuerst die GUI")
	assert_false(main.pointer_down)
	blocker.hide()
	viewport.push_input(_touch(1, Vector2(100, 100)), true)
	assert_true(main.pointer_down, "ohne GUI-Sperre erreicht der Touch die Fahrsteuerung")
	viewport.push_input(_touch(1, Vector2.ZERO, false), true)
	assert_false(main.pointer_down)
