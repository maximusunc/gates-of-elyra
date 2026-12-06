class_name TestEbbAlmanac
## Tests for EBBMERE's small rules for living on the flats (EbbAlmanac): the hash its server hook twins, footprints the
## tide takes, sea-sparkle days, sandcastles' time and slump, what each tide leaves in the pools, the little boats on the
## ebb, the lamplighters' bench view, and message bottles.


static func run_all() -> int:
	var fails := 0
	print("TestEbbAlmanac")
	fails += _test_sparkle()
	fails += _test_hash()
	fails += _test_prints()
	fails += _test_castles()
	fails += _test_pools()
	fails += _test_boats()
	fails += _test_wet()
	fails += _test_view()
	fails += _test_bottles()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_sparkle() -> int:
	var f := 0
	var cfg := { "every": 5, "salt": 23 }
	var each_block_one := true
	for block in range(4150, 4170):   # days 20750 .. 20849
		var n := 0
		for i in 5:
			if EbbAlmanac.is_sparkle_day(block * 5 + i, cfg):
				n += 1
		each_block_one = each_block_one and n == 1
	f += _ok(each_block_one, "exactly one sea-sparkle day in every block of five")
	var same := true
	for d in range(20780, 20800):
		same = same and EbbAlmanac.is_sparkle_day(d, cfg) == (DayClock.occasional(d, 5, 1, 23) >= 0)
	f += _ok(same, "it is the world kit's occasional day (the same calendar the server could read)")
	var differs := false
	for d in range(20780, 20830):
		differs = differs or EbbAlmanac.is_sparkle_day(d, cfg) != EbbAlmanac.is_sparkle_day(d, { "every": 5, "salt": 24 })
	f += _ok(differs, "another salt is another calendar")
	f += _ok(not EbbAlmanac.is_sparkle_day(20786, {}) and not EbbAlmanac.is_sparkle_day(20786, { "every": 0 }),
		"no `every`, no sea-sparkle")
	return f


static func _test_wet() -> int:
	var f := 0
	f += _ok(EbbAlmanac.on_wet_sand(0.40, 0.50, 0.05), "under the water is wet")
	f += _ok(EbbAlmanac.on_wet_sand(0.54, 0.50, 0.05), "just above the water is wet (the glossy band)")
	f += _ok(not EbbAlmanac.on_wet_sand(0.56, 0.50, 0.05), "higher up is dry")
	f += _ok(not EbbAlmanac.on_wet_sand(0.51, 0.50, -1.0), "a negative band counts as none")
	return f


static func _test_view() -> int:
	var f := 0
	var v := 0.0
	for i in 300:
		v = EbbAlmanac.ease_view(v, true, 1.0 / 30.0, 1.2)
	f += _ok(v == 1.0, "sat on the bench, the view drifts all the way out and settles (%.3f)" % v)
	var half := EbbAlmanac.ease_view(0.0, true, 1.2, 1.2)
	f += _ok(half > 0.6 and half < 0.66, "about two thirds of the way in its time constant (%.3f)" % half)
	for i in 300:
		v = EbbAlmanac.ease_view(v, false, 1.0 / 30.0, 1.2)
	f += _ok(v == 0.0, "up again, it comes all the way home")
	var home := Vector2(100, 200)
	var at0 := EbbAlmanac.view_at(home, Vector2(-40, -150), 0.82, 0.0)
	var at1 := EbbAlmanac.view_at(home, Vector2(-40, -150), 0.82, 1.0)
	var mid := EbbAlmanac.view_at(home, Vector2(-40, -150), 0.82, 0.5)
	f += _ok(at0["center"] == home and is_equal_approx(float(at0["zoom"]), 1.0), "at home: where you sit, the usual zoom")
	f += _ok(at1["center"] == Vector2(60, 50) and is_equal_approx(float(at1["zoom"]), 0.82), "out: over the water, a wider view")
	f += _ok((mid["center"] as Vector2).is_equal_approx(Vector2(80, 125)), "half way is half way (smoothstep is symmetric)")
	return f


const TIDE := { "period_s": 360.0, "epoch_s": 0.0, "level_low": 0.30, "level_high": 0.78, "yield_level": 0.345 }
const P := 360000


static func _test_hash() -> int:
	var f := 0
	# the same vectors are in server/test/ebbmere_test.exs (Server.Worlds.Ebbmere.hash01 / pool_rare)
	f += _ok(is_equal_approx(EbbAlmanac.hash01(0, 0, 0), 0.7247953778132796), "hash01(0, 0, 0)")
	f += _ok(is_equal_approx(EbbAlmanac.hash01(4900000, 3, 11), 0.8493152398150414), "hash01(4900000, 3, 11)")
	f += _ok(is_equal_approx(EbbAlmanac.hash01(12345, 7, 13), 0.5940203764475882), "hash01(12345, 7, 13)")
	f += _ok(is_equal_approx(EbbAlmanac.hash01(-5, 2, 11), 0.03227620082907379), "hash01 of a negative is masked like the server's")
	var rares: Array = []
	for p in 15:
		rares.append(EbbAlmanac.pool_rare(4900000, p, 0.2, 4))
	f += _ok(rares == [-1, -1, -1, -1, -1, 3, -1, -1, -1, -1, 1, -1, -1, 3, -1], "tide 4900000's rare things: %s" % [rares])
	return f


static func _test_prints() -> int:
	var f := 0
	f += _ok(EbbAlmanac.print_kept(0.60, 0.50) and not EbbAlmanac.print_kept(0.50, 0.50), "a print lasts until the water reaches it")
	f += _ok(EbbAlmanac.tide_sand(0.70, 0.79) and not EbbAlmanac.tide_sand(0.85, 0.79), "the tide's sand is under the highest water")
	return f


static func _test_castles() -> int:
	var f := 0
	f += _ok(EbbAlmanac.wash_in_s(TIDE, 0.80, 0) == -1.0, "above the highest water a castle is never reached")
	f += _ok(EbbAlmanac.wash_in_s(TIDE, 0.60, 0) == 0.0, "at high water the sea is on the sand already")
	# at the lowest (half a period) the water starts back up; it reaches the middle level a quarter period later
	var mid := 0.54
	f += _ok(absf(EbbAlmanac.wash_in_s(TIDE, mid, P / 2) - 90.0) < 0.01, "from the lowest, the half-way sand is reached in a quarter tide (%.2f)" % EbbAlmanac.wash_in_s(TIDE, mid, P / 2))
	var high := EbbAlmanac.wash_in_s(TIDE, 0.74, P / 2)
	var low := EbbAlmanac.wash_in_s(TIDE, 0.40, P / 2)
	f += _ok(high > low and low > 0.0, "build high and it stands longer (%.0f s vs %.0f s)" % [high, low])
	var t_ms := P / 2 + int(low * 1000.0)
	f += _ok(absf(TideClock.level(TIDE, t_ms) - 0.40) < 0.002, "at that moment the water is at its sand")
	f += _ok(absf(EbbAlmanac.wash_in_s(TIDE, 0.60, P / 4) - (EbbAlmanac.wash_in_s(TIDE, 0.60, P / 2) + 90.0)) < 0.05,
		"built on the ebb, it waits for the flood")
	f += _ok(EbbAlmanac.slump(0.6, 0.5, 0.035) == 0.0 and EbbAlmanac.slump(0.6, 0.6, 0.035) == 1.0
		and EbbAlmanac.slump(0.6, 0.583, 0.035) > 0.3, "it slumps as the water laps at it")
	var d := EbbAlmanac.castle_design(3, 4900000, 4)
	f += _ok(d >= 0 and d < 4 and d == EbbAlmanac.castle_design(3, 4900000, 4), "a castle's design is the same for everyone")
	var feats := EbbAlmanac.castle_features(3, 4900000, 6)
	f += _ok(feats.size() == 2 and feats[0] != feats[1], "two different touches on each castle %s" % [feats])
	return f


static func _test_pools() -> int:
	var f := 0
	f += _ok(EbbAlmanac.pool_cut_off(0.40, 0.45, 0.006) and not EbbAlmanac.pool_cut_off(0.446, 0.45, 0.006), "cut off while the water is under the rim")
	var n := 0
	var empty := 0
	var same := true
	for c in range(1000, 1200):
		for p in 15:
			if EbbAlmanac.pool_rare(c, p, 0.2, 4) >= 0:
				n += 1
			var com := EbbAlmanac.pool_commons(c, p, 8)
			if com.is_empty():
				empty += 1
			same = same and com == EbbAlmanac.pool_commons(c, p, 8) and com.size() <= 3
	f += _ok(n > 420 and n < 780, "about one pool in five holds something rare each tide (%d of 3000)" % n)
	f += _ok(empty > 500 and empty < 1000, "about one in four holds nothing common (%d)" % empty)
	f += _ok(same, "the same tide leaves the same things for everyone")
	f += _ok(EbbAlmanac.pool_commons(1000, 2, 8) != EbbAlmanac.pool_commons(1001, 2, 8) or EbbAlmanac.pool_commons(1002, 2, 8) != EbbAlmanac.pool_commons(1001, 2, 8), "the next tide leaves something else")
	var off := EbbAlmanac.pool_offset(1000, 2, 0, 60.0)
	f += _ok(off.length() <= 27.1, "things lie in the always-wet middle (%.1f)" % off.length())
	return f


static func _test_boats() -> int:
	var f := 0
	var launch := 10 * P - 20000   # 20 s before high water, the water still rising
	f += _ok(EbbAlmanac.boat_progress(TIDE, launch, launch + 10000) == 0.0, "it rides at the slip while the water rises")
	var a := EbbAlmanac.boat_progress(TIDE, launch, 10 * P + 40000)
	var b := EbbAlmanac.boat_progress(TIDE, launch, 10 * P + 90000)
	f += _ok(a > 0.0 and b > a and b < 1.0, "the ebb takes it out (%.2f, then %.2f)" % [a, b])
	f += _ok(EbbAlmanac.boat_progress(TIDE, launch, 10 * P + 170000) >= 1.0, "it is out to sea before the lowest water")
	f += _ok(EbbAlmanac.boat_progress(TIDE, launch, 10 * P + 200000) == 2.0, "and the flood never brings it back")
	var ebb := 10 * P + 15000
	f += _ok(EbbAlmanac.boat_progress(TIDE, ebb, ebb + 20000) > 0.0, "set afloat on the ebb, it goes at once")
	var path := PackedVector2Array([Vector2(0, 0), Vector2(0, -100), Vector2(100, -100)])
	var m := EbbAlmanac.along(path, 0.75)
	f += _ok((m["pos"] as Vector2).is_equal_approx(Vector2(50, -100)) and (m["dir"] as Vector2).is_equal_approx(Vector2.RIGHT), "along the way")
	return f


static func _test_bottles() -> int:
	var f := 0
	# the server's twin is held to these (server/test/ebbmere_test.exs, "bottle_spots")
	f += _ok(EbbAlmanac.bottle_spots(4900000, 10, 3) == [0, 4, 7], "bottle_spots: the vector the server twins")
	f += _ok(EbbAlmanac.bottle_spots(4900001, 10, 3) == [1, 3, 9], "and the next tide's")
	f += _ok(EbbAlmanac.bottle_spots(-3, 10, 3) == [0, 2, 9], "and a tide before the epoch")
	var distinct := true
	var counts := {}
	for c in range(1000, 1400):
		var s := EbbAlmanac.bottle_spots(c, 10, 3)
		distinct = distinct and s.size() == 3 and s[0] < s[1] and s[1] < s[2] and s[0] >= 0 and s[2] < 10
		for i in s:
			counts[i] = int(counts.get(i, 0)) + 1
	f += _ok(distinct, "three different spots every tide, in order")
	var spread := true
	for i in 10:
		spread = spread and int(counts.get(i, 0)) > 70 and int(counts.get(i, 0)) < 170
	f += _ok(spread, "every spot gets its share over many tides (%s)" % str(counts))
	f += _ok(EbbAlmanac.bottle_spots(5, 2, 3) == [0, 1] and EbbAlmanac.bottle_spots(5, 0, 3).is_empty(), "never more than there are spots")
	f += _ok(EbbAlmanac.bottle_ashore(0.76, 0.70, 0.004) and not EbbAlmanac.bottle_ashore(0.76, 0.758, 0.004), "a bottle lies on the sand once the water is off it")
	f += _ok(EbbAlmanac.ebbing(0.2) and EbbAlmanac.ebbing(0.45) and not EbbAlmanac.ebbing(0.01) and not EbbAlmanac.ebbing(0.6)
		and not EbbAlmanac.ebbing(0.98), "the ebb: going out, not at the turn or on the flood")
	f += _ok(EbbAlmanac.at_waters_edge(0.55, 0.54, 0.012, 0.04) and EbbAlmanac.at_waters_edge(0.535, 0.54, 0.012, 0.04)
		and not EbbAlmanac.at_waters_edge(0.6, 0.54, 0.012, 0.04) and not EbbAlmanac.at_waters_edge(0.5, 0.54, 0.012, 0.04),
		"the water's edge: just above it or just in it")
	var sizes := [6, 10, 8]
	f += _ok(EbbAlmanac.bottle_valid([0, 9, 7], 5, sizes, 6) and EbbAlmanac.bottle_valid([2.0, 3.0, 1.0], 0.0, sizes, 6),
		"a message made of the lists (JSON numbers too)")
	f += _ok(not EbbAlmanac.bottle_valid([0, 10, 7], 0, sizes, 6) and not EbbAlmanac.bottle_valid([0, 1], 0, sizes, 6)
		and not EbbAlmanac.bottle_valid([0, 1, -1], 0, sizes, 6) and not EbbAlmanac.bottle_valid([0, 1.5, 1], 0, sizes, 6)
		and not EbbAlmanac.bottle_valid(["hello", 1, 1], 0, sizes, 6) and not EbbAlmanac.bottle_valid([0, 1, 1], 6, sizes, 6)
		and not EbbAlmanac.bottle_valid("hi", 0, sizes, 6), "anything else is refused: out of range, short, fractional, words")
	var slots := [["Hello."], ["We built a castle.", "We saw a seahorse."], ["Bye."]]
	f += _ok(EbbAlmanac.bottle_words([0, 1, 0], slots) == ["Hello.", "We saw a seahorse.", "Bye."], "a message's words")
	f += _ok(EbbAlmanac.bottle_words([0, 7, 0], slots) == ["Hello.", "Bye."], "a choice the lists no longer have is left out")
	return f
