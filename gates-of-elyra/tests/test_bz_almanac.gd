class_name TestBzAlmanac
## Tests for THE BAZAAR's own rules (BzAlmanac, docs/worlds/bazaar.md). The crowd-size and world-of vectors are shared
## with the server's twin (server/test/bazaar_living_test.exs): keep them equal.


static func run_all() -> int:
	var fails := 0
	print("TestBzAlmanac")
	fails += _test_market_day()
	fails += _test_rumours()
	fails += _test_talk()
	fails += _test_crowd()
	fails += _test_pitches()
	fails += _test_pedlar()
	fails += _test_keepers()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_market_day() -> int:
	var f := 0
	var fresh := { "per_day": 3, "market_per_day": 6, "salt": 1441, "market_day": { "weekday": 2 } }
	f += _ok(BzAlmanac.weekday(0) == 0 and BzAlmanac.weekday(2) == 2 and BzAlmanac.weekday(-1) == 6,
		"day 0 was a Thursday; 3 January 1970 (day 2) a Saturday")
	f += _ok(BzAlmanac.is_market_day(2, fresh) and BzAlmanac.is_market_day(9, fresh) and not BzAlmanac.is_market_day(3, fresh),
		"market day comes every Saturday")
	# 2026-12-05 (day 20792) is a Saturday
	f += _ok(BzAlmanac.is_market_day(20792, fresh) and not BzAlmanac.is_market_day(20791, fresh), "and 5 December 2026 was one")
	f += _ok(not BzAlmanac.is_market_day(2, {}), "no market day without the block")
	var a := BzAlmanac.fresh_today(20791, 45, fresh)
	var b := BzAlmanac.fresh_today(20792, 45, fresh)
	f += _ok(a.size() == 3 and b.size() == 6, "three stalls fresh in on a weekday, six on market day")
	f += _ok(a == BzAlmanac.fresh_today(20791, 45, fresh), "the same stalls all day, for everyone")
	var c := BzAlmanac.fresh_today(20790, 45, fresh)
	f += _ok(a != c, "and different ones the next day")
	var ok := true
	for i in a + b:
		ok = ok and int(i) >= 0 and int(i) < 45
	f += _ok(ok, "every fresh stall is one of the stalls")
	f += _ok(BzAlmanac.fresh_today(5, 0, fresh).is_empty() and BzAlmanac.fresh_today(5, 2, fresh).size() == 2,
		"never more than there are stalls")
	return f


static func _test_rumours() -> int:
	var f := 0
	var occ := { "kind": "occasional", "every": 6, "salt": 23, "kinds": 1, "lines": ["apples"] }
	var hits := 0
	for d in range(600, 612):
		var line := BzAlmanac.rumour(d, 0, occ)
		f += _ok((line == "apples") == (DayClock.occasional(d, 6, 1, 23) >= 0), "day %d: an odd-day rumour is heard on that world's odd day" % d)
		hits += 1 if line != "" else 0
	f += _ok(hits == 2, "exactly one day in each block of six (got %d in twelve)" % hits)
	var two := { "kind": "occasional", "every": 6, "salt": 0, "kinds": 2, "lines_by_kind": [["walker"], ["upside"]] }
	var said := {}
	for d in range(0, 60):
		var k := DayClock.occasional(d, 6, 2, 0)
		var line := BzAlmanac.rumour(d, 0, two)
		if k >= 0:
			said[line] = true
			f += _ok(line == ["walker", "upside"][k], "day %d: the rumour for its kind" % d) if d < 20 else 0
	f += _ok(said.has("walker") and said.has("upside"), "both kinds are talked about over time")
	var bill := { "kind": "rotate", "names": ["A", "B", "C"], "lines": ["On tonight: %s."] }
	f += _ok(BzAlmanac.rumour(9, 0, bill) == "On tonight: %s." % ["A", "B", "C"][int(DayClock.rotate(9, 3, 1)[0])],
		"tonight's bill is the day's turn of the names")
	f += _ok(BzAlmanac.rumour(9, 0, bill) != BzAlmanac.rumour(10, 0, bill), "and changes each day")
	var tide := { "kind": "tide", "tide": { "period_s": 360.0, "epoch_s": 0.0, "level_low": 0.3, "level_high": 0.78 },
		"lines_by_state": { "low": ["right out"] } }
	var lows := 0
	for s in range(0, 360, 5):
		var line := BzAlmanac.rumour(0, s * 1000, tide)
		var st := TideClock.state(tide["tide"], s * 1000)
		f += _ok((line == "right out") == (st == "low"), "%d s: the tide talk follows the tide" % s) if s % 60 == 0 else 0
		lows += 1 if line != "" else 0
	f += _ok(lows > 0 and lows < 72, "the tide is talked of only while it's out")
	f += _ok(BzAlmanac.rumour(1, 0, { "kind": "nonsense" }) == "" and BzAlmanac.rumour(1, 0, { "kind": "rotate", "names": [] }) == "",
		"nothing for an unknown or empty entry")
	var all := BzAlmanac.rumours_today(600, 0, [occ, bill, "junk"])
	f += _ok(all.size() == (2 if DayClock.occasional(600, 6, 1, 23) >= 0 else 1), "rumours_today gathers the true ones")
	return f


static func _test_talk() -> int:
	var f := 0
	var said := {}
	var got := []
	for k in 5:
		got.append(BzAlmanac.next_line(5, said, 3))
	got.sort()
	f += _ok(got == [0, 1, 2, 3, 4], "every line is said once before any is said again")
	f += _ok(BzAlmanac.next_line(5, said, 3) == 3 and said.size() == 1, "then it starts over")
	f += _ok(BzAlmanac.next_line(0, {}, 1) == -1, "nothing from an empty pool")
	return f


static func _test_crowd() -> int:
	var f := 0
	var cry := { "base": 2, "per_crier": 2, "max_crowd": 7 }
	var sizes := []
	for n in 5:
		sizes.append(BzAlmanac.crowd_size(n, cry))
	f += _ok(sizes == [0, 4, 6, 7, 7], "nobody, then a crowd that grows with each voice, up to a limit (shared vector)")
	var spots := BzAlmanac.crowd_spots(Vector2(100, 0), Vector2(100, 30), 7, 4)
	var ok := spots.size() == 7
	for p in spots:
		ok = ok and (p as Vector2).y > 45.0 and absf((p as Vector2).x - 100.0) < 50.0
	f += _ok(ok, "the crowd stands on the lane side of the stallholder, round the counter")
	var apart := true
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			apart = apart and (spots[i] as Vector2).distance_to(spots[j]) > 6.0
	f += _ok(apart, "and nobody stands on anybody")
	var up := BzAlmanac.crowd_spots(Vector2(0, 0), Vector2(0, -30), 3, 1)
	f += _ok((up[0] as Vector2).y < -45.0, "a stall facing north draws its crowd north")
	return f


static func _test_pitches() -> int:
	var f := 0
	var p := { "worlds": { "lf": "Lanternfold", "dh": "Drifthallow", "dz": "Dozewood" }, "keys": { "moss_mint": "dz" } }
	f += _ok(BzAlmanac.world_of("lf_cut_moth", "trinket", p) == "lf", "a thing's world is its key's prefix (shared vector)")
	f += _ok(BzAlmanac.world_of("moss_mint", "material", p) == "dz", "a built-in can belong to a world")
	f += _ok(BzAlmanac.world_of("golden_carp", "rare_fish", p) == "fish", "a rare fish is a fish")
	f += _ok(BzAlmanac.world_of("minnow", "fish", p) == "" and BzAlmanac.world_of("zz_thing", "material", p) == "",
		"an ordinary fish, or a thing from nowhere known, belongs nowhere")
	var items := [{ "key": "lf_cut_moth", "name": "Paper Moth", "cat": "trinket" },
		{ "key": "dh_owl_feather", "name": "Owl's Feather", "cat": "trinket" },
		{ "key": "golden_carp", "name": "Golden Carp", "cat": "rare_fish" }]
	f += _ok(BzAlmanac.describe_wares(items, p) == "a paper moth from Lanternfold, an owl's feather from Drifthallow and a golden carp",
		"a pitch reads aloud as a list (got \"%s\")" % BzAlmanac.describe_wares(items, p))
	f += _ok(BzAlmanac.describe_wares(items.slice(0, 1), p) == "a paper moth from Lanternfold", "one thing alone")
	f += _ok(BzAlmanac.describe_wares([], p) == "", "nothing set out, nothing said")
	f += _ok(BzAlmanac.cloth_of("someone", 6) == BzAlmanac.cloth_of("someone", 6) and BzAlmanac.cloth_of("x", 6) in range(6),
		"a pitch's cloth is always its holder's")
	return f


## THE PEDLAR's days (shared vectors with server/test/bazaar_living_test.exs: keep them equal).
static func _test_pedlar() -> int:
	var f := 0
	var p := { "every": 4, "salt": 1447, "roads": [{ "stock": ["bz_a", "bz_b"] }, { "stock": ["bz_c"] }, { "stock": ["bz_d", "bz_e", "bz_f"] }] }
	var got := []
	for d in [20793, 20794, 20799, 20800, 20806, 20810, 20811]:
		got.append(BzAlmanac.pedlar_road(d, p))
	f += _ok(got == [-1, 2, 0, 2, 0, 1, -1], "the pedlar's days and roads (shared vector; got %s)" % [got])
	var seen := 0
	for d in range(20000, 20400):
		if BzAlmanac.pedlar_road(d, p) >= 0:
			seen += 1
	f += _ok(seen == 100, "she comes exactly one day in every four (got %d in 400)" % seen)
	f += _ok(BzAlmanac.pedlar_due(20793, p) and not BzAlmanac.pedlar_due(20794, p) and not BzAlmanac.pedlar_due(20795, p),
		"the lane says she's due the day before she comes")
	f += _ok(BzAlmanac.pedlar_stock(20794, p) == ["bz_d", "bz_e", "bz_f"] and BzAlmanac.pedlar_stock(20793, p) == [],
		"what's on her barrow is her road's")
	f += _ok(BzAlmanac.pedlar_road(20794, {}) == -1, "no pedlar without the block")
	return f


## THE KEEPERS' rounds (BzKeepers): a pure function of the shared clock.
static func _test_keepers() -> int:
	var f := 0
	var path := [[0, 0], [30, 0], [30, 40]]
	f += _ok(is_equal_approx(BzKeepers.length_of(path), 70.0), "a path's length")
	var a: Array = BzKeepers.point_along(path, 45.0)
	f += _ok((a[0] as Vector2).is_equal_approx(Vector2(30, 15)) and (a[1] as Vector2).is_equal_approx(Vector2(0, 1)), "a point along it, and its heading")
	f += _ok((BzKeepers.point_along(path, 500.0)[0] as Vector2).is_equal_approx(Vector2(30, 40)), "clamped to its end")
	var k := { "home": [0, 0], "face": [0, 1], "beats": [
		{ "do": "fountain", "at": 100, "stay": 50, "path": path, "face": [1, 0] },
		{ "do": "sweep", "at": 500, "stay": 10, "path": [[0, 0], [0, 10]], "face": [0, -1], "pace": [[-10, 10], [10, 10]], "pace_s": 2.5 }] }
	# speed 10 px/s: 7 s out, 50 there, 7 back
	var s0 := BzKeepers.state_at(k, 50.0, 1200.0, 10.0)
	f += _ok(String(s0["do"]) == "mind" and String(s0["leg"]) == "home" and (s0["pos"] as Vector2) == Vector2.ZERO, "at their stall between beats")
	var s1 := BzKeepers.state_at(k, 103.0, 1200.0, 10.0)
	f += _ok(String(s1["leg"]) == "out" and (s1["pos"] as Vector2).is_equal_approx(Vector2(30, 0)) and bool(s1["moving"]), "walking out along the way")
	var s2 := BzKeepers.state_at(k, 130.0, 1200.0, 10.0)
	f += _ok(String(s2["do"]) == "fountain" and String(s2["leg"]) == "there" and (s2["pos"] as Vector2).is_equal_approx(Vector2(30, 40))
		and (s2["face"] as Vector2) == Vector2(1, 0) and not bool(s2["moving"]), "there, facing the way the beat says")
	var s3 := BzKeepers.state_at(k, 161.0, 1200.0, 10.0)
	f += _ok(String(s3["leg"]) == "back" and (s3["pos"] as Vector2).is_equal_approx(Vector2(30, 0)), "walking back the same way")
	f += _ok(String(BzKeepers.state_at(k, 165.0, 1200.0, 10.0)["leg"]) == "home", "and home again")
	f += _ok(String(BzKeepers.state_at(k, 1330.0, 1200.0, 10.0)["do"]) == "fountain", "every round the same: the clock wraps")
	f += _ok(String(BzKeepers.state_at(k, 130.0, 1200.0, 10.0, true)["do"]) == "mind", "on market day nobody leaves their stall")
	# pacing: starting in the middle, out to each end and back, in the middle again at the end of a whole number of turns
	var p0 := BzKeepers.state_at(k, 501.0, 1200.0, 10.0)
	f += _ok(String(p0["leg"]) == "there" and (p0["pos"] as Vector2).is_equal_approx(Vector2(0, 10)) and bool(p0["moving"]), "pacing starts in the middle")
	var p1 := BzKeepers.state_at(k, 501.0 + 1.25, 1200.0, 10.0)
	f += _ok((p1["pos"] as Vector2).is_equal_approx(Vector2(10, 10)), "out to one end (got %s)" % p1["pos"])
	var p2 := BzKeepers.state_at(k, 501.0 + 3.75, 1200.0, 10.0)
	f += _ok((p2["pos"] as Vector2).is_equal_approx(Vector2(-10, 10)), "and the other (got %s)" % p2["pos"])
	f += _ok(BzKeepers.state_at(k, 140.0, 1200.0, 10.0) == BzKeepers.state_at(k, 140.0, 1200.0, 10.0), "the same moment, the same place")
	# called back: walking home from where they were
	var h: Array = BzKeepers.walk_home(path, 70.0, 2.0, 10.0)
	f += _ok((h[0] as Vector2).is_equal_approx(Vector2(30, 20)) and (h[1] as Vector2).is_equal_approx(Vector2(0, -1)) and not bool(h[2]), "called back, they walk home the way they came")
	f += _ok(bool(BzKeepers.walk_home(path, 70.0, 8.0, 10.0)[2]), "and get there")
	return f
