class_name TestLitRoom
## The Ruin painted by light (LitHalls, LitRoom, LitFigure): its units and the world's agree, what was baked stands where the world's spec has it,
## and every animal's coat and pose has something to be drawn with. Skips itself where the pictures aren't (an export leaves them out).


static func run_all() -> int:
	print("TestLitRoom")
	var fails := 0
	var mid := Vector2(976, 448)
	var p := Vector2(701, 333)
	fails += _check("a place in the world goes to the room's units and back", LitRoom.px(LitRoom.units(p, mid), 0.0, mid).distance_to(p) < 0.01)
	fails += _check("higher up is higher on the screen", LitRoom.px(Vector2.ZERO, 1.0, mid).y < mid.y)
	fails += _check("facing you, away, right and left", LitFigure.row_of(Vector2.DOWN) == [0, false] and LitFigure.row_of(Vector2.UP) == [4, false]
		and LitFigure.row_of(Vector2.RIGHT) == [2, false] and LitFigure.row_of(Vector2.LEFT) == [2, true] and LitFigure.row_of(Vector2(-1, 1)) == [1, true])
	fails += _check("a pal sheet's columns find ours", LitFigure.column_of(7) == 7 and LitFigure.column_of(8) == 8 and LitFigure.column_of(23) == 15
		and LitFigure.column_of(24) == 16 and LitFigure.column_of(39) == 31)
	if not LitHalls.ready_for(["gallery"]):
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
	fails += _rooms(WorldData.load_json("res://tests/world_fixtures/ruin.json"))
	var kept := true
	for f in DirAccess.get_files_at("res://assets/ruin_light"):
		if f.ends_with(".webp.import"):
			kept = kept and FileAccess.get_file_as_string("res://assets/ruin_light/" + f).contains("process/fix_alpha_border=false")
	fails += _check("no picture is repainted where its alpha (a number here) is nought", kept)
	return fails


static func _rooms(spec: Dictionary) -> int:
	var fails := 0
	var halls := LitHalls.new()
	for n in LitHalls.RUIN:
		if FileAccess.file_exists("res://assets/ruin_light/%s.json" % n):
			var r := LitRoom.new()
			r.setup(n)
			halls.add_child(r)
			halls.rooms[n] = r
	fails += _check("every room has its pictures' plan", halls.rooms.size() == LitHalls.RUIN.size())
	var astray: Array = []
	for t in spec["trees"]:                                    # columns throw shadows from where the world has them
		var p := Vector2(t[0], t[1])
		if String(t[2]) == "ru_pillar":
			var r := halls.room_at(p)
			var near := INF
			for q in r.data["posts"]:
				near = minf(near, LitRoom.units(p, r.centre).distance_to(Vector2(q[0], q[1])))
			if near > 0.06:
				astray.append(p)
	fails += _check("the pillars stand where the world has them %s" % [astray], astray.is_empty())
	var dark: Array = []
	for s in spec["ru_life"]["sconces"]:
		var at := WorldData.to_vec2(s["at"]) + Vector2(0, 40)
		var r := halls.room_at(at)
		var ok := false
		for l in r.data["lights"]:
			ok = ok or (l["name"] == s["id"] and absf(float(l["pos"][0]) - LitRoom.units(at, r.centre).x) < 0.05)
		if not ok:
			dark.append(s["id"])
	fails += _check("every sconce has its own light, where it hangs %s" % [dark], dark.is_empty())
	var hues := true
	for r: LitRoom in halls.rooms.values():
		var ls: Array = r.data["lights"]
		hues = hues and ls.size() >= 2 and ls.size() <= 8
		for l in ls:
			hues = hues and LitRoom.HUES.has(l.get("hue", "?"))
	fails += _check("no room has more lights than can be drawn, and each has a colour", hues)
	var kinds := { "gallery": Vector2(900, 460), "threshold": Vector2(0, 460), "warren": Vector2(900, 0), "cistern": Vector2(0, -700), "grove": Vector2(-900, -760),
		"paired_hall": Vector2(-900, -100), "sanctum": Vector2(-1900, 0), "entrance": Vector2(0, 960), "wood": Vector2(0, 1400), "wood_w": Vector2(-700, 1500) }
	var found := true
	for k in kinds:
		found = found and halls.room_at(kinds[k]).id == k
	fails += _check("a place knows its room", found)
	var gal: LitRoom = halls.rooms["gallery"]
	fails += _check("a step back in the doorway doesn't flicker", halls.room_at(Vector2(478, 460), gal) == gal and halls.room_at(Vector2(478, 460)) != gal and halls.room_at(Vector2(470, 460), gal) != gal)
	fails += _check("someone behind the room's back wall is hidden, and nobody else", LitHalls.behind(Vector2(900, 120), gal) == 0.0 and LitHalls.behind(Vector2(900, 20), gal) == 1.0
		and LitHalls.behind(Vector2(900, 300), gal) == 1.0 and LitHalls.behind(Vector2(300, 120), gal) == 1.0)
	halls.free()
	return fails


static func _check(what: String, ok: bool) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	return 0 if ok else 1
