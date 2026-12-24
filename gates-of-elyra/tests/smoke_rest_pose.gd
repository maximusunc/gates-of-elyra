extends SceneTree
## Headless smoke test for what a companion does with itself when it isn't going anywhere (RestPose), in the real World:
## your own sits, lies down and sleeps, none of it ever moves it, a friend's does as its owner's updates say, and the lake,
## the shadow puppets, a room painted by light and a world made of bricks each get what they should.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_rest_pose.gd

const VALE_ID := "5407e5ee-0000-4000-8000-000000000001"
const FIXTURE := "res://tests/world_fixtures/vale.json"

var _world: Node
var _net: Node
var _frames := 0
var _at := 0
var _wait := 0.0
var _fails := 0
var _c: CompanionView
var _rc: CompanionView
var _was := Vector2.ZERO


func _process(delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(VALE_ID, WorldData.load_json(FIXTURE))
		router.current_world = VALE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", VALE_ID)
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
			_c._brain.get_self().met = true
			_c.instruct_form("wolf", 1)
			_c.postpone_form_drift(1000.0)
			_c.velocity = Vector2.ZERO
			_was = _c.position
			_check(_c.rest_pose() == "" and _c.anchor("feet") == Vector2.ZERO, "on its feet to begin with")
			_c.set_resting(true)
			_wait = 1.2
		2:
			_check(_c.rest_pose() == "lie", "told to rest, it lies down (%s)" % _c.rest_pose())
			_check(_c.position.distance_to(_was) < 3.0, "where it was: a pose never moves it")
			_check(_c.anchor("feet") == Vector2.ZERO and _c.anchor("top").y > CharacterAnchors.of_animal(_c._form_sheet, "top").y, "on the ground, its head down")
			_check(_c._rest_squash() == 0.0, "drawn lying down, not squashed")
			_check(_c.reflection_pose()["pose"] == "lie", "the lake shows it lying there")
			_check(_c.form_sheet_info()["sheet"] == _c._form_sheet, "a shadow puppet still gets the sheet it stands and walks on")
			_check(_c.debug_state()["pose"] == "lie", "the debug readout says so")
			_c.set_asleep(true)
			_wait = 0.2
		3:
			_check(_c.rest_pose() == "curl", "asleep, it's curled up")
			_c.set_meta("lit_body", 1)
			_check(_c.rest_pose() == "" and _c._rest_squash() < 0.0, "in a room painted by light, which has no such pictures, it sinks a little as before")
			_c.remove_meta("lit_body")
			_c.instruct_form("bird", 0)
			_check(_c.rest_pose() == "curl" and _c._shown_sheet()["pose"] == "curl" and _c._shown_sheet()["frame"] == _c._form_sheet["frame"], "as a bird too")
			_c.set_asleep(false)
			_c.set_resting(false)
			_wait = 0.1
		4:
			_check(_c.rest_pose() == "", "up, it's on its feet")
			_check(_c.show_act("shake") and _c.rest_pose() == "shake", "a small act can be asked of it")
			_c._apply_reactions(["bow"])
			_check(_c.rest_pose() == "stretch" and _c._bow_dip == 0.0, "a bow is the front-down stretch, not a crouch")
			_c.velocity = Vector2(60, 0)
			_c._hold(0.02, {})
			_check(_c.rest_pose() == "", "setting off, it's on its feet that instant")
			# a friend's
			_rc = (load("res://scenes/companion.tscn") as PackedScene).instantiate() as CompanionView
			_rc.set_remote()
			_world.add_child(_rc)
			_rc.apply_remote_form("cat", 2)
			_rc.set_remote_state(Vector2(300, 300), Vector2.LEFT)
			_rc.apply_remote_pose(RestPose.code_of("sit"))
			_wait = 0.3
		5:
			_check(_rc.rest_pose() == "sit" and _rc.anchor("feet") == Vector2.ZERO, "a friend's companion sits when they say it does")
			_rc.apply_remote_pose("; drop table")
			_wait = 0.1
		6:
			_check(_rc.rest_pose() == "", "and nonsense does nothing")
			# the whole way in: a roster entry from the server, as a bundle
			_net.emit_signal("peer_joined", "pal")
			_net.emit_signal("identity_received", "pal", { "name": "Pal", "companion_form": { "species": "fox", "variant": 1 } })
			var near: Vector2 = _world._player.position + Vector2(40, 0)
			var bundle: Array = _net._decode_states([["pal", near.x, near.y, 0, 1, near.x + 20, near.y, 1, 0, null, 3]], "me")
			_net.emit_signal("state_received", "pal", bundle[0][1])
			_wait = 1.5
		7:
			var pc: CompanionView = _world._presence_dir.peer_companion("pal")
			_check(pc != null and pc.rest_pose() == "curl", "sent with where they are, a friend's is asleep here too (%s)" % (pc.rest_pose() if pc != null else "not drawn"))
			# switched off
			_c._rest_pose = null
			_c.set_resting(true)
			_wait = 3.0
		8:
			_check(_c.rest_pose() == "" and _c._rest_squash() < -0.1, "switched off, it sinks a little as it used to")
			print("smoke_rest_pose: %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
			quit(1 if _fails > 0 else 0)
			return true
	return false


func _check(cond: bool, what: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", what)
	if not cond:
		_fails += 1
