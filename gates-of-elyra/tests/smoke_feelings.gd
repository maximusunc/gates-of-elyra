extends SceneTree
## Headless smoke test for the EMOTIONAL CORE's wiring (M-1): in the real World scene the companion's
## feelings reach its body, its debug readout and its friends. Checks:
##   * the readout carries how it feels;
##   * a mood shows in how the body carries itself (posture, spring), and not at all when neutral;
##   * coming back to it after being apart is felt, and the body hops;
##   * its mood goes out to friends as three numbers, when it has really moved;
##   * a friend's puppet carries itself by the numbers it is sent, and ignores junk.
## The rules themselves are unit-tested in tests/test_companion_feelings.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_feelings.gd

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _cues: Array = []
var _relayed := 0
var _apart_from := -1


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(LINGERLONG_ID, WorldData.load_json(FIXTURE))
		router.current_world = LINGERLONG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", LINGERLONG_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	var c = _world._companion
	var s: CompanionSelf = c._brain.get_self()
	var f: CompanionFeelings = s.feelings
	_step += 1
	if _step == 2:
		c.reacted.connect(func(cue: String) -> void: _cues.append(cue))
		c.mood_changed.connect(func() -> void: _relayed += 1)
		c.position = _world._player.position + Vector2(40, 0)
		s.bond = 1.0
		s.met = true
		_check(f.enabled(), "the emotional core is on")
		var d: Dictionary = c.debug_state()
		_check(d.get("feelings", {}).has("mood") and d["feelings"].has("feeling"), "the debug readout carries how it feels")
		f.mood = Vector3.ZERO
		f._felt = Vector2.ZERO
		c._lift = Vector3.ZERO
		c._carry_t = 1.0
	elif _step == 4:
		_check(float(c._carry["spring"]) == 0.0 and absf(float(c._carry["posture"])) < 0.02, "in its ordinary mood the body carries itself as it always did")
		f.mood = Vector3(0.5, 0.3, 0.0)
	elif _step == 60:
		_check(float(c._carry["spring"]) > 0.5 and float(c._carry["posture"]) > 0.005, "a good mood reaches the body: a spring in its step, a little taller (spring %.1f px, posture %+.3f)" % [float(c._carry["spring"]), float(c._carry["posture"])])
		var p: Array = c.mood_payload()
		_check(p.size() == 3 and absf(float(p[0]) - f.mood.x) < 0.02, "its mood goes out as three plain numbers")
		c._sent_mood_t = 999.0
		c._carry_t = 1.0
	elif _step == 63:
		_check(_relayed == 1, "friends are told when its mood has really moved (%d)" % _relayed)
		c._sent_mood_t = 999.0
		c._carry_t = 1.0
	elif _step == 66:
		_check(_relayed == 1, "and not again while it hasn't")
		var ident: Dictionary = _world._presence_dir._local_identity()
		_check(ident.get("companion_mood") is Array and (ident["companion_mood"] as Array).size() == 3, "the mood rides the identity packet")
		# A friend's puppet.
		var rc := CompanionView.new()
		rc.set_remote()
		_world.add_child(rc)
		rc.apply_remote_mood([0.5, 0.3, 0.0])
		var glad := float(rc._carry["spring"])
		rc.apply_remote_mood([9.0, -9.0, "x"])
		rc.apply_remote_mood("nonsense")
		rc.apply_remote_mood([1.0, 2.0])
		_check(glad > 0.5 and float(rc._carry["spring"]) == glad, "a friend's puppet carries itself by the numbers sent, and ignores junk")
		rc.apply_remote_mood([99.0, 99.0, -99.0])
		_check(float(rc._carry["pace"]) <= 1.15 and float(rc._carry["follow"]) >= 0.6, "and wild numbers stay in bounds")
		rc.queue_free()
		# Now go off, well apart from it, and stay there a while.
		f.mood = Vector3.ZERO
		_cues.clear()
		c._brain._apart_t = 30.0
		_apart_from = _step
		c.position = _world._player.position + Vector2(40, 0)
	elif _apart_from >= 0 and _step == _apart_from + 4:
		_check(_cues.has("hop") and f.feeling == "glad", "coming back to it after being apart is felt (%s), and the body hops" % f.feeling)
		return _finish()
	return false


func _finish() -> bool:
	if _fails == 0:
		print("ALL FEELINGS SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("FEELINGS SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
