class_name TestDayClock
## Tests for the world kit's clock rules (DayClock). The VECTORS are shared with the server's twin
## (server/test/day_clock_test.exs): keep them equal.

## [day, salt, occasional(day, 5, 3, salt)]
const OCCASIONAL := [[-13, 0, -1], [-13, 7, -1], [-1, 0, -1], [-1, 7, 1], [0, 0, 1], [0, 7, -1], [5, 0, -1], [5, 7, -1],
	[20765, 0, 2], [20765, 7, -1], [20786, 0, 0], [20786, 7, -1], [20790, 0, -1], [20790, 7, -1], [20801, 0, -1], [20801, 7, -1]]
## [day, rotate(day, 5, 2)]
const ROTATE := [[-3, [0, 4]], [0, [0, 1]], [1, [2, 3]], [20786, [2, 3]], [20787, [0, 4]]]
## [day, salt, shuffle(day, 7, 2, salt)]
const SHUFFLE := [[-4, 0, [2, 6]], [-4, 11, [0, 4]], [0, 0, [2, 3]], [0, 11, [1, 5]], [1, 0, [0, 1]], [1, 11, [4, 6]],
	[2, 0, [5, 6]], [2, 11, [2, 3]], [20786, 0, [1, 2]], [20786, 11, [0, 2]], [20787, 0, [0, 6]], [20787, 11, [3, 5]]]


static func run_all() -> int:
	var fails := 0
	print("TestDayClock")
	fails += _test_vectors()
	fails += _test_occasional()
	fails += _test_rotate_shuffle()
	fails += _test_pick()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_vectors() -> int:
	var f := 0
	f += _ok([DayClock.mix(0, 0), DayClock.mix(5, 7), DayClock.mix(-2, 3)] == [1421339475, 1998370942, 992141043],
		"the block hash matches the server's")
	f += _ok([DayClock.shuffle_mix(3, 4, 0), DayClock.shuffle_mix(3, 4, 9)] == [2337079350, 933119303],
		"the shuffle hash matches the server's")
	var ok := true
	for v in OCCASIONAL:
		ok = ok and DayClock.occasional(int(v[0]), 5, 3, int(v[1])) == int(v[2])
	f += _ok(ok, "occasional: the shared vectors")
	ok = true
	for v in ROTATE:
		ok = ok and DayClock.rotate(int(v[0]), 5, 2) == v[1]
	f += _ok(ok, "rotate: the shared vectors")
	ok = true
	for v in SHUFFLE:
		ok = ok and DayClock.shuffle(int(v[0]), 7, 2, int(v[1])) == v[2]
	f += _ok(ok, "shuffle: the shared vectors")
	return f


static func _test_occasional() -> int:
	var f := 0
	var one_each := true
	for every in [3, 6, 10]:
		for salt in [0, 4]:
			for b in range(-10, 200):
				var n := 0
				for k in every:
					if DayClock.occasional(b * every + k, every, 2, salt) >= 0:
						n += 1
				one_each = one_each and n == 1
	f += _ok(one_each, "exactly one odd day in every block")
	var same := true
	for d in range(-50, 3000):
		var k := OddNights.kind(d)
		var want := -1 if k == "" else OddNights.KINDS.find(k)
		same = same and DayClock.occasional(d, 6, 2, 0) == want
	f += _ok(same, "with Dozewood's numbers it is Odd Nights")
	return f


static func _test_rotate_shuffle() -> int:
	var f := 0
	var counts := {}
	for d in 100:
		for i in DayClock.rotate(d, 5, 2):
			counts[i] = int(counts.get(i, 0)) + 1
	f += _ok(counts == { 0: 40, 1: 40, 2: 40, 3: 40, 4: 40 }, "rotate comes round evenly")
	f += _ok(DayClock.rotate(3, 0, 2) == [] and DayClock.rotate(3, 2, 9) == [0, 1], "rotate: none, or more asked than there are")
	var each_cycle := true
	for c in 31:
		var seen := {}
		for k in 4:
			for i in DayClock.shuffle(c * 4 + k, 7, 2, 3):
				seen[i] = true
		each_cycle = each_cycle and seen.size() == 7
	f += _ok(each_cycle, "shuffle: every one comes up once a cycle")
	var moon := true
	for d in range(-20, 400):
		moon = moon and DayClock.shuffle(d, 12, 4, 0) == MoonAlmanac.open_today(d, 12, 4)
	f += _ok(moon, "shuffle with salt 0 is the moon-flowers' calendar")
	return f


static func _test_pick() -> int:
	var f := 0
	f += _ok(DayClock.pick(20786, 4, {}) == [0, 1, 2, 3], "no rule: every spot, every day")
	f += _ok(DayClock.pick(20786, 5, { "mode": "rotate", "per_day": 2 }) == [2, 3], "rotate")
	f += _ok(DayClock.pick(20786, 7, { "mode": "shuffle", "per_day": 2.0, "salt": 11.0 }) == [0, 2], "shuffle (JSON floats)")
	f += _ok(DayClock.pick(20786, 0, {}) == [], "no spots")
	var rule := { "mode": "shuffle", "per_day": 1, "salt": 5, "occasional": { "every": 3, "salt": 2 } }
	var got: Array = []
	for d in range(20786, 20792):
		got.append(DayClock.pick(d, 4, rule))
	f += _ok(got == [[], [], [], [0], [], [2]], "occasional: only on the odd day of each block")
	f += _ok(DayClock.day_of(20786 * 86400000 + 5) == 20786 and DayClock.day_of(-1) == -1, "the UTC day")
	return f
