class_name TestLfStage
## Tests for LfStage (Lanternfold's living-in rules): tonight's bill, the role's ground spot, kept shadows fading, the
## still-hold, a lantern slide's crossing and shadows that meet. The projection vectors at the end are shared with the
## server's twin (server/test/lanternfold_living_test.exs, Server.Worlds.Lanternfold.project/3).

const FACE := { "x0": -190.0, "x1": 190.0, "base_y": -960.0, "height": 112.0 }
const LANTERN := Vector2(0, -810)


static func run_all() -> int:
	var fails := 0
	print("TestLfStage")
	fails += _test_the_bill_turns_daily_and_comes_round()
	fails += _test_a_role_spot_throws_the_role()
	fails += _test_kept_shadows_sink_back()
	fails += _test_the_hold()
	fails += _test_a_slide_crosses_the_face()
	fails += _test_shadows_meet_only_by_the_light()
	fails += _test_projection_vectors()
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1


static func _test_the_bill_turns_daily_and_comes_round() -> int:
	var f := 0
	var seen := {}
	for d in range(20000, 20004):
		seen[LfStage.play_of(d, 4)] = true
	f += _ok(seen.size() == 4, "four days, four plays")
	f += _ok(LfStage.play_of(20000, 4) == LfStage.play_of(20004, 4), "it comes round again")
	f += _ok(LfStage.play_of(20000, 4) != LfStage.play_of(20001, 4), "tomorrow is another play")
	f += _ok(LfStage.play_of(20000, 0) == -1, "no plays, no bill")
	f += _ok(LfStage.play_of(19999, 4) >= 0 and LfStage.play_of(-3, 4) >= 0, "every day has one")
	return f


static func _test_a_role_spot_throws_the_role() -> int:
	var f := 0
	for role in [[-80.0, 2.2], [40.0, 2.6], [-150.0, 1.6], [75.0, 1.7]]:
		var at := LfStage.role_spot(FACE, LANTERN, role[0], role[1])
		var p := ShadowCast.project(FACE, LANTERN, at, 0.0)
		f += _ok(bool(p["ok"]) and absf(float(p["x"]) - role[0]) < 0.01 and absf(float(p["s"]) - role[1]) < 0.01,
			"standing at %s throws x %.0f at %.1fx" % [at, role[0], role[1]])
		f += _ok(ShadowCast.in_cone(FACE, LANTERN, at), "  ...and it is on the lit stage")
	return f


static func _test_kept_shadows_sink_back() -> int:
	var f := 0
	f += _ok(is_equal_approx(LfStage.kept_alpha(900_000, 900_000), 0.55), "fresh: full ink")
	f += _ok(is_equal_approx(LfStage.kept_alpha(700_000, 900_000), 0.55), "still dark for most of its life")
	var mid := LfStage.kept_alpha(200_000, 900_000)
	f += _ok(mid > 0.0 and mid < 0.55, "then it fades (%.2f)" % mid)
	f += _ok(LfStage.kept_alpha(100_000, 900_000) < mid, "  ...steadily")
	f += _ok(LfStage.kept_alpha(0, 900_000) == 0.0 and LfStage.kept_alpha(-5, 900_000) == 0.0, "gone when its time is up")
	f += _ok(LfStage.kept_alpha(10, 0) == 0.0, "no life, no shadow")
	return f


static func _test_the_hold() -> int:
	var f := 0
	var t := 0.0
	var done := false
	for i in 30:
		var r := LfStage.hold_step(t, 2.0, 0.1, 2.5)
		t = float(r["t"])
		done = done or bool(r["done"])
	f += _ok(done and is_equal_approx(t, 2.5), "held still 3 s: kept")
	var r2 := LfStage.hold_step(1.8, 30.0, 0.1, 2.5)
	f += _ok(bool(r2["broken"]) and float(r2["t"]) == 0.0 and not bool(r2["done"]), "moving lets it go")
	var r3 := LfStage.hold_step(1.0, 0.0, 0.1, 2.5)
	f += _ok(not bool(r3["done"]) and not bool(r3["broken"]), "half way: still holding")
	return f


static func _test_a_slide_crosses_the_face() -> int:
	var f := 0
	var a := LfStage.slide_pose(0.0, FACE, 1.0)
	var m := LfStage.slide_pose(0.5, FACE, 1.0)
	var b := LfStage.slide_pose(1.0, FACE, 1.0)
	f += _ok(float(a["x"]) < -190.0 and float(b["x"]) > 190.0, "from off the left to off the right")
	f += _ok(absf(float(m["x"])) < 30.0, "across the middle half way")
	f += _ok(float(a["alpha"]) == 0.0 and float(b["alpha"]) == 0.0 and float(m["alpha"]) == 1.0, "fades in and out")
	var r := LfStage.slide_pose(0.0, FACE, -1.0)
	f += _ok(float(r["x"]) > 190.0, "the other way round from the right")
	var last := -1000.0
	var mono := true
	for i in 21:
		var p := LfStage.slide_pose(float(i) / 20.0, FACE, 1.0)
		mono = mono and float(p["x"]) > last
		last = float(p["x"])
		mono = mono and float(p["v"]) > 30.0 and float(p["v"]) < 90.0
	f += _ok(mono, "it never turns back, and stays up on the face")
	return f


static func _caster(x: float, s: float, ground: Vector2, v: float = 0.0, w: float = 6.0) -> Dictionary:
	return { "x": x, "v": v, "s": s, "w": w, "ground": ground }


static func _test_shadows_meet_only_by_the_light() -> int:
	var f := 0
	# you by the screen (small), your friend near the lantern (big), shadows side by side
	var a := _caster(-20.0, 1.1, Vector2(-18, -950))
	var b := _caster(-20.0 + 6.0 * 1.1 + 6.0 * 3.0 + 2.0, 3.0, Vector2(5, -860))
	f += _ok(LfStage.meeting(a, b), "far apart on the ground, touching on the cliff")
	f += _ok(LfStage.meeting(b, a), "  ...either way round")
	var c := _caster(b["x"], 3.0, Vector2(-30, -950))
	f += _ok(not LfStage.meeting(a, c), "standing side by side on the ground doesn't count")
	var d := _caster(80.0, 3.0, Vector2(30, -860))
	f += _ok(not LfStage.meeting(a, d), "too far apart on the cliff")
	var e := _caster(-20.0, 3.0, Vector2(-7, -860))
	f += _ok(not LfStage.meeting(a, e), "one swallowed by the other isn't touching")
	var g := _caster(b["x"], 3.0, Vector2(5, -860), 80.0)
	f += _ok(not LfStage.meeting(a, g), "one high in the air, one on the ground")
	var p := LfStage.meet_point(a, b)
	f += _ok(p.x > -20.0 and p.x < float(b["x"]) and p.y > 14.0, "they touch between them, at head height")
	return f


## Shared with the server (Server.Worlds.Lanternfold.project/3): [ground x, ground y, ok, x, s].
const PROJECTION := [
	[0.0, -885.0, true, 0.0, 2.0],
	[7.0, -885.0, true, 14.0, 2.0],
	[-36.0, -878.0, true, -79.41, 2.2059],
	[40.0, -935.0, true, 48.0, 1.2],
	[0.0, -800.0, false, 0.0, 0.0],
	[0.0, -795.0, false, 0.0, 0.0],
	[0.0, -970.0, false, 0.0, 0.0],
]


static func _test_projection_vectors() -> int:
	var f := 0
	for row in PROJECTION:
		var p := ShadowCast.project(FACE, LANTERN, Vector2(row[0], row[1]), 0.0)
		var good := bool(p["ok"]) == bool(row[2])
		if bool(row[2]):
			good = good and absf(float(p["x"]) - float(row[3])) < 0.05 and absf(float(p["s"]) - float(row[4])) < 0.001
		f += _ok(good, "projection of (%s, %s)" % [row[0], row[1]])
	return f
