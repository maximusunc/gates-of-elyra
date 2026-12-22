extends SceneTree
## Headless smoke test for WAYS OF ITS OWN (L-12) in the real World scene (Dozewood). Checks:
##   * a companion has its five habits from the moment it appears, they are in its save, and a save from before there
##     were any finds the same ones again;
##   * it knows the world's lamps for lamps, and one that says hello to them walks up to one and does;
##   * a Call stops it at once;
##   * one that walks round you when you sit gets to, and then lies down in its own place, before it's settled there.
## The rules themselves are unit-tested in tests/test_companion_ways.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_ways.gd

const DOZEWOOD_ID := "5407e5ee-0000-4000-8000-000000000001"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"
const LAMP := Vector2(-150, 880)

var _world: Node
var _frames := 0
var _stage := ""
var _t := 0.0
var _began := 0.0
var _fails := 0
var _near := INF
var _said_hello := false
var _around := 0.0
var _last_a := 0.0
var _rested_early := false


func _process(delta: float) -> bool:
	_frames += 1
	_t += delta
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json(FIXTURE))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	var c = _world._companion   # untyped: a class that names an autoload can't be named by a --script test
	var player = _world._player
	match _stage:
		"":
			var saved: Dictionary = c.self_dict()
			_check((saved["ways"]["has"] as Array).size() == 5, "it has its five habits as it appears %s" % str(saved["ways"]["has"]))
			var older: Dictionary = JSON.parse_string(JSON.stringify(saved))
			older.erase("ways")
			older["met"] = true
			older["bond"] = 1.0
			c.replace_self(older)
			_check(c.self_dict()["ways"]["has"] == saved["ways"]["has"], "a companion saved before there were any finds the same ones")
			var things = _ways(c).things
			_check(things != null and things.kind_of_id("landing_lamp") == "light", "it knows a lamp for a lamp")
			_ways(c).set_ways(["light_hello"])
			player.position = LAMP + Vector2(10, 70)
			c.position = player.position + Vector2(40, 10)
			Engine.time_scale = 6.0
			_go("lamp")
		"lamp":
			if _ways(c).now() == "light_hello":
				_near = minf(_near, c.position.distance_to(LAMP))
				_said_hello = _said_hello or _near < 34.0
			if _said_hello or _t - _began > 90.0:
				_check(_said_hello, "standing by a lamp with you, it goes up to it (%.0f px) after %.0f s" % [_near, _t - _began])
				_check(c.behavior() == "way", "a thing of its own (%s)" % c.behavior())
				_check(c.debug_state().get("ways", {}).get("says", []) == ["It says hello to lamps."], "and the debug readout says which it has")
				c.issue_command("come")
				_go("called")
		"called":
			if _t - _began > 0.4:
				_check(_ways(c).now() == "" and c.behavior() == "come", "a Call stops it at once (%s)" % c.behavior())
				_go("sit")
				_ways(c).set_ways(["sit_round", "lies_left"])
				var i: int = PlayerView.seats.index_of("fire_log_sw_a")
				player.position = PlayerView.seats.stand_point(i)
				c.position = player.position + Vector2(-50, 20)
				_world._seat_dir.sit_on(i)
		"sit":
			var a: float = (c.position - player.position).angle()
			if _ways(c).engaged():
				_around += angle_difference(_last_a, a) if _last_a != 0.0 else 0.0
				_rested_early = _rested_early or c.is_resting()
			_last_a = a
			if c.is_resting() or _t - _began > 40.0:
				_check(absf(_around) > 4.0, "sit down, and one that walks round you first does (%.1f of 6.3 round)" % absf(_around))
				_check(not _rested_early and c.is_resting(), "and only then settles beside your seat (after %.0f s)" % (_t - _began))
				var at: Vector2 = c.position - player.position
				_check(at.x < -24.0 and at.length() < 60.0 and _t - _began < 16.0, "where it always lies: on your left (%s)" % str(at.round()))
				Engine.time_scale = 1.0
				return _finish()
	return false


func _ways(c) -> CompanionWays:
	return c._brain.get_self().ways


func _go(stage: String) -> void:
	_stage = stage
	_began = _t


func _finish() -> bool:
	if _fails == 0:
		print("ALL WAYS SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("WAYS SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
