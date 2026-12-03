class_name TestSteamVillage
## Tests for Steamhollow's rules for finding each other in the fog (SteamVillage): the mist over the Grand Soak, who
## comes out steaming, whom your companion hears, and the fog bell's shiver.


static func run_all() -> int:
	var fails := 0
	print("TestSteamVillage")
	fails += _test_company()
	fails += _test_ease()
	fails += _test_steams()
	fails += _test_unseen()
	fails += _test_ripple()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_company() -> int:
	var f := 0
	f += _ok(SteamVillage.company_radius(0, 96.0, 44.0, 250.0) == 0.0, "nobody in the Soak: the mist stays")
	f += _ok(SteamVillage.company_radius(1, 96.0, 44.0, 250.0) == 96.0, "one soaker: a small clearing over the water")
	f += _ok(SteamVillage.company_radius(3, 96.0, 44.0, 250.0) == 184.0, "three: wider")
	f += _ok(SteamVillage.company_radius(10, 96.0, 44.0, 250.0) == 250.0, "a full Soak: as wide as it goes")
	return f


static func _test_ease() -> int:
	var f := 0
	var r := 0.0
	for i in 20:
		r = SteamVillage.ease_toward(r, 100.0, 0.1, 200.0, 4.0, 40.0)
	f += _ok(is_equal_approx(r, 100.0), "it opens over a couple of seconds (%.1f)" % r)
	var down := SteamVillage.ease_toward(r, 0.0, 1.0, 200.0, 4.0, 40.0)
	f += _ok(is_equal_approx(down, 95.0), "and closes slowly after people climb out (%.1f)" % down)
	f += _ok(SteamVillage.ease_toward(10.0, 0.0, 100.0, 200.0, 4.0, 40.0) == 0.0, "never past where it's going")
	return f


static func _test_steams() -> int:
	var f := 0
	f += _ok(SteamVillage.steams(5.0, 20.0, 120.0) == 0.0, "a quick dip: no steam")
	f += _ok(SteamVillage.steams(20.0, 20.0, 120.0) == 120.0, "a real soak: you come out steaming")
	return f


static func _test_unseen() -> int:
	var f := 0
	var me := Vector2(0, 0)
	f += _ok(SteamVillage.unseen_nearest(me, [], 170.0, 900.0) == -1, "nobody about: nobody to hear")
	var others := [Vector2(100, 0), Vector2(600, 0), Vector2(400, 300), Vector2(2000, 0)]
	f += _ok(SteamVillage.unseen_nearest(me, others, 170.0, 900.0) == 2, "the nearest one you can't see (%d)" % SteamVillage.unseen_nearest(me, others, 170.0, 900.0))
	f += _ok(SteamVillage.unseen_nearest(me, [Vector2(100, 0)], 170.0, 900.0) == -1, "not someone right beside you")
	f += _ok(SteamVillage.unseen_nearest(me, [Vector2(2000, 0)], 170.0, 900.0) == -1, "not someone out of hearing")
	f += _ok(SteamVillage.unseen_nearest(me, [null, Vector2(300, 0)], 170.0, 900.0) == 1, "and passes anything that isn't a place")
	return f


static func _test_ripple() -> int:
	var f := 0
	f += _ok(SteamVillage.ripple(-0.1, 7.0, 240.0) == Vector2.ZERO, "nothing before it's rung")
	var early := SteamVillage.ripple(0.5, 7.0, 240.0)
	var mid := SteamVillage.ripple(2.5, 7.0, 240.0)
	var late := SteamVillage.ripple(6.0, 7.0, 240.0)
	f += _ok(early.x > 0.0 and early.x < mid.x and is_equal_approx(mid.x, 240.0), "it spreads out fast (%.0f, %.0f)" % [early.x, mid.x])
	f += _ok(early.y == 1.0 and late.y < mid.y and late.y > 0.0, "then fades (%.2f, %.2f)" % [mid.y, late.y])
	f += _ok(SteamVillage.ripple(7.0, 7.0, 240.0) == Vector2.ZERO, "and is gone")
	return f
