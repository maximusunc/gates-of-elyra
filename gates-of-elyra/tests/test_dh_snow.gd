class_name TestDhSnow
## Tests for LIVING IN DRIFTHALLOW's pure rules (DhSnow, docs/worlds/drifthallow.md). TRAIL_DAYS is shared with the
## server's hook test (server/test/drifthallow_living_test.exs): keep them equal.

const RULE := { "mode": "shuffle", "per_day": 1, "salt": 61 }
## [day, today_trail(day, 5, RULE)]
const TRAIL_DAYS := [[0, 2], [1, 4], [2, 3], [20786, 3], [20787, 2], [20788, 0], [20789, 1], [20790, 2]]


static func run_all() -> int:
	var fails := 0
	print("TestDhSnow")
	fails += _test_trails()
	fails += _test_clear_ice()
	fails += _test_ice_song()
	fails += _test_depth()
	fails += _test_play_and_row()
	fails += _test_look_back()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_trails() -> int:
	var f := 0
	for v in TRAIL_DAYS:
		f += _ok(DhSnow.today_trail(int(v[0]), 5, RULE) == int(v[1]), "day %d's fresh trail is %d (got %d)" % [v[0], v[1], DhSnow.today_trail(int(v[0]), 5, RULE)])
	var seen := {}
	for d in range(20780, 20785):
		seen[DhSnow.today_trail(d, 5, RULE)] = true
	f += _ok(seen.size() >= 3, "the fresh line moves between creatures from day to day")
	f += _ok(DhSnow.today_trail(5, 0, RULE) == -1, "no trails, no fresh line")
	return f


static func _test_clear_ice() -> int:
	var cfg := { "every": 5, "salt": 23 }
	var f := 0
	for block in range(4000, 4010):
		var n := 0
		for k in 5:
			if DhSnow.clear_ice(block * 5 + k, cfg):
				n += 1
		f += _ok(n == 1, "exactly one clear-ice day in block %d" % block)
	return f


static func _test_ice_song() -> int:
	var cfg := { "every_s": 240, "dur_s": 4.5, "salt": 7, "cracks": [[], [], [], []] }
	var f := 0
	var base := 1_800_000_000_000
	var a := DhSnow.ice_song(base, cfg)
	var start: int = a["start_ms"]
	f += _ok(start >= int(a["slot"]) * 240000 and start < (int(a["slot"]) + 1) * 240000, "the song starts inside its slot")
	var during := DhSnow.ice_song(start + 2000, cfg)
	f += _ok(bool(during["on"]) and absf(float(during["t"]) - 2.0 / 4.5) < 0.001, "it sings for dur_s from its start")
	f += _ok(not bool(DhSnow.ice_song(start + 4600, cfg)["on"]), "and then stops")
	f += _ok(not bool(DhSnow.ice_song(start - 1, cfg)["on"]), "not before it starts")
	f += _ok(int(during["crack"]) >= 0 and int(during["crack"]) < 4, "along one of the cracks")
	# exactly one song per slot, over a few hours (seconds)
	var songs := 0
	var was := false
	for s in range(0, 3 * 3600):
		var on: bool = DhSnow.ice_song(base + s * 1000, cfg)["on"]
		if on and not was:
			songs += 1
		was = on
	f += _ok(songs >= 44 and songs <= 46, "about one song every four minutes (%d in 3 h)" % songs)
	return f


static func _test_depth() -> int:
	var f := 0
	f += _ok(DhSnow.depth(0.0, 100.0) == 1.0 and DhSnow.depth(100.0, 100.0) == 0.0, "fresh is deep, its life's end is filled in")
	f += _ok(DhSnow.depth(50.0, 100.0) < DhSnow.depth(20.0, 100.0), "it fills in as it ages")
	f += _ok(DhSnow.mark_alpha(0.0, 100.0) < DhSnow.mark_alpha(0.5, 100.0), "it sets quickly when made")
	return f


static func _test_play_and_row() -> int:
	var f := 0
	f += _ok(DhSnow.play_kind("fox") == "dive" and DhSnow.play_kind("bird") == "wings" and DhSnow.play_kind("wolf") == "roll", "each shape plays its own way")
	f += _ok(DhSnow.play_kind("lumejelly") == "", "a shape with no snow play plays none")
	var angels := [{ "pos": Vector2(250, 1012), "at": 10.0 }, { "pos": Vector2(290, 1012), "at": 30.0 },
		{ "pos": Vector2(330, 1012), "at": 50.0 }, { "pos": Vector2(410, 1012), "at": 50.0 }]
	f += _ok(DhSnow.row(angels, 60.0, 60.0, 120.0) == 3, "three angels side by side make a row of three")
	f += _ok(DhSnow.row(angels, 140.0, 60.0, 120.0) == 2, "an old one has filled in and leaves the row")
	f += _ok(DhSnow.row([], 0.0, 60.0, 120.0) == 0, "no angels, no row")
	return f


static func _test_look_back() -> int:
	var f := 0
	var cfg := { "window": 150.0, "min_walk": 800.0, "min_far": 260.0, "still": 3.5, "min_zoom": 0.55, "margin": 70.0 }
	var pts: Array = []
	for i in 61:
		DhSnow.record(pts, Vector2(i * 15.0, sin(i * 0.3) * 40.0), float(i), 12.0, 150.0, 400)
	var v := DhSnow.look_back(pts, 4.0, Vector2(640, 360), cfg)
	f += _ok(bool(v["ok"]) and float(v["walked"]) >= 900.0, "a long walk and a stop: look back (%.0f px)" % v["walked"])
	f += _ok(float(v["zoom"]) < 1.0 and float(v["zoom"]) >= 0.55, "the view widens to frame the line (%.2f)" % v["zoom"])
	f += _ok(absf((v["center"] as Vector2).x - 450.0) < 1.0, "centred on the line")
	f += _ok(not bool(DhSnow.look_back(pts, 1.0, Vector2(640, 360), cfg)["ok"]), "not until you've stood a while")
	var short: Array = []
	for i in 10:
		DhSnow.record(short, Vector2(i * 15.0, 0), float(i), 12.0, 150.0, 400)
	f += _ok(not bool(DhSnow.look_back(short, 9.0, Vector2(640, 360), cfg)["ok"]), "a short stroll: nothing to look back on")
	DhSnow.record(pts, Vector2(905, 0), 300.0, 12.0, 150.0, 400)
	f += _ok(pts.size() == 1, "the line forgets what's older than its window")
	DhSnow.record(pts, Vector2(2000, 0), 301.0, 12.0, 150.0, 400)
	f += _ok(pts.size() == 1 and (pts[0]["pos"] as Vector2).x == 2000.0, "a jump starts the line again")
	return f
