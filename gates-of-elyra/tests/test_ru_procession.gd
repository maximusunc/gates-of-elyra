class_name TestRuProcession
## Tests for the Ruin's Procession (RuProcession, docs/worlds/the-ruin.md): who walks the colonnade two by two.

const CFG := {
	"rect": [400, 330, 980, 470], "lanes": [376, 424], "from_x": 404, "to_x": 964, "step": 40,
	"abreast": 44, "gap": [22, 96], "speed": 14, "end_x": 936,
}


static func run_all() -> int:
	var fails := 0
	print("TestRuProcession")
	fails += _test_abreast()
	fails += _test_pairs()
	fails += _test_stones()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_abreast() -> int:
	var f := 0
	var east := Vector2(60, 0)
	f += _ok(RuProcession.abreast(Vector2(600, 376), east, Vector2(610, 424), east, CFG) == 1, "side by side, walking east")
	f += _ok(RuProcession.abreast(Vector2(600, 376), -east, Vector2(610, 424), -east, CFG) == -1, "walking back west")
	f += _ok(RuProcession.abreast(Vector2(600, 376), east, Vector2(700, 424), east, CFG) == 0, "one far ahead: not abreast")
	f += _ok(RuProcession.abreast(Vector2(600, 400), east, Vector2(600, 405), east, CFG) == 0, "on top of each other: not two lanes")
	f += _ok(RuProcession.abreast(Vector2(600, 376), east, Vector2(600, 424), -east, CFG) == 0, "opposite ways: no")
	f += _ok(RuProcession.abreast(Vector2(600, 376), Vector2.ZERO, Vector2(600, 424), east, CFG) == 0, "one standing: no")
	f += _ok(RuProcession.abreast(Vector2(300, 376), east, Vector2(300, 424), east, CFG) == 0, "off the colonnade: no")
	return f


static func _test_pairs() -> int:
	var f := 0
	var e := Vector2(50, 0)
	var walkers := [
		{ "pos": Vector2(500, 376), "vel": e }, { "pos": Vector2(820, 376), "vel": e },
		{ "pos": Vector2(505, 424), "vel": e }, { "pos": Vector2(830, 424), "vel": e },
		{ "pos": Vector2(700, 400), "vel": Vector2.ZERO },
	]
	var p := RuProcession.pairs(walkers, CFG)
	f += _ok(p.size() == 2, "two pairs walk together")
	f += _ok(p.size() == 2 and p[0][0] == 0 and p[0][1] == 2 and p[1][0] == 1 and p[1][1] == 3, "each with its neighbour")
	f += _ok(RuProcession.pairs([], CFG).is_empty(), "nobody: no pairs")
	return f


static func _test_stones() -> int:
	var f := 0
	f += _ok(RuProcession.stone_count(CFG) == 15, "fifteen pairs of flagstones")
	f += _ok(RuProcession.stone_at(404, CFG) == 0 and RuProcession.stone_at(964, CFG) == 14, "the first and the last")
	f += _ok(RuProcession.stone_at(300, CFG) == -1, "off the end: none")
	f += _ok(RuProcession.stone_pos(2, 1, CFG) == Vector2(484, 424), "where a stone lies")
	f += _ok(RuProcession.lane_of(380, CFG) == 0 and RuProcession.lane_of(420, CFG) == 1, "which lane")
	f += _ok(RuProcession.lane_of(400, CFG, 10.0) == -1, "between the lanes: neither")
	f += _ok(RuProcession.at_end(940, 1, CFG) and not RuProcession.at_end(940, -1, CFG), "the far end is east")
	f += _ok(RuProcession.abreast_spot(Vector2(600, 380), 0, CFG) == Vector2(600, 424), "the companion keeps the other lane")
	return f
