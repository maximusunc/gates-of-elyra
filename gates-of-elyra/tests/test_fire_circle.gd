class_name TestFireCircle
## Tests for FireCircle, the pure half of Dozewood's Hollow Fire: its warmth follows how many sit round it
## (building up quickly, burning down slowly, never out), and the dreams of the sitters' companions rise in the
## smoke one at a time, taking turns.


static func run_all() -> int:
	var fails := 0
	print("TestFireCircle")
	fails += _test_target()
	fails += _test_builds_up_and_burns_down()
	fails += _test_reads_its_numbers()
	fails += _test_dreams_take_turns()
	fails += _test_no_dreams_no_pictures()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _run(fc: FireCircle, seconds: float, sitters: int) -> float:
	var t := 0.0
	while t < seconds:
		fc.update(0.1, sitters)
		t += 0.1
	return fc.warmth


static func _test_target() -> int:
	var f := 0
	var fc := FireCircle.new()
	f += _ok(is_equal_approx(fc.warmth, FireCircle.DEFAULTS["embers"]), "it starts as banked embers")
	f += _ok(fc.target(0) > 0.0, "nobody here: still embers, never out")
	f += _ok(fc.target(1) > fc.target(0) and fc.target(2) > fc.target(1), "each sitter warms it more")
	f += _ok(is_equal_approx(fc.target(40), 1.0), "a crowd makes it full, no more")
	f += _ok(is_equal_approx(fc.target(-3), fc.target(0)), "a nonsense count is nobody")
	return f


static func _test_builds_up_and_burns_down() -> int:
	var f := 0
	var fc := FireCircle.new()
	var up := _run(fc, 6.0, 3)
	f += _ok(up > 0.6, "three sitters build it up within a few seconds (%.2f)" % up)
	var settled := _run(fc, 30.0, 3)
	f += _ok(absf(settled - fc.target(3)) < 0.01, "and it settles at their warmth")
	var after := _run(fc, 6.0, 0)
	f += _ok(after > 0.75 * settled, "it burns down slowly when they get up (%.2f after 6 s)" % after)
	var late := _run(fc, 400.0, 0)
	f += _ok(absf(late - fc.target(0)) < 0.01, "and in the end it's embers again")
	return f


static func _test_reads_its_numbers() -> int:
	var f := 0
	var fc := FireCircle.new({ "embers": 0.1, "per_sitter": 0.5, "tell_every": "3" })
	f += _ok(is_equal_approx(fc.warmth, 0.1) and is_equal_approx(fc.target(1), 0.6), "the spec's numbers are used")
	f += _ok(is_equal_approx(fc.param("tell_every"), 3.0), "even given as strings")
	f += _ok(is_equal_approx(fc.param("fall_seconds"), FireCircle.DEFAULTS["fall_seconds"]), "missing ones are the defaults")
	return f


static func _test_dreams_take_turns() -> int:
	var f := 0
	var fc := FireCircle.new({ "tell_first": 1.0, "tell_every": 2.0 })
	var dreams := ["crooked_arch", "", "three_stones"]
	var shown: Array = []
	var t := 0.0
	while t < 9.05:
		var d := fc.next_dream(0.1, dreams)
		if d != "":
			shown.append([snappedf(t, 0.1), d])
		t += 0.1
	f += _ok(shown.size() == 5, "one dream every couple of seconds (%s)" % str(shown))
	f += _ok(shown.size() > 0 and float(shown[0][0]) >= 0.85 and float(shown[0][0]) <= 1.05, "the first comes soon after sitting down")
	var order: Array = shown.map(func(s: Array) -> String: return String(s[1]))
	f += _ok(order.slice(0, 4) == ["crooked_arch", "three_stones", "crooked_arch", "three_stones"], "the sitters take turns, skipping one with no dream")
	return f


static func _test_no_dreams_no_pictures() -> int:
	var f := 0
	var fc := FireCircle.new({ "tell_first": 1.0 })
	var any := false
	for i in 100:
		if fc.next_dream(0.1, ["", ""]) != "" or fc.next_dream(0.1, []) != "":
			any = true
	f += _ok(not any, "nobody has dreamed: just smoke")
	# Someone with a dream sits down: the first picture waits `tell_first` again, not straight away.
	var first := fc.next_dream(0.1, ["arch"])
	f += _ok(first == "", "a dream doesn't pop up the instant its dreamer sits")
	return f
