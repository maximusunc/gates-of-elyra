class_name TestSteamAlmanac
## Tests for Steamhollow's clock rules (SteamAlmanac): the mist's odd days, the floating lanterns' drift, today's
## spot of a daily find, and the nearest lit things.


static func run_all() -> int:
	var fails := 0
	print("TestSteamAlmanac")
	fails += _test_odd_days()
	fails += _test_float()
	fails += _test_today_spot()
	fails += _test_nearest()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_odd_days() -> int:
	var f := 0
	var thin := 0
	var floats := 0
	var blocks_ok := true
	for b in range(3400, 3500):   # 100 blocks of 6 days
		var odd := 0
		for d in 6:
			var k := SteamAlmanac.odd_kind(b * 6 + d, 6, 23)
			if k >= 0:
				odd += 1
			if k == SteamAlmanac.THIN:
				thin += 1
			elif k == SteamAlmanac.FLOAT:
				floats += 1
			elif k != SteamAlmanac.NONE:
				blocks_ok = false
		if odd != 1:
			blocks_ok = false
	f += _ok(blocks_ok, "exactly one odd day in every block of six, and only the two kinds")
	f += _ok(thin > 25 and floats > 25, "both kinds come round (%d thin, %d float)" % [thin, floats])
	f += _ok(SteamAlmanac.odd_kind(20786, 6, 23) == DayClock.occasional(20786, 6, 2, 23), "it is DayClock's occasional, two kinds")
	f += _ok(SteamAlmanac.odd_kind(20786, 1, 23) == SteamAlmanac.NONE, "an `every` under two means never")
	return f


static func _test_float() -> int:
	var f := 0
	var c := Vector2(0, -190)
	var t := 1_780_000_000_000
	var ok := true
	var spread := true
	for i in 9:
		var p := SteamAlmanac.float_at(i, 9, t, c, 34.0, 92.0, 260.0)
		var d := p.distance_to(c)
		if d < 34.0 - 6.5 or d > 92.0 + 6.5:
			ok = false
		for j in range(i + 1, 9):
			if p.distance_to(SteamAlmanac.float_at(j, 9, t, c, 34.0, 92.0, 260.0)) < 3.0:
				spread = false
	f += _ok(ok, "every lantern stays on the water, between its inner and outer circles (with its bob)")
	f += _ok(spread, "no two lanterns sit on one another")
	f += _ok(SteamAlmanac.float_at(3, 9, t, c, 34.0, 92.0, 260.0) == SteamAlmanac.float_at(3, 9, t, c, 34.0, 92.0, 260.0),
		"the same moment gives the same place (everyone sees the same)")
	var a := SteamAlmanac.float_at(2, 9, t, c, 34.0, 92.0, 260.0)
	var b := SteamAlmanac.float_at(2, 9, t + 1000, c, 34.0, 92.0, 260.0)
	f += _ok(a.distance_to(b) > 0.1 and a.distance_to(b) < 4.0, "they drift slowly (%.2f px in a second)" % a.distance_to(b))
	return f


static func _test_today_spot() -> int:
	var f := 0
	var rule := { "mode": "shuffle", "per_day": 1, "salt": 47 }
	var seen := {}
	for d in range(20784, 20792):   # one whole cycle (2598 x 8)
		var s := SteamAlmanac.today_spot(d, 8, rule)
		f += _ok(s == int(DayClock.pick(d, 8, rule)[0]), "day %d: the server's spot (%d)" % [d, s]) if d == 20786 else 0
		seen[s] = true
	f += _ok(seen.size() == 8, "over a cycle every spot has its day (%d)" % seen.size())
	f += _ok(SteamAlmanac.today_spot(20786, 0, rule) == -1, "no spots, no spot")
	f += _ok(SteamAlmanac.today_spot(20786, 3, { "occasional": { "every": 100000, "salt": 1 } }) == -1, "not today: -1")
	return f


static func _test_nearest() -> int:
	var f := 0
	var pts := [Vector2(0, 0), Vector2(100, 0), Vector2(30, 0), Vector2(500, 0), Vector2(60, 0)]
	f += _ok(SteamAlmanac.nearest(pts, Vector2(0, 0), 200.0, 3) == [0, 2, 4], "the nearest few, nearest first")
	f += _ok(SteamAlmanac.nearest(pts, Vector2(0, 0), 50.0, 9) == [0, 2], "only those within reach")
	f += _ok(SteamAlmanac.nearest(pts, Vector2(0, 0), 999.0, 0).is_empty(), "none asked, none given")
	return f
