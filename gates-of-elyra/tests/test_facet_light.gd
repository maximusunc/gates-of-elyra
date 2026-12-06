class_name TestFacetLight
## Tests for Glintwold's turning light (FacetLight): a pure function of the shared clock. No nodes.


static func run_all() -> int:
	var fails := 0
	print("TestFacetLight")
	fails += _test_starts_from_the_upper_left()
	fails += _test_turns_once_a_period()
	fails += _test_turns_slowly_and_smoothly()
	fails += _test_config()
	fails += _test_tint_matches_the_quarters()
	fails += _test_tint_holds_then_eases()
	fails += _test_tint_comes_round()
	fails += _test_tint_is_shared_and_gentle()
	fails += _test_tint_config_and_wash()
	return fails


static func _close(a: Color, b: Color, eps := 1e-4) -> bool:
	return absf(a.r - b.r) < eps and absf(a.g - b.g) < eps and absf(a.b - b.b) < eps


static func _test_tint_matches_the_quarters() -> int:
	# at the middle of each quarter the light is that quarter's colour: the colour a shard is cut in right then
	var fails := 0
	for q in 4:
		var a := -0.75 * PI + q * PI * 0.5
		fails += _ok(GwAlmanac.quarter(a) == q and _close(FacetLight.tint(a), FacetLight.DEFAULT_TINTS[q]),
			"mid-quarter %d the light is that quarter's colour" % q)
	# and the first moment of a turn (light_start -135) is the gold
	var cfg := { "light_period": 600, "light_start": -135 }
	fails += _ok(_close(FacetLight.tint_from_config(cfg, 0), FacetLight.DEFAULT_TINTS[0]), "a turn begins in the gold")
	return fails


static func _test_tint_holds_then_eases() -> int:
	var fails := 0
	var mid := -0.75 * PI
	var step := PI * 0.5
	# within the hold either side of the middle, it doesn't change at all
	fails += _ok(_close(FacetLight.tint(mid + step * 0.15), FacetLight.DEFAULT_TINTS[0])
		and _close(FacetLight.tint(mid - step * 0.15), FacetLight.DEFAULT_TINTS[0]), "a colour holds round its quarter's middle")
	# half way between two middles (the quarter's edge) it's half of each
	var half: Color = (FacetLight.DEFAULT_TINTS[0] as Color).lerp(FacetLight.DEFAULT_TINTS[1], 0.5)
	fails += _ok(_close(FacetLight.tint(mid + step * 0.5), half), "at the quarter's edge it is half way to the next")
	return fails


static func _test_tint_comes_round() -> int:
	# the turn wraps: just before the gold's middle (coming round from the violet) is all but gold, with no seam
	var fails := 0
	var mid := -0.75 * PI
	var before := FacetLight.tint(mid - 0.0001)
	var after := FacetLight.tint(mid + 0.0001)
	fails += _ok(_close(before, after, 1e-3), "no seam where the turn comes round")
	var biggest := 0.0
	var ms := 1_764_000_000_000
	for i in 600:
		var c0 := FacetLight.tint_from_config({}, ms + i * 1000)
		var c1 := FacetLight.tint_from_config({}, ms + i * 1000 + 16)
		biggest = maxf(biggest, maxf(absf(c0.r - c1.r), maxf(absf(c0.g - c1.g), absf(c0.b - c1.b))))
	fails += _ok(biggest < 0.001, "a frame changes the colour by a hair, never a jump (%f)" % biggest)
	return fails


static func _test_tint_is_shared_and_gentle() -> int:
	var fails := 0
	var ms := 1_764_000_123_456
	fails += _ok(_close(FacetLight.tint_from_config({}, ms), FacetLight.tint_from_config({}, ms)),
		"the same moment gives the same colour (everyone sees one light)")
	fails += _ok(_close(FacetLight.tint_from_config({}, ms), FacetLight.tint_from_config({}, ms + 600_000)),
		"one turn later the colour is back")
	var gentle := true
	for i in 360:
		var c := FacetLight.tint(deg_to_rad(float(i)))
		for v in [c.r, c.g, c.b]:
			if v < 0.8 or v > 1.1:
				gentle = false
	fails += _ok(gentle, "every point of the turn is a gentle multiplier (0.8 .. 1.1)")
	return fails


static func _test_tint_config_and_wash() -> int:
	var fails := 0
	var cfg := { "light_period": 600, "light_start": -135, "light_tints": [[1, 0, 0], [0, 0, 1]], "light_tint_hold": 0.0 }
	fails += _ok(_close(FacetLight.tint_from_config(cfg, 0), Color(1, 0, 0)), "the config's own tints are used")
	fails += _ok(_close(FacetLight.tint_from_config(cfg, 300_000), Color(0, 0, 1)), "spaced evenly round the turn")
	fails += _ok(_close(FacetLight.tint(0.0, []), Color(1, 1, 1)), "no tints: white light")
	var w := FacetLight.wash(Color(1.0, 0.98, 0.94), Color(1.1, 0.9, 0.8), 0.5)
	fails += _ok(_close(w, Color(1.05, 0.98 * 0.95, 0.94 * 0.9)), "the wash is the world's tint times the light, part way")
	fails += _ok(_close(FacetLight.wash(Color(0.9, 0.9, 0.9), Color(2, 0, 0), 0.0), Color(0.9, 0.9, 0.9)),
		"a wash of strength 0 leaves the world's tint alone")
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_starts_from_the_upper_left() -> int:
	var a := FacetLight.angle(0)
	var d := FacetLight.direction(a)
	return _ok(d.x < -0.6 and d.y < -0.6, "at the start of a turn the light is up and to the left")


static func _test_turns_once_a_period() -> int:
	var fails := 0
	var ms := 1_764_000_000_000   # a real-looking unix time, so precision is tested too
	var a0 := FacetLight.angle(ms, 600.0)
	var a1 := FacetLight.angle(ms + 600_000, 600.0)
	fails += _ok(absf(angle_difference(a0, a1)) < 1e-6, "one period later the light is back where it was")
	var half := FacetLight.angle(ms + 300_000, 600.0)
	fails += _ok(absf(absf(angle_difference(a0, half)) - PI) < 1e-6, "half a period later it stands opposite")
	return fails


static func _test_turns_slowly_and_smoothly() -> int:
	var ms := 1_764_000_000_000
	var biggest := 0.0
	for i in 200:
		var a := FacetLight.angle(ms + i * 1000, 600.0)
		var b := FacetLight.angle(ms + i * 1000 + 16, 600.0)
		biggest = maxf(biggest, absf(angle_difference(a, b)))
	return _ok(biggest < 0.001, "a frame moves the light by a hair, never a jump (%f rad)" % biggest)


static func _test_config() -> int:
	var a := FacetLight.from_config({ "light_period": 600, "light_start": 0 }, 0)
	var b := FacetLight.from_config({ "light_period": 600, "light_start": 90 }, 0)
	return _ok(absf(a) < 1e-6 and absf(b - PI * 0.5) < 1e-6, "the ground's config sets where the turn starts (in degrees)")
