class_name TestCompanionFeelings
## Tests for M-1, THE EMOTIONAL CORE (CompanionFeelings, and its wiring in the self and the brain).
##
## Pins the design: an event is felt by whether it was WANTED and whether it was EXPECTED; a feeling
## passes in seconds and leaves a share of itself in a MOOD that lasts minutes; the mood fades by
## the time away, so leaving and coming straight back keeps it; how it feels bends HOW it carries
## itself and never touches an order (always competent); a companion in its ordinary mood moves
## exactly as it did before; and with the block off, nothing changes at all.

const DT := 0.1


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestCompanionFeelings")
	fails += _test_appraisal()
	fails += _test_feeling_passes_mood_stays(cfg)
	fails += _test_lows_are_mild_and_mend(cfg)
	fails += _test_away_fades_and_rejoin_keeps(cfg)
	fails += _test_carriage(cfg)
	fails += _test_security(cfg)
	fails += _test_reunion_and_up_again(cfg)
	fails += _test_orders_are_untouched(cfg)
	fails += _test_off_changes_nothing(cfg)
	fails += _test_glad_enough_to_frisk(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


# A core with the mood's own weather switched off, so a test sees only what it did.
static func _new(cfg: Dictionary) -> CompanionFeelings:
	var c: Dictionary = (cfg["feelings"] as Dictionary).duplicate(true)
	c["weather"] = 0.0
	return CompanionFeelings.new(c)


static func _run(f: CompanionFeelings, seconds: float, facts: Dictionary = {}) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var t := 0.0
	while t < seconds:
		f.update(DT, facts, rng)
		t += DT


static func _test_appraisal() -> int:
	var fails := 0
	var joy: Dictionary = CompanionFeelings.appraise(0.8, 0.1, 0.0)
	var content: Dictionary = CompanionFeelings.appraise(0.8, 0.9, 0.0)
	var resigned: Dictionary = CompanionFeelings.appraise(-0.6, 0.9, 0.0)
	var start: Dictionary = CompanionFeelings.appraise(-0.6, 0.1, 0.0)
	var odd: Dictionary = CompanionFeelings.appraise(0.0, 0.1, 0.3)
	var nothing: Dictionary = CompanionFeelings.appraise(0.05, 0.9, 0.0)
	fails += _ok(joy["name"] == "delight" and content["name"] == "content", "wanted: a surprise is delight, the expected is contentment")
	fails += _ok(float(joy["valence"]) > float(content["valence"]) and float(content["valence"]) > 0.0, "a good surprise lands harder than a good thing it saw coming")
	fails += _ok(float(joy["arousal"]) > float(content["arousal"]), "and stirs it more")
	fails += _ok(resigned["name"] == "resigned" and start["name"] == "startled", "unwanted: expected is resignation, a surprise is a start")
	fails += _ok(float(resigned["arousal"]) < 0.0 and float(start["arousal"]) > 0.0, "resignation lets the air out; a start stirs it")
	fails += _ok(odd["name"] == "curious" and absf(float(odd["valence"])) < 0.001, "a surprise it neither wanted nor minded is curiosity, not a mistake")
	fails += _ok(nothing["name"] == "", "something small that it expected is not felt at all")
	return fails


static func _test_feeling_passes_mood_stays(cfg: Dictionary) -> int:
	var fails := 0
	var f := _new(cfg)
	var r: Dictionary = f.feel("reunion", { "cause": "you're back", "pos": Vector2(5, 5) })
	fails += _ok(r["name"] == "glad" and f.feeling == "glad" and f.cause == "you're back" and f.where == Vector2(5, 5), "a feeling has a name, a cause and a place")
	var at_once := f.shown().x
	var mood_at_once := f.mood.x
	fails += _ok(at_once > 0.3 and mood_at_once > 0.05 and mood_at_once < at_once, "it shows at once, and leaves a share of itself in the mood")
	_run(f, 60.0)
	fails += _ok(f.feeling == "", "the feeling itself has passed a minute on")
	fails += _ok(f.shown().x < at_once * 0.6 and f.mood.x > mood_at_once * 0.6, "what shows has eased, but the mood is still up (%.2f, mood %.2f)" % [f.shown().x, f.mood.x])
	var before := f.mood.x
	_run(f, 480.0)
	fails += _ok(f.mood.x < before * 0.75, "and the mood fades over minutes (%.2f -> %.2f)" % [before, f.mood.x])
	fails += _ok(f.feel("no_such_thing")["name"] == "", "an event the table doesn't know is not felt")
	return fails


static func _test_lows_are_mild_and_mend(cfg: Dictionary) -> int:
	var fails := 0
	var f := _new(cfg)
	var first: Dictionary = f.feel("declined", { "expected": 0.25 })
	fails += _ok(first["name"] == "let down", "a first no is a let-down")
	var v1 := f.mood.x
	var third: Dictionary = f.feel("declined", { "expected": 0.75 })
	fails += _ok(third["name"] == "resigned" and (f.mood.x - v1) > (v1 - 0.0), "a no it saw coming is resignation, and stings less")
	for i in 30:
		f.feel("declined", { "expected": 0.25 })
	fails += _ok(f.mood.x >= -float(cfg["feelings"]["mood_low"]) - 0.001, "however many, the mood never goes below its mild floor (%.2f)" % f.mood.x)
	fails += _ok(float(f.carriage_of(f.mood.x, 0.0, 0.0, cfg["feelings"]["carriage"])["pace"]) >= 0.8, "and its pace never drops below four fifths")
	var g := _new(cfg)
	for i in 3:
		g.feel("declined", { "expected": 0.25 })
	var sunk := g.shown().x
	g.impulse(0.35, 0.25, 0.12, "content", "a pet")
	g.impulse(0.35, 0.25, 0.12, "content", "a pet")
	fails += _ok(sunk < -0.3 and g.shown().x > -0.05, "three noes leave it low, and two pets mend it (%.2f -> %.2f)" % [sunk, g.shown().x])
	# Left alone, the weather drifts the mood a little but never far.
	var w := CompanionFeelings.new(cfg["feelings"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var far := 0.0
	for i in 36000:   # an hour
		w.update(DT, {}, rng)
		far = maxf(far, w.mood.length())
	fails += _ok(far > 0.03 and far < 0.3, "an hour of nothing happening drifts the mood a little, never far (%.2f at most)" % far)
	return fails


static func _test_away_fades_and_rejoin_keeps(cfg: Dictionary) -> int:
	var fails := 0
	var a := _new(cfg)
	a.feel("reunion")
	a.feel("reunion")
	var saved: Dictionary = a.to_dict(1000.0)
	var m := a.mood
	var b := _new(cfg)
	b.load(saved, 1003.0)
	fails += _ok(b.mood.distance_to(m) < 0.01, "leaving and coming straight back keeps the mood")
	var c := _new(cfg)
	c.load(saved, 1000.0 + float(cfg["feelings"]["away_half_life"]))
	fails += _ok(absf(c.mood.x - m.x * 0.5) < 0.01, "half of it is gone after the away half-life")
	var d := _new(cfg)
	d.load(saved, 1000.0 + 86400.0)
	fails += _ok(d.mood.length() < 0.01, "a day later it starts fresh")
	fails += _ok(d.take_reunion() == 86400.0 and d.take_reunion() == 0.0, "and it knows how long you were gone, once")
	var e := _new(cfg)
	e.load(saved, 500.0)
	fails += _ok(e.mood.distance_to(m) < 0.01, "a clock that went backwards counts as no time (never a re-roll)")
	var g := _new(cfg)
	g.load("nonsense", 0.0)
	g.load({ "mood": [1, 2] }, 0.0)
	fails += _ok(g.mood == Vector3.ZERO, "a broken save is ignored")
	# Through the self, as the server keeps it.
	var before_clock: Callable = CompanionSelf.clock
	CompanionSelf.clock = func() -> float: return 5000.0
	var s := CompanionSelf.make_default(cfg)
	s.feelings.feel("reunion")
	var dict: Dictionary = s.to_dict()
	var kept := s.feelings.mood
	CompanionSelf.clock = func() -> float: return 5004.0
	var s2 := CompanionSelf.from_dict(dict, cfg)
	fails += _ok(dict.has("feelings") and s2.feelings.mood.distance_to(kept) < 0.01, "the mood is saved with the self and comes back with it")
	var json: Variant = JSON.parse_string(JSON.stringify(dict))
	fails += _ok(json is Dictionary and CompanionSelf.from_dict(json, cfg).feelings.mood.distance_to(kept) < 0.01, "and survives being sent as JSON")
	CompanionSelf.clock = before_clock
	return fails


static func _test_carriage(cfg: Dictionary) -> int:
	var fails := 0
	var cc: Dictionary = cfg["feelings"]["carriage"]
	var n: Dictionary = CompanionFeelings.carriage_of(0.0, 0.0, 0.0, cc)
	var neutral := true
	for k in ["pace", "follow", "range", "pause", "rest", "liveliness", "gait"]:
		neutral = neutral and float(n[k]) == 1.0
	fails += _ok(neutral and float(n["spring"]) == 0.0 and float(n["posture"]) == 0.0, "in its ordinary mood every scale is exactly 1 (it moves as it always did)")
	var glad: Dictionary = CompanionFeelings.carriage_of(0.5, 0.3, 0.0, cc)
	var low: Dictionary = CompanionFeelings.carriage_of(-0.3, 0.0, 0.0, cc)
	fails += _ok(float(glad["pace"]) > 1.0 and float(glad["spring"]) > 1.0 and float(glad["posture"]) > 0.0, "glad: it steps out, with a spring, a little taller")
	fails += _ok(float(low["pace"]) < 1.0 and float(low["spring"]) == 0.0 and float(low["posture"]) < 0.0 and float(low["liveliness"]) < 1.0, "low: slower, flatter, lower, stiller")
	fails += _ok(float(CompanionFeelings.carriage_of(1.0, 1.0, 1.0, cc)["spring"]) <= 3.0, "at its very gladdest, a spring in its step and not a bounce")
	var unsure: Dictionary = CompanionFeelings.carriage_of(0.0, 0.0, -0.3, cc)
	var sure: Dictionary = CompanionFeelings.carriage_of(0.0, 0.0, 0.3, cc)
	fails += _ok(float(unsure["follow"]) < 1.0 and float(unsure["range"]) < 1.0 and float(unsure["look_you"]) > float(n["look_you"]), "unsure: it keeps nearer, roams less, looks to you more")
	fails += _ok(float(sure["range"]) > 1.0 and float(sure["follow"]) >= 1.0, "sure of things: it ranges further")
	var wild: Dictionary = CompanionFeelings.carriage_of(-5.0, 9.0, -7.0, cc)
	fails += _ok(float(wild["pace"]) >= 0.8 and float(wild["follow"]) >= 0.6 and float(wild["range"]) >= 0.5, "numbers from anywhere (a friend's packet) stay in bounds")
	# The dead zone: the mood's small weather alone bends nothing.
	var f := _new(cfg)
	f.mood = Vector3(0.02, -0.02, 0.0)
	fails += _ok(f.shown() == Vector3.ZERO, "a mood within the dead zone shows as nothing")
	return fails


static func _test_security(cfg: Dictionary) -> int:
	var fails := 0
	var f := _new(cfg)
	f.settle(0.1, 0.0, 0.3)
	_run(f, 60.0, { "near": false, "bond": 1.0 })
	var apart := f.shown().z
	fails += _ok(apart < -0.15, "a minute apart from a bonded companion leaves it unsure (%.2f)" % apart)
	_run(f, 60.0, { "near": true, "bond": 1.0, "player_still": true })
	fails += _ok(f.shown().z > apart + 0.15, "and standing with you settles it again (%.2f)" % f.shown().z)
	var g := _new(cfg)
	g.settle(0.1, 0.0, 0.3)
	_run(g, 60.0, { "near": true, "bond": 1.0, "newness": 1.0 })
	var h := _new(cfg)
	h.settle(0.1, 0.0, 0.3)
	_run(h, 60.0, { "near": true, "bond": 1.0, "newness": 0.0 })
	fails += _ok(g.security < h.security - 0.1, "it is less sure of itself on new ground than on old")
	var d := _new(cfg)
	d.settle(0.1, 0.0, 0.3)
	_run(d, 60.0, { "near": true, "bond": 1.0, "guard": 1.0 })
	fails += _ok(d.security < h.security - 0.15 and d.security >= -0.5, "and in a dark place, mildly (never fear)")
	return fails


static func _ctx(cp: Vector2, pp: Vector2, extra: Dictionary = {}) -> Dictionary:
	var c := { "companion_pos": cp, "player_pos": pp, "player_velocity": Vector2.ZERO, "delta": DT, "events": [],
		"time": 0.0, "points_of_interest": [], "places": [], "others": [], "creatures": [] }
	for k in extra:
		c[k] = extra[k]
	return c


static func _bonded(cfg: Dictionary, seed_value: int = 4) -> CompanionBrain:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	s.met = true
	s.feelings.settle(0.1, 0.0, 0.3)
	return CompanionBrain.new(cfg, seed_value, s)


static func _test_reunion_and_up_again(cfg: Dictionary) -> int:
	var fails := 0
	var brain := _bonded(cfg)
	var s := brain.get_self()
	var cues: Array = []
	for i in 400:   # 40 s properly apart
		brain.update(_ctx(Vector2(600, 0), Vector2.ZERO))
	var low := s.feelings.shown().x
	for i in 30:
		cues.append_array(brain.update(_ctx(Vector2(40, 0), Vector2.ZERO))["reactions"])
	fails += _ok(cues.has("hop"), "after being apart, your coming back gets a hop")
	fails += _ok(s.feelings.shown().x > low + 0.2, "and it is gladder than it was (%.2f -> %.2f)" % [low, s.feelings.shown().x])
	# A quick turn-around is nothing.
	var b2 := _bonded(cfg)
	var cues2: Array = []
	for i in 20:
		b2.update(_ctx(Vector2(600, 0), Vector2.ZERO))
	for i in 30:
		cues2.append_array(b2.update(_ctx(Vector2(40, 0), Vector2.ZERO))["reactions"])
	fails += _ok(not cues2.has("hop") and b2.get_self().feelings.feeling != "glad", "two seconds apart is not a reunion")
	# Bigger for longer: a long sit, then you get up.
	var b3 := _bonded(cfg)
	for i in 3000:   # five minutes sat down
		b3.update(_ctx(Vector2(40, 0), Vector2.ZERO, { "player_busy": true }))
	var cues3: Array = b3.update(_ctx(Vector2(40, 0), Vector2.ZERO))["reactions"]
	fails += _ok(cues3.has("hop") and b3.get_self().feelings.feeling == "glad", "you getting up after a long sit is felt")
	var b4 := _bonded(cfg)
	for i in 100:
		b4.update(_ctx(Vector2(40, 0), Vector2.ZERO, { "player_busy": true }))
	b4.update(_ctx(Vector2(40, 0), Vector2.ZERO))
	fails += _ok(b4.get_self().feelings.feeling != "glad", "after ten seconds, it isn't")
	# Back from a long time away from the game.
	var b5 := _bonded(cfg)
	b5.get_self().feelings.load({ "mood": [0, 0, 0], "security": 0.3, "at": 0.0 }, 8.0 * 3600.0)
	var cues5: Array = b5.update(_ctx(Vector2(40, 0), Vector2.ZERO))["reactions"]
	fails += _ok(cues5.has("hop") and cues5.has("delight"), "after hours away, it is delighted to see you")
	var b6 := _bonded(cfg)
	b6.get_self().feelings.load({ "mood": [0, 0, 0], "security": 0.3, "at": 0.0 }, 30.0)
	fails += _ok(not (b6.update(_ctx(Vector2(40, 0), Vector2.ZERO))["reactions"] as Array).has("hop"), "after half a minute away (a portal, a re-join), nothing is made of it")
	return fails


static func _test_orders_are_untouched(cfg: Dictionary) -> int:
	var fails := 0
	# The same order, obeyed by a companion in the best and in the lowest mood: the same result.
	var speeds: Array = []
	var targets: Array = []
	for mood_x in [0.6, -0.35]:
		var brain := _bonded(cfg, 9)
		brain.get_self().feelings.mood = Vector3(mood_x, 0.0, -0.3)
		brain.update(_ctx(Vector2(300, 0), Vector2.ZERO))
		brain.issue_command("come", Vector2.ZERO)
		var intent: Dictionary = {}
		for i in 5:
			intent = brain.update(_ctx(Vector2(300, 0), Vector2.ZERO))
		fails += _ok(intent["behavior"] == "come", "called in a %s mood, it comes" % ("good" if mood_x > 0.0 else "low"))
		speeds.append(intent["desired_speed"])
		targets.append(intent["move_target"])
	fails += _ok(speeds[0] == speeds[1] and targets[0] == targets[1], "at the same pace, to the same place (its mood never touches an order)")
	# Its OWN walking pace does differ.
	var own: Array = []
	for mood_x in [0.6, -0.35]:
		var brain := _bonded(cfg, 9)
		brain.get_self().feelings.mood = Vector3(mood_x, 0.0, 0.0)
		var intent: Dictionary = {}
		for i in 3:
			intent = brain.update(_ctx(Vector2(0, 0), Vector2(70, 0)))
		own.append(float(intent["desired_speed"]))
	fails += _ok(own[0] > own[1] and own[1] > 0.0, "left to itself, it trails you a little quicker when glad than when low (%.0f vs %.0f)" % [own[0], own[1]])
	return fails


static func _test_off_changes_nothing(cfg: Dictionary) -> int:
	var fails := 0
	var off: Dictionary = cfg.duplicate(true)
	off["feelings"]["enabled"] = false
	var s := CompanionSelf.make_default(off)
	fails += _ok(s.mood_valence == 0.0 and s.mood_arousal == 0.0, "off: a new companion's feelings start at nothing, as before")
	s.feelings.feel("reunion")
	s.pet(off)
	fails += _ok(s.feelings.mood == Vector3.ZERO and s.feelings.feeling == "" and s.mood_valence == float(off["pet"]["valence"]), "off: a pet is the old spike and nothing more")
	var c := s.feelings.carriage()
	fails += _ok(float(c["pace"]) == 1.0 and float(c["follow"]) == 1.0 and float(c["range"]) == 1.0, "off: nothing bends how it carries itself")
	fails += _ok(s.feelings.form_lean().is_empty() and s.feelings.shown() == Vector3.ZERO, "off: nothing leans its shape")
	return fails


static func _test_glad_enough_to_frisk(cfg: Dictionary) -> int:
	var fails := 0
	var brain := _bonded(cfg, 11)
	var s := brain.get_self()
	for i in 5:
		brain.update(_ctx(Vector2(60, 0), Vector2.ZERO))
	fails += _ok(s.needs.play < 0.5, "(its play need has not built)")
	s.feelings.feel("reunion", { "expected": 0.1 })
	fails += _ok(s.feelings.wants_frisk(), "a strong gladness wants running off")
	var frisked := false
	for i in 30:
		if brain.update(_ctx(Vector2(60, 0), Vector2.ZERO))["behavior"] == "frisk":
			frisked = true
	fails += _ok(frisked and not s.feelings.wants_frisk(), "and it dashes round you: an act with a reason, not a timer")
	return fails
