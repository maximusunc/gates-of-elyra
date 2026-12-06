class_name TestHzMeadow
## Tests for Farmeadow's living rules (HzMeadow): the shared wind, the mills turning into it, kites down it, hide and
## seek in the hay, the long walk.

const WIND := {"base_deg": 235.0, "day_swing": 50.0, "veer_deg": 35.0, "veer_period_s": 5400.0, "gust_period_s": 310.0,
	"lull_every_s": 900.0, "lull_s": 110.0, "lull_floor": 0.05, "still_below": 0.15, "salt": 15}
const T0 := 1764892800000   # 2025-12-05 00:00 UTC


static func run_all() -> int:
	var fails := 0
	print("TestHzMeadow")
	fails += _test_wind()
	fails += _test_mills()
	fails += _test_kites()
	fails += _test_hay()
	fails += _test_walk()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_wind() -> int:
	var f := 0
	var a := HzMeadow.wind_at(T0 + 12345, WIND)
	f += _ok(a == HzMeadow.wind_at(T0 + 12345, WIND), "the wind is a pure function of the clock (everyone sees the same)")
	var in_range := true
	var lulls := 0
	var strong := 0
	var max_turn := 0.0
	var prev := HzMeadow.wind_at(T0, WIND)
	for s in range(0, 86400, 10):
		var w := HzMeadow.wind_at(T0 + s * 1000, WIND)
		if w.x < 0.0 or w.x >= 360.0 or w.y < 0.0 or w.y > 1.0:
			in_range = false
		if HzMeadow.is_lull(w.y, WIND):
			lulls += 1
		if w.y > 0.8:
			strong += 1
		max_turn = maxf(max_turn, absf(angle_difference(deg_to_rad(prev.x), deg_to_rad(w.x))))
		prev = w
	f += _ok(in_range, "bearing 0..360, strength 0..1, all day")
	f += _ok(lulls > 400 and lulls < 2500, "there are lulls, but not too many (%d of 8640 samples)" % lulls)
	f += _ok(strong > 200, "and breezy spells (%d)" % strong)
	f += _ok(rad_to_deg(max_turn) < 10.0, "the wind veers slowly within a day (%.1f deg in 10 s at most)" % rad_to_deg(max_turn))
	var d1 := HzMeadow.wind_at(T0 + 3600000, WIND).x
	var d2 := HzMeadow.wind_at(T0 + 86400000 + 3600000, WIND).x
	f += _ok(not is_equal_approx(d1, d2), "each day has its own prevailing wind")
	# a lull is soft at its edges
	var lf := 1.0
	var seen_mid := false
	for s in range(0, 900, 1):
		var l := HzMeadow.lull_factor(T0 + s * 1000, WIND)
		if l < 0.99 and l > 0.1:
			seen_mid = true
		lf = minf(lf, l)
	f += _ok(lf < 0.1 and seen_mid, "one soft lull in each quarter hour")
	var dn := HzMeadow.downwind(270.0)   # from the west: blows east
	f += _ok(dn.distance_to(Vector2(1, 0)) < 0.001, "a west wind blows east")
	f += _ok(HzMeadow.downwind(0.0).distance_to(Vector2(0, 1)) < 0.001, "a north wind blows south")
	return f


static func _test_mills() -> int:
	var f := 0
	var cap := HzMeadow.turn_cap(0.0, 90.0, 5.0, 1.0)
	f += _ok(is_equal_approx(cap, deg_to_rad(5.0)), "a cap turns a few degrees a second toward the wind")
	cap = HzMeadow.turn_cap(deg_to_rad(10.0), 350.0, 5.0, 1.0)
	f += _ok(is_equal_approx(cap, deg_to_rad(5.0)), "the short way round")
	f += _ok(is_equal_approx(HzMeadow.turn_cap(deg_to_rad(88.0), 90.0, 5.0, 1.0), deg_to_rad(90.0)), "and settles exactly")
	var cfg := WIND.duplicate()
	cfg["sail_rate"] = 1.5
	cfg["unseen_rate"] = 0.35
	f += _ok(is_equal_approx(HzMeadow.sail_step(0.2, 0.05, 1.0, true, cfg), 0.2), "in a lull the sails you're watching stand still")
	f += _ok(HzMeadow.sail_step(0.2, 0.05, 1.0, false, cfg) > 0.2, "...but one nobody's looking at shifts a little")
	f += _ok(is_equal_approx(HzMeadow.sail_step(0.0, 1.0, 0.5, true, cfg), 0.75), "in a breeze they go round with it")
	f += _ok(HzMeadow.sail_frame(0.0, 4) == 0 and HzMeadow.sail_frame(0.99, 4) == 3 and HzMeadow.sail_frame(1.2, 4) == 0, "the phase picks a sail frame")
	return f


static func _test_kites() -> int:
	var f := 0
	var cfg := {"line": [60.0, 120.0], "height": [44.0, 200.0], "sway": 24.0, "sway_period_s": 7.0}
	var post := Vector2(100, 100)
	var calm := HzMeadow.kite_pose(post, T0, Vector2(270.0, 0.0), 0, false, cfg)
	var breezy := HzMeadow.kite_pose(post, T0, Vector2(270.0, 1.0), 0, false, cfg)
	f += _ok((calm["ground"] as Vector2).x > post.x and (breezy["ground"] as Vector2).x > post.x, "a kite flies downwind of its post (east, in a west wind)")
	f += _ok(float(breezy["height"]) > float(calm["height"]) + 100.0, "high in a breeze, low in a lull")
	var a := HzMeadow.kite_pose(post, T0 + 1500, Vector2(270.0, 0.7), 0, true, cfg)
	var b := HzMeadow.kite_pose(post + Vector2(50, 0), T0 + 1500, Vector2(270.0, 0.7), 3, true, cfg)
	f += _ok(((a["ground"] as Vector2) - post).distance_to((b["ground"] as Vector2) - post - Vector2(50, 0)) < 0.01, "two kites up together sway in step")
	var c := HzMeadow.kite_pose(post + Vector2(50, 0), T0 + 1500, Vector2(270.0, 0.7), 3, false, cfg)
	f += _ok(((a["ground"] as Vector2) - post).distance_to((c["ground"] as Vector2) - post - Vector2(50, 0)) > 0.5, "alone, each has its own sway")
	return f


static func _test_hay() -> int:
	var f := 0
	var stacks := [Vector2(0, 0), Vector2(200, 0), Vector2(0, 200), Vector2(600, 600)]
	var me := Vector2(100, 100)
	var seen := {}
	for seed in 40:
		var h := HzMeadow.hide_spot(stacks, me, 1, seed)
		seen[int(h["index"])] = true
		var st: Vector2 = stacks[int(h["index"])]
		var spot: Vector2 = h["spot"]
		if spot.distance_to(me) <= st.distance_to(me):
			f += _ok(false, "it hides on the far side of the stack from you")
	f += _ok(not seen.has(1) and not seen.has(3), "never behind the last stack, nor one too far off")
	f += _ok(seen.has(0) and seen.has(2), "the rest are all used")
	var eye := Vector2(100, 400)
	var h2 := HzMeadow.hide_spot([Vector2(100, 0)], Vector2(100, 200), -1, 3, 24.0, 80.0, 420.0, eye)
	f += _ok((h2["spot"] as Vector2).distance_to(Vector2(100, -24)) < 0.01, "seen from the camera's eye, it hides on the far side from the eye")
	f += _ok(int(HzMeadow.hide_spot([Vector2(10, 0)], Vector2.ZERO, -1, 1)["index"]) == -1, "nothing near enough: no hiding place")
	f += _ok(HzMeadow.found(Vector2.ZERO, Vector2(30, 30), 46.0) and not HzMeadow.found(Vector2.ZERO, Vector2(50, 30), 46.0), "found when you're beside it")
	var d := HzMeadow.hay_find(20427, 4, 23)
	f += _ok(d >= 0 and d < 4 and d == int(DayClock.shuffle(20427, 4, 1, 23)[0]), "today's find is DayClock's shuffle (the server's twin)")
	return f


static func _test_walk() -> int:
	var f := 0
	var keep := Vector2(40, -1840)
	f += _ok(HzMeadow.walk_counts(1000, 21000, keep + Vector2(10, 10), keep, 120.0, 18.0), "set out, walked, at the door: it counts")
	f += _ok(not HzMeadow.walk_counts(-1, 21000, keep, keep, 120.0, 18.0), "never set out: no")
	f += _ok(not HzMeadow.walk_counts(10000, 21000, keep, keep, 120.0, 18.0), "too quick: no")
	f += _ok(not HzMeadow.walk_counts(1000, 21000, keep + Vector2(0, 300), keep, 120.0, 18.0), "not at the door yet: no")
	return f
