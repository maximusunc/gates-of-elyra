class_name TestLrSky
## Tests for LOFTREACH's small rules for living up there (LrSky): today's cloud picture and the lost kite's day (both
## DayClock, so the server agrees), the bird's view, the wind and the vanes, kites, bridges giving, and the drop.


static func run_all() -> int:
	var fails := 0
	print("TestLrSky")
	fails += _test_cloud_today()
	fails += _test_view()
	fails += _test_wind()
	fails += _test_kite()
	fails += _test_bridge()
	fails += _test_drop()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


const CLOUD_RULE := { "mode": "shuffle", "per_day": 1, "salt": 1220 }
const LOST_RULE := { "mode": "shuffle", "per_day": 1, "salt": 1222, "occasional": { "every": 6, "salt": 1223 } }


static func _test_cloud_today() -> int:
	var f := 0
	var seen_isl := {}
	var seen_shape := {}
	for day in range(20000, 20016):
		var t := LrSky.cloud_today(day, 8, CLOUD_RULE, 8, 1221)
		f += _ok(int(t["island"]) == int(DayClock.pick(day, 8, CLOUD_RULE)[0]), "day %d: the picture's island is the find's (the server's rule)" % day) if day < 20002 else 0
		seen_isl[int(t["island"])] = true
		seen_shape[int(t["shape"])] = true
		if day == 20000:
			f += _ok(t == LrSky.cloud_today(day, 8, CLOUD_RULE, 8, 1221), "the same day gives the same picture (every screen agrees)")
	f += _ok(seen_isl.size() == 8, "over eight days the clouds draw over every island once (%d)" % seen_isl.size())
	f += _ok(seen_shape.size() == 8, "...and draw every picture once (%d)" % seen_shape.size())
	f += _ok(int(LrSky.cloud_today(1, 0, CLOUD_RULE, 0, 1)["island"]) == -1, "no islands, no picture")
	return f


static func _test_view() -> int:
	var f := 0
	var view := Vector2(640, 360)
	f += _ok(LrSky.in_view(Vector2(700, 0), Vector2.ZERO, view, 0.38, 40.0), "zoomed out to 0.38 the bird sees 700 px off")
	f += _ok(not LrSky.in_view(Vector2(700, 0), Vector2.ZERO, view, 1.0, 40.0), "...which no ground-level view holds")
	f += _ok(not LrSky.in_view(Vector2(0, 470), Vector2.ZERO, view, 0.38, 40.0), "the margin keeps the edge of the view out")
	var t := 0.0
	for i in 10:
		t = LrSky.see_step(t, true, 0.1)
	f += _ok(absf(t - 1.0) < 0.001, "looking fills the clock")
	t = LrSky.see_step(t, false, 0.3)
	f += _ok(absf(t - 0.7) < 0.001 and LrSky.see_step(0.1, false, 1.0) == 0.0, "looking away backs it off, never below nothing")
	return f


static func _test_wind() -> int:
	var f := 0
	var odd := 0
	var spots := {}
	for day in range(19998, 20058):
		var s := LrSky.turned_spot(day, 6, LOST_RULE)
		if s >= 0:
			odd += 1
			spots[s] = true
		f += _ok(s == (DayClock.pick(day, 6, LOST_RULE)[0] if not DayClock.pick(day, 6, LOST_RULE).is_empty() else -1), "day %d agrees with the find's rule" % day) if day < 20000 else 0
	f += _ok(odd == 10, "the wind turns one day in six (%d in 60)" % odd)
	f += _ok(spots.size() >= 4, "...blowing toward different places (%d)" % spots.size())
	var normal := Vector2(0.934, -0.356)
	f += _ok(LrSky.wind_dir(normal, Vector2.INF, Vector2(100, 100)).is_equal_approx(normal.normalized()), "an ordinary day: the usual wind, up and to the right")
	var d := LrSky.wind_dir(normal, Vector2(0, -500), Vector2(0, 0))
	f += _ok(d.is_equal_approx(Vector2(0, -1)), "a turned day: every vane points at the far thing")
	var a0 := LrSky.vane_angle(Vector2.RIGHT, 0.0, 0.0, 0.1)
	var worst := 0.0
	for i in 200:
		worst = maxf(worst, absf(LrSky.vane_angle(Vector2.RIGHT, float(i) * 0.37, 1.0, 0.1)))
	f += _ok(absf(a0) < 0.2 and worst < 0.14 and worst > 0.05, "a vane swings a little round its heading (%.3f)" % worst)
	var e := LrSky.ease_angle(PI - 0.1, -PI + 0.1, 10.0, 2.0)
	f += _ok(absf(wrapf(e - (-PI + 0.1), -PI, PI)) < 0.01, "a vane turns the short way round")
	return f


static func _test_kite() -> int:
	var f := 0
	var a := Vector2(100, 200)
	f += _ok(LrSky.kite_tip(a, 200.0, Vector2.RIGHT, 0.0, 3.0, 1.0).is_equal_approx(a), "a kite not let out lies at its stake")
	var tip := LrSky.kite_tip(a, 200.0, Vector2.RIGHT, 1.0, 0.0, 0.0)
	f += _ok(tip.x > a.x + 100.0 and tip.y < a.y - 140.0, "let out in an east wind it flies up and to the right (%s)" % str(tip))
	var west := LrSky.kite_tip(a, 200.0, Vector2.LEFT, 1.0, 0.0, 0.0)
	f += _ok(west.x < a.x - 100.0 and west.y < a.y - 140.0, "a west wind takes it the other way, still up")
	var half := LrSky.kite_tip(a, 200.0, Vector2.RIGHT, 0.5, 0.0, 0.0)
	f += _ok(half.distance_to(a) < tip.distance_to(a) * 0.6, "half let out, half as far")
	return f


static func _test_bridge() -> int:
	var f := 0
	var a := Vector2(0, 0)
	var b := Vector2(300, 0)
	f += _ok(absf(LrSky.along(Vector2(120, 20), a, b, 40.0) - 120.0) < 0.01, "a foot on the deck is found along it")
	f += _ok(LrSky.along(Vector2(120, 60), a, b, 40.0) < 0.0 and LrSky.along(Vector2(-10, 0), a, b, 40.0) < 0.0, "a foot off the deck is not")
	f += _ok(LrSky.bridge_dip(150.0, 300.0, PackedFloat32Array(), 6.0, 46.0) == 0.0, "an empty bridge doesn't dip")
	var mid := LrSky.bridge_dip(150.0, 300.0, PackedFloat32Array([150.0]), 6.0, 46.0)
	var away := LrSky.bridge_dip(40.0, 300.0, PackedFloat32Array([150.0]), 6.0, 46.0)
	var end := LrSky.bridge_dip(0.0, 300.0, PackedFloat32Array([10.0]), 6.0, 46.0)
	f += _ok(mid > 5.0 and away < 0.6 and end == 0.0, "it dips under the foot, not far off, and never at its posts (%.2f %.2f)" % [mid, away])
	var near_end := LrSky.bridge_dip(30.0, 300.0, PackedFloat32Array([30.0]), 6.0, 46.0)
	f += _ok(near_end < mid * 0.8, "a step near the end dips less than one in the middle")
	var crowd := LrSky.bridge_dip(150.0, 300.0, PackedFloat32Array([140.0, 150.0, 160.0, 150.0]), 6.0, 46.0)
	f += _ok(crowd <= 6.0 * 1.6 + 0.001 and crowd > mid, "a crowd dips it more, but only so far")
	return f


static func _test_drop() -> int:
	var f := 0
	var v0 := LrSky.drop_view(Vector2(10, 10), Vector2(0, 230), 0.82, 0.0)
	var v1 := LrSky.drop_view(Vector2(10, 10), Vector2(0, 230), 0.82, 1.0)
	f += _ok((v0["center"] as Vector2).is_equal_approx(Vector2(10, 10)) and is_equal_approx(float(v0["zoom"]), 1.0), "lying down, the view starts at the hammock")
	f += _ok((v1["center"] as Vector2).is_equal_approx(Vector2(10, 240)) and is_equal_approx(float(v1["zoom"]), 0.82), "...and drifts out over the drop")
	f += _ok(LrSky.part_alpha(0.0, 300.0, 1.0) == 0.0 and LrSky.part_alpha(400.0, 300.0, 1.0) == 1.0, "the cloud parts right open over the gap, not beyond it")
	f += _ok(LrSky.part_alpha(0.0, 300.0, 0.0) == 1.0, "closed, every cloud shows")
	var c := LrSky.below_center(Vector2(0, 500), Vector2(0, 500), 0.3)
	var moved := LrSky.below_center(Vector2(0, 500), Vector2(100, 500), 0.3)
	f += _ok(c.is_equal_approx(Vector2(0, 500)) and absf((moved.x - 100.0) - (-30.0)) < 0.01, "the world below slides only a third as far as the ground: it's a long way down")
	return f
