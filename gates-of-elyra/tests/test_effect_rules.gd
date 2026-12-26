class_name TestEffectRules
## Tests for EffectRules, the pure half of food's effects and treats: one effect each, how the time left is said, the
## shared turns of play, whose companion a treat is for, and the bond's warmth from treats tapering through a day.


static func run_all() -> int:
	var fails := 0
	print("TestEffectRules")
	var h := EffectRules.Holds.new()
	fails += _ok(h.start("me", "spring", 1000, 0) == "", "a first effect replaces nothing")
	fails += _ok(h.kind_of("me", 500) == "spring" and h.left("me", 400) == 600, "it lasts, and says how long")
	fails += _ok(h.start("me", "spring", 1000, 500) == "", "the same again just starts afresh")
	fails += _ok(h.start("me", "glow", 1000, 600) == "spring" and h.kind_of("me", 600) == "glow", "another takes its place")
	fails += _ok(h.kind_of("me", 1601) == "" and h.left("me", 2000) == 0 and h.all(2000).is_empty(), "and runs out")
	h.start("a", "company", 500, 0)
	h.start("b", "company", 9000, 0)
	fails += _ok(h.ids("company", 1000) == ["b"], "who has company now")
	fails += _ok(EffectRules.label(480000) == "8 min" and EffectRules.label(479000) == "8 min" and EffectRules.label(59000) == "<1 min",
		"the chip's time")
	fails += _ok(EffectRules.about(61000) == "About 2 minutes left." and EffectRules.about(60000) == "About 1 minute left.", "and said")
	fails += _ok(EffectRules.play_slot(47999, 24.0) == 1 and EffectRules.play_slot(48000, 24.0) == 2
		and EffectRules.play_turn(2) != EffectRules.play_turn(3), "play comes round by the shared clock")
	var others := [{ "id": "f", "pos": Vector2(20, 0) }]
	fails += _ok(EffectRules.treat_for(Vector2.ZERO, Vector2(60, 0), others, 44.0) == "f", "a friend's companion right by you")
	fails += _ok(EffectRules.treat_for(Vector2.ZERO, Vector2(10, 0), others, 44.0) == "", "yours when it's nearer")
	fails += _ok(EffectRules.treat_for(Vector2.ZERO, Vector2(200, 0), [{ "id": "f", "pos": Vector2(90, 0) }], 44.0) == "",
		"and not one across the way")
	var saved := EffectRules.treated({}, 5)
	saved = EffectRules.treated(saved, 5)
	fails += _ok(EffectRules.treats_today(saved, 5) == 2 and EffectRules.treats_today(saved, 6) == 0, "treats are counted by the day")
	fails += _ok(is_equal_approx(EffectRules.warmth(0.004, 0.5, 0), 0.004) and is_equal_approx(EffectRules.warmth(0.004, 0.5, 2), 0.001),
		"each warms less than the last")
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1
