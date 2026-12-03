class_name TestUrAlmanac
## Tests for Underroot's small rules (UrAlmanac): Lamplight nights, today's door, the glow-worms in the Lantern Room,
## and the nearest lit things.

const LIGHT := { "every": 7, "salt": 61 }
const ROOM := { "base": 0.45, "per_sitter": 0.2, "rise": 14.0, "fall": 40.0, "swell": 0.6, "swell_fall": 4.0 }


static func run_all() -> int:
	var fails := 0
	print("TestUrAlmanac")
	fails += _test_lamplight()
	fails += _test_today_door()
	fails += _test_glow()
	fails += _test_swell()
	fails += _test_nearest()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_lamplight() -> int:
	var f := 0
	var each_block := true
	for b in range(2960, 3060):    # 100 blocks of 7 days
		var lit := 0
		for d in 7:
			if UrAlmanac.lamplight(b * 7 + d, LIGHT):
				lit += 1
		each_block = each_block and lit == 1
	f += _ok(each_block, "exactly one Lamplight night in every seven days")
	var agree := true
	for day in range(20700, 20800):
		var find_live := not DayClock.pick(day, 10, { "mode": "every", "occasional": LIGHT }).is_empty()
		agree = agree and find_live == UrAlmanac.lamplight(day, LIGHT)
	f += _ok(agree, "the windows and the lamplight find agree on every day (the server reads the same rule)")
	f += _ok(not UrAlmanac.lamplight(20750, {}), "no rule, no Lamplight nights")
	return f


static func _test_today_door() -> int:
	var f := 0
	var rule := { "mode": "shuffle", "per_day": 1, "salt": 53 }
	var seen := {}
	var ok := true
	for day in range(20700, 20710):    # one cycle of ten days: every door once
		var d := UrAlmanac.today_door(day, 10, rule)
		ok = ok and d >= 0 and d < 10 and d == int(DayClock.pick(day, 10, rule)[0])
		seen[d] = true
	f += _ok(ok, "today's door is the daily find's spot")
	f += _ok(seen.size() == 10, "each door's folk are home once in ten days (%d)" % seen.size())
	f += _ok(UrAlmanac.today_door(20700, 0, rule) == -1, "no doors, nobody home")
	return f


static func _test_glow() -> int:
	var f := 0
	f += _ok(UrAlmanac.glow_target(0, ROOM) == 0.0, "nobody sitting: the glow-worms stay in")
	f += _ok(is_equal_approx(UrAlmanac.glow_target(1, ROOM), 0.45), "one sitter: some of them come out")
	f += _ok(UrAlmanac.glow_target(3, ROOM) > UrAlmanac.glow_target(2, ROOM), "more come out the more of you there are")
	f += _ok(UrAlmanac.glow_target(9, ROOM) == 1.0, "...up to all of them")
	var solo := 0.0
	var pair := 0.0
	for i in 50:
		solo = UrAlmanac.glow_step(solo, 1, 0.1, ROOM)
		pair = UrAlmanac.glow_step(pair, 2, 0.1, ROOM)
	f += _ok(solo > 0.3 and solo < 0.45, "they come out slowly (%.2f after 5 s)" % solo)
	f += _ok(pair > solo, "and sooner with company (%.2f)" % pair)
	for i in 300:
		solo = UrAlmanac.glow_step(solo, 1, 0.1, ROOM)
	f += _ok(is_equal_approx(solo, 0.45), "and settle at the target")
	var after := UrAlmanac.glow_step(solo, 0, 10.0, ROOM)
	f += _ok(after < solo and after > 0.0, "everyone stands: they go back in slowly (%.2f)" % after)
	f += _ok(UrAlmanac.glow_step(after, 0, 100.0, ROOM) == 0.0, "and are gone in the end")
	return f


static func _test_swell() -> int:
	var f := 0
	var s := UrAlmanac.swell_hum(0.0, ROOM)
	f += _ok(is_equal_approx(s, 0.6), "a hum swells them")
	f += _ok(UrAlmanac.swell_hum(s, ROOM) == 1.0, "two hums, but never past full")
	f += _ok(UrAlmanac.shown(0.5, s) > 0.5, "a swell shows brighter")
	f += _ok(UrAlmanac.shown(0.0, s) > 0.0, "a hum in the dark draws a few out even before they've come")
	f += _ok(UrAlmanac.shown(0.0, 0.0) == 0.0, "nothing, nothing")
	f += _ok(UrAlmanac.swell_step(s, 10.0, ROOM) == 0.0, "the swell fades")
	return f


static func _test_nearest() -> int:
	var f := 0
	var pts := [Vector2(0, 0), Vector2(100, 0), Vector2(50, 0), Vector2(900, 0)]
	f += _ok(UrAlmanac.nearest(pts, Vector2(40, 0), 200.0, 2) == [2, 0], "nearest first, at most the count")
	f += _ok(UrAlmanac.nearest(pts, Vector2(40, 0), 200.0, 9) == [2, 0, 1], "never past reach")
	f += _ok(UrAlmanac.nearest([], Vector2.ZERO, 200.0, 3) == [], "none to find")
	return f
