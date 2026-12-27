class_name TestStrideClock
## The legs turn over by the ground covered, so a paw that's down stays put (StrideClock).

const TWO := { "size": 1.0, "gaits": [
	{ "col": 0, "frames": 8, "stride": 16.0 }, { "col": 24, "frames": 8, "stride": 40.0, "from": 72.0, "until": 60.0 }] }


static func run_all() -> int:
	print("TestStrideClock")
	var fails := 0
	for v in [20.0, 47.0, 64.0]:
		fails += _ok(absf(_strides(TWO, v, 4.0) - v * 4.0 / 16.0) < 0.2, "at %d px/s, one stride every 16 px" % v)
	fails += _ok(absf(_strides(TWO, 118.0, 4.0) - 118.0 * 4.0 / 40.0) < 0.2, "at a player's walking pace it runs: one every 40 px")
	var big := TWO.duplicate()
	big["size"] = 1.25
	fails += _ok(absf(_strides(big, 40.0, 4.0) - 8.0) < 0.2, "a bigger animal's stride is longer")
	var c := StrideClock.new()
	c.column(TWO, 66.0, 0.0)
	fails += _ok(c.column(TWO, 66.0, 0.01) < 8, "speeding up, it still trots at 66")
	fails += _ok(c.column(TWO, 80.0, 0.02) >= 24, "runs at 80")
	fails += _ok(c.column(TWO, 66.0, 0.03) >= 24, "slowing down, it still runs at 66")
	fails += _ok(c.column(TWO, 50.0, 0.04) < 8, "and trots again at 50")
	var a := c.column(TWO, 50.0, 0.3)
	fails += _ok(c.column(TWO, 50.0, 0.3) == a, "asked twice at one moment, the same frame (a reflection)")
	var back := StrideClock.new()
	back.column(TWO, -16.0, 0.0)
	fails += _ok(back.column(TWO, -16.0, 0.2) == 6, "stepping back, the stride plays backwards")
	var gone := StrideClock.new()
	gone.column(TWO, 16.0, 0.0)
	fails += _ok(gone.column(TWO, 16.0, 60.0) == 2, "a minute off screen isn't walked through")
	fails += _test_flight()
	fails += _test_lift()
	fails += _test_an_uneven_mover_keeps_its_gait()
	fails += _test_wandering_animals_keep_an_even_walk()
	fails += _ok(not StrideClock.has_gaits({ "cols": 8 }), "a hand-drawn sheet has no gaits: it keeps its clock")
	return fails


## A bird hops when it's slow and flies when it isn't, its wings beating by the clock, not by the ground.
static func _test_flight() -> int:
	var bird := { "size": 1.0, "gaits": [
		{ "col": 0, "frames": 8, "stride": 8.0 }, { "col": 24, "frames": 8, "beat": 2.5, "rise": 7.0, "from": 16.0, "until": 10.0 }] }
	var fails := _ok(absf(_strides(bird, 20.0, 4.0) - 10.0) < 0.2, "slow or fast, a bird's wings beat 2.5 times a second")
	fails += _ok(absf(_strides(bird, 118.0, 4.0) - 10.0) < 0.2, "...at walking pace too")
	fails += _ok(absf(_strides(bird, 8.0, 4.0) - 4.0) < 0.2, "pottering, it hops: one every 8 px")
	fails += _ok(StrideClock.flight(TWO).is_empty() and int(StrideClock.flight(bird)["col"]) == 24, "only a bird flies")
	var c := StrideClock.new()
	c.column(bird, 8.0, 0.0)
	fails += _ok(not c.in_air(bird) and c.height(bird, false, 0.0) == 0.0, "hopping, it's on the ground")
	c.column(bird, 60.0, 0.1)
	fails += _ok(c.in_air(bird) and is_equal_approx(c.height(bird, true, 0.0), 7.0), "taking off, it's drawn from the ground up")
	var halfway := c.height(bird, true, 0.09)
	fails += _ok(halfway > 1.0 and halfway < 6.0 and c.height(bird, true, 0.09) == halfway, "...rising (the same asked twice)")
	fails += _ok(c.height(bird, true, 0.3) == 0.0, "...to its flying height")
	fails += _ok(is_equal_approx(c.up(bird), 7.0) and c.up(TWO) == 0.0, "...and what's attached to it goes up too")
	fails += _ok(is_equal_approx(c.height(bird, false, 0.3), -7.0) and c.height(bird, false, 0.6) == 0.0, "landing, it comes down")
	var up := StrideClock.new()
	fails += _ok(up.height(bird, true, 5.0) == 0.0, "first seen in the air, it's simply there")
	return fails


## A spring in its step goes up while its paws are off the ground, and is over when they're down.
static func _test_lift() -> int:
	var fox := { "size": 1.0, "gaits": [
		{ "col": 0, "frames": 8, "stride": 16.0, "air": [0.25, 0.75] }, { "col": 24, "frames": 8, "stride": 40.0, "from": 72.0, "until": 60.0, "air": [0.9] }] }
	var run := StrideClock.new()
	run.column(fox, 80.0, 0.0)
	var at := func(turn: float) -> float:
		run._turn = turn
		return run.lift(fox)
	var fails := _ok(is_equal_approx(at.call(0.9), 1.0) and at.call(0.0) > 0.0 and at.call(0.0) < 1.0, "running, it's highest in the middle of the leap")
	fails += _ok(at.call(0.2) == 0.0 and at.call(0.4) == 0.0 and at.call(0.6) == 0.0, "...and not lifted at all while its paws are down")
	var trot := StrideClock.new()
	trot.column(fox, 20.0, 0.0)
	trot._turn = 0.75
	fails += _ok(is_equal_approx(trot.lift(fox), 0.5), "trotting, it leaves the ground twice a stride, half as high")
	trot._turn = 0.5
	fails += _ok(trot.lift(fox) == 0.0, "...and comes down between")
	fails += _ok(run.lift(TWO) == 0.0 and run.lift({}) == 0.0, "a gait that never leaves the ground isn't lifted")
	# The real ones: every gait of the companion's animals but a cat's walk and a bird's flight has a moment in the air.
	var none := []
	var species: Dictionary = WorldData.load_json("res://data/pals.json")["species"]
	for kind in ["fox", "wolf", "cat", "rabbit", "bird"]:
		for g in species[kind]["gaits"]:
			if not (g as Dictionary).has("air"):
				none.append("%s %d" % [kind, int(g["col"])])
	fails += _ok(none == ["cat 0", "bird 24"], "only a cat's walk and a bird's flight have no leap in them (%s)" % [none])
	return fails


## Another player is eased along between updates, so their speed jitters: `steady` chooses the gait, the ground covered still
## turns the legs.
static func _test_an_uneven_mover_keeps_its_gait() -> int:
	var fails := 0
	var c := StrideClock.new()
	var walked := true
	for i in 60:
		walked = walked and c.column(TWO, 90.0 if i % 2 == 0 else 5.0, i / 60.0, 20.0) < int(TWO["gaits"][1]["col"])
	fails += _ok(walked, "told a steady walking speed, it walks through every jolt")
	fails += _ok(c.column(TWO, 5.0, 1.0, 500.0) >= int(TWO["gaits"][1]["col"]), "...and runs when that says so")
	return fails


## How many strides it takes in `secs` at a steady speed, counted a frame at a time.
static func _strides(sheet: Dictionary, speed: float, secs: float) -> float:
	var c := StrideClock.new()
	var first := -1
	var turned := 0
	var last := 0
	var n := int(secs * 120.0)
	for i in n + 1:
		var col := c.column(sheet, speed, i / 120.0) % 8
		if first < 0:
			first = col
			last = col
		turned += posmod(col - last, 8)
		last = col
	return turned / 8.0


static func _ok(cond: bool, what: String) -> int:
	if cond:
		print("  ok   ", what)
		return 0
	printerr("  FAIL ", what)
	return 1


## The server moves a wandering animal 10 times a second and PalView glides it there, so it surges and slows between two
## updates. Its legs don't: no species changes gait on the way, and none scurries (the Vale's cats once did both).
static func _test_wandering_animals_keep_an_even_walk() -> int:
	var fails := 0
	for sp in ["cat", "fox", "rabbit", "wolf", "bird"]:
		var pal := PalView.new()
		pal.setup_species(sp, 0)
		var sheet: Dictionary = PalView.sheet_info(sp, 0)["sheet"]
		var clock := StrideClock.new()
		var at := Vector2.ZERO
		var gaits := {}
		var steps := 0
		var was := -1
		for f in 360:
			if f % 6 == 0:
				at.x += 2.6      # 26 px/s, as Server.AmbientPals walks them
				pal.set_remote_state(at, Vector2.RIGHT)
			pal._process(1.0 / 60.0)
			if f < 60:
				continue         # (setting off)
			var col := clock.column(sheet, pal._speed, f / 60.0)
			gaits[clock._gait] = true
			steps += 1 if col != was else 0
			was = col
		var strides := steps / 8.0 / 5.0
		fails += _ok(gaits.size() == 1 and strides < 2.7, "a wandering %s keeps one gait, %.1f strides a second" % [sp, strides])
		pal.free()
	return fails
