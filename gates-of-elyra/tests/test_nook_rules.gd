class_name TestNookRules
## Tests for NookRules, the pure half of Dozewood's nooks: reading the spec, checking an arrangement against the
## authored list (the server's own rule), keeping who has which (one each), and the seats a nook's furniture makes.
## Also checks the real Dozewood spec: its fourteen nooks, their slots and seats.

const CFG := {
	"reach": 30,
	"nooks": [{ "at": [100, 200] }, { "at": [400, 200] }, "junk", { "at": [700, 200] }],
	"slots": [
		{ "key": "cushion", "name": "Cushion", "default": "moss", "choices": [{ "key": "lilac" }, { "key": "moss" }, { "key": "none" }] },
		{ "key": "rest", "choices": [{ "key": "hammock" }, { "key": "bench" }, { "key": "none" }], "default": "none" },
		{ "key": "pot", "choices": ["none", "fern"], "default": "nope" },
		{ "key": "empty", "choices": [] },
	],
	"seats": {
		"hammock": { "at": [2, -7], "face": [-1, 0], "off": [2, 8], "pose": "lie", "pose_lift": -3 },
		"bench": { "at": [2, -12], "face": [0, 1], "off": [2, 2], "pose_lift": 2 },
		"cushion": { "at": [-14, 8], "face": [0, 1] },
	},
}


static func run_all() -> int:
	var fails := 0
	print("TestNookRules")
	fails += _test_reads_the_spec()
	fails += _test_arrange()
	fails += _test_claims()
	fails += _test_seats()
	fails += _test_dozewood()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_reads_the_spec() -> int:
	var f := 0
	var n := NookRules.from_spec(CFG)
	f += _ok(n.size() == 3, "malformed nooks are skipped")
	f += _ok(n.position_of(1) == Vector2(400, 200), "a nook's centre")
	f += _ok(n.slots().size() == 3, "a slot with no choices is skipped")
	f += _ok(n.slots()[2]["default"] == "none", "a default that isn't a choice falls back to the first")
	f += _ok(n.default_arrangement() == { "cushion": "moss", "rest": "none", "pot": "none" }, "the defaults")
	f += _ok(n.nook_at(Vector2(110, 210), 30) == 0 and n.nook_at(Vector2(250, 200), 30) == -1, "standing in a nook")
	f += _ok(NookRules.from_spec({}).size() == 0, "a world without nooks has none")
	return f


static func _test_arrange() -> int:
	var f := 0
	var n := NookRules.from_spec(CFG)
	var cur := { "cushion": "lilac", "rest": "bench", "pot": "none" }
	f += _ok(n.arrange({ "rest": "hammock" }, cur) == { "cushion": "lilac", "rest": "hammock", "pot": "none" }, "a slot left out keeps its choice")
	f += _ok(n.arrange({ "pot": "fern" }) == { "cushion": "moss", "rest": "none", "pot": "fern" }, "on top of the defaults")
	f += _ok(n.arrange({ "rest": "throne" }, cur).is_empty(), "a choice not on the list is refused")
	f += _ok(n.arrange({ "sofa": "none" }, cur).is_empty(), "a slot not on the list is refused")
	f += _ok(n.arrange({ "rest": 3 }, cur).is_empty(), "a choice must be a key")
	f += _ok(n.arrange({}, { "cushion": "gold", "old": "x" }) == { "cushion": "moss", "rest": "none", "pot": "none" }, "a stale stored choice goes back to its default")
	return f


static func _test_claims() -> int:
	var f := 0
	var n := NookRules.from_spec(CFG)
	n.restore([{ "nook": 0, "by": "a", "name": "Mossy Wren", "arrangement": { "rest": "bench" } }, { "nook": 9, "by": "x" }])
	f += _ok(not n.is_free(0) and n.is_free(1) and n.is_free(2), "the join's list: one claimed (an unknown nook ignored)")
	f += _ok(n.claim(0)["name"] == "Mossy Wren" and n.claim(0)["arrangement"] == { "cushion": "moss", "rest": "bench", "pot": "none" }, "its claim, filled out")
	f += _ok(n.owned_by("a") == 0 and n.owned_by("b") == -1 and n.owned_by("") == -1, "whose is whose")
	var t := n.apply([{ "nook": 2, "by": "a", "name": "Mossy Wren" }], [0])
	f += _ok(t == [0, 2] and n.is_free(0) and n.owned_by("a") == 2, "claiming another lets the old one go")
	t = n.apply([{ "nook": 1, "by": "a", "name": "Mossy Wren" }], [])
	f += _ok(t == [1, 2] and n.is_free(2) and n.owned_by("a") == 1, "one each, even without `freed`")
	n.apply([{ "nook": 1, "by": "a", "name": "Mossy Wren", "arrangement": { "pot": "fern" }, "shelf": { "label": "a hedge seed" } }], [])
	f += _ok(n.claim(1)["arrangement"]["pot"] == "fern" and n.claim(1)["shelf"]["label"] == "a hedge seed", "a rearrangement")
	t = n.apply([], [1])
	f += _ok(t == [1] and n.is_free(1) and n.owned_by("a") == -1, "a nook let go (or its owner gone a while) is free again")
	f += _ok(n.apply([], [1]).is_empty(), "freeing a free nook touches nothing")
	n.apply([{ "nook": 1, "by": "a", "name": "Mossy Wren", "arrangement": { "pot": "fern" }, "claimed": true }], [])
	f += _ok(n.owned_by("a") == 1 and n.claim(1)["arrangement"]["pot"] == "fern", "claimed again, laid out as it was")
	n.restore([])
	f += _ok(n.is_free(1), "a fresh list replaces the old")
	return f


static func _test_seats() -> int:
	var f := 0
	var n := NookRules.from_spec(CFG)
	f += _ok(NookRules.seats_on({ "rest": "hammock", "cushion": "none" }) == { "hammock": true, "bench": false, "cushion": false }, "a hammock makes a lying seat")
	f += _ok(NookRules.seats_on({ "rest": "bench", "cushion": "moss" }) == { "hammock": false, "bench": true, "cushion": true }, "a bench and a cushion")
	var specs := n.seat_specs(1)
	f += _ok(specs.size() == 3, "three seats a nook can make")
	var h: Dictionary = specs[0]
	f += _ok(h["id"] == "nook_1_hammock" and h["at"] == [402.0, 193.0] and h["off"] == [402.0, 208.0] and h["pose"] == "lie", "in world space, with its pose")
	f += _ok(not bool(h["on"]), "off until furnished")
	var s := SeatLogic.from_spec([])
	var i := s.add(h)
	f += _ok(i == 0 and s.seat(0)["pose"] == "lie" and s.seat(0)["pose_lift"] == -3.0, "SeatLogic takes it as it is")
	return f


static func _test_dozewood() -> int:
	var f := 0
	var data := WorldData.load_json("res://tests/world_fixtures/dozewood.json")
	var core: Dictionary = data.get("core", data)
	var cfg: Dictionary = (core.get("hangout", {}) as Dictionary).get("nooks", {})
	var n := NookRules.from_spec(cfg)
	f += _ok(n.size() == 14, "Dozewood has fourteen nooks (%d)" % n.size())
	f += _ok(n.slots().size() == 5, "five slots (%d)" % n.slots().size())
	var ok := true
	for sl in n.slots():
		ok = ok and (sl["choices"] as Array).size() >= 2 and (sl["choices"] as Array).size() <= 4
	f += _ok(ok, "each slot offers two to four choices")
	f += _ok(n.default_arrangement()["cushion"] == "moss", "a claimed nook starts with a moss cushion")
	var seats := SeatLogic.from_spec(core.get("seats", []))
	var clash := []
	for i in n.size():
		for sp in n.seat_specs(i):
			var at := Vector2(float(sp["at"][0]), float(sp["at"][1]))
			if seats.seat_at(at, 40.0) >= 0:
				clash.append(sp["id"])
	f += _ok(clash.is_empty(), "no nook seat is near one of the wood's own %s" % [clash])
	return f
