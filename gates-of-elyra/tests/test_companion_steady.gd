class_name TestCompanionSteady
## Tests for A-4 (steadier choices, a look before it goes) and A-5 (GaitRough, rougher movement).
##
## Pins the design: a choice just made is held a moment within its band, never against a higher
## band and never once it stops bidding; while you walk a bonded companion keeps pace and roams far
## less; a deliberate beat starts with a look. And rough movement changes HOW it gets somewhere,
## never where: it always arrives, by a slightly longer and uneven road, and an order or a route
## round a wall is walked exactly.

const DT := 1.0 / 60.0


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	print("TestCompanionSteady")
	fails += _test_dwell_holds_a_fresh_choice(cfg)
	fails += _test_keeps_pace_while_you_walk(cfg)
	fails += _test_fewer_roams_when_bonded(cfg)
	fails += _test_it_knows_how_long_it_is_staying(cfg)
	fails += _test_a_look_before_it_goes(cfg)
	fails += _test_bonded_stays_close(cfg)
	fails += _test_matches_your_pace(cfg)
	fails += _test_gait_always_arrives(cfg)
	fails += _test_gait_is_uneven_but_bounded(cfg)
	fails += _test_gait_leaves_orders_and_routes_alone(cfg)
	fails += _test_gait_starts_a_beat_late(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


# ── A-4 ──

class Bid extends CompanionActions.CompanionAction:
	var value := 0.0
	func _init(i: String, b: int, v: float) -> void:
		id = i
		band = b
		behavior = i
		value = v
	func score(_p: Dictionary, _s: CompanionSelf, _c: Dictionary, _r: RandomNumberGenerator) -> float:
		return value


static func _test_dwell_holds_a_fresh_choice(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	var rng := RandomNumberGenerator.new()
	var a := Bid.new("a", 1, 5.0)
	var b := Bid.new("b", 1, 1.0)
	var hi := Bid.new("hi", 2, 0.0)
	var arb := CompanionArbiter.new()
	var facts := { "delta": 0.1 }
	arb.decide([a, b, hi], facts, s, cfg, rng)
	# b now out-bids a, which has only just begun.
	b.value = 9.0
	var held: bool = arb.decide([a, b, hi], facts, s, cfg, rng)["winner"].id == "a"
	var fails := _ok(held, "a choice just made is held against a keener rival in its band")
	hi.value = 0.5
	fails += _ok(arb.decide([a, b, hi], facts, s, cfg, rng)["winner"].id == "hi", "but a higher band breaks in at once")
	# Start again; a stops bidding.
	arb = CompanionArbiter.new()
	hi.value = 0.0
	b.value = 1.0
	arb.decide([a, b, hi], facts, s, cfg, rng)
	a.value = 0.0
	fails += _ok(arb.decide([a, b, hi], facts, s, cfg, rng)["winner"].id == "b", "and it lets go at once when it stops wanting it")
	# After the dwell the keener rival takes over.
	arb = CompanionArbiter.new()
	a.value = 5.0
	arb.decide([a, b, hi], facts, s, cfg, rng)
	b.value = 9.0
	var who := "a"
	for i in 40:
		who = arb.decide([a, b, hi], facts, s, cfg, rng)["winner"].id
	fails += _ok(who == "b", "after a few seconds the rival may take over")
	return fails


static func _sim(cfg: Dictionary, bond: float, seed_value: int, walking: bool, seconds: float) -> Dictionary:
	var s := CompanionSelf.make_default(cfg)
	s.bond = bond
	var brain := CompanionBrain.new(cfg, seed_value, s)
	brain.arrive("vale")
	var pos := Vector2(40, 0)
	var player := Vector2.ZERO
	var last := ""
	var roams := 0
	var stands := 0.0
	var near := 0.0
	var t := 0.0
	while t < seconds:
		var vel := Vector2(110, 0) if walking else Vector2.ZERO
		player += vel * DT
		var intent: Dictionary = brain.update({ "companion_pos": pos, "player_pos": player, "player_velocity": vel, "delta": DT, "events": [], "time": t })
		var b := String(intent["behavior"])
		if b != last and b == "wander":
			roams += 1
		if b == "idle":
			stands += DT
		if pos.distance_to(player) <= 120.0:
			near += DT
		last = b
		var to: Vector2 = intent["move_target"] - pos
		var step := float(intent["desired_speed"]) * DT
		pos = intent["move_target"] if to.length() <= step else pos + to.normalized() * step
		t += DT
	return { "roams": roams, "idle": stands, "near": near / seconds }


static func _test_keeps_pace_while_you_walk(cfg: Dictionary) -> int:
	var r := _sim(cfg, 1.0, 41, true, 120.0)
	var fails := _ok(float(r["idle"]) < 2.0, "walking with a bonded companion, it keeps pace: it doesn't stop each time it catches up (%.1f s stood)" % float(r["idle"]))
	fails += _ok(int(r["roams"]) <= 3, "and it roams off only now and then (%d in two minutes)" % int(r["roams"]))
	return fails


static func _test_fewer_roams_when_bonded(cfg: Dictionary) -> int:
	var off: Dictionary = cfg.duplicate(true)
	off["steady"]["enabled"] = false
	var with := 0
	var without := 0
	for sd in [51, 52, 53]:
		with += int(_sim(cfg, 1.0, sd, false, 180.0)["roams"]) + int(_sim(cfg, 1.0, sd, true, 180.0)["roams"])
		without += int(_sim(off, 1.0, sd, false, 180.0)["roams"]) + int(_sim(off, 1.0, sd, true, 180.0)["roams"])
	return _ok(with < without * 0.75, "steadier: a bonded companion sets off on fewer roams (%d against %d)" % [with, without])


## Its pose asks how long it means to stay (it sits if that's a while). The answer is true, and asking changes nothing.
static func _test_it_knows_how_long_it_is_staying(cfg: Dictionary) -> int:
	var asked := CompanionBrain.new(cfg, 61, _bonded(cfg))
	var left := CompanionBrain.new(cfg, 61, _bonded(cfg))
	var pos := Vector2(40, 0)
	var said: Array = []   # what it answered, frame by frame, since it last stopped
	var last := ""
	var right := 0
	var wrong := 0
	var same := true
	for i in int(120.0 / DT):
		var facts := { "companion_pos": pos, "player_pos": Vector2.ZERO, "player_velocity": Vector2.ZERO, "delta": DT, "events": [], "time": i * DT }
		var intent: Dictionary = asked.update(facts.duplicate())
		same = same and str(left.update(facts.duplicate())) == str(intent)
		var b := String(intent["behavior"])
		if b == "wander" and last == "idle" and said.size() > int(2.0 / DT):
			if absf(float(said[-int(2.0 / DT)]) - 2.0) < 0.2:
				right += 1
			else:
				wrong += 1
		if b != "idle":
			said.clear()
		else:
			said.append(asked.staying_for())
		last = b
		var to: Vector2 = intent["move_target"] - pos
		pos += to.limit_length(float(intent["desired_speed"]) * DT)
	var fails := _ok(right >= 3 and wrong == 0, "two seconds before it potters off it says so (%d times right, %d wrong)" % [right, wrong])
	return fails + _ok(same, "and asking it changes nothing it does")


static func _bonded(cfg: Dictionary) -> CompanionSelf:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	return s


static func _test_a_look_before_it_goes(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	var a := CompanionActions.RecallAction.new(2)
	var rng := RandomNumberGenerator.new()
	var fav := Vector2(200, 0)
	var per := { "player_pos": Vector2.ZERO, "companion_pos": Vector2(20, 0), "player_velocity": Vector2.ZERO, "delta": 0.1,
		"dist_to_player": 20.0, "command": "", "memory_favourite": { "pos": fav, "strength": 3.0 }, "memory_sour": {},
		"memory_meet": {}, "memory_greeted": {}, "memory_roll": 0.0, "others": [] }
	var looks: Array = []
	var stood := 0.0
	for i in 200:
		a.tick(0.1)
		if a.score(per, s, cfg, rng) > 0.0:
			var out: Dictionary = a.act(per, s, cfg, rng, 0.1)
			if float(out["desired_speed"]) > 0.0:
				break
			stood += 0.1
			looks.append(out["look_at"])
	var fails := _ok(stood >= 0.5 and stood <= 1.2, "before it sets off for its favourite place it stands a moment (%.1f s)" % stood)
	fails += _ok(looks.size() >= 2 and (looks[0] as Vector2) == fav and (looks[-1] as Vector2) == Vector2.ZERO, "looking there, then at you")
	return fails


# Closeness (2026-12, the owner): a bonded companion sticks close; distance is a fresh one's look.
static func _test_bonded_stays_close(cfg: Dictionary) -> int:
	var bonded := 0.0
	var fresh := 0.0
	for sd in [61, 62, 63]:
		bonded += float(_sim(cfg, 1.0, sd, true, 120.0)["near"]) + float(_sim(cfg, 1.0, sd, false, 120.0)["near"])
		fresh += float(_sim(cfg, 0.0, sd, true, 120.0)["near"]) + float(_sim(cfg, 0.0, sd, false, 120.0)["near"])
	bonded /= 6.0
	fresh /= 6.0
	var fails := _ok(bonded >= 0.7, "fully bonded, it is within 120 px of you most of the time (%d%%)" % int(bonded * 100.0))
	fails += _ok(fresh < 0.2, "a fresh one keeps its distance, as before (%d%%)" % int(fresh * 100.0))
	fails += _ok(CompanionActions.comfort_bubble(cfg, 1.0) < CompanionActions.comfort_bubble(cfg, 0.0)
		and is_equal_approx(CompanionActions.comfort_bubble(cfg, 0.0), float(cfg["follow_deadzone"])), "its comfort bubble tightens with bond")
	return fails


static func _test_matches_your_pace(cfg: Dictionary) -> int:
	var walk := float(cfg["walk_speed"])
	var run := float(cfg["run_speed"])
	var per := { "dist_to_player": 100.0, "follow_near": 44.0, "player_velocity": Vector2(118, 0) }
	var sp := CompanionActions.follow_speed(cfg, per, 1.0)
	var fails := _ok(sp > 118.0 and sp <= float(cfg["steady"]["catch_up_speed"]), "a little behind a walking player, a bonded companion goes a little faster than you (%.0f px/s)" % sp)
	per["dist_to_player"] = 50.0
	fails += _ok(is_equal_approx(CompanionActions.follow_speed(cfg, per, 1.0), walk), "in its place it just walks")
	per["dist_to_player"] = 100.0
	fails += _ok(is_equal_approx(CompanionActions.follow_speed(cfg, per, 0.0), walk), "a fresh one follows as it always did")
	per["player_velocity"] = Vector2.ZERO
	fails += _ok(is_equal_approx(CompanionActions.follow_speed(cfg, per, 1.0), walk), "and when you stand, it walks over")
	per["dist_to_player"] = 400.0
	fails += _ok(is_equal_approx(CompanionActions.follow_speed(cfg, per, 1.0), run), "far behind, it runs")
	return fails


# ── A-5 GaitRough ──

# Walk from `from` to `to` with the gait; returns { arrived, path, time, min_speed, max_speed, first_move }.
static func _walk(g: GaitRough, cfg: Dictionary, from: Vector2, to: Vector2, speed: float, facts: Dictionary, seconds: float = 30.0) -> Dictionary:
	var pos := from
	var vel := Vector2.ZERO
	var path := 0.0
	var t := 0.0
	var lo := INF
	var hi := 0.0
	var first := -1.0
	var max_off := 0.0
	var line := (to - from).normalized()
	while t < seconds and pos.distance_to(to) > 3.0:
		var want := g.desired(DT, pos, to, speed, vel, facts)
		vel = vel.lerp(want, 1.0 - exp(-float(cfg["accel"]) * DT))
		var next := pos + vel * DT
		path += pos.distance_to(next)
		pos = next
		if vel.length() > 1.0 and first < 0.0:
			first = t
		if pos.distance_to(to) > 80.0 and pos.distance_to(from) > 80.0:
			lo = minf(lo, want.length())
			hi = maxf(hi, want.length())
		max_off = maxf(max_off, absf((pos - from).cross(line)))
		t += DT
	return { "arrived": pos.distance_to(to) <= 3.0, "path": path, "time": t, "min_speed": lo, "max_speed": hi, "first_move": first, "off": max_off }


static func _own() -> Dictionary:
	return { "behavior": "wander", "routing": false, "energy": 1.0, "walk_speed": 64.0 }


static func _test_gait_always_arrives(cfg: Dictionary) -> int:
	var all := true
	var worst := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for sd in range(1, 41):
		var from := Vector2(rng.randf_range(-300, 300), rng.randf_range(-300, 300))
		var to := Vector2(rng.randf_range(-300, 300), rng.randf_range(-300, 300))
		var speed := 64.0 if sd % 2 == 0 else 132.0
		var r := _walk(GaitRough.new(cfg["gait"], sd), cfg, from, to, speed, _own())
		all = all and bool(r["arrived"])
		var straight := from.distance_to(to)
		if straight > 100.0:
			worst = maxf(worst, float(r["path"]) / straight)
	var fails := _ok(all, "forty walks, near and far, walking and running: it always arrives")
	fails += _ok(worst < 1.2, "by a road at most a little longer than the straight one (worst x%.2f)" % worst)
	return fails


static func _test_gait_is_uneven_but_bounded(cfg: Dictionary) -> int:
	var r := _walk(GaitRough.new(cfg["gait"], 3), cfg, Vector2.ZERO, Vector2(900, 0), 64.0, _own(), 40.0)
	var amp := float(cfg["gait"]["pace_amp"])
	var fails := _ok(float(r["max_speed"]) - float(r["min_speed"]) > 64.0 * amp * 0.5, "its pace drifts (%.0f to %.0f px/s)" % [float(r["min_speed"]), float(r["max_speed"])])
	fails += _ok(float(r["max_speed"]) <= 64.0 * (1.0 + amp) + 0.01 and float(r["min_speed"]) >= 64.0 * (1.0 - amp) - 0.01, "never by more than a few percent")
	fails += _ok(float(r["off"]) > 3.0 and float(r["off"]) < 80.0, "and its line is a shallow curve, not a ruler's (%.0f px off at most)" % float(r["off"]))
	var a := _walk(GaitRough.new(cfg["gait"], 3), cfg, Vector2.ZERO, Vector2(900, 0), 64.0, _own(), 40.0)
	var b := _walk(GaitRough.new(cfg["gait"], 4), cfg, Vector2.ZERO, Vector2(900, 0), 64.0, _own(), 40.0)
	fails += _ok(is_equal_approx(float(a["path"]), float(r["path"])) and not is_equal_approx(float(a["path"]), float(b["path"])),
		"the same seed walks the same road; another companion walks its own")
	return fails


static func _test_gait_leaves_orders_and_routes_alone(cfg: Dictionary) -> int:
	var g := GaitRough.new(cfg["gait"], 5)
	var exact := true
	var pos := Vector2.ZERO
	for i in 200:
		var want := g.desired(DT, pos, Vector2(500, 200), 132.0, Vector2(100, 0), { "behavior": "guide", "routing": false, "energy": 1.0, "walk_speed": 64.0 })
		exact = exact and want.is_equal_approx((Vector2(500, 200) - pos).normalized() * 132.0)
		pos += want * DT
	var fails := _ok(exact, "under an order it walks straight, at exactly the pace asked")
	g = GaitRough.new(cfg["gait"], 5)
	var routed := g.desired(DT, Vector2.ZERO, Vector2(500, 200), 64.0, Vector2.ZERO, { "behavior": "follow", "routing": true, "energy": 1.0, "walk_speed": 64.0 })
	fails += _ok(routed.is_equal_approx(Vector2(500, 200).normalized() * 64.0), "and a route round a wall is walked exactly")
	fails += _ok(g.desired(DT, Vector2.ZERO, Vector2(1, 0), 64.0, Vector2.ZERO, _own()) == Vector2.ZERO
		and g.desired(DT, Vector2.ZERO, Vector2(500, 0), 0.0, Vector2.ZERO, _own()) == Vector2.ZERO, "asked to stand, it stands")
	return fails


static func _test_gait_starts_a_beat_late(cfg: Dictionary) -> int:
	var lo := INF
	var hi := 0.0
	for sd in range(1, 21):
		var r := _walk(GaitRough.new(cfg["gait"], sd), cfg, Vector2.ZERO, Vector2(300, 0), 64.0, { "behavior": "follow", "routing": false, "energy": 1.0, "walk_speed": 64.0 })
		lo = minf(lo, float(r["first_move"]))
		hi = maxf(hi, float(r["first_move"]))
	var fails := _ok(lo >= float(cfg["gait"]["lag_min"]) - 0.02 and hi <= float(cfg["gait"]["lag_max"]) + 0.1 and hi - lo > 0.05,
		"setting off after you, it starts a beat late, never the same beat (%.2f to %.2f s)" % [lo, hi])
	var tired := _walk(GaitRough.new(cfg["gait"], 7), cfg, Vector2.ZERO, Vector2(300, 0), 64.0, { "behavior": "follow", "routing": false, "energy": 0.0, "walk_speed": 64.0 })
	var fresh := _walk(GaitRough.new(cfg["gait"], 7), cfg, Vector2.ZERO, Vector2(300, 0), 64.0, { "behavior": "follow", "routing": false, "energy": 1.0, "walk_speed": 64.0 })
	fails += _ok(float(tired["first_move"]) > float(fresh["first_move"]), "a tired one is slower off the mark")
	var come := _walk(GaitRough.new(cfg["gait"], 7), cfg, Vector2.ZERO, Vector2(300, 0), 132.0, { "behavior": "come", "routing": false, "energy": 1.0, "walk_speed": 64.0 })
	fails += _ok(float(come["first_move"]) < 0.05, "called, it comes at once")
	return fails
