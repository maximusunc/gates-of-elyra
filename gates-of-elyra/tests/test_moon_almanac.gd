class_name TestMoonAlmanac
## Tests for MoonAlmanac (which four of Dozewood's twelve moon-flowers are open on a UTC day) and DeepNight (how far
## your own sky has gone to night). The VECTORS are shared with the server's twin (server/test/moon_flowers_test.exs):
## keep them equal.

const MIX_VECTORS := [[0, 0, 851924796], [6807, 11, 1141416093]]
## [day, the kind indices open]
const VECTORS := [
	[0, [0, 2, 3, 8]],
	[1, [1, 5, 9, 10]],
	[2, [4, 6, 7, 11]],
	[3, [0, 4, 5, 11]],
	[20420, [1, 2, 5, 7]],
	[20421, [1, 5, 7, 11]],
	[20422, [0, 2, 4, 10]],
	[-1, [4, 7, 9, 10]],
]


static func run_all() -> int:
	var fails := 0
	print("TestMoonAlmanac")
	fails += _test_vectors()
	fails += _test_cycles()
	fails += _test_deep_night()
	fails += _test_spec()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_vectors() -> int:
	var f := 0
	for v in MIX_VECTORS:
		f += _ok(MoonAlmanac.mix(int(v[0]), int(v[1])) == int(v[2]), "mix(%d, %d) matches the server" % [int(v[0]), int(v[1])])
	for v in VECTORS:
		var got := MoonAlmanac.open_today(int(v[0]), 12, 4)
		f += _ok(got == v[1], "day %d: %s" % [int(v[0]), str(got)])
	return f


static func _test_cycles() -> int:
	var f := 0
	for c in [0, 7, 6806, 9999]:
		var all: Array = []
		var fours := true
		for s in 3:
			var d := MoonAlmanac.open_today(c * 3 + s, 12, 4)
			fours = fours and d.size() == 4
			all.append_array(d)
		all.sort()
		f += _ok(fours and all == range(12), "cycle %d: every kind opens once, four a day" % c)
	var uneven := MoonAlmanac.open_today(8, 10, 4)
	var uniq := {}
	for i in uneven:
		uniq[i] = true
	f += _ok(uneven.size() == 4 and uniq.size() == 4, "an uneven cycle's last day still opens four, all different")
	f += _ok(MoonAlmanac.open_today(5, 3, 4) == [0, 1, 2] and MoonAlmanac.open_today(5, 0, 4).is_empty(), "few kinds: all of them; none: none")
	f += _ok(MoonAlmanac.open_today(20420, 12, 4) == MoonAlmanac.open_today(20420, 12, 4), "the same day, the same four")
	return f


static func _test_deep_night() -> int:
	var f := 0
	var n := DeepNight.new()   # lie 4, in 6, linger 90, out 20
	n.step(true, 3.0)
	f += _ok(n.level() == 0.0 and not n.is_night(), "lying 3 s: still dusk")
	n.step(false, 0.5)
	n.step(true, 3.5)
	f += _ok(not n.is_night(), "getting up before the night comes starts the wait again")
	n.step(true, 0.6)
	f += _ok(n.is_night() and n.level() > 0.0 and n.level() < 0.1, "after 4 s lying the night begins (%.3f)" % n.level())
	f += _ok(n.flower_alpha() == 0.0, "the moon-flowers aren't out yet")
	for i in 30:
		n.step(true, 0.25)
	f += _ok(is_equal_approx(n.level(), 1.0) and is_equal_approx(n.flower_alpha(), 1.0), "a few seconds more: deep night, flowers open")
	n.step(false, 60.0)
	f += _ok(is_equal_approx(n.level(), 1.0) and is_equal_approx(n.held(), 30.0), "up and walking: the night holds (%.0f s left)" % n.held())
	n.step(true, 0.1)
	f += _ok(is_equal_approx(n.held(), 90.0), "lying down again tops the hold back up")
	n.step(false, 90.0)
	n.step(false, 5.0)
	f += _ok(n.level() < 1.0 and n.level() > 0.5, "after the hold it eases back (%.2f)" % n.level())
	n.step(false, 6.0)
	f += _ok(n.flower_alpha() < 1.0, "the flowers close early in the going")
	n.step(false, 10.0)
	f += _ok(n.level() == 0.0 and not n.is_night(), "and it's dusk again")
	# a night that had only just begun when you got up still comes all the way down, then holds
	var m := DeepNight.new()
	m.step(true, 4.5)
	m.step(false, 7.0)
	f += _ok(is_equal_approx(m.level(), 1.0), "getting up mid-fall: the night still comes all the way down")
	m.reset()
	f += _ok(m.level() == 0.0 and m.held() == 0.0, "reset: dusk")
	return f


static func _test_spec() -> int:
	var f := 0
	var n := DeepNight.from_spec({ "lie_seconds": 2, "fade_in": 3, "linger": 10, "fade_out": 4 })
	f += _ok(n.lie_for == 2.0 and n.fade_in == 3.0 and n.linger == 10.0 and n.fade_out == 4.0, "the spec's timings")
	var z := DeepNight.from_spec({ "fade_in": 0, "fade_out": -1 })
	f += _ok(z.fade_in > 0.0 and z.fade_out > 0.0, "no divide by zero")
	var data: Variant = WorldData.load_json("res://tests/world_fixtures/dozewood.json")
	var mf: Dictionary = (data as Dictionary).get("hangout", {}).get("moon_flowers", {})
	var kinds: Array = mf.get("kinds", [])
	f += _ok(kinds.size() == 12 and int(mf.get("per_day", 0)) == 4, "Dozewood has twelve moon-flowers, four a day")
	var book: Variant = WorldData.load_json("res://data/dream_book.json")
	var same: bool = ((book as Dictionary).get("moon", []) as Array).size() == 12
	for i in kinds.size():
		same = same and String(kinds[i]["key"]) == String(book["moon"][i]["key"])
	f += _ok(same, "the Dream-book lists them in the same order")
	return f
