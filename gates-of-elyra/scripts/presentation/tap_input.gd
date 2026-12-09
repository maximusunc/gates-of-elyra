class_name TapInput
extends RefCounted
## Reading a tap from a Control's input, so it works with ANY finger.
##
## Why this exists: Godot turns only the FIRST finger on the screen into mouse events
## (`emulate_mouse_from_touch`). On a phone the joystick holds that first finger, so a HUD button that listened
## only for mouse clicks ignored the other thumb: you had to let go of the stick to press Use or Pet. Every
## finger arrives as an InputEventScreenTouch, though, and Godot sends it to the Control under it (and its
## release to the same Control). So a button acts on the touch, and IGNORES the mouse twin Godot makes of the
## first finger (marked with `device == InputEvent.DEVICE_ID_EMULATION`), or one tap would count twice. A real
## mouse (desktop) still clicks as before.


## Where a PRESS happened (a finger down, or a real left-button press), or null if `event` isn't one.
static func press_at(event: InputEvent) -> Variant:
	if event is InputEventScreenTouch and event.pressed:
		return event.position
	if _real_left(event) and event.pressed:
		return event.position
	return null


## Where a RELEASE happened (a finger lifted, or a real left-button release), or null if `event` isn't one.
static func release_at(event: InputEvent) -> Variant:
	if event is InputEventScreenTouch and not event.pressed:
		return event.position
	if _real_left(event) and not event.pressed:
		return event.position
	return null


## The mouse twin of a finger (Godot's emulation): already handled through the touch, so it should only be
## swallowed, never acted on.
static func is_touch_twin(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION


static func _real_left(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
		and event.device != InputEvent.DEVICE_ID_EMULATION
