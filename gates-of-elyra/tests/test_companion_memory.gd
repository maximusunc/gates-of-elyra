class_name TestCompanionMemory
## Tests for L-7, MEMORY: CompanionMemory (what is kept) and RecallAction (how it shows). Pure.
##
## Pins the design: resting together makes a place warm and the warmest is its favourite; pets and
## catches warm a spot a little; a shied-from pet or being left behind sours one mildly, fades fast,
## and a warm moment heals it; worlds go from new ground to old; other pairs are an id and a count,
## capped; and the companion only ever SHOWS these (drifts to its favourite, hesitates, greets or
## is shy), never steers the player, and drops it at an order.

const DT := 0.1


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestCompanionMemory")
	fails += _test_resting_makes_a_favourite(cfg)
	fails += _test_walking_past_is_no_memory(cfg)
	fails += _test_small_moments_warm_one_place(cfg)
	fails += _test_sour_fades_fast_and_heals(cfg)
	fails += _test_left_behind_is_sour_once(cfg)
	fails += _test_places_are_per_world_and_capped(cfg)
	fails += _test_worlds_go_from_new_to_known(cfg)
	fails += _test_pairs_are_counted_once_a_visit_and_capped(cfg)
	fails += _test_round_trip(cfg)
	fails += _test_self_carries_memory(cfg)
	fails += _test_drifts_to_favourite_and_lets_go(cfg)
	fails += _test_fresh_companion_rarely_goes(cfg)
	fails += _test_wary_is_a_short_look(cfg)
	fails += _test_greets_a_friend_shy_of_a_stranger(cfg)
	fails += _test_an_order_ends_it(cfg)
	fails += _test_disabled_does_nothing(cfg)
	fails += _test_brain_lays_down_a_rest(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _mem(cfg: Dictionary) -> CompanionMemory:
	return CompanionMemory.new(cfg["memory"]["store"])


static func _rest(m: CompanionMemory, at: Vector2, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		m.update(1.0, { "companion_pos": at, "player_speed": 0.0, "dist": 30.0, "own": true })
		t += 1.0


# ── CompanionMemory ──

static func _test_resting_makes_a_favourite(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	_rest(m, Vector2(100, 100), 15.0)
	var fails := _ok(m.places().is_empty(), "a short stop is not remembered")
	_rest(m, Vector2(100, 100), 40.0)
	fails += _ok(m.places().size() == 1 and m.favourite().is_empty(), "a longer rest is a place, not yet a favourite")
	_rest(m, Vector2(100, 100), 90.0)
	var fav := m.favourite()
	fails += _ok(not fav.is_empty() and (fav["pos"] as Vector2).distance_to(Vector2(100, 100)) < 1.0,
		"a couple of minutes resting together makes it the favourite place")
	# A second, longer-loved spot takes over.
	m.update(1.0, { "companion_pos": Vector2(600, 100), "player_speed": 80.0, "dist": 30.0, "own": true })
	_rest(m, Vector2(600, 100), 260.0)
	fails += _ok((m.favourite()["pos"] as Vector2).x > 500.0, "the warmest place is the favourite")
	return fails


static func _test_walking_past_is_no_memory(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	for i in 300:
		m.update(1.0, { "companion_pos": Vector2(i * 5.0, 0), "player_speed": 90.0, "dist": 40.0, "own": true })
	# Still, but apart: not a rest together either.
	for i in 120:
		m.update(1.0, { "companion_pos": Vector2.ZERO, "player_speed": 0.0, "dist": 200.0, "own": true })
	return _ok(m.places().is_empty(), "walking, or standing apart, lays nothing down")


static func _test_small_moments_warm_one_place(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	m.mark("catch", Vector2(200, 200))
	m.mark("catch", Vector2(230, 210))
	m.mark("pet", Vector2(210, 190))
	var fails := _ok(m.places().size() == 1, "moments close together are one place")
	fails += _ok(m.favourite().is_empty(), "three small moments are not a favourite")
	for i in 6:
		m.mark("catch", Vector2(200, 200))
	fails += _ok(not m.favourite().is_empty(), "a spot you keep fishing from becomes one")
	return fails


static func _test_sour_fades_fast_and_heals(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	m.mark("rebuff", Vector2(50, 50))
	var s0 := float(m.sour_near(Vector2(60, 50), 70.0).get("strength", 0.0))
	var fails := _ok(s0 > 0.3 and s0 <= 1.0, "a pet it shied from sours the spot mildly")
	fails += _ok(m.sour_near(Vector2(400, 50), 70.0).is_empty(), "only near the spot")
	m.arrive("vale")
	var s1 := float(m.sour_near(Vector2(50, 50), 70.0).get("strength", 0.0))
	fails += _ok(s1 < s0 * 0.6, "it has half faded by the next visit")
	for i in 4:
		m.arrive("vale")
	fails += _ok(m.sour_near(Vector2(50, 50), 70.0).is_empty(), "and is gone in a few visits")
	# A welcomed pet in the same spot heals it at once.
	m.mark("rebuff", Vector2(50, 50))
	m.mark("pet", Vector2(50, 50))
	m.mark("pet", Vector2(50, 50))
	fails += _ok(m.sour_near(Vector2(50, 50), 70.0).is_empty(), "a good moment there wears it away")
	# A sour place is never the favourite.
	var m2 := _mem(cfg)
	m2.arrive("vale")
	_rest(m2, Vector2.ZERO, 200.0)
	m2.mark("left", Vector2.ZERO)
	fails += _ok(m2.favourite().is_empty(), "a place that has soured is not its favourite until it heals")
	return fails


static func _test_left_behind_is_sour_once(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	for i in 20:
		m.update(1.0, { "companion_pos": Vector2.ZERO, "player_speed": 90.0, "dist": 500.0, "own": true })
	var fails := _ok(m.places().is_empty(), "a short while apart is nothing")
	for i in 60:
		m.update(1.0, { "companion_pos": Vector2.ZERO, "player_speed": 90.0, "dist": 500.0, "own": true })
	var s := float(m.sour_near(Vector2.ZERO, 70.0).get("strength", 0.0))
	fails += _ok(s > 0.0 and s <= float(cfg["memory"]["store"]["sour_left"]) + 0.001, "left far behind a long time: sour, once")
	var m2 := _mem(cfg)
	m2.arrive("vale")
	for i in 80:
		m2.update(1.0, { "companion_pos": Vector2.ZERO, "player_speed": 90.0, "dist": 500.0, "own": false })
	fails += _ok(m2.places().is_empty(), "not when it was sent somewhere")
	return fails


static func _test_places_are_per_world_and_capped(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	_rest(m, Vector2.ZERO, 200.0)
	for i in 30:
		m.mark("pet", Vector2(1000 + i * 200, 0))
	var cap := int(cfg["memory"]["store"]["max_places"])
	var fails := _ok(m.places().size() <= cap, "a world keeps only a few places")
	fails += _ok(not m.favourite().is_empty(), "and the strongest survive")
	m.arrive("dozewood")
	fails += _ok(m.places().is_empty() and m.favourite().is_empty(), "another world has its own")
	for i in 40:
		m.arrive("w%d" % i)
	fails += _ok(m.to_dict()["worlds"].size() <= int(cfg["memory"]["store"]["max_worlds"]), "only so many worlds are kept")
	return fails


static func _test_worlds_go_from_new_to_known(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	var fails := _ok(m.newness() == 0.0, "nowhere is not new ground")
	m.arrive("vale")
	fails += _ok(m.newness() == 1.0, "a first visit is new ground")
	m.arrive("vale")
	var second := m.newness()
	for i in 4:
		m.arrive("vale")
	fails += _ok(second < 1.0 and second > 0.0 and m.newness() == 0.0, "and it becomes old ground over a few visits")
	return fails


static func _test_pairs_are_counted_once_a_visit_and_capped(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	m.near_pair("u1", 2.0)
	var fails := _ok(m.pair_count() == 0, "passing by is not a meeting")
	for i in 20:
		m.near_pair("u1", 1.0)
	fails += _ok(m.pair_count() == 1 and m.met_count("u1") == 0 and m.familiarity("u1") == 0.0,
		"a meeting is counted once, and still a stranger for this visit")
	for i in 3:
		m.arrive("vale")
		for j in 8:
			m.near_pair("u1", 1.0)
	m.arrive("vale")
	fails += _ok(m.familiarity("u1") == 1.0, "met often, it is a familiar face")
	for i in 40:
		for j in 8:
			m.near_pair("x%d" % i, 1.0)
	fails += _ok(m.pair_count() <= int(cfg["memory"]["store"]["max_pairs"]) and m.familiarity("u1") == 1.0,
		"only so many are kept, the least met forgotten first")
	m.forget_pair("u1")
	fails += _ok(m.familiarity("u1") == 0.0, "a blocked player's companion is forgotten")
	var d := m.to_dict()
	var plain := true
	for id in d["pairs"]:
		plain = plain and d["pairs"][id] is Array and (d["pairs"][id] as Array).size() == 2
	fails += _ok(plain, "a pair is stored as an id and two numbers, nothing else")
	return fails


static func _test_round_trip(cfg: Dictionary) -> int:
	var m := _mem(cfg)
	m.arrive("vale")
	_rest(m, Vector2(100, 100), 200.0)
	m.mark("rebuff", Vector2(400, 0))
	for j in 8:
		m.near_pair("u1", 1.0)
	var json := JSON.stringify(m.to_dict())
	var back := CompanionMemory.from_dict(JSON.parse_string(json), cfg["memory"]["store"])
	back.arrive("vale")
	var fails := _ok(not back.favourite().is_empty() and back.met_count("u1") == 1 and back.visits("vale") == 2,
		"memory survives a save and load through JSON")
	fails += _ok(CompanionMemory.from_dict(null).places().is_empty() and CompanionMemory.from_dict({ "worlds": 3, "pairs": [] }).pair_count() == 0,
		"a missing or broken save is an empty memory")
	fails += _ok(json.length() < 400, "and it is small (%d bytes here)" % json.length())
	return fails


static func _test_self_carries_memory(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.memory.arrive("vale")
	_rest(s.memory, Vector2(10, 10), 200.0)
	var back := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), cfg)
	back.memory.arrive("vale")
	var fails := _ok(not back.memory.favourite().is_empty(), "the companion's self carries its memory")
	var old := s.to_dict()
	old.erase("memory")
	fails += _ok(CompanionSelf.from_dict(old, cfg).memory.pair_count() == 0, "a save from before memory loads with none")
	return fails


# ── RecallAction ──

static func _action(cfg: Dictionary) -> CompanionActions.RecallAction:
	return CompanionActions.RecallAction.new(2)


static func _per(player: Vector2, companion: Vector2, extra: Dictionary = {}) -> Dictionary:
	var p := {
		"player_pos": player, "companion_pos": companion, "player_velocity": Vector2.ZERO, "delta": DT,
		"dist_to_player": player.distance_to(companion), "command": "",
		"memory_favourite": {}, "memory_sour": {}, "memory_meet": {}, "memory_greeted": {},
		"memory_roll": 0.0, "others": [],
	}
	for k in extra:
		p[k] = extra[k]
	return p


# Run the action for `seconds`, moving the companion as it asks. Returns { pos, behaviors, reactions }.
static func _run(a: CompanionActions.RecallAction, s: CompanionSelf, cfg: Dictionary, per: Dictionary, seconds: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var pos: Vector2 = per["companion_pos"]
	var behaviors := {}
	var reactions: Array = []
	var looks: Array = []
	var t := 0.0
	while t < seconds:
		per["companion_pos"] = pos
		a.tick(DT)
		if a.score(per, s, cfg, rng) > 0.0:
			var out: Dictionary = a.act(per, s, cfg, rng, DT)
			behaviors[out["behavior"]] = true
			reactions.append_array(out["reactions"])
			looks.append(out["look_at"])
			var to: Vector2 = out["move_target"] - pos
			var step := float(out["desired_speed"]) * DT
			pos = out["move_target"] if to.length() <= step else pos + to.normalized() * step
		else:
			behaviors[""] = true
		t += DT
	return { "pos": pos, "behaviors": behaviors, "reactions": reactions, "looks": looks }


static func _test_drifts_to_favourite_and_lets_go(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var a := _action(cfg)
	var fav := { "pos": Vector2(200, 0), "strength": 3.0 }
	var per := _per(Vector2.ZERO, Vector2(20, 0), { "memory_favourite": fav })
	var r := _run(a, s, cfg, per, 2.0)
	var fails := _ok(not r["behaviors"].has("recall"), "it doesn't set off the moment you stop")
	r = _run(a, s, cfg, per, 12.0)
	fails += _ok((r["pos"] as Vector2).distance_to(Vector2(200, 0)) < 20.0 and r["behaviors"].has("at_favourite"),
		"you've stopped a while: it goes to its favourite place and settles")
	fails += _ok((r["looks"][-1] as Vector2).distance_to(Vector2.ZERO) < 1.0, "looking back at you")
	# You walk off: it lets go at once.
	per["player_pos"] = Vector2(-400, 0)
	per["player_velocity"] = Vector2(-90, 0)
	fails += _ok(a.score(per, s, cfg, RandomNumberGenerator.new()) == 0.0, "walk away and it gives the place up to come along")
	# And doesn't go straight back when you return.
	per["player_pos"] = Vector2.ZERO
	per["player_velocity"] = Vector2.ZERO
	per["companion_pos"] = Vector2(20, 0)
	r = _run(a, s, cfg, per, 40.0)
	fails += _ok(not r["behaviors"].has("recall"), "nor straight back again: it is an occasional thing")
	# Too far from you: never.
	var a2 := _action(cfg)
	r = _run(a2, s, cfg, _per(Vector2.ZERO, Vector2(20, 0), { "memory_favourite": { "pos": Vector2(900, 0), "strength": 3.0 } }), 60.0)
	fails += _ok(not r["behaviors"].has("recall"), "a favourite place far from you is left alone")
	return fails


static func _test_fresh_companion_rarely_goes(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 0.0
	var fav := { "pos": Vector2(200, 0), "strength": 3.0 }
	var low := float(cfg["memory"]["favourite_low"])
	var a := _action(cfg)
	var r := _run(a, s, cfg, _per(Vector2.ZERO, Vector2(20, 0), { "memory_favourite": fav, "memory_roll": low + 0.05 }), 20.0)
	var fails := _ok(not r["behaviors"].has("recall"), "a fresh companion mostly doesn't")
	s.bond = 1.0
	var b := _action(cfg)
	r = _run(b, s, cfg, _per(Vector2.ZERO, Vector2(20, 0), { "memory_favourite": fav, "memory_roll": low + 0.05 }), 20.0)
	fails += _ok(r["behaviors"].has("recall"), "a bonded one, on the same roll, does")
	return fails


static func _test_wary_is_a_short_look(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	var a := _action(cfg)
	var per := _per(Vector2.ZERO, Vector2(20, 0), { "memory_sour": { "pos": Vector2(60, 0), "strength": 0.5 }, "memory_roll": 0.2 })
	var r := _run(a, s, cfg, per, 1.0)
	var fails := _ok(r["behaviors"].has("recall") and (r["pos"] as Vector2) == Vector2(20, 0) and r["reactions"].has("look"),
		"stepping into a sour spot, it stops and looks at it")
	r = _run(a, s, cfg, per, 6.0)
	r = _run(a, s, cfg, per, 6.0)
	fails += _ok(not r["behaviors"].has("recall"), "for a moment only, and not again while it stays there")
	var b := _action(cfg)
	per = _per(Vector2.ZERO, Vector2(20, 0), { "memory_sour": { "pos": Vector2(60, 0), "strength": 0.1 }, "memory_roll": 0.5 })
	r = _run(b, s, cfg, per, 3.0)
	fails += _ok(not r["behaviors"].has("recall"), "a faded one is mostly passed without a thought")
	return fails


static func _test_greets_a_friend_shy_of_a_stranger(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	var other := Vector2(120, 0)
	var a := _action(cfg)
	var greeted := {}
	var per := _per(Vector2.ZERO, Vector2(20, 0), {
		"memory_meet": { "id": "u1", "pos": other, "familiarity": 1.0 }, "memory_greeted": greeted,
		"memory_roll": 0.3, "others": [{ "id": "u1", "pos": other }] })
	var r := _run(a, s, cfg, per, 3.0)
	var fails := _ok((r["pos"] as Vector2).distance_to(other) < 45.0 and (r["pos"] as Vector2).distance_to(other) > 15.0 and r["reactions"].has("hop"),
		"a companion it knows well: it trots over, stops a little short and hops")
	fails += _ok(greeted.has("u1"), "and that pair is done for this visit")
	per["memory_meet"] = {}
	r = _run(a, s, cfg, per, 6.0)
	fails += _ok(r["behaviors"].has(""), "then it comes away again")
	# A stranger, on a roll that would have greeted a friend.
	var b := _action(cfg)
	per = _per(Vector2.ZERO, Vector2(20, 0), { "memory_meet": { "id": "u2", "pos": other, "familiarity": 0.0 }, "memory_roll": 0.3 })
	r = _run(b, s, cfg, per, 3.0)
	fails += _ok(not r["behaviors"].has("recall"), "it doesn't run up to a stranger")
	var c := _action(cfg)
	per = _per(Vector2.ZERO, Vector2(20, 0), { "memory_meet": { "id": "u3", "pos": other, "familiarity": 0.0 }, "memory_roll": 0.9 })
	r = _run(c, s, cfg, per, 2.0)
	fails += _ok(r["behaviors"].has("recall") and (r["pos"] as Vector2).x < 0.0 and (r["looks"][-1] as Vector2) == other,
		"sometimes it tucks in on your far side and watches")
	per["memory_meet"] = {}
	r = _run(c, s, cfg, per, 6.0)
	fails += _ok(r["behaviors"].has(""), "for a few seconds")
	return fails


static func _test_an_order_ends_it(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var a := _action(cfg)
	var per := _per(Vector2.ZERO, Vector2(20, 0), { "memory_favourite": { "pos": Vector2(200, 0), "strength": 3.0 } })
	_run(a, s, cfg, per, 8.0)
	per["command"] = "come"
	return _ok(a.score(per, s, cfg, RandomNumberGenerator.new()) == 0.0, "an order ends it at once")


static func _test_disabled_does_nothing(cfg: Dictionary) -> int:
	var off: Dictionary = cfg.duplicate(true)
	off["memory"]["enabled"] = false
	var s := CompanionSelf.make_default(off)
	s.bond = 1.0
	var a := _action(off)
	var r := _run(a, s, off, _per(Vector2.ZERO, Vector2(20, 0), { "memory_favourite": { "pos": Vector2(200, 0), "strength": 3.0 } }), 20.0)
	var fails := _ok(not r["behaviors"].has("recall"), "switched off, it shows nothing")
	var brain := CompanionBrain.new(off, 3, s)
	brain.arrive("vale")
	for i in 600:
		brain.update({ "companion_pos": Vector2(20, 0), "player_pos": Vector2.ZERO, "player_velocity": Vector2.ZERO, "delta": 0.1, "events": [], "time": i * 0.1 })
	fails += _ok(s.memory.places().is_empty() and s.memory.visits("vale") == 0, "and lays nothing down")
	return fails


# ── The whole brain ──

static func _test_brain_lays_down_a_rest(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var brain := CompanionBrain.new(cfg, 11, s)
	brain.arrive("vale")
	var pos := Vector2(30, 0)
	for i in 2400:   # four minutes standing together
		var intent: Dictionary = brain.update({ "companion_pos": pos, "player_pos": Vector2.ZERO, "player_velocity": Vector2.ZERO,
			"delta": 0.1, "events": [], "time": i * 0.1 })
		var to: Vector2 = intent["move_target"] - pos
		var step := float(intent["desired_speed"]) * 0.1
		pos = intent["move_target"] if to.length() <= step else pos + to.normalized() * step
	var fav := s.memory.favourite()
	var fails := _ok(not fav.is_empty() and (fav["pos"] as Vector2).length() < 160.0, "four minutes standing together: the brain has a favourite place here")
	fails += _ok(brain.debug_state().has("memory"), "and the debug readout carries what it recalls")
	brain.note_moment("catch", Vector2(900, 900))
	fails += _ok(s.memory.places().size() >= 2, "a director's moment (a catch) is laid down too")
	return fails
