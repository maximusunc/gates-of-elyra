class_name TestGfWriter
## Tests for GLYPHFALL's living rules (GfWriter, docs/worlds/glyphfall.md). TARGETS are shared with the server's twin
## (server/test/glyphfall_test.exs): keep them equal.

## [cycle, target(cycle, 44, 19), target(cycle, 7, 0)]
const TARGETS := [[-3, 11, 1], [0, 38, 6], [1, 3, 5], [2, 28, 0], [4909000, 26, 4], [4909001, 7, 1], [4909002, 42, 0],
	[4909003, 5, 3]]
const CFG := { "period_s": 360, "travel_s": 75, "live_cycles": 2, "hold_cycles": 5 }


static func run_all() -> int:
	var fails := 0
	print("TestGfWriter")
	fails += _test_targets()
	fails += _test_phases()
	fails += _test_caret()
	fails += _test_describe()
	fails += _test_wrap()
	fails += _test_writ()
	fails += _test_may_write()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_targets() -> int:
	var f := 0
	var ok := true
	for v in TARGETS:
		ok = ok and GfWriter.target(int(v[0]), 44, 19) == int(v[1]) and GfWriter.target(int(v[0]), 7, 0) == int(v[2])
	f += _ok(ok, "target: the shared vectors")
	var twice := false
	var seen := {}
	for c in range(4909000, 4911000):
		if GfWriter.target(c, 44, 19) == GfWriter.target(c - 1, 44, 19):
			twice = true
		seen[GfWriter.target(c, 44, 19)] = true
	f += _ok(not twice, "never the same thing twice running")
	f += _ok(seen.size() == 44, "every thing comes up in time (%d of 44)" % seen.size())
	f += _ok(GfWriter.target(5, 0, 1) == -1 and GfWriter.target(5, 1, 1) == 0, "no things, or one")
	f += _ok(GfWriter.cycle_of(1767225600000, 360000) == 4908960 and GfWriter.cycle_of(-1, 360000) == -1, "cycle_of: the shared vectors")
	return f


static func _test_phases() -> int:
	var f := 0
	var c := 100
	var start := c * 360000
	f += _ok(GfWriter.phase(start - 1, c, CFG, false)["phase"] == GfWriter.PHASE_NONE, "before its cycle: nothing")
	f += _ok(GfWriter.phase(start + 1000, c, CFG, false)["phase"] == GfWriter.PHASE_COMING, "the caret on its way")
	f += _ok(GfWriter.phase(start + 75000, c, CFG, false)["phase"] == GfWriter.PHASE_STRUCK, "then crossed out")
	f += _ok(GfWriter.phase(start + 700000, c, CFG, true)["phase"] == GfWriter.PHASE_KEPT, "a stet keeps it")
	f += _ok(GfWriter.phase(start + 720000, c, CFG, true)["phase"] == GfWriter.PHASE_NONE, "...and once settled it is plain again")
	f += _ok(GfWriter.phase(start + 720000, c, CFG, false)["phase"] == GfWriter.PHASE_REVISED, "no stet: the second thought")
	f += _ok(GfWriter.phase(start + 720000 + 5 * 360000 - 1, c, CFG, false)["phase"] == GfWriter.PHASE_REVISED
		and GfWriter.phase(start + 720000 + 5 * 360000, c, CFG, false)["phase"] == GfWriter.PHASE_NONE, "...for a while, then the first comes back")
	f += _ok(not GfWriter.can_stet(start + 1000, c, CFG) and GfWriter.can_stet(start + 75000, c, CFG)
		and GfWriter.can_stet(start + 719999, c, CFG) and not GfWriter.can_stet(start + 720000, c, CFG), "stet: only while crossed out")
	var act := GfWriter.active_cycles(start + 10, CFG)
	f += _ok(act.size() == 7 and act[0] == c - 6 and act[6] == c, "seven cycles can show at once")
	return f


static func _test_caret() -> int:
	var f := 0
	var a := Vector2(0, 0)
	var b := Vector2(300, 200)
	var s := 10 * 360000
	f += _ok(GfWriter.caret_at(s, CFG, a, b, Vector2.ZERO) == a, "the caret starts at the last thing")
	var mid := GfWriter.caret_at(s + 30000, CFG, a, b, Vector2.ZERO)
	f += _ok(is_equal_approx(mid.y, 0.0) and mid.x > 0.0 and mid.x <= 300.0, "it runs across first, along the line")
	var late := GfWriter.caret_at(s + 70000, CFG, a, b, Vector2.ZERO)
	f += _ok(is_equal_approx(late.x, 300.0) and late.y > 0.0, "then down")
	f += _ok(GfWriter.caret_at(s + 80000, CFG, a, b, Vector2(28, -30)) == b + Vector2(28, -30), "and waits beside the thing")
	return f


static func _test_describe() -> int:
	var f := 0
	var one := GfWriter.describe([{ "name": "Mossy Wren", "form": "fox", "seated": false }], "by the water", false, 0)
	f += _ok(one == "Mossy Wren stands by the water, and a fox waits at their feet.", "one reader: '%s'" % one)
	var gone := GfWriter.describe([{ "name": "Mossy Wren", "form": "fox", "seated": false }], "by the water", true, 0)
	f += _ok(gone == "Mossy Wren stood by the water, and a fox waited at their feet.", "...in the past tense once they walk on")
	var sat := GfWriter.describe([{ "name": "Mossy Wren", "form": "", "seated": true }], "in the margin", false, 1)
	f += _ok(sat.begins_with("Mossy Wren sits in the margin. their companion keeps"), "sitting, with no animal worn: '%s'" % sat)
	var two := GfWriter.describe([{ "name": "A", "form": "fox", "seated": false }, { "name": "B", "form": "cat", "seated": false }], "on the path", false, 0)
	f += _ok(two == "A and B stand on the path together. their companions, a fox and a cat, have found each other.", "two together: '%s'" % two)
	var many := GfWriter.describe([{ "name": "A" }, { "name": "B" }, { "name": "C" }, { "name": "D" }], "here", false, 1)
	f += _ok(many.begins_with("A, B and 2 others stand here together"), "a crowd: '%s'" % many)
	f += _ok(GfWriter.describe([{ "name": "<x>:1" }], "here", false, 2).begins_with("x stands"), "names only as the page can write them")
	f += _ok(GfWriter.describe([], "here", false, 0) == "", "nobody, nothing")
	f += _ok(GfWriter.seed_of("a,b") == GfWriter.seed_of("a,b") and GfWriter.seed_of("a,b") != GfWriter.seed_of("b,a"), "a stable seed per group")
	return f


static func _test_wrap() -> int:
	var f := 0
	var rows := GfWriter.wrap("the quick brown fox jumps over the lazy dog", 12)
	f += _ok(rows == ["the quick", "brown fox", "jumps over", "the lazy dog"], "wraps at spaces: %s" % [rows])
	f += _ok(GfWriter.wrap("abcdefghij", 4) == ["abcd", "efgh", "ij"], "a long word is cut")
	return f


static func _test_writ() -> int:
	var f := 0
	var cfg := { "type_s": 1.0, "become_s": 2.0, "fade_s": 60.0 }
	var w0 := GfWriter.writ_look(0.5, 600.0, cfg)
	f += _ok(is_equal_approx(float(w0["typed"]), 0.5) and float(w0["word"]) == 1.0 and float(w0["thing"]) == 0.0, "typed in as a word")
	var w1 := GfWriter.writ_look(10.0, 600.0, cfg)
	f += _ok(float(w1["thing"]) == 1.0 and float(w1["word"]) == 0.0, "then it is the thing it names")
	var w2 := GfWriter.writ_look(570.0, 600.0, cfg)
	f += _ok(float(w2["thing"]) == 0.0 and float(w2["word"]) > 0.4 and float(w2["word"]) < 0.6, "near the end a word again, fading")
	f += _ok(float(GfWriter.writ_look(601.0, 600.0, cfg)["word"]) == 0.0, "then gone")
	f += _ok(GfWriter.todays_line(3, ["a", "b"]) == "b" and GfWriter.todays_line(-1, ["a", "b"]) == "b" and GfWriter.todays_line(0, []) == "", "today's line, in turn")
	return f


static func _test_may_write() -> int:
	var f := 0
	var rect := Rect2(0, 0, 100, 100)
	var keep := [[Vector2(80, 80), 15.0]]
	f += _ok(GfWriter.may_write(Vector2(10, 10), rect, keep, [], 26.0) == "", "room to write")
	f += _ok(GfWriter.may_write(Vector2(-1, 10), rect, keep, [], 26.0) == "outside", "outside the Unwritten")
	f += _ok(GfWriter.may_write(Vector2(85, 85), rect, keep, [], 26.0) == "kept", "a kept spot")
	f += _ok(GfWriter.may_write(Vector2(10, 10), rect, keep, [Vector2(20, 20)], 26.0) == "crowded", "too near another word")
	return f
