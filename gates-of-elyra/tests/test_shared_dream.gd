class_name TestSharedDream
## Tests for SharedDream (Dozewood's Shared Dreams, issue #188): who is asleep in the same nap spot as you, when the
## dream becomes shared, how long it lingers, and who you've shared one with this visit.


static func run_all() -> int:
	var fails := 0
	print("TestSharedDream")
	fails += _test_partners()
	fails += _test_cycle()
	fails += _test_wake()
	fails += _test_together_at()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_partners() -> int:
	var f := 0
	var peers := [{ "id": "b", "spot": 2 }, { "id": "a", "spot": 2 }, { "id": "c", "spot": 1 }, { "id": "d", "spot": -1 }]
	f += _ok(SharedDream.partners(2, peers) == ["a", "b"], "the peers asleep in your spot, sorted")
	f += _ok(SharedDream.partners(1, peers) == ["c"], "another spot, another partner")
	f += _ok(SharedDream.partners(0, peers).is_empty(), "nobody asleep in yours: nobody")
	f += _ok(SharedDream.partners(-1, peers).is_empty(), "your companion awake: nobody")
	f += _ok(SharedDream.partners(2, [{ "id": "a", "spot": 2, "near": false }]).is_empty(),
		"a flag but the body lying somewhere else: not shared")
	f += _ok(SharedDream.partners(2, [{ "id": "a", "spot": 2 }, { "id": "a", "spot": 2 }, "junk", { "spot": 2 }]) == ["a"],
		"duplicates, junk and nameless entries are ignored")
	return f


static func _test_cycle() -> int:
	var f := 0
	var s := SharedDream.new({ "hold": 2.0, "linger": 6.0 })
	var together := [{ "id": "friend", "spot": 0 }]
	var r := s.update(1.0, 0, together)
	f += _ok(not r["shared"] and r["events"].is_empty(), "asleep together for a moment: not shared yet")
	r = s.update(0.5, 0, [{ "id": "friend", "spot": -1 }])
	r = s.update(1.5, 0, together)
	f += _ok(not r["shared"], "a flicker awake starts the wait again")
	r = s.update(0.6, 0, together)
	f += _ok(r["shared"] and "begin" in r["events"] and r["with"] == ["friend"] and s.had, "held together: shared, with them")
	r = s.update(0.5, 0, together + [{ "id": "third", "spot": 0 }])
	f += _ok("join" in r["events"] and r["with"] == ["friend", "third"], "a third companion joins the dream")
	f += _ok(s.partners_had == ["friend", "third"], "everyone you've shared with, in order")
	r = s.update(3.0, 0, [])
	f += _ok(r["shared"] and r["with"] == ["friend", "third"], "they wake: it lingers a while")
	r = s.update(3.5, 0, [])
	f += _ok(not r["shared"] and "end" in r["events"] and r["with"].is_empty(), "then it ends")
	f += _ok(s.had, "but it has been had, this visit")
	s.reset()
	f += _ok(not s.had and s.partners_had.is_empty(), "reset forgets the visit")
	# different spots never share
	var t := SharedDream.new()
	for k in 10:
		r = t.update(1.0, 1, [{ "id": "friend", "spot": 2 }])
	f += _ok(not r["shared"] and not t.had, "asleep in different hollows: never shared")
	return f


static func _test_wake() -> int:
	var f := 0
	var s := SharedDream.new({ "hold": 1.0 })
	var r := s.update(1.2, 3, [{ "id": "friend", "spot": 3 }])
	f += _ok(r["shared"], "shared")
	r = s.update(0.1, -1, [{ "id": "friend", "spot": 3 }])
	f += _ok(not r["shared"] and "end" in r["events"], "your companion wakes: it ends at once")
	r = s.update(0.5, 3, [{ "id": "friend", "spot": 3 }])
	f += _ok(not r["shared"], "asleep again: the wait starts over")
	return f


static func _test_together_at() -> int:
	var f := 0
	var at := Vector2(100, 100)
	f += _ok(SharedDream.together_at(at, Vector2(110, 100), Vector2(80, 120), 60.0, 90.0), "both by it")
	f += _ok(not SharedDream.together_at(at, Vector2(110, 100), Vector2(300, 100), 60.0, 90.0), "your companion far off")
	f += _ok(not SharedDream.together_at(at, Vector2(200, 100), Vector2(100, 100), 60.0, 90.0), "you far off")
	return f
