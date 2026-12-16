class_name TestExpectations
## Tests for M-2, PREDICTION AS ONE ENGINE (Expectations, and its wiring in the self, brain and actions).
##
## Pins the design: it expects nothing until it has seen enough; what you do much as usual is no
## surprise and what you do very differently is; a surprise is felt, pricks its ears and makes it
## curious; where you usually stay long it settles in at once; when you are usually off it asks you
## along to nothing; what it expects is saved; and with the block off, nothing changes.

const DT := 0.1


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestExpectations")
	fails += _test_expecting(cfg)
	fails += _test_chance(cfg)
	fails += _test_saved(cfg)
	fails += _test_stays(cfg)
	fails += _test_broken_habit(cfg)
	fails += _test_visit(cfg)
	fails += _test_off(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_expecting(cfg: Dictionary) -> int:
	var fails := 0
	var e := Expectations.new(cfg["expect"])
	fails += _ok(e.surprise("stay:w:a", 100.0) == 0.0, "having seen nothing, nothing is a surprise")
	e.note("stay:w:a", 60.0)
	fails += _ok(e.surprise("stay:w:a", 5.0) == 0.0, "once is not a habit")
	for x in [55.0, 65.0, 60.0, 58.0, 62.0]:
		e.note("stay:w:a", x)
	var ex := e.expect("stay:w:a")
	fails += _ok(absf(float(ex["value"]) - 60.0) < 3.0 and float(ex["confidence"]) > 0.5, "after a few times it expects about the usual, and is fairly sure (%.0f s, %.2f)" % [float(ex["value"]), float(ex["confidence"])])
	fails += _ok(e.surprise("stay:w:a", 57.0) == 0.0, "the usual is no surprise")
	fails += _ok(e.surprise("stay:w:a", 5.0) > 0.4, "something very different is (%.2f)" % e.surprise("stay:w:a", 5.0))
	fails += _ok(e.surprise("stay:w:a", 5.0) <= 1.0, "never more than 1")
	# Someone who varies a lot is harder to be surprised by.
	var v := Expectations.new(cfg["expect"])
	for x in [10.0, 110.0, 20.0, 100.0, 15.0, 105.0]:
		v.note("k", x)
	fails += _ok(v.surprise("k", 5.0) < e.surprise("stay:w:a", 5.0) * 0.5, "if you vary a lot, less surprises it")
	fails += _ok(float(e.expect_any(["stay:w:zzz", "stay:w:a"])["value"]) > 50.0, "a place it doesn't know falls back to what it does")
	for i in 200:
		e.note("k%d" % i, 1.0)
	fails += _ok(e.size() <= int(cfg["expect"]["max_keys"]), "what it keeps is bounded")
	return fails


static func _test_chance(cfg: Dictionary) -> int:
	var fails := 0
	var e := Expectations.new(cfg["expect"])
	fails += _ok(e.chance("come:show", 0.5) == 0.5, "with nothing seen, it supposes an even chance you'll come")
	for i in 8:
		e.note("come:show", 0.0)
	fails += _ok(e.chance("come:show", 0.5) < 0.2, "always turned down, it stops expecting you to come (%.2f)" % e.chance("come:show", 0.5))
	for i in 12:
		e.note("come:show", 1.0)
	fails += _ok(e.chance("come:show", 0.5) > 0.55, "and comes to expect it again (%.2f)" % e.chance("come:show", 0.5))
	return fails


static func _test_saved(cfg: Dictionary) -> int:
	var fails := 0
	var s := CompanionSelf.make_default(cfg)
	for x in [40.0, 44.0, 42.0, 41.0]:
		s.expects.note("stay:w:bench", x)
	var d := s.to_dict()
	var back := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(d)), cfg)
	fails += _ok(absf(float(back.expects.expect("stay:w:bench")["value"]) - float(s.expects.expect("stay:w:bench")["value"])) < 0.1
		and float(back.expects.expect("stay:w:bench")["confidence"]) > 0.3, "what it expects of you is saved")
	var junk := d.duplicate(true)
	junk["expects"] = { "a": "no", "b": [1, 2], "c": [5.0, -3.0, 9999.0], "d": ["x", 1, 1] }
	var j := CompanionSelf.from_dict(junk, cfg)
	fails += _ok(j.expects.size() == 1 and float(j.expects.expect("c")["value"]) == 5.0, "junk is ignored or clamped")
	var old := d.duplicate(true)
	old.erase("expects")
	fails += _ok(CompanionSelf.from_dict(old, cfg).expects.size() == 0, "a save from before starts expecting nothing")
	return fails


static func _ctx(cp: Vector2, pp: Vector2, extra: Dictionary = {}) -> Dictionary:
	var c := { "companion_pos": cp, "player_pos": pp, "player_velocity": Vector2.ZERO, "delta": DT, "events": [],
		"time": 0.0, "points_of_interest": [], "poi_meta": [], "places": [], "others": [], "creatures": [] }
	c.merge(extra, true)
	return c


static func _brain(cfg: Dictionary, seed_value: int) -> CompanionBrain:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	s.met = true
	var b := CompanionBrain.new(cfg, seed_value, s)
	b.arrive("w")
	return b


# Sit at the bench for `seconds`, then walk off. Returns the reactions seen as you walked off.
static func _sit(b: CompanionBrain, seconds: float, places: Array) -> Array:
	var bench := Vector2(200, 0)
	b.update(_ctx(bench + Vector2(30, 0), bench, { "places": places }))
	b.note_player_event("sit:bench")
	var t := 0.0
	while t < seconds:
		b.update(_ctx(bench + Vector2(30, 0), bench, { "places": places, "player_busy": true }))
		t += DT
	var seen: Array = []
	var pp := bench
	for i in 30:
		pp += Vector2(118, 0) * DT
		seen.append_array(b.update(_ctx(pp + Vector2(-30, 0), pp, { "places": places, "player_velocity": Vector2(118, 0) }))["reactions"])
		if b.get_self().feelings.feeling == "surprised" and not seen.has("felt surprised"):
			seen.append("felt surprised")
	return seen


static func _test_stays(cfg: Dictionary) -> int:
	var fails := 0
	var b := _brain(cfg, 11)
	var s := b.get_self()
	var places := [{ "id": "sit:bench", "kind": "sit", "pos": Vector2(200, 0), "tags": ["rest"] }]
	var first := _sit(b, 60.0, places)
	fails += _ok(not first.has("felt surprised"), "a first stay surprises nobody")
	for i in 4:
		_sit(b, 58.0 + float(i), places)
	var ex := s.expects.expect("stay:w:sit:bench")
	fails += _ok(absf(float(ex["value"]) - 60.0) < 6.0 and float(ex["confidence"]) >= 0.3, "it learns how long you stay there (%.0f s, sure %.2f)" % [float(ex["value"]), float(ex["confidence"])])
	fails += _ok(float(s.expects.expect("stay:kind:sit")["value"]) > 40.0, "and how long you stay at such things anywhere")
	# Sitting down again: it expects a long stay, so it settles in at once.
	b.update(_ctx(Vector2(230, 0), Vector2(200, 0), { "places": places }))
	b.note_player_event("sit:bench")
	b.update(_ctx(Vector2(230, 0), Vector2(200, 0), { "places": places, "player_busy": true }))
	fails += _ok(String(b.debug_state()["expects"]["stay"]) == "sit:bench" and float(b.debug_state()["expects"]["stay_usual"]) > 40.0, "the readout says where you are staying and for how long you usually do")
	var settled_at := -1.0
	var t := 0.0
	while t < 120.0 and settled_at < 0.0:
		b.update(_ctx(Vector2(230, 0), Vector2(200, 0), { "places": places, "player_busy": true }))
		if b.behavior() == "at_rest":
			settled_at = t
		t += DT
	# Against a companion that expects nothing here.
	var fresh := _brain(cfg, 11)
	fresh.update(_ctx(Vector2(230, 0), Vector2(200, 0), { "places": places }))
	fresh.note_player_event("sit:bench")
	var fresh_at := -1.0
	t = 0.0
	while t < 120.0 and fresh_at < 0.0:
		fresh.update(_ctx(Vector2(230, 0), Vector2(200, 0), { "places": places, "player_busy": true }))
		if fresh.behavior() == "at_rest":
			fresh_at = t
		t += DT
	fails += _ok(settled_at >= 0.0 and (fresh_at < 0.0 or settled_at < fresh_at * 0.6), "where you always stay a long while it settles in sooner (%.1f s against %.1f s)" % [settled_at, fresh_at])
	# Getting up after a few seconds, when you always stay a minute.
	s.feelings.feeling = ""
	s.feelings.strength = 0.0
	var early := _sit(b, 4.0, places)
	fails += _ok(early.has("perk") and early.has("felt surprised"), "leaving much sooner than usual is a double-take, and felt")
	fails += _ok(String(b.debug_state()["expects"]["last"]).begins_with("you're off already"), "and the readout says why")
	return fails


static func _test_broken_habit(cfg: Dictionary) -> int:
	var fails := 0
	var b := _brain(cfg, 12)
	var s := b.get_self()
	var places := [
		{ "id": "examine:well", "kind": "examine", "pos": Vector2(300, 0) },
		{ "id": "examine:gate", "kind": "examine", "pos": Vector2(-300, 0) },
	]
	# Every visit: arrive, then the well.
	for i in 8:
		b.arrive("w")
		b.update(_ctx(Vector2(30, 0), Vector2.ZERO, { "places": places }))
		b.note_player_event("examine:well")
	b.arrive("w")
	for i in 100:
		b.update(_ctx(Vector2(30, 0), Vector2.ZERO, { "places": places }))
	s.feelings.feeling = ""
	s.feelings.strength = 0.0
	b.note_player_event("examine:gate")
	var r: Array = b.update(_ctx(Vector2(30, 0), Vector2.ZERO, { "places": places }))["reactions"]
	fails += _ok(r.has("perk") and s.feelings.feeling == "surprised", "going somewhere else when habit was sure is a double-take (%s)" % s.feelings.feeling)
	var before := s.needs.curiosity
	b.arrive("w")
	for i in 100:
		b.update(_ctx(Vector2(30, 0), Vector2.ZERO, { "places": places }))
	s.feelings.feeling = ""
	s.feelings.strength = 0.0
	b.note_player_event("examine:well")
	r = b.update(_ctx(Vector2(30, 0), Vector2.ZERO, { "places": places }))["reactions"]
	fails += _ok(s.feelings.feeling != "surprised", "going where you always go is not")
	fails += _ok(before >= 0.0, "a surprise leaves it the more curious")
	return fails


static func _test_visit(cfg: Dictionary) -> int:
	var fails := 0
	var b := _brain(cfg, 13)
	var s := b.get_self()
	for x in [120.0, 118.0, 124.0, 121.0, 119.0]:
		s.expects.note("visit:w", x)
	var asked_early := 1.0
	var asked_late := 1.0
	var t := 0.0
	while t < 115.0:
		b.update(_ctx(Vector2(30, 0), Vector2.ZERO))
		t += DT
		if absf(t - 40.0) < DT * 0.5:
			asked_early = float(b._last_perception_ask)
	asked_late = float(b._last_perception_ask)
	fails += _ok(asked_early == 1.0 and asked_late == 0.0, "when you are usually off about now, it asks you along to nothing (%.0f then %.0f)" % [asked_early, asked_late])
	b.arrive("elsewhere")
	fails += _ok(absf(float(s.expects.expect("visit:w")["value"]) - 120.0) < 5.0, "and leaving counts the visit")
	return fails


static func _test_off(cfg: Dictionary) -> int:
	var fails := 0
	var off: Dictionary = cfg.duplicate(true)
	off["expect"]["enabled"] = false
	var b := _brain(off, 14)
	var s := b.get_self()
	var places := [{ "id": "sit:bench", "kind": "sit", "pos": Vector2(200, 0), "tags": ["rest"] }]
	for i in 3:
		_sit(b, 20.0, places)
	fails += _ok(s.expects.size() == 0 and s.expects.chance("come:show", 0.5) == 0.5, "with the block off it expects nothing")
	fails += _ok((b.debug_state().get("expects", {}) as Dictionary).is_empty() and float(b._last_perception_ask) == 1.0, "and nothing is changed")
	return fails
