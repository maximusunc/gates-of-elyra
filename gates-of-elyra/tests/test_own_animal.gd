class_name TestOwnAnimal
## Tests for ITS OWN ANIMAL (L-13): every companion is one animal, in one coat, and every other shape is a short visit.
## Covers which animal a birth gives (CompanionForm.animal_at_heart, coats_for), that it is kept with the companion
## (CompanionSelf.find_own, be_own), and how the shape behaves once it has one (CompanionForm.set_own, set_lean). Which
## one it leans to over many hours is tests/test_play_style.gd.

const DT := 0.1
const FORMS := [
	{ "species": "cat", "variants": 4 }, { "species": "fox", "variants": 3 }, { "species": "rabbit", "variants": 4 },
	{ "species": "bird", "variants": 4 }, { "species": "wolf", "variants": 4 },
]


static func run_all() -> int:
	var fails := 0
	print("TestOwnAnimal")
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")
	fails += _test_every_animal_is_about_as_likely(cfg)
	fails += _test_a_birth_gives_the_animal_it_leans_to(cfg)
	fails += _test_coats_are_fixed_and_varied()
	fails += _test_it_is_kept_with_the_companion(cfg)
	fails += _test_an_old_save_finds_its_animal(cfg)
	fails += _test_switched_off(cfg)
	fails += _test_it_starts_as_itself(cfg)
	fails += _test_it_never_drifts_by_itself(cfg)
	fails += _test_a_feeling_moves_it_only_as_it_begins(cfg)
	fails += _test_a_visit_ends_by_itself(cfg)
	fails += _test_its_other_shapes_keep_their_coats(cfg)
	fails += _test_a_feeling_it_answers_already(cfg)
	fails += _test_on_its_way_to_another(cfg)
	fails += _test_a_worlds_secret_shape_is_never_chosen(cfg)
	fails += _test_asked_for_shapes_are_held_then_it_is_itself(cfg)
	fails += _test_something_that_needs_its_shape(cfg)
	fails += _test_it_is_mostly_itself(cfg)
	fails += _test_a_new_one_is_at_ease_far_off(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


static func _usual(cfg: Dictionary) -> Dictionary:
	var out := {}
	for k in cfg["traits"]:
		if cfg["traits"][k] is Dictionary:
			out[k] = float(cfg["traits"][k]["init"])
	return out


static func _as(species: String, cfg: Dictionary, seed: int = 5) -> CompanionForm:
	var f := CompanionForm.new(FORMS, cfg["daemon_form"], _rng(seed))
	f.set_own(species, { "cat": 1, "fox": 2, "rabbit": 3, "bird": 0, "wolf": 1 }, 0.5)
	return f


# Run it for `seconds`, feeling `feeling` throughout. Returns how often its shape changed.
static func _run(f: CompanionForm, seconds: float, feeling: Variant, bond: float = 0.5, avoid: Array = []) -> int:
	var changes := 0
	for i in int(seconds / DT):
		if f.update(DT, bond, {}, feeling, avoid):
			changes += 1
	return changes


static func _test_every_animal_is_about_as_likely(cfg: Dictionary) -> int:
	var count := {}
	var r := _rng(4)
	for i in 2000:
		var s := CompanionSelf.make_random(cfg, r)
		var sp := CompanionForm.animal_at_heart(s.birth, _usual(cfg), FORMS, cfg["daemon_form"]["species_profiles"])
		count[sp] = int(count.get(sp, 0)) + 1
	var least := 2000
	var most := 0
	for f in FORMS:
		least = mini(least, int(count.get(f["species"], 0)))
		most = maxi(most, int(count.get(f["species"], 0)))
	return _ok(least > 200 and most < 600, "of 2000 births, every animal is about as likely as any other %s" % str(count))


static func _test_a_birth_gives_the_animal_it_leans_to(cfg: Dictionary) -> int:
	var u := _usual(cfg)
	var prof: Dictionary = cfg["daemon_form"]["species_profiles"]
	var lean := func(c: float, e: float, k: float) -> String:
		return CompanionForm.animal_at_heart({ "curiosity": u["curiosity"] + c, "energy": u["energy"] + e, "clinginess": u["clinginess"] + k }, u, FORMS, prof)
	var fails := 0
	fails += _ok(lean.call(-0.06, -0.1, 0.05) == "cat", "sleepier than usual, and fonder: a cat")
	fails += _ok(lean.call(0.04, 0.1, -0.1) == "bird", "livelier than usual, and freer: a bird")
	fails += _ok(lean.call(0.0, 0.0, 0.1) == "wolf", "simply more attached: a wolf")
	fails += _ok(lean.call(0.1, 0.02, -0.03) == "fox", "more curious than anything: a fox")
	fails += _ok(lean.call(-0.1, 0.0, 0.0) == "rabbit", "a homebody who minds its own business: a rabbit")
	fails += _ok(CompanionForm.animal_at_heart({ "curiosity": 0.8 }, u, FORMS, {}) == "", "with no profiles, none of its own")
	fails += _ok(CompanionForm.animal_at_heart({ "curiosity": 0.8 }, u, [], prof) == "", "nor with nothing to draw")
	return fails


static func _test_coats_are_fixed_and_varied() -> int:
	var birth := { "curiosity": 0.8123, "energy": 0.6789, "clinginess": 0.55 }
	var a := CompanionForm.coats_for(birth, FORMS)
	var fails := 0
	var in_range := true
	for f in FORMS:
		in_range = in_range and int(a[f["species"]]) >= 0 and int(a[f["species"]]) < int(f["variants"])
	fails += _ok(in_range and a == CompanionForm.coats_for(birth.duplicate(), FORMS), "a birth gives one coat for each animal, always the same %s" % str(a))
	var seen := {}
	var r := _rng(9)
	for i in 60:
		seen[CompanionForm.coats_for({ "curiosity": r.randf(), "energy": r.randf(), "clinginess": r.randf() }, FORMS)["cat"]] = true
	fails += _ok(seen.size() == 4, "and different births, different coats")
	return fails


static func _test_it_is_kept_with_the_companion(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_random(cfg, _rng(12))
	var own := s.find_own(FORMS, cfg).duplicate(true)
	var fails := 0
	fails += _ok(String(own["species"]) != "" and (own["coats"] as Dictionary).size() == 5, "a companion is one animal, with a coat as each (%s)" % str(own))
	var back := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), cfg)
	fails += _ok(back.own == own, "it is saved, and comes back the same through JSON")
	back.birth = { "curiosity": 0.1, "energy": 0.1, "clinginess": 0.9 }
	back.identity = back.birth.duplicate()
	fails += _ok(back.find_own(FORMS, cfg)["species"] == own["species"], "and doesn't change because something else about it does")
	var more: Array = FORMS.duplicate()
	more.append({ "species": "otter", "variants": 2 })
	var later := back.find_own(more, cfg)
	fails += _ok(later["species"] == own["species"] and (later["coats"] as Dictionary).has("otter") and later["coats"]["cat"] == own["coats"]["cat"],
		"an animal added to the game later gets a coat, and changes nothing else")
	var other := "wolf" if own["species"] != "wolf" else "cat"
	back.be_own(other)
	var after := CompanionSelf.from_dict(JSON.parse_string(JSON.stringify(back.to_dict())), cfg).find_own(more, cfg)
	fails += _ok(after["species"] == other and after["born"] == own["species"] and after["changed"] and after["coats"]["cat"] == own["coats"]["cat"],
		"once it has become another it is that, still knows what it was born as, and has the same coats")
	return fails


static func _test_an_old_save_finds_its_animal(cfg: Dictionary) -> int:
	var s := CompanionSelf.make_random(cfg, _rng(31))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	saved.erase("own")
	var a := CompanionSelf.from_dict(saved, cfg).find_own(FORMS, cfg)
	var b := CompanionSelf.from_dict(saved, cfg).find_own(FORMS, cfg)
	var fails := 0
	fails += _ok(String(a.get("species", "")) != "" and a == b, "a companion from before this finds its animal, the same one each time")
	saved["own"] = { "species": 7, "coats": "?" }
	fails += _ok(CompanionSelf.from_dict(saved, cfg).find_own(FORMS, cfg) == a, "and nonsense in a save is ignored")
	return fails


static func _test_switched_off(cfg: Dictionary) -> int:
	var c := cfg.duplicate(true)
	c["daemon_form"]["own"]["enabled"] = false
	return _ok(CompanionSelf.make_random(c, _rng(1)).find_own(FORMS, c).is_empty(), "switched off, no companion has an animal of its own")


static func _test_it_starts_as_itself(cfg: Dictionary) -> int:
	var fails := 0
	for sp in ["cat", "bird", "wolf"]:
		var f := _as(sp, cfg)
		fails += _ok(f.species() == sp and f.variant() == f.coat_of(sp), "it is its own animal at once (%s), in its own coat" % sp)
	var g := CompanionForm.new(FORMS, cfg["daemon_form"], _rng(3))
	var before := g.species()
	fails += _ok(not g.set_own("otter", {}) and g.own_species() == "" and g.species() == before, "an animal that can't be drawn here is refused")
	return fails


static func _test_it_never_drifts_by_itself(cfg: Dictionary) -> int:
	return _ok(_run(_as("fox", cfg), 7200.0, "") == 0, "with nothing much felt, it stays what it is, for hours")


static func _test_a_feeling_moves_it_only_as_it_begins(cfg: Dictionary) -> int:
	var fails := 0
	var f := _as("fox", cfg)
	fails += _ok(_run(f, 60.0, "calm") == 0, "a feeling soon after it was last itself changes nothing")
	fails += _ok(_run(f, 3000.0, "calm") == 0, "nor does one that simply goes on")
	_run(f, 5.0, "")
	fails += _ok(_run(f, 5.0, "calm") == 1 and f.species() in ["cat", "rabbit"], "one that begins once it has long been itself, does (%s)" % f.species())
	return fails


static func _test_a_visit_ends_by_itself(cfg: Dictionary) -> int:
	var f := _as("fox", cfg)
	_run(f, 700.0, "")
	_run(f, 1.0, "calm")
	var fails := 0
	fails += _ok(f.species() != "fox" and _run(f, 20.0, "calm") == 0, "a visit to another shape lasts a while")
	fails += _ok(_run(f, 160.0, "calm") == 1 and f.species() == "fox" and f.variant() == 2, "then it is itself again, whatever it still feels")
	return fails


static func _test_its_other_shapes_keep_their_coats(cfg: Dictionary) -> int:
	var f := _as("fox", cfg)
	var coats := {}
	for i in 40:
		_run(f, 700.0, "")
		_run(f, 3.0, "calm" if i % 2 == 0 else "guarding")
		var worn: Dictionary = coats.get(f.species(), {})
		worn[f.variant()] = true
		coats[f.species()] = worn
	var one_each := true
	for sp in coats:
		one_each = one_each and (coats[sp] as Dictionary).size() == 1 and (coats[sp] as Dictionary).has(f.coat_of(sp))
	return _ok(coats.size() >= 3 and one_each, "as a cat it is always the same cat, and so on (%s)" % str(coats))


static func _test_a_feeling_it_answers_already(cfg: Dictionary) -> int:
	var f := _as("cat", cfg)
	_run(f, 700.0, "")
	return _ok(_run(f, 5.0, "calm") == 0, "a calm cat stays a cat")


# Hours before it becomes another animal, its visits begin to be to that one.
static func _test_on_its_way_to_another(cfg: Dictionary) -> int:
	var fails := 0
	var f := _as("fox", cfg)
	f.set_lean("rabbit")
	var worn := {}
	for i in 12:
		_run(f, 700.0, "")
		_run(f, 3.0, "calm")
		worn[f.species()] = true
	fails += _ok(worn.keys() == ["rabbit"], "on its way to being a rabbit, that's what a calm moment makes it")
	_run(f, 700.0, "")
	_run(f, 3.0, "guarding")
	fails += _ok(f.species() == "wolf", "but a feeling a rabbit doesn't answer is answered as ever")
	fails += _ok(not f.is_at_home(), "and it doesn't become anything in the middle of a visit")
	_run(f, 300.0, "")
	fails += _ok(f.is_at_home() and f.species() == "fox", "only once it is itself again")
	return fails


static func _test_a_worlds_secret_shape_is_never_chosen(cfg: Dictionary) -> int:
	var worn := {}
	var f := _as("wolf", cfg)
	for i in 40:
		_run(f, 700.0, "", 0.5, ["fox"])
		_run(f, 3.0, "lively", 0.5, ["fox"])
		worn[f.species()] = true
	var fails := 0
	fails += _ok(worn.keys() == ["bird"], "the shape a world's secret needs is never one a feeling takes it to there")
	var g := _as("fox", cfg)
	_run(g, 700.0, "", 0.5, ["wolf"])
	fails += _ok(_run(g, 5.0, "guarding", 0.5, ["wolf"]) == 0, "and with nothing else to be, it stays itself")
	return fails


static func _test_asked_for_shapes_are_held_then_it_is_itself(cfg: Dictionary) -> int:
	var f := _as("fox", cfg)
	var fails := 0
	fails += _ok(f.instruct("wolf", 0.5) and f.species() == "wolf" and f.variant() == f.coat_of("wolf"), "asked to be a wolf, it is, in its own coat")
	fails += _ok(_run(f, 50.0, "calm") == 0 and f.species() == "wolf", "and holds it, whatever it feels")
	_run(f, 120.0, "calm")
	fails += _ok(f.species() == "fox", "then it goes back to what it is")
	return fails


static func _test_something_that_needs_its_shape(cfg: Dictionary) -> int:
	var f := _as("fox", cfg)
	_run(f, 700.0, "")
	_run(f, 1.0, "guarding")
	f.postpone_drift(400.0)
	var fails := 0
	fails += _ok(_run(f, 390.0, "") == 0 and f.species() == "wolf", "something it's in the middle of keeps it in a shape")
	fails += _ok(_run(f, 20.0, "") == 1 and f.species() == "fox", "until it's done")
	return fails


# An ordinary hour: the feeling changes every 20 to 60 seconds, as it does for someone walking about and stopping.
static func _test_it_is_mostly_itself(cfg: Dictionary) -> int:
	var fails := 0
	var share := {}
	var changes := {}
	for bond in [0.05, 1.0]:
		var own_t := 0.0
		var n := 0
		for sd in 10:
			var f := _as(["cat", "fox", "rabbit", "bird", "wolf"][sd % 5], cfg, 40 + sd)
			var r := _rng(100 + sd)
			var t := 0.0
			while t < 7200.0:
				var span := r.randf_range(20.0, 60.0)
				var feeling: String = ["calm", "lively", "calm", "lively", "guarding", ""][r.randi_range(0, 5)]
				for i in int(span):
					if f.update(1.0, bond, {}, feeling):
						n += 1
					if f.species() == f.own_species():
						own_t += 1.0
				t += span
		share[bond] = own_t / 72000.0
		changes[bond] = n / 20.0
	fails += _ok(share[0.05] > 0.5 and share[0.05] < 0.8, "a new companion is its own animal over half the time (%d%%, %.0f changes an hour)" % [roundi(share[0.05] * 100.0), changes[0.05]])
	fails += _ok(share[1.0] > 0.8 and share[1.0] < 0.97, "a bonded one nearly always (%d%%, %.0f an hour)" % [roundi(share[1.0] * 100.0), changes[1.0]])
	fails += _ok(changes[0.05] <= 30.0 and changes[1.0] <= 15.0, "and it doesn't flicker")
	return fails


static func _test_a_new_one_is_at_ease_far_off(cfg: Dictionary) -> int:
	var fc: Dictionary = cfg["daemon_form"]["feeling"]
	var fails := 0
	for c in [[0.0, "guarding"], [900.0, ""]]:
		var f := FormFeeling.new(fc)
		for i in 400:
			f.update(DT, { "player_speed": 60.0, "apart": 500.0, "comfort": c[0] })
		fails += _ok(f.feeling() == c[1], "500 px off, one at ease to %d px feels \"%s\"" % [int(c[0]), f.feeling()])
	return fails
