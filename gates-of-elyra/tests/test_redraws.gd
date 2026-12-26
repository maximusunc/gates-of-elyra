class_name TestRedraws
## What the grove draws again, and what it leaves up: a swaying crown only once it has moved enough to see (TreeView).

static func run_all() -> int:
	print("TestRedraws")
	var fails := 0
	var t := _tree()
	var drawn := 0
	var worst := 0.0
	var shown := 0.0
	for i in 600:   # ten seconds at 60 a second
		t._time = 100.0 + i / 60.0
		if t.looks_different():
			drawn += 1
			shown = t._sway(1.0)
		worst = maxf(worst, absf(t._sway(1.0) - shown))
	fails += _ok(drawn > 60 and drawn < 200, "ten seconds of wind take %d drawings, not 600" % drawn)
	fails += _ok(worst < TreeView.SWAY_STEP, "and it's never more than %.2f px from where it should be" % worst)
	t.glow_radius = 20.0
	fails += _ok(t.looks_different() and t.looks_different(), "one that glows is drawn every frame, as it breathes")
	t.glow_radius = 0.0
	t._time += 0.001
	t.looks_different()
	fails += _ok(not t.looks_different(), "...and one that doesn't isn't")
	t.shake()
	fails += _ok(t.looks_different() and t.looks_different(), "an axe's bite is drawn every frame")
	t.free()

	var mill := _tree()
	mill.angle_frames = [null, null]
	var plain := _tree()
	var was := PerspectiveView.view_yaw
	mill._time = 100.0
	plain._time = 100.0
	mill.looks_different()
	plain.looks_different()
	PerspectiveView.view_yaw = was + 0.4
	fails += _ok(mill.looks_different(), "a thing drawn from several sides is drawn again as the view turns")
	fails += _ok(not plain.looks_different(), "one that looks the same from everywhere isn't")
	PerspectiveView.view_yaw = was
	mill.free()
	plain.free()

	var forms := PalView.available_forms()
	forms.append({ "species": "nobody", "variants": 1 })
	fails += _ok(PalView.available_forms().size() == forms.size() - 1, "the list of shapes is found once, and nobody can spoil it for the rest")
	return fails


static func _tree() -> TreeView:
	var t := TreeView.new()
	t.phase = 0.3
	return t


static func _ok(cond: bool, what: String) -> int:
	print(("  PASS  " if cond else "  FAIL  ") + what)
	return 0 if cond else 1
