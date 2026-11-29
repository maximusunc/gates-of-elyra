class_name TestOddNights
## Tests for Dozewood's Odd Nights: which nights are odd (OddNights; the VECTORS are shared with the server's twin,
## server/test/odd_nights_test.exs: keep them equal), where the Sleepwalker is (SleepwalkerPath: the route, its rests, its
## gift laid only once it has moved on), and the lantern-whale's flight.

## [day, kind ("" an ordinary night)]
const VECTORS := [
	[-18, "upside_down"], [-12, "sleepwalker"], [-4, "sleepwalker"], [-1, ""], [0, ""], [3, "upside_down"],
	[20765, "sleepwalker"], [20766, "upside_down"], [20774, "upside_down"], [20778, "sleepwalker"], [20786, ""],
	[20789, "sleepwalker"], [20793, "sleepwalker"], [20797, "upside_down"],
]


static func run_all() -> int:
	var fails := 0
	print("TestOddNights")
	fails += _test_calendar()
	fails += _test_path()
	fails += _test_gift()
	fails += _test_whale()
	fails += _test_spec()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_calendar() -> int:
	var f := 0
	f += _ok(OddNights.mix(0) == 1421339475 and OddNights.mix(1) == 3970179869 and OddNights.mix(-1) == 1079768762,
		"the hash matches the server's")
	for v in VECTORS:
		f += _ok(OddNights.kind(int(v[0])) == String(v[1]), "day %d: %s" % [int(v[0]), String(v[1]) if String(v[1]) != "" else "ordinary"])
	var every_block := true
	for b in range(-20, 400):
		var n := 0
		for k in 6:
			if OddNights.kind(b * 6 + k) != "":
				n += 1
		every_block = every_block and n == 1
	f += _ok(every_block, "exactly one odd night in every block of six days")
	var seen := {}
	for d in 3000:
		var k := OddNights.kind(d)
		if k != "":
			seen[k] = true
	f += _ok(seen.size() == 2, "both kinds come round")
	f += _ok(OddNights.kind(20786, "sleepwalker") == "sleepwalker" and OddNights.kind(20786, "nonsense") == "", "the dev override")
	return f


static func _square() -> SleepwalkerPath:
	# a 400 px square, resting 10 s at the 2nd and 4th corners, walking 10 px/s: 160 s of walking + 20 s of rest
	return SleepwalkerPath.new([[0, 0], [400, 0], [400, 400], [0, 400]], [1, 3], 10.0, 10.0)


static func _test_path() -> int:
	var f := 0
	var p := _square()
	f += _ok(is_equal_approx(p.period(), 180.0), "a round is the walk plus the rests")
	f += _ok(p.rest_count() == 2 and p.rest_at(0) == Vector2(400, 0) and p.rest_at(1) == Vector2(0, 400), "its resting places")
	var s := p.state(20.0)
	f += _ok((s["pos"] as Vector2).is_equal_approx(Vector2(200, 0)) and not bool(s["resting"]), "walking: half way along the first leg")
	f += _ok((s["dir"] as Vector2).is_equal_approx(Vector2.RIGHT), "heading the way it walks")
	s = p.state(45.0)
	f += _ok(bool(s["resting"]) and int(s["rest"]) == 0 and (s["pos"] as Vector2).is_equal_approx(Vector2(400, 0)), "at the corner it rests")
	f += _ok(is_equal_approx(float(s["until"]), 5.0), "...and knows how long until it moves on")
	s = p.state(55.0)
	f += _ok(not bool(s["resting"]) and (s["pos"] as Vector2).is_equal_approx(Vector2(400, 50)), "then walks on down the next leg")
	f += _ok(is_equal_approx(float(s["until"]), 75.0), "...the next rest 75 s off")
	f += _ok(p.state(20.0)["pos"] == p.state(200.0)["pos"], "the round repeats")
	f += _ok(p.state(-160.0)["pos"] == p.state(20.0)["pos"], "and runs the same before any start")
	f += _ok((p.state(43.0)["dir"] as Vector2).is_equal_approx(Vector2.RIGHT), "resting, it still faces the way it came")
	f += _ok(p.state(1_764_288_000.5)["pos"] == p.state(fposmod(1_764_288_000.5, 180.0))["pos"], "the shared clock's big numbers")
	var empty := SleepwalkerPath.new([], [], 10.0, 10.0)
	f += _ok(empty.period() == 0.0 and int(empty.state(5.0)["gift"]) == -1, "no route: nowhere, no gift")
	return f


static func _test_gift() -> int:
	var f := 0
	var p := _square()
	# while it rests at the first place (t 40..50), the gift still lies at the other one (left the round before)
	f += _ok(int(p.state(45.0)["gift"]) == 1, "while it rests, nothing is left there yet")
	f += _ok(int(p.state(50.5)["gift"]) == 0, "once it moves on, its gift lies where it rested")
	f += _ok(is_equal_approx(float(p.state(53.0)["left"]), 3.0), "...and it knows how long ago it left")
	f += _ok(int(p.state(100.0)["gift"]) == 0, "still there while it walks to the next")
	f += _ok(int(p.state(135.0)["gift"]) == 0 and int(p.state(135.0)["rest"]) == 1, "still there while it rests at the next")
	f += _ok(int(p.state(140.5)["gift"]) == 1, "and gone once it leaves that one: the new gift lies there")
	var one_at_a_time := true
	for k in 360:
		var g := int(p.state(float(k) * 0.5)["gift"])
		one_at_a_time = one_at_a_time and (g == 0 or g == 1)
	f += _ok(one_at_a_time, "there is always exactly one gift lying somewhere")
	return f


static func _test_whale() -> int:
	var f := 0
	var w := OddNights.whale_at(0.0, 600.0)
	f += _ok(float(w["alpha"]) == 0.0, "it fades in")
	w = OddNights.whale_at(45.0, 600.0)
	f += _ok(float(w["alpha"]) > 0.99 and float(w["dir"]) > 0.0 and absf((w["pos"] as Vector2).x - 0.5) < 0.05, "half way across, swimming right")
	f += _ok((w["pos"] as Vector2).y > 0.1 and (w["pos"] as Vector2).y < 0.36, "high in the sky")
	f += _ok(float(OddNights.whale_at(100.0, 600.0)["dir"]) < 0.0, "and back the other way")
	f += _ok(float(OddNights.whale_at(599.0, 600.0)["alpha"]) < 0.05 and float(OddNights.whale_at(601.0, 600.0)["alpha"]) == 0.0, "it fades out at the end")
	f += _ok(OddNights.whale_at(123.4, 600.0) == OddNights.whale_at(123.4, 600.0), "the same time, the same place for everyone")
	return f


static func _test_spec() -> int:
	var f := 0
	var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/dozewood.json")
	var odd: Dictionary = spec["hangout"]["odd_nights"]
	var w: Dictionary = odd["sleepwalker"]
	var p := SleepwalkerPath.new(w["route"], w["rests"], float(w["speed"]), float(w["rest_seconds"]))
	f += _ok(p.rest_count() == 4, "Dozewood's Sleepwalker rests four times a round")
	f += _ok(p.period() > 900.0 and p.period() < 1800.0, "a round takes %.0f s (several an hour)" % p.period())
	var dry := true
	for k in 2000:
		var pos: Vector2 = p.state(float(k) * p.period() / 2000.0)["pos"]
		for pd in spec["ponds"]:
			if pos.distance_to(WorldData.to_vec2(pd["center"])) < float(pd["radius"]) + 30.0:
				dry = false
	f += _ok(dry, "it never wades through a pond")
	var open := true
	for i in p.rest_count():
		var r := p.rest_at(i)
		for t in spec["trees"]:
			if Vector2(float(t[0]), float(t[1])).distance_to(r) < 40.0:
				open = false
	f += _ok(open, "it rests (and leaves its gift) in open moss")
	return f
