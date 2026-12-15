class_name TestPlayerModel
## Tests for M-3, A MODEL OF YOU (PlayerModel, and its wiring in the self, the brain and the wants).
##
## Pins the design: how you seem is read from how you move, and bends only what the companion does
## by itself; what you noticed is kept apart from what it noticed, and a thing you walked past is
## the one worth showing you; your tastes favour the kind of thing you go to; it learns which of
## its own behaviours you answer warmly, within a narrow band; the tastes and likings are saved;
## an order is untouched; and with the block off, nothing changes at all.

const DT := 0.1


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestPlayerModel")
	fails += _test_seems(cfg)
	fails += _test_manner(cfg)
	fails += _test_noticed(cfg)
	fails += _test_tastes(cfg)
	fails += _test_likes(cfg)
	fails += _test_show_picks_what_you_passed(cfg)
	fails += _test_saved(cfg)
	fails += _test_brain_learns(cfg)
	fails += _test_off(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _new(cfg: Dictionary) -> PlayerModel:
	return PlayerModel.new(cfg["you"])


# Walk `m` for `seconds`: `vel` each frame comes from the callable (time -> Vector2).
static func _move(m: PlayerModel, seconds: float, vel: Callable, extra: Dictionary = {}) -> void:
	var t := 0.0
	while t < seconds:
		var v: Vector2 = vel.call(t)
		var facts := { "speed": v.length(), "velocity": v, "busy": false, "taps": 0 }
		facts.merge(extra, true)
		m.update(DT, facts)
		t += DT


static func _test_seems(cfg: Dictionary) -> int:
	var fails := 0
	var m := _new(cfg)
	_move(m, 14.0, func(_t): return Vector2(118, 0))
	fails += _ok(m.seems == "hurried", "a long straight walk at full pace reads as hurried (got %s)" % m.seems)
	fails += _ok(m.stir() > 0.5, "and that is stirring")

	m = _new(cfg)
	_move(m, 6.0, func(_t): return Vector2.ZERO)
	fails += _ok(m.seems == "idle", "standing about reads as idle (got %s)" % m.seems)
	_move(m, 25.0, func(_t): return Vector2.ZERO)
	fails += _ok(m.seems == "settled", "standing a long while reads as settled (got %s)" % m.seems)
	fails += _ok(m.stir() < -0.5, "and that is calming")

	m = _new(cfg)
	_move(m, 0.2, func(_t): return Vector2.ZERO, { "busy": true })
	fails += _ok(m.seems == "settled", "sitting down is believed at once")

	m = _new(cfg)
	_move(m, 8.0, func(_t): return Vector2(50, 0))
	fails += _ok(m.seems == "ambling", "a slow walk reads as ambling (got %s)" % m.seems)

	# Circling and stopping and starting, with nothing tapped.
	m = _new(cfg)
	_move(m, 16.0, func(t): return Vector2.from_angle(t * 2.2) * 110.0 if fmod(t, 2.0) < 1.4 else Vector2.ZERO)
	fails += _ok(m.seems == "restless", "circling and dithering reads as restless (got %s, %.2f)" % [m.seems, m.restless])

	# Walking a bit, tapping things.
	m = _new(cfg)
	var t := 0.0
	while t < 12.0:
		var v := Vector2(100, 0) if fmod(t, 4.0) < 2.5 else Vector2.ZERO
		m.update(DT, { "speed": v.length(), "velocity": v, "taps": 1 if absf(fmod(t, 4.0) - 3.0) < DT * 0.5 else 0 })
		t += DT
	fails += _ok(m.seems == "exploring", "walking about tapping things reads as exploring (got %s)" % m.seems)

	# One about-face is not dithering.
	m = _new(cfg)
	_move(m, 6.0, func(t): return Vector2(118, 0) if t < 3.0 else Vector2(-118, 0))
	fails += _ok(m.seems == "walking", "one about-face is just walking (got %s)" % m.seems)
	return fails


static func _test_manner(cfg: Dictionary) -> int:
	var fails := 0
	var m := _new(cfg)
	fails += _ok(m.manner("range") == 1.0 and m.manner("ask") == 1.0 and m.manner("pace") == 1.0, "plain walking changes nothing")
	_move(m, 20.0, func(_t): return Vector2(118, 0))
	fails += _ok(m.manner("range") < 0.7, "when you hurry it roams less")
	fails += _ok(m.manner("ask") < 0.1, "and doesn't ask you along")
	_move(m, 14.0, func(_t): return Vector2.ZERO)
	fails += _ok(m.manner("ask") > 0.9 and m.manner("range") > 0.9, "and that eases off once you stop (ask %.2f)" % m.manner("ask"))
	_move(m, 30.0, func(_t): return Vector2.ZERO)
	fails += _ok(m.manner("rest") < 0.6, "when you settle it lies down by you sooner")
	return fails


static func _test_noticed(cfg: Dictionary) -> int:
	var fails := 0
	var m := _new(cfg)
	var rock := { "id": "examine:rock", "kind": "examine", "pos": Vector2(300, 0), "tags": ["stone"] }
	var bell := { "id": "examine:bell", "kind": "examine", "pos": Vector2(900, 0), "tags": ["sound"] }
	var places := [rock, bell]
	# Walk straight past the rock; stop by the bell.
	var x := 0.0
	var lingered: Array = []
	while x < 880.0:
		lingered.append_array(m.observe(0.2, Vector2(x, 40), 118.0, places))
		x += 118.0 * 0.2
	fails += _ok(m.passed("examine:rock"), "a thing you came close to and walked on from is one you walked past")
	fails += _ok(not m.you_noticed("examine:rock"), "and it has not had your attention")
	fails += _ok(lingered.is_empty(), "walking by is not lingering")
	for i in 12:
		lingered.append_array(m.observe(0.2, Vector2(880, 40), 0.0, places))
	fails += _ok(m.you_noticed("examine:bell") and not m.passed("examine:bell"), "a thing you stopped by has had your attention")
	fails += _ok(lingered.size() == 1 and String(lingered[0]["id"]) == "examine:bell", "and that is reported once, as lingering")
	fails += _ok(m.regard("examine:rock") > 1.5 and m.regard("examine:bell") == 1.0, "the one you walked past is worth showing")
	var before := m.regard("examine:rock")
	m.it_saw("examine:rock")
	fails += _ok(m.it_noticed("examine:rock") and m.regard("examine:rock") > before, "more so if its own eyes went to it")
	fails += _ok(not m.you_noticed("examine:rock"), "what it noticed is kept apart from what you noticed")
	m.attended("examine:rock")
	fails += _ok(not m.passed("examine:rock") and m.regard("examine:rock") == 1.0, "once you go to it, it is no longer something you missed")
	m.arrive()
	fails += _ok(not m.you_noticed("examine:bell"), "what was noticed is per visit")
	return fails


static func _test_tastes(cfg: Dictionary) -> int:
	var fails := 0
	var m := _new(cfg)
	fails += _ok(m.taste(["flower"]) == 1.0, "with nothing seen of you, every kind of thing is the same")
	m.liked(["flower"], 1.0)
	fails += _ok(m.taste(["flower"]) == 1.0, "one visit is not a taste")
	for i in 8:
		m.liked(["flower", "fragrant"], 1.0)
	m.liked(["stone"], 1.0)
	fails += _ok(m.taste(["flower"]) > 1.15, "the kind of thing you keep going to counts for more (%.2f)" % m.taste(["flower"]))
	fails += _ok(m.taste(["stone"]) < 1.0, "the kind you rarely go to for less (%.2f)" % m.taste(["stone"]))
	fails += _ok(m.taste(["made"]) < 1.0 and m.taste(["made"]) >= float(cfg["you"]["tastes"]["low"]), "a kind you never go to, less, within the band")
	fails += _ok(m.taste([]) == 1.0, "a thing with no tags is neutral")
	for i in 200:
		m.liked(["flower"], 1.0)
	fails += _ok(m.taste(["flower"]) <= float(cfg["you"]["tastes"]["high"]) + 0.0001, "and never past the band")
	return fails


static func _test_likes(cfg: Dictionary) -> int:
	var fails := 0
	var m := _new(cfg)
	fails += _ok(m.liking("show") == 1.0 and m.liking("frisk") == 1.0, "nothing learned, nothing changed")
	for i in 30:
		m.answer("show", -1.0)
	var band: Array = cfg["you"]["likes"]["bands"]["show"]
	fails += _ok(m.liking("show") < 0.5 and m.liking("show") >= float(band[0]) - 0.0001, "always turned down, it offers much less, never nothing (%.2f)" % m.liking("show"))
	fails += _ok(m.liking("frisk") == 1.0, "and that is about that behaviour alone")
	for i in 30:
		m.answer("frisk", 1.0)
	var dflt: Array = cfg["you"]["likes"]["band"]
	fails += _ok(m.liking("frisk") > 1.2 and m.liking("frisk") <= float(dflt[1]) + 0.0001, "always answered warmly, a little more, within the band (%.2f)" % m.liking("frisk"))
	for i in 6:
		m.answer("show", 1.0)
	fails += _ok(m.liking("show") > 0.8, "a few yeses bring it back (%.2f)" % m.liking("show"))
	var w := m.weight("frisk")
	m.arrive()
	fails += _ok(m.weight("frisk") < w and m.weight("frisk") > w * 0.9, "what it learned fades only slowly")
	return fails


static func _test_show_picks_what_you_passed(cfg: Dictionary) -> int:
	var fails := 0
	var m := _new(cfg)
	var w := CompanionWants.new(cfg["wants"])
	var things := [
		{ "id": "examine:a", "kind": "examine", "pos": Vector2(300, 0), "tags": ["stone"] },
		{ "id": "examine:b", "kind": "examine", "pos": Vector2(-300, 0), "tags": ["flower"] },
	]
	var known := func(_id): return false
	var plain: Array = w.candidates(Vector2.ZERO, things, known, [])
	fails += _ok(plain.size() == 2 and float(plain[0]["weight"]) == float(plain[1]["weight"]), "without the model, two new things are equal")
	# You walked past a.
	m.observe(0.2, Vector2(300, 30), 118.0, things)
	m.observe(0.2, Vector2(700, 30), 118.0, things)
	var c: Array = w.candidates(Vector2.ZERO, things, known, [], m.regard, m.taste)
	var wa := 0.0
	var wb := 0.0
	var why := ""
	for e in c:
		if String(e["id"]) == "examine:a":
			wa = float(e["weight"])
			why = String(e["why"])
		else:
			wb = float(e["weight"])
	fails += _ok(wa > wb * 1.8 and why == "saw you pass", "the one you walked past is the likelier to be shown, and it knows why")
	for i in 10:
		m.liked(["flower"], 1.0)
	c = w.candidates(Vector2.ZERO, things, known, [], m.regard, m.taste)
	var wb2 := 0.0
	for e in c:
		if String(e["id"]) == "examine:b":
			wb2 = float(e["weight"])
	fails += _ok(wb2 > wb * 1.15, "and the kind of thing you like counts for more")
	return fails


static func _test_saved(cfg: Dictionary) -> int:
	var fails := 0
	var s := CompanionSelf.make_default(cfg)
	for i in 6:
		s.you.liked(["water"], 1.0)
	s.you.answer("show", -1.0)
	s.you.observe(0.2, Vector2.ZERO, 0.0, [{ "id": "examine:x", "kind": "examine", "pos": Vector2.ZERO }])
	var d := s.to_dict()
	var back := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(d)), cfg)
	fails += _ok(absf(back.you.taste(["water"]) - s.you.taste(["water"])) < 0.01 and back.you.taste(["water"]) > 1.0, "its sense of your tastes is saved")
	fails += _ok(absf(back.you.weight("show") - s.you.weight("show")) < 0.01, "and what you answer warmly")
	fails += _ok(not (d["you"] as Dictionary).has("places"), "what you noticed this visit is not")
	var old := d.duplicate(true)
	old.erase("you")
	var from_old := CompanionSelf.from_dict(old, cfg)
	fails += _ok(from_old.you.enabled() and from_old.you.taste(["water"]) == 1.0, "a save from before starts knowing nothing of you")
	var junk := d.duplicate(true)
	junk["you"] = { "tastes": "no", "likes": { "show": "x", "frisk": 9 } }
	var from_junk := CompanionSelf.from_dict(junk, cfg)
	fails += _ok(from_junk.you.weight("show") == 0.0 and from_junk.you.weight("frisk") == 1.0, "junk is ignored or clamped")
	return fails


static func _ctx(cp: Vector2, pp: Vector2, extra: Dictionary = {}) -> Dictionary:
	var c := { "companion_pos": cp, "player_pos": pp, "player_velocity": Vector2.ZERO, "delta": DT, "events": [],
		"time": 0.0, "points_of_interest": [], "poi_meta": [], "places": [] }
	c.merge(extra, true)
	return c


static func _test_brain_learns(cfg: Dictionary) -> int:
	var fails := 0
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	s.met = true
	var brain := CompanionBrain.new(cfg, 6, s)
	brain.arrive("w")
	var places := [{ "id": "examine:well", "kind": "examine", "pos": Vector2(60, 0), "tags": ["water"] }]
	# You stand by the well, then examine it.
	for i in 30:
		brain.update(_ctx(Vector2(20, 20), Vector2.ZERO, { "places": places }))
	fails += _ok(s.you.you_noticed("examine:well"), "through the brain: a place you stand by has had your attention")
	for i in 5:
		brain.note_player_event("examine:well")
		brain.note_player_event("examine:other")
	fails += _ok(s.you.taste(["water"]) > 1.0, "and going to a thing teaches it your taste (%.2f)" % s.you.taste(["water"]))
	fails += _ok(String(brain.debug_state().get("you", {}).get("seems", "")) != "", "the readout says how you seem")

	# A Call that answers a want is a no to that want; an order still does exactly what it did.
	s.wants._open("show", "ask")
	s.wants.dest = Vector2(400, 0)
	s.wants.dest_id = "examine:far"
	brain.update(_ctx(Vector2(20, 20), Vector2.ZERO))
	brain.issue_command("come")
	brain.update(_ctx(Vector2(20, 20), Vector2.ZERO))
	fails += _ok(s.you.weight("show") < 0.0, "a Call while it asks you along is a no to asking")

	# How you seem leans on its mood by temperament: a lively one is carried along, a calm one isn't.
	var lively := CompanionSelf.make_default(cfg)
	for d in [lively.traits, lively.identity, lively.birth]:
		d["energy"] = 1.0
	var calm := CompanionSelf.make_default(cfg)
	for d in [calm.traits, calm.identity, calm.birth]:
		d["energy"] = 0.25
	var bl := CompanionBrain.new(cfg, 7, lively)
	var bc := CompanionBrain.new(cfg, 7, calm)
	bl.arrive("w")
	bc.arrive("w")
	var pp := Vector2.ZERO
	for i in 1500:
		pp += Vector2(118, 0) * DT
		var ctx := _ctx(pp + Vector2(-30, 0), pp, { "player_velocity": Vector2(118, 0) })
		bl.update(ctx)
		bc.update(ctx.duplicate())
	fails += _ok(lively.you.seems == "hurried", "you hurrying is seen (got %s)" % lively.you.seems)
	fails += _ok(lively.feelings.mood.y > calm.feelings.mood.y + 0.01, "a lively companion is stirred by your hurry more than a calm one (%.3f vs %.3f)" % [lively.feelings.mood.y, calm.feelings.mood.y])
	return fails


static func _test_off(cfg: Dictionary) -> int:
	var fails := 0
	var off: Dictionary = cfg.duplicate(true)
	off["you"]["enabled"] = false
	var s := CompanionSelf.make_default(off)
	var m := s.you
	_move(m, 20.0, func(_t): return Vector2(118, 0))
	m.liked(["flower"], 5.0)
	m.answer("show", -1.0)
	fails += _ok(m.manner("range") == 1.0 and m.stir() == 0.0 and m.taste(["flower"]) == 1.0 and m.liking("show") == 1.0 and m.regard("x") == 1.0,
		"with the block off, every scale is exactly 1")
	var brain := CompanionBrain.new(off, 3, s)
	brain.arrive("w")
	brain.update(_ctx(Vector2(20, 0), Vector2.ZERO))
	fails += _ok((brain.debug_state().get("you", {}) as Dictionary).is_empty(), "and the brain keeps no model")
	return fails
