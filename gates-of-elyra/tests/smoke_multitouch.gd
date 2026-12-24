extends SceneTree
## Headless check that the HUD answers ANY finger, not just the first: on a phone the joystick holds the first
## finger, and Godot only turns that one into mouse clicks, so buttons that listened for clicks ignored the other
## thumb (see TapInput). Drives real touches through the viewport onto the Vale's HUD:
## - with a thumb on the joystick, a second finger presses Use, picks a hotbar slot, and pets the companion;
## - the mouse twin Godot makes of a first finger is swallowed, never counted as a second tap;
## - a real mouse click still works.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_multitouch.gd

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _used := 0
var _slots: Array = []
var _pets := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(router.VALE_ID, WorldData.load_json("res://tests/world_fixtures/vale.json"))
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", router.VALE_ID)
		net.leave()   # no server here: drop the gate's connect attempt, or its failing pauses the world again
		paused = false
		return false
	if _frames < 6:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			# Headless has no touchscreen, so the stick starts inert (desktop mode): wake it as on a phone. And the
			# connection gate covers the screen until a server answers; there is none here.
			_world._joystick._use_mouse = false
			_world._joystick.visible = true
			_world._joystick.enabled = true
			_world.get_node("UI/Lobby").visible = false
			_world._use_button.used.connect(func() -> void: _used += 1)
			_world._hotbar.slot_selected.connect(func(i: int) -> void: _slots.append(i))
		2:
			_checks()
			return _finish()
	return false


func _checks() -> void:
	# Something in hand, so the Use button shows (it hides with nothing selected).
	_world._use_button.set_item("rod", "rod", Color.WHITE)
	var use_c: Control = _world._use_button._button
	var use_at := use_c.get_global_rect().get_center()
	# A thumb down on the joystick (bottom-left), and held.
	var stick_at := Vector2(60, root.get_visible_rect().size.y - 60)
	_touch(0, stick_at, true)
	_check(_world._joystick._active, "a thumb on the joystick holds it")

	# A second finger on Use.
	_touch(1, use_at, true)
	_touch(1, use_at, false)
	_check(_used == 1, "with the stick held, a second finger presses Use (%d)" % _used)

	# A second finger on the first hotbar slot.
	var bar: Control = _world._hotbar._bar
	var slot_at: Vector2 = bar.get_global_rect().position + _world._hotbar._slot_rect(0).get_center()
	_touch(2, slot_at, true)
	_touch(2, slot_at, false)
	_check(_slots == [0], "and picks a slot on the item bar (%s)" % str(_slots))
	_touch(0, stick_at, false)
	# (picking that empty slot put the rod away; take it out again)
	_world._use_button.set_item("rod2", "rod", Color.WHITE)

	# The mouse twin of a first finger: swallowed, not a second press.
	_used = 0
	_touch(0, use_at, true)
	_mouse(use_at, true, InputEvent.DEVICE_ID_EMULATION)
	_mouse(use_at, false, InputEvent.DEVICE_ID_EMULATION)
	_touch(0, use_at, false)
	_check(_used == 1, "one finger is one press, its mouse twin swallowed (%d)" % _used)

	# A real mouse (desktop) still clicks.
	_used = 0
	_mouse(use_at, true, 0)
	_mouse(use_at, false, 0)
	_check(_used == 1, "a real mouse click still presses Use (%d)" % _used)

	# A HUD tile (the companion column's Pet) with a second finger.
	var tile := _find_tile(_world._radial)
	_check(tile != null, "the companion column has a tile")
	if tile != null:
		var fired := [0]
		tile.pressed.connect(func() -> void: fired[0] += 1)
		_touch(0, stick_at, true)
		var at := tile.get_global_rect().get_center()
		_touch(1, at, true)
		_touch(1, at, false)
		_touch(0, stick_at, false)
		_check(fired[0] == 1, "a second finger taps a companion button (%d)" % fired[0])


func _find_tile(n: Node) -> HudTile:
	for c in n.get_children():
		if c is HudTile and (c as Control).is_visible_in_tree():
			return c
		var t := _find_tile(c)
		if t != null:
			return t
	return null


func _touch(index: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	root.push_input(e, true)   # positions are in the viewport's own coordinates, not the window's


func _mouse(at: Vector2, down: bool, device: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = down
	e.device = device
	root.push_input(e, true)   # positions are in the viewport's own coordinates, not the window's


func _check(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1


func _finish() -> bool:
	print("ALL MULTITOUCH CHECKS PASSED" if _fails == 0 else "MULTITOUCH CHECKS FAILED: %d" % _fails)
	quit(_fails)
	return true
