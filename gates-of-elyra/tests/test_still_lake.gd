class_name TestStillLake
## Tests for STILLGLASS's small rules for living by the lake (StillLake): the reflected boat (held to the same vectors
## as the server's twin, server/test/stillglass_living_test.exs), a skipped stone's flight, the lake humming back,
## kept nights and the looking stone's view.


static func run_all() -> int:
	var fails := 0
	print("TestStillLake")
	fails += _test_boat()
	fails += _test_boat_pos()
	fails += _test_skip()
	fails += _test_chorus()
	fails += _test_kept()
	fails += _test_view()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


const BOAT := { "moor_s": 150, "cross_s": 110, "offset_s": 37 }


static func _is(s: Dictionary, moored: int, from: int, to: int, t: float) -> bool:
	return int(s["moored"]) == moored and int(s["from"]) == from and int(s["to"]) == to and absf(float(s["t"]) - t) < 0.0001


static func _test_boat() -> int:
	var f := 0
	# the shared vectors (the Elixir twin checks exactly these)
	f += _ok(_is(StillLake.boat_state(0, BOAT), 0, 0, 0, 0.0), "at 0 ms the boat lies at the west post")
	f += _ok(_is(StillLake.boat_state(113000, BOAT), -1, 0, 1, 0.0), "at 113000 it casts off east")
	f += _ok(_is(StillLake.boat_state(168000, BOAT), -1, 0, 1, 0.5), "at 168000 it is half way across")
	f += _ok(_is(StillLake.boat_state(223000, BOAT), 1, 1, 1, 0.0), "at 223000 it lies at the east post")
	f += _ok(_is(StillLake.boat_state(373000, BOAT), -1, 1, 0, 0.0), "at 373000 it casts off west")
	f += _ok(_is(StillLake.boat_state(428000, BOAT), -1, 1, 0, 0.5), "at 428000 it is half way back")
	f += _ok(_is(StillLake.boat_state(-1, BOAT), 0, 0, 0, 0.0), "before the epoch it still keeps time (posmod)")
	f += _ok(_is(StillLake.boat_state(1764720000000, BOAT), -1, 0, 1, 47.0 / 110.0), "a real day: crossing east")
	f += _ok(_is(StillLake.boat_state(1764720123456, BOAT), 1, 1, 1, 0.0), "a real day: in at the east post")
	# moored about 58% of the time, the same for everyone
	var moored := 0
	for s in 520:
		if int(StillLake.boat_state(s * 1000, BOAT)["moored"]) >= 0:
			moored += 1
	f += _ok(moored == 300, "it lies at a post 300 s of every 520 s")
	return f


static func _test_boat_pos() -> int:
	var f := 0
	var route := [Vector2(0, 0), Vector2(100, 0), Vector2(100, 100)]
	var w := StillLake.boat_pos(route, { "moored": 0 })
	f += _ok(w["pos"] == Vector2(0, 0) and not bool(w["moving"]), "moored west: at the route's start, still")
	var e := StillLake.boat_pos(route, { "moored": 1 })
	f += _ok(e["pos"] == Vector2(100, 100), "moored east: at the route's end")
	var half := StillLake.boat_pos(route, { "moored": -1, "from": 0, "to": 1, "t": 0.5 })
	f += _ok((half["pos"] as Vector2).distance_to(Vector2(100, 0)) < 0.01 and float(half["face"]) > 0.0, "half way east: the route's middle, facing east")
	var back := StillLake.boat_pos(route, { "moored": -1, "from": 1, "to": 0, "t": 0.1 })
	f += _ok((back["pos"] as Vector2).y > 90.0 and float(back["face"]) < 0.0, "just cast off west: still near the east end, facing west")
	f += _ok(StillLake.along(route, 0.25).distance_to(Vector2(50, 0)) < 0.01, "along: a quarter of the length")
	return f


static func _test_skip() -> int:
	var f := 0
	var fl := { "first": 70.0, "shrink": 0.8, "height": 0.3, "speed": 200.0, "odd_hops": 3, "odd_step": 40.0, "lift": 14.0 }
	var p := StillLake.skip_path(Vector2.ZERO, Vector2(0, 1), 5, false, fl)
	f += _ok(p.size() == 5, "five hops")
	var shrinking := true
	for i in range(1, p.size()):
		var a: Dictionary = p[i - 1]
		var b: Dictionary = p[i]
		shrinking = shrinking and (b["b"] as Vector2).distance_to(b["a"]) < (a["b"] as Vector2).distance_to(a["a"])
	f += _ok(shrinking, "each hop shorter than the last")
	f += _ok(not bool((p[4] as Dictionary)["ghost"]), "a plain skip has no ghost hops")
	var odd := StillLake.skip_path(Vector2.ZERO, Vector2(0, 1), 5, true, fl)
	f += _ok(odd.size() == 8 and bool((odd[7] as Dictionary)["ghost"]) and not bool((odd[4] as Dictionary)["ghost"]), "odd: three more, the reflection's alone")
	var even := true
	for i in range(5, 8):
		even = even and absf((odd[i]["b"] as Vector2).distance_to(odd[i]["a"]) - 40.0) < 0.01
	f += _ok(even, "the reflection's hops are all the same length (too neat)")
	var s0 := StillLake.skip_at(p, 0.0)
	f += _ok(bool(s0["on"]) and absf(float(s0["height"]) - 14.0) < 0.01, "it starts at the hand's height")
	var t1 := float((p[0] as Dictionary)["t1"])
	var touch := StillLake.skip_at(p, t1 - 0.0001)
	f += _ok(float(touch["height"]) < 0.1, "it touches the water at the end of each hop")
	var mid := StillLake.skip_at(p, (float((p[1] as Dictionary)["t0"]) + float((p[1] as Dictionary)["t1"])) * 0.5)
	f += _ok(float(mid["height"]) > 10.0 and int(mid["seg"]) == 1, "and rises between")
	var end := StillLake.skip_at(p, 99.0)
	f += _ok(not bool(end["on"]) and int(end["seg"]) == 5, "past the end it has sunk")
	f += _ok(absf(StillLake.skip_length(odd) - float((odd[7] as Dictionary)["t1"])) < 0.0001, "skip_length")
	return f


static func _test_chorus() -> int:
	var f := 0
	var hums := [{ "by": "a", "t": 10.0 }, { "by": "a", "t": 11.0 }]
	f += _ok(not StillLake.chorus(hums, 11.5, 5.0, -100.0, 14.0), "one voice twice is not a chorus")
	hums.append({ "by": "b", "t": 13.0 })
	f += _ok(StillLake.chorus(hums, 13.0, 5.0, -100.0, 14.0), "two voices within five seconds: the lake hums back")
	f += _ok(not StillLake.chorus(hums, 13.0, 5.0, 5.0, 14.0), "but not again so soon after its last answer")
	f += _ok(not StillLake.chorus(hums, 20.0, 5.0, -100.0, 14.0), "too far apart: no chorus")
	f += _ok(StillLake.prune_hums(hums, 20.0, 5.0).is_empty(), "old hums are let go")
	f += _ok(StillLake.chorus_voices(hums, 13.0, 5.0) == 2, "voices are counted once each")
	return f


static func _test_kept() -> int:
	var f := 0
	var cfg := { "every": 5, "salt": 23 }
	var each := true
	for block in range(4150, 4170):
		var n := 0
		for i in 5:
			if StillLake.kept_night(block * 5 + i, cfg):
				n += 1
		each = each and n == 1
	f += _ok(each, "exactly one kept night in every block of five days")
	var same := true
	for d in range(20780, 20800):
		same = same and StillLake.kept_night(d, cfg) == (DayClock.occasional(d, 5, 1, 23) >= 0)
	f += _ok(same, "it is the world kit's occasional day")
	f += _ok(not StillLake.kept_night(20790, { "every": 0 }), "switched off with every < 2")
	return f


static func _test_view() -> int:
	var f := 0
	var v0 := StillLake.look_view(Vector2(10, 10), Vector2(0, 100), 0.8, 0.0)
	f += _ok(v0["center"] == Vector2(10, 10) and is_equal_approx(float(v0["zoom"]), 1.0), "no night yet: the usual view")
	var v1 := StillLake.look_view(Vector2(10, 10), Vector2(0, 100), 0.8, 1.0)
	f += _ok(v1["center"] == Vector2(10, 110) and is_equal_approx(float(v1["zoom"]), 0.8), "all the way: out over the water")
	f += _ok(StillLake.ease_toward(0.5, true, 0.25, 1.0) == 0.75 and StillLake.ease_toward(0.1, false, 1.0, 1.0) == 0.0, "ease_toward")
	return f
