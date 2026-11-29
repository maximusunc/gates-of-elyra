class_name TestTeaAlmanac
## Tests for TeaAlmanac (Dozewood's drowse-tea): the day's flavour from the date, how long a cup works, and the
## multiplier it puts on your companion's drift into sleep.

const FLAVOURS := [
	{ "name": "Lilac Hush", "color": [0.78, 0.62, 0.86] },
	{ "name": "Moss and Honey", "color": [0.80, 0.70, 0.36] },
	{ "name": "Slow Clover", "color": [0.62, 0.76, 0.48] },
]


static func run_all() -> int:
	var fails := 0
	print("TestTeaAlmanac")
	fails += _test_flavour_of_the_day()
	fails += _test_drowsy_window()
	fails += _test_drowse_scale()
	fails += _test_the_real_data()
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1


static func _test_flavour_of_the_day() -> int:
	var f := 0
	f += _ok(TeaAlmanac.flavour_name(0, FLAVOURS) == "Lilac Hush", "day 0 brews the first")
	f += _ok(TeaAlmanac.flavour_name(1, FLAVOURS) == "Moss and Honey", "the next day, the next")
	f += _ok(TeaAlmanac.flavour_name(3, FLAVOURS) == "Lilac Hush", "and round again")
	f += _ok(TeaAlmanac.flavour_name(-1, FLAVOURS) == "Slow Clover", "a day before the epoch wraps the right way")
	f += _ok(TeaAlmanac.flavour_name(20421, FLAVOURS) == TeaAlmanac.flavour_name(20421, FLAVOURS.duplicate(true)), "the same day, the same tea, anywhere")
	f += _ok(TeaAlmanac.flavour_name(5, []) == "drowse-tea", "no flavours: plain drowse-tea")
	f += _ok(TeaAlmanac.flavour_color(1, FLAVOURS).is_equal_approx(Color(0.80, 0.70, 0.36)), "its colour")
	f += _ok(TeaAlmanac.flavour_color(0, [{ "name": "x" }]).is_equal_approx(Color(0.84, 0.66, 0.46)), "no colour: tea-brown")
	var day := DreamAlmanac.day_of(1_764_288_000_000)
	f += _ok(TeaAlmanac.flavour_name(day, FLAVOURS) == "Slow Clover", "2025-11-28 (day 20420) brews Slow Clover")
	return f


static func _test_drowsy_window() -> int:
	var f := 0
	f += _ok(TeaAlmanac.drowsy_until(1000, 0, 300.0) == 301_000, "a cup works for its seconds from the sip")
	f += _ok(TeaAlmanac.drowsy_until(1000, 500_000, 300.0) == 500_000, "a second cup never shortens the first")
	f += _ok(TeaAlmanac.drowsy_until(400_000, 301_000, 300.0) == 700_000, "a later cup starts afresh")
	f += _ok(TeaAlmanac.drowsy_until(1000, 0, -5.0) == 1000, "no negative time")
	f += _ok(TeaAlmanac.drowsy(1000, 2000) and not TeaAlmanac.drowsy(2000, 2000), "working until, not at, its end")
	return f


static func _test_drowse_scale() -> int:
	var f := 0
	f += _ok(is_equal_approx(TeaAlmanac.drowse_scale(1000, 0, 0.5), 1.0), "no cup: as ever")
	f += _ok(is_equal_approx(TeaAlmanac.drowse_scale(1000, 5000, 0.5), 0.5), "a cup working: half the time")
	f += _ok(is_equal_approx(TeaAlmanac.drowse_scale(5000, 5000, 0.5), 1.0), "once it's worn off, as ever")
	f += _ok(is_equal_approx(TeaAlmanac.drowse_scale(0, 5000, 3.0), 1.0), "tea never slows it")
	f += _ok(is_equal_approx(TeaAlmanac.drowse_scale(0, 5000, 0.0), 0.1), "nor makes it instant")
	return f


static func _test_the_real_data() -> int:
	var f := 0
	var d: Dictionary = WorldData.load_json("res://data/tea.json")
	var fl: Array = d.get("flavours", [])
	f += _ok(fl.size() == 7, "a week of flavours")
	var names := {}
	for x in fl:
		names[String(x.get("name", ""))] = true
		f += _ok((x.get("color", []) as Array).size() == 3, "%s has a colour" % x.get("name", "?"))
	f += _ok(names.size() == 7 and not names.has(""), "each its own name")
	f += _ok(float(d.get("fill_scale", 1.0)) < 1.0 and float(d.get("drowsy_seconds", 0)) > 0.0, "a cup helps, for a while")
	return f
