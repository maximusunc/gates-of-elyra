class_name TestOhMachine
## Tests for Ohmstead's living rules (OhMachine): in circuit (links, loops, where your companion joins your line), the
## Lines Out (packets, plugs, brightness), the Draft (cells, the pen, today's picture and finding it on the floor:
## the same vectors as server/test/ohmstead_living_test.exs), the clock's breath and running with the runners.

const HEART := [".X.X.", "XXXXX", "XXXXX", ".XXX.", "..X.."]
const LOOP := ["XXXX", "X..X", "X..X", "XXXX"]


static func run_all() -> int:
	var fails := 0
	print("TestOhMachine")
	fails += _test_lines()
	fails += _test_loops()
	fails += _test_join()
	fails += _test_lines_out()
	fails += _test_draft()
	fails += _test_breath()
	fails += _test_runners()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_lines() -> int:
	var f := 0
	var l := OhMachine.line_of(Vector2(300, 256 + 5), 128.0, 9.0)
	f += _ok(l.y == 2 and l.x == OhMachine.NONE, "on a horizontal bright line, off any vertical one")
	l = OhMachine.line_of(Vector2(-128 - 8, 950), 128.0, 9.0)
	f += _ok(l.x == -1 and l.y == OhMachine.NONE, "on a vertical line west of the origin")
	l = OhMachine.line_of(Vector2(384, -256), 128.0, 9.0)
	f += _ok(l == Vector2i(3, -2), "on a crossing: both")
	l = OhMachine.line_of(Vector2(300, 300), 128.0, 9.0)
	f += _ok(l == Vector2i(OhMachine.NONE, OhMachine.NONE), "between lines: none")

	# three on one horizontal line, one too far, one off it
	var pts := [Vector2(100, 256), Vector2(400, 258), Vector2(260, 254), Vector2(1400, 256), Vector2(200, 300)]
	var ls := OhMachine.links(pts, 128.0, 9.0, 768.0)
	f += _ok(ls.size() == 2, "two links along the line (the far one is out of reach, the other is off it)")
	f += _ok(ls[0]["a"] == 0 and ls[0]["b"] == 2 and ls[1]["a"] == 2 and ls[1]["b"] == 1, "each linked to the next along")
	f += _ok(bool(ls[0]["horizontal"]) and float(ls[0]["at"]) == 256.0, "the link lies on the line itself")
	f += _ok(float(ls[0]["from"]) == 100.0 and float(ls[0]["to"]) == 260.0, "and covers the stretch between them")
	# a vertical one, and two at the same spot (one point, no link)
	ls = OhMachine.links([Vector2(512, 100), Vector2(514, 400), Vector2(1000, 0), Vector2(1001, 1)], 128.0, 9.0, 768.0)
	f += _ok(ls.size() == 1 and not bool(ls[0]["horizontal"]) and float(ls[0]["at"]) == 512.0, "a vertical link; two at one spot don't link")
	f += _ok(OhMachine.links([Vector2(0, 0)], 128.0, 9.0, 768.0).is_empty(), "alone: no current")
	return f


static func _test_loops() -> int:
	var f := 0
	var four := [Vector2(128, 128), Vector2(384, 128), Vector2(128, 384), Vector2(386, 381)]
	var lp := OhMachine.loops(four, 128.0, 9.0, 768.0)
	f += _ok(lp.size() == 1 and lp[0] == Rect2(128, 128, 256, 256), "four on the corners close one loop")
	f += _ok(OhMachine.loops(four.slice(0, 3), 128.0, 9.0, 768.0).is_empty(), "three corners: no loop")
	f += _ok(OhMachine.loops(four, 128.0, 9.0, 200.0).is_empty(), "too big a square: no loop")
	var six := four + [Vector2(640, 128), Vector2(640, 384)]
	lp = OhMachine.loops(six, 128.0, 9.0, 768.0)
	f += _ok(lp.size() == 3 and lp[0].size.x == 256.0 and lp[2].size.x == 512.0, "six make three loops, smallest first")
	return f


static func _test_join() -> int:
	var f := 0
	var j := OhMachine.join_point(Vector2(300, 256), Vector2(200, 300), 128.0, 9.0, 60.0)
	f += _ok(j == Vector2(240, 256), "joins you on your line, on its own side")
	j = OhMachine.join_point(Vector2(512, 300), Vector2(530, 260), 128.0, 9.0, 60.0)
	f += _ok(j == Vector2(512, 240), "a vertical line: above you, where it is")
	j = OhMachine.join_point(Vector2(512, 256), Vector2(600, 262), 128.0, 9.0, 60.0)
	f += _ok(j == Vector2(572, 256), "on a crossing: the line it's nearer")
	f += _ok(OhMachine.join_point(Vector2(300, 300), Vector2(0, 0), 128.0, 9.0, 60.0) == Vector2.INF, "off the lines: nowhere")
	return f


static func _test_lines_out() -> int:
	var f := 0
	f += _ok(OhMachine.packets(0, 10.0, 448.0, 70.0, 6, 1).is_empty(), "nobody there: no packets")
	var p := OhMachine.packets(3, 10.0, 448.0, 70.0, 6, 1)
	f += _ok(p.size() == 3, "a packet for each person")
	var q := OhMachine.packets(3, 11.0, 448.0, 70.0, 6, 1)
	f += _ok(is_equal_approx(fposmod(float(q[0]) - float(p[0]), 448.0), 70.0), "they run outward at the packet speed")
	f += _ok(OhMachine.packets(40, 0.0, 448.0, 70.0, 6, 1).size() == 6, "at most packet_max")
	for d in p:
		f += _ok(float(d) >= 0.0 and float(d) < 448.0, "on the line")
	var panel := Vector2(1152, -248)
	f += _ok(OhMachine.nearest_slot(Vector2(1150, -248 + 24 * 5 + 3), panel, 24.0, 22, 20.0) == 5, "standing at the sixth plug")
	f += _ok(OhMachine.nearest_slot(Vector2(1200, -248), panel, 24.0, 22, 20.0) == -1, "too far from any plug")
	f += _ok(OhMachine.nearest_slot(Vector2(1152, 900), panel, 24.0, 22, 20.0) == -1, "below the panel")
	f += _ok(OhMachine.nearest_slot(Vector2(1152, -248), panel, 24.0, 0, 20.0) == -1, "no lines yet")
	f += _ok(OhMachine.brightness(0, 5) == 0.0 and OhMachine.brightness(1, 5) > 0.3, "a spark lights a line")
	f += _ok(OhMachine.brightness(5, 5) == 1.0 and OhMachine.brightness(9, 5) == 1.0, "five make it as bright as it goes")
	f += _ok(OhMachine.brightness(3, 5) > OhMachine.brightness(2, 5), "more sparks, brighter")
	return f


static func _test_draft() -> int:
	var f := 0
	var o := Vector2(-576, 832)
	f += _ok(OhMachine.cell_of(Vector2(-576, 832), o, 32.0, 12, 8) == Vector2i(0, 0), "the first cell")
	f += _ok(OhMachine.cell_of(Vector2(-576 + 32 * 11 + 31, 832 + 32 * 7 + 1), o, 32.0, 12, 8) == Vector2i(11, 7), "the last")
	f += _ok(OhMachine.cell_of(Vector2(-577, 900), o, 32.0, 12, 8) == Vector2i(-1, -1), "off the Draft")
	f += _ok(OhMachine.pen_next("") == "draw" and OhMachine.pen_next("draw") == "rub" and OhMachine.pen_next("rub") == "", "the pen goes round")
	# today's picture: the server's twin is held to these
	var days := [20000, 20001, 20002, 20003, 20004, 20005, 20006, 20007, 20008, 20009]
	var want := [1, 9, 4, 2, 7, 8, 0, 3, 5, 6]
	var got: Array = []
	for d in days:
		got.append(OhMachine.picture_index(d, 10, 23))
	f += _ok(got == want, "today's picture, by the day (shared vectors) got %s" % [got])
	f += _ok(OhMachine.picture_cells(LOOP).size() == 12, "a picture's lit cells")
	# finding it
	var lit := {}
	for c in OhMachine.picture_cells(HEART):
		lit[(c as Vector2i) + Vector2i(3, 2)] = true
	f += _ok(OhMachine.find_picture(lit, HEART, 12, 8) == Vector2i(3, 2), "the heart, where it was drawn")
	lit[Vector2i(3, 2)] = true            # a "." inside its box lit: not the picture any more
	f += _ok(OhMachine.find_picture(lit, HEART, 12, 8) == Vector2i(-1, -1), "a stray cell inside spoils it")
	lit.erase(Vector2i(3, 2))
	lit[Vector2i(0, 0)] = true            # one outside its box: still found
	lit[Vector2i(11, 7)] = true
	f += _ok(OhMachine.find_picture(lit, HEART, 12, 8) == Vector2i(3, 2), "stray cells outside don't matter")
	lit.erase(Vector2i(5, 4))             # one of its own missing
	f += _ok(OhMachine.find_picture(lit, HEART, 12, 8) == Vector2i(-1, -1), "a missing cell: not yet")
	var loop := {}
	for c in OhMachine.picture_cells(LOOP):
		loop[(c as Vector2i) + Vector2i(8, 4)] = true
	f += _ok(OhMachine.find_picture(loop, LOOP, 12, 8) == Vector2i(8, 4), "the loop in the far corner")
	f += _ok(OhMachine.find_picture(loop, LOOP, 11, 8) == Vector2i(-1, -1), "only on the floor")
	return f


static func _test_breath() -> int:
	var f := 0
	f += _ok(is_equal_approx(OhMachine.breath_age(150_000 * 7 + 2500, 150.0), 2.5), "two and a half seconds into a breath")
	f += _ok(OhMachine.breath_number(150_000 * 7 + 2500, 150.0) == 7, "the seventh breath")
	f += _ok(OhMachine.breath_radius(1.0, 1.6, 300.0) == -1.0, "still climbing the beam")
	f += _ok(is_equal_approx(OhMachine.breath_radius(2.6, 1.6, 300.0), 300.0), "then out at its speed")
	return f


static func _test_runners() -> int:
	var f := 0
	var rs := [{ "pos": Vector2(200, 0), "dir": Vector2.RIGHT }, { "pos": Vector2(50, 0), "dir": Vector2.RIGHT },
		{ "pos": Vector2(0, 60), "dir": Vector2.UP }]
	f += _ok(OhMachine.runner_to_join(rs, Vector2.ZERO, 96.0) == 1, "the nearest passing runner")
	rs = [{ "pos": Vector2(-50, 0), "dir": Vector2.RIGHT }]
	f += _ok(OhMachine.runner_to_join([{ "pos": Vector2(0, 60), "dir": Vector2.UP }], Vector2.ZERO, 96.0) == -1, "not one running straight at it")
	f += _ok(OhMachine.runner_to_join(rs, Vector2(500, 0), 96.0) == -1, "none near")
	return f
