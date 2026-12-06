extends SceneTree
## Headless smoke test for the Hedge Maze's "living in the maze" (docs/worlds/maze.md). Loads the real World scene from
## the fixture, swaps the director's sender for a recorder, plays the server's answers to it, and checks every piece:
##   * none of the world kit's furniture (no fire, chimes, lamps, bed, kettle, daily finds or pickups), and the maze's
##     own goal (the heart) still wired;
##   * the twine: at the reel Use says Take the twine and asks the server; its answer puts the end in your hand, walking
##     sends marks, the server's points are drawn as strands, and reaching the heart ties it off and lets go;
##   * the topiary: at a dead end Use says Clip and sends your companion's shape; the server's answer shows it, crisp
##     (not clippable), later soft (clippable again), and an expired one is a block;
##   * the Mount: on its top the view rises and settles back when you step off; with nobody lost there's nothing to
##     fetch, and with a friend out in the maze Use says Fetch and your companion sets off;
##   * the hedge's week: clipped bare on day 0, flowering by day 6, the clock's own day when not forced.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_maze_living.gd

const FIXTURE := "res://tests/world_fixtures/maze.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _wait := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(router.MAZE_ID, _spec)
		router.current_world = router.MAZE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", router.MAZE_ID)
		return false
	paused = false
	if _frames < 8:
		return false
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_kit_checks()
		2:
			_twine_checks()
		3:
			_topiary_checks()
		4:
			_mount_checks()
			_wait = 40   # let the lost friend's puppet be drawn
		5:
			_fetch_checks()
		6:
			_week_checks()
			return _finish()
	return false


func _mz():
	for d in _world._kit_dirs:
		if d.has_method("twine_view"):
			return d
	return null


func _life() -> Dictionary:
	return _spec["mz_life"]


func _stand(p: Vector2) -> void:
	_world._player.position = p
	_world._companion.position = p + Vector2(20, 6)


func _act(mz) -> Dictionary:
	mz._action = mz._work_out_action()
	return mz.place_action()


func _kit_checks() -> void:
	var mz = _mz()
	_check(mz != null, "the Maze's own director is there")
	mz.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	var hang: Dictionary = _spec.get("hangout", {})
	var kit_keys := ["fire", "chimes", "lamps", "garden", "tea", "nooks", "daily", "moon_flowers", "deep_night", "odd_nights"]
	var any := false
	for k in kit_keys:
		any = any or hang.has(k)
	_check(not any and not _spec.has("pickups"), "none of the kit's furniture: no fire, chimes, lamps, bed, kettle, daily finds or pickups")
	_check(_world.get_node_or_null("WorldArt/MzTwine") != null or mz.twine_view() != null, "the twine lies on the ground")
	_check(mz.topiary().size() == (_life()["topiary"]["spots"] as Array).size() and mz.topiary().size() >= 8,
		"a topiary at each of %d dead ends" % mz.topiary().size())
	_check(mz.patches().size() > 4, "the hedge tops are laid out for the week (%d patches)" % mz.patches().size())


func _twine_checks() -> void:
	var mz = _mz()
	var reel := WorldData.to_vec2(_life()["twine"]["reel"])
	_stand(reel + Vector2(16, 0))
	_check(String(_act(mz).get("verb", "")) == "Take the twine", "at the reel, Use says Take the twine")
	_sent.clear()
	mz.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "twine_take", "and asks the server for the end")
	mz._on_world_event("twine_taken", {})
	_check(mz.holding and String(_act(mz).get("verb", "")) == "Let go", "the end is in your hand; the reel offers Let go")
	# the server's points, as it laid them: a strand per person, a fresh end starting a new one
	for i in 5:
		mz._on_world_event("twine", { "by": "me", "name": "Me", "seq": i, "x": reel.x, "y": reel.y - i * 24.0, "c": 1,
			"b": i == 0, "left_ms": 1200000 })
	for i in 3:
		mz._on_world_event("twine", { "by": "wren", "name": "Mossy Wren", "seq": 10 + i, "x": -100.0, "y": 700.0 - i * 24.0,
			"c": 3, "b": i == 0, "left_ms": 1200000 })
	_check(mz.twine_view().point_count() == 8, "every point the server laid is held (%d)" % mz.twine_view().point_count())
	var strands := MzMaze.strands(mz.twine_view().points())
	_check(strands.size() == 2 and (strands["me"] as Array).size() == 1 and (strands["me"][0] as PackedVector2Array).size() == 5,
		"drawn as one strand each")
	_check(mz._name_of("wren") == "Mossy Wren", "a strand knows whose it is")
	# walking with it sends marks (the server decides where; the client only says when)
	_sent.clear()
	_stand(reel + Vector2(0, -60))
	mz.update(0.4)
	mz.update(0.4)
	_check(_sent.any(func(s): return s[0] == "twine_mark"), "walking with it sends a mark")
	# reach the heart holding it: tied off there
	_sent.clear()
	_stand(WorldData.to_vec2(_life()["heart"]["center"]) + Vector2(10, 40))
	mz.update(0.4)
	_check(not mz.holding and _sent.any(func(s): return s[0] == "twine_drop"), "at the heart it's tied off and let go")
	mz._on_world_event("twine_refused", { "reason": "empty" })
	_check(not mz.holding, "an empty reel leaves nothing in your hand")


func _topiary_checks() -> void:
	var mz = _mz()
	var tcfg: Dictionary = _life()["topiary"]
	var s: Dictionary = tcfg["spots"][0]
	var at := WorldData.to_vec2(s["at"])
	var open := WorldData.to_vec2(s["open"])
	_world._companion.instruct_form("fox")
	_stand(at + open * 36)
	var act := _act(mz)
	_check(String(act.get("verb", "")) == "Clip" and int(act.get("n", -1)) == 0, "at a dead end's block, Use says Clip")
	_sent.clear()
	mz.place_use()
	var want := MzMaze.shape_for(_world._companion.current_form_species(), tcfg["shapes"], String(tcfg["fallback"]))
	_check(_sent.size() == 1 and _sent[0][0] == "clip" and int(_sent[0][1]["n"]) == 0 and String(_sent[0][1]["shape"]) == want,
		"and sends the companion's shape (%s)" % want)
	var life := int(float(tcfg["life_s"]) * 1000.0)
	mz._on_world_event("topiary", { "n": 0, "shape": "fox", "by": "me", "name": "Me", "left_ms": life, "life_ms": life })
	var t: Dictionary = mz.topiary()[0]
	var v = t["view"]
	_check(v.shape == "fox" and v.stage == MzMaze.Stage.CRISP, "the server's answer shows a crisp fox")
	_check(String(_act(mz).get("verb", "")) != "Clip" and String(t["entry"]["prompt"]) == "", "crisp, it can't be clipped again")
	mz.debug_shift_ms(int(float(tcfg["fresh_s"]) * 1000.0) + 1000)
	mz._refresh_topiary()
	_check(v.stage == MzMaze.Stage.SOFT and String(_act(mz).get("verb", "")) == "Clip", "hours later it's soft, and Clip again")
	mz._on_world_event("topiary", { "n": 0, "shape": "", "by": "", "name": "", "left_ms": 0, "life_ms": life })
	_check(v.shape == "block", "grown out, it's a block of hedge")


func _mount_checks() -> void:
	var mz = _mz()
	var top := WorldData.to_vec2(_life()["mount"]["top"])
	_stand(top)
	_check(mz.on_mount(), "standing on the Mount's top")
	for i in 8:
		mz.update(0.3)
	_check(mz.view_level() > 0.99, "the view rises over the hedges (%.2f)" % mz.view_level())
	_check(String(_act(mz).get("do", "")) != "fetch", "with nobody lost, there's nobody to fetch")
	# a friend out in the maze
	var pd = _world._presence_dir
	pd._on_peer_joined("lost")
	_net.emit_signal("state_received", "lost", { "p": Vector2(-700, 500), "pf": Vector2.UP, "c": Vector2(-720, 510), "cl": Vector2.UP })


func _fetch_checks() -> void:
	var mz = _mz()
	_net.emit_signal("state_received", "lost", { "p": Vector2(-700, 500), "pf": Vector2.UP, "c": Vector2(-720, 510), "cl": Vector2.UP })
	var act := _act(mz)
	_check(String(act.get("do", "")) == "fetch" and String(act.get("id", "")) == "lost" and String(act.get("verb", "")).begins_with("Fetch"),
		"with a friend out in the maze, Use says %s" % act.get("verb", "(nothing)"))
	_sent.clear()
	mz.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "fetch" and String(_sent[0][1]["to"]) == "lost", "and tells the server who's fetched")
	_check(String(mz.fetching().get("phase", "")) == "going", "your companion sets off down into the maze")
	mz.update(0.1)
	_check(_world._companion.pending_command() == "guide", "it runs its own route (%s)" % _world._companion.pending_command())
	# step down: the view settles back
	_stand(WorldData.to_vec2(_life()["heart"]["center"]) + Vector2(-40, 40))
	for i in 8:
		mz.update(0.3)
	_check(mz.view_level() == 0.0, "stepping down, the view settles back")
	_world._presence_dir._on_peer_left("lost")
	mz.update(0.1)
	_check(mz.fetching().is_empty(), "the friend gone, the fetch ends")


func _week_checks() -> void:
	var mz = _mz()
	mz.force_week(0)
	_check(mz.week_stage() == 0 and _sprigs(mz, 0) == 0, "on day 0 the hedges are clipped bare")
	mz.force_week(2)
	var mid := _sprigs(mz, 2)
	mz.force_week(6)
	var full := _sprigs(mz, 6)
	_check(mid > 0 and full > mid, "shoots by mid-week (%d), more and flowering by its end (%d)" % [mid, full])
	_check(not mz._bloom_points.is_empty(), "the flowers are where the companion's nose finds them")
	mz.force_week(-1)
	var want := MzMaze.week_stage(DayClock.day_of(mz.now_ms()), int(_life()["week"]["salt"]))
	_check(mz.week_stage() == want, "unforced, the week is the clock's own (stage %d)" % want)


func _sprigs(mz, st: int) -> int:
	var n := 0
	for patch in mz.patches():
		for s in patch.spots:
			if MzMaze.sprig_frame(int(s["seed"]), st) >= 0:
				n += 1
	return n


func _finish() -> bool:
	if _fails == 0:
		print("ALL MAZE LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("MAZE LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
