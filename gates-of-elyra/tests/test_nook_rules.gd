class_name TestNookRules
## Tests for NookRules, the pure half of Dozewood's nooks: reading the spec, checking an arrangement against the
## authored list (the server's own rule), keeping who has which (one each), the seats a nook's furniture makes, and the
## cottage's room, crown, plan and claiming reach. Also checks the real Dozewood spec: its fourteen cottages, their
## slots and seats, and that their walls let you in by the door only.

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
		"cushion": { "at": [-14, 8], "face": [0, 1], "offer": false },
	},
	"cottage": { "inside": [56, 33], "front": 40, "behind": [88, 150] },
	"layout": { "plan": [40, -30] },
}


static func run_all() -> int:
	var fails := 0
	print("TestNookRules")
	fails += _test_reads_the_spec()
	fails += _test_arrange()
	fails += _test_claims()
	fails += _test_seats()
	fails += _test_cottage()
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
	f += _ok(NookRules.seats_on({ "rest": "none", "cushion": "moss" }) == { "hammock": false, "bench": false, "cushion": true }, "an armchair (the seat slot, keyed cushion)")
	f += _ok(NookRules.seats_on({ "rest": "hammock", "cushion": "bench" }) == { "hammock": true, "bench": true, "cushion": false }, "a log bench in its place, and the hammock outside")
	var specs := n.seat_specs(1)
	f += _ok(specs.size() == 3, "three seats a nook can make")
	var h: Dictionary = specs[0]
	f += _ok(h["id"] == "nook_1_hammock" and h["at"] == [402.0, 193.0] and h["off"] == [402.0, 208.0] and h["pose"] == "lie", "in world space, with its pose")
	f += _ok(not bool(h["on"]), "off until furnished")
	var s := SeatLogic.from_spec([])
	var i := s.add(h)
	f += _ok(i == 0 and s.seat(0)["pose"] == "lie" and s.seat(0)["pose_lift"] == -3.0, "SeatLogic takes it as it is")
	var c: Dictionary = specs[2]
	f += _ok(c["at"] == [386.0, 208.0] and c["offer"] == false and not c.has("spot"), "a seat sat on through its own bubble keeps offer: false")
	var k := s.add(c)
	s.set_enabled(k, true)
	f += _ok(s.nearest_free(Vector2(386, 214), 30) == -1 and s.seat_at(Vector2(386, 208)) == k, "the use button leaves it be; sitting on it still counts")
	return f


static func _test_cottage() -> int:
	var f := 0
	var n := NookRules.from_spec(CFG)
	var c := n.position_of(1)
	f += _ok(n.can_claim_from(1, c + Vector2(0, 50)) and n.can_claim_from(1, c + Vector2(20, 54)), "made yours from by its door")
	f += _ok(not n.can_claim_from(1, c + Vector2(0, 70)) and not n.can_claim_from(0, c + Vector2(0, 50)) and not n.can_claim_from(7, c), "not from further off, or from another's")
	f += _ok(n.plan == Vector2(40, -30), "the plan's place on the back wall")
	f += _ok(n.inside(1, c) and n.inside(1, c + Vector2(40, -10)) and n.inside(1, c + Vector2(0, 23)), "in the room")
	f += _ok(n.inside(1, c + Vector2(0, 38)) and not n.inside(1, c + Vector2(30, 38)), "in the doorway counts, beside it doesn't")
	f += _ok(not n.inside(1, c + Vector2(0, 50)) and not n.inside(1, c + Vector2(70, 0)), "on the doorstep or round the side: outside")
	f += _ok(n.behind(1, c + Vector2(20, -60)) and n.behind(1, c + Vector2(-80, -140)), "behind the trunk, under the crown")
	f += _ok(not n.behind(1, c + Vector2(0, -10)) and not n.behind(1, c + Vector2(0, 30)) and not n.behind(1, c + Vector2(95, -40)), "not in the room, in front, or clear of the crown")
	var bare := NookRules.from_spec({ "nooks": [{ "at": [0, 0] }] })
	f += _ok(bare.plan == Vector2(46, -29) and bare.inside(0, Vector2.ZERO) and bare.can_claim_from(0, Vector2(0, 50)), "a spec without a cottage block has the defaults")
	return f


static func _test_dozewood() -> int:
	var f := 0
	var data := WorldData.load_json("res://tests/world_fixtures/dozewood.json")
	var core: Dictionary = data.get("core", data)
	var cfg: Dictionary = (core.get("hangout", {}) as Dictionary).get("nooks", {})
	var n := NookRules.from_spec(cfg)
	f += _ok(n.size() == 14, "Dozewood has fourteen cottages (%d)" % n.size())
	f += _ok(n.slots().size() == 5, "five slots (%d)" % n.slots().size())
	var ok := true
	for sl in n.slots():
		ok = ok and (sl["choices"] as Array).size() >= 2 and (sl["choices"] as Array).size() <= 5
	f += _ok(ok, "each slot offers two to five choices")
	var d := n.default_arrangement()
	f += _ok(d["cushion"] == "moss" and d["rest"] == "hammock", "a claimed cottage starts with a moss armchair inside and a hammock outside")
	f += _ok(n.arrange({}, { "cushion": "lilac", "rest": "bench" }) == { "cushion": "lilac", "lamp": "none", "rest": "hammock", "shelf": "none", "pot": "none" }, "a nook's stored bench outside (no longer a choice there) becomes the hammock")
	# the walls: from the doorstep you walk in through the door; straight at the wall, you stop at it
	var solids := Solids.build(core, [], core.get("collision", {}))
	var bounds := WorldData.bounds_rect(core)
	var walk := func(from: Vector2, to: Vector2) -> Vector2:
		var p := from
		for k in 120:
			p = Solids.resolve(p + (to - p).limit_length(1.5), 6.0, solids, bounds, 2.0)
		return p
	var all_in := true
	var walls_hold := true
	var spots_clear := true
	var lay0: Dictionary = cfg.get("layout", {})
	for i in n.size():
		var c := n.position_of(i)
		var p: Vector2 = walk.call(c + Vector2(0, 50), c + Vector2(0, 23))
		all_in = all_in and p.distance_to(c + Vector2(0, 23)) < 2.0
		var q: Vector2 = walk.call(c + Vector2(0, -70), c)
		var r: Vector2 = walk.call(c + Vector2(80, 0), c)
		walls_hold = walls_hold and not n.inside(i, q) and not n.inside(i, r)
		# where you stand to sit (each seat's step-off point) and to claim (in front of the door) are clear, and the door's
		# bubble is near enough the room's middle that a claim from where it shows is in the server's reach
		for sp in n.seat_specs(i):
			var at := Vector2(float(sp["off"][0]), float(sp["off"][1]))
			spots_clear = spots_clear and Solids.resolve(at, 6.0, solids, bounds, 2.0).distance_to(at) < 0.5 and sp.get("offer") == false
		spots_clear = spots_clear and Solids.resolve(c + Vector2(0, 50), 6.0, solids, bounds, 2.0).distance_to(c + Vector2(0, 50)) < 0.5 \
			and n.can_claim_from(i, c + Vector2(0, 50)) and lay0.has("plan")
	# the fire pit in front (second pass): a small solid prop, south-east of the door, clear of the doorstep, the way up to
	# it and the hammock's spot; walking up from the south you come round it, and the companion's routing still finds a
	# way in through the door
	var pits := {}
	for pr in core.get("props", []):
		if String(pr.get("type", "")) == "dz_nook_pit":
			pits[String(pr["id"])] = WorldData.to_vec2(pr["position"])
	var lay: Array = (cfg.get("layout", {}) as Dictionary).get("pit", [0, 0])
	var pit_off := Vector2(float(lay[0]), float(lay[1]))
	var pits_ok := pits.size() == n.size()
	var pit_blocks := true
	var routed := true
	var grid := NavGrid.build(solids, bounds, 6.0, 2.0, 24.0)
	for i in n.size():
		var c := n.position_of(i)
		var pit: Vector2 = pits.get("nook_pit_%d" % (i + 1), Vector2.INF)
		pits_ok = pits_ok and pit.distance_to(c + pit_off) < 0.5 and pit.distance_to(c + Vector2(0, 50)) > 30.0 \
			and pit.distance_to(c + Vector2(87, 40)) > 30.0 and absf(pit.x - c.x) > 30.0
		pit_blocks = pit_blocks and Solids.resolve(pit, 6.0, solids, bounds, 2.0).distance_to(pit) > 10.0
		var path := grid.find_path(c + Vector2(0, 160), c, 6000)
		routed = routed and not path.is_empty() and (path[path.size() - 1] as Vector2).distance_to(c) < 13.0
	f += _ok(pits_ok, "each cottage has its fire pit, south-east of the door, clear of the doorstep and the hammock (%d)" % pits.size())
	f += _ok(pit_blocks, "a pit is solid, like a small prop")
	f += _ok(routed, "the companion's routing still finds the way in through the door, round the pit")
	f += _ok(all_in, "every cottage: in through the door from the doorstep to the doormat")
	f += _ok(walls_hold, "and its walls keep you out everywhere else")
	f += _ok(spots_clear, "where you stand to claim and to sit can be stood on; the seats are the bubbles'; each has a plan")
	var seats := SeatLogic.from_spec(core.get("seats", []))
	var clash := []
	for i in n.size():
		for sp in n.seat_specs(i):
			var at := Vector2(float(sp["at"][0]), float(sp["at"][1]))
			if seats.seat_at(at, 40.0) >= 0:
				clash.append(sp["id"])
	f += _ok(clash.is_empty(), "no nook seat is near one of the wood's own %s" % [clash])
	return f
