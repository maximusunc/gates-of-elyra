class_name TestRig
## Tests for the character rig (scripts/presentation/rig/): paths kept as numbers, the style's
## colour treatment, and that every look in every style draws completely. Whether it looks the
## same as the Python design tool is checked by eye with tools/charart/parity.py.


static func run_all() -> int:
	var fails := 0
	print("TestRig")
	fails += _test_parse()
	fails += _test_builder_matches_parse()
	fails += _test_colours()
	fails += _test_every_kind_draws()
	fails += _test_back_and_walk()
	fails += _test_sliders_move_things()
	fails += _test_same_look_same_drawing()
	fails += _test_sit_and_lie()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_parse() -> int:
	var f := 0
	var p := RigPath.parse("M10,20 l5,0 h5 V40 Q0,0 1,1 z")
	var want := PackedFloat64Array([RigPath.MOVE, 10, 20, RigPath.LINE, 15, 20, RigPath.LINE, 20, 20,
			RigPath.LINE, 20, 40, RigPath.QUAD, 0, 0, 1, 1, RigPath.CLOSE])
	f += _ok(p.cmds == want, "relative and absolute commands become absolute numbers")
	var q := RigPath.parse("M0,0 10,0 10,10")
	f += _ok(q.cmds.size() == 9 and q.cmds[3] == RigPath.LINE, "further pairs after a move are lines")
	f += _ok(RigPath.parse("M10,20 l5,0 h5 V40 Q0,0 1,1 z") == p, "the same text is parsed once")
	var e := RigPath.parse("M-5,0 a5,4 0 1 0 10,0 a5,4 0 1 0 -10,0 Z")
	f += _ok(e.cmds == RigPath.oval(0, 0, 5, 4).cmds, "an ellipse from text matches oval()")
	var two := RigPath.parse("M0,0 L1,0 L1,1 Z m2,2 l1,0 l0,1 z")
	f += _ok(two.cmds[10] == RigPath.MOVE and two.cmds[11] == 2.0 and two.cmds[12] == 2.0, "a relative move after Z starts from the subpath's start")
	return f


static func _test_builder_matches_parse() -> int:
	var f := 0
	var built := RigPath.new().m(1, 2).h(3).v(4).h(-3).z()
	f += _ok(built.cmds == RigPath.parse("M1,2 h3 v4 h-3 Z").cmds, "the builder and the parser agree")
	return f


static func _test_colours() -> int:
	var f := 0
	f += _ok(RigCanvas.mix("#000000", "#ffffff", 0.5) == "#808080", "mix")
	f += _ok(RigCanvas.dark("#ffffff", 0.0) == "#ffffff", "dark(0) is the colour itself")
	var soft := RigCanvas.new(RigParts.style("soft"))
	f += _ok(soft.tone("#c9603d") == "#c9603d", "soft keeps colours")
	var story := RigCanvas.new(RigParts.style("storybook"))
	f += _ok(story.tone("#c9603d") != "#c9603d" and story.tone("#fff") == "#fff", "storybook mutes full colours only")
	return f


static func _looks() -> Array:
	return [
		{},
		{"kind": "critter", "ear": "bear", "hair": "none", "tail": "stub", "belly": 0.8, "build": 1.3},
		{"kind": "dino", "ear": "none", "hair": "none", "tail": "dino", "spots": "#4f8a4a", "bottom": "shorts", "mouth_style": "fang"},
		{"kind": "alien", "ear": "none", "hair": "none", "antennae": "#f2c65a", "eyes_style": "big", "top": "dress", "bottom": "none"},
		{"kind": "robot", "hair": "none", "top": "coat"},
		{"hair": "curly", "glasses": "#c2902f", "top": "overalls", "mouth_style": "open", "nose": true},
		{"hair": "short", "beard": "#e8e6ef", "scarf": "#d6a23c", "eyes_style": "happy"},
		{"horns": "#f4e6cc", "hair": "bun", "ear": "pointy", "freckles": true},
		{"hair": "braids", "top": "dress", "bottom": "none"},
		{"hair": "mohawk", "ear": "cat", "tail": "fluffy", "top": "tee", "eyes_style": "comic"},
		{"hair": "long", "ear": "floppy", "eyes_style": "pixel", "head_shape": "wide"},
	]


static func _draws(c: RigCanvas) -> bool:
	var p := RigPainter.new()
	p.paint(c, Transform2D(0.0, Vector2(0.1, 0.1), 0.0, Vector2.ZERO))
	return p.failed == 0 and p.triangle_count() > 100


static func _test_every_kind_draws() -> int:
	var f := 0
	var bad := []
	for st in ["soft", "pixel", "button", "storybook", "inked"]:
		for look in _looks():
			if not _draws(RigPerson.front(look, st)) or not _draws(RigPerson.side(look, st)):
				bad.append("%s %s" % [st, look])
	f += _ok(bad.is_empty(), "every kind and feature draws in every style, front and side" + ("" if bad.is_empty() else " %s" % [bad]))
	return f


static func _test_back_and_walk() -> int:
	var f := 0
	var bad := []
	for look in _looks():
		for ph in [0.0, 0.25, 0.5, 0.75]:
			if not _draws(RigPerson.front(look, "soft", ph, true)) or not _draws(RigPerson.side(look, "soft", ph)):
				bad.append(look)
	f += _ok(bad.is_empty(), "the back view and the walk draw")
	var still := RigPerson.front({}, "soft")
	var step := RigPerson.front({}, "soft", 0.25)
	f += _ok(still.shapes.size() == step.shapes.size(), "a walk pose has the same parts")
	return f


static func _bottom(c: RigCanvas) -> float:
	var p := RigPainter.new()
	p.paint(c, Transform2D.IDENTITY)
	var lo := -INF
	for v in p.points:
		lo = maxf(lo, v.y)
	return lo


static func _top(c: RigCanvas) -> float:
	var p := RigPainter.new()
	p.paint(c, Transform2D.IDENTITY)
	var hi := INF
	for v in p.points:
		hi = minf(hi, v.y)
	return hi


static func _test_sliders_move_things() -> int:
	var f := 0
	var normal := RigPerson.front({}, "soft")
	var tall := RigPerson.front({"height": 1.3}, "soft")
	f += _ok(_top(tall) < _top(normal) - 20.0, "a taller player's head is higher")
	f += _ok(absf(_bottom(tall) - _bottom(normal)) < 2.0, "the feet stay on the ground")
	return f


static func _test_same_look_same_drawing() -> int:
	var f := 0
	var a := RigPainter.new()
	a.paint(RigPerson.side({"hair": "curly"}, "button", 0.3), Transform2D.IDENTITY)
	var b := RigPainter.new()
	b.paint(RigPerson.side({"hair": "curly"}, "button", 0.3), Transform2D.IDENTITY)
	f += _ok(a.points == b.points and a.colors == b.colors, "the same look draws the same, every time")
	return f


static func _bounds(c: RigCanvas) -> Rect2:
	var p := RigPainter.new()
	p.paint(c, Transform2D.IDENTITY)
	var r := Rect2(p.points[0], Vector2.ZERO)
	for v in p.points:
		r = r.expand(v)
	return r


static func _test_sit_and_lie() -> int:
	var f := 0
	var bad := []
	for st in ["soft", "pixel", "storybook"]:
		for look in _looks():
			for c in [RigPerson.front(look, st, -1.0, false, "sit"), RigPerson.front(look, st, -1.0, true, "sit"),
					RigPerson.side(look, st, 0.0, "sit"), RigPerson.side(look, st, 0.0, "lie"),
					RigPerson.front(look, st, -1.0, false, "lie")]:
				if not _draws(c):
					bad.append("%s %s" % [st, look])
	f += _ok(bad.is_empty(), "sitting and lying draw for every kind" + ("" if bad.is_empty() else " %s" % [bad]))
	var stand := _bounds(RigPerson.side({}, "soft"))
	var sit := _bounds(RigPerson.side({}, "soft", 0.0, "sit"))
	f += _ok(sit.position.y > stand.position.y + 20.0, "sitting lowers the head")
	f += _ok(absf(sit.end.y - stand.end.y) < 2.0, "a sitter's feet stay on the ground")
	var front_sit := _bounds(RigPerson.front({}, "soft", -1.0, false, "sit"))
	f += _ok(absf(front_sit.end.y - _bounds(RigPerson.front({}, "soft")).end.y) < 2.0, "from the front too")
	var lie := RigPerson.side({}, "soft", 0.0, "lie")
	var lb := _bounds(lie)
	f += _ok(lie.w == 580.0 and lb.size.x > lb.size.y * 2.0, "lying is across the screen, on a square canvas")
	f += _ok(Rect2(0, 0, 580, 580).encloses(lb), "lying fits its canvas")
	return f
