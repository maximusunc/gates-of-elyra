class_name TestCkAlmanac
## Tests for CLICKTON's own rules (CkAlmanac, docs/worlds/clickton.md). The STAGGER vector is shared with the server's
## twin (server/test/clickton_living_test.exs): keep them equal.


static func run_all() -> int:
	var fails := 0
	print("TestCkAlmanac")
	fails += _test_yard()
	fails += _test_wall()
	fails += _test_rebuild()
	fails += _test_burst()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_yard() -> int:
	var f := 0
	var u := CkAlmanac.stagger(4, 1000, 500, 100)
	f += _ok(u == [1800, 1700, 1600, 1500], "the top step comes off first, then one every `apart` (shared vector)")
	f += _ok(CkAlmanac.steps_on(u, 0) == 4, "all four on before any is due")
	f += _ok(CkAlmanac.steps_on(u, 1500) == 3, "the top step is off at its time")
	f += _ok(CkAlmanac.steps_on(u, 1650) == 2, "then the next")
	f += _ok(CkAlmanac.steps_on(u, 1800) == 0, "and the model is bare when the first step comes off")
	f += _ok(CkAlmanac.steps_on([5000, 100, 6000], 1000) == 1, "a gap stops the count: only the run from the bottom is on")
	f += _ok(CkAlmanac.steps_on([], 0) == 0, "no steps, nothing on")
	f += _ok(CkAlmanac.next_off(u, 1550) == 1600, "the next step to come off")
	f += _ok(CkAlmanac.next_off(u, 1900) == -1, "none when bare")
	f += _ok(CkAlmanac.next_model(5, 6) == 0 and CkAlmanac.next_model(2, 6) == 3 and CkAlmanac.next_model(3, 0) == 0,
		"the plan's next page wraps round")
	return f


static func _test_wall() -> int:
	var f := 0
	f += _ok(CkAlmanac.slot_center(0, -960, 636, 57, 3, 8, 6) == Vector2(-956, 621), "slot 0 is the top course's first brick")
	f += _ok(CkAlmanac.slot_center(57 * 2 + 3, -960, 636, 57, 3, 8, 6) == Vector2(-932, 633), "the bottom course")
	f += _ok(CkAlmanac.nearest_col(-955, -960, 57, 8) == 0 and CkAlmanac.nearest_col(1000, -960, 57, 8) == 56
		and CkAlmanac.nearest_col(-2000, -960, 57, 8) == 0, "the nearest column, clamped")
	f += _ok(CkAlmanac.nearest_slot([10, 60, 120], 2, 57) == 60, "the nearest set brick by column (60 is column 3)")
	f += _ok(CkAlmanac.nearest_slot([], 2, 57) == -1, "none on an empty wall")
	f += _ok(CkAlmanac.about_days(0.2) == "a little while" and CkAlmanac.about_days(1.0) == "a day"
		and CkAlmanac.about_days(3.2) == "3 days", "words for how long")
	return f


static func _test_rebuild() -> int:
	var f := 0
	f += _ok(CkAlmanac.str_hash("") == 2166136261 and CkAlmanac.str_hash("a") == 3826002220, "FNV-1a over the bytes")
	var changed := 0
	var stable := true
	for i in 200:
		var id := "b%d" % i
		var a := CkAlmanac.rebuilt_color(id, 20800, 12, 0.06, 40)
		stable = stable and a == CkAlmanac.rebuilt_color(id, 20800, 12, 0.06, 40)
		stable = stable and a >= -1 and a < 12
		if CkAlmanac.changed_between(id, 20800, 20801, 12, 0.06, 40):
			changed += 1
	f += _ok(stable, "a building's colour on a day is stable and in the palette")
	f += _ok(changed >= 3 and changed <= 30, "a few buildings in two hundred are rebuilt overnight (%d)" % changed)
	f += _ok(not CkAlmanac.changed_between("b1", 20801, 20801, 12, 0.06, 40), "nothing changes within a day")
	f += _ok(CkAlmanac.rebuilt_color("b1", 20800, 0, 0.06, 40) == -1 and CkAlmanac.rebuilt_color("b1", 20800, 12, 0.0, 40) == -1,
		"no palette or no rate: its own colour")
	# with a look-back, a rebuilt colour holds until the next rebuild
	var held := 0
	for i in 100:
		var id := "h%d" % i
		var c0 := CkAlmanac.rebuilt_color(id, 20800, 12, 0.06, 40)
		var c1 := CkAlmanac.rebuilt_color(id, 20801, 12, 0.06, 40)
		if c0 >= 0 and c0 == c1:
			held += 1
	f += _ok(held > 20, "most rebuilt buildings keep their colour the next day (%d)" % held)
	return f


static func _test_burst() -> int:
	var f := 0
	f += _ok(CkAlmanac.burst_offset(3, 14, 0.0, 16).length() < 0.001 and CkAlmanac.burst_offset(3, 14, 1.0, 16).length() < 0.001,
		"the burst starts and ends on the companion")
	var far := 0.0
	for i in 14:
		far = maxf(far, CkAlmanac.burst_offset(i, 14, 0.5, 16).length())
	f += _ok(far > 12.0, "and flies out in the middle")
	f += _ok(CkAlmanac.burst_offset(0, 14, 0.5, 16) != CkAlmanac.burst_offset(7, 14, 0.5, 16), "every brick on its own arc")
	return f
