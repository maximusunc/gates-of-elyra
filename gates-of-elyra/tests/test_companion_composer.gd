class_name TestCompanionComposer
## Tests for M-4, COMPOSED BEHAVIOUR (CompanionComposer, ComposeAction and the brain's wiring).
##
## Pins the design: nobody writes the chains, they come out of a search over small pieces; a chain
## always ends on something (never on a walk, a call or a wait); what is pressing decides what it
## does; the mood changes which pieces it likes and is exactly neutral in its ordinary mood; it only
## calls you over when it thinks you'd come; a chain is dropped for an order or when you walk on;
## it never starts for someone in a hurry or a fresh companion; and with the block off nothing changes.

const DT := 0.1


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestCompanionComposer")
	fails += _test_pieces(cfg)
	fails += _test_plan(cfg)
	fails += _test_mood(cfg)
	fails += _test_consider(cfg)
	fails += _test_doing(cfg)
	fails += _test_brain(cfg)
	fails += _test_brain_lets_go(cfg)
	fails += _test_off(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _targets() -> Array:
	return [
		{ "id": "you", "kind": "you", "pos": Vector2.ZERO, "appeal": 1.0, "new": 1.0, "by_you": true },
		{ "id": "examine:well", "kind": "thing", "pos": Vector2(200, 0), "appeal": 1.2, "new": 1.0, "by_you": false },
		{ "id": "examine:post", "kind": "thing", "pos": Vector2(60, 30), "appeal": 1.0, "new": 1.0, "by_you": true },
		{ "id": "a:1", "kind": "creature", "pos": Vector2(-90, 40), "appeal": 1.0, "new": 1.0, "by_you": true },
		{ "id": "warm:1,1", "kind": "place", "pos": Vector2(40, -120), "appeal": 1.2, "new": 1.0, "by_you": false },
	]


static func _facts(needs: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var n := { "curiosity": 0.2, "closeness": 0.2, "play": 0.2, "energy": 0.9 }
	for k in needs:
		n[k] = needs[k]
	var f := { "pos": Vector2(30, 0), "with_you": true, "needs": n, "targets": _targets(), "walk": 64.0, "come": 0.5,
		"lift": Vector3.ZERO, "roll": 0.0, "roll_b": 0.0, "chance": 1.0 }
	for k in extra:
		f[k] = extra[k]
	return f


static func _text(chain: Array) -> String:
	var parts: Array = []
	for s in chain:
		parts.append("%s %s" % [s["piece"], s["target"]])
	return ", ".join(PackedStringArray(parts))


static func _has(chain: Array, piece: String) -> bool:
	for s in chain:
		if String(s["piece"]) == piece:
			return true
	return false


static func _test_pieces(_cfg: Dictionary) -> int:
	var fails := 0
	var t := _targets()
	var here := { "at": "you", "with_you": true, "called": false, "needs": {}, "did": {}, "pos": Vector2.ZERO }
	fails += _ok(not CompanionComposer.can("sniff", t[1], here), "it can't sniff a thing it isn't at")
	fails += _ok(CompanionComposer.can("go_to", t[1], here) and not CompanionComposer.can("go_to", t[0], here), "it can go to where it isn't")
	var there := { "at": "examine:well", "with_you": false, "called": false, "needs": {}, "did": {}, "pos": Vector2(200, 0) }
	fails += _ok(CompanionComposer.can("sniff", t[1], there) and CompanionComposer.can("call", t[1], there), "at a thing away from you it can sniff it, or call you")
	fails += _ok(not CompanionComposer.can("show", t[1], there) and not CompanionComposer.can("wait", t[1], there), "it can't show you a thing until you're there, or wait before calling")
	there["called"] = true
	fails += _ok(CompanionComposer.can("wait", t[1], there), "having called, it can wait")
	fails += _ok(CompanionComposer.can("lie_down", t[0], here) and not CompanionComposer.can("lie_down", t[1], there), "it lies down by you or at a place it knows, not at any old thing")
	here["did"] = { "circle:you": true }
	fails += _ok(not CompanionComposer.can("circle", t[0], here), "it doesn't do the same piece twice in a chain")
	return fails


static func _test_plan(cfg: Dictionary) -> int:
	var fails := 0
	var c := CompanionComposer.new(cfg["compose"])
	var min_score := float(cfg["compose"]["min_score"])
	var calm := c.plan(_facts({}))
	fails += _ok(calm.is_empty() or float(calm[0]["score"]) < min_score, "with nothing pressing, nothing is worth doing")
	var curious := c.plan(_facts({ "curiosity": 0.9 }))
	var ends_ok := true
	var long_ok := true
	for f in curious:
		var last := String(f["chain"][-1]["piece"])
		ends_ok = ends_ok and last != "go_to" and last != "call" and last != "wait"
		long_ok = long_ok and (f["chain"] as Array).size() >= int(cfg["compose"]["min_steps"]) and (f["chain"] as Array).size() <= int(cfg["compose"]["max_steps"])
	fails += _ok(not curious.is_empty() and float(curious[0]["score"]) >= min_score, "curious: there is something worth doing (%s)" % (_text(curious[0]["chain"]) if not curious.is_empty() else "-"))
	fails += _ok(ends_ok, "every chain ends on something, never a walk, a call or a wait")
	fails += _ok(long_ok, "every chain is two or three pieces")
	var does_ok := true
	for f in curious:
		var looks := 0
		for st in f["chain"]:
			looks += 1 if String(st["piece"]) == "look_at" else 0
		does_ok = does_ok and looks <= 1 and (_has(f["chain"], "sniff") or _has(f["chain"], "circle") or _has(f["chain"], "show") or _has(f["chain"], "lie_down"))
	fails += _ok(does_ok, "every chain does something, with one look at most")
	var about_thing := not curious.is_empty() and String(curious[0]["chain"][-1]["target"]) != "you"
	fails += _ok(about_thing, "curious: it is about a thing, not you")
	var playful := c.plan(_facts({ "play": 0.9 }))
	fails += _ok(not playful.is_empty() and _has(playful[0]["chain"], "circle"), "playful: there's a loop in it (%s)" % (_text(playful[0]["chain"]) if not playful.is_empty() else "-"))
	var tired := c.plan(_facts({ "energy": 0.1 }))
	fails += _ok(not tired.is_empty() and String(tired[0]["chain"][-1]["piece"]) == "lie_down", "tired: it ends lying down (%s)" % (_text(tired[0]["chain"]) if not tired.is_empty() else "-"))
	# Different moments give different chains: nobody wrote them.
	var kinds := {}
	for f in [curious, playful, tired]:
		if not f.is_empty():
			kinds[_text(f[0]["chain"])] = true
	fails += _ok(kinds.size() == 3, "three moments, three different chains")
	# Calling you over is only planned when it thinks you'd come.
	var far := _targets().slice(0, 2)
	var sure := c.plan(_facts({ "curiosity": 0.9 }, { "targets": far, "come": 0.9 }))
	var unsure := c.plan(_facts({ "curiosity": 0.9 }, { "targets": far, "come": 0.1 }))
	var show_sure := false
	for f in sure:
		show_sure = show_sure or _has(f["chain"], "show")
	var show_unsure := false
	for f in unsure:
		show_unsure = show_unsure or _has(f["chain"], "show")
	fails += _ok(not show_unsure, "sure you won't come, it plans nothing that needs you there")
	# (Three pieces is too short for go, call, wait, show; so a show only comes of a thing by you.)
	var near := c.plan(_facts({ "curiosity": 0.9 }, { "targets": [_targets()[0], _targets()[2]] }))
	var show_near := false
	for f in near:
		show_near = show_near or _has(f["chain"], "show")
	fails += _ok(show_near or show_sure, "it can show you a thing")
	# A thing it has been to already this visit is worth less.
	var stale := _targets()
	stale[1]["new"] = 0.25
	stale[2]["new"] = 0.25
	var again := c.plan(_facts({ "curiosity": 0.9 }, { "targets": stale }))
	fails += _ok(again.is_empty() or float(again[0]["score"]) < float(curious[0]["score"]), "what it has already looked at is worth less")
	return fails


static func _test_mood(cfg: Dictionary) -> int:
	var fails := 0
	var c := CompanionComposer.new(cfg["compose"])
	var neutral := c.weights(Vector3.ZERO)
	var all_one := true
	for k in neutral:
		all_one = all_one and float(neutral[k]) == 1.0
	fails += _ok(all_one, "in its ordinary mood every piece is liked exactly as much (all 1)")
	var lively := c.weights(Vector3(0.5, 0.8, 0.0))
	var low := c.weights(Vector3(-0.5, -0.8, 0.0))
	fails += _ok(float(lively["circle"]) > 1.0 and float(lively["lie_down"]) < 1.0, "lively: it likes a loop more and lying down less")
	fails += _ok(float(low["lie_down"]) > 1.0 and float(low["circle"]) < 1.0, "low and slow: the other way round")
	var bounded := true
	for k in lively:
		bounded = bounded and float(lively[k]) >= float(cfg["compose"]["weight_low"]) and float(lively[k]) <= float(cfg["compose"]["weight_high"])
	fails += _ok(bounded, "the mood's pull is bounded")
	# The same moment, two moods: what it does differs.
	var needs := { "play": 0.6, "energy": 0.45, "curiosity": 0.3 }
	var a := c.plan(_facts(needs, { "lift": Vector3(0.6, 0.9, 0.0) }))
	var b := c.plan(_facts(needs, { "lift": Vector3(-0.6, -0.9, 0.0) }))
	fails += _ok(not a.is_empty() and not b.is_empty() and _text(a[0]["chain"]) != _text(b[0]["chain"]),
		"the same moment in two moods gives two chains (%s / %s)" % [_text(a[0]["chain"]) if not a.is_empty() else "-", _text(b[0]["chain"]) if not b.is_empty() else "-"])
	return fails


static func _wait_out(c: CompanionComposer, seconds: float) -> void:
	for i in int(seconds / DT):
		c.tick(DT)


static func _test_consider(cfg: Dictionary) -> int:
	var fails := 0
	var c := CompanionComposer.new(cfg["compose"])
	fails += _ok(not c.consider(_facts({ "curiosity": 0.9 })), "it does nothing in the first moments somewhere")
	_wait_out(c, float(cfg["compose"]["first_after"]) + 1.0)
	fails += _ok(not c.consider(_facts({ "curiosity": 0.9 }, { "roll": 0.99, "chance": 0.5 })), "and not every time it could")
	_wait_out(c, 30.0)
	fails += _ok(not c.consider(_facts({})), "nothing pressing: it doesn't start anything")
	_wait_out(c, 30.0)
	fails += _ok(c.consider(_facts({ "curiosity": 0.9 })) and c.active(), "something pressing: it starts a chain")
	c.drop("test")
	fails += _ok(not c.active() and not c.consider(_facts({ "curiosity": 0.9 })), "after one it leaves it a while")
	_wait_out(c, float(cfg["compose"]["cooldown"]) + 1.0)
	fails += _ok(c.consider(_facts({ "curiosity": 0.9 })), "and then may again")
	var off_cfg: Dictionary = (cfg["compose"] as Dictionary).duplicate(true)
	off_cfg["enabled"] = false
	var off := CompanionComposer.new(off_cfg)
	_wait_out(off, 60.0)
	fails += _ok(not off.consider(_facts({ "curiosity": 0.9 })), "enabled false: never")
	return fails


# Run the chain it has, the body walking where it is told. `player` is a Callable(t, companion) -> Vector2.
static func _do(c: CompanionComposer, start: Vector2, player: Callable, seconds: float) -> Dictionary:
	var pos := start
	var res := { "pieces": [], "behaviors": {}, "cues": {}, "time": 0.0 }
	for i in int(seconds / DT):
		if not c.active():
			break
		var pp: Vector2 = player.call(i * DT, pos)
		var out := c.act({ "delta": DT, "companion_pos": pos, "player_pos": pp, "walk_speed": 64.0, "run_speed": 120.0, "where": {} })
		if String(out["piece"]) != "" and ((res["pieces"] as Array).is_empty() or String(res["pieces"][-1]) != String(out["piece"])):
			res["pieces"].append(String(out["piece"]))
		res["behaviors"][String(out["behavior"])] = true
		for r in out["reactions"]:
			res["cues"][String(r)] = int((res["cues"] as Dictionary).get(String(r), 0)) + 1
		var to: Vector2 = out["move_target"] - pos
		var step := float(out["speed"]) * DT
		pos = out["move_target"] if to.length() <= step else pos + to.normalized() * step
		res["time"] = (i + 1) * DT
	res["pos"] = pos
	return res


static func _started(cfg: Dictionary, chain: Array) -> CompanionComposer:
	var c := CompanionComposer.new(cfg["compose"])
	_wait_out(c, 60.0)
	c.consider(_facts({ "curiosity": 0.9 }))
	c.chain = chain
	c.step = 0
	return c


static func _test_doing(cfg: Dictionary) -> int:
	var fails := 0
	var still := func(_t, _p): return Vector2.ZERO
	var c := _started(cfg, [{ "piece": "go_to", "target": "examine:well" }, { "piece": "sniff", "target": "examine:well" }])
	var r := _do(c, Vector2(30, 0), still, 40.0)
	fails += _ok(not c.active() and (r["pos"] as Vector2).distance_to(Vector2(200, 0)) <= 30.0, "go and sniff: it ends up at the thing (%.0f px off, %.1f s)" % [(r["pos"] as Vector2).distance_to(Vector2(200, 0)), float(r["time"])])
	fails += _ok((r["cues"] as Dictionary).has("perk"), "its ears go up at it")
	fails += _ok(c.take_done().size() == 2 and c.freshness("examine:well") < 1.0, "both pieces are done, and the thing is less new to it now")
	fails += _ok(String(c.snapshot()["last"]) == "done", "it says it finished")

	c = _started(cfg, [{ "piece": "go_to", "target": "you" }, { "piece": "circle", "target": "you" }, { "piece": "lie_down", "target": "you" }])
	r = _do(c, Vector2(150, 0), still, 60.0)
	fails += _ok(not c.active() and (r["behaviors"] as Dictionary).has("at_rest") and (r["cues"] as Dictionary).has("hop"),
		"come, circle you, lie down: a loop, a hop, then it lies by you (%.1f s)" % float(r["time"]))
	fails += _ok((r["pos"] as Vector2).length() <= 80.0, "and it is beside you")

	# It calls; you come.
	var chain := [{ "piece": "go_to", "target": "examine:well" }, { "piece": "call", "target": "examine:well" },
		{ "piece": "wait", "target": "examine:well" }, { "piece": "show", "target": "examine:well" }]
	c = _started(cfg, chain)
	var comes := func(t, _p): return Vector2(minf(t * 60.0, 180.0), 0)
	r = _do(c, Vector2(30, 0), comes, 60.0)
	fails += _ok(c.came == 1 and (r["pieces"] as Array).has("show") and (r["cues"] as Dictionary).has("delight"), "it calls, you come, it shows you")
	c = _started(cfg, chain)
	r = _do(c, Vector2(30, 0), still, 60.0)
	fails += _ok(c.came == -1 and not c.active() and not (r["pieces"] as Array).has("show") and not (r["cues"] as Dictionary).has("sigh"),
		"it calls, you don't: it lets it go with no fuss")

	# A target that has gone.
	c = _started(cfg, [{ "piece": "go_to", "target": "examine:gone" }, { "piece": "sniff", "target": "examine:gone" }])
	_do(c, Vector2(30, 0), still, 5.0)
	fails += _ok(not c.active(), "a thing that isn't there any more: dropped")
	c = _started(cfg, [{ "piece": "go_to", "target": "you" }, { "piece": "lie_down", "target": "you" }])
	c.arrive()
	fails += _ok(not c.active() and c.freshness("examine:well") == 1.0, "a new world: nothing carried over")
	return fails


# ── through the brain ──

static func _places() -> Array:
	return [
		{ "id": "examine:well", "kind": "examine", "pos": Vector2(150, 20), "tags": ["water"] },
		{ "id": "examine:post", "kind": "examine", "pos": Vector2(-120, 60), "tags": ["sign"] },
		{ "id": "sit:bench", "kind": "sit", "pos": Vector2(40, 140), "tags": ["rest"] },
	]


static func _ctx(pos: Vector2, player: Vector2, vel: Vector2, t: float, extra: Dictionary = {}) -> Dictionary:
	var c := { "companion_pos": pos, "player_pos": player, "player_velocity": vel, "delta": DT, "events": [],
		"time": t, "points_of_interest": [], "poi_meta": [], "current_area": "", "places": _places(), "others": [], "creatures": [] }
	for k in extra:
		c[k] = extra[k]
	return c


static func _brain(cfg: Dictionary, seed_value: int, bond: float) -> CompanionBrain:
	var s := CompanionSelf.make_default(cfg)
	s.bond = bond
	s.met = true
	var brain := CompanionBrain.new(cfg, seed_value, s)
	brain.arrive("vale")
	return brain


# Stand about. `walk_from`: from that second the player walks off east. `order_at`: a Call then.
static func _live(brain: CompanionBrain, seconds: float, walk_from := -1.0, order_at := -1.0, stop_on_chain := false) -> Dictionary:
	var pos := Vector2(40, 0)
	var player := Vector2.ZERO
	var comp := brain.get_self().composer
	var res := { "chains": {}, "count": 0, "active_time": 0.0, "max_dist": 0.0, "t": 0.0 }
	var was := false
	for i in int(seconds / DT):
		var t := i * DT
		var vel := Vector2(90, 0) if walk_from >= 0.0 and t >= walk_from else Vector2.ZERO
		player += vel * DT
		if order_at >= 0.0 and absf(t - order_at) < DT * 0.5:
			brain.issue_command("come")
		var intent: Dictionary = brain.update(_ctx(pos, player, vel, t))
		var to: Vector2 = intent["move_target"] - pos
		var step := float(intent["desired_speed"]) * DT
		pos = intent["move_target"] if to.length() <= step else pos + to.normalized() * step
		if comp.active():
			res["active_time"] = float(res["active_time"]) + DT
			res["max_dist"] = maxf(float(res["max_dist"]), pos.distance_to(player))
			if not was:
				res["count"] = int(res["count"]) + 1
				res["chains"][_text(comp.chain)] = true
				if stop_on_chain:
					res["t"] = t
					return res
		was = comp.active()
		res["t"] = t
	return res


static func _test_brain(cfg: Dictionary) -> int:
	var fails := 0
	var chains := {}
	var count := 0
	var active := 0.0
	var far := 0.0
	for sd in [41, 42, 43, 44]:
		var r := _live(_brain(cfg, sd, 1.0), 600.0)
		count += int(r["count"])
		active += float(r["active_time"])
		far = maxf(far, float(r["max_dist"]))
		for k in r["chains"]:
			chains[k] = true
	print("        (4 x 10 min stood about: %d chains, %d different, %.0f%% of the time)" % [count, chains.size(), active / 2400.0 * 100.0])
	for k in chains:
		print("          ", k)
	fails += _ok(count >= 4, "stood about with a bonded companion, it does things of its own (%d)" % count)
	fails += _ok(chains.size() >= 3, "and not the same thing each time (%d different)" % chains.size())
	fails += _ok(active / 2400.0 < 0.5, "but most of the time it is just with you (%.0f%%)" % (active / 2400.0 * 100.0))
	fails += _ok(far <= float(cfg["compose"]["leash"]) + 5.0, "and never far (%.0f px at most)" % far)
	var fresh := _live(_brain(cfg, 41, 0.0), 600.0)
	fails += _ok(int(fresh["count"]) == 0, "a fresh companion doesn't")
	return fails


static func _test_brain_lets_go(cfg: Dictionary) -> int:
	var fails := 0
	# Find when a chain starts, then replay the same seed and walk off / call just after.
	var first := _live(_brain(cfg, 42, 1.0), 900.0, -1.0, -1.0, true)
	if int(first["count"]) == 0:
		return _ok(false, "a chain started, to test letting go")
	var at := float(first["t"])
	var b := _brain(cfg, 42, 1.0)
	_live(b, at + 1.0)
	var started := b.get_self().composer.active()
	fails += _ok(started, "the same seed does the same thing (it is deterministic)")
	var walk := _brain(cfg, 42, 1.0)
	_live(walk, at + 6.0, at + 0.5)
	fails += _ok(not walk.get_self().composer.active() and walk.behavior() != "compose", "you walk on: it lets go and comes along (%s)" % walk.behavior())
	var called := _brain(cfg, 42, 1.0)
	_live(called, at + 1.2, -1.0, at + 0.6)
	fails += _ok(not called.get_self().composer.active(), "an order: it drops what it was doing at once")
	return fails


static func _test_off(cfg: Dictionary) -> int:
	var off: Dictionary = cfg.duplicate(true)
	off["compose"]["enabled"] = false
	var r := _live(_brain(off, 42, 1.0), 600.0)
	return _ok(int(r["count"]) == 0, "compose.enabled false: it never does")
