class_name TestCompanionAlive
## Tests for BEING ALIVE: A-1 (CompanionNeeds, RestAction, FriskAction) and A-2 (CompanionGaze). Pure.
##
## Pins the design: needs start neutral (nothing changes at first), build and are spent over minutes
## so a session has a rhythm; tiredness slows it and brings it to lie down sooner, and lying down
## restores it; having missed you draws it nearer; play that has built up comes out as one frisk; its
## eyes go to what is near, moving and new, not to the same thing over and over; and none of it
## overrides an order.

const DT := 0.1


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestCompanionAlive")
	fails += _test_needs_start_neutral(cfg)
	fails += _test_energy_runs_down_and_comes_back(cfg)
	fails += _test_curiosity_builds_and_is_spent(cfg)
	fails += _test_closeness_builds_apart(cfg)
	fails += _test_play_builds_only_when_fresh(cfg)
	fails += _test_tired_lies_down_sooner(cfg)
	fails += _test_gets_up_when_you_move(cfg)
	fails += _test_frisk_is_one_loop(cfg)
	fails += _test_gaze_prefers_near_moving_new(cfg)
	fails += _test_gaze_looks_away_and_moves_on(cfg)
	fails += _test_gaze_ignores_nothing_much(cfg)
	fails += _test_brain_tires_and_rests(cfg)
	fails += _test_brain_eyes_wander_but_not_under_order(cfg)
	fails += _test_disabled_changes_nothing(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _needs(cfg: Dictionary) -> CompanionNeeds:
	return CompanionNeeds.new(cfg["alive"]["needs"])


static func _facts(extra: Dictionary = {}) -> Dictionary:
	var f := { "speed": 0.0, "walk_speed": 64.0, "dist": 50.0, "behavior": "idle", "resting": false,
		"bond": 1.0, "newness": 0.0, "valence": 0.2, "energy_trait": 0.5 }
	for k in extra:
		f[k] = extra[k]
	return f


static func _run_needs(n: CompanionNeeds, seconds: float, facts: Dictionary) -> void:
	var t := 0.0
	while t < seconds:
		n.update(1.0, facts)
		t += 1.0


# ── CompanionNeeds ──

static func _test_needs_start_neutral(cfg: Dictionary) -> int:
	var n := _needs(cfg)
	return _ok(n.speed_scale(false) == 1.0 and n.speed_scale(true) == 1.0 and n.follow_scale() == 1.0
		and is_equal_approx(n.range_scale(), 1.0) and is_equal_approx(n.pause_scale(), 1.0),
		"a fresh session bends nothing: every scale starts at 1")


static func _test_energy_runs_down_and_comes_back(cfg: Dictionary) -> int:
	var n := _needs(cfg)
	_run_needs(n, 120.0, _facts({ "speed": 130.0, "behavior": "follow" }))
	var two_min := n.energy
	_run_needs(n, 480.0, _facts({ "speed": 130.0, "behavior": "follow" }))
	var fails := _ok(two_min > 0.6 and two_min < 1.0, "two minutes on the go barely tires it (%.2f)" % two_min)
	fails += _ok(n.energy < 0.2, "ten minutes does (%.2f)" % n.energy)
	fails += _ok(n.speed_scale(false) < 0.9 and n.speed_scale(true) >= 0.95, "tired, it ambles; but it can still run to keep up")
	fails += _ok(n.rest_wait() < 30.0, "and will lie down soon after you stop")
	var tired := n.energy
	_run_needs(n, 60.0, _facts())
	var standing := n.energy - tired
	_run_needs(n, 60.0, _facts({ "resting": true }))
	fails += _ok(standing > 0.0 and n.energy - tired - standing > standing * 2.0, "standing still helps a little, lying down a lot")
	_run_needs(n, 120.0, _facts({ "resting": true }))
	fails += _ok(n.energy > 0.95, "a few minutes lying down and it is fresh again")
	var a := _needs(cfg)
	var b := _needs(cfg)
	_run_needs(a, 300.0, _facts({ "speed": 64.0, "behavior": "follow", "energy_trait": 1.0 }))
	_run_needs(b, 300.0, _facts({ "speed": 64.0, "behavior": "follow", "energy_trait": 0.0 }))
	fails += _ok(a.energy > b.energy + 0.05, "an energetic companion tires more slowly")
	return fails


static func _test_curiosity_builds_and_is_spent(cfg: Dictionary) -> int:
	var n := _needs(cfg)
	_run_needs(n, 40.0, _facts())
	var built := n.curiosity
	var fails := _ok(built > 0.8, "with nothing going on, curiosity builds (%.2f)" % built)
	fails += _ok(n.pause_scale() < 0.8 and n.range_scale() > 1.05, "so it sets off sooner and goes further")
	_run_needs(n, 15.0, _facts({ "speed": 64.0, "behavior": "wander" }))
	fails += _ok(n.curiosity < built - 0.3, "a roam spends it")
	var m := _needs(cfg)
	var k := _needs(cfg)
	_run_needs(m, 15.0, _facts({ "newness": 1.0 }))
	_run_needs(k, 15.0, _facts())
	fails += _ok(m.curiosity > k.curiosity + 0.1, "it builds faster on new ground")
	var arr := _needs(cfg)
	arr.arrive(1.0)
	fails += _ok(arr.curiosity >= 0.9, "and arriving somewhere new, it is curious at once")
	return fails


static func _test_closeness_builds_apart(cfg: Dictionary) -> int:
	var n := _needs(cfg)
	_run_needs(n, 30.0, _facts({ "dist": 600.0 }))
	var fails := _ok(n.closeness > 0.6 and n.follow_scale() < 0.85, "apart a while, a bonded companion wants to be near and keeps closer")
	_run_needs(n, 40.0, _facts({ "dist": 40.0 }))
	fails += _ok(n.closeness < 0.05, "beside you again, that eases")
	var fresh := _needs(cfg)
	_run_needs(fresh, 30.0, _facts({ "dist": 600.0, "bond": 0.0 }))
	fails += _ok(fresh.closeness < 0.25, "a fresh companion barely misses you")
	return fails


static func _test_play_builds_only_when_fresh(cfg: Dictionary) -> int:
	var n := _needs(cfg)
	_run_needs(n, 200.0, _facts())
	var fails := _ok(n.play > 0.6, "fresh and content, the wish to play builds over a few minutes (%.2f)" % n.play)
	n.energy = 0.1
	_run_needs(n, 60.0, _facts({ "speed": 64.0, "behavior": "follow" }))
	fails += _ok(n.play < 0.4, "tired, it ebbs away")
	n.play = 0.9
	n.spend_play()
	fails += _ok(n.play < 0.1, "a frisk spends it")
	return fails


# ── RestAction ──

static func _per(player: Vector2, companion: Vector2, extra: Dictionary = {}) -> Dictionary:
	var p := { "player_pos": player, "companion_pos": companion, "player_velocity": Vector2.ZERO, "delta": DT,
		"dist_to_player": player.distance_to(companion), "command": "", "needs_roll": 0.3 }
	for k in extra:
		p[k] = extra[k]
	return p


static func _run(a: CompanionActions.CompanionAction, s: CompanionSelf, cfg: Dictionary, per: Dictionary, seconds: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var pos: Vector2 = per["companion_pos"]
	var behaviors := {}
	var reactions: Array = []
	var first := -1.0
	var path := 0.0
	var t := 0.0
	while t < seconds:
		per["companion_pos"] = pos
		per["dist_to_player"] = (per["player_pos"] as Vector2).distance_to(pos)
		a.tick(DT)
		if a.score(per, s, cfg, rng) > 0.0:
			var out: Dictionary = a.act(per, s, cfg, rng, DT)
			if not behaviors.has(out["behavior"]) and out["behavior"] == "at_rest":
				first = t
			behaviors[out["behavior"]] = true
			reactions.append_array(out["reactions"])
			var to: Vector2 = out["move_target"] - pos
			var step := float(out["desired_speed"]) * DT
			var next: Vector2 = out["move_target"] if to.length() <= step else pos + to.normalized() * step
			path += pos.distance_to(next)
			pos = next
		else:
			behaviors[""] = true
		t += DT
	return { "pos": pos, "behaviors": behaviors, "reactions": reactions, "down_at": first, "path": path }


static func _test_tired_lies_down_sooner(cfg: Dictionary) -> int:
	var tired := CompanionSelf.make_default(cfg)
	tired.needs.energy = 0.05
	var r := _run(CompanionActions.RestAction.new(1), tired, cfg, _per(Vector2.ZERO, Vector2(150, 0)), 30.0)
	var fails := _ok(float(r["down_at"]) > 5.0 and float(r["down_at"]) < 25.0 and (r["pos"] as Vector2).length() < 75.0,
		"tired: you stop, and within seconds it comes over and lies down by you (%.1f s)" % float(r["down_at"]))
	var fresh := CompanionSelf.make_default(cfg)
	r = _run(CompanionActions.RestAction.new(1), fresh, cfg, _per(Vector2.ZERO, Vector2(150, 0)), 30.0)
	fails += _ok(not r["behaviors"].has("at_rest") and not r["behaviors"].has("rest"), "fresh: it doesn't")
	r = _run(CompanionActions.RestAction.new(1), fresh, cfg, _per(Vector2.ZERO, Vector2(150, 0)), 100.0)
	fails += _ok(r["behaviors"].has("at_rest"), "but stay put long enough and even a fresh one settles")
	r = _run(CompanionActions.RestAction.new(1), tired, cfg, _per(Vector2.ZERO, Vector2(900, 0)), 30.0)
	fails += _ok(not r["behaviors"].has("rest") and not r["behaviors"].has("at_rest"), "one that is far off is left to itself")
	return fails


static func _test_gets_up_when_you_move(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.needs.energy = 0.05
	var a := CompanionActions.RestAction.new(1)
	var per := _per(Vector2.ZERO, Vector2(40, 0))
	_run(a, s, cfg, per, 15.0)
	per["player_velocity"] = Vector2(90, 0)
	var fails := _ok(a.score(per, s, cfg, RandomNumberGenerator.new()) == 0.0, "you move: it is up at once")
	per["player_velocity"] = Vector2.ZERO
	_run(a, s, cfg, per, 15.0)
	per["command"] = "come"
	fails += _ok(a.score(per, s, cfg, RandomNumberGenerator.new()) == 0.0, "an order gets it up too")
	# Rested, it gets up by itself.
	per["command"] = ""
	var b := CompanionActions.RestAction.new(1)
	_run(b, s, cfg, per, 12.0)
	s.needs.energy = 1.0
	var r := _run(b, s, cfg, per, 20.0)
	fails += _ok(r["behaviors"].has(""), "and once rested it gets up by itself")
	return fails


# ── FriskAction ──

static func _test_frisk_is_one_loop(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	var a := CompanionActions.FriskAction.new(1)
	var per := _per(Vector2.ZERO, Vector2(70, 0))
	var r := _run(a, s, cfg, per, 5.0)
	var fails := _ok(not r["behaviors"].has("frisk"), "with no wish to play, no frisk")
	s.needs.play = 1.0
	r = _run(a, s, cfg, per, 12.0)
	fails += _ok(r["behaviors"].has("frisk") and float(r["path"]) > 300.0 and (r["pos"] as Vector2).length() < 140.0,
		"play has built up: it tears round you and ends up beside you (%d px)" % int(r["path"]))
	fails += _ok(r["reactions"].count("hop") == 2, "a hop at each end")
	fails += _ok(s.needs.play < 0.3 and r["behaviors"].has(""), "then it's spent, and it is itself again")
	s.needs.play = 1.0
	s.needs.energy = 0.1
	var b := CompanionActions.FriskAction.new(1)
	r = _run(b, s, cfg, per, 5.0)
	fails += _ok(not r["behaviors"].has("frisk"), "never when it is tired")
	s.needs.energy = 1.0
	var c := CompanionActions.FriskAction.new(1)
	_run(c, s, cfg, per, 1.0)
	per["command"] = "come"
	fails += _ok(c.score(per, s, cfg, RandomNumberGenerator.new()) == 0.0, "an order ends it")
	return fails


# ── CompanionGaze ──

static func _gaze(cfg: Dictionary) -> CompanionGaze:
	return CompanionGaze.new(cfg["alive"]["gaze"])


# Run the gaze `seconds`, moving the thing called "mover" by `vel`. Returns { looks: {id: seconds}, changes }.
static func _watch(g: CompanionGaze, things: Array, seconds: float, vel: Vector2 = Vector2.ZERO, keen: float = 1.0) -> Dictionary:
	var looks := {}
	var changes := 0
	var last := ""
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var t := 0.0
	var acc := 0.0
	while t < seconds:
		acc += DT
		if acc >= 0.3:
			for th in things:
				if String(th["id"]) == "mover":
					th["pos"] = (th["pos"] as Vector2) + vel * acc
			g.observe(acc, things)
			acc = 0.0
		var p: Variant = g.tick(DT, Vector2.ZERO, keen, rng.randf(), rng.randf())
		var id := g.target() if p is Vector2 else ""
		if id != "":
			looks[id] = float(looks.get(id, 0.0)) + DT
		if id != last and id != "":
			changes += 1
		last = id
		t += DT
	return { "looks": looks, "changes": changes }


static func _test_gaze_prefers_near_moving_new(cfg: Dictionary) -> int:
	var things := [
		{ "id": "mover", "kind": "person", "pos": Vector2(-120, 80) },
		{ "id": "post", "kind": "thing", "pos": Vector2(60, 0) },
		{ "id": "far", "kind": "thing", "pos": Vector2(900, 0) },
	]
	var r := _watch(_gaze(cfg), things, 6.0, Vector2(40, 0))
	var looks: Dictionary = r["looks"]
	var fails := _ok(float(looks.get("mover", 0.0)) > 0.5, "someone walking past gets a look")
	fails += _ok(not looks.has("far"), "what is far away doesn't")
	# First look of all goes to the person, not the post.
	var g := _gaze(cfg)
	var first := ""
	var things2 := [{ "id": "mover", "kind": "person", "pos": Vector2(-120, 80) }, { "id": "post", "kind": "thing", "pos": Vector2(60, 0) }]
	g.observe(0.3, things2)
	for i in 60:
		var p: Variant = g.tick(DT, Vector2.ZERO, 1.0, 0.5, 0.5)
		if p is Vector2:
			first = g.target()
			break
	fails += _ok(first == "mover", "a person is more interesting than a post")
	return fails


static func _test_gaze_looks_away_and_moves_on(cfg: Dictionary) -> int:
	var things := [
		{ "id": "mover", "kind": "person", "pos": Vector2(100, 0) },
		{ "id": "pal", "kind": "creature", "pos": Vector2(-90, 40) },
	]
	var r := _watch(_gaze(cfg), things, 30.0)
	var looks: Dictionary = r["looks"]
	var total := float(looks.get("mover", 0.0)) + float(looks.get("pal", 0.0))
	var fails := _ok(looks.has("mover") and looks.has("pal"), "it looks at one thing, then another")
	fails += _ok(total > 3.0 and total < 20.0, "and away again in between: it glances, it doesn't stare (%.1f of 30 s)" % total)
	fails += _ok(int(r["changes"]) >= 3, "several separate looks (%d)" % int(r["changes"]))
	var calm := _watch(_gaze(cfg), things, 30.0, Vector2.ZERO, 0.0)
	fails += _ok(int(calm["changes"]) < int(r["changes"]), "a companion with no curiosity to spare looks about less")
	return fails


static func _test_gaze_ignores_nothing_much(cfg: Dictionary) -> int:
	var g := _gaze(cfg)
	var things := [{ "id": "post", "kind": "thing", "pos": Vector2(60, 0) }]
	_watch(g, things, 8.0)
	# A post that has been there a while, already looked at, is old news.
	var r := _watch(g, things, 10.0)
	var fails := _ok(float((r["looks"] as Dictionary).get("post", 0.0)) < 3.0, "a thing that has been there all along gets a glance now and then, no more")
	var empty := _watch(_gaze(cfg), [], 6.0)
	fails += _ok((empty["looks"] as Dictionary).is_empty(), "nothing about, nothing looked at")
	return fails


# ── The whole brain ──

static func _ctx(pos: Vector2, player: Vector2, vel: Vector2, t: float, extra: Dictionary = {}) -> Dictionary:
	var c := { "companion_pos": pos, "player_pos": player, "player_velocity": vel, "delta": DT, "events": [], "time": t }
	for k in extra:
		c[k] = extra[k]
	return c


static func _test_brain_tires_and_rests(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var brain := CompanionBrain.new(cfg, 21, s)
	brain.arrive("vale")
	var pos := Vector2(40, 0)
	var player := Vector2.ZERO
	# Eight minutes walking east.
	for i in 4800:
		player.x += 100.0 * DT
		var intent: Dictionary = brain.update(_ctx(pos, player, Vector2(100, 0), i * DT))
		var to: Vector2 = intent["move_target"] - pos
		var step := float(intent["desired_speed"]) * DT
		pos = intent["move_target"] if to.length() <= step else pos + to.normalized() * step
	var fails := _ok(s.needs.energy < 0.45 and pos.distance_to(player) < 800.0, "eight minutes walking together: it is tiring (%.2f) and still with you (%d px)" % [s.needs.energy, int(pos.distance_to(player))])
	# You stop.
	var lay := false
	for i in 600:
		var intent: Dictionary = brain.update(_ctx(pos, player, Vector2.ZERO, 480.0 + i * DT))
		lay = lay or String(intent["behavior"]) == "at_rest"
		var to: Vector2 = intent["move_target"] - pos
		var step := float(intent["desired_speed"]) * DT
		pos = intent["move_target"] if to.length() <= step else pos + to.normalized() * step
	fails += _ok(lay, "you stop, and within a minute it lies down by you")
	fails += _ok((brain.debug_state().get("needs", {}) as Dictionary).has("energy"), "the debug readout carries how it feels")
	return fails


static func _test_brain_eyes_wander_but_not_under_order(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var brain := CompanionBrain.new(cfg, 22, s)
	brain.arrive("vale")
	var pos := Vector2(40, 0)
	var other := Vector2(40, 120)
	var looked := false
	for i in 300:
		other.x += 30.0 * DT
		var intent: Dictionary = brain.update(_ctx(pos, Vector2.ZERO, Vector2.ZERO, i * DT, { "others": [{ "id": "u9", "pos": other + Vector2(20, 0), "ppos": other }] }))
		if _own(String(intent["behavior"])) and ((intent["look_at"] as Vector2).distance_to(other) < 1.0 or (intent["look_at"] as Vector2).distance_to(other + Vector2(20, 0)) < 1.0):
			looked = true
	var fails := _ok(looked, "someone walks past while it idles: its eyes go to them")
	# Under an order its eyes are the order's.
	var stolen := false
	for i in 100:
		other.x += 30.0 * DT
		brain.issue_command("come")
		var intent: Dictionary = brain.update(_ctx(Vector2(300, 0), Vector2.ZERO, Vector2.ZERO, 30.0 + i * DT, { "others": [{ "id": "u9", "pos": other + Vector2(20, 0), "ppos": other }] }))
		if not _own(String(intent["behavior"])) and ((intent["look_at"] as Vector2).distance_to(other) < 1.0):
			stolen = true
	fails += _ok(not stolen, "but never while it is doing as you asked")
	return fails


static func _own(b: String) -> bool:
	return b == "follow" or b == "wander" or b == "idle" or b == "at_rest"


static func _test_disabled_changes_nothing(cfg: Dictionary) -> int:
	var off: Dictionary = cfg.duplicate(true)
	off["alive"]["enabled"] = false
	var s := CompanionSelf.make_default(off)
	s.bond = 1.0
	s.needs.energy = 0.0
	s.needs.play = 1.0
	var brain := CompanionBrain.new(off, 23, s)
	brain.arrive("vale")
	var bad := false
	for i in 600:
		var intent: Dictionary = brain.update(_ctx(Vector2(40, 0), Vector2.ZERO, Vector2.ZERO, i * DT, { "others": [{ "id": "u9", "pos": Vector2(40, 100), "ppos": Vector2(60, 100) }] }))
		var b := String(intent["behavior"])
		bad = bad or b == "at_rest" or b == "frisk" or b == "rest"
	return _ok(not bad and s.needs.energy == 0.0 and s.needs.play == 1.0, "switched off: no lying down, no frisk, and its needs don't move")
