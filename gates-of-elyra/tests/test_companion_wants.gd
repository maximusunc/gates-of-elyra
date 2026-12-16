class_name TestCompanionWants
## Tests for L-6, WANTS OF ITS OWN (CompanionWants, WantAction). Pure.
##
## Pins the design: a need that has built opens a want it ASKS you along on; a fresh companion
## never asks; coming with it gets you led there and the place warms in its memory; not coming is
## never a failure, only a breath let out, and it then leaves you be for minutes, longer each
## time; a Call is a no, a pet changes nothing, an order drops it; a brief look elsewhere only
## pauses it; a tired companion asks to stop; and it never asks while you are busy.

const DT := 0.1
const PLACE := Vector2(300, 0)


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestCompanionWants")
	fails += _test_fresh_never_asks(cfg)
	fails += _test_asks_when_curious_and_still(cfg)
	fails += _test_nowhere_to_go_no_want(cfg)
	fails += _test_candidates(cfg)
	fails += _test_come_along_and_be_shown(cfg)
	fails += _test_not_coming_is_a_breath_and_a_long_quiet(cfg)
	fails += _test_waits_on_the_way(cfg)
	fails += _test_orders(cfg)
	fails += _test_pushed_aside(cfg)
	fails += _test_tired_asks_to_stop(cfg)
	fails += _test_brain_asks_and_shows(cfg)
	fails += _test_brain_never_when_busy_or_off(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _things() -> Array:
	return [{ "id": "examine:well", "kind": "examine", "pos": PLACE }]


static func _facts(extra: Dictionary = {}) -> Dictionary:
	var f := { "delta": DT, "player_pos": Vector2.ZERO, "player_speed": 0.0, "companion_pos": Vector2(40, 0),
		"bond": 1.0, "energy": 1.0, "curiosity": 0.9, "roll": 0.0, "roll_b": 0.0, "things": _things(),
		"known": func(_id): return false, "warm": [] }
	for k in extra:
		f[k] = extra[k]
	return f


# Run consider() for `seconds`; true if a want opened.
static func _wait(w: CompanionWants, seconds: float, facts: Dictionary) -> bool:
	var t := 0.0
	while t < seconds:
		if w.consider(facts):
			return true
		t += DT
	return false


static func _open_show(cfg: Dictionary) -> CompanionWants:
	var w := CompanionWants.new(cfg["wants"])
	_wait(w, 120.0, _facts())
	return w


# Play an open want out. `player` is a Callable(t, companion_pos, player_pos) -> player velocity.
# Returns { done, sighs, arrived, waited, pos, player, time }.
static func _play(w: CompanionWants, cfg: Dictionary, player: Callable, seconds: float, start := Vector2(40, 0)) -> Dictionary:
	var pos := start
	var pp := Vector2.ZERO
	var res := { "done": "", "sighs": 0, "arrived": 0, "waited": 0.0, "behaviors": {} }
	var t := 0.0
	while t < seconds and w.active():
		var pv: Vector2 = player.call(t, pos, pp)
		pp += pv * DT
		var out: Dictionary = w.act({ "delta": DT, "player_pos": pp, "player_velocity": pv, "companion_pos": pos,
			"bond": 1.0, "walk_speed": float(cfg["walk_speed"]), "run_speed": float(cfg["run_speed"]) })
		var to: Vector2 = out["move_target"] - pos
		var step := float(out["speed"]) * DT
		pos = out["move_target"] if to.length() <= step else pos + to.normalized() * step
		if w.step == "lead" and float(out["speed"]) == 0.0:
			res["waited"] = float(res["waited"]) + DT
		res["behaviors"][String(out["behavior"])] = true
		if bool(out.get("sigh", false)):
			res["sighs"] = int(res["sighs"]) + 1
		if out.has("arrived"):
			res["arrived"] = int(res["arrived"]) + 1
		if String(out["done"]) != "":
			res["done"] = String(out["done"])
		t += DT
	res["pos"] = pos
	res["player"] = pp
	res["time"] = t
	return res


static func _follow(_t: float, c: Vector2, p: Vector2) -> Vector2:
	var d := c - p
	return d.normalized() * 90.0 if d.length() > 30.0 else Vector2.ZERO


# ── opening ──

static func _test_fresh_never_asks(cfg: Dictionary) -> int:
	var w := CompanionWants.new(cfg["wants"])
	return _ok(not _wait(w, 600.0, _facts({ "bond": 0.05 })), "a fresh companion never asks you along (it roams by itself)")


static func _test_asks_when_curious_and_still(cfg: Dictionary) -> int:
	var w := CompanionWants.new(cfg["wants"])
	var fails := _ok(not _wait(w, 30.0, _facts()), "it settles into a place before it asks for anything")
	fails += _ok(_wait(w, 60.0, _facts()) and w.kind == "show" and w.step == "ask" and w.dest == PLACE,
		"bonded, curious, and you standing about: it asks you along to somewhere")
	var w2 := CompanionWants.new(cfg["wants"])
	fails += _ok(not _wait(w2, 300.0, _facts({ "curiosity": 0.4 })), "with no itch to scratch it asks nothing")
	var w3 := CompanionWants.new(cfg["wants"])
	fails += _ok(not _wait(w3, 300.0, _facts({ "player_speed": 90.0, "energy": 0.9 })), "it does not ask while you are walking somewhere")
	var w4 := CompanionWants.new(cfg["wants"])
	fails += _ok(not _wait(w4, 300.0, _facts({ "roll": 0.99 })), "and it is a chance, not a clock")
	return fails


static func _test_nowhere_to_go_no_want(cfg: Dictionary) -> int:
	var w := CompanionWants.new(cfg["wants"])
	var fails := _ok(not _wait(w, 300.0, _facts({ "things": [] })), "with nowhere to take you it asks nothing")
	var near := [{ "id": "examine:post", "kind": "examine", "pos": Vector2(60, 0) }, { "id": "leave:gate", "kind": "leave", "pos": PLACE }]
	var w2 := CompanionWants.new(cfg["wants"])
	fails += _ok(not _wait(w2, 300.0, _facts({ "things": near })), "not to something at your feet, and never to the way out")
	return fails


static func _test_candidates(cfg: Dictionary) -> int:
	var w := CompanionWants.new(cfg["wants"])
	var things := [{ "id": "examine:new", "kind": "examine", "pos": Vector2(300, 0) }, { "id": "examine:old", "kind": "examine", "pos": Vector2(0, 300) }]
	var known := func(id): return id == "examine:old"
	var c := w.candidates(Vector2.ZERO, things, known, [{ "x": -300.0, "y": 0.0, "w": 2.0, "s": 0.0 }, { "x": -200.0, "y": 200.0, "w": 0.1, "s": 0.0 }])
	var by := {}
	for e in c:
		by[String(e["why"]) + ":" + String(e["id"])] = float(e["weight"])
	var fails := _ok(c.size() == 3 and by["noticed:examine:new"] > by["noticed:examine:old"] * 3.0,
		"something you have never been to is worth showing far more than an old haunt")
	var liked := 0.0
	for k in by:
		if String(k).begins_with("likes:"):
			liked = by[k]
	fails += _ok(liked >= by["noticed:examine:new"], "a place it is fond of counts at least as much; a barely-warm one not at all")
	fails += _ok(String(CompanionWants.pick(c, 0.0)["id"]) != String(CompanionWants.pick(c, 0.99)["id"]) and CompanionWants.pick([], 0.5).is_empty(),
		"which one is a weighted roll")
	return fails


# ── the ask and the way ──

static func _test_come_along_and_be_shown(cfg: Dictionary) -> int:
	var w := _open_show(cfg)
	var r := _play(w, cfg, _follow, 60.0)
	var fails := _ok(String(r["done"]) == "shown" and int(r["arrived"]) == 1 and int(r["sighs"]) == 0,
		"come when it tugs and it takes you there, delighted, once")
	fails += _ok((r["pos"] as Vector2).distance_to(PLACE) <= 45.0 and (r["player"] as Vector2).distance_to(PLACE) < 200.0,
		"it ends at the place with you beside it")
	fails += _ok(not _wait(w, 200.0, _facts()), "then it asks nothing for a good while")
	fails += _ok(not _wait(w, 600.0, _facts()), "and never to the same place again this visit")
	return fails


static func _test_not_coming_is_a_breath_and_a_long_quiet(cfg: Dictionary) -> int:
	var w := _open_show(cfg)
	var stay := func(_t, _c, _p): return Vector2.ZERO
	var r := _play(w, cfg, stay, 60.0)
	var fails := _ok(String(r["done"]) == "declined" and int(r["sighs"]) == 1 and float(r["time"]) > 6.0 and float(r["time"]) < 20.0,
		"stay put and after a few tugs (%.0f s) it lets out a breath and lets it go" % float(r["time"]))
	fails += _ok((r["pos"] as Vector2).distance_to(Vector2(40, 0)) < 170.0, "it never went far while asking")
	fails += _ok(not _wait(w, 170.0, _facts()), "it does not ask again for minutes")
	var again := _wait(w, 60.0, _facts())
	fails += _ok(again, "later it may ask once more")
	_play(w, cfg, stay, 60.0)
	fails += _ok(not _wait(w, 350.0, _facts()), "a second no buys a longer quiet")
	fails += _ok(not _wait(w, 900.0, _facts()), "and a place turned down twice is not asked for again")
	var w2 := _open_show(cfg)
	var away := func(_t, _c, _p): return Vector2(-90, 0)
	var r2 := _play(w2, cfg, away, 60.0)
	fails += _ok(String(r2["done"]) == "declined" and float(r2["time"]) < 5.0, "walking the other way is a no straight away")
	return fails


static func _test_waits_on_the_way(cfg: Dictionary) -> int:
	var w := _open_show(cfg)
	# Come along, then stop for 6 s just after it sets off, then come on.
	var since := [-1.0]
	var dawdle := func(t, c, p):
		if w.step == "lead" and since[0] < 0.0:
			since[0] = t
		return Vector2.ZERO if since[0] >= 0.0 and t > since[0] + 0.3 and t < since[0] + 6.3 else _follow(t, c, p)
	var r := _play(w, cfg, dawdle, 90.0)
	var fails := _ok(String(r["done"]) == "shown" and float(r["waited"]) > 1.0, "fall behind and it waits for you (%.1f s), then goes on" % float(r["waited"]))
	var w2 := _open_show(cfg)
	var since2 := [-1.0]
	var quit := func(t, c, p):
		if w2.step == "lead" and since2[0] < 0.0:
			since2[0] = t
		return Vector2.ZERO if since2[0] >= 0.0 and t > since2[0] + 0.3 else _follow(t, c, p)
	var r2 := _play(w2, cfg, quit, 90.0)
	fails += _ok(String(r2["done"]) == "declined" and int(r2["sighs"]) == 1 and int(r2["arrived"]) == 0,
		"stop coming for good and in the end it lets the want go and comes back")
	return fails


static func _test_orders(cfg: Dictionary) -> int:
	var w := _open_show(cfg)
	w.ordered("pet")
	var fails := _ok(w.active(), "a pet changes nothing: the want is still there")
	w.ordered("come")
	fails += _ok(not w.active() and int(w.snapshot()["declines"]) == 1, "a Call is a no")
	var w2 := _open_show(cfg)
	w2.ordered("visit")
	fails += _ok(not w2.active() and int(w2.snapshot()["declines"]) == 0, "any other order drops it without counting against it")
	fails += _ok(not _wait(w2, 50.0, _facts()) and _wait(w2, 60.0, _facts()), "and it may ask again fairly soon")
	return fails


static func _test_pushed_aside(cfg: Dictionary) -> int:
	var w := _open_show(cfg)
	for i in 50:
		w.held(DT)
	var fails := _ok(w.active(), "pushed aside for a few seconds (a look at what you did), the want keeps")
	var r := _play(w, cfg, _follow, 60.0)
	fails += _ok(String(r["done"]) == "shown", "and is picked back up")
	var w2 := _open_show(cfg)
	for i in 300:
		w2.held(DT)
	fails += _ok(not w2.active() and int(w2.snapshot()["declines"]) == 0, "pushed aside for long, it is quietly dropped")
	return fails


static func _test_tired_asks_to_stop(cfg: Dictionary) -> int:
	var w := CompanionWants.new(cfg["wants"])
	var walking := _facts({ "player_speed": 90.0, "energy": 0.2, "curiosity": 0.2 })
	var fails := _ok(_wait(w, 120.0, walking) and w.kind == "rest", "tired, and you still walking: it asks to stop")
	# You stop.
	var stop := func(t, _c, _p): return Vector2(90, 0) if t < 1.0 else Vector2.ZERO
	var r := _play(w, cfg, stop, 20.0, Vector2(-40, 0))
	fails += _ok(w.active() and w.step == "settle" and (r["behaviors"] as Dictionary).has("at_rest")
		and (r["pos"] as Vector2).distance_to(r["player"]) <= 75.0, "stop for it and it comes and lies down by you")
	var w2 := CompanionWants.new(cfg["wants"])
	_wait(w2, 120.0, walking)
	var on := func(_t, _c, _p): return Vector2(90, 0)
	var r2 := _play(w2, cfg, on, 20.0, Vector2(-40, 0))
	fails += _ok(String(r2["done"]) == "declined" and int(r2["sighs"]) == 1 and float(r2["time"]) <= 5.5, "walk on and it gets up and comes along")
	var w3 := CompanionWants.new(cfg["wants"])
	fails += _ok(not _wait(w3, 300.0, _facts({ "player_speed": 90.0, "energy": 0.8, "curiosity": 0.2 })), "a fresh one never asks to stop")
	return fails


# ── through the brain ──

static func _ctx(pos: Vector2, player: Vector2, vel: Vector2, t: float, extra: Dictionary = {}) -> Dictionary:
	var c := { "companion_pos": pos, "player_pos": player, "player_velocity": vel, "delta": DT, "events": [],
		"time": t, "points_of_interest": [], "poi_meta": [], "current_area": "", "places": _things(), "others": [], "creatures": [] }
	for k in extra:
		c[k] = extra[k]
	return c


# Stand about for `seconds`; the player comes along if `come`. Returns what happened.
static func _live(brain: CompanionBrain, seconds: float, come: bool, extra: Dictionary = {}) -> Dictionary:
	var pos := Vector2(40, 0)
	var player := Vector2.ZERO
	var res := { "asked": false, "sighed": false, "delighted": false }
	for i in int(seconds / DT):
		var vel := Vector2.ZERO
		if come and brain.behavior() == "want":
			vel = _follow(0.0, pos, player)
		player += vel * DT
		var intent: Dictionary = brain.update(_ctx(pos, player, vel, i * DT, extra))
		res["asked"] = bool(res["asked"]) or String(intent["behavior"]) == "want"
		res["sighed"] = bool(res["sighed"]) or (intent["reactions"] as Array).has("sigh")
		res["delighted"] = bool(res["delighted"]) or ((intent["reactions"] as Array).has("delight") and String(intent["behavior"]) == "want")
		var to: Vector2 = intent["move_target"] - pos
		var step := float(intent["desired_speed"]) * DT
		pos = intent["move_target"] if to.length() <= step else pos + to.normalized() * step
	res["pos"] = pos
	return res


static func _bonded(cfg: Dictionary, seed_value: int) -> CompanionBrain:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var brain := CompanionBrain.new(cfg, seed_value, s)
	brain.arrive("vale")
	return brain


static func _test_brain_asks_and_shows(cfg: Dictionary) -> int:
	var asked := 0
	var shown := 0
	var warm := 0
	for sd in [31, 32, 33, 34]:
		var brain := _bonded(cfg, sd)
		var r := _live(brain, 600.0, true)
		asked += 1 if bool(r["asked"]) else 0
		shown += 1 if bool(r["delighted"]) else 0
		for p in brain.get_self().memory.places():
			if Vector2(float(p["x"]), float(p["y"])).distance_to(PLACE) < 90.0:
				warm += 1
	var fails := _ok(asked >= 3, "ten minutes standing about with a bonded companion: it asks you along (%d of 4)" % asked)
	fails += _ok(shown >= 3 and warm >= 3, "come with it and it shows you the place, which it then remembers warmly (%d shown, %d remembered)" % [shown, warm])
	var brain2 := _bonded(cfg, 31)
	var r2 := _live(brain2, 600.0, false)
	fails += _ok(bool(r2["asked"]) and bool(r2["sighed"]) and not bool(r2["delighted"]) and (r2["pos"] as Vector2).length() < 260.0,
		"stay put and it lets out a breath and stays with you")
	fails += _ok((brain2.debug_state().get("wants", {}) as Dictionary).has("backoff"), "the debug readout carries what it wants")
	return fails


static func _test_brain_never_when_busy_or_off(cfg: Dictionary) -> int:
	var brain := _bonded(cfg, 31)
	var r := _live(brain, 600.0, true, { "player_busy": true })
	var fails := _ok(not bool(r["asked"]), "it never asks while you are sat down or fishing")
	var off: Dictionary = cfg.duplicate(true)
	off["wants"]["enabled"] = false
	var brain2 := _bonded(off, 31)
	var r2 := _live(brain2, 600.0, true)
	fails += _ok(not bool(r2["asked"]), "wants.enabled false: it never asks")
	return fails
