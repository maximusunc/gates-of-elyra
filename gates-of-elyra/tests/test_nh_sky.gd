class_name TestNhSky
## Tests for NOCTHOLLOW's pure rules (docs/worlds/nocthollow.md): the Mere's bright nights, the falling star's compass
## and path (NhSky), and the blooms a companion brushes past (NhBrush).

const BRIGHT_RULE := { "mode": "rotate", "per_day": 1, "occasional": { "every": 6, "salt": 17 } }


static func run_all() -> int:
	var fails := 0
	print("TestNhSky")
	fails += _test_bright()
	fails += _test_compass()
	fails += _test_streak()
	fails += _test_brush()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_bright() -> int:
	var fails := 0
	# exactly one bright night in each block of six days, and it's the day the mere-drop is out (the same rule)
	var every_block := true
	var agrees := true
	for block in range(3460, 3480):
		var n := 0
		for k in 6:
			var day := block * 6 + k
			if NhSky.bright(day, BRIGHT_RULE):
				n += 1
			if NhSky.bright(day, BRIGHT_RULE) != (DayClock.occasional(day, 6, 1, 17) >= 0):
				agrees = false
			if NhSky.bright(day, BRIGHT_RULE) != (not DayClock.pick(day, 4, BRIGHT_RULE).is_empty()):
				agrees = false
		if n != 1:
			every_block = false
	fails += _ok(every_block, "one bright night in every six days")
	fails += _ok(agrees, "bright exactly when the mere-drop's daily find is live (the server's rule)")
	fails += _ok(NhSky.bright(20790, {}), "a rule with no `occasional` is every night")
	return fails


static func _test_compass() -> int:
	var fails := 0
	var o := Vector2(100, 100)
	fails += _ok(NhSky.compass(o, o + Vector2(0, -50)) == "north", "up the screen is north")
	fails += _ok(NhSky.compass(o, o + Vector2(0, 50)) == "south", "down is south")
	fails += _ok(NhSky.compass(o, o + Vector2(80, 0)) == "east", "right is east")
	fails += _ok(NhSky.compass(o, o + Vector2(-80, 0)) == "west", "left is west")
	fails += _ok(NhSky.compass(o, o + Vector2(-60, -60)) == "north-west", "up-left is north-west")
	fails += _ok(NhSky.compass(o, o + Vector2(60, 58)) == "south-east", "down-right is south-east")
	fails += _ok(NhSky.compass(o, o + Vector2(100, -30)) == "east", "mostly right is still east")
	fails += _ok(NhSky.compass(o, o) == "", "the same place has no direction")
	# from the Rise's middle bed to the Fen's star-mote spot (the world's own numbers)
	fails += _ok(NhSky.compass(Vector2(1168, -1088), Vector2(-950, 1250)) == "south-west", "from the Rise, the Fen is south-west")
	return fails


static func _test_streak() -> int:
	var fails := 0
	var c := Vector2(1000, -1000)
	var half := Vector2(320, 180)
	var s: Array = NhSky.streak(c, Vector2(-2000, 1000), half)
	var a: Vector2 = s[0]
	var b: Vector2 = s[1]
	fails += _ok(is_equal_approx(a.distance_to(b), 1.3 * 180.0), "as long as 1.3 x the view's short half (%.1f)" % a.distance_to(b))
	fails += _ok(NhSky.compass(a, b) == NhSky.compass(c, Vector2(-2000, 1000)), "it falls the way the star-mote lies")
	fails += _ok(b.distance_to(c) > a.distance_to(c), "most of it is on the far side, where it's heading")
	var mid: Vector2 = (a + b) * 0.5
	fails += _ok(mid.y < c.y, "it crosses the sky over you, not through you")
	var s3: Array = NhSky.streak(c, c + Vector2(-500, 0), half)
	fails += _ok((s3[0] as Vector2).y < c.y and is_equal_approx((s3[0] as Vector2).y, (s3[1] as Vector2).y), "a level fall passes above you")
	var s2: Array = NhSky.streak(c, c, half)
	fails += _ok(((s2[1] as Vector2) - (s2[0] as Vector2)).x > 0.0 and ((s2[1] as Vector2) - (s2[0] as Vector2)).y > 0.0,
		"with nowhere to point, a gentle slant down to the right")
	return fails


static func _test_brush() -> int:
	var fails := 0
	var pts: Array = [Vector2(0, 0), Vector2(8, 0), Vector2(30, 0), Vector2(63, 0), Vector2(66, 2), Vector2(-500, 900)]
	var b := NhBrush.from_points(pts, 12.0, 25.0)
	fails += _ok(b.size() == 6, "six blooms")
	fails += _ok(b.touch(Vector2(4, 0), 0.0) == [0, 1], "a companion brushes the two blooms it passes")
	fails += _ok(b.touch(Vector2(4, 0), 1.0).is_empty(), "...and not again while they rest")
	fails += _ok(b.touch(Vector2(64, 1), 1.0) == [3, 4], "blooms either side of a grid line are both found")
	fails += _ok(b.touch(Vector2(4, 0), 26.0) == [0, 1], "rested, they light again")
	fails += _ok(b.touch(Vector2(200, 200), 30.0).is_empty(), "nothing out in the open")
	fails += _ok(b.touch(Vector2(-505, 905), 30.0) == [5], "a bloom far off in its own cell")
	fails += _ok(NhBrush.from_points([], 12.0, 25.0).touch(Vector2.ZERO, 0.0).is_empty(), "no blooms, nothing to brush")
	return fails
