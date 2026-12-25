class_name TestLaneLife
## Tests for the Bazaar's new lane (docs/bazaar-revamp-design.md): LaneLife's hours, light and walkers, and that the lane as it's
## laid out can be walked: nobody's round goes through anything, and every seat and shop can be reached.

const HOURS := { "day_s": 240.0, "turn_s": 120.0, "evening_s": 240.0 }


static func run_all() -> int:
	print("TestLaneLife")
	return _hours() + _light() + _walkers() + _the_lane()


static func _ok(cond: bool, label: String) -> int:
	print("  PASS  " if cond else "  FAIL  ", label)
	return 0 if cond else 1


static func _hours() -> int:
	var fails := 0
	fails += _ok(LaneLife.evening(0, HOURS) == 0.0 and LaneLife.evening(239_000, HOURS) == 0.0, "it's day for as long as the day holds")
	fails += _ok(is_equal_approx(LaneLife.evening(300_000, HOURS), 0.5), "halfway through the turn it's half evening")
	fails += _ok(LaneLife.evening(361_000, HOURS) == 1.0 and LaneLife.evening(599_000, HOURS) == 1.0, "then it's evening")
	fails += _ok(is_equal_approx(LaneLife.evening(660_000, HOURS), 0.5) and LaneLife.evening(720_000, HOURS) == 0.0, "and it comes round to day again")
	var worst := 0.0
	for i in range(0, 720_000, 200):
		worst = maxf(worst, absf(LaneLife.evening(i + 200, HOURS) - LaneLife.evening(i, HOURS)))
	fails += _ok(worst < 0.005, "it never jumps")
	return fails


static func _light() -> int:
	var fails := 0
	fails += _ok(LaneLife.on_someone(1.0, 0.0, 0.0).is_equal_approx(Color.WHITE), "in the sun you're as you are")
	fails += _ok(LaneLife.on_someone(0.0, 0.0, 0.0).get_luminance() < 0.9, "in the shade you're darker")
	fails += _ok(LaneLife.on_someone(1.0, 1.0, 1.0).get_luminance() > LaneLife.on_someone(1.0, 0.0, 1.0).get_luminance() + 0.2, "by evening it's the lamps that light you, not the sun")
	return fails


static func _walkers() -> int:
	var fails := 0
	var r := { "speed": 10.0, "stops": [[0, 0, 5.0, 0, -1], [100, 0]] }
	var a := LaneLife.walker_at(r, 2000)
	fails += _ok(not a["moving"] and a["pos"] == Vector2.ZERO and a["face"] == Vector2(0, -1), "someone stopped at a shop looks at it")
	a = LaneLife.walker_at(r, 10_000)
	fails += _ok(a["moving"] and (a["pos"] as Vector2).is_equal_approx(Vector2(50, 0)) and is_equal_approx(a["gone"], 50.0), "then walks on, by the ground covered")
	a = LaneLife.walker_at(r, 20_000)
	fails += _ok((a["pos"] as Vector2).is_equal_approx(Vector2(50, 0)) and (a["face"] as Vector2).x < 0.0, "and back round to where they began")
	fails += _ok(LaneLife.walker_at(r, 25_000)["pos"] == Vector2.ZERO, "and round again")
	fails += _ok(not LaneLife.walker_at({ "stops": [[3, 4, 1, 0, 1]] }, 99_000)["moving"], "someone with one place stays there")
	fails += _ok(LaneLife.row_of(Vector2.LEFT) == [1, true] and LaneLife.row_of(Vector2.UP) == [2, false], "everyone faces the way they're going")
	return fails


static func _the_lane() -> int:
	var fails := 0
	var d := WorldData.load_json("res://tests/world_fixtures/bazaar_lane.json")
	var solids := Solids.build(d, [], d["collision"])
	var body := float(d["collision"]["body_radius"])
	var bounds := WorldData.bounds_rect(d)
	var where := ""
	for w: Dictionary in d["lane"]["walkers"]:
		for i in 1200:
			var s := LaneLife.walker_at(w, i * 250)
			var p: Vector2 = s["pos"]
			if s["moving"] and Solids.resolve(p, body - 2.0, solids, bounds, 2.0).distance_to(p) > 0.5:
				where = "%s at %s" % [w["who"], p]
	fails += _ok(where == "", "nobody's round goes through anything %s" % where)
	var grid := NavGrid.build(solids, bounds, body, 2.0, 12.0)
	var from := WorldData.to_vec2(d["player_spawn"])
	var stuck := ""
	for p: Dictionary in d["props"]:
		if p["type"] in ["lane_shop", "lane_sign"]:
			var to := WorldData.to_vec2(p["position"]) + Vector2(0, 26)
			if Solids.resolve(to, body, solids, bounds, 2.0).distance_to(to) > 0.5 or grid.find_path(from, to, 6000).is_empty():
				stuck += " " + String(p["id"])
	for s: Dictionary in d["seats"]:
		var off := WorldData.to_vec2(s["off"])
		if Solids.resolve(off, body, solids, bounds, 2.0).distance_to(off) > 0.5 or grid.find_path(from, off, 6000).is_empty():
			stuck += " " + String(s["id"])
	fails += _ok(stuck == "", "every shop and seat can be walked to%s" % stuck)
	return fails
