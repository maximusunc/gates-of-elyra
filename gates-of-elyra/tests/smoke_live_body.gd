extends SceneTree
## Headless smoke test for the companion DRAWN LIVE (LiveBody): the real World scene, with the player's own companion
## posed from its 3D model instead of its sheet. Nothing can be drawn here, so it checks the wiring:
##   * it's drawn as the config says unless the Developer switch says otherwise, and only Developer mode has it in the menu, where
##     either choice is kept for the next world;
##   * as a fox it's drawn live, its head (and what hangs over it) where the pose has it, its feet on the origin;
##   * a shape with no model, a world that remakes everyone (bricks, scratchboard, ink...) and a friend's companion keep
##     their sheets;
##   * lying down, falling asleep and a welcomed pet reach its pose, and a pose never moves it;
##   * things that draw its sheet elsewhere (a shadow puppet) still get the sheet;
##   * and so do you, on a machine that turns out not to be able to draw it.
## The poses are unit-tested in tests/test_live_pose.gd; the pictures are checked by tools/rig3d/check_live.py.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_live_body.gd

const VALE_ID := "5407e5ee-0000-4000-8000-000000000001"
const FIXTURE := "res://tests/world_fixtures/vale.json"

var _world: Node
var _frames := 0
var _at := 0
var _wait := 0.0               # seconds before the next step (frames go by at any speed here)
var _fails := 0
var _c: CompanionView
var _was := Vector2.ZERO
var _was_dev := false
var _was_drawn := ""
var _dev: Node


func _process(delta: float) -> bool:
	_frames += 1
	if _world == null:
		LiveBody.in_tests = true
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_dev = root.get_node("/root/DevMode")
		_was_dev = _dev.on
		_was_drawn = _dev.companion_drawn
		_dev.allowed = true
		_dev.on = false   # set aside, not saved
		_dev.companion_drawn = "sheet"
		net.prime_world_spec(VALE_ID, WorldData.load_json(FIXTURE))
		router.current_world = VALE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", VALE_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_c = _world._companion
	_wait -= delta
	if _wait > 0.0:
		return false
	_at += 1
	_wait = 0.1
	match _at:
		1:
			_check(_c.is_live_body() == _c.live_body_by_default(), "drawn the way the config says, whatever was once chosen in Developer mode")
			_c._cfg["live_body"]["enabled"] = true   # (it's off for now, until the new fox's poses are tuned: try it switched on)
			_world._draw_companion_as_chosen()
			_check(_c.is_live_body(), "switched on, that's how it's drawn")
			_check(not _offered(), "and nothing about it in the menu")
			_c.instruct_form("fox", 1)
			_c.postpone_form_drift(1000.0)
			_check(_c.anchor("feet") == Vector2.ZERO, "standing on the origin")
		2:
			_check(_c._drawn_live() and _c._live._rig._coat == 1, "a fox is drawn live, in its own coat")
			var top := _c.anchor("top").y
			_check(top < -14.0 and top > -34.0, "its head is where the pose has it (%.1f)" % top)
			_check(absf(_c._head_y(-18.0) - (top + 3.0)) < 0.01, "and a heart sits just over it")
			_check(_c.reflection_pose()["tex"] == _c._live.texture(), "the lake shows the same picture")
			_check(_c.form_sheet_info()["sheet"] == _c._form_sheet, "a shadow puppet still gets the sheet")
			_was = _c.position
			_c.velocity = Vector2.ZERO
			_c._brain.get_self().bond = 1.0
			_c.set_resting(true)
			_wait = 2.0
		3:
			_check(_c._live.debug_state()["posture"] == "lying", "told to rest, it lies down (%s)" % _c._live.debug_state()["posture"])
			_check(_c.position.distance_to(_was) < 8.0, "where it was: a pose never moves it")
			_check(_c.anchor("top").y > -22.0, "its head is down there with it (%.1f)" % _c.anchor("top").y)
			_c.set_asleep(true)
			_wait = 0.4
		4:
			_check(_c._live._pose.dials[LivePose.SHUT] == 1.0, "asleep, its eyes are shut")
			_c.set_asleep(false)
			_c.set_resting(false)
			_wait = 0.4
		5:
			_check(_c._live._pose.dials[LivePose.SHUT] == 0.0, "and open again")
			_c._apply_reactions(["love"])
			_c._hold_live("pet")
			_check(_c._live._pose._bliss > 0.0 and _c._live._pose._wary == 0.0, "a pet it welcomed is felt as one")
			_c.set_meta("brick_cell", 2)
			_check(not _c._drawn_live(), "in a world made of bricks it's its sheet that's rebuilt")
			_c.remove_meta("brick_cell")
			_c.set_meta("redrawn_in", "ink")
			_check(not _c._drawn_live() and _c.reflection_pose()["tex"] == _c._form_tex, "in a world that redraws everyone, its sheet that's redrawn")
			_c.remove_meta("redrawn_in")
			_c.instruct_form("cat", 0)
			_check(not _c._drawn_live() and _c.is_live_body(), "a cat has no model yet: its sheet")
			_check(_c.reflection_pose()["tex"] == _c._form_tex, "all the way through")
			_c.instruct_form("fox", 0)
		6:
			_check(_c._drawn_live() and _c._live._rig._coat == 0, "a fox again, live again")
			var friend := (load("res://scenes/companion.tscn") as PackedScene).instantiate() as CompanionView
			friend.set_remote()
			_world.add_child(friend)
			friend.apply_remote_form("fox", 0)
			friend.set_live_body(true)
			_check(not friend.is_live_body(), "a friend's companion keeps its sheet")
			friend.queue_free()
			_dev.on = true
			_check(_offered(), "Developer mode offers its sheet")
			_choose_in_menu("sheet")
			_check(not _c.is_live_body() and not _c._drawn_live(), "choosing it there puts it on its sheet")
			_check(_c.anchor("top") == CharacterAnchors.of_animal(_c._form_sheet, "top"), "anchors and all")
			_world._draw_companion_as_chosen()
			_check(not _c.is_live_body(), "and there it stays in the next world")
			_choose_in_menu("live")
			_world._draw_companion_as_chosen()
			_check(_c.is_live_body(), "until it's chosen again")
			_choose_in_menu("sheet")
			_dev.on = false
			_world._on_dev_mode_changed(false)
			_check(_c.is_live_body(), "leaving Developer mode, it's the game's own way again")
			_c._live.gave_up.emit()
			_check(not _c.is_live_body() and not _c._drawn_live(), "a machine that can't draw it draws its sheet")
		7:
			_dev.on = _was_dev
			_dev.companion_drawn = _was_drawn
			print("smoke_live_body: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
			quit(_fails)
			return true
	return false


func _offered() -> bool:
	return _world._gather_gear_items().any(func(i: Dictionary) -> bool: return i["id"] == "live_body")


## Tap it in the menu, where this is what it offers. (What it would remember is set beforehand, so that nothing's written to
## your settings.)
func _choose_in_menu(how: String) -> void:
	_dev.companion_drawn = how
	_world._on_gear_item("live_body")


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	if not cond:
		_fails += 1
