class_name TestAnticipate
## Tests for ANTICIPATION: L-2 (PlayerHabits, a model of you) and L-3 (IntentGuess, reading where
## you're heading), and the AnticipateAction that shows the guess. All pure: plain facts in.
##
## Pins the design: a path toward one thing is a guess, two things the same way are a weaker one;
## habits are learned per world and as general tendencies, fade, and stay small; a fresh companion
## only ever glances; a bonded one sometimes goes ahead, waits, and is pleased when you come; and
## nothing here ever steers the player or outlasts an order.

const DT := 0.2


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestAnticipate")
	# PlayerHabits
	fails += _test_habit_learns_a_sequence()
	fails += _test_habit_is_per_world()
	fails += _test_general_tendency_reaches_a_new_world()
	fails += _test_one_visit_is_not_a_habit()
	fails += _test_habits_fade_and_stay_small()
	fails += _test_habits_round_trip()
	fails += _test_fishing_spot_is_remembered()
	fails += _test_self_carries_habits(cfg)
	# IntentGuess
	fails += _test_walking_at_a_thing_is_a_guess()
	fails += _test_standing_still_is_no_guess()
	fails += _test_two_things_one_way_is_weaker()
	fails += _test_habit_tips_a_close_call()
	fails += _test_habit_alone_before_you_move()
	fails += _test_walking_away_drops_the_habit()
	# AnticipateAction
	fails += _test_fresh_companion_never_goes_ahead(cfg)
	fails += _test_fresh_companion_sometimes_glances(cfg)
	fails += _test_bonded_goes_ahead_waits_and_greets(cfg)
	fails += _test_lets_go_when_you_go_elsewhere(cfg)
	fails += _test_an_order_ends_it(cfg)
	fails += _test_never_runs_ahead_to_the_way_out_on_path_alone(cfg)
	fails += _test_disabled_does_nothing(cfg)
	# The whole brain
	fails += _test_brain_learns_and_anticipates(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _places() -> Array:
	return [
		{ "id": "examine:well", "kind": "examine", "pos": Vector2(300, 0) },
		{ "id": "sit:log", "kind": "sit", "pos": Vector2(0, 300) },
		{ "id": "leave:home", "kind": "leave", "pos": Vector2(-300, 0) },
	]


# ── PlayerHabits ──

static func _test_habit_learns_a_sequence() -> int:
	var h := PlayerHabits.new()
	for i in 5:
		h.arrive("vale")
		h.note("vale", "arrive", "sit:log")
	var hab := h.habit("vale", "arrive", _places(), Vector2.ZERO)
	return _ok(float(hab.get("sit:log", 0.0)) > 0.5 and float(hab.get("examine:well", 0.0)) < 0.1,
		"after arriving and sitting on the log five times, the log is the habit")


static func _test_habit_is_per_world() -> int:
	var h := PlayerHabits.new()
	for i in 5:
		h.note("vale", "arrive", "examine:well")
	var here := h.habit("vale", "arrive", _places(), Vector2.ZERO)
	# Elsewhere only the general tendency ("you examine something after arriving") is left, and a
	# same-named thing far off gets little of that.
	var far := [{ "id": "examine:well", "kind": "examine", "pos": Vector2(500, 0) }, { "id": "examine:sign", "kind": "examine", "pos": Vector2(40, 0) }]
	var there := h.habit("dozewood", "arrive", far, Vector2.ZERO)
	return _ok(float(here.get("examine:well", 0.0)) > 0.5 and float(there.get("examine:well", 0.0)) < float(here["examine:well"]) * 0.4,
		"a place habit belongs to its own world")


static func _test_general_tendency_reaches_a_new_world() -> int:
	var h := PlayerHabits.new()
	for w in ["a", "b", "c", "d"]:
		for i in 3:
			h.note(w, "arrive", "sit:bench_" + w)
	var places := [
		{ "id": "sit:near", "kind": "sit", "pos": Vector2(80, 0) },
		{ "id": "sit:far", "kind": "sit", "pos": Vector2(500, 0) },
		{ "id": "examine:sign", "kind": "examine", "pos": Vector2(0, 80) },
	]
	var hab := h.habit("somewhere_new", "arrive", places, Vector2.ZERO)
	return _ok(float(hab.get("sit:near", 0.0)) > 0.25 and float(hab.get("sit:near", 0.0)) > float(hab.get("sit:far", 0.0)) * 1.5
			and not hab.has("examine:sign"),
		"'you usually sit after arriving' carries to a world it doesn't know, onto the nearest seat")


static func _test_one_visit_is_not_a_habit() -> int:
	var h := PlayerHabits.new()
	h.note("vale", "arrive", "sit:log")
	var hab := h.habit("vale", "arrive", _places(), Vector2.ZERO)
	h.note("vale", "arrive", "sit:log")
	h.note("vale", "arrive", "sit:log")
	var thrice := h.habit("vale", "arrive", _places(), Vector2.ZERO)
	return _ok(float(hab.get("sit:log", 0.0)) < 0.45 and float(thrice.get("sit:log", 0.0)) > 0.45,
		"doing something once is not yet a habit; three times is")


static func _test_habits_fade_and_stay_small() -> int:
	var h := PlayerHabits.new({ "max_places": 4, "max_links": 5, "max_worlds": 3, "decay": 0.5, "forget_below": 0.2 })
	for i in 12:
		h.note("vale", "arrive", "examine:thing_%d" % i)
	var d := h.to_dict()
	var fails := _ok((d["worlds"]["vale"]["n"] as Dictionary).size() <= 4, "a world keeps only its most-visited places")
	h.note("vale", "arrive", "sit:log")
	for i in 4:
		h.arrive("vale")
	fails += _ok((h.to_dict()["worlds"]["vale"]["n"] as Dictionary).is_empty(), "what you stop doing fades away")
	for w in ["a", "b", "c", "d", "e"]:
		h.arrive(w)
	var worlds: Dictionary = h.to_dict()["worlds"]
	fails += _ok(worlds.size() == 3 and worlds.has("e") and not worlds.has("a"), "only the most recently visited worlds are kept")
	return fails


static func _test_habits_round_trip() -> int:
	var h := PlayerHabits.new()
	for i in 4:
		h.arrive("vale")
		h.note("vale", "arrive", "sit:log")
		h.note("vale", "sit:log", "leave:home")
	# Through JSON, as the server stores it.
	var back := PlayerHabits.from_dict(JSON.parse_string(JSON.stringify(h.to_dict())))
	var a := h.habit("vale", "sit:log", _places(), Vector2.ZERO)
	var b := back.habit("vale", "sit:log", _places(), Vector2.ZERO)
	var fails := _ok(is_equal_approx(float(a["leave:home"]), float(b["leave:home"])) and float(b["leave:home"]) > 0.4,
		"habits survive a save and load unchanged")
	fails += _ok(PlayerHabits.from_dict(null).to_dict()["worlds"].is_empty() and PlayerHabits.from_dict({ "worlds": "junk" }).to_dict()["worlds"].is_empty(),
		"a missing or broken save gives an empty table, not an error")
	return fails


static func _test_fishing_spot_is_remembered() -> int:
	var h := PlayerHabits.new()
	var k1 := PlayerHabits.fish_key(Vector2(410, 220))
	var k2 := PlayerHabits.fish_key(Vector2(430, 240))
	h.note("vale", "rod", k1, Vector2(410, 220))
	var spots := h.spots("vale")
	return _ok(k1 == k2 and spots.size() == 1 and String(spots[0]["kind"]) == "fish" and (spots[0]["pos"] as Vector2).distance_to(Vector2(410, 220)) < 1.0,
		"casts a few steps apart are one fishing spot, and it remembers where")


static func _test_self_carries_habits(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	for i in 4:
		s.habits.note("vale", "arrive", "sit:log")
	var back := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), cfg)
	var old := CompanionSelf.from_dict({ "bond": 0.5 }, cfg)
	return _ok(float(back.habits.habit("vale", "arrive", _places(), Vector2.ZERO).get("sit:log", 0.0)) > 0.4
			and old.habits.habit("vale", "arrive", _places(), Vector2.ZERO).is_empty(),
		"the companion's saved self carries its habits; an older save simply has none")


# ── IntentGuess ──

static func _walk(g: IntentGuess, seconds: float, from: Vector2, vel: Vector2, places: Array, habit: Dictionary = {}) -> Vector2:
	var p := from
	var t := 0.0
	while t < seconds:
		g.update(DT, p, vel, places, habit)
		p += vel * DT
		t += DT
	return p


static func _test_walking_at_a_thing_is_a_guess() -> int:
	var g := IntentGuess.new()
	_walk(g, 1.6, Vector2.ZERO, Vector2(110, 0), _places())
	var goal := g.goal()
	return _ok(String(goal.get("id", "")) == "examine:well" and String(goal.get("source", "")) == "path",
		"walking straight at the well, it guesses the well")


static func _test_standing_still_is_no_guess() -> int:
	var g := IntentGuess.new()
	_walk(g, 2.0, Vector2.ZERO, Vector2.ZERO, _places())
	return _ok(g.goal().is_empty(), "standing still, with no habits, it has no guess")


static func _test_two_things_one_way_is_weaker() -> int:
	var one := IntentGuess.new()
	_walk(one, 1.0, Vector2.ZERO, Vector2(110, 0), [{ "id": "examine:a", "kind": "examine", "pos": Vector2(300, 0) }])
	var two := IntentGuess.new()
	var places := [
		{ "id": "examine:a", "kind": "examine", "pos": Vector2(300, 50) },
		{ "id": "examine:b", "kind": "examine", "pos": Vector2(300, -50) },
	]
	_walk(two, 1.0, Vector2.ZERO, Vector2(110, 0), places)
	var c1 := float(one.goal().get("confidence", 0.0))
	var c2 := float(two.goal().get("confidence", 0.0))
	# ...but the two ends of one bench are one guess.
	var bench := IntentGuess.new()
	_walk(bench, 1.0, Vector2.ZERO, Vector2(110, 0), [
		{ "id": "sit:a", "kind": "sit", "pos": Vector2(300, 14) }, { "id": "sit:b", "kind": "sit", "pos": Vector2(300, -14) }])
	var c3 := float(bench.goal().get("confidence", 0.0))
	# ...and of two things in one line, it is the nearer, with no doubt about it.
	var line := IntentGuess.new()
	_walk(line, 1.0, Vector2.ZERO, Vector2(110, 0), [
		{ "id": "examine:far", "kind": "examine", "pos": Vector2(380, 6) }, { "id": "sit:near", "kind": "sit", "pos": Vector2(250, 0) }])
	var fails := _ok(String(line.goal().get("id", "")) == "sit:near" and float(line.goal().get("confidence", 0.0)) > 0.42,
		"of two things in one line it guesses the nearer, which you reach first")
	return fails + _ok(c1 > 0.42 and c2 < c1 * 0.7 and c3 > c1 * 0.9, "two things the same way are each a weaker guess than one alone; two ends of a bench are one guess")


static func _test_habit_tips_a_close_call() -> int:
	var places := [
		{ "id": "examine:a", "kind": "examine", "pos": Vector2(300, 40) },
		{ "id": "examine:b", "kind": "examine", "pos": Vector2(300, -40) },
	]
	var g := IntentGuess.new()
	_walk(g, 1.4, Vector2.ZERO, Vector2(110, 0), places, { "examine:b": 0.7 })
	return _ok(String(g.goal().get("id", "")) == "examine:b", "between two things the same way, habit tips the guess")


static func _test_habit_alone_before_you_move() -> int:
	var g := IntentGuess.new()
	_walk(g, 0.6, Vector2.ZERO, Vector2.ZERO, _places(), { "sit:log": 0.6 })
	var goal := g.goal()
	return _ok(String(goal.get("id", "")) == "sit:log" and String(goal.get("source", "")) == "habit",
		"a strong habit is a guess before you've taken a step")


static func _test_walking_away_drops_the_habit() -> int:
	var g := IntentGuess.new()
	_walk(g, 0.4, Vector2.ZERO, Vector2.ZERO, _places(), { "sit:log": 0.6 })
	var before := String(g.goal().get("id", ""))
	_walk(g, 3.0, Vector2.ZERO, Vector2(0, -110), _places(), { "sit:log": 0.6 })   # the other way, toward nothing
	return _ok(before == "sit:log" and g.goal().is_empty(), "walk the other way and it lets the habit's guess drop")


# ── AnticipateAction ──

static func _action(cfg: Dictionary) -> CompanionActions.AnticipateAction:
	return CompanionActions.AnticipateAction.new(2)


static func _self(cfg: Dictionary, bond: float) -> CompanionSelf:
	var s := CompanionSelf.make_default(cfg)
	s.bond = bond
	return s


static func _percept(companion_pos: Vector2, player_pos: Vector2, goal: Dictionary, roll: float, command: String = "") -> Dictionary:
	return {
		"companion_pos": companion_pos, "player_pos": player_pos, "delta": 0.1,
		"dist_to_player": companion_pos.distance_to(player_pos), "follow_near": 44.0,
		"follow_point": player_pos + Vector2(0, 30), "player_goal": goal,
		"anticipate_roll": roll, "command": command,
	}


static func _goal(source: String = "path", kind: String = "examine", conf: float = 0.9) -> Dictionary:
	return { "id": kind + ":thing", "kind": kind, "pos": Vector2(300, 0), "confidence": conf, "source": source }


static func _test_fresh_companion_never_goes_ahead(cfg: Dictionary) -> int:
	var went := false
	for i in 50:
		var a := _action(cfg)
		a.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal(), float(i) / 50.0), _self(cfg, 0.0), cfg, null)
		went = went or a._mode == "go"
	return _ok(not went, "a fresh companion never runs ahead, whatever the roll")


static func _test_fresh_companion_sometimes_glances(cfg: Dictionary) -> int:
	var glances := 0
	var habit_glances := 0
	for i in 50:
		var a := _action(cfg)
		a.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal(), float(i) / 50.0), _self(cfg, 0.0), cfg, null)
		glances += 1 if a._mode == "glance" else 0
		var b := _action(cfg)
		b.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal("habit"), float(i) / 50.0), _self(cfg, 0.0), cfg, null)
		habit_glances += 1 if b._mode != "" else 0
	return _ok(glances > 8 and glances < 30 and habit_glances == 0,
		"a fresh companion sometimes glances where you're heading, and doesn't act on habits yet")


static func _test_bonded_goes_ahead_waits_and_greets(cfg: Dictionary) -> int:
	var a := _action(cfg)
	var s := _self(cfg, 1.0)
	var goal := _goal()
	goal["pos"] = Vector2(450, 0)
	var comp := Vector2(-30, 0)
	var player := Vector2.ZERO
	var fails := _ok(a.score(_percept(comp, player, goal, 0.05), s, cfg, null) > 0.0 and a._mode == "go",
		"a bonded companion, sure of where you're going, sets off ahead")
	var reactions: Array = []
	var waited := false
	var looked_back := false
	for i in 200:
		player = player.move_toward(Vector2(450, 0), 118.0 * 0.1)
		var p := _percept(comp, player, goal, 0.9)
		if a.score(p, s, cfg, null) <= 0.0:
			break
		var out := a.act(p, s, cfg, null, 0.1)
		reactions.append_array(out["reactions"])
		comp = comp.move_toward(out["move_target"], float(out["desired_speed"]) * 0.1)
		if a._mode == "wait":
			waited = true
			looked_back = looked_back or (out["look_at"] as Vector2).is_equal_approx(player)
	fails += _ok(waited and looked_back, "it gets there first and waits, looking back at you")
	fails += _ok(comp.distance_to(Vector2(450, 0)) < 50.0 and comp.x < 450.0, "it waits just short of the place, on your side of it")
	fails += _ok(reactions.has("hop") and a._mode == "", "when you arrive it gives a pleased hop and the beat is over")
	fails += _ok(a.score(_percept(comp, Vector2.ZERO, { "id": "examine:other", "kind": "examine", "pos": Vector2(-300, 0), "confidence": 0.9, "source": "path" }, 0.0), s, cfg, null) <= 0.0 or a._mode != "go",
		"it doesn't run ahead again straight away")
	return fails


static func _test_lets_go_when_you_go_elsewhere(cfg: Dictionary) -> int:
	var a := _action(cfg)
	var s := _self(cfg, 1.0)
	a.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal(), 0.05), s, cfg, null)
	var comp := Vector2(-30, 0)
	var hopped := false
	var t := 0.0
	while t < 6.0 and a._mode != "":
		var p := _percept(comp, Vector2(0, -t * 100.0), {}, 0.9)   # you walk off; the guess is gone
		a.score(p, s, cfg, null)
		var out := a.act(p, s, cfg, null, 0.1)
		hopped = hopped or (out["reactions"] as Array).has("hop")
		comp = comp.move_toward(out["move_target"], float(out["desired_speed"]) * 0.1)
		t += 0.1
	return _ok(a._mode == "" and t < 4.0 and not hopped, "if you go somewhere else it lets the idea go within a few seconds, without fuss")


static func _test_an_order_ends_it(cfg: Dictionary) -> int:
	var a := _action(cfg)
	var s := _self(cfg, 1.0)
	a.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal(), 0.05), s, cfg, null)
	var was := a._mode
	var bid := a.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal(), 0.05, "come"), s, cfg, null)
	return _ok(was == "go" and bid <= 0.0 and a._mode == "", "a call (or any order) ends it at once")


static func _test_never_runs_ahead_to_the_way_out_on_path_alone(cfg: Dictionary) -> int:
	var path_go := false
	var habit_go := false
	for i in 20:
		var a := _action(cfg)
		a.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal("path", "leave"), float(i) / 100.0), _self(cfg, 1.0), cfg, null)
		path_go = path_go or a._mode == "go"
		var b := _action(cfg)
		b.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal("habit", "leave"), float(i) / 100.0), _self(cfg, 1.0), cfg, null)
		habit_go = habit_go or b._mode == "go"
	return _ok(not path_go and habit_go, "it runs ahead to the way out only when habit says you're leaving, never just because you walked past")


static func _test_disabled_does_nothing(cfg: Dictionary) -> int:
	var off := cfg.duplicate(true)
	off["anticipate"]["enabled"] = false
	var a := _action(off)
	return _ok(a.score(_percept(Vector2(-30, 0), Vector2.ZERO, _goal(), 0.0), _self(off, 1.0), off, null) <= 0.0,
		"switched off in the config, it does nothing")


# ── the whole brain ──

static func _test_brain_learns_and_anticipates(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var brain := CompanionBrain.new(cfg, 7, s)
	# Five visits: arrive, sit on the log.
	for i in 5:
		brain.arrive("vale")
		brain.note_player_event("sit:log")
	brain.arrive("vale")
	var fails := _ok(float(s.habits.habit("vale", "arrive", _places(), Vector2.ZERO).get("sit:log", 0.0)) > 0.5,
		"the brain's notes build the habit in the companion's own self")
	# Now just stand there a moment: the guess should be the log, from habit.
	var goal := {}
	var saw_anticipate := false
	var comp := Vector2(-30, 0)
	for i in 240:
		var intent := brain.update({
			"companion_pos": comp, "player_pos": Vector2.ZERO, "player_velocity": Vector2.ZERO,
			"delta": 1.0 / 60.0, "events": [], "time": float(i) / 60.0, "places": _places(),
		})
		goal = brain.debug_state()["player_goal"]
		saw_anticipate = saw_anticipate or brain.behavior() == "anticipate"
		comp = comp.move_toward(intent["move_target"], float(intent["desired_speed"]) / 60.0)
	fails += _ok(String(goal.get("id", "")) == "sit:log" and String(goal.get("source", "")) == "habit",
		"on arriving, before you move, its guess is the log you always sit on")
	fails += _ok(saw_anticipate, "and a bonded companion acts on it")
	# A context with no places (older callers, other tests) is untouched.
	var plain := CompanionBrain.new(cfg, 7, CompanionSelf.make_default(cfg))
	plain.update({ "companion_pos": Vector2.ZERO, "player_pos": Vector2(50, 0), "player_velocity": Vector2.ZERO, "delta": 0.016, "events": [], "time": 0.0 })
	fails += _ok((plain.debug_state()["player_goal"] as Dictionary).is_empty(), "with no places handed in there is simply no guess")
	return fails
