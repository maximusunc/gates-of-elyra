class_name TestEbbAlmanac
## Tests for EBBMERE's small rules for living on the flats (EbbAlmanac): sea-sparkle days, the note in today's
## bottle, wet sand, and the lamplighters' bench view.


static func run_all() -> int:
	var fails := 0
	print("TestEbbAlmanac")
	fails += _test_sparkle()
	fails += _test_notes()
	fails += _test_wet()
	fails += _test_view()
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


static func _test_notes() -> int:
	var f := 0
	f += _ok(EbbAlmanac.note_index(20786, 0) == -1, "no notes, no note")
	var seen := {}
	for d in range(20786, 20786 + 14):
		seen[EbbAlmanac.note_index(d, 14, 5)] = true
	f += _ok(seen.size() == 14, "every note comes round once in as many days")
	f += _ok(EbbAlmanac.note_index(20787, 14, 5) == posmod(EbbAlmanac.note_index(20786, 14, 5) + 1, 14),
		"the next day brings the next note")
	f += _ok(EbbAlmanac.note_index(-3, 14, 0) == 11 and EbbAlmanac.note_index(20786, 14, 5) == (20786 + 5) % 14,
		"before the epoch it still counts round (posmod)")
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
