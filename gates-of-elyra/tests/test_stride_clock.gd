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
	fails += _ok(not StrideClock.has_gaits({ "cols": 8 }), "a hand-drawn sheet has no gaits: it keeps its clock")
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
