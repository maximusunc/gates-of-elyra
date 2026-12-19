class_name TestTablePerch
## Tests for TablePerch (where your companion sits when you sit at a table, by its shape) and SeatLogic.at_table.

const T := { "at": [0, 0], "lift": 22, "seat_lift": 10 }


static func _seats() -> SeatLogic:
	return SeatLogic.from_spec([
		{ "id": "n", "at": [0, -26], "face": [0, 1], "table": T },
		{ "id": "s", "at": [0, 22], "face": [0, -1], "table": T },
		{ "id": "e", "at": [32, 0], "face": [-1, 0], "table": T },
		{ "id": "w", "at": [-32, 0], "face": [1, 0], "table": T },
		{ "id": "bench", "at": [300, 0], "face": [0, 1] },
	])


static func run_all() -> int:
	var fails := 0
	print("TestTablePerch")
	fails += _test_at_table()
	fails += _test_shapes()
	fails += _test_taken()
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1


static func _test_at_table() -> int:
	var f := 0
	var s := _seats()
	var near := s.at_table(1)
	f += _ok(near.size() == 3 and not near.has(1), "the other three chairs at the table")
	f += _ok(int(near[0]) in [2, 3], "nearest first (a side chair before the far one)")
	f += _ok(s.at_table(4).is_empty(), "a bench is at no table")
	f += _ok((s.seat(0)["table"] as Dictionary)["at"] == Vector2.ZERO, "a seat knows its table")
	return f


static func _test_shapes() -> int:
	var f := 0
	var s := _seats()
	var cat := TablePerch.choose("cat", 1, s, [])
	f += _ok(String(cat.get("kind", "")) == "chair" and is_equal_approx(float(cat["lift"]), 10.0), "a cat takes a free chair")
	var bird := TablePerch.choose("bird", 1, s, [])
	f += _ok(String(bird.get("kind", "")) == "table" and float(bird["lift"]) > 15.0, "a bird sits up on the table")
	f += _ok((bird["spot"] as Vector2).y > 0.0, "drawn just in front of the table's foot")
	var rabbit := TablePerch.choose("rabbit", 1, s, [])
	f += _ok(String(rabbit.get("kind", "")) == "chair", "a rabbit takes the seat beside you")
	f += _ok(absf((rabbit["spot"] as Vector2).x) > 20.0, "beside you, not across the table")
	for sp in ["wolf", "fox"]:
		var u := TablePerch.choose(sp, 1, s, [])
		f += _ok(String(u.get("kind", "")) == "under" and is_equal_approx(float(u["lift"]), 0.0) and (u["spot"] as Vector2).y < 0.0,
			"a %s curls up under the table (drawn behind its foot)" % sp)
	f += _ok(TablePerch.choose("glimmerhop", 1, s, []).is_empty(), "another shape lies beside you as always")
	f += _ok(TablePerch.choose("cat", 4, s, []).is_empty(), "at no table, nothing changes")
	f += _ok(TablePerch.choose("cat", -1, s, []).is_empty(), "not sitting, nothing")
	return f


static func _test_taken() -> int:
	var f := 0
	var s := _seats()
	var all_taken := [Vector2(0, -26), Vector2(32, 0), Vector2(-32, 0)]
	f += _ok(String(TablePerch.choose("cat", 1, s, all_taken).get("kind", "")) == "table", "every chair taken: a cat goes up on the table")
	f += _ok(TablePerch.choose("rabbit", 1, s, all_taken).is_empty(), "...and a rabbit sits at your feet")
	var one := TablePerch.choose("rabbit", 1, s, [Vector2(32, 0)])
	f += _ok(String(one.get("kind", "")) == "chair" and (one["spot"] as Vector2).x < 0.0, "a friend in one chair: the other one")
	return f
