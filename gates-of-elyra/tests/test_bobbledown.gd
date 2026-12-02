class_name TestBobbledown
## Tests for BOBBLEDOWN's own pure rules (docs/worlds/bobbledown.md): the Lullaby Stand's listener (LullabyListener) and
## bubble-gazing on the dreaming pillows (BubbleGaze).


static func run_all() -> int:
	var fails := 0
	print("TestBobbledown")
	fails += _test_lullaby_in_order()
	fails += _test_lullaby_forgiving()
	fails += _test_lullaby_gap()
	fails += _test_gaze_level()
	fails += _test_gaze_spawning()
	fails += _test_gaze_pictures()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _play(l: LullabyListener, notes: Array, t0: float, step: float) -> Array:
	var out: Array = []
	var t := t0
	for n in notes:
		out.append(l.hear(int(n), t))
		t += step
	return out


static func _test_lullaby_in_order() -> int:
	var fails := 0
	var l := LullabyListener.new([6, 5, 4, 3, 2, 1, 0], 12.0)
	var got := _play(l, [6, 5, 4, 3, 2, 1], 0.0, 1.0)
	fails += _ok(not got.has(true) and l.progress() == 6, "six notes in order: not yet (%d)" % l.progress())
	fails += _ok(l.hear(0, 6.0), "the seventh completes the lullaby")
	fails += _ok(l.progress() == 0, "and it starts listening again")
	got = _play(l, [6, 5, 4, 3, 2, 1, 0], 10.0, 2.0)
	fails += _ok(got == [false, false, false, false, false, false, true], "it can be played again: %s" % [got])
	fails += _ok(not LullabyListener.new([], 5.0).hear(0, 0.0), "no tune, nothing to finish")
	return fails


static func _test_lullaby_forgiving() -> int:
	var fails := 0
	var l := LullabyListener.new([6, 5, 4, 3, 2, 1, 0], 12.0)
	_play(l, [6, 5, 4], 0.0, 1.0)
	fails += _ok(not l.hear(4, 2.3) and l.progress() == 3, "the same note again at once is an echo, let pass")
	fails += _ok(not l.hear(4, 4.0) and l.progress() == 0, "the same note again later is a new start (not the first note)")
	_play(l, [6, 5, 1], 10.0, 1.0)
	fails += _ok(l.progress() == 0, "a wrong note starts listening again")
	_play(l, [6, 5, 4, 6], 20.0, 1.0)
	fails += _ok(l.progress() == 1, "a wrong note that is the first note counts as the start")
	var got := _play(l, [5, 4, 3, 2, 1, 0], 24.0, 1.0)
	fails += _ok(got[-1] == true, "and the lullaby carries on from it")
	return fails


static func _test_lullaby_gap() -> int:
	var fails := 0
	var l := LullabyListener.new([2, 1, 0], 5.0)
	l.hear(2, 0.0)
	l.hear(1, 4.0)
	fails += _ok(not l.hear(0, 9.5) and l.progress() == 0, "a note too long after the last one starts over")
	l.hear(2, 20.0)
	l.hear(1, 24.9)
	fails += _ok(l.hear(0, 29.8), "within the gap every time, it's whole")
	l.hear(2, 40.0)
	l.reset()
	fails += _ok(l.progress() == 0, "reset forgets")
	return fails


static func _test_gaze_level() -> int:
	var fails := 0
	var g := BubbleGaze.new({ "after": 4.0, "fade_in": 5.0, "fade_out": 2.0 })
	for i in 30:
		g.step(true, 0.1)
	fails += _ok(is_zero_approx(g.level), "nothing for the first few seconds of lying there")
	for i in 40:
		g.step(true, 0.1)
	fails += _ok(g.level > 0.5 and g.level < 0.7, "then it comes up slowly (%.2f)" % g.level)
	for i in 60:
		g.step(true, 0.1)
	fails += _ok(is_equal_approx(g.level, 1.0), "to full")
	g.step(false, 1.0)
	fails += _ok(is_equal_approx(g.level, 0.5), "getting up, it goes down gently (%.2f)" % g.level)
	g.step(true, 0.5)
	fails += _ok(is_equal_approx(g.level, 0.5), "lying back down waits again before it comes back")
	g.step(false, 5.0)
	fails += _ok(is_zero_approx(g.level) and g.count() == 0, "gone, and forgotten")
	return fails


static func _test_gaze_spawning() -> int:
	var fails := 0
	var g := BubbleGaze.new({ "after": 1.0, "fade_in": 0.5, "every": 2.0, "max": 3 })
	var started := 0
	for i in 20:
		g.step(true, 0.1)
		if g.spawn_due(0.1, started):
			started += 1
	fails += _ok(started == 1, "the first bubble comes as soon as it shows (%d)" % started)
	for i in 100:
		g.step(true, 0.1)
		if g.spawn_due(0.1, started):
			started += 1
	fails += _ok(started == 3 and g.count() == 3, "then one every few seconds, up to the most at once (%d)" % started)
	fails += _ok(not g.spawn_due(10.0, 3), "no more while the sky is full")
	fails += _ok(g.spawn_due(10.0, 2), "one drifts off, another can come")
	g.step(false, 0.1)
	fails += _ok(not g.spawn_due(10.0, 0), "none after you get up")
	return fails


static func _test_gaze_pictures() -> int:
	var fails := 0
	var comp := 0
	var repeats := 0
	var prev := -2
	for n in range(1, 41):
		var p := BubbleGaze.picture(n, 8)
		if p == BubbleGaze.COMPANION:
			comp += 1
		elif p == prev:
			repeats += 1
		if p != BubbleGaze.COMPANION and (p < 0 or p >= 8):
			fails += _ok(false, "bubble %d holds one of the pictures (%d)" % [n, p])
		if p != BubbleGaze.COMPANION:
			prev = p
	fails += _ok(comp == 8, "every fifth bubble holds your companion (%d of 40)" % comp)
	fails += _ok(repeats == 0, "the same picture never comes twice running")
	fails += _ok(BubbleGaze.picture(3, 8) == BubbleGaze.COMPANION, "the third is the first with your companion in it")
	fails += _ok(BubbleGaze.picture(2, 0) == BubbleGaze.COMPANION, "no pictures: just your companion")
	var seen := {}
	for n in range(1, 41):
		seen[BubbleGaze.picture(n, 5)] = true
	fails += _ok(seen.size() == 6, "with five pictures, every one shows up (%d kinds)" % seen.size())
	return fails
