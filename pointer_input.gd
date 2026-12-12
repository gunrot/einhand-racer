extends RefCounted
## Eine aktive Maus- oder Finger-Geste für Lenken, Pedale und Saltos.
## Touch wird nativ verarbeitet; emulierte Mausereignisse bleiben der GUI vorbehalten.

var down := false
var position := Vector2.ZERO
var touch_index := -1


func reset() -> void:
	down = false
	touch_index = -1
	position = Vector2.ZERO


func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.canceled or not event.pressed:
			if down and event.index == touch_index:
				reset()
		elif not down:
			down = true
			touch_index = event.index
			position = event.position
		return true
	if event is InputEventScreenDrag:
		if down and event.index == touch_index:
			position = event.position
		return true
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if touch_index < 0:
			if event.pressed:
				down = true
				position = event.position
			else:
				reset()
		return true
	if event is InputEventMouseMotion and down and touch_index < 0:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			position = event.position
		else:
			reset()   # fehlendes Loslassen nach Verlassen des Fensters auffangen
		return true
	return false


func _valid_rect(rect: Rect2) -> bool:
	return down and position.is_finite() and rect.position.is_finite() and rect.size.is_finite() and rect.size.x > 0.0 and rect.size.y > 0.0


func steering(rect: Rect2) -> float:
	if not _valid_rect(rect):
		return NAN
	return clampf((position.x - rect.position.x) / rect.size.x * 2.0 - 1.0, -1.0, 1.0)


func pedal(rect: Rect2) -> float:
	if not _valid_rect(rect):
		return 0.0
	return -1.0 if position.y > rect.position.y + rect.size.y * 0.75 else 1.0


func flip(rect: Rect2) -> float:
	if not _valid_rect(rect):
		return 0.0
	var y := (position.y - rect.position.y) / rect.size.y
	return -1.0 if y < 0.25 else (1.0 if y > 0.75 else 0.0)
