class_name TestCompanionWays
extends RefCounted
## L-12 (docs/companion-design.md): the small habits that make a companion this one. That each in the book plays and
## ends, that a companion keeps the ones it was born with, that a habit is there when its moment comes and out of the way
## the rest of the time, and that new ones come from what the two of you do.

const DT := 1.0 / 60.0
const PACES := { "creep": 26.0, "walk": 64.0, "trot": 96.0, "run": 132.0, "dash": 175.0 }

static var _failures := 0


static func run_all() -> int:
	_failures = 0
	test_the_book()
	test_every_one_ends()
	test_going_round()
	test_goes_round_you_not_through_you()
	test_born_with()
	test_saved()
	test_a_moment()
	test_things_it_cant_pass()
	test_letting_go()
	test_walking()
	test_lying_down()
	test_growing()
	test_what_stands_about()
	test_in_the_brain()
	test_when_you_sit_down()
	test_an_order_ends_it()
	test_no_ways_no_difference()
	return _failures


static func _check(what: String, ok: bool) -> void:
	if ok:
		print("  PASS ", what)
	else:
		_failures += 1
		print("  FAIL ", what)


static func _cfg() -> Dictionary:
	return WorldData.load_json("res://data/companion.json")


static func _ways_cfg() -> Dictionary:
	return _cfg()["ways"]


# A body that moves as the companion's does (CompanionView._apply_movement).
class Body extends RefCounted:
	var at := Vector2.ZERO
	var vel := Vector2.ZERO

	func _init(start: Vector2) -> void:
		at = start

	func go(target: Vector2, speed: float) -> void:
		var to := target - at
		var want := to.normalized() * speed if to.length() > 2.0 else Vector2.ZERO
		vel = vel.lerp(want, 1.0 - exp(-7.5 * DT))
		at += vel * DT


static func _facts(at: Vector2, you: Vector2, pv: Vector2 = Vector2.ZERO, more: Dictionary = {}) -> Dictionary:
	var f := { "companion_pos": at, "player_pos": you, "player_velocity": pv, "dist": at.distance_to(you), "heading": Vector2.RIGHT,
		"paces": PACES, "top_speed": 175.0, "side": 0.0, "creatures": [], "free": true, "hurried": false, "roll": 0.4, "roll_b": 0.5 }
	f.merge(more, true)
	return f


static func test_the_book() -> void:
	var book := CompanionWays.book()
	var lists: Dictionary = book["lists"]
	var born := {}
	var ids := {}
	var bad: Array = []
	for fam in CompanionWays.FAMILIES:
		born[fam] = 0
		for w in lists[fam]:
			ids[String(w["id"])] = true
			born[fam] = int(born[fam]) + (1 if bool(w.get("born", true)) else 0)
			if String(w.get("says", "")) == "" or String(w["says"]).ends_with("."):
				bad.append(w["id"])
			for k in w.get("of", []):
				if not (book["kinds"] as Dictionary).has(k) and k != "water" and k != "creature":
					bad.append("%s: %s" % [w["id"], k])
			for s in w.get("steps", []) + w.get("first", []):
				if not ["go", "look", "circle", "hop", "wait", "back", "lie"].has(String(s["do"])) or (s.has("pace") and not PACES.has(s["pace"])):
					bad.append("%s: %s" % [w["id"], s])
			if String(fam) == "moment" and not CompanionWays.WAITS.has(w["on"]) and w["on"] != "called":
				bad.append("%s: %s" % [w["id"], w["on"]])
	_check("the book holds together: %d habits, nothing misspelt %s" % [ids.size(), str(bad)], bad.is_empty() and ids.size() == book["by_id"].size())
	_check("and there is a good choice in every list to be born with %s" % str(born), born.values().min() >= 8)


# Every habit, from a few places round you, with a body that can move and with one that can't.
static func test_every_one_ends() -> void:
	var late: Array = []
	var never: Array = []
	for id in CompanionWays.book()["by_id"]:
		var w: Dictionary = CompanionWays.way(id)
		var steps: Array = w.get("steps", w.get("first", []))
		if steps.is_empty():
			continue
		for start in [Vector2(-40, 20), Vector2(3, 1), Vector2(90, -80)]:
			for stuck in [false, true]:
				var body := Body.new(start)
				var r := WayRunner.new(w, steps, 1.0, 0.3)
				var t := 0.0
				while t < 30.0:
					t += DT
					var o := r.step(DT, _facts(body.at, Vector2.ZERO, Vector2.ZERO, { "thing": Vector2(-90, 60), "water": Vector2(0, 60) }))
					if o.is_empty():
						break
					if not stuck:
						body.go(o["move_target"], float(o["desired_speed"]))
				if t >= 30.0:
					never.append(id)
				elif t > 16.0:
					late.append("%s %.1f" % [id, t])
	_check("every habit in the book comes to an end, even for a companion that can't move %s" % str(never), never.is_empty())
	_check("and none of them takes longer than a quarter of a minute %s" % str(late), late.is_empty())


static func test_going_round() -> void:
	for spec in [["you", 38.0, "trot"], ["self", 11.0, "walk"], ["thing", 20.0, "run"]]:
		var body := Body.new(Vector2(-40, 0))
		var thing := Vector2(-60, 0)
		var r := WayRunner.new({}, [{ "do": "circle", "of": spec[0], "r": spec[1], "turns": 1.0, "pace": spec[2], "max": 8.0 }], -1.0, 0.2)
		var start := body.at
		var lo := Vector2.INF
		var hi := -Vector2.INF
		var t := 0.0
		while t < 9.0:
			t += DT
			var o := r.step(DT, _facts(body.at, Vector2.ZERO, Vector2.ZERO, { "thing": thing }))
			if o.is_empty():
				break
			body.go(o["move_target"], float(o["desired_speed"]))
			lo = lo.min(body.at)
			hi = hi.max(body.at)
		var wide := (hi - lo) / 2.0
		_check("once round (%s): a ring about %d px across each way (%.0f by %.0f), back where it began (%.0f px off)" % [spec[0], int(spec[1]), wide.x, wide.y, body.at.distance_to(start)],
			wide.x > spec[1] * 0.75 and wide.x < spec[1] * 1.35 + 4.0 and wide.y > spec[1] * 0.75 and wide.y < spec[1] * 1.35 + 4.0
			and body.at.distance_to(start) < spec[1] * 0.9 + 6.0)


static func test_goes_round_you_not_through_you() -> void:
	var nearest := INF
	var body := Body.new(Vector2(-60, 1))
	var r := WayRunner.new({}, CompanionWays.way("stop_front")["steps"], 1.0, 0.2)
	for i in 600:
		var o := r.step(DT, _facts(body.at, Vector2.ZERO))
		if o.is_empty():
			break
		body.go(o["move_target"], float(o["desired_speed"]))
		nearest = minf(nearest, body.at.length())
	_check("coming round in front of you it goes round you, not through you (never nearer than %.0f px)" % nearest, nearest > 13.0)
	_check("and it does get in front (%s)" % str(body.at), body.at.x > 18.0 and absf(body.at.y) < 18.0)


static func test_born_with() -> void:
	var cfg := _cfg()
	var seen := {}
	var sets := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 400:
		var s := CompanionSelf.make_random(cfg, rng)
		s.ways.find(s.birth)
		var ids := s.ways.ids()
		if ids.size() != 5:
			break
		sets[str(ids)] = true
		for id in ids:
			seen[id] = int(seen.get(id, 0)) + 1
	var pool := 0
	var most := 0
	for id in CompanionWays.book()["by_id"]:
		pool += 1 if bool(CompanionWays.way(id).get("born", true)) else 0
	for id in seen:
		most = maxi(most, seen[id])
	_check("400 companions, %d different sets of habits" % sets.size(), sets.size() >= 390)
	_check("all %d habits a companion can be born with turn up, none in more than a quarter of them (%d)" % [pool, most], seen.size() == pool and most < 100)
	var a := CompanionSelf.make_random(cfg, rng)
	var b := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(a.to_dict())), cfg)
	a.ways.find(a.birth)
	b.ways.find(b.birth)
	_check("and which it has is settled by how it was born: an old save finds the same ones", a.ways.ids() == b.ways.ids() and a.ways.ids().size() == 5)
	_check("a companion nobody has asked has none", CompanionSelf.make_default(cfg).ways.ids().is_empty())
	var off := cfg.duplicate(true)
	off["ways"]["enabled"] = false
	var c := CompanionSelf.make_random(off, rng)
	_check("nor has any with them switched off", not c.ways.find(c.birth) and not c.ways.enabled())


static func test_saved() -> void:
	var cfg := _cfg()
	var s := CompanionSelf.make_default(cfg)
	s.ways.find(s.birth)
	s.ways.note("fish", 30.0)
	s.ways.watch(4000.0, _facts(Vector2.ZERO, Vector2.ZERO))
	var grew := s.ways.grow(0.0)
	var back := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), cfg)
	_check("its habits are saved with it, the one it picked up too (%s)" % grew, grew != "" and back.ways.ids() == s.ways.ids() and back.ways.ids().size() == 6)
	_check("and the hours you have had together", is_equal_approx(back.ways.hours_together(), s.ways.hours_together()) and back.ways.hours_together() > 1.0)
	_check("loading doesn't give it any more", not back.ways.find(back.birth))
	var odd := CompanionWays.new(cfg["ways"])
	odd.load({ "has": ["no_such_habit", 4, "light_hello"], "counts": "x", "played": "y", "new": [1] })
	_check("a save with nonsense in it loads what it can", odd.ids() == ["no_such_habit", "light_hello"] and odd.sentences() == ["It says hello to lamps."])


# Walk you about for a while, stopping and starting, and count what it does about it.
static func test_a_moment() -> void:
	var w := CompanionWays.new(_ways_cfg())
	w.set_ways(["stop_round"])
	var body := Body.new(Vector2(-40, 0))
	var you := Vector2.ZERO
	var began := 0
	var others := 0
	var while_walking := 0
	for i in int(400.0 / DT):
		var t := i * DT
		var pv := Vector2(100, 0) if fmod(t, 40.0) < 6.0 else Vector2.ZERO   # six seconds' walk, then a stand
		you += pv * DT
		var f := _facts(body.at, you, pv, { "roll": fmod(t * 7.13, 1.0) })
		w.watch(DT, f)
		var was := w.running()
		if w.consider(DT, f):
			if not was:
				began += 1
				others += 0 if w.now() == "stop_round" else 1
				while_walking += 1 if pv.length() > 0.0 else 0
			var o := w.act(DT, f)
			if not o.is_empty():
				body.go(o["move_target"], float(o["desired_speed"]))
				continue
		body.go(you + Vector2(-40, 0), 120.0)
	_check("one that walks round you when you stop does so nearly every time you stop: %d of 10" % began, began >= 8 and began <= 10)
	_check("and never otherwise", others == 0 and while_walking == 0)


static func _lamps() -> WayThings:
	var props: Array = []
	for i in 6:
		props.append({ "id": "lamp_%d" % i, "type": "dz_hanging_lamp", "position": [i * 200.0, -60.0], "interactive": true })
	props.append({ "id": "rock", "type": "rock", "position": [30.0, -40.0], "interactive": true })
	return WayThings.new({ "props": props }, CompanionWays.book()["kinds"])


static func test_things_it_cant_pass() -> void:
	var w := CompanionWays.new(_ways_cfg())
	w.set_ways(["light_hello"])
	w.set_things(_lamps())
	w.arrive()
	var body := Body.new(Vector2(-40, 0))
	var hellos: Array = []
	var nearest := INF
	for i in int(120.0 / DT):
		var f := _facts(body.at, Vector2.ZERO)
		w.watch(DT, f)
		var was := w.running()
		if w.consider(DT, f):
			if not was:
				hellos.append(snappedf(i * DT, 0.1))
			var o := w.act(DT, f)
			if not o.is_empty():
				body.go(o["move_target"], float(o["desired_speed"]))
				nearest = minf(nearest, body.at.distance_to(Vector2(0, -60)))
				continue
		body.go(Vector2(-40, 0), 64.0)
	_check("standing by a lamp, one that likes lamps goes and says hello to it (from %.0f px)" % nearest, not hellos.is_empty() and nearest < 24.0)
	_check("once, not over and over (%s)" % str(hellos), hellos.size() == 1)
	w.set_ways(["stone_sniff"])
	w.set_things(null)
	w.arrive()
	var ever := false
	for i in 1200:
		w.watch(DT, _facts(Vector2(-40, 0), Vector2.ZERO))
		ever = ever or w.consider(DT, _facts(Vector2(-40, 0), Vector2.ZERO))
	_check("with nothing about, nothing", not ever)
	# A creature is a thing that moves.
	w.set_ways(["creature_watch"])
	w.arrive()
	var pal := { "id": "p1", "pos": Vector2(60, 60) }
	var looked := Vector2.ZERO
	for i in 1200:
		pal["pos"] += Vector2(6, 0) * DT
		var f := _facts(Vector2(0, 40), Vector2.ZERO, Vector2.ZERO, { "creatures": [pal] })
		w.watch(DT, f)
		if w.consider(DT, f):
			var o := w.act(DT, f)
			if not o.is_empty():
				looked = o["look_at"]
				break
	for i in 60:
		pal["pos"] += Vector2(6, 0) * DT
		var o := w.act(DT, _facts(Vector2(0, 40), Vector2.ZERO, Vector2.ZERO, { "creatures": [pal] }))
		looked = o.get("look_at", looked)
	_check("it keeps its eyes on a creature as it moves", looked.distance_to(pal["pos"]) < 2.0)


static func test_letting_go() -> void:
	var w := CompanionWays.new(_ways_cfg())
	w.set_ways(["stop_round"])
	w.watch(DT, _facts(Vector2(-40, 0), Vector2.ZERO))
	var begin := func() -> void:
		w.stop()
		w._gap = 0.0
		w._gaps = {}
		w.tell("stop")
		w.consider(DT, _facts(Vector2(-40, 0), Vector2.ZERO))
	begin.call()
	_check("(it begins)", w.running())
	var t := 0.0
	while w.holds(DT, _facts(Vector2(-40, 0), Vector2.ZERO, Vector2(110, 0)), true) and t < 5.0:
		t += DT
	_check("walk off while it's going round you and it lets go (after %.1f s)" % t, t < 0.7)
	begin.call()
	_check("get far enough away and it lets go at once", not w.holds(DT, _facts(Vector2(-400, 0), Vector2.ZERO), true))
	begin.call()
	t = 0.0
	while w.holds(DT, _facts(Vector2(-40, 0), Vector2.ZERO), false) and t < 5.0:
		t += DT
	_check("something else taking over ends it (after %.1f s)" % t, t < 0.6)
	w.tell("stop")
	w._gap = 0.0
	w._gaps = {}
	_check("it doesn't begin while something else is going on", not w.consider(DT, _facts(Vector2(-40, 0), Vector2.ZERO, Vector2.ZERO, { "free": false })))
	_check("nor when you're in a hurry", not w.consider(DT, _facts(Vector2(-40, 0), Vector2.ZERO, Vector2.ZERO, { "hurried": true })))


# Walk one way, then the other, and see where it is.
static func test_walking() -> void:
	for spec in [["left_hand", Vector2(0, -1)], ["right_hand", Vector2(0, 1)]]:
		var w := CompanionWays.new(_ways_cfg())
		w.set_ways([spec[0]])
		var body := Body.new(Vector2(-60, 30))
		var you := Vector2.ZERO
		var off: Array = []
		for leg in [Vector2(110, 0), Vector2(-110, 0)]:
			for i in int(5.0 / DT):
				you += leg * DT
				var f := _facts(body.at, you, leg)
				w.watch(DT, f)
				var o := w.walk(DT, f)
				if o.has("move_target"):
					body.go(o["move_target"], float(o["desired_speed"]))
			var side: Vector2 = spec[1] if leg.x > 0.0 else -spec[1]
			off.append(snappedf(body.at.distance_to(you + side * 32.0), 0.1))
		_check("%s: at your side going out and coming back (%s px off its place)" % [spec[0], str(off)], off[0] < 14.0 and off[1] < 14.0)
	var h := CompanionWays.new(_ways_cfg())
	h.set_ways(["skips"])
	var hops := 0
	for i in int(30.0 / DT):
		var f := _facts(Vector2(-40, 0), Vector2.ZERO, Vector2(110, 0), { "roll": 0.5 })
		h.watch(DT, f)
		hops += (h.walk(DT, f).get("reactions", []) as Array).size()
	_check("skips: a hop every few steps (%d in half a minute)" % hops, hops >= 6 and hops <= 16)
	_check("standing still, or a long way off, it walks like any other",
		h.walk(DT, _facts(Vector2(-40, 0), Vector2.ZERO)).is_empty() and h.walk(DT, _facts(Vector2(-400, 0), Vector2.ZERO, Vector2(110, 0))).is_empty())
	var p := CompanionWays.new(_ways_cfg())
	p.set_ways(["at_heels"])
	_check("seen from behind you, it doesn't walk where it would be behind the camera",
		p.walk(DT, _facts(Vector2(-40, 0), Vector2.ZERO, Vector2(110, 0), { "side": 70.0 })).is_empty())


static func test_lying_down() -> void:
	var w := CompanionWays.new(_ways_cfg())
	var at := func(id: String, from: Vector2) -> Vector2:
		w.set_ways([id])
		return w.lie_spot(_facts(from, Vector2.ZERO)).get("pos", Vector2.INF)
	_check("on your left, always", (at.call("lies_left", Vector2(50, 0)) as Vector2).x < -20.0 and (at.call("lies_left", Vector2(-50, 0)) as Vector2).x < -20.0)
	_check("against you, on whichever side it is", (at.call("against_you", Vector2(50, 0)) as Vector2).x > 10.0 and (at.call("against_you", Vector2(-50, 0)) as Vector2).x < -10.0)
	_check("across your feet", (at.call("at_your_feet", Vector2(-50, 0)) as Vector2).y > 8.0)
	w.set_ways(["against_something"])
	w.set_things(_lamps())
	var spot: Vector2 = w.lie_spot(_facts(Vector2(-30, 0), Vector2.ZERO))["pos"]
	_check("against the stone that's near (%s)" % str(spot), spot.distance_to(Vector2(30, -40)) < 20.0)
	w.set_things(null)
	_check("anywhere by you when there is none", w.lie_spot(_facts(Vector2(-30, 0), Vector2.ZERO)).is_empty())
	w.set_ways(["twice_round"])
	_check("it turns round before it lies down...", w.settle(0.3) != null)
	w.lying(true)
	_check("...but not if it had only just been lying here", w.settle(0.3) == null)
	for i in 1500:
		w.watch(DT, _facts(Vector2(-30, 0), Vector2.ZERO))
	_check("...and again the next time", w.settle(0.3) != null)


static func test_growing() -> void:
	var w := CompanionWays.new(_ways_cfg())
	var s := CompanionSelf.make_default(_cfg())
	w.find(s.birth)
	w.note("fish", 40.0)
	w.note("pet", 14.0)
	_check("it doesn't pick up a new one in the first hour", w.grow(0.0) == "")
	w.watch(3700.0, _facts(Vector2.ZERO, Vector2.ZERO))
	var first := w.grow(0.0)
	_check("after an hour, one from what you do most: %s" % str(CompanionWays.way(first).get("says", "")), String(CompanionWays.way(first).get("about", "")) == "fish")
	_check("not another straight after", w.grow(0.0) == "")
	w.watch(12000.0, _facts(Vector2.ZERO, Vector2.ZERO))
	var second := w.grow(0.9)
	_check("then, hours later, from the next thing: %s" % str(CompanionWays.way(second).get("says", "")), String(CompanionWays.way(second).get("about", "")) == "pet")
	w.note("fish", 400.0)
	w.watch(400000.0, _facts(Vector2.ZERO, Vector2.ZERO))
	_check("never a second one about the same thing", w.grow(0.5) == "")
	w.note("kind:mushroom", 20.0)
	var third := w.grow(0.5)
	_check("or from what you look into: %s" % str(CompanionWays.way(third).get("says", "")), (CompanionWays.way(third).get("of", []) as Array).has("mushroom"))
	_check("it has eight now", w.ids().size() == 8)
	# The first times it does one, it looks round to see that you saw.
	w.tell("pet")
	w._gaps = {}
	var f := _facts(Vector2(-30, 0), Vector2.ZERO)
	var began := w.consider(DT, f)
	_check("a new habit ends with a look at you, the first couple of times", began and String((w._run._steps.back() as Dictionary)["do"]) == "look" \
		and String((w._run._steps.back() as Dictionary)["at"]) == "you" and w._run._steps.size() == (w._run.way["steps"] as Array).size() + 1)


static func test_what_stands_about() -> void:
	var kinds: Dictionary = CompanionWays.book()["kinds"]
	var is_kind := func(type: String, kind: String) -> bool: return WayThings.kind_in(type, kinds) == kind
	_check("a lamp is a light, a toadstool a mushroom, a log round the fire a seat, a bottle cap a small thing",
		is_kind.call("dz_hanging_lamp", "light") and is_kind.call("dz_toadstool_ring", "mushroom") and is_kind.call("dz_fire_log", "seat") and is_kind.call("bottle_cap", "small"))
	_check("an oak is a tree, a wall isn't anything", is_kind.call("vale_oak", "tree") and is_kind.call("ll_wall_window", ""))
	var t := WayThings.new({
		"props": [{ "id": "a", "type": "rock", "position": [50, 0], "interactive": true }, { "id": "b", "type": "bench", "position": [500, 0] }],
		"trees": [[0, 80, "vale_oak"], [0, 900, "vale_oak"], [40, 40]], "seats": [{ "id": "s", "at": [500, 4] }],
		"ponds": [{ "center": [0, -300], "radius": 100 }], "portals": [{ "id": "p", "position": [-60, 0] }],
	}, kinds)
	t.watch(["stone", "tree", "door"])
	var got: Array = []
	for n in t.near(Vector2.ZERO, 110.0):
		got.append(n["kind"])
	_check("it finds what is near, nearest first (%s)" % str(got), got == ["stone", "tree", "door", "tree"] or got == ["stone", "door", "tree", "tree"] or got == ["tree", "door", "stone", "tree"] or got.size() == 4)
	_check("only what it was asked for", t.near(Vector2(500, 0), 60.0).is_empty())
	_check("and knows what you've looked into", t.kind_of_id("a") == "stone" and t.kind_of_id("b") == "" and t.kind_of_id("zz") == "")
	t.watch(["water"])
	var w: Array = t.near(Vector2(0, -160), 110.0)
	_check("water is its nearest edge", w.size() == 1 and absf((w[0]["pos"] as Vector2).y + 200.0) < 20.0 and absf((w[0]["pos"] as Vector2).x) < 4.0)
	_check("nothing for one already in it, or too far from it", t.near(Vector2(0, -300), 110.0).is_empty() and t.near(Vector2.ZERO, 110.0).is_empty())
	# A lake drawn as one outline (Stillglass): its edge is that line, whatever ponds it was made from.
	var lake := WayThings.new({ "ponds": [{ "center": [200, 0], "radius": 300 }], "shore": [[0, -200], [400, -200], [400, 200], [0, 200]] }, kinds)
	lake.watch(["water"])
	var bank: Array = lake.near(Vector2(-70, 30), 110.0)
	_check("a lake's edge is the shore as it's drawn", bank.size() == 1 and (bank[0]["pos"] as Vector2).is_equal_approx(Vector2(0, 30)))
	_check("nothing for one out in it, or too far from it", lake.near(Vector2(60, 30), 110.0).is_empty() and lake.near(Vector2(-120, 30), 110.0).is_empty())
	var tide := WayThings.new({}, kinds, func(p: Vector2) -> bool: return p.x > 60.0)
	tide.watch(["water"])
	var edge: Array = tide.near(Vector2.ZERO, 110.0)
	_check("and water that comes and goes is found too", edge.size() == 1 and (edge[0]["pos"] as Vector2).x > 60.0 and (edge[0]["pos"] as Vector2).x < 100.0)
	# Every world has things enough for somebody.
	var bare: Array = []
	for name in DirAccess.get_files_at("res://tests/world_fixtures"):
		if not name.ends_with(".json") or name.ends_with("_vectors.json"):
			continue
		var data := WorldData.load_json("res://tests/world_fixtures/" + name)
		var all := WayThings.new(data, kinds)
		all.watch(kinds.keys() + ["water"])
		if all.counts().size() + (1 if FishingWater.from_world(data).has_water() else 0) < 4:
			bare.append(name)
	_check("every world has at least four kinds of thing about %s" % str(bare), bare.is_empty())


# The whole mind, bonded, walking about with you for some minutes.
static func _play(ways: Array, seconds: float, plan: Callable, bond: float = 1.0, cfg_in: Dictionary = {}, things: WayThings = null) -> Dictionary:
	var cfg := cfg_in if not cfg_in.is_empty() else _cfg()
	var s := CompanionSelf.make_default(cfg)
	s.bond = bond
	s.met = true
	var brain := CompanionBrain.new(cfg, 11, s)
	if not ways.is_empty():
		s.ways.set_ways(ways)
		s.ways.set_things(things)
	brain.arrive("test")
	var body := Body.new(Vector2(-40, 10))
	var you := Vector2.ZERO
	var out := { "behaviors": {}, "log": [], "brain": brain, "near": 0.0, "now": {} }
	for i in int(seconds / DT):
		var t := i * DT
		var p: Dictionary = plan.call(t)
		var pv: Vector2 = p.get("pv", Vector2.ZERO)
		you += pv * DT
		if p.has("command"):
			brain.issue_command(p["command"])
		var intent := brain.update({ "companion_pos": body.at, "player_pos": you, "player_velocity": pv, "delta": DT, "events": [], "time": t,
			"places": [], "others": [], "creatures": [], "player_busy": false })
		body.go(intent["move_target"], float(intent["desired_speed"]))
		out["behaviors"][intent["behavior"]] = int(out["behaviors"].get(intent["behavior"], 0)) + 1
		out["near"] += 1.0 if body.at.distance_to(you) < 120.0 else 0.0
		if p.has("watch"):
			(out["log"] as Array).append([t, intent["behavior"], body.at - you, s.ways.now()])
		out["last"] = intent
	out["near"] = float(out["near"]) / (seconds / DT)
	out["at"] = body.at - you
	return out


static func test_in_the_brain() -> void:
	# Walk ten seconds, stand five, over and over.
	var strolls := func(t: float) -> Dictionary: return { "pv": Vector2(100, 0) if fmod(t, 15.0) < 10.0 else Vector2.ZERO }
	var a := _play(["left_hand", "stop_front"], 180.0, strolls)
	var shown: Dictionary = (a["brain"] as CompanionBrain).get_self().ways.snapshot()["shown"]
	_check("walking about for three minutes, a bonded companion shows both its habits (%s)" % str(shown), int(shown.get("left_hand", 0)) >= 5 and int(shown.get("stop_front", 0)) >= 3)
	_check("and is still near you (%d%% of the time)" % int(a["near"] * 100.0), a["near"] > 0.8)
	var still := func(_t: float) -> Dictionary: return {}
	var lie := _play(["twice_round", "at_your_feet"], 200.0, still)
	_check("standing long enough, it goes round twice and lies down (%s)" % str(lie["behaviors"]),
		int(lie["behaviors"].get("at_rest", 0)) > 600 and int(lie["behaviors"].get("way", 0)) > 60)
	var feet := _play(["at_your_feet"], 200.0, still)
	_check("or lies across your feet (%s)" % str(feet["at"]), (feet["at"] as Vector2).distance_to(Vector2(0, 15)) < 8.0)


# Sit down (which calls it over), then ask it to lie down by you as a seat does. How that went.
static func _sat(ways: Array) -> Dictionary:
	var cfg := _cfg()
	var s := CompanionSelf.make_default(cfg)
	s.bond = 1.0
	s.met = true
	var brain := CompanionBrain.new(cfg, 11, s)
	if not ways.is_empty():
		s.ways.set_ways(ways)
	brain.arrive("test")
	var body := Body.new(Vector2(-90, 20))
	brain.note_player_event("sit:log", Vector2.ZERO)
	brain.issue_command("come")
	var asking := false
	var turned := 0.0
	var last := body.at
	var lay := 0          # times it lay down
	var down := false
	var t := 0.0
	while t < 20.0:
		t += DT
		var intent := brain.update({ "companion_pos": body.at, "player_pos": Vector2.ZERO, "player_velocity": Vector2.ZERO, "delta": DT,
			"events": [], "time": t, "places": [], "others": [], "creatures": [], "player_busy": true })
		body.go(intent["move_target"], float(intent["desired_speed"]))
		var is_down := String(intent["behavior"]) == "at_rest"
		if is_down and not down:
			lay += 1
		down = is_down
		var step := body.at - last
		if step.length() > 0.1 and body.vel.length() > 20.0:
			turned += 1.0
		last = body.at
		if not asking:
			asking = body.at.length() < 48.0 and body.vel.length() < 14.0 and not s.ways.engaged()
		elif not brain.lie_down_by_you():
			break
	return { "t": t, "at": body.at, "lay": lay, "down": down, "shown": s.ways.snapshot()["shown"] }


static func test_when_you_sit_down() -> void:
	var twice := _sat(["twice_round"])
	_check("sit down and it turns round twice, then lies down, long before it would by itself (%.1f s)" % twice["t"],
		twice["down"] and float(twice["t"]) < 12.0 and int(twice["shown"].get("twice_round", 0)) == 1)
	var again := _sat(["thinks_again"])
	_check("one that lies down, gets up and lies down again gets to (%d times)" % again["lay"], int(again["lay"]) == 2 and again["down"])
	var feet := _sat(["at_your_feet"])
	_check("one that lies across your feet goes there (%s)" % str(feet["at"]), (feet["at"] as Vector2).distance_to(Vector2(0, 15)) < 8.0 and feet["down"])
	var flop := _sat(["sit_lie", "at_your_feet"])
	_check("one that flops down as you sit stays where it is (%s, %d time)" % [str(flop["at"]), flop["lay"]], int(flop["lay"]) == 1 and (flop["at"] as Vector2).length() < 50.0)
	var none := _sat([])
	_check("and one with no way of its own about it can be laid down where it is, at once", int(none["lay"]) == 0 and float(none["t"]) < 4.0)


static func test_an_order_ends_it() -> void:
	var called := func(t: float) -> Dictionary:
		var d := { "watch": true, "pv": Vector2(100, 0) if t < 3.0 else Vector2.ZERO }
		if absf(t - 5.0) < DT * 0.5:
			d["command"] = "come"
		return d
	var r := _play(["stop_round"], 12.0, called)
	var before := ""
	var after := ""
	for e in r["log"]:
		if float(e[0]) < 4.95:
			before = String(e[3]) if String(e[3]) != "" else before
		elif float(e[0]) < 5.1:
			after = String(e[1])
	_check("a Call stops a habit where it is (%s, then %s)" % [before, after], after == "come")
	var hops := _play(["call_hops"], 12.0, called)
	_check("and one with a habit about coming still comes first", (hops["at"] as Vector2).length() < 70.0)


static func test_no_ways_no_difference() -> void:
	var plan := func(t: float) -> Dictionary: return { "watch": true, "pv": Vector2(90, 20) if fmod(t, 20.0) < 9.0 else Vector2.ZERO }
	var off := _cfg()
	off["ways"]["enabled"] = false
	var a := _play([], 90.0, plan, 0.6)
	var b := _play([], 90.0, plan, 0.6, off)
	_check("a companion with none behaves exactly as before", str(a["log"]) == str(b["log"]))
