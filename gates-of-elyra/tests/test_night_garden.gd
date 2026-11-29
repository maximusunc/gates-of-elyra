class_name TestNightGarden
## Tests for NightGarden, the pure half of Dozewood's Night Garden: what grows in each spot of the bed, as the server
## said, and how far along each planting is, worked out from when it was planted and the shared clock (the same
## fractions as Server.Garden, so every screen and the server agree).

const H := 3600000            # an hour, in ms
const DAY := 86400000


static func run_all() -> int:
	var fails := 0
	print("TestNightGarden")
	fails += _test_layout()
	fails += _test_stages()
	fails += _test_restore_and_add()
	fails += _test_today()
	fails += _test_nearest()
	fails += _test_gone_and_new()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _bed() -> NightGarden:
	var g := NightGarden.from_spec({ "spots": [[0, 0], [16, 0], "x", [32, 0], [0, 100]] })
	g.set_timing(H, 20 * H, H)
	return g


static func _test_layout() -> int:
	var f := 0
	var g := _bed()
	f += _ok(g.size() == 4, "a bed's spots come from its spec (a bad one is skipped)")
	f += _ok(g.position_of(2) == Vector2(32, 0) and g.position_of(9) == Vector2.ZERO, "where each spot is")
	f += _ok(NightGarden.from_spec({}).size() == 0, "no spots, no garden")
	return f


static func _test_stages() -> int:
	var f := 0
	var g := _bed()
	var t0 := 1000 * DAY
	f += _ok(g.stage(0, t0) == NightGarden.EMPTY, "an unplanted spot is empty")
	g.add({ "spot": 0, "kind": "moonbell", "at": t0, "by": "a", "name": "Mossy Wren" })
	f += _ok(g.stage(0, t0) == NightGarden.SPROUT, "a sprout at once")
	f += _ok(g.stage(0, t0 - 4000) == NightGarden.SPROUT, "a planting from a little in the future is a sprout")
	f += _ok(g.stage(0, t0 + 14 * 60000) == NightGarden.SPROUT, "still a sprout at 14 minutes")
	f += _ok(g.stage(0, t0 + 16 * 60000) == NightGarden.LEAFY, "leafy at 16 minutes")
	f += _ok(g.stage(0, t0 + 40 * 60000) == NightGarden.BUD, "a bud at 40 minutes")
	f += _ok(g.stage(0, t0 + H - 1) == NightGarden.BUD, "a bud until the hour")
	f += _ok(g.stage(0, t0 + H) == NightGarden.OPEN, "it opens after an hour")
	f += _ok(g.stage(0, t0 + 21 * H - 1) == NightGarden.OPEN, "and stays open its while")
	f += _ok(g.stage(0, t0 + 21 * H) == NightGarden.WILTED, "then it wilts")
	f += _ok(g.stage(0, t0 + 22 * H) == NightGarden.EMPTY and g.is_free(0, t0 + 22 * H), "then the spot is free")
	f += _ok(g.until_open(0, t0 + 20 * 60000) == 40 * 60000, "how long until it opens")
	f += _ok(g.until_open(0, t0 + 2 * H) == 0 and g.until_open(3, t0) == 0, "(none once open, or with nothing planted)")
	f += _ok(g.opens_at(0) == t0 + H, "when it opens")
	return f


static func _test_restore_and_add() -> int:
	var f := 0
	var g := _bed()
	f += _ok(not g.add({ "spot": 7, "kind": "x", "at": 1 }), "a spot the bed doesn't have is ignored")
	f += _ok(not g.add("nonsense") and not g.add({ "spot": -1 }), "and nonsense is ignored")
	g.add({ "spot": 1, "kind": "starcup", "at": 5.0, "by": "b", "name": "Quiet Fern" })
	f += _ok(String(g.plot(1)["name"]) == "Quiet Fern" and int(g.plot(1)["at"]) == 5, "a planting carries its tag")
	g.restore([{ "spot": 2, "kind": "hushrose", "at": 7, "by": "c", "name": "Dusky Owl" }])
	f += _ok(g.plot(1).is_empty() and String(g.plot(2)["kind"]) == "hushrose", "the join's bed is exactly what grows")
	return f


static func _test_today() -> int:
	var f := 0
	var g := _bed()
	var now := 20000 * DAY + 5000
	g.add({ "spot": 0, "kind": "moonbell", "at": 20000 * DAY + 100, "by": "me", "name": "A" })
	g.add({ "spot": 1, "kind": "moonbell", "at": 20000 * DAY - 100, "by": "you", "name": "B" })
	f += _ok(g.planted_today("me", now), "you've planted today")
	f += _ok(not g.planted_today("you", now), "yesterday's doesn't count")
	f += _ok(not g.planted_today("", now) and not g.planted_today("them", now), "nor does nobody's")
	return f


static func _test_nearest() -> int:
	var f := 0
	var g := _bed()
	var now := 50 * DAY
	f += _ok(g.nearest(Vector2(14, 6), 30.0) == 1, "the nearest spot")
	f += _ok(g.nearest(Vector2(0, 60), 30.0) == -1, "none in reach")
	g.add({ "spot": 1, "kind": "moonbell", "at": now, "by": "a", "name": "A" })
	f += _ok(g.nearest_free(Vector2(14, 6), 30.0, now) in [0, 2], "the nearest FREE spot skips a planted one")
	f += _ok(g.nearest_free(Vector2(16, 0), 8.0, now) == -1, "unless none is in reach")
	return f


static func _test_gone_and_new() -> int:
	var f := 0
	var g := _bed()
	var now := 100 * DAY
	g.add({ "spot": 0, "kind": "moonbell", "at": now - H - 60000, "by": "a", "name": "A" })    # opened a minute ago
	g.add({ "spot": 1, "kind": "starcup", "at": now - 10 * H, "by": "b", "name": "B" })         # open for hours
	g.add({ "spot": 2, "kind": "starcup", "at": now - 23 * H, "by": "c", "name": "C" })         # gone
	f += _ok(g.newly_open(now, 1800000) == [0], "a flower that opened lately is new")
	f += _ok(g.forget_gone(now) == [2] and g.plot(2).is_empty(), "a wilted-away planting is forgotten")
	f += _ok(g.forget_gone(now).is_empty(), "(once)")
	return f
