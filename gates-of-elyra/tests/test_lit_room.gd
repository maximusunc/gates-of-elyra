class_name TestLitRoom
## A room painted by light (LitRoom, LitFigure): its units and the world's agree, what was baked stands where the world's spec has it,
## and every animal's coat and pose has something to be drawn with. Skips itself where the pictures aren't (an export leaves them out).


static func run_all() -> int:
	print("TestLitRoom")
	var fails := 0
	var mid := Vector2(976, 448)
	var p := Vector2(701, 333)
	fails += _check("a place in the world goes to the room's units and back", LitRoom.px(LitRoom.units(p, mid), 0.0, mid).distance_to(p) < 0.01)
	fails += _check("higher up is higher on the screen", LitRoom.px(Vector2.ZERO, 1.0, mid).y < mid.y)
	var area := Rect2(480, 152, 992, 652)
	fails += _check("a step back in the doorway doesn't flicker", LitRoom.wants(Vector2(474, 460), area, true) and not LitRoom.wants(Vector2(474, 460), area, false)
		and not LitRoom.wants(Vector2(460, 460), area, true) and LitRoom.wants(Vector2(500, 460), area, false))
	fails += _check("facing you, away, right and left", LitFigure.row_of(Vector2.DOWN) == [0, false] and LitFigure.row_of(Vector2.UP) == [4, false]
		and LitFigure.row_of(Vector2.RIGHT) == [2, false] and LitFigure.row_of(Vector2.LEFT) == [2, true] and LitFigure.row_of(Vector2(-1, 1)) == [1, true])
	fails += _check("a pal sheet's columns find ours", LitFigure.column_of(7) == 7 and LitFigure.column_of(8) == 8 and LitFigure.column_of(23) == 15
		and LitFigure.column_of(24) == 16 and LitFigure.column_of(39) == 31)
	if not LitRoom.ready_for("gallery"):
		print("  (no pictures here: the rest is skipped)")
		return fails
	var pals: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pals.json"))["species"]
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ruin_light/figures.json"))
	for sp in ["fox", "wolf", "cat", "rabbit", "bird"]:
		var last := 23
		for g in pals[sp]["gaits"]:
			last = maxi(last, int(g["col"]) + int(g["frames"]) - 1)
		fails += _check("%s: a picture for every pose" % sp, LitFigure.has(sp) and LitFigure.column_of(last) == int(sheets[sp]["cols"]) - 1)
		var all := true
		for v in int(pals[sp]["variants"]):
			for part in sheets[sp]["parts"]:
				all = all and LitFigure.coat(sp, v).has(part)
		fails += _check("%s: every coat has a colour for every part" % sp, all and sheets[sp]["parts"].size() < 10)
	var room: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ruin_light/gallery.json"))
	var spec := WorldData.load_json("res://tests/world_fixtures/ruin.json")
	var pillars := 0
	var off := 0
	for t in spec["trees"]:
		if String(t[2]) == "ru_pillar":
			var u := LitRoom.units(Vector2(t[0], t[1]), mid)
			pillars += 1
			var near := INF
			for q in room["posts"]:
				near = minf(near, u.distance_to(Vector2(q[0], q[1])))
			off += int(near > 0.05 and Rect2(480, 160, 992, 640).has_point(Vector2(t[0], t[1])))
	fails += _check("the pillars stand where the world has them", pillars >= 10 and off == 0)
	var names := {}
	for l in room["lights"]:
		names[l["name"]] = l["pos"][0]
	var ok := names.size() == 8
	for s in spec["ru_life"]["sconces"]:
		if String(s["id"]).contains("_gal_"):
			ok = ok and names.has(s["id"]) and absf(float(names[s["id"]]) - LitRoom.units(Vector2(s["at"][0], s["at"][1]), mid).x) < 0.05
	fails += _check("every sconce here has its own light, where it hangs", ok)
	var kept := true
	for f in DirAccess.get_files_at("res://assets/ruin_light"):
		if f.ends_with(".webp.import"):
			kept = kept and FileAccess.get_file_as_string("res://assets/ruin_light/" + f).contains("process/fix_alpha_border=false")
	fails += _check("no picture is repainted where its alpha (a number here) is nought", kept)
	return fails


static func _check(what: String, ok: bool) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	return 0 if ok else 1
