class_name TestNhLight
## Tests for NOCTHOLLOW's light on the ground (docs/worlds/nocthollow.md): the answering blooms (NhRipples), your
## way remembered (NhTrail), and the blooms a companion brushes past (NhBrush).


static func run_all() -> int:
	var fails := 0
	print("TestNhLight")
	fails += _test_ripples()
	fails += _test_meeting()
	fails += _test_trail()
	fails += _test_brush()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _ids(arr: Array) -> Array:
	var out: Array = []
	for a in arr:
		out.append(int(a["i"]))
	return out


static func _test_ripples() -> int:
	var fails := 0
	# a row of blooms 60 px apart, and one far away
	var pts: Array = [Vector2(0, 0), Vector2(60, 0), Vector2(120, 0), Vector2(180, 0), Vector2(240, 0), Vector2(2000, 0)]
	var r := NhRipples.from_points(pts, 190.0, 120.0, 0.9, 80.0)
	var s := r.start(0, 10.0)
	fails += _ok(int(s["count"]) == 3 and not bool(s["gold"]), "a touch at the end of the row: three answer, within reach")
	fails += _ok(r.due(10.4).is_empty(), "nothing yet: the light takes a while to run")
	fails += _ok(_ids(r.due(10.51)) == [1], "60 px off answers after half a second")
	fails += _ok(_ids(r.due(11.6)) == [2, 3], "then the next, then the next, in order")
	fails += _ok(r.due(30.0).is_empty() and r.pending() == 0, "and no further than its reach")
	var s2 := r.start(5, 40.0)
	fails += _ok(int(s2["count"]) == 0, "a bloom on its own has no one to answer it")
	fails += _ok(int(r.start(-1, 0.0)["count"]) == 0 and int(r.start(99, 0.0)["count"]) == 0, "no such bloom, nothing")
	var short := r.start(2, 50.0, 70.0)
	fails += _ok(int(short["count"]) == 2, "a companion's brush answers only a little way")
	return fails


static func _test_meeting() -> int:
	var fails := 0
	# two people touch blooms 240 px apart at the same moment; their answers meet in the middle
	var pts: Array = [Vector2(0, 0), Vector2(60, 0), Vector2(120, 0), Vector2(180, 0), Vector2(240, 0)]
	var r := NhRipples.from_points(pts, 190.0, 120.0, 0.9, 80.0)
	r.start(0, 0.0)
	r.start(4, 0.2)
	var all := r.due(5.0)
	var gold := {}
	for a in all:
		if bool(a["gold"]):
			gold[int(a["i"])] = true
	fails += _ok(gold.has(2), "the middle bloom, reached from both sides at nearly once, turns gold")
	fails += _ok(not gold.has(0) and not gold.has(4), "the touched blooms themselves don't (the other's light reached them too late)")
	# one person's light alone never turns anything gold, however often
	var r2 := NhRipples.from_points(pts, 190.0, 120.0, 0.9, 80.0)
	r2.start(0, 0.0)
	r2.start(0, 0.1)
	var any := false
	for a in r2.due(5.0):
		any = any or bool(a["gold"])
	fails += _ok(not any, "the same bloom touched twice: no gold")
	# two blooms side by side are one place, not two
	var r3 := NhRipples.from_points([Vector2(0, 0), Vector2(30, 0), Vector2(90, 0)], 190.0, 120.0, 0.9, 80.0)
	r3.start(0, 0.0)
	r3.start(1, 0.05)
	any = false
	for a in r3.due(5.0):
		any = any or bool(a["gold"])
	fails += _ok(not any, "two blooms close together count as one place")
	# answers too far apart in time don't meet
	var r4 := NhRipples.from_points(pts, 190.0, 120.0, 0.9, 80.0)
	r4.start(0, 0.0)
	r4.due(3.0)
	r4.start(4, 3.0)
	any = false
	for a in r4.due(9.0):
		any = any or bool(a["gold"])
	fails += _ok(not any, "seconds apart, they pass without meeting")
	return fails


static func _test_trail() -> int:
	var fails := 0
	var t := NhTrail.new(20.0, 5)
	fails += _ok(t.add(Vector2(0, 0)) and not t.add(Vector2(10, 0)), "a point, then not another until you've gone 20 px")
	for x in [20, 40, 60, 80, 100]:
		t.add(Vector2(x, 0))
	fails += _ok(t.size() == 5 and t.points[0] == Vector2(20, 0), "only the last five are kept")
	fails += _ok(is_equal_approx(t.arrival(4, 100.0), 0.0) and is_equal_approx(t.arrival(0, 100.0), 0.8), "the light starts at your feet and runs back")
	fails += _ok(t.glow(0, 0.5, 100.0, 4.0) == 0.0, "the oldest is dark until it's reached")
	fails += _ok(is_equal_approx(t.glow(0, 0.925, 100.0, 4.0), 0.5), "then it blooms")
	fails += _ok(is_equal_approx(t.glow(4, 0.25, 100.0, 4.0), 1.0), "at full")
	fails += _ok(t.glow(4, 4.3, 100.0, 4.0) == 0.0 and t.glow(9, 1.0, 100.0, 4.0) == 0.0, "and fades out")
	fails += _ok(is_equal_approx(t.duration(100.0, 4.0), 5.05), "the whole way takes reach + bloom + fade")
	return fails


static func _test_brush() -> int:
	var fails := 0
	var pts: Array = [Vector2(0, 0), Vector2(8, 0), Vector2(30, 0), Vector2(63, 0), Vector2(66, 2), Vector2(-500, 900)]
	var b := NhBrush.from_points(pts, 12.0, 25.0)
	fails += _ok(b.size() == 6, "six blooms")
	fails += _ok(b.touch(Vector2(4, 0), 0.0) == [0, 1], "a companion brushes the two blooms it passes")
	fails += _ok(b.touch(Vector2(4, 0), 1.0).is_empty(), "...and not again while they rest")
	fails += _ok(b.touch(Vector2(64, 1), 1.0) == [3, 4], "blooms either side of a grid line are both found")
	fails += _ok(b.touch(Vector2(4, 0), 26.0) == [0, 1], "rested, they light again")
	fails += _ok(b.touch(Vector2(200, 200), 30.0).is_empty(), "nothing out in the open")
	fails += _ok(NhBrush.from_points([], 12.0, 25.0).touch(Vector2.ZERO, 0.0).is_empty(), "no blooms, nothing to brush")
	return fails
