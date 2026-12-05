class_name TestMzMaze
## Tests for LIVING IN THE MAZE's own rules (MzMaze, docs/worlds/maze.md). The CAN_CLIP vectors are shared with the
## server's twin (server/test/maze_living_test.exs, Server.Worlds.Maze.can_clip?/3): keep them equal.

const LIFE := 72000000
const FRESH := 14400000
## [left_ms, can clip?]: shared with the server.
const CAN_CLIP := [[0, true], [-5, true], [LIFE, false], [LIFE - FRESH + 1, false], [LIFE - FRESH, true], [1000, true]]


static func run_all() -> int:
	var fails := 0
	print("TestMzMaze")
	fails += _test_topiary()
	fails += _test_week()
	fails += _test_twine()
	fails += _test_mount()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_topiary() -> int:
	var f := 0
	f += _ok(MzMaze.topiary_stage(0, LIFE, FRESH) == MzMaze.Stage.OVERGROWN, "no clipping: an overgrown block")
	f += _ok(MzMaze.topiary_stage(LIFE, LIFE, FRESH) == MzMaze.Stage.CRISP, "just clipped: crisp")
	f += _ok(MzMaze.topiary_stage(LIFE - FRESH, LIFE, FRESH) == MzMaze.Stage.SOFT, "after its fresh hours: soft")
	f += _ok(MzMaze.topiary_stage(int(LIFE * 0.39), LIFE, FRESH) == MzMaze.Stage.SHAGGY, "most of the way: shaggy")
	for v in CAN_CLIP:
		f += _ok(MzMaze.can_clip(int(v[0]), LIFE, FRESH) == bool(v[1]), "can clip with %d left: %s (shared vector)" % [v[0], v[1]])
	var shapes := ["cat", "fox", "rabbit", "bird", "wolf"]
	f += _ok(MzMaze.shape_for("wolf", shapes, "cat") == "wolf", "the companion's own animal")
	f += _ok(MzMaze.shape_for("", shapes, "cat") == "cat", "no form worn: the fallback")
	return f


static func _test_week() -> int:
	var f := 0
	f += _ok(MzMaze.week_stage(20790, 3) == posmod(20793, 7), "the week turns with the UTC day")
	var seen := {}
	for d in 7:
		seen[MzMaze.week_stage(20790 + d, 3)] = true
	f += _ok(seen.size() == 7, "every stage once a week")
	var empty := true
	for s in 200:
		if MzMaze.sprig_frame(s, 0) != -1:
			empty = false
	f += _ok(empty, "clipping day: nothing pokes out of the hedges")
	var counts := []
	for st in 7:
		var n := 0
		var flowers := 0
		for s in 600:
			var fr := MzMaze.sprig_frame(s, st)
			if fr >= 0:
				n += 1
			if fr >= MzMaze.HONEY_BUD:
				flowers += 1
		counts.append([n, flowers])
	var growing := true
	for st in range(1, 7):
		if counts[st][0] < counts[st - 1][0]:
			growing = false
	f += _ok(growing and counts[6][0] == 600, "more grows every day, and by the end of the week every spot")
	f += _ok(counts[3][1] == 0 and counts[4][1] > 0 and counts[5][1] > counts[4][1] / 2, "flowers from the fourth day on")
	f += _ok(MzMaze.sprig_frame(77, 5) == MzMaze.sprig_frame(77, 5), "the same on every screen")
	f += _ok(not MzMaze.flowering(3) and MzMaze.flowering(4), "flowering from day four")
	return f


static func _test_twine() -> int:
	var f := 0
	var pts := [
		{ "by": "a", "seq": 2, "x": 20, "y": 0 },
		{ "by": "a", "seq": 0, "x": 0, "y": 0, "b": true },
		{ "by": "a", "seq": 1, "x": 10, "y": 0 },
		{ "by": "a", "seq": 3, "x": 50, "y": 50, "b": true },
		{ "by": "a", "seq": 4, "x": 60, "y": 50 },
		{ "by": "b", "seq": 7, "x": 5, "y": 5 },
	]
	var s := MzMaze.strands(pts)
	f += _ok((s["a"] as Array).size() == 2, "a fresh end starts a new strand")
	f += _ok((s["a"][0] as PackedVector2Array) == PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(20, 0)]), "in the order laid")
	f += _ok((s["b"] as Array).size() == 1 and (s["b"][0] as PackedVector2Array).size() == 1, "each person's own")
	return f


static func _test_mount() -> int:
	var f := 0
	f += _ok(MzMaze.on_mount(Vector2(100, -96), Vector2(100, -98), 26.0), "on the top")
	f += _ok(not MzMaze.on_mount(Vector2(100, -40), Vector2(100, -98), 26.0), "at its foot is not")
	var peers := [{ "id": "near_heart", "pos": Vector2(20, 30) }, { "id": "lost", "pos": Vector2(400, -300) },
		{ "id": "far", "pos": Vector2(-800, 800) }]
	f += _ok(MzMaze.fetch_target(Vector2(100, -98), Vector2.ZERO, 150.0, peers) == "lost", "the nearest one still lost")
	f += _ok(MzMaze.fetch_target(Vector2(100, -98), Vector2.ZERO, 150.0, [peers[0]]) == "", "nobody lost")
	return f
