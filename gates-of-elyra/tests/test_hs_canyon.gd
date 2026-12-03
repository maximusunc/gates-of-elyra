class_name TestHsCanyon
## Tests for HOLLOWSONG's pure rules for living in the canyon (docs/worlds/hollowsong.md): the Long Echo's calendar,
## what the canyon kept answering a call, the harps' chord, the voices given back on the slabs, the swifts and the
## compass (HsCanyon).

const LONG_RULE := { "every": 5, "salt": 41 }


static func run_all() -> int:
	var fails := 0
	print("TestHsCanyon")
	fails += _test_long_echo()
	fails += _test_kept()
	fails += _test_singing()
	fails += _test_together()
	fails += _test_recall()
	fails += _test_swifts()
	fails += _test_compass()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_long_echo() -> int:
	var fails := 0
	var every_block := true
	var agrees := true
	for block in range(4000, 4030):
		var n := 0
		for k in 5:
			var day := block * 5 + k
			if HsCanyon.long_echo(day, LONG_RULE):
				n += 1
			if HsCanyon.long_echo(day, LONG_RULE) != (DayClock.occasional(day, 5, 1, 41) >= 0):
				agrees = false
		if n != 1:
			every_block = false
	fails += _ok(every_block, "exactly one Long Echo day in each block of five")
	fails += _ok(agrees, "the Long Echo is DayClock.occasional's calendar")
	fails += _ok(not HsCanyon.long_echo(20000, {}), "no rule, no Long Echo")
	return fails


static func _test_kept() -> int:
	var fails := 0
	var spot := Vector2(100, 0)
	var near := HsCanyon.kept_answer(Vector2(0, 0), spot, 750.0, 600.0)
	var far := HsCanyon.kept_answer(Vector2(-600, 0), spot, 750.0, 600.0)
	fails += _ok(not near.is_empty() and is_equal_approx(float(near["delay"]), 2.0 * 100.0 / 600.0 + HsCanyon.LATE),
		"a call near the kept spot is answered, there and back and a beat late")
	fails += _ok(not far.is_empty() and float(far["strength"]) < float(near["strength"]), "further off, fainter")
	fails += _ok(HsCanyon.kept_answer(Vector2(-800, 0), spot, 750.0, 600.0).is_empty(), "out of hearing, no answer")
	fails += _ok(HsCanyon.kept_answer(Vector2(0, 0), spot, 0.0, 600.0).is_empty(), "no hearing, no answer")
	return fails


static func _test_singing() -> int:
	var fails := 0
	var ids := ["a", "b", "c"]
	fails += _ok(HsCanyon.all_singing({ "a": 200, "b": 300, "c": 150 }, ids, 100), "all three singing")
	fails += _ok(not HsCanyon.all_singing({ "a": 200, "b": 300, "c": 150 }, ids, 160), "one has fallen quiet")
	fails += _ok(not HsCanyon.all_singing({ "a": 200, "b": 300 }, ids, 100), "one never plucked")
	fails += _ok(not HsCanyon.all_singing({}, [], 0), "no harps, no chord")
	return fails


static func _test_together() -> int:
	var fails := 0
	var hums: Array = [{ "by": "a", "t": 1.0 }]
	fails += _ok(HsCanyon.together(hums, 1.5, 3.0) == 1, "one voice is just an echo")
	hums.append({ "by": "a", "t": 2.0 })
	fails += _ok(HsCanyon.together(hums, 2.2, 3.0) == 1, "humming twice yourself is still one voice")
	hums.append({ "by": "b", "t": 3.5 })
	fails += _ok(HsCanyon.together(hums, 3.6, 3.0) == 2, "a friend joining in: two voices, as one")
	fails += _ok(HsCanyon.together(hums, 5.5, 3.0) == 1 and hums.size() == 1, "the old ones drop out of the window")
	fails += _ok(HsCanyon.together(hums, 20.0, 3.0) == 0 and hums.is_empty(), "and in the end the wall is quiet")
	return fails


static func _test_recall() -> int:
	var fails := 0
	var log: Array = []
	for i in 5:
		HsCanyon.remember(log, Vector2(i, 0), "hum", 3)
	fails += _ok(log.size() == 3 and (log[0]["pos"] as Vector2).x == 2.0, "the log keeps the newest few")
	var old := [Vector2(-1, -1), Vector2(-2, -2)]
	var first := HsCanyon.recall(log, old, 0)
	fails += _ok((first["pos"] as Vector2).x == 2.0 and not bool(first["old"]), "this visit's voices first, oldest first")
	var fourth := HsCanyon.recall(log, old, 3)
	fails += _ok(bool(fourth["old"]) and fourth["pos"] == Vector2(-1, -1), "then the old voices")
	fails += _ok(HsCanyon.recall(log, old, 5)["pos"] == log[0]["pos"], "and round again")
	fails += _ok(HsCanyon.recall([], [], 0).is_empty(), "nothing heard, nothing given back")
	fails += _ok(bool(HsCanyon.recall([], old, 0)["old"]), "a quiet visit still gets the old voices")
	return fails


static func _test_swifts() -> int:
	var fails := 0
	var flock := { "center": [100, -50], "radius": [150, 60], "count": 5, "period": 20.0 }
	var inside := true
	var moves := true
	for i in 5:
		for k in 40:
			var p := HsCanyon.swift_at(flock, i, float(k) * 0.7)
			if absf(p.x - 100.0) > 151.0 or absf(p.y + 50.0) > 61.0:
				inside = false
		if HsCanyon.swift_at(flock, i, 1.0).distance_to(HsCanyon.swift_at(flock, i, 1.5)) < 1.0:
			moves = false
	fails += _ok(inside, "swifts stay within their flock's loop")
	fails += _ok(moves, "and keep moving")
	fails += _ok(HsCanyon.swift_at(flock, 2, 7.3) == HsCanyon.swift_at(flock, 2, 7.3), "the same moment, the same place")
	fails += _ok(HsCanyon.swift_at(flock, 0, 3.0).distance_to(HsCanyon.swift_at(flock, 1, 3.0)) > 5.0, "birds are spread out")
	return fails


static func _test_compass() -> int:
	var fails := 0
	fails += _ok(HsCanyon.compass(Vector2.ZERO, Vector2(0, -10)) == "north", "up is north")
	fails += _ok(HsCanyon.compass(Vector2.ZERO, Vector2(10, 10)) == "south-east", "down-right is south-east")
	fails += _ok(HsCanyon.compass(Vector2.ZERO, Vector2(-10, 0)) == "west", "left is west")
	fails += _ok(HsCanyon.compass(Vector2.ZERO, Vector2.ZERO) == "", "here is nowhere")
	return fails
