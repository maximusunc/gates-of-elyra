class_name TestRuKeeping
## Tests for KEEPING THE SANCTUARY's rules (RuKeeping, docs/worlds/the-ruin.md). The LIT vectors are shared with the
## server (server/test/ruin_living_test.exs, Server.Worlds.Ruin.carving_lit?/2): keep them equal.

## [lit_by, sconces, wards, grove, rite, lit?]: shared with the server.
const LIT := [
	[["torch"], [], [], -1, false, true],
	[["sconce:ru_sc_rock"], [], [], -1, false, false],
	[["sconce:ru_sc_rock"], ["ru_sc_rock"], [], -1, false, true],
	[["ward:cistern_light"], [], ["cistern_light"], -1, false, true],
	[["grove:0"], [], [], 2, false, false],
	[["grove:0"], [], [], 0, false, true],
	[["sconce:ru_sc_gal_ne", "rite"], [], [], -1, true, true],
	[["sconce:ru_sc_gal_ne", "rite"], ["ru_sc_gal_ne"], [], -1, false, true],
	[[], [], [], -1, false, false],
]


static func run_all() -> int:
	var fails := 0
	print("TestRuKeeping")
	fails += _test_sconce()
	fails += _test_fire()
	fails += _test_lit()
	fails += _test_ease_and_lilies()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_sconce() -> int:
	var f := 0
	f += _ok(RuKeeping.sconce_stage(0, 600000) == RuKeeping.Stage.COLD, "nothing left: cold")
	f += _ok(RuKeeping.sconce_stage(600000, 600000) == RuKeeping.Stage.LOW, "its last ten minutes: low")
	f += _ok(RuKeeping.sconce_stage(600001, 600000) == RuKeeping.Stage.LIT, "else lit")
	return f


static func _test_fire() -> int:
	var f := 0
	var fires := [
		{ "id": "a", "pos": Vector2(100, 0), "burning": true },
		{ "id": "b", "pos": Vector2(50, 0), "burning": false },
		{ "id": "c", "pos": Vector2(300, 0), "burning": true },
	]
	f += _ok(String(RuKeeping.nearest_fire(Vector2.ZERO, fires, 640.0).get("id", "")) == "a", "the nearest burning one")
	f += _ok(RuKeeping.nearest_fire(Vector2.ZERO, fires, 80.0).is_empty(), "none in reach: none")
	f += _ok(String(RuKeeping.nearest_fire(Vector2.ZERO, fires, 640.0, "a").get("id", "")) == "c", "never itself")
	return f


static func _test_lit() -> int:
	var f := 0
	for v in LIT:
		var st := { "sconces": _as_set(v[1]), "wards": _as_set(v[2]), "grove": int(v[3]), "rite": bool(v[4]) }
		f += _ok(RuKeeping.carving_lit(v[0], st) == bool(v[5]), "%s lit: %s (shared vector)" % [str(v[0]), v[5]])
	return f


static func _test_ease_and_lilies() -> int:
	var f := 0
	f += _ok(is_equal_approx(RuKeeping.region_ease(2, 0.035, 0.14), 0.07), "two sconces ease it a little")
	f += _ok(is_equal_approx(RuKeeping.region_ease(9, 0.035, 0.14), 0.14), "never past the cap")
	f += _ok(RuKeeping.region_ease(-1, 0.035, 0.14) == 0.0, "none: no ease")
	var lilies := [{ "name": "Ash Wren" }, { "name": "Moss Fox" }, { "name": "Ash Wren" }, { "name": "Sky Owl" }, { "name": "Elm" }]
	f += _ok(RuKeeping.lilies_line(lilies, "%d: %s", "one: %s") == "5: Ash Wren, Moss Fox, Sky Owl", "how many, and the last few names")
	f += _ok(RuKeeping.lilies_line([{ "name": "Elm" }], "%d: %s", "one: %s") == "one: Elm", "one lily")
	f += _ok(RuKeeping.lilies_line([], "%d: %s", "one: %s") == "", "none: nothing to say")
	return f


static func _as_set(a: Array) -> Dictionary:
	var d := {}
	for x in a:
		d[x] = true
	return d
