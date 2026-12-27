extends SceneTree
## Headless check of two pre-playtest fixes, on the real World scene (the Vale):
## - The hint pill above the item bar fades by itself once it has been up long enough to read (a line used to
##   stay forever once the opening fade had been cancelled), while a STICKY line stays until replaced.
## - The developer tools answer only in Developer mode: P (the inside view), F3 (the debug readout) and their
##   menu items; switching Developer mode off puts them away.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_hint_and_dev_keys.gd

var _world: Node
var _frames := 0


func _build() -> void:
	var router := root.get_node("/root/WorldRouter")
	var net := root.get_node("/root/Net")
	net.prime_world_spec(router.VALE_ID, WorldData.load_json("res://tests/world_fixtures/vale.json"))
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	net.emit_signal("world_spec_unchanged", router.VALE_ID)
	paused = false


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		_build()
		return false
	if _frames < 5:
		return false
	quit(_run())
	return true


func _run() -> int:
	var fails := 0
	var w = _world
	var dev := root.get_node("/root/DevMode")
	var store := root.get_node("/root/SaveStore")
	var saved: Dictionary = store.load_json(dev.SETTINGS_PATH)
	var was_on: bool = dev.on

	# ---------------------------------------------------------------- the hint pill
	var hint: Label = w._hint
	w.show_hint("You examine a mossy stone. Your companion perks up.")
	fails += _ok(is_equal_approx(hint.modulate.a, 1.0), "a hint shows at full opacity")
	fails += _ok(w._hint_hold > 0.0, "and starts its reading clock (%.1f s)" % w._hint_hold)
	w._tick_hint(w._hint_hold * 0.5)
	w.show_hint("You examine a mossy stone. Your companion perks up.")
	var full: float = w._hint_hold
	fails += _ok(is_equal_approx(full, w._hint_hold_for(hint.text)), "saying it again restarts its clock")
	w._tick_hint(full + 0.1)
	fails += _ok(w._intro_tween != null and w._intro_tween.is_valid(), "once the time is up, it fades")
	w._intro_tween.custom_step(5.0)
	fails += _ok(is_zero_approx(hint.modulate.a), "and is gone")
	fails += _ok(hint.text != "", "(its words kept, only hidden)")

	var long_line := "word ".repeat(80)
	fails += _ok(w._hint_hold_for(long_line) > w._hint_hold_for("Hi."), "a long line is given longer to read")
	fails += _ok(w._hint_hold_for(long_line) <= w.HINT_HOLD_MAX, "but never more than %.0f s" % w.HINT_HOLD_MAX)

	w.show_hint("Lost touch for a moment. Reconnecting…", w.HINT_STICKY)
	w._tick_hint(120.0)
	fails += _ok(is_equal_approx(hint.modulate.a, 1.0), "a sticky line stays up")
	w.show_hint("Back in touch.", 1.5)
	w._tick_hint(1.6)
	w._intro_tween.custom_step(5.0)
	fails += _ok(is_zero_approx(hint.modulate.a), "until a line that fades replaces it")

	# ---------------------------------------------------------------- the developer tools
	if w._encounter_dir.is_searching():
		print("  NOTE  the companion search is running; the key checks need it met")
	dev.allow(false)
	var nobody := _item_ids(w)
	fails += _ok(not nobody.has("dev_mode") and not nobody.has("new_companion") and not nobody.has("dbg"), "not a developer: the menu has no Developer row")
	dev.allow(true)
	dev.set_on(false)
	var p_before: bool = w._perspective.is_on()
	w._unhandled_input(_key(KEY_P))
	fails += _ok(w._perspective.is_on() == p_before, "Developer mode off: P does nothing")
	w._debug.visible = false
	w._debug._unhandled_key_input(_key(KEY_F3))
	fails += _ok(not w._debug.visible, "Developer mode off: F3 does nothing")
	var ids := _item_ids(w)
	fails += _ok(not ids.has("dbg") and not ids.has("perspective"), "and the menu offers neither")
	fails += _ok(ids.has("dev_mode"), "(the Developer mode switch itself stays)")

	dev.set_on(true)
	ids = _item_ids(w)
	fails += _ok(ids.has("dbg") and ids.has("perspective"), "Developer mode on: the menu offers both")
	w._debug._unhandled_key_input(_key(KEY_F3))
	fails += _ok(w._debug.visible, "F3 opens the debug readout")
	if not w._encounter_dir.is_searching():
		w._unhandled_input(_key(KEY_P))
		fails += _ok(w._perspective.is_on() != p_before, "P switches the inside view")

	dev.set_on(false)
	fails += _ok(not w._debug.visible, "switching Developer mode off closes the readout")
	fails += _ok(w._perspective.is_on() == p_before, "and puts the view back to the world's own")

	store.save_json(dev.SETTINGS_PATH, saved)
	dev.on = was_on
	print("ALL HINT AND DEV KEY CHECKS PASSED" if fails == 0 else "%d HINT/DEV KEY CHECK(S) FAILED" % fails)
	return fails


static func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	e.physical_keycode = code
	return e


static func _item_ids(w) -> Array:
	var out: Array = []
	for it in w._gather_gear_items():
		out.append(String(it.get("id", "")))
	return out


static func _ok(cond: bool, label: String) -> int:
	print("  PASS  " if cond else "  FAIL  ", label)
	return 0 if cond else 1
