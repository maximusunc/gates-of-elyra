class_name TestWaterTools
## Tests for the water tools' pure rules: the evening clock and the bank cells (held to the server's vectors), which
## items are rods, a round at the pan, feeling for the magnet's tug, and the long rod's cast.


static func run_all() -> int:
	var fails := 0
	print("TestWaterTools")
	var v: Dictionary = WorldData.load_json("res://tests/world_fixtures/water_vectors.json")
	var same := true
	for e in v["evening"]:
		same = same and WaterTools.is_evening(int(e[0])) == bool(e[1])
	for c in v["cell"]:
		same = same and WaterTools.cell(String(c[0]), Vector2(float(c[1][0]), float(c[1][1]))) == String(c[2])
	fails += _ok(same, "evening and the bank cells agree with the server's vectors")

	fails += _ok(RodStyle.is_rod("rod") and RodStyle.is_rod("rod_night") and not RodStyle.is_rod("pan")
		and RodStyle.is_rod_item({ "key": "x", "use": "fish" }) and not RodStyle.is_rod_item({}), "any rod is a rod")

	var still := PanSwirl.new(5.0)
	var wild := PanSwirl.new(5.0)
	var steady := PanSwirl.new(5.0)
	for i in 500:
		still.update(0.01, false)
		wild.update(0.01, true)
		steady.update(0.01, steady.speed < 0.6)
	fails += _ok(still.done() and still.score() == 0.0, "a pan left still keeps nothing extra")
	fails += _ok(wild.slopped > 2.0 and wild.score() < 0.2, "too fast and it slops out")
	fails += _ok(steady.score() > 0.95, "a gentle, steady swirl is as good as it gets")

	var m := MagnetSense.new(0.5, 3.2, 0.22)
	var met := false
	var strongest := 0.0
	for i in 320:
		m.update(0.01)
		met = met or m.on_it()
		strongest = maxf(strongest, m.tug())
	fails += _ok(met and strongest > 0.95, "the magnet passes over the iron once a swing, and pulls hardest there")
	fails += _ok(MagnetSense.new(0.5).tug() < 0.3, "and hardly at all away from it")

	var w := FishingWater.from_world({ "river": { "rect": [-500, 50, 1000, 300] } })
	var near: Variant = w.cast_point(Vector2.ZERO, Vector2.DOWN)
	var far: Variant = w.cast_point(Vector2.ZERO, Vector2.DOWN, 2.0)
	fails += _ok(near is Vector2 and far is Vector2 and (far as Vector2).y > (near as Vector2).y + 60.0
		and (far as Vector2).y <= FishingWater.REACH_MAX * 2.0, "the long rod casts further out")
	fails += _ok(w.cast_point(Vector2(0, -100), Vector2.DOWN) == null and w.cast_point(Vector2(0, -100), Vector2.DOWN, 2.0) is Vector2,
		"and reaches water the old one can't")
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  PASS  " if cond else "  FAIL  ", label)
	return 0 if cond else 1
