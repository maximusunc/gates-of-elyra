class_name TestCompanionTries
extends RefCounted
## L-14 (docs/companion-design.md): the small cheeky things it does to see what you'll do. That each in the book plays
## and ends whatever you do about it, that what you do is read rightly, that it does more of what you like and drops what
## you don't, and that it is never in your way.

const DT := 1.0 / 30.0
const PACES := { "creep": 24.0, "walk": 64.0, "trot": 96.0, "run": 132.0, "dash": 175.0, "sprint": 215.0, "bolt": 270.0 }
const WALK := 118.0
## One world's worth of somewhere to hide: a fir a little way to your right, and some more off to the east.
const WOOD := { "world_id": "vale", "trees": [[110, 30, "vale_fir_a"], [500, 20, "vale_fir_a"], [780, -40, "vale_fir_a"], [1040, 30, "vale_fir_a"]] }

static var _failures := 0


static func run_all() -> int:
	_failures = 0
	test_the_book()
	test_somewhere_to_hide()
	test_the_table_of_trees()
	test_every_one_ends()
	test_hiding()
	test_chasing()
	test_out_of_reach()
	test_in_your_path()
	test_behind_your_back()
	test_a_disguise()
	test_what_you_did_about_it()
	test_not_there()
	test_learning()
	test_the_same_again()
	test_which_and_when()
	test_first_thing_somewhere()
	test_saved()
	test_in_the_brain()
	test_a_pet_reaches_it()
	return _failures


static func check(ok: bool, what: String) -> void:
	if ok:
		print("  PASS  ", what)
	else:
		_failures += 1
		print("  FAIL  ", what)


static func _cfg() -> Dictionary:
	return WorldData.load_json("res://data/companion.json")["tries"]


# A companion with its tricks, a tree or four, and you standing at the origin: everything a trick can see, and a body
# that goes where it's told.
class Stage:
	var t: CompanionTries
	var at := Vector2(-40, 10)
	var v := Vector2.ZERO
	var you := Vector2.ZERO
	var walk := Vector2.ZERO        # which way you're going, px/s
	var time := 0.0
	var over := {}                  # facts to put in place of the usual ones
	var out := {}                   # the last intent
	var reactions: Array = []
	var guises: Array = []
	var was_hidden := false
	var sat := false
	var there := true               # you're holding the phone, and touch it now and then
	var stays := false              # it's standing where it is, rather than keeping up with you
	var rng := RandomNumberGenerator.new()

	func _init(cfg: Dictionary, seed_value: int = 7) -> void:
		rng.seed = seed_value
		t = CompanionTries.new(cfg)
		t.find({ "curiosity": 0.5, "energy": 0.5, "clinginess": 0.5 })
		t.places = HidingPlaces.new(TestCompanionTries.WOOD)

	func facts() -> Dictionary:
		var f := {
			"companion_pos": at, "player_pos": you, "player_velocity": walk, "dist": at.distance_to(you), "paces": TestCompanionTries.PACES,
			"bond": 1.0, "play": 1.0, "energy": 1.0, "free": true, "hurried": false, "busy": false, "listening": false, "seen": true,
			"side": 0.0, "wearing": "fox", "shapes": ["fox", "cat", "rabbit", "bird", "wolf"],
			"creatures": [{ "id": "p1", "pos": Vector2(-120, 60), "species": "rabbit" }],
			"taps": 1 if there and fmod(time, 9.0) < TestCompanionTries.DT else 0, "roll": rng.randf(), "roll_b": rng.randf(),
		}
		f.merge(over, true)
		return f

	## One frame. True while it's playing something.
	func step() -> bool:
		var dt: float = TestCompanionTries.DT
		time += dt
		you += walk * dt
		var f := facts()
		t.watch(dt, f)
		var on := t.holds(dt, f, true) if t.running() else t.consider(dt, f)
		out = t.act(dt, f) if on else {}
		var want := Vector2.ZERO
		if not out.is_empty():
			for r in out["reactions"]:
				reactions.append(r)
			var to: Vector2 = out["move_target"] - at
			if to.length() > 2.0:
				want = to.normalized() * float(out["desired_speed"])
		elif at.distance_to(you) > 60.0 and not stays:
			want = (you - at).normalized() * 165.0   # keeps up with you, as it does
		v = v.lerp(want, 1.0 - exp(-7.5 * dt))
		at += v * dt
		was_hidden = was_hidden or t.hidden()
		sat = sat or t.sits()
		if t.guise() != "" and not guises.has(t.guise()):
			guises.append(t.guise())
		return t.running()

	func run(seconds: float) -> void:
		for i in int(seconds / TestCompanionTries.DT):
			step()

	## Have it play this one now, doing `what` about it (called each frame with this stage; it sets `walk`), and see it
	## through until it has made of it what it will. Returns how long the trick itself lasted.
	func play(id: String, what: Callable = Callable()) -> float:
		var when := String(CompanionTries.trick(id)["when"])
		walk = Vector2.ZERO
		you = Vector2.ZERO
		at = Vector2(-40, 10)
		run(3.0)
		if when == "walk":
			walk = Vector2(TestCompanionTries.WALK, 0)
			run(1.5)
			you = Vector2.ZERO
			at = Vector2(-50, 10)
		t.ask_for(id)
		if when == "near":
			at = you + Vector2(130, 0)
			v = Vector2.ZERO
			stays = true
			run(1.0)
			walk = Vector2(TestCompanionTries.WALK, 0)
		var began := -1.0
		for i in int(75.0 / TestCompanionTries.DT):
			var on := step()
			if on and began < 0.0:
				began = time
				stays = false
			if began >= 0.0:
				if what.is_valid():
					what.call(self)
				if not on:
					break
		var lasted := time - began if began >= 0.0 else -1.0
		for i in int(6.0 / TestCompanionTries.DT):
			if what.is_valid():
				what.call(self)
			step()
			if t.last_one() == id and not t.running() and t.snapshot()["watching"] == "":
				break
		return lasted


static func _nothing(s: Stage) -> void:
	s.walk = Vector2.ZERO


static func _go_to_it(s: Stage) -> void:
	var to := s.at - s.you
	s.walk = to.normalized() * WALK if to.length() > 24.0 else Vector2.ZERO


static func _walk_off(s: Stage) -> void:
	s.walk = Vector2(0, -WALK)


static func _carry_on(_s: Stage) -> void:
	pass


# Right by it, on your way to somewhere beyond.
static func _walk_past(s: Stage) -> void:
	if s.walk == Vector2.ZERO:
		s.walk = (s.at - s.you).normalized() * WALK


static func _ids() -> Array:
	return CompanionTries.book()["list"].map(func(t): return String(t["id"]))


static func test_the_book() -> void:
	print("TestCompanionTries")
	var verbs := ["go", "look", "circle", "hop", "wait", "back", "lie", "hide", "bow", "tease", "behind", "block", "stalk", "wear", "unwear", "pretend"]
	var bad: Array = []
	var seen: Array = []
	for t in CompanionTries.book()["list"]:
		var id := String(t["id"])
		if seen.has(id) or String(t["says"]) == "" or not (String(t["when"]) in ["stand", "walk", "near"]):
			bad.append(id)
		seen.append(id)
		for n in t.get("needs", []):
			if not (n in ["hide", "shape", "them"]):
				bad.append(id + ": needs " + str(n))
		for y in t.get("yes", []):
			if not (y in ["come", "stop", "turn", "face", "call"]):
				bad.append(id + ": yes " + str(y))
		for s in t["steps"]:
			if not verbs.has(String(s["do"])) or (s.has("pace") and not PACES.has(s["pace"])) or (s.has("if") and not (s["if"] in ["yes", "no"])):
				bad.append(id + ": " + str(s))
	check(bad.is_empty() and seen.size() >= 10, "every trick in the book is made of steps it knows (%d of them) %s" % [seen.size(), str(bad)])


static func test_somewhere_to_hide() -> void:
	var p := HidingPlaces.new(WOOD)
	var near := p.near(Vector2(100, 0), 60.0)
	check(p.size() == 4 and near.size() == 1 and (near[0]["foot"] as Vector2) == Vector2(110, 30), "it knows the trees near it")
	check((near[0]["spot"] as Vector2).x == 110.0 and (near[0]["spot"] as Vector2).y < 30.0 - 12.0 and float(near[0]["lean"]) >= 8.0,
		"to hide it stands behind one, clear of its trunk, and it has to lean out to look")
	var cut := HidingPlaces.new(WOOD, func(i: int) -> bool: return i != 0)
	check(not cut.open(cut.near(Vector2(100, 0), 60.0)[0]), "a tree you have felled hides nothing")
	var blocked := HidingPlaces.new(WOOD, Callable(), func(at: Vector2) -> bool: return at.x > 200.0)
	check(not blocked.open(blocked.near(Vector2(100, 0), 60.0)[0]), "nor does one with something else behind it")
	var inside := WOOD.duplicate()
	inside["view"] = { "projection": "perspective" }
	check(HidingPlaces.new(inside).size() == 0, "seen from among them, no tree is a hiding place")
	check(HidingPlaces.new({ "world_id": "home", "trees": [[0, 0]] }).size() == 1, "your own home has its trees too")


# data/cover.json was measured from the pictures of the trees as they were then. The mark it keeps of each world is of just
# those pictures (tools/gen_cover.py, mark_of), so a world redrawn since, or a new one, shows up here.
static func test_the_table_of_trees() -> void:
	const SEEN_FROM_INSIDE := ["farmeadow", "glyphfall", "kit_test"]   # the tool leaves these out
	var marks: Dictionary = WorldData.load_json(HidingPlaces.TABLE).get("_of", {})
	var stale: Array = []
	var looked := {}
	for file in DirAccess.get_files_at("res://tests/world_fixtures"):
		var data := WorldData.load_json("res://tests/world_fixtures/" + file) if file.ends_with(".json") else {}
		var world := String(data.get("world_id", ""))
		if (data.get("trees", []) as Array).is_empty() or SEEN_FROM_INSIDE.has(world) or looked.has(world):
			continue
		looked[world] = true
		var kinds := {}
		for t in (data["trees"] as Array) + (data.get("border_trees", []) as Array):
			kinds[String(t[2]) if (t as Array).size() > 2 else "tree"] = "tree"
		for l in data.get("landmarks", []):
			kinds[String(l.get("type", "great_tree"))] = "great_tree"
		var style := ArtStyle.load_style("res://data/art.json", data.get("art", {}))
		var names: Array = kinds.keys()
		names.sort()
		var said := PackedStringArray()
		for kind in names:
			var art := style.entity(kind)
			if art.is_empty():
				art = style.entity(kinds[kind])
			for v in art.get("variants", [{}]):
				var one := ArtStyle.deep_merge(art, v)
				if one.has("picture"):          # (one of a world's own: Nocthollow's and the Riverbank's in one sheet, Loftreach's a file each)
					var ground := style.entity("ground")
					var file_of: String = { "oil": String(ground.get("tiles", "")) + String(one["picture"]) + "@3x.png", "clay": String(ground.get("tiles", "")) + "things.png" } \
						.get(String(ground.get("render", "")), "res://assets/sprites/glow/things.png")
					said.append(kind + String(one["picture"]) + FileAccess.get_md5(file_of))
					continue
				for key in ["trunk", "canopy"] if one.has("trunk") and one.has("canopy") else ["sprite"]:
					if one.has(key) and FileAccess.file_exists(String(one[key])):
						said.append(kind + FileAccess.get_md5(String(one[key])))
		if String(marks.get(world, "")) != "|".join(said).md5_text().left(8):
			stale.append(world)
	check(looked.size() >= 20 and stale.is_empty(),
		"it knows the trees of all %d worlds as they are drawn now (if not, run tools/gen_cover.py) %s" % [looked.size(), str(stale)])


static func test_every_one_ends() -> void:
	var stuck: Array = []
	var never: Array = []
	var longest := ""
	var most := 0.0
	for id in _ids():
		for what in [_nothing, _go_to_it, _walk_off, _carry_on]:
			var s := Stage.new(_cfg())
			var lasted := s.play(id, what)
			if lasted < 0.0:
				never.append(id)
			elif lasted > 31.0:
				stuck.append("%s %.0fs" % [id, lasted])
			if lasted > most:
				most = lasted
				longest = id
	check(never.is_empty(), "every trick begins when you do what it waits for %s" % str(never))
	check(stuck.is_empty(), "and ends, whatever you do about it (the longest, %s, %.0f s) %s" % [longest, most, str(stuck)])


static func test_hiding() -> void:
	var s := Stage.new(_cfg())
	var leant := [0]
	var seen_you := [0]
	s.play("hide", func(st: Stage) -> void:
		st.walk = Vector2.ZERO
		if st.t.hidden() and absf(st.at.x - 110.0) > 7.0:
			leant[0] += 1
			if (st.out["look_at"] as Vector2) == st.you:
				seen_you[0] += 1)
	check(s.was_hidden, "it goes and hides behind a tree")
	check(leant[0] > 10 and seen_you[0] > 5, "and leans out now and then to see what you're doing")
	check(s.at.distance_to(s.you) < 60.0, "nobody comes: it gives up and comes back to you")
	var found := Stage.new(_cfg())
	var still := [0, 0, 0.0]
	found.play("hide", func(st: Stage) -> void:
		still[2] += DT if st.t.hidden() else 0.0
		if still[2] < 2.0:
			return   # you give it a moment, and then you go and look
		_go_to_it(st)
		if st.t.hidden() and st.t.snapshot()["came"] > 25.0:
			still[0] += 1
			if absf(st.at.x - 110.0) > 6.0:
				still[1] += 1)
	check(found.t.yeses("hide") == 1 and still[0] > 5 and still[1] == 0, "you go to look: it keeps still until you find it (%s)" % str(still))
	check(found.at.distance_to(found.you) < 60.0 and found.reactions.has("perk"), "and out it comes")


static func test_chasing() -> void:
	var s := Stage.new(_cfg())
	var bows := [0]
	s.play("chase_me", _go_to_it)
	for r in s.reactions:
		if r == "bow":
			bows[0] += 1
	check(bows[0] >= 4, "it bows, dashes off, and each time you come after it it's off again (%d)" % bows[0])
	check(s.t.yeses("chase_me") == 1 and s.at.distance_to(s.you) < 60.0, "until it lets you catch it")
	var far := Stage.new(_cfg())
	var most := [0.0]
	far.play("chase_me", func(st: Stage) -> void:
		st.walk = Vector2.ZERO
		most[0] = maxf(most[0], st.at.distance_to(st.you)))
	check(most[0] < 195.0 and far.at.distance_to(far.you) < 60.0, "it never goes out of your sight (%.0f px), and comes back when you don't" % most[0])


static func test_out_of_reach() -> void:
	var s := Stage.new(_cfg())
	var nearest := [INF, 0.0]
	s.play("out_of_reach", func(st: Stage) -> void:
		_go_to_it(st)
		if st.t.running() and st.t.snapshot()["step"] == "tease":
			nearest[0] = minf(nearest[0], st.at.distance_to(st.you)))
	check(s.t.yeses("out_of_reach") == 1 and nearest[0] < 48.0, "it skips back as you reach it, twice, and then lets you")


static func test_in_your_path() -> void:
	var s := Stage.new(_cfg())
	var ahead := [0.0, INF]
	s.play("in_the_way", func(st: Stage) -> void:
		if st.t.sits():
			ahead[0] = maxf(ahead[0], (st.at - st.you).x)
		if st.t.running():
			ahead[1] = minf(ahead[1], st.at.distance_to(st.you) if (st.at - st.you).x > 0.0 else INF))
	check(s.sat and ahead[0] > 90.0, "it runs on and sits down in your path, %.0f px ahead" % ahead[0])
	check(ahead[1] > 12.0 and s.t.yeses("in_the_way") == 0, "you walk on: it hops out of your way and is never walked into (%.0f px)" % ahead[1])
	var stop := Stage.new(_cfg())
	stop.play("in_the_way", func(st: Stage) -> void:
		if st.t.sits() and st.at.distance_to(st.you) < 62.0:
			st.walk = Vector2.ZERO)
	check(stop.t.yeses("in_the_way") == 1, "you stop for it, and that's just what it wanted")


static func test_behind_your_back() -> void:
	var s := Stage.new(_cfg())
	var moved := [0.0, 0.0]
	var last := [Vector2.INF]
	var turned := [false]
	var turning := [0.0]
	s.play("sneak_up", func(st: Stage) -> void:
		if st.t.snapshot()["step"] != "stalk":
			last[0] = Vector2.INF
			return
		if last[0] != Vector2.INF:
			var on: float = st.at.distance_to(last[0])
			moved[1 if turned[0] else 0] += on
		last[0] = st.at
		# A quick step round toward it, once it's half way.
		st.walk = Vector2.ZERO
		if st.at.distance_to(st.you) < 75.0:
			turning[0] += DT
			if turning[0] < 0.25:
				st.walk = (st.at - st.you).normalized() * 40.0
			else:
				turned[0] = true)
	check(moved[0] > 15.0 and moved[1] < 6.0, "it creeps up behind you (%.0f px), and stops dead when you turn (%.0f px more)" % [moved[0], moved[1]])
	check(s.t.yeses("sneak_up") == 1, "caught in the act, it's delighted")
	var b := Stage.new(_cfg())
	var clock := [0.0]
	var behind := [0, 0]
	b.play("behind_you", func(st: Stage) -> void:
		clock[0] += DT
		if st.t.snapshot()["step"] != "behind":
			st.walk = Vector2.ZERO
			return
		# Round you go, a step at a time: a glance over each shoulder in turn.
		var way := Vector2.from_angle(int(clock[0] / 1.8) * PI)
		st.walk = way * (60.0 if fmod(clock[0], 1.8) < 0.2 else 0.0)
		if clock[0] > 1.5 and fmod(clock[0], 1.8) > 1.4:
			behind[1] += 1
			if (st.at - st.you).normalized().dot(way) < 0.0:
				behind[0] += 1)
	check(behind[1] > 5 and behind[0] == behind[1], "it keeps at your back each time you turn (%d of %d)" % [behind[0], behind[1]])
	check(b.t.yeses("behind_you") == 1, "and your turning to look for it is the fun of it")


static func test_a_disguise() -> void:
	var s := Stage.new(_cfg())
	var changed_at := [false, true]
	s.play("guise", func(st: Stage) -> void:
		st.walk = Vector2.ZERO
		if st.t.guise() != "" and not changed_at[0]:
			changed_at[0] = true
			changed_at[1] = st.t.hidden() or st.at.distance_to(Vector2(110, 15)) < 8.0)
	check(s.guises.size() == 1 and s.guises[0] != "fox" and changed_at[1], "it goes behind a tree and comes out as another animal (%s)" % str(s.guises))
	check(s.t.guise() == "", "and is itself again when the joke's over")
	var m := Stage.new(_cfg())
	m.play("one_of_them", func(st: Stage) -> void: st.walk = Vector2.ZERO)
	check(m.guises == ["rabbit"], "among the rabbits, it's a rabbit")
	var own := Stage.new(_cfg())
	own.over = { "shapes": [], "wearing": "fox" }
	own.t.ask_for("guise")
	own.run(8.0)
	check(not own.t.running(), "asked to stay in the shape it's in, it doesn't play at being another")


static func test_what_you_did_about_it() -> void:
	var cases := [
		["hide", _go_to_it, true, "going to look for it"], ["chase_me", _go_to_it, true, "going after it"],
		["tail", _go_to_it, true, "going over to it"], ["tail", _walk_past, false, "walking past it to somewhere else"], ["guise", _go_to_it, true, "going up to the stranger"],
		["one_of_them", _go_to_it, true, "going to find it among the animals"],
		["hide", _nothing, false, "standing there"], ["chase_me", _walk_off, false, "walking off"],
		["behind_you", _walk_off, false, "walking off, with it at your back"], ["sneak_up", _walk_off, false, "walking off before it gets to you"],
		["out_of_reach", _go_to_it, true, "following it till you catch it"], ["out_of_reach", _carry_on, false, "walking on by"],
		["in_the_way", _carry_on, false, "walking on past it"], ["ambush", _carry_on, false, "walking on past its ambush"],
	]
	for c in cases:
		var s := Stage.new(_cfg())
		s.play(c[0], c[1])
		var g := s.t.guess(c[0])
		check((s.t.yeses(c[0]) == 1) == c[2] and s.t.times(c[0]) == 1 and ((g > 0.55) if c[2] else (g < 0.5)),
			"%s: %s is a %s" % [c[0], c[3], "yes" if c[2] else "no"])
	for c in [["pet", "nose_to_nose", true], ["pet", "in_the_way", true], ["come", "hide", true], ["come", "nose_to_nose", false]]:
		var s := Stage.new(_cfg())
		s.play(c[1], func(st: Stage) -> void:
			if st.t.running() and st.t.now() == c[1] and st.time > 0.0 and st.v.length() < 200.0 and (st.t.hidden() or c[1] != "hide") and (st.t.sits() or c[1] != "in_the_way"):
				st.t.answered(c[0])
				st.t.stop())
		check((s.t.yeses(c[1]) == 1) == c[2] and s.t.times(c[1]) == 1, "%s: %s it is a %s" % [c[1], { "pet": "petting", "come": "calling" }[c[0]], "yes" if c[2] else "no"])


static func test_not_there() -> void:
	var s := Stage.new(_cfg())
	s.there = false
	s.run(70.0)   # you put the phone down
	s.play("tail", _nothing)
	check(s.t.times("tail") == 0, "you weren't there: that says nothing about the trick")
	var w := Stage.new(_cfg())
	w.play("chase_me", func(st: Stage) -> void:
		if st.t.running():
			st.t.answered("guide")   # the world has need of it, or you've sent it to look at something
			st.t.stop())
	check(w.t.times("chase_me") == 0, "nor does your having something else for it to do")
	var c := Stage.new(_cfg())
	c.play("tail", func(st: Stage) -> void:
		st.over = { "seen": false })
	check(c.t.times("tail") == 0, "nor does one you couldn't see, with the menu open")


static func test_learning() -> void:
	var s := Stage.new(_cfg())
	check(not s.t.likes("hide") and s.t.favourite() == "", "to begin with it knows nothing of what you like")
	s.play("hide", _go_to_it)
	check(s.t.likes("hide"), "you came looking once: it has something there")
	s.play("hide", _go_to_it)
	check(s.t.favourite() == "hide", "twice, and it's the two of you's game")
	for i in 9:
		s.play("tail", _nothing)
		if s.t.given_up("tail"):
			break
	check(s.t.given_up("tail") and s.t.times("tail") >= 4 and s.t.times("tail") <= 7, "what never gets a rise out of you, it drops (after %d)" % s.t.times("tail"))
	for i in 5:
		s.play("chase_me", _walk_off)
		if s.t.given_up("chase_me"):
			break
	check(s.t.given_up("chase_me") and s.t.times("chase_me") <= 4, "sooner, when you walk away from it (after %d)" % s.t.times("chase_me"))
	s.t.watch(7300.0, s.facts())
	check(not s.t.given_up("tail") and not s.t.likes("tail"), "in a good few hours it may have another go")
	# A favourite you've grown out of.
	var n := 0
	while s.t.likes("hide") and n < 12:
		s.play("hide", _nothing)
		n += 1
	check(n >= 2 and n <= 6, "a favourite you no longer play stops being one (after %d)" % n)


static func test_the_same_again() -> void:
	var s := Stage.new(_cfg())
	s.play("tail", _go_to_it)
	var times := 1
	var gaps: Array = []
	var ended := s.time
	for i in int(90.0 / DT):
		var was := s.t.running()
		s.walk = Vector2.ZERO
		if s.t.running():
			_go_to_it(s)
		s.step()
		if s.t.running() and not was:
			times += 1
			gaps.append(snappedf(s.time - ended, 0.1))
			check(s.t.now() == "tail", "you liked that: the same again, %.1f s later" % gaps.back())
		elif was and not s.t.running():
			ended = s.time
	check(times == 3, "twice more, and then that's enough for now (%d in all)" % times)
	var c := Stage.new(_cfg())
	c.play("hide", func(st: Stage) -> void:
		if st.t.hidden():
			st.t.answered("come")
			st.t.stop())
	c.run(40.0)
	check(c.t.yeses("hide") == 1 and c.t.last_one() == "hide" and not c.t.running(), "you called it out: it's a yes, but it comes, and doesn't run straight off again")


static func test_which_and_when() -> void:
	var s := Stage.new(_cfg())
	var first := -1.0
	for i in int(120.0 / DT):
		s.walk = Vector2.ZERO
		if fmod(s.time, 20.0) < 0.3:
			s.walk = Vector2(30, 0)   # you're there, and shift about a little
		if s.step():
			first = s.time
			break
	check(first >= 40.0 and first <= 85.0, "the first comes a little after you've arrived (%.0f s)" % first)
	for held in ["free", "seen"]:
		var h := Stage.new(_cfg())
		h.over = { held: false }
		h.run(150.0)
		check(h.t.last_one() == "", "never while it isn't %s" % ("free to" if held == "free" else "to be seen"))
	for held in ["hurried", "busy", "listening"]:
		var h2 := Stage.new(_cfg())
		h2.over = { held: true }
		h2.run(150.0)
		check(h2.t.last_one() == "", "never while %s" % { "hurried": "you're in a hurry", "busy": "you're sat down or fishing", "listening": "it has its ear to something" }[held])
	var dull := Stage.new(_cfg())
	dull.over = { "play": 0.1 }
	dull.run(150.0)
	check(dull.t.last_one() == "", "nor when it doesn't feel like playing")
	# What it needs: trust, somewhere to do it, and to be seen from above.
	var ids := {}
	for sd in 60:
		var w := Stage.new(_cfg(), sd)
		w.over = { "bond": 0.12, "creatures": [] }
		w.t.watch(100.0, w.facts())
		for i in int(60.0 / DT):
			w.walk = Vector2(20, 0) if fmod(w.time, 9.0) < 0.3 else Vector2.ZERO
			if w.step():
				ids[w.t.now()] = true
				break
	var early: Array = ids.keys()
	early.sort()
	check(early == ["chase_me", "hide", "tail"], "one that hardly knows you tries only the plainest %s" % str(early))
	ids = {}
	for sd in 60:
		var w2 := Stage.new(_cfg(), sd)
		w2.over = { "side": 60.0, "creatures": [] }
		w2.t.watch(100.0, w2.facts())
		for i in int(60.0 / DT):
			w2.walk = Vector2(20, 0) if fmod(w2.time, 9.0) < 0.3 else Vector2.ZERO
			if w2.step():
				ids[w2.t.now()] = true
				break
	check(ids.size() >= 3 and not ids.has("hide") and not ids.has("behind_you") and not ids.has("sneak_up"), "seen from inside, only what can be seen from there %s" % str(ids.keys()))
	# You coming straight up to it is a moment of its own; it makes up its mind once each time.
	var skips := 0
	for sd in 60:
		var n := Stage.new(_cfg(), sd)
		n.stays = true
		n.at = Vector2(170, 0)
		n.over = { "creatures": [], "bond": 0.25 }
		n.t.watch(100.0, n.facts())
		n.walk = Vector2(WALK, 0)
		for i in int(1.4 / DT):
			if n.step():
				skips += 1 if n.t.now() == "out_of_reach" else 0
				break
	check(skips >= 25 and skips <= 55, "walk up to it and, often but not always, it skips away just as you get there (%d of 60)" % skips)
	# ...and doesn't wait its turn behind the others, so long as the last one was a while ago.
	var off := { 30.0: 0, 70.0: 0 }
	for sd in 40:
		for since in off:
			var g := Stage.new(_cfg(), sd)
			g.stays = true
			g.at = Vector2(170, 0)
			g.over = { "creatures": [], "bond": 0.25 }
			g.t.watch(since, g.facts())
			g.t._gap = 200.0   # it wouldn't think of anything itself for a good while yet
			g.walk = Vector2(WALK, 0)
			for i in int(1.4 / DT):
				if g.step():
					off[since] += 1
					break
	check(int(off[30.0]) == 0 and int(off[70.0]) >= 14, "a minute after the last one it may, whatever it had planned; sooner, never %s" % str(off.values()))
	# It does what you like more than half the time.
	var liked := 0
	for sd in 80:
		var l := Stage.new(_cfg(), sd)
		l.t.load({ "of": { "feet": { "e": 0.85, "n": 6, "y": 5 } }, "played": 9000 })
		l.t.watch(100.0, l.facts())
		for i in int(60.0 / DT):
			l.walk = Vector2(20, 0) if fmod(l.time, 9.0) < 0.3 else Vector2.ZERO
			if l.step():
				liked += 1 if l.t.now() == "feet" else 0
				break
	check(liked >= 40 and liked <= 72, "it mostly does what you like, and still tries others (%d of 80)" % liked)


static func test_first_thing_somewhere() -> void:
	var s := Stage.new(_cfg())
	s.t.load({ "of": { "feet": { "e": 0.85, "n": 6, "y": 5 } }, "played": 9000 })
	s.t.arrive()
	s.over = { "play": 0.0 }   # it has only just got here: the wish to play hasn't built up yet
	var began := -1.0
	for i in int(60.0 / DT):
		s.walk = Vector2(20, 0) if fmod(s.time, 9.0) < 0.3 else Vector2.ZERO
		if s.step():
			began = s.time
			break
	check(s.t.now() == "feet" and began < 26.0, "your game is one of the first things it does in a world you come to (%.0f s)" % began)
	s.t.arrive()
	s.over = {}
	var again := false
	for i in int(30.0 / DT):
		s.walk = Vector2(20, 0) if fmod(s.time, 9.0) < 0.3 else Vector2.ZERO
		again = again or s.step()
	check(not again, "but not in every one you pass through")


static func test_saved() -> void:
	var s := Stage.new(_cfg())
	s.play("hide", _go_to_it)
	for i in 7:
		s.play("tail", _nothing)
	var kept: Variant = JSON.parse_string(JSON.stringify(s.t.save()))
	var b := CompanionTries.new(_cfg())
	b.load(kept)
	check(b.likes("hide") and b.yeses("hide") == 1 and b.given_up("tail") and absf(b.guess("hide") - s.t.guess("hide")) < 0.002, "what you like is saved with it")
	for junk in [null, 5, "x", [], { "of": 3 }, { "of": { "hide": 7, "tail": { "e": "x" }, "feet": { "e": 9.0, "n": -4 } }, "played": "z" }]:
		b.load(junk)
	check(b.guess("feet") <= 1.0 and b.times("feet") == 0 and b.times("hide") == 0, "and rubbish in a save does no harm")
	var birth := { "curiosity": 0.61, "energy": 0.44, "clinginess": 0.52 }
	var x := CompanionTries.new(_cfg())
	var y := CompanionTries.new(_cfg())
	x.find(birth)
	y.find(birth)
	var same := true
	var differs := false
	var z := CompanionTries.new(_cfg())
	z.find({ "curiosity": 0.41, "energy": 0.64, "clinginess": 0.52 })
	for id in _ids():
		same = same and x.guess(id) == y.guess(id)
		differs = differs or absf(x.guess(id) - z.guess(id)) > 0.05
	check(same and differs, "what it's inclined to try first is its own, by its temperament")


# ---- With its whole mind ------------------------------------------------------------------------

static func _context(at: Vector2, you: Vector2, walk: Vector2, t: float) -> Dictionary:
	return { "companion_pos": at, "player_pos": you, "player_velocity": walk, "delta": DT, "events": [], "time": t, "places": [], "others": [], "creatures": [],
		"wearing": "fox", "shapes": ["fox", "cat", "rabbit", "bird", "wolf"], "in_sight": true }


static func _mind(seed_value: int = 5) -> CompanionBrain:
	var cfg := WorldData.load_json("res://data/companion.json")
	var s := CompanionSelf.make_default(cfg)
	s.met = true
	s.bond = 1.0
	s.needs.play = 1.0
	var b := CompanionBrain.new(cfg, seed_value, s)
	b.set_hiding_places(HidingPlaces.new(WOOD))
	b.arrive("vale")
	return b


# A body for that mind: walks where it's told. Returns [where it is, how fast].
static func _walk(at: Vector2, v: Vector2, intent: Dictionary) -> Array:
	var to: Vector2 = intent["move_target"] - at
	var want := to.normalized() * float(intent["desired_speed"]) if to.length() > 2.0 else Vector2.ZERO
	v = v.lerp(want, 1.0 - exp(-7.5 * DT))
	return [at + v * DT, v]


static func test_in_the_brain() -> void:
	var b := _mind()
	var tries := b.get_self().tries
	var at := Vector2(-40, 10)
	var v := Vector2.ZERO
	var began := -1.0
	var quiet := true
	for i in int(150.0 / DT):
		var t := i * DT
		var out := b.update(_context(at, Vector2.ZERO, Vector2(30, 0) if fmod(t, 15.0) < 0.2 else Vector2.ZERO, t))
		var r := _walk(at, v, out)
		at = r[0]
		v = r[1]
		if tries.running():
			began = t if began < 0.0 else began
			quiet = quiet and String(out["behavior"]) == "try"
			if t - began > 1.0:
				break
	check(began > 0.0 and quiet, "left to itself it tries something on you, and nothing else has it meanwhile (%s, %.0f s)" % [tries.now(), began])
	check(b.debug_state()["tries"]["now"] == tries.now(), "the debug readout says which")
	var now := tries.now()
	b.issue_command("come")
	var out2 := b.update(_context(at, Vector2.ZERO, Vector2.ZERO, 200.0))
	check(not tries.running() and String(out2["behavior"]) == "come", "a whistle ends %s that very frame" % now)
	# Out of sight, nothing gives it away.
	var h := _mind(9)
	var ht := h.get_self().tries
	ht.ask_for("hide")
	at = Vector2(-40, 10)
	v = Vector2.ZERO
	var given_away := 0
	var hid := 0
	for i in int(25.0 / DT):
		h.get_self().bond_event = "milestone" if i % 40 == 0 else ""
		var out3 := h.update(_context(at, Vector2.ZERO, Vector2.ZERO, i * DT))
		var r3 := _walk(at, v, out3)
		at = r3[0]
		v = r3[1]
		if ht.hidden():
			hid += 1
			given_away += (out3["reactions"] as Array).size()
	check(hid > 60 and given_away == 0, "behind its tree, nothing gives it away (%d frames)" % hid)
	# Nor does a lamp or a flower the world points out to it just then. (The rest of the time it goes and looks.)
	for playing in [true, false]:
		var l := _mind(9)
		var lt := l.get_self().tries
		if playing:
			lt.ask_for("hide")
		at = Vector2(-40, 10)
		v = Vector2.ZERO
		var looked := false
		var stayed := 0
		for i in int(12.0 / DT):
			var c := _context(at, Vector2.ZERO, Vector2.ZERO, i * DT)
			if (lt.hidden() if playing else i * DT > 2.0) and i % 30 == 0:
				c["events"] = [{ "type": "interaction", "position": at + Vector2(40, 0), "id": "lamp", "tags": ["light"] }]
			var out4 := l.update(c)
			looked = looked or String(out4["behavior"]) == "curious"
			stayed += 1 if lt.hidden() else 0
			var r4 := _walk(at, v, out4)
			at = r4[0]
			v = r4[1]
		check((not looked and stayed > 60) if playing else looked, "a lamp catching its eye doesn't take it away from a trick" if playing else "the rest of the time it goes and looks")
	var off := WorldData.load_json("res://data/companion.json")
	off["tries"]["enabled"] = false
	var s := CompanionSelf.make_default(off)
	s.met = true
	s.bond = 1.0
	s.needs.play = 1.0
	var plain := CompanionBrain.new(off, 5, s)
	plain.set_hiding_places(HidingPlaces.new(WOOD))
	plain.arrive("vale")
	for i in int(120.0 / DT):
		plain.update(_context(Vector2(-40, 10), Vector2.ZERO, Vector2.ZERO, i * DT))
	check(s.tries.last_one() == "", "switched off, it never does")


static func test_a_pet_reaches_it() -> void:
	var b := _mind(9)
	var me := b.get_self()
	me.bond = 0.3   # not so sure of you that it welcomes every pet
	me.tries.ask_for("chase_me")
	var at := Vector2(-40, 10)
	var v := Vector2.ZERO
	var loved := false
	var petted_from := 0.0
	for i in int(30.0 / DT):
		if petted_from == 0.0 and me.tries.now() == "chase_me" and at.length() > 100.0:
			petted_from = at.length()
			b.issue_command("pet")
		var out := b.update(_context(at, Vector2.ZERO, Vector2.ZERO, i * DT))
		var r := _walk(at, v, out)
		at = r[0]
		v = r[1]
		if petted_from > 0.0 and (out["reactions"] as Array).has("love"):
			loved = true
			break
	check(petted_from > 100.0 and loved and at.length() < 60.0, "petted in the middle of it, from %.0f px off, it runs in for it" % petted_from)
	for i in int(3.0 / DT):
		b.update(_context(at, Vector2.ZERO, Vector2.ZERO, 40.0 + i * DT))
	check(me.tries.yeses("chase_me") == 1, "and that is the best answer there is")
	# The rest of the time, a pet only reaches it beside you.
	var p := _mind(3)
	p.issue_command("pet")
	var out2 := p.update(_context(Vector2(120, 0), Vector2.ZERO, Vector2.ZERO, 0.0))
	check(String(out2["behavior"]) != "pet", "when it isn't playing you have to be beside it, as ever")
	# Its shape: a disguise comes off when it should.
	var form := CompanionForm.new([{ "species": "fox", "variants": 3 }, { "species": "cat", "variants": 3 }], {}, RandomNumberGenerator.new())
	form.set_own("fox", { "fox": 1, "cat": 2 })
	check(form.pretend("cat") and form.species() == "cat" and form.variant() == 2 and not form.update(500.0, 1.0, {}, "lively"), "pretending to be a cat, it stays one until the joke's over")
	check(form.pretend("") and form.species() == "fox" and form.pretending() == "", "then it's itself again")
	form.pretend("cat")
	form.instruct("cat", 1.0)
	check(not form.pretend("") and form.species() == "cat", "ask it for a shape in the middle of it, and that is what it is")
	check(not form.pretend("fox"), "and it doesn't play at being another while you want it so")
