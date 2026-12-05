class_name TestGwAlmanac
## Tests for living in Glintwold (GwAlmanac): the light's quarters (with the server's vectors), the settings' glow,
## the stone's two places by day, the spires' faces and glints, and holding a shard up. No nodes.

const GROUND := { "light_period": 600, "light_start": -135 }
## unix ms -> quarter, shared with server/test/glintwold_living_test.exs (Server.Worlds.Glintwold.quarter_at/2).
const VECTORS := [
	[0, 0], [74_000, 0], [76_000, 1], [100_000, 1], [224_000, 1], [226_000, 2], [250_000, 2], [376_000, 3],
	[400_000, 3], [524_000, 3], [526_000, 0], [550_000, 0], [600_000, 0], [1_764_000_000_000, 0],
	[1_764_000_100_000, 1], [1_764_000_250_000, 2], [1_764_000_400_000, 3],
]


static func run_all() -> int:
	var fails := 0
	print("TestGwAlmanac")
	fails += _test_quarters()
	fails += _test_quarter_vectors()
	fails += _test_settings()
	fails += _test_strength_and_rose()
	fails += _test_day_pair()
	fails += _test_spires()
	fails += _test_hold()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_quarters() -> int:
	var fails := 0
	fails += _ok(GwAlmanac.quarter(-0.75 * PI) == 0, "light from the upper left is the north-west quarter")
	fails += _ok(GwAlmanac.quarter(-0.25 * PI) == 1, "upper right: north-east")
	fails += _ok(GwAlmanac.quarter(0.25 * PI) == 2, "lower right: south-east")
	fails += _ok(GwAlmanac.quarter(0.75 * PI) == 3, "lower left: south-west")
	fails += _ok(GwAlmanac.quarter(PI) == 0 and GwAlmanac.quarter(-PI) == 0 and GwAlmanac.quarter(3.0 * PI) == 0,
		"the wrap at west is the north-west quarter")
	fails += _ok(absf(GwAlmanac.quarter_progress(-0.75 * PI) - 0.5) < 1e-5, "half way through a quarter reads 0.5")
	# the light comes round through the quarters in order
	var seen: Array = []
	for s in 600:
		var q := GwAlmanac.quarter_at(s * 1000, GROUND)
		if seen.is_empty() or int(seen[-1]) != q:
			seen.append(q)
	fails += _ok(seen == [0, 1, 2, 3, 0], "over one turn the light passes NW, NE, SE, SW and back (%s)" % [seen])
	return fails


static func _test_quarter_vectors() -> int:
	var bad := []
	for v in VECTORS:
		if GwAlmanac.quarter_at(int(v[0]), GROUND) != int(v[1]):
			bad.append(v)
	return _ok(bad.is_empty(), "the quarters agree with the server's vectors %s" % [bad])


static func _test_settings() -> int:
	var fails := 0
	var c := Vector2(0, -260)
	var east := c + Vector2(262, 0)
	fails += _ok(is_equal_approx(GwAlmanac.setting_glow(east, c, 0.0), 1.0), "light straight behind a setting: full glow")
	fails += _ok(is_equal_approx(GwAlmanac.setting_glow(east, c, PI, 0.2), 0.2), "light opposite: just the floor")
	var side := GwAlmanac.setting_glow(east, c, PI * 0.5, 0.2)
	fails += _ok(is_equal_approx(side, 0.2), "light to the side: the floor")
	var mid := GwAlmanac.setting_glow(east, c, PI * 0.2, 0.2)
	fails += _ok(mid > 0.3 and mid < 1.0, "part way round: part lit (%.2f)" % mid)
	# of eight settings round the rim, only a few blaze at any one moment, and they come round in turn
	var bright := 0
	for k in 8:
		var at := c + Vector2.RIGHT.rotated(PI / 8.0 + k * PI / 4.0) * 262.0
		if GwAlmanac.setting_glow(at, c, 0.3) > 0.6:
			bright += 1
	fails += _ok(bright >= 1 and bright <= 3, "a few of eight blaze at once (%d)" % bright)
	return fails


static func _test_strength_and_rose() -> int:
	var fails := 0
	fails += _ok(GwAlmanac.set_strength(600_000, 180_000) == 1.0, "a fresh glint is whole")
	fails += _ok(is_equal_approx(GwAlmanac.set_strength(90_000, 180_000), 0.5), "half way through its fade, half")
	fails += _ok(GwAlmanac.set_strength(0, 180_000) == 0.0 and GwAlmanac.set_strength(-5, 180_000) == 0.0, "gone, nothing")
	fails += _ok(GwAlmanac.full_rose(8, 8) and not GwAlmanac.full_rose(7, 8) and not GwAlmanac.full_rose(0, 0), "the full rose is every setting")
	return fails


static func _test_day_pair() -> int:
	var fails := 0
	var seen := {}
	for d in range(19999, 20006):   # one whole cycle (19999 = 7 * 2857)
		var p := GwAlmanac.day_pair(d, 7, 11)
		if p < 0 or p >= 7:
			fails += _ok(false, "day %d has a pair (%d)" % [d, p])
		seen[p] = true
	fails += _ok(seen.size() == 7, "over a cycle of seven days every pair comes up once (%d)" % seen.size())
	fails += _ok(GwAlmanac.day_pair(20001, 7, 11) == GwAlmanac.day_pair(20001, 7, 11), "the same on every screen")
	fails += _ok(GwAlmanac.day_pair(5, 0) == -1, "no pairs, none")
	return fails


static func _test_spires() -> int:
	var fails := 0
	var at := Vector2(120, -900)
	var faces := GwAlmanac.spire_faces(at)
	fails += _ok(faces.size() == 3 and faces == GwAlmanac.spire_faces(at), "a spire has three faces, always the same")
	fails += _ok(GwAlmanac.spire_faces(Vector2(300, -700)) != faces, "another spire has others")
	var ok_unit := true
	for f in faces:
		ok_unit = ok_unit and is_equal_approx((f as Vector2).length(), 1.0)
	fails += _ok(ok_unit, "faces are unit normals")
	# the mirror angle: a face whose normal is halfway between the light and the eye flashes fully
	var eye := at + Vector2(0, 80)            # you stand south of it
	var light := -0.5 * PI                    # the light due north
	var east_face := Vector2(1, 0)
	var g_e := GwAlmanac.glint(east_face, at, at + Vector2(80, 0), 0.0)
	fails += _ok(is_equal_approx(g_e, 1.0), "light from the east, eye to the east: its east face flashes")
	var g_off := GwAlmanac.glint(east_face, at, eye, light)
	fails += _ok(g_off < 0.5, "light from the north, eye to the south: the east face doesn't (%.2f)" % g_off)
	fails += _ok(GwAlmanac.glint(east_face, at, at, 0.0) == 0.0, "an eye right on the spire sees nothing")
	return fails


static func _test_hold() -> int:
	var fails := 0
	var r := GwAlmanac.hold_step(0.0, 0.0, 0.5, 1.5)
	fails += _ok(not bool(r["done"]) and is_equal_approx(float(r["t"]), 0.5), "still: the hold grows")
	r = GwAlmanac.hold_step(1.2, 0.0, 0.5, 1.5)
	fails += _ok(bool(r["done"]), "held long enough: done")
	r = GwAlmanac.hold_step(1.2, 40.0, 0.1, 1.5)
	fails += _ok(bool(r["broken"]) and float(r["t"]) == 0.0, "walking off lets it go")
	return fails
