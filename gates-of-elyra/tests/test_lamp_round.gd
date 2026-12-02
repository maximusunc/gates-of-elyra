class_name TestLampRound
## Tests for LampRound, the pure half of Dozewood's Lamp Round: which lamps are warm and until when, lit only by
## what the server says, dimmed when their time runs out, and which dim lamp is nearest.


static func run_all() -> int:
	var fails := 0
	print("TestLampRound")
	fails += _test_from_props()
	fails += _test_light_and_dim()
	fails += _test_restore()
	fails += _test_nearest_dim()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _round() -> LampRound:
	return LampRound.from_props([
		{ "id": "a", "type": "dz_hanging_lamp", "position": [0, 0] },
		{ "id": "b", "type": "dz_hanging_lamp", "position": [100, 0] },
		{ "id": "hammock", "type": "dz_hammock", "position": [10, 0] },
		{ "id": "c", "type": "dz_hanging_lamp", "position": [0, 300] },
		{ "id": "nowhere", "type": "dz_hanging_lamp" },
	], "dz_hanging_lamp")


static func _test_from_props() -> int:
	var f := 0
	var r := _round()
	f += _ok(r.size() == 3 and r.ids() == ["a", "b", "c"], "the lamps are the props of the lamp type, in order")
	f += _ok(r.has("b") and not r.has("hammock") and r.position_of("c") == Vector2(0, 300), "each where its post stands")
	f += _ok(LampRound.from_props([{ "id": "a", "type": "x", "position": [0, 0] }], "").size() == 0, "no type, no lamps")
	f += _ok(r.warm_ids(0).is_empty(), "every lamp starts dim")
	# THE WORLD KIT: several types (as Server.Lamps.lamp_types/1)
	f += _ok(LampRound.types_of({ "type": "a", "types": ["b", "a", "", 3] }) == ["a", "b"], "type and types together, once each")
	f += _ok(LampRound.types_of({}) == [], "neither: no lamp types")
	var props := [{ "id": "p", "type": "brazier", "position": [0, 0] }, { "id": "q", "type": "bench", "position": [9, 0] },
		{ "id": "s", "type": "glowstone", "position": [20, 0] }]
	var two := LampRound.from_types(props, ["brazier", "glowstone"])
	f += _ok(two.ids() == ["p", "s"], "lamps of either type, in order")
	return f


static func _test_light_and_dim() -> int:
	var f := 0
	var r := _round()
	f += _ok(r.light("a", 600_000, 1_000), "a lamp is lit")
	f += _ok(r.is_warm("a", 1_000) and r.is_warm("a", 600_999), "it stays warm for the time it was given")
	f += _ok(r.left_ms("a", 301_000) == 300_000, "and knows how long is left")
	f += _ok(not r.light("hammock", 600_000, 0) and not r.light("zzz", 600_000, 0), "only a lamp can be lit")
	f += _ok(not r.light("b", 0, 0) and not r.is_warm("b", 0), "a lamp given no time stays dim")
	f += _ok(r.expire(600_000).is_empty(), "nothing dims early")
	f += _ok(r.expire(601_000) == ["a"] and not r.is_warm("a", 601_000), "then it dims, once")
	f += _ok(r.expire(700_000).is_empty() and r.left_ms("a", 700_000) == 0, "and stays dim")
	r.light("a", 1_000, 0)
	r.light("a", 5_000, 500)
	f += _ok(r.left_ms("a", 500) == 5_000, "lit again, it's topped back up")
	return f


static func _test_restore() -> int:
	var f := 0
	var r := _round()
	r.light("c", 10_000, 0)
	r.restore([{ "id": "a", "left_ms": 2_000 }, { "id": "b", "left_ms": 9_000 }, { "id": "ghost", "left_ms": 9_000 }, "junk"], 100)
	f += _ok(r.warm_ids(100) == ["a", "b"], "a join's picture is exactly what's warm (c forgotten, unknown ids dropped)")
	f += _ok(r.is_warm("a", 2_099) and not r.is_warm("a", 2_100), "each until its own time")
	return f


static func _test_nearest_dim() -> int:
	var f := 0
	var r := _round()
	f += _ok(r.nearest_dim(Vector2(10, 0), 50.0, 0) == "a", "the nearest dim lamp in reach")
	f += _ok(r.nearest_dim(Vector2(10, 150), 50.0, 0) == "", "none in reach")
	r.light("a", 1_000, 0)
	f += _ok(r.nearest_dim(Vector2(10, 0), 200.0, 0) == "b", "a warm one is passed over")
	f += _ok(r.nearest_dim(Vector2(10, 0), 200.0, 0, { "b": true }) == "", "so is one left out")
	f += _ok(r.nearest_dim(Vector2(10, 0), 200.0, 2_000) == "a", "and once it dims it's offered again")
	return f
