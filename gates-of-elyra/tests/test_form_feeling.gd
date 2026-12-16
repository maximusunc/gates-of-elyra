class_name TestFormFeeling
## Tests for FORM AS FEELING (L-1): FormFeeling (which feeling the moment has) and the way
## CompanionForm answers a feeling with a shape. All pure: plain facts in, a feeling and a species out.

const DT := 0.1


static func run_all() -> int:
	var fails := 0
	print("TestFormFeeling")
	fails += _test_starts_neutral()
	fails += _test_stillness_becomes_calm()
	fails += _test_sitting_is_calm_at_once()
	fails += _test_a_nudge_does_not_break_calm()
	fails += _test_arrival_is_lively_then_fades()
	fails += _test_setting_off_after_a_rest_is_lively()
	fails += _test_a_short_stop_is_not_a_rest()
	fails += _test_apart_becomes_guarding()
	fails += _test_world_adds_to_a_feeling()
	fails += _test_change_needs_to_settle()
	# CompanionForm answering a feeling
	fails += _test_form_answers_a_feeling()
	fails += _test_form_keeps_a_shape_that_fits()
	fails += _test_form_respects_min_gap()
	fails += _test_form_returns_to_signature_when_neutral()
	fails += _test_form_avoid_is_never_chosen()
	fails += _test_directed_hold_beats_feeling()
	fails += _test_postpone_beats_feeling()
	fails += _test_a_lapsed_hold_is_not_dropped_at_once()
	fails += _test_slow_drift_stays_inside_the_feeling()
	fails += _test_null_feeling_is_the_old_clock()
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


static func _feel_cfg() -> Dictionary:
	return {
		"threshold": 0.3, "margin": 0.12, "settle": 1.0,
		"still_speed": 12.0, "still_drain": 3.0,
		"calm_after": 2.0, "calm_full": 4.0, "calm_level": 0.8, "seated_level": 0.9,
		"lively_arrive": 0.7, "lively_set_off": 0.6, "set_off_rest": 3.0, "lively_fade": 20.0,
		"apart_distance": 200.0, "apart_after": 2.0, "apart_full": 4.0, "apart_drain": 0.5, "apart_level": 0.7,
	}


static func _run(f: FormFeeling, seconds: float, speed: float, apart: float = 0.0, seated: bool = false) -> void:
	var t := 0.0
	while t < seconds:
		f.update(DT, { "player_speed": speed, "apart": apart, "seated": seated })
		t += DT


static func _test_starts_neutral() -> int:
	var f := FormFeeling.new(_feel_cfg())
	_run(f, 1.0, 100.0)
	return _ok(f.feeling() == "", "walking along with nothing happening is neutral")


static func _test_stillness_becomes_calm() -> int:
	var f := FormFeeling.new(_feel_cfg())
	_run(f, 1.5, 0.0)
	var early := f.feeling()
	_run(f, 5.0, 0.0)
	return _ok(early == "" and f.feeling() == "calm", "standing still a while becomes calm, not at once")


static func _test_sitting_is_calm_at_once() -> int:
	var f := FormFeeling.new(_feel_cfg())
	_run(f, 1.2, 0.0, 0.0, true)   # just past settle
	return _ok(f.feeling() == "calm", "sitting down is calm as soon as it settles")


static func _test_a_nudge_does_not_break_calm() -> int:
	var f := FormFeeling.new(_feel_cfg())
	_run(f, 8.0, 0.0)
	_run(f, 0.3, 100.0)   # a nudge of the stick
	_run(f, 0.5, 0.0)
	return _ok(f.feeling() == "calm", "a brief nudge of the stick doesn't break calm")


static func _test_arrival_is_lively_then_fades() -> int:
	var f := FormFeeling.new(_feel_cfg())
	f.arrive()
	_run(f, 2.0, 100.0)
	var early := f.feeling()
	_run(f, 20.0, 100.0)
	return _ok(early == "lively" and f.feeling() == "", "arriving is lively, and a long walk fades back to neutral")


static func _test_setting_off_after_a_rest_is_lively() -> int:
	var f := FormFeeling.new(_feel_cfg())
	_run(f, 6.0, 0.0)
	_run(f, 3.0, 100.0)
	return _ok(f.feeling() == "lively", "setting off after a real rest is lively")


static func _test_a_short_stop_is_not_a_rest() -> int:
	var f := FormFeeling.new(_feel_cfg())
	_run(f, 3.0, 100.0)
	_run(f, 1.0, 0.0)
	_run(f, 3.0, 100.0)
	return _ok(f.feeling() == "", "a short stop and go is not a lively moment")


static func _test_apart_becomes_guarding() -> int:
	var f := FormFeeling.new(_feel_cfg())
	_run(f, 1.0, 100.0, 400.0)
	var early := f.feeling()
	_run(f, 5.0, 100.0, 400.0)
	var apart := f.feeling()
	_run(f, 12.0, 100.0, 20.0)
	return _ok(early == "" and apart == "guarding" and f.feeling() == "",
		"apart a while becomes guarding, and eases once together again")


static func _test_world_adds_to_a_feeling() -> int:
	var f := FormFeeling.new(_feel_cfg())
	f.set_world({ "guarding": 0.5, "nonsense": 1.0 })
	_run(f, 2.0, 100.0)
	var walking := f.feeling()
	_run(f, 8.0, 0.0)   # calm (0.8) outweighs the place (0.5)
	return _ok(walking == "guarding" and f.feeling() == "calm",
		"a dark place is guarding while you walk, and stopping to rest still turns it calm")


static func _test_change_needs_to_settle() -> int:
	var f := FormFeeling.new(_feel_cfg())
	f.update(DT, { "player_speed": 0.0, "seated": true })
	var at_once := f.feeling()
	_run(f, 0.5, 0.0, 0.0, false)   # got straight back up
	return _ok(at_once == "" and f.feeling() == "", "a feeling that doesn't last is never reported")


# ---- CompanionForm answering a feeling ----

static func _forms() -> Array:
	return [
		{ "species": "cat", "variants": 2 }, { "species": "fox", "variants": 2 },
		{ "species": "rabbit", "variants": 2 }, { "species": "bird", "variants": 2 },
		{ "species": "wolf", "variants": 2 },
	]


static func _form_cfg(interval: float = 1000.0) -> Dictionary:
	return {
		"enabled": true, "morph_interval": [interval, interval],
		"hold_low": 5.0, "hold_high": 5.0,
		"preferred_bias_low": 0.0, "preferred_bias_high": 0.0,
		"species_profiles": {
			"cat": { "curiosity": 0.5, "energy": 0.35, "clinginess": 0.7 },
			"fox": { "curiosity": 0.9, "energy": 0.7, "clinginess": 0.4 },
			"rabbit": { "curiosity": 0.5, "energy": 0.6, "clinginess": 0.5 },
			"bird": { "curiosity": 0.8, "energy": 0.9, "clinginess": 0.25 },
			"wolf": { "curiosity": 0.6, "energy": 0.55, "clinginess": 0.85 },
		},
		"feeling": {
			"min_gap": 10.0, "rest_after": 4.0, "rest_bias_low": 1.0, "rest_bias_high": 1.0,
			"species": { "calm": ["cat", "rabbit"], "lively": ["bird", "fox"], "guarding": ["wolf"] },
		},
	}


static func _fox_identity() -> Dictionary:
	return { "curiosity": 0.9, "energy": 0.7, "clinginess": 0.4 }


static func _test_form_answers_a_feeling() -> int:
	var fails := 0
	for seed in [1, 2, 3, 4, 5, 6]:
		var f := CompanionForm.new(_forms(), _form_cfg(), _rng(seed))
		f.update(DT, 0.5, {}, "guarding")
		fails += _ok(f.species() == "wolf", "guarding turns it wolf (seed %d)" % seed)
	return fails


static func _test_form_keeps_a_shape_that_fits() -> int:
	var f := CompanionForm.new(_forms(), _form_cfg(), _rng(3))
	f.instruct("cat", 0.0)
	f.update(6.0, 0.0, {}, "calm")   # the hold lapses
	var changed := false
	for i in 200:
		changed = f.update(DT, 0.0, {}, "calm") or changed
	return _ok(f.species() == "cat" and not changed, "a shape that already fits the feeling is kept")


static func _test_form_respects_min_gap() -> int:
	var f := CompanionForm.new(_forms(), _form_cfg(), _rng(4))
	f.update(DT, 0.5, {}, "guarding")          # -> wolf, gap starts
	for i in 50:                               # 5 s of calm, inside the 10 s gap
		f.update(DT, 0.5, {}, "calm")
	var held := f.species()
	for i in 60:                               # past the gap
		f.update(DT, 0.5, {}, "calm")
	return _ok(held == "wolf" and ["cat", "rabbit"].has(f.species()),
		"it never shifts twice within min_gap, then answers the new feeling")


static func _test_form_returns_to_signature_when_neutral() -> int:
	var f := CompanionForm.new(_forms(), _form_cfg(), _rng(5))
	f.update(DT, 1.0, _fox_identity(), "guarding")   # wolf
	for i in 90:                                      # 9 s neutral: past rest_after, inside the gap
		f.update(DT, 1.0, _fox_identity(), "")
	var waiting := f.species()
	for i in 30:
		f.update(DT, 1.0, _fox_identity(), "")
	return _ok(waiting == "wolf" and f.species() == "fox",
		"neutral for a while, it goes back to its signature shape (once the gap allows)")


static func _test_form_avoid_is_never_chosen() -> int:
	var fails := 0
	for seed in [1, 2, 3, 4, 5, 6, 7, 8]:
		var f := CompanionForm.new(_forms(), _form_cfg(), _rng(seed))
		f.instruct("wolf", 0.0)
		f.update(6.0, 0.0, {}, "guarding")
		f.update(11.0, 0.0, {}, "guarding")   # the hold lapses, then the gap after it
		f.update(DT, 0.0, {}, "lively", ["fox"])
		fails += _ok(f.species() == "bird", "a feeling never chooses a shape the world keeps out (seed %d)" % seed)
	# With every answer kept out, it simply stays as it is.
	var g := CompanionForm.new(_forms(), _form_cfg(), _rng(9))
	g.instruct("cat", 0.0)
	g.update(6.0, 0.0, {}, "calm")
	g.update(11.0, 0.0, {}, "calm")
	g.update(DT, 0.0, {}, "guarding", ["wolf"])
	fails += _ok(g.species() == "cat", "with nothing left to choose it stays as it is")
	return fails


static func _test_directed_hold_beats_feeling() -> int:
	var f := CompanionForm.new(_forms(), _form_cfg(), _rng(6))
	f.instruct("rabbit", 1.0)
	for i in 40:
		f.update(DT, 1.0, {}, "guarding")
	return _ok(f.species() == "rabbit" and f.is_holding(), "a shape you asked for is held, whatever it feels")


static func _test_postpone_beats_feeling() -> int:
	var f := CompanionForm.new(_forms(), _form_cfg(), _rng(7))
	f.instruct("fox", 0.0)
	f.update(6.0, 0.0, {}, "lively")
	f.update(11.0, 0.0, {}, "lively")     # the hold lapses, then the gap after it
	f.postpone_drift(8.0)
	for i in 70:
		f.update(DT, 0.0, {}, "guarding")
	var held := f.species()
	for i in 20:
		f.update(DT, 0.0, {}, "guarding")
	return _ok(held == "fox" and f.species() == "wolf", "a world's hold on its shape outlasts a feeling")


static func _test_a_lapsed_hold_is_not_dropped_at_once() -> int:
	var f := CompanionForm.new(_forms(), _form_cfg(), _rng(12))
	f.instruct("fox", 0.0)                # held 5 s
	for i in 100:                         # 10 s: the hold is over, the gap after it is not
		f.update(DT, 0.0, {}, "guarding")
	var kept := f.species()
	for i in 60:
		f.update(DT, 0.0, {}, "guarding")
	return _ok(kept == "fox" and f.species() == "wolf",
		"a shape you asked for is kept a while after its hold ends, then the feeling has its say")


static func _test_slow_drift_stays_inside_the_feeling() -> int:
	var f := CompanionForm.new(_forms(), _form_cfg(3.0), _rng(8))
	var seen := {}
	for i in 2000:
		f.update(DT, 0.0, {}, "calm")
		if i > 5:
			seen[f.species()] = true
	return _ok(seen.size() == 2 and seen.has("cat") and seen.has("rabbit"),
		"the slow drift carries on, but only between the feeling's own shapes")


static func _test_null_feeling_is_the_old_clock() -> int:
	var a := CompanionForm.new(_forms(), _form_cfg(1.0), _rng(21))
	var cfg_old := _form_cfg(1.0)
	cfg_old.erase("feeling")
	var b := CompanionForm.new(_forms(), cfg_old, _rng(21))
	var same := true
	for i in 300:
		a.update(DT, 0.5, _fox_identity())
		b.update(DT, 0.5, _fox_identity())
		same = same and a.species() == b.species() and a.variant() == b.variant()
	return _ok(same, "with no feeling passed, the form behaves exactly as before")
