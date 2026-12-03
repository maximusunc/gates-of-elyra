class_name TestBobbledown
## Tests for BOBBLEDOWN's own pure rules (docs/worlds/bobbledown.md): the Burbler's breathing (BurblerBreath), double
## bubbles (BubbleJoin), the Lullaby Stand's listener (LullabyListener) and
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
	fails += _test_breath_vectors()
	fails += _test_breath_flight()
	fails += _test_breath_lying()
	fails += _test_join()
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


## The Burbler's breathing, on twelve spots and salt 23 (the shipped spec's numbers).
static func _breath() -> BurblerBreath:
	var pos: Array = []
	for i in 12:
		pos.append([i * 100, 1000])
	return BurblerBreath.new({ "period": 240, "swell": 6, "rise": 24, "drift": 150, "land": 162, "keep": 5,
		"from": [0, -380], "height": 56, "radius": 17, "salt": 23, "positions": pos,
		"kinds": ["gumdrop", "puffling", "lollipop", "bubblebloom", "jellydome"], "rare": "bobbling", "rare_every": 24 })


static func _test_breath_vectors() -> int:
	var fails := 0
	var b := _breath()
	# The same vectors as server/test/bobbledown_test.exs (Server.Worlds.Bobbledown.Breath): keep them equal.
	var want := { 0: 10, 1: 3, 2: 6, 7: 9, 100: 0, 7333333: 3, 7333334: 10, -3: 1 }
	var got := {}
	for k in want:
		got[k] = b.spot(k)
	fails += _ok(got == want, "where each breath comes down matches the server's: %s" % [got])
	fails += _ok(b.landed_at(1764000000000) == 7349999 and b.landed_at(1764000161999) == 7349999 \
		and b.landed_at(1764000162000) == 7350000 and b.landed_at(1764000400000) == 7350000, "which one lies newest, by the clock")
	var same := 0
	for k in range(1000, 1400):
		if b.spot(k) == b.spot(k - 1):
			same += 1
	fails += _ok(same == 0, "never twice running in the same place")
	var seen := {}
	for k in range(1000, 1400):
		seen[b.spot(k)] = true
	fails += _ok(seen.size() == 12, "every spot gets its turn (%d)" % seen.size())
	var rare := 0
	for k in range(0, 2400):
		if b.kind(k) == "bobbling":
			rare += 1
	fails += _ok(rare > 50 and rare < 160, "about one in twenty-four becomes a bobbling (%d of 2400)" % rare)
	return fails


static func _test_breath_flight() -> int:
	var fails := 0
	var b := _breath()
	var k := 7350000
	var t0 := k * 240000
	var s0 := b.aloft(t0 + 2000)
	fails += _ok(s0["phase"] == BurblerBreath.SWELL and s0["ground"] == Vector2(0, -380), "first the water heaves")
	var r := b.aloft(t0 + 15000)
	fails += _ok(r["phase"] == BurblerBreath.RISE and r["height"] > 0.0 and r["height"] < 56.0, "then it rises out of the Fizzwell")
	var d := b.aloft(t0 + 87000)
	var target := b.spot_pos(k)
	fails += _ok(d["phase"] == BurblerBreath.DRIFT and (d["ground"] as Vector2).distance_to(target) < Vector2(0, -380).distance_to(target),
		"drifting, it's on its way to its spot")
	var late := b.aloft(t0 + 149900)
	fails += _ok((late["ground"] as Vector2).distance_to(target) < 2.0, "and gets there")
	var down := b.aloft(t0 + 161000)
	fails += _ok(down["phase"] == BurblerBreath.DOWN and down["height"] < 5.0, "then comes down")
	fails += _ok(b.aloft(t0 + 170000).is_empty(), "and isn't in the air once it's landed")
	var prev := b.aloft(t0 + 80000)
	var jump := 0.0
	for ms in range(80000, 150000, 500):
		var a := b.aloft(t0 + ms)
		jump = maxf(jump, (a["ground"] as Vector2).distance_to(prev["ground"]))
		prev = a
	fails += _ok(jump < 30.0, "it drifts smoothly, never jumps (%.1f px in half a second)" % jump)
	return fails


static func _test_breath_lying() -> int:
	var fails := 0
	var b := _breath()
	var t := 7350000 * 240000 + 162000 + 1000
	var l := b.lying(t)
	fails += _ok(l.size() >= 4 and l.size() <= 6, "a trail of the last few breaths lies about (%d)" % l.size())
	fails += _ok(bool(l[0]["newest"]) and int(l[0]["k"]) == 7350000 and int(l[0]["spot"]) == b.spot(7350000), "the newest first")
	var spots := {}
	for e in l:
		spots[int(e["spot"])] = true
	fails += _ok(spots.size() == l.size(), "one to a spot")
	fails += _ok(is_equal_approx(float(l[0]["fade"]), 1.0), "the newest isn't fading")
	var last := b.lying(7350000 * 240000 + 162000 + 5 * 240000 + 230000)
	var oldest: Dictionary = last[last.size() - 1]
	fails += _ok(float(oldest["fade"]) < 1.0 or int(oldest["k"]) > 7350000, "the oldest softens away before it goes")
	var at := b.spot_pos(7350000)
	fails += _ok(b.at_newest(t, at + Vector2(30, 0), 64.0), "standing by the newest counts")
	fails += _ok(not b.at_newest(t, at + Vector2(300, 0), 64.0), "standing far off doesn't")
	var before := b.spot_pos(7349999)
	fails += _ok(b.at_newest(t, before, 64.0), "just after the next comes down, the one before still counts a moment")
	fails += _ok(not b.at_newest(t + 30000, before, 64.0), "but not for long")
	return fails


static func _test_join() -> int:
	var fails := 0
	fails += _ok(BubbleJoin.can_share(Vector2.ZERO, 21.0, Vector2(30, 0), 21.0), "two bubbles side by side can share a wall")
	fails += _ok(not BubbleJoin.can_share(Vector2.ZERO, 21.0, Vector2(50, 0), 21.0), "two apart can't")
	fails += _ok(not BubbleJoin.can_share(Vector2.ZERO, 21.0, Vector2(2, 0), 21.0), "one right on top of another doesn't swallow it")
	var w := BubbleJoin.wall(Vector2.ZERO, 20.0, Vector2(30, 0), 20.0)
	fails += _ok(w.size() == 2 and is_equal_approx((w[0] as Vector2).x, 15.0) and is_equal_approx((w[1] as Vector2).x, 15.0)
		and is_equal_approx((w[0] as Vector2).distance_to(w[1]), 2.0 * sqrt(175.0)), "equal bubbles share a flat wall halfway: %s" % [w])
	fails += _ok(BubbleJoin.wall(Vector2.ZERO, 20.0, Vector2(50, 0), 20.0).is_empty(), "no wall when they don't touch")
	fails += _ok(BubbleJoin.inside(Vector2(25, 0), Vector2(30, 0), 20.0) and not BubbleJoin.inside(Vector2(-10, 0), Vector2(30, 0), 20.0),
		"inside the other bubble, or not")
	var j := BubbleJoin.new({ "join": 0.9, "part": 1.0 })
	var res := j.step({ "a": { "c": Vector2.ZERO, "r": 20.0 }, "b": { "c": Vector2(38, 0), "r": 20.0 } }, 0.1)
	fails += _ok(res["pairs"].is_empty(), "just touching isn't joining yet")
	res = j.step({ "a": { "c": Vector2.ZERO, "r": 20.0 }, "b": { "c": Vector2(34, 0), "r": 20.0 } }, 0.1)
	fails += _ok(res["pairs"] == [["a", "b"]], "closer, they join")
	res = j.step({ "b": { "c": Vector2(38, 0), "r": 20.0 }, "a": { "c": Vector2.ZERO, "r": 20.0 } }, 0.1)
	fails += _ok(res["pairs"] == [["a", "b"]] and is_equal_approx(j.held("b", "a"), 0.2), "and stay joined drifting a little apart")
	res = j.step({ "a": { "c": Vector2.ZERO, "r": 20.0 }, "b": { "c": Vector2(44, 0), "r": 20.0 } }, 0.1)
	fails += _ok(res["pairs"].is_empty() and res["parted"].size() == 1 and (res["parted"][0]["at"] as Vector2) == Vector2(22, 0)
		and is_equal_approx(float(res["parted"][0]["held"]), 0.2), "further, they let go, and where: %s" % [res["parted"]])
	res = j.step({ "a": { "c": Vector2.ZERO, "r": 20.0 }, "b": { "c": Vector2(30, 0), "r": 20.0 }, "c": { "c": Vector2(15, 26), "r": 20.0 } }, 0.1)
	fails += _ok(res["pairs"].size() == 3, "three close together make a little foam")
	res = j.step({ "a": { "c": Vector2.ZERO, "r": 20.0 } }, 0.1)
	fails += _ok(res["parted"].is_empty(), "someone leaving the world isn't a parting")
	return fails
