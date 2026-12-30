class_name TestFishing
## Tests for fishing's pure logic (usable items, docs/usable-items-design.md): the timing ring (FishingRing)
## lands a tap in its window and lets a fish go otherwise, and the water (FishingWater) finds where a cast
## lands, in ponds and rivers and in water a world adds (the tide), and nowhere dry.


static func run_all() -> int:
	var fails := 0
	print("TestFishing")
	fails += _test_a_tap_in_the_window_lands()
	fails += _test_a_tap_outside_the_window_misses()
	fails += _test_no_tap_times_out_after_the_passes()
	fails += _test_the_first_tap_decides()
	fails += _test_the_ring_meets_the_target_at_the_window()
	fails += _test_a_quicker_ring_is_quicker()
	fails += _test_the_climb_tops_out_as_the_ring_meets_the_target()
	fails += _test_ponds_and_rivers_are_water()
	fails += _test_pond_water_follows_its_bank()
	fails += _test_a_cast_lands_in_the_water_ahead()
	fails += _test_a_cast_finds_water_beside_you()
	fails += _test_no_water_in_reach_means_no_cast()
	fails += _test_water_a_world_adds_counts()
	fails += _test_far_water_is_skipped_but_near_water_found()
	fails += _test_an_authored_shore_is_the_waters_edge()
	fails += _test_the_shore_map_tells_true_distances()
	fails += _test_holes_in_the_ice_are_the_only_water()
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1


# Run the ring to `share` of the way through its first pass.
## The notes heard as the ring closes: one a step, evenly, the top one within a frame of the target, both passes, at any speed.
static func _test_the_climb_tops_out_as_the_ring_meets_the_target() -> int:
	var fails := 0
	for speed: float in [1.0, 1.7]:
		var ring := FishingRing.new(0.2, speed)
		var steps: Array[int] = []
		var tops: Array[float] = []
		while not ring.is_over():
			ring.update(1.0 / 60.0)
			var s := ring.cue()
			if s >= 0:
				steps.append(s)
			if s == FishingRing.CUE_STEPS:
				tops.append(absf(ring.progress() - FishingRing.TARGET) * ring.pass_seconds())
		fails += _ok(steps == [1, 2, 3, 4, 0, 1, 2, 3, 4], "each pass climbs to the target, the bite's bell standing in for the first note (%s)" % [steps])
		fails += _ok(tops.size() == 2 and tops.max() < 0.02, "the top note sounds as the ring meets the circle")
	var early := FishingRing.new(0.2, 1.0)
	early.update(early.pass_seconds() * FishingRing.TARGET - 0.1)
	fails += _ok(early.cue(0.05) == 3 and early.cue(0.1001) == 4, "asked for early, it comes early (a slow speaker)")
	early.tap()
	return fails + _ok(early.cue(1.0) == -1, "and nothing more once you've tapped")


static func _ring_at(ring: FishingRing, share: float) -> FishingRing:
	ring.update(ring.pass_seconds() * share)
	return ring


static func _test_a_tap_in_the_window_lands() -> int:
	var ring := _ring_at(FishingRing.new(0.2, 1.0), FishingRing.TARGET)
	return _ok(ring.in_window() and ring.tap() == "landed" and ring.result() == "landed", "a tap as the ring meets the target lands the fish")


static func _test_a_tap_outside_the_window_misses() -> int:
	var early := _ring_at(FishingRing.new(0.2, 1.0), 0.3)
	var late := _ring_at(FishingRing.new(0.2, 1.0), 0.95)
	return _ok(early.tap() == "missed" and late.tap() == "missed", "a tap too early or too late lets it go")


static func _test_no_tap_times_out_after_the_passes() -> int:
	var ring := FishingRing.new(0.2, 1.0)
	ring.update(ring.pass_seconds() * (FishingRing.PASSES - 0.05))
	var still_running := not ring.is_over()
	ring.update(ring.pass_seconds() * 0.1)
	return _ok(still_running and ring.result() == "timeout", "the ring comes round %d times, then the fish swims off" % FishingRing.PASSES)


static func _test_the_first_tap_decides() -> int:
	var ring := _ring_at(FishingRing.new(0.2, 1.0), 0.2)
	ring.tap()
	ring.update(ring.pass_seconds() * (FishingRing.TARGET - 0.2))
	return _ok(ring.tap() == "missed", "a second tap can't undo a miss")


static func _test_the_ring_meets_the_target_at_the_window() -> int:
	var ring := _ring_at(FishingRing.new(0.2, 1.0), FishingRing.TARGET)
	var meets := is_equal_approx(ring.ring_scale(), FishingRing.target_scale())
	var warm := ring.closeness() > 0.95
	var cold := _ring_at(FishingRing.new(0.2, 1.0), 0.05).closeness() < 0.05
	return _ok(meets and warm and cold, "the ring meets the target circle just as the window opens, warming as it nears")


static func _test_a_quicker_ring_is_quicker() -> int:
	var slow := FishingRing.new(0.2, 1.0)
	var quick := FishingRing.new(0.1, 1.4)
	return _ok(quick.pass_seconds() < slow.pass_seconds() and quick.window < slow.window, "a rarer fish's ring closes faster, with a narrower window")


## A lake with one drawn outline: that's the water, whatever its ponds say, a little way in from the edge.
static func _test_an_authored_shore_is_the_waters_edge() -> int:
	var d := { "ponds": [{ "center": [900, 0], "radius": 300 }], "shore": [[0, 0], [400, 0], [400, 300], [0, 300]] }
	var w := FishingWater.from_world(d)
	var ok := w.has_water() and w.is_water(Vector2(200, 150)) and w.is_water(Vector2(40, 150)) \
		and not w.is_water(Vector2(10, 150)) and not w.is_water(Vector2(900, 0)) \
		and w.cast_point(Vector2(-20, 150), Vector2.RIGHT) != null and w.cast_point(Vector2(-600, 150), Vector2.LEFT) == null \
		and PondShape.outline_in({}).is_empty()
	return _ok(ok, "a lake's own outline is where its water is")


## The glass ground's map of a shore: under 0 in the water, exact near the edge (where the line is
## drawn), and close enough far out (where it only drives a slow change of colour).
static func _test_the_shore_map_tells_true_distances() -> int:
	var shore := PackedVector2Array()
	for i in 90:
		shore.append(Vector2.from_angle(TAU * i / 90.0) * 200.0)
	var img := GlassGround.shore_map(Rect2(-320, -320, 640, 640), Vector2i(80, 80), 8.0, shore)
	var near := 0.0
	var far := 0.0
	for y in 80:
		for x in 80:
			var real := (Vector2(x + 0.5, y + 0.5) * 8.0 - Vector2(320, 320)).length() - 200.0
			var off := absf(img.get_pixel(x, y).r - minf(real, 64.0))
			if absf(real) < 50.0:
				near = maxf(near, off)
			else:
				far = maxf(far, off)
	return _ok(near < 0.25 and far < 5.0, "the shore's map is true to %.2f px by the edge, %.1f far out" % [near, far])


static func _water() -> FishingWater:
	return FishingWater.from_world({
		"ponds": [{ "center": [0, 0], "radius": 50 }],
		"river": { "rect": [400, 0, 300, 100] },
	})


static func _test_ponds_and_rivers_are_water() -> int:
	var w := _water()
	var ok := w.is_water(Vector2(10, 10)) and w.is_water(Vector2(500, 50)) and not w.is_water(Vector2(48, 0)) \
		and not w.is_water(Vector2(200, 200)) and w.has_water() and not FishingWater.from_world({}).has_water()
	return _ok(ok, "ponds (a little inside their edge) and rivers are water; the bank and the meadow are not")


# The pond at (300, 200), radius 100 bulges to ~119 px at angle ~2.076 and dips to ~85 px at ~5.379
# (see test_solids.gd): water follows the drawn bank, not the nominal circle.
static func _test_pond_water_follows_its_bank() -> int:
	var w := FishingWater.from_world({ "ponds": [{ "center": [300, 200], "radius": 100 }] })
	var c := Vector2(300, 200)
	var ok := w.is_water(c + Vector2.from_angle(2.0758) * 105.0) and not w.is_water(c + Vector2.from_angle(5.3789) * 82.0)
	return _ok(ok, "a pond's water bulges and dips with its drawn bank")


static func _test_a_cast_lands_in_the_water_ahead() -> int:
	var p: Variant = _water().cast_point(Vector2(0, -80), Vector2.DOWN)
	return _ok(p is Vector2 and _water().is_water(p) and (p as Vector2).y > -50.0 and absf((p as Vector2).x) < 1.0, "facing the pond, the bobber lands in it, straight ahead")


static func _test_a_cast_finds_water_beside_you() -> int:
	var p: Variant = _water().cast_point(Vector2(-80, 0), Vector2.UP)
	return _ok(p is Vector2 and _water().is_water(p), "facing away along the shore, the cast still finds the pond beside you")


static func _test_no_water_in_reach_means_no_cast() -> int:
	return _ok(_water().cast_point(Vector2(200, 300), Vector2.DOWN) == null, "with no water in reach, there's nowhere to cast")


static func _test_water_a_world_adds_counts() -> int:
	var w := FishingWater.from_world({})
	w.set_extra(func(p: Vector2) -> bool: return p.y > 100.0)
	var p: Variant = w.cast_point(Vector2(0, 60), Vector2.DOWN)
	return _ok(w.has_water() and p is Vector2 and (p as Vector2).y > 100.0, "water a world adds (the tide) can be fished too")


static func _test_far_water_is_skipped_but_near_water_found() -> int:
	# Many ponds far away and one in reach: the cast still finds the near one (the reach prefilter keeps it),
	# and standing far from all of them there's nowhere to cast.
	var ponds: Array = [{ "center": [0, 0], "radius": 50 }]
	for k in 30:
		ponds.append({ "center": [2000 + k * 200, 2000], "radius": 80 })
	var w := FishingWater.from_world({ "ponds": ponds, "river": { "rect": [5000, 0, 300, 100] } })
	var near: Variant = w.cast_point(Vector2(0, -110), Vector2.DOWN)
	var river: Variant = w.cast_point(Vector2(4950, 50), Vector2.RIGHT)
	var dry: Variant = w.cast_point(Vector2(1000, 1000), Vector2.DOWN)
	return _ok(near is Vector2 and w.is_water(near) and river is Vector2 and w.is_water(river) and dry == null,
		"a cast only looks at water in reach, and still finds it at the far edge of reach")


## A world that fishes through holes in the ice (Drifthallow): only the holes are water, never its frozen ponds, and
## a cast from the stool beside one lands in it.
static func _test_holes_in_the_ice_are_the_only_water() -> int:
	var w := FishingWater.from_world({ "ponds": [{ "center": [0, 0], "radius": 200 }],
		"fishing": { "holes": [[40, 0]], "hole_radius": 12 } })
	var p: Variant = w.cast_point(Vector2(16, 0), Vector2.RIGHT)
	return _ok(w.is_water(Vector2(40, 0)) and w.is_water(Vector2(51, 0)) and not w.is_water(Vector2(54, 0))
		and not w.is_water(Vector2(-60, 0)) and p != null and (p as Vector2).distance_to(Vector2(40, 0)) <= 12.0
		and w.cast_point(Vector2(-100, 0), Vector2.LEFT) == null and (FishingWater.from_world({}).has_water() == false),
		"holes in the ice are the only water, and a cast from beside one lands in it")
