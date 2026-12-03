class_name TestNhSky
## Tests for NOCTHOLLOW's sky (docs/worlds/nocthollow.md): the Mere's bright nights, STARFALL (where and when a star
## lies, held to the same vectors as server/test/nocthollow_test.exs), the falling star's compass and path, and where
## a far light shows on the edge of the view (NhSky).

const BRIGHT_RULE := { "occasional": { "every": 6, "salt": 17 } }
const SPOTS := [[-1050, -520], [-1250, -1250], [-950, 1250], [1000, -450], [1750, -1150], [900, 1350], [350, -1000],
	[-380, 720], [1850, 1250], [1850, 100]]
const MERE_SPOTS := [[120, -282], [-436, -566], [436, -646], [-204, -936]]
## [unix_ms, n, since_ms, lying, mere, spot]: the SAME vectors as the server's test (keep them equal)
const STAR_VECTORS := [
	[1796256001000, 4989600, 1000, true, false, 4],
	[1796256359000, 4989600, 359000, false, false, 4],
	[1796256361000, 4989601, 1000, true, false, 3],
	[1796259899999, 4989610, 299999, true, false, 0],
	[1796259900000, 4989610, 300000, false, false, 0],
	[1796522405000, 4990340, 5000, true, true, 1],
	[1796342399000, 4989839, 359000, false, false, 3],
]


static func run_all() -> int:
	var fails := 0
	print("TestNhSky")
	fails += _test_bright()
	fails += _test_star()
	fails += _test_compass()
	fails += _test_streak()
	fails += _test_edge()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _cfg() -> Dictionary:
	return { "period_s": 360, "lie_s": 300, "salt": 31, "bright": BRIGHT_RULE, "spots": SPOTS, "mere_spots": MERE_SPOTS }


static func _test_bright() -> int:
	var fails := 0
	var every_block := true
	for block in range(3460, 3480):
		var n := 0
		for k in 6:
			if NhSky.bright(block * 6 + k, BRIGHT_RULE):
				n += 1
		if n != 1:
			every_block = false
	fails += _ok(every_block, "one bright night in every six days")
	fails += _ok(NhSky.bright(20793, BRIGHT_RULE) and not NhSky.bright(20792, BRIGHT_RULE), "20793 is bright, 20792 isn't")
	return fails


static func _test_star() -> int:
	var fails := 0
	var cfg := _cfg()
	for v in STAR_VECTORS:
		var s := NhSky.star_at(int(v[0]), cfg)
		fails += _ok(int(s["n"]) == int(v[1]) and int(s["since_ms"]) == int(v[2]) and bool(s["lying"]) == bool(v[3])
			and bool(s["mere"]) == bool(v[4]) and int(s["spot"]) == int(v[5]),
			"star at %d: fall %d, lying %s, by the Mere %s, spot %d" % [v[0], v[1], v[3], v[4], v[5]])
	var s0 := NhSky.star_at(1796256001000, cfg)
	fails += _ok(s0["pos"] == Vector2(1750, -1150), "its place is its spot's")
	var sm := NhSky.star_at(1796522405000, cfg)
	fails += _ok(sm["pos"] == Vector2(-436, -566), "on a bright night it lands on the Mere's shore")
	# every spot comes up once in each run of ten falls (a shuffle), and two falls in a row are never the same twice over
	var seen := {}
	var base := 4989600 * 360000
	for k in 10:
		seen[int(NhSky.star_at(base + k * 360000 + 1000, cfg)["spot"])] = true
	fails += _ok(seen.size() == 10, "every place has its turn in ten falls (%d)" % seen.size())
	var lying := 0
	for k in 360:
		if bool(NhSky.star_at(base + k * 1000, cfg)["lying"]):
			lying += 1
	fails += _ok(lying == 300, "it lies glowing five minutes of every six (%d s)" % lying)
	var none := NhSky.star_at(base, { "period_s": 360 })
	fails += _ok(int(none["spot"]) == -1 and not bool(none["lying"]), "no spots, no star")
	var no_rule := NhSky.star_at(1796522405000, { "period_s": 360, "lie_s": 300, "salt": 31, "spots": SPOTS, "mere_spots": MERE_SPOTS })
	fails += _ok(not bool(no_rule["mere"]), "no bright rule, never the Mere")
	return fails


static func _test_compass() -> int:
	var fails := 0
	var o := Vector2(100, 100)
	fails += _ok(NhSky.compass(o, o + Vector2(0, -50)) == "north", "up the screen is north")
	fails += _ok(NhSky.compass(o, o + Vector2(0, 50)) == "south", "down is south")
	fails += _ok(NhSky.compass(o, o + Vector2(80, 0)) == "east", "right is east")
	fails += _ok(NhSky.compass(o, o + Vector2(-60, -60)) == "north-west", "up-left is north-west")
	fails += _ok(NhSky.compass(o, o + Vector2(60, 58)) == "south-east", "down-right is south-east")
	fails += _ok(NhSky.compass(o, o) == "", "the same place has no direction")
	fails += _ok(NhSky.compass(Vector2(0, 1150), Vector2(1750, -1150)) == "north-east", "from the landing, the Rise is north-east")
	return fails


static func _test_streak() -> int:
	var fails := 0
	var c := Vector2(1000, -1000)
	var half := Vector2(320, 180)
	var s: Array = NhSky.streak(c, Vector2(-2000, 1000), half)
	var a: Vector2 = s[0]
	var b: Vector2 = s[1]
	fails += _ok(is_equal_approx(a.distance_to(b), 1.3 * 180.0), "as long as 1.3 x the view's short half")
	fails += _ok(NhSky.compass(a, b) == NhSky.compass(c, Vector2(-2000, 1000)), "it falls the way the star lands")
	fails += _ok(b.distance_to(c) > a.distance_to(c), "most of it is on the far side, where it's heading")
	fails += _ok(((a + b) * 0.5).y < c.y, "it crosses the sky over you, not through you")
	var s2: Array = NhSky.streak(c, c, half)
	fails += _ok(((s2[1] as Vector2) - (s2[0] as Vector2)).x > 0.0 and ((s2[1] as Vector2) - (s2[0] as Vector2)).y > 0.0,
		"with nowhere to point, a gentle slant down to the right")
	return fails


static func _test_edge() -> int:
	var fails := 0
	var view := Rect2(Vector2(-320, -180), Vector2(640, 360))
	fails += _ok(NhSky.edge_point(view, Vector2(2000, 0), 20) == Vector2(300, 0), "a light far east shows on the right edge")
	fails += _ok(NhSky.edge_point(view, Vector2(0, -900), 20) == Vector2(0, -160), "far north, on the top edge")
	var corner := NhSky.edge_point(view, Vector2(1000, 1000), 20)
	fails += _ok(is_equal_approx(corner.y, 160.0) and corner.x > 0.0 and corner.x <= 300.0, "far south-east, on the bottom edge (%s)" % corner)
	fails += _ok(NhSky.edge_point(view, Vector2(10, 10), 20) == Vector2(10, 10), "a light in view is where it is")
	fails += _ok(NhSky.edge_point(Rect2(0, 0, 10, 10), Vector2(500, 0), 20) == Vector2(5, 5), "a view too small for the inset: its middle")
	return fails
