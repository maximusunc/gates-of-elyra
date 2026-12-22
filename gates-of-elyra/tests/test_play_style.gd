class_name TestPlayStyle
## Tests for HOW YOU PLAY, OVER THE LONG RUN (L-13, PlayStyle): what the companion's own animal leans toward. Made-up
## players are played for tens of hours straight into it: each clear way of playing has its animal, an ordinary one keeps
## what it was born as, one odd evening changes nothing and a lasting change does, and a game left open counts for nothing.

const ALL := ["cat", "fox", "rabbit", "bird", "wolf"]
const PLAYERS := {
	"sitter": { "hold": 60.0, "hop": 250.0, "spots": 0.6, "look": 0.2, "pet": 0.05, "stay": 1500.0 },
	"potterer": { "hold": 5.0, "hop": 220.0, "spots": 0.9, "look": 0.1, "pet": 0.03, "stay": 2400.0 },
	"rover": { "hold": 4.0, "hop": 800.0, "spots": 0.0, "look": 0.1, "pet": 0.02, "stay": 400.0 },
	"looker": { "hold": 7.0, "hop": 400.0, "spots": 0.2, "look": 0.75, "pet": 0.04, "stay": 900.0 },
	"doter": { "hold": 9.0, "hop": 400.0, "spots": 0.4, "look": 0.2, "pet": 0.45, "stay": 1200.0 },
	"middling": { "hold": 10.0, "hop": 330.0, "spots": 0.45, "look": 0.12, "pet": 0.055, "stay": 950.0 },
}


static func run_all() -> int:
	var fails := 0
	print("TestPlayStyle")
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	fails += _test_each_way_of_playing_has_its_animal(cfg)
	fails += _test_an_ordinary_player_keeps_what_they_found(cfg)
	fails += _test_one_odd_evening_changes_nothing(cfg)
	fails += _test_a_lasting_change_does(cfg)
	fails += _test_never_soon_and_never_twice_running(cfg)
	fails += _test_a_game_left_open(cfg)
	fails += _test_asking_for_a_shape(cfg)
	fails += _test_tapping_away_counts_once(cfg)
	fails += _test_saved(cfg)
	fails += _test_an_older_companion(cfg)
	fails += _test_the_words(cfg)
	fails += _test_switched_off(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1


## Someone playing for `hours`, one of PLAYERS, straight into `st`. Returns every change: [[at hour, into]].
static func _play(st: PlayStyle, who: String, hours: float, own: Dictionary, sd: int = 1) -> Array:
	var p: Dictionary = PLAYERS[who]
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var out: Array = []
	var pos := Vector2(1600, 1300)
	var goal := pos
	var hold := 0.0
	var left := 0.0
	var spots: Array = []
	var t := 0.0
	var ask := 0.0
	while t < hours * 3600.0:
		t += 2.0
		left -= 2.0
		if left <= 0.0:
			left = float(p["stay"]) * rng.randf_range(0.5, 1.6)
			st.arrive()
			pos = Vector2(1600, 1300)
			goal = pos
			spots = []
			for i in 5:
				spots.append(pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 500.0))
		var speed := 0.0
		if hold > 0.0:
			hold -= 2.0
			if hold <= 0.0:
				goal = spots[rng.randi() % 5] if rng.randf() < float(p["spots"]) else \
					(pos + Vector2.from_angle(rng.randf() * TAU) * float(p["hop"]) * rng.randf_range(0.4, 1.7)).clamp(Vector2(60, 60), Vector2(3140, 2540))
		elif pos.distance_to(goal) < 236.0:
			pos = goal
			speed = 118.0
			hold = float(p["hold"]) * rng.randf_range(0.3, 2.0)
			if rng.randf() < float(p["look"]):
				st.looked("%d,%d" % [int(pos.x / 90.0), int(pos.y / 90.0)])
			if rng.randf() < float(p["pet"]):
				st.together("pet")
		else:
			pos += (goal - pos).normalized() * 236.0
			speed = 118.0
		st.count(2.0, { "pos": pos, "speed": speed })
		ask += 2.0
		if ask >= 60.0:
			ask = 0.0
			var n := st.becomes(String(own["born"]), String(own["now"]), ALL, bool(own.get("changed", false)))
			if n != "":
				out.append([snappedf(st.hours(), 0.1), n])
				own["now"] = n
				own["changed"] = true
				st.became()
	return out


static func _test_each_way_of_playing_has_its_animal(cfg: Dictionary) -> int:
	var fails := 0
	for pair in [["sitter", "cat", "rabbit"], ["potterer", "rabbit", "bird"], ["rover", "bird", "cat"], ["looker", "fox", "wolf"], ["doter", "wolf", "fox"]]:
		var own := { "born": pair[2], "now": pair[2] }
		var changes := _play(PlayStyle.new(cfg["play_style"]), pair[0], 24.0, own)
		fails += _ok(own["now"] == pair[1] and changes.size() == 1 and float(changes[0][0]) >= 8.0 and float(changes[0][0]) < 14.0,
			"born a %s, the companion of a %s becomes a %s, once %s" % [pair[2], pair[0], pair[1], str(changes)])
	return fails


static func _test_an_ordinary_player_keeps_what_they_found(cfg: Dictionary) -> int:
	var changed := 0
	for i in 5:
		changed += _play(PlayStyle.new(cfg["play_style"]), "middling", 20.0, { "born": ALL[i], "now": ALL[i] }, 7 + i).size()
	return _ok(changed == 0, "someone who plays like most people keeps the animal they found, whichever it was")


static func _test_one_odd_evening_changes_nothing(cfg: Dictionary) -> int:
	var fails := 0
	for pair in [["sitter", "rover", "cat"], ["rover", "sitter", "bird"], ["middling", "looker", "wolf"], ["middling", "sitter", "fox"]]:
		var st := PlayStyle.new(cfg["play_style"])
		var own := { "born": pair[2], "now": pair[2] }
		var changes := _play(st, pair[0], 20.0, own)
		changes += _play(st, pair[1], 4.0, own, 2)
		changes += _play(st, pair[0], 10.0, own, 3)
		fails += _ok(changes.is_empty(), "one evening of playing like a %s, for a %s, changes nothing %s" % [pair[1], pair[0], str(changes)])
	return fails


static func _test_a_lasting_change_does(cfg: Dictionary) -> int:
	var st := PlayStyle.new(cfg["play_style"])
	var own := { "born": "cat", "now": "cat" }
	_play(st, "sitter", 20.0, own)
	var changes := _play(st, "rover", 30.0, own, 2)
	return _ok(changes.size() == 1 and changes[0][1] == "bird" and float(changes[0][0]) > 24.0 and float(changes[0][0]) < 45.0,
		"playing another way from then on does, in time %s" % str(changes))


static func _test_never_soon_and_never_twice_running(cfg: Dictionary) -> int:
	var st := PlayStyle.new(cfg["play_style"])
	var own := { "born": "cat", "now": "cat" }
	var fails := 0
	fails += _ok(_play(st, "rover", 7.5, own).is_empty(), "however you play, not in the first hours")
	var a := _play(st, "rover", 4.0, own, 2)
	fails += _ok(a.size() == 1 and st.leaning() == "", "then it does, and is on its way to nothing else")
	# Someone who now does nothing but pet it: it could be a wolf, but not yet.
	var b := _play(st, "doter", 7.0, own, 3)
	fails += _ok(b.is_empty(), "nor again soon after")
	return fails


static func _test_a_game_left_open(cfg: Dictionary) -> int:
	var st := PlayStyle.new(cfg["play_style"])
	_play(st, "rover", 2.0, { "born": "cat", "now": "cat" })
	var h := st.hours()
	var still := st.measure("settle")
	for i in 20000:
		st.count(2.0, { "pos": Vector2(5, 5), "speed": 0.0 })
	var fails := 0
	fails += _ok(st.hours() - h < 0.1 and absf(st.measure("settle") - still) < 0.05, "eleven hours of nobody there count for nothing (%.2f h)" % (st.hours() - h))
	h = st.hours()
	st.looked("a thing")
	for i in 60:
		st.count(2.0, { "pos": Vector2(5, 5), "speed": 0.0 })
	fails += _ok(st.hours() - h > 0.03, "until you do something")
	return fails


static func _test_asking_for_a_shape(cfg: Dictionary) -> int:
	var st := PlayStyle.new(cfg["play_style"])
	var own := { "born": "cat", "now": "cat" }
	_play(st, "middling", 12.0, own)
	var before := float(st.fits("cat", ALL)["fox"])
	for i in 30:
		st.asked("fox")
	var once := float(st.fits("cat", ALL)["fox"])
	for i in 12:
		_play(st, "middling", 0.4, own, 20 + i)
		st.asked("fox")
	var often := float(st.fits("cat", ALL)["fox"])
	var fails := 0
	fails += _ok(once - before > 0.05 and once - before < 0.15, "asking for a shape counts a little, however fast you tap (%.2f)" % (once - before))
	fails += _ok(often - before > 0.6, "asking for the same one day after day counts for a lot (%.2f)" % (often - before))
	for i in 40:
		_play(st, "middling", 0.4, own, 40 + i)
		st.asked("fox")
	fails += _ok(own["now"] == "fox" and st.why("fox", "cat") == "asked", "so someone who always wants a fox ends up with one")
	return fails


static func _test_tapping_away_counts_once(cfg: Dictionary) -> int:
	var a := PlayStyle.new(cfg["play_style"])
	var b := PlayStyle.new(cfg["play_style"])
	for st in [a, b]:
		_play(st, "rover", 0.5, { "born": "cat", "now": "cat" })
	for i in 50:
		b.together("pet")
		b.looked("the same thing")
	a.together("pet")
	a.looked("the same thing")
	for st in [a, b]:
		_play(st, "rover", 0.1, { "born": "cat", "now": "cat" })
	return _ok(a.measure("pack") == b.measure("pack") and a.measure("look") == b.measure("look"), "fifty taps in a row count as one")


static func _test_saved(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_random(cfg, RandomNumberGenerator.new())
	s.style.asked("wolf")
	_play(s.style, "looker", 6.03, { "born": "cat", "now": "cat" })
	var back := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), cfg)
	var fails := 0
	var same := true
	for p in PlayStyle.PARTS:
		same = same and absf(back.style.measure(p) - s.style.measure(p)) < maxf(0.02 * s.style.measure(p), 0.01)
	fails += _ok(same and absf(back.style.hours() - s.style.hours()) < 0.02, "how you play comes back through a save")
	fails += _ok(back.style.best("cat", "cat", ALL)["species"] == "fox", "and means the same")
	for junk in [null, 5, {}, { "long": 3, "late": { "hours": "x" }, "asked": [1], "total": -4 }]:
		back.style.load(junk)
	fails += _ok(back.style.hours() == 0.0 and back.style.becomes("cat", "cat", ALL, false) == "", "nonsense in a save is nothing at all")
	return fails


# A companion from before any of this was counted: what it remembers of the hours behind it decides.
static func _test_an_older_companion(cfg: Dictionary) -> int:
	var fails := 0
	var forms: Array = ALL.map(func(sp): return { "species": sp, "variants": 3 })
	var s := CompanionSelf.make_random(cfg, RandomNumberGenerator.new())
	s.met = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	saved.erase("style")
	saved.erase("own")
	var hour := 3600.0
	for c in [
			["mostly sat about", { "play_seconds": 30.0 * hour, "explored_distance": 30.0 * hour * 118.0 * 0.05, "interactions": 200.0 }, 100.0, 5, "cat"],
			["looked into everything", { "play_seconds": 30.0 * hour, "explored_distance": 30.0 * hour * 118.0 * 0.25, "interactions": 3600.0 }, 100.0, 9, "fox"],
			["petted it all day", { "play_seconds": 30.0 * hour, "explored_distance": 30.0 * hour * 118.0 * 0.23, "interactions": 500.0 }, 1800.0, 9, "wolf"],
			["was never still, and saw every world", { "play_seconds": 30.0 * hour, "explored_distance": 30.0 * hour * 118.0 * 0.6, "interactions": 300.0 }, 100.0, 18, "bird"],
			["was never still, round the same two worlds", { "play_seconds": 30.0 * hour, "explored_distance": 30.0 * hour * 118.0 * 0.6, "interactions": 300.0 }, 100.0, 2, "rabbit"]]:
		var d := saved.duplicate(true)
		d["observations"].merge(c[1], true)
		d["familiarity"]["pet"] = c[2]
		var worlds := {}
		for i in int(c[3]):
			worlds["w%d" % i] = { "n": 3, "t": i, "p": [] }
		d["memory"]["worlds"] = worlds
		var back := CompanionSelf.from_dict(d, cfg)
		var own := back.find_own(forms, cfg)
		fails += _ok(own["species"] == c[4] and own["told"] == false, "with someone who %s for thirty hours, it is a %s (%s)" % [c[0], c[4], own["species"]])
	var little := saved.duplicate(true)
	little["observations"].merge({ "play_seconds": 2.0 * hour, "explored_distance": 100.0, "interactions": 400.0 }, true)
	var young := CompanionSelf.from_dict(little, cfg)
	var o := young.find_own(forms, cfg)
	fails += _ok(o["species"] == o["born"], "one you have hardly played with is what it was born as")
	return fails


static func _test_the_words(cfg: Dictionary) -> int:
	var words: Dictionary = cfg["play_style"]["words"]
	var fails := 0
	var all_there := true
	for p in PlayStyle.PARTS + ["asked", "born"]:
		all_there = all_there and String(words["why"].get(p, "")) != ""
	fails += _ok(all_there and String(words["told"]).contains("{animal}") and String(words["became"]).contains("{animal}"), "there are words for every reason")
	var st := PlayStyle.new(cfg["play_style"])
	fails += _ok(st.why("cat", "cat") == "born", "with nothing to go on, it is what it was born as")
	_play(st, "sitter", 10.0, { "born": "fox", "now": "fox" })
	fails += _ok(st.why("cat", "fox") == "settle", "a sitter's cat is one because they sit")
	return fails


static func _test_switched_off(cfg: Dictionary) -> int:
	var st := PlayStyle.new({ "enabled": false })
	var own := { "born": "cat", "now": "cat" }
	var fails := 0
	fails += _ok(_play(st, "rover", 12.0, own).is_empty() and st.hours() == 0.0 and not st.knows_you(), "switched off, nothing is counted and it stays what it was born as")
	return fails
