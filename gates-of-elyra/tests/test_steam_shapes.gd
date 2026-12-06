class_name TestSteamShapes
## Tests for steam-watching over the Grand Soak (SteamShapes): when the steam makes a shape, and which.

const CFG := { "shapes": ["fox", "cat", "fish", "teapot", "bell"], "settle": 6.0, "gap": [10.0, 20.0], "spread": 70.0 }


static func run_all() -> int:
	var fails := 0
	print("TestSteamShapes")
	fails += _test_settle()
	fails += _test_first_is_yours()
	fails += _test_rhythm()
	fails += _test_reset()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _run(s: SteamShapes, seconds: float, watching: bool, prefer := "") -> Array:
	var out: Array = []
	var t := 0.0
	while t < seconds:
		out.append_array(s.update(0.1, watching, prefer))
		t += 0.1
	return out


static func _test_settle() -> int:
	var f := 0
	var s := SteamShapes.new(CFG, 7)
	f += _ok(_run(s, 5.8, true).is_empty(), "nothing in the first moments of watching")
	var ev := _run(s, 0.5, true)
	f += _ok(ev.size() == 1 and bool(ev[0]["first"]), "then the steam makes its first shape")
	f += _ok(_run(SteamShapes.new(CFG, 7), 60.0, false).is_empty(), "never while you're not sitting there")
	return f


static func _test_first_is_yours() -> int:
	var f := 0
	var ev := _run(SteamShapes.new(CFG, 3), 6.5, true, "cat")
	f += _ok(ev.size() == 1 and ev[0]["shape"] == "cat" and bool(ev[0]["own"]), "the first is your companion's own animal")
	ev = _run(SteamShapes.new(CFG, 3), 6.5, true, "wolf")
	f += _ok(ev.size() == 1 and ev[0]["shape"] != "wolf" and not bool(ev[0]["own"]), "an animal the steam doesn't know: any shape")
	var off: Vector2 = ev[0]["offset"]
	f += _ok(absf(off.x) <= 70.0 and absf(off.y) <= 70.0 * 0.45, "it rises somewhere over the water, flatter than wide")
	return f


static func _test_rhythm() -> int:
	var f := 0
	var s := SteamShapes.new(CFG, 11)
	var ev := _run(s, 6.0 + 200.0, true, "fox")
	f += _ok(ev.size() >= 10 and ev.size() <= 21, "about one every 10 to 20 s (%d in 200 s)" % ev.size())
	var repeats := 0
	for i in range(1, ev.size()):
		if ev[i]["shape"] == ev[i - 1]["shape"]:
			repeats += 1
	f += _ok(repeats == 0, "never the same shape twice running")
	var a := _run(SteamShapes.new(CFG, 11), 120.0, true, "fox")
	var b := _run(SteamShapes.new(CFG, 11), 120.0, true, "fox")
	f += _ok(a.size() == b.size() and a.map(func(e): return e["shape"]) == b.map(func(e): return e["shape"]), "the same seed, the same shapes")
	return f


static func _test_reset() -> int:
	var f := 0
	var s := SteamShapes.new(CFG, 5)
	_run(s, 30.0, true, "fox")
	f += _ok(s.shown() >= 2, "shapes came while you sat")
	s.update(0.1, false)
	f += _ok(s.shown() == 0 and is_zero_approx(s.watched()), "getting up resets it")
	var ev := _run(s, 6.5, true, "fox")
	f += _ok(ev.size() == 1 and ev[0]["shape"] == "fox", "sit again: the settle, then your companion's shape first again")
	return f
