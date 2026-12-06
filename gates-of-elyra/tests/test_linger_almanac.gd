class_name TestLingerAlmanac
## Tests for LINGERLONG's small rules for living there (LingerAlmanac): somebody's birthday, waving back, the
## fountain's jets, the bunting's string, and the view at the pool's edge.


static func run_all() -> int:
	var fails := 0
	print("TestLingerAlmanac")
	fails += _test_birthday()
	fails += _test_wave()
	fails += _test_swell()
	fails += _test_bunting()
	fails += _test_view()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_birthday() -> int:
	var f := 0
	var rule := { "occasional": { "every": 8, "salt": 120 } }
	var each_block_one := true
	for block in range(2600, 2620):   # days 20800 .. 20959
		var n := 0
		for i in 8:
			if LingerAlmanac.is_birthday(block * 8 + i, rule, 1):
				n += 1
		each_block_one = each_block_one and n == 1
	f += _ok(each_block_one, "exactly one birthday in every block of eight days")
	var same := true
	for d in range(20780, 20840):
		same = same and LingerAlmanac.is_birthday(d, rule, 1) == (DayClock.occasional(d, 8, 1, 120) >= 0)
	f += _ok(same, "it is the cake find's own rule (DayClock, the server's twin)")
	f += _ok(not LingerAlmanac.is_birthday(20800, {}, 1) and not LingerAlmanac.is_birthday(20800, rule, 0),
		"no rule or no cake: no birthday")
	var always := { "mode": "every" }
	f += _ok(LingerAlmanac.is_birthday(20800, always, 1), "a rule with no occasional block is every day")
	return f


static func _test_wave() -> int:
	var f := 0
	f += _ok(LingerAlmanac.waved_back(10.0, 13.0, 8.0), "a wave three seconds after another answers it")
	f += _ok(LingerAlmanac.waved_back(10.0, 18.0, 8.0), "right at the window's end still counts")
	f += _ok(not LingerAlmanac.waved_back(10.0, 18.5, 8.0), "later than the window doesn't")
	f += _ok(not LingerAlmanac.waved_back(13.0, 10.0, 8.0), "a wave before can't answer one after")
	f += _ok(not LingerAlmanac.waved_back(-INF, 10.0, 8.0), "with no wave before, nothing is answered")
	return f


static func _test_swell() -> int:
	var f := 0
	f += _ok(is_zero_approx(LingerAlmanac.swell_for(0.0, 1.3)), "no company: the jets as they are")
	f += _ok(is_equal_approx(LingerAlmanac.swell_for(0.5, 1.3), 0.65), "half the company, half the rise")
	f += _ok(is_equal_approx(LingerAlmanac.swell_for(4.0, 1.3), 1.3), "never past full company")
	f += _ok(is_zero_approx(LingerAlmanac.company_for(0, 0.25)) and is_equal_approx(LingerAlmanac.company_for(2, 0.25), 0.5),
		"each sitter adds a quarter")
	f += _ok(is_equal_approx(LingerAlmanac.company_for(9, 0.25), 1.0), "a full ring is full company, no more")
	var c := 0.0
	for i in 50:
		c = LingerAlmanac.ease_company(c, 1.0, 0.1, 5.0, 50.0)
	f += _ok(is_equal_approx(c, 1.0), "company comes up over the rise")
	c = LingerAlmanac.ease_company(c, 0.0, 5.0, 5.0, 50.0)
	f += _ok(is_equal_approx(c, 0.9), "and goes down slowly after they leave (%.2f)" % c)
	return f


static func _test_bunting() -> int:
	var f := 0
	var pts := LingerAlmanac.bunting(Vector2(-200, 100), Vector2(200, 100), 16.0, 14.0)
	f += _ok(pts.size() == 30, "a flag about every 14 px over 400 px (%d points)" % pts.size())
	f += _ok((pts[0] as Vector2).is_equal_approx(Vector2(-200, 100)) and (pts[-1] as Vector2).is_equal_approx(Vector2(200, 100)),
		"the string is tied at both posts")
	var mid: Vector2 = pts[pts.size() / 2]
	f += _ok(absf(mid.x) < 8.0 and absf(mid.y - 116.0) < 0.5, "it sags its full depth in the middle")
	var ordered := true
	for i in range(1, pts.size()):
		ordered = ordered and (pts[i] as Vector2).x > (pts[i - 1] as Vector2).x
	f += _ok(ordered, "the points run from one post to the other")
	return f


static func _test_view() -> int:
	var f := 0
	var v := 0.0
	for i in 600:
		v = LingerAlmanac.ease_view(v, true, 1.0 / 60.0, 1.4)
	f += _ok(v == 1.0, "sat there, the view settles all the way out")
	for i in 600:
		v = LingerAlmanac.ease_view(v, false, 1.0 / 60.0, 1.4)
	f += _ok(v == 0.0, "and home again when you get up")
	var home := Vector2(120, -456)
	var at0 := LingerAlmanac.view_at(home, Vector2(0, -380), 0.86, 0.0)
	var at1 := LingerAlmanac.view_at(home, Vector2(0, -380), 0.86, 1.0)
	f += _ok((at0["center"] as Vector2).is_equal_approx(home) and is_equal_approx(float(at0["zoom"]), 1.0), "at home: you, zoom 1")
	f += _ok((at1["center"] as Vector2).is_equal_approx(Vector2(120, -836)) and is_equal_approx(float(at1["zoom"]), 0.86),
		"all the way out: toward the edge, a little wider")
	return f
