class_name TestDreamAlmanac
## Tests for DreamAlmanac (Dozewood's Nightly Dream): the day from the clock, and which landmark each nap spot
## dreams of. The VECTORS are shared with the server's twin (server/test/dream_almanac_test.exs): keep them equal.

const ROT := ["three_stones", "lantern_log", "toadstool_ring", "sleeper_stone"]
## [day, expected keys for spots 0..3]
const VECTORS := [
	[0, ["crooked_arch", "three_stones", "lantern_log", "toadstool_ring"]],
	[1, ["crooked_arch", "lantern_log", "toadstool_ring", "sleeper_stone"]],
	[2, ["crooked_arch", "toadstool_ring", "sleeper_stone", "three_stones"]],
	[3, ["crooked_arch", "sleeper_stone", "three_stones", "lantern_log"]],
	[20420, ["crooked_arch", "three_stones", "lantern_log", "toadstool_ring"]],
	[20421, ["crooked_arch", "lantern_log", "toadstool_ring", "sleeper_stone"]],
]


static func run_all() -> int:
	var fails := 0
	print("TestDreamAlmanac")
	fails += _test_day()
	fails += _test_vectors()
	fails += _test_edges()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_day() -> int:
	var f := 0
	f += _ok(DreamAlmanac.day_of(0) == 0 and DreamAlmanac.day_of(86_399_999) == 0, "the first day runs to midnight UTC")
	f += _ok(DreamAlmanac.day_of(86_400_000) == 1, "and then it's the next day")
	f += _ok(DreamAlmanac.day_of(1_764_288_000_000) == 20420, "2025-11-28 is day 20420")
	f += _ok(DreamAlmanac.day_of(-1) == -1, "a moment before the epoch is the day before")
	return f


static func _test_vectors() -> int:
	var f := 0
	for v in VECTORS:
		var got := DreamAlmanac.today(int(v[0]), 4, "crooked_arch", ROT)
		f += _ok(got == v[1], "day %d: %s" % [int(v[0]), str(got)])
	return f


static func _test_edges() -> int:
	var f := 0
	f += _ok(DreamAlmanac.rotating_index(0, 5, 4) == -1, "spot 0 always dreams the fixed landmark")
	f += _ok(DreamAlmanac.rotating_index(2, 5, 0) == -1, "no rotating landmarks: the fixed one everywhere")
	f += _ok(DreamAlmanac.rotating_index(1, -1, 4) == 3, "a negative day still wraps the right way")
	var seen := {}
	for d in 8:
		for k in DreamAlmanac.today(d, 4, "x", ROT).slice(1):
			seen[k] = true
	f += _ok(seen.size() == 4, "over a few days every rotating landmark is dreamed")
	var today := DreamAlmanac.today(7, 4, "x", ROT)
	f += _ok(today.slice(1).size() == 3 and today[1] != today[2] and today[2] != today[3] and today[1] != today[3],
		"on any day the three spots dream three different places")
	return f
