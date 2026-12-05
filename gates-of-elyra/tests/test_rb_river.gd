class_name TestRbRiver
## Tests for THE RIVERBANK's small rules for living by the river (RbRiver): the current (held to the same vectors as
## the server's twin, server/test/riverbank_living_test.exs), the Wash, stick races and the warm stone.


static func run_all() -> int:
	var fails := 0
	print("TestRbRiver")
	fails += _test_floater_vectors()
	fails += _test_current()
	fails += _test_wash()
	fails += _test_sticks()
	fails += _test_races()
	fails += _test_sun()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _cfg() -> Dictionary:
	var spec := WorldData.load_json("res://tests/world_fixtures/riverbank.json")
	return (spec["riverbank"] as Dictionary)


static func _is(f: Dictionary, kind: int, key: String, lane: float, speed: float, travel: int, spot: int) -> bool:
	return int(f["kind"]) == kind and String(f["key"]) == key and absf(float(f["lane"]) - lane) < 0.001 \
		and absf(float(f["speed"]) - speed) < 0.001 and int(f["travel_ms"]) == travel and int(f["spot"]) == spot


static func _test_floater_vectors() -> int:
	var f := 0
	var cur: Dictionary = _cfg()["current"]
	# the shared vectors (the Elixir twin checks exactly these)
	f += _ok(_is(RbRiver.floater(0, cur), 5, "branch", 65.78, 13.396, 207525, 0), "slot 0: a branch on the 66 px line")
	f += _ok(_is(RbRiver.floater(7, cur), 2, "ducks", 64.28, 10.4, 267308, 7), "slot 7: ducks, slow")
	f += _ok(_is(RbRiver.floater(44000000, cur), 5, "branch", 74.66, 10.376, 267926, 0), "slot 44000000: a branch")
	f += _ok(_is(RbRiver.floater(44000123, cur), 8, "float", 98.24, 13.08, 212538, 3), "slot 44000123: a red float")
	# windfall days: about one in six, never announced, the river full of apples (the server checks the same)
	var days: Array = []
	for d in range(20360, 20380):
		if RbRiver.is_windfall(d, cur):
			days.append(d)
	f += _ok(days == [20362, 20369, 20375, 20378], "windfall days: one in each block of six (%s)" % [days])
	f += _ok(String(RbRiver.floater(43981925, cur)["key"]) == "apple", "slot 43981925, on day 20362: an apple")
	var apples := 0
	var plain := 0
	for s in range(43981920, 43982020):
		apples += 1 if String(RbRiver.floater(s, cur)["key"]) == "apple" else 0
	for s in range(44000000, 44000100):
		plain += 1 if String(RbRiver.floater(s, cur)["key"]) == "apple" else 0
	f += _ok(apples > 40 and plain < 30 and apples > plain * 2, "on a windfall day apples are most of what comes down (%d in 100, %d on another day)" % [apples, plain])
	var fl := RbRiver.floater(44000000, cur)
	var p := RbRiver.floater_pos(fl, 44000000 * 40000 + 100000, cur)
	f += _ok(absf(p.x - 1682.4) < 0.01 and absf(p.y - 74.66) < 0.001, "100 s after launch it is at (1682.4, 74.66)")
	f += _ok(RbRiver.floater_pos(fl, 44000000 * 40000 - 1, cur) == Vector2.INF, "not on the river before it's launched")
	f += _ok(RbRiver.floater_pos(fl, int(fl["t_arr"]), cur) == Vector2.INF, "and not once it has reached the Wash")
	return f


static func _test_current() -> int:
	var f := 0
	var cur: Dictionary = _cfg()["current"]
	var now := 1_765_000_000_000
	var live := RbRiver.live_slots(now, cur)
	f += _ok(live.size() >= 5 and live.size() <= 7, "five to seven things on the river at once (%d)" % live.size())
	var west := true
	for s in live:
		var fl := RbRiver.floater(s, cur)
		var a := RbRiver.floater_pos(fl, now, cur)
		var b := RbRiver.floater_pos(fl, now + 1000, cur)
		if b != Vector2.INF and not (b.x < a.x and b.y == a.y):
			west = false
	f += _ok(west, "everything drifts west (downstream), on its own line")
	# every kind turns up, roughly by weight, over a long run
	var seen := {}
	for s in range(1000, 2000):
		seen[String(RbRiver.floater(s, cur)["key"])] = int(seen.get(String(RbRiver.floater(s, cur)["key"]), 0)) + 1
	f += _ok(seen.size() == 9, "all nine kinds come down the river")
	f += _ok(int(seen.get("branch", 0)) > int(seen.get("lily", 0)), "branches are commoner than frogs on lily pads")
	var catchable := 0
	for s in range(1000, 1100):
		if RbRiver.catchable(RbRiver.floater(s, cur), cur):
			catchable += 1
	f += _ok(catchable > 35 and catchable < 70, "about half can be caught (%d in 100)" % catchable)
	var sw := RbRiver.sway(RbRiver.floater(3, cur), now, 3.0)
	f += _ok(absf(sw) <= 3.0, "the sway stays within its amount")
	return f


static func _test_wash() -> int:
	var f := 0
	var cur: Dictionary = _cfg()["current"]
	var spots: Array = (cur["wash"] as Dictionary)["spots"]
	f += _ok(spots.size() * int(cur["period_s"]) >= int((cur["wash"] as Dictionary)["life_s"]), "two things never share a place at the Wash")
	var s := 44000123
	var fl := RbRiver.floater(s, cur)
	f += _ok(not RbRiver.washed(fl, int(fl["t_arr"]) - 1, cur), "not washed up before it arrives")
	f += _ok(RbRiver.washed(fl, int(fl["t_arr"]), cur), "washed up when it arrives")
	f += _ok(not RbRiver.washed(fl, int(fl["t_arr"]) + 360000, cur), "the river takes it back after life_s")
	var lying := RbRiver.washed_slots(int(fl["t_arr"]) + 1000, cur)
	f += _ok(lying.has(s), "washed_slots finds it")
	var used := {}
	var clash := false
	for x in lying:
		var sp := int(RbRiver.floater(x, cur)["spot"])
		clash = clash or used.has(sp)
		used[sp] = true
		f += 0
	f += _ok(not clash, "everything lying there has a place of its own")
	var watch := RbRiver.floater(7, cur)
	f += _ok(not RbRiver.washed(watch, int(watch["t_arr"]) + 10, cur), "ducks swim on: they never wash up")
	return f


static func _test_sticks() -> int:
	var f := 0
	var brook: Dictionary = _cfg()["brook"]
	var run := RbRiver.stick_run(4242, brook)
	f += _ok(float(run["speed"]) > 0.0 and (run["snags"] as Array).size() <= 2, "a stick has a speed and at most two snags")
	var ex := RbRiver.exit_s(run)
	f += _ok(absf(RbRiver.stick_dist(run, ex) - float(run["length"])) < 0.01, "it is at the mouth when it comes out")
	var mono := true
	var last := -1.0
	for i in 60:
		var d := RbRiver.stick_dist(run, float(i) * 0.25)
		mono = mono and d >= last
		last = d
	f += _ok(mono, "it never goes back upstream")
	# a snag holds it still
	var snagged := { "speed": 10.0, "length": 100.0, "snags": [{ "d": 50.0, "s": 2.0 }] }
	f += _ok(RbRiver.stick_dist(snagged, 5.0) == 50.0 and RbRiver.stick_dist(snagged, 6.5) == 50.0, "caught on a stone, it waits")
	f += _ok(RbRiver.stick_dist(snagged, 8.0) == 60.0 and RbRiver.exit_s(snagged) == 12.0, "then goes on")
	var pts := [Vector2(0, 0), Vector2(0, 10), Vector2(10, 10)]
	f += _ok(RbRiver.length(pts) == 20.0 and RbRiver.along(pts, 15.0) == Vector2(5, 10), "along a bent path")
	return f


static func _test_races() -> int:
	var f := 0
	var brook: Dictionary = _cfg()["brook"]
	var sticks := [{ "at": 1000, "seed": 1 }, { "at": 3000, "seed": 2 }, { "at": 20000, "seed": 3 }, { "at": 24000, "seed": 4 }]
	var r := RbRiver.races(sticks, 6.0)
	f += _ok(r.size() == 2 and (r[0] as Array) == [0, 1] and (r[1] as Array) == [2, 3], "sticks dropped together race")
	var a := { "at": 1000, "seed": 1 }
	var b := { "at": 1000, "seed": 1 }
	f += _ok(RbRiver.race_winner([a, b], brook) == 0, "a tie goes to the first dropped")
	var w := RbRiver.race_winner(sticks.slice(0, 2), brook)
	var t0 := 1.0 + RbRiver.exit_s(RbRiver.stick_run(1, brook))
	var t1 := 3.0 + RbRiver.exit_s(RbRiver.stick_run(2, brook))
	f += _ok(w == (0 if t0 <= t1 else 1), "the winner is the first out of the mouth")
	return f


static func _test_sun() -> int:
	var f := 0
	var sun: Dictionary = _cfg()["sun"]
	var n := (sun["stones"] as Array).size()
	f += _ok(RbRiver.warm_stone(0, sun) == 0 and RbRiver.warm_stone(180000, sun) == 1, "the sun moves on a stone every 3 minutes")
	f += _ok(RbRiver.warm_stone(180000 * n, sun) == 0, "and starts again upstream")
	var c := RbRiver.basking_count(5000, sun)
	f += _ok(c >= 2 and c <= 4 and c == RbRiver.basking_count(170000, sun), "two to four salamanders, the same all turn")
	f += _ok(RbRiver.basking_out(0.0, 3, sun) == 0 and RbRiver.basking_out(9.9, 3, sun) == 0, "none while they're shy")
	f += _ok(RbRiver.basking_out(10.0, 3, sun) == 1 and RbRiver.basking_out(12.6, 3, sun) == 2, "then one by one")
	f += _ok(RbRiver.basking_out(100.0, 3, sun) == 3, "never more than came")
	return f
