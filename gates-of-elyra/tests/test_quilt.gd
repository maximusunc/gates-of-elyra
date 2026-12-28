class_name TestQuilt
## Tests for Quilt: how high Dozewood's duvet is under your feet.


static func run_all() -> int:
	var fails := 0
	print("TestQuilt")
	fails += _ok(absf(Quilt.up(Vector2.ZERO) + Quilt.SUNK) < 0.01, "a stitched corner is the lowest it gets")
	fails += _ok(absf(Quilt.up(Vector2(36, 0)) - (Quilt.RISE - Quilt.SUNK)) < 0.01, "the middle of a diamond is the highest")
	fails += _ok(absf(Quilt.up(Vector2(18, 12)) + Quilt.SUNK) < 0.01, "a seam is low all along")
	var same := true
	var smooth := true
	for i in 200:
		var p := Vector2(i * 7.3 - 500.0, i * 3.1 - 200.0)
		same = same and absf(Quilt.up(p) - Quilt.up(p + Vector2(72, 0))) < 0.01 and absf(Quilt.up(p) - Quilt.up(p + Vector2(0, 48))) < 0.01
		smooth = smooth and absf(Quilt.under(p) - Quilt.under(p + Vector2(1, 0))) < 1.0
	fails += _ok(same, "it goes on the same for ever")
	fails += _ok(smooth, "a step never jolts whoever takes it")
	fails += _ok(Quilt.under(Vector2.ZERO) > Quilt.up(Vector2.ZERO) + 1.5, "feet bridge a seam")
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  PASS  " if cond else "  FAIL  ", label)
	return 0 if cond else 1
