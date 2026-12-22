class_name TestPalSheets
## The animal sheets match what data/pals.json says about them, whatever their cell size and density (the fox, the wolf and the cat are
## baked from 3D rigs: wider cells, two sheet pixels to a game pixel), and everything that reads a sheet by hand
## (portraits, the crisp-pixel shader, the brick rebuild) follows.


static func run_all() -> int:
	print("TestPalSheets")
	var fails := 0
	fails += _test_sheets_fit_the_registry()
	fails += _test_rigged_animals_keep_their_size()
	fails += _test_portraits()
	fails += _test_dressing()
	return fails


static func _ok(cond: bool, what: String) -> int:
	if cond:
		print("  ok   ", what)
		return 0
	printerr("  FAIL ", what)
	return 1


static func _test_sheets_fit_the_registry() -> int:
	var fails := 0
	var reg := PalView.registry()
	var checked := 0
	for sp in reg["species"]:
		for v in int(reg["species"][sp].get("variants", 1)):
			var info := PalView.sheet_info(sp, v)
			if info.is_empty():
				continue
			var sheet: Dictionary = info["sheet"]
			var size := (info["tex"] as Texture2D).get_size()
			var cols := int(sheet["cols"]) + int(sheet["idle_cols"])
			for g in sheet["gaits"]:
				cols = maxi(cols, int(g["col"]) + int(g["frames"]))
			var rows := maxi((sheet["rows"] as Dictionary).size(), int(sheet["fly_row"]) + 1)
			var want := Vector2(cols * int(sheet["frame"][0]), rows * int(sheet["frame"][1]))
			if size != want:
				fails += _ok(false, "%s_%d is %s, but its cells make %s" % [sp, v, size, want])
			checked += 1
	return fails + _ok(checked > 20, "every animal sheet is as big as its cells say (%d sheets)" % checked)


static func _test_rigged_animals_keep_their_size() -> int:
	var fails := 0
	var tops := {}
	for sp in ["fox", "wolf", "cat"]:
		var info := PalView.sheet_info(sp, 0)
		if info.is_empty():
			fails += _ok(false, "the %s has a sheet" % sp)
			continue
		var s: Dictionary = info["sheet"]
		fails += _ok(is_equal_approx(float(s["scale"]) * float(s["density"]), 1.0), "a denser sheet is drawn smaller, so the %s keeps its size" % sp)
		fails += _ok(bool(s["crisp"]), "the %s's sheet asks for even pixels" % sp)
		tops[sp] = CharacterAnchors.of_animal(s, "top").y
		fails += _ok(tops[sp] < -12.0 and tops[sp] > -24.0, "its head is about where a %s's is (%.1f)" % [sp, tops[sp]])
	fails += _ok(tops.size() == 3 and tops["wolf"] < tops["fox"], "a wolf stands over a fox")
	return fails + _ok(tops.size() == 3 and tops["cat"] > tops["wolf"] + 2.0, "a cat's head is measured, not the tail it holds up behind it")


static func _test_portraits() -> int:
	var fails := 0
	for sp in ["cat", "fox", "wolf", "bird"]:
		var info := PalView.sheet_info(sp, 0)
		var s: Dictionary = info["sheet"]
		var r := PalView.portrait_rect(s, "right")
		var img: Image = (info["tex"] as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var cell := Rect2i(int(s["stand_col"]) * int(s["frame"][0]), int(s["rows"]["right"]) * int(s["frame"][1]), int(s["frame"][0]), int(s["frame"][1]))
		var whole := img.get_region(cell).get_used_rect()
		var shown := img.get_region(Rect2i(r)).get_used_rect()
		fails += _ok(is_equal_approx(r.size.x, r.size.y) and shown.size == whole.size, "the %s's portrait is square and shows all of it" % sp)
	return fails


static func _test_dressing() -> int:
	var fox: Dictionary = PalView.sheet_info("fox", 0)["sheet"]
	var rabbit: Dictionary = PalView.sheet_info("rabbit", 0)["sheet"]
	var n := Node2D.new()
	CrispPixels.dress(n, fox)
	var fails := _ok(n.material == CrispPixels.material() and n.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "worn as a fox, a node gets the crisp shader")
	CrispPixels.dress(n, rabbit)
	fails += _ok(n.material == null and n.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "shifted into a rabbit, it gives it back")
	# a world's own look wins, whichever comes first
	CrispPixels.dress(n, fox)
	OtherworldLook.apply(n, { "facet": {} })
	fails += _ok(n.material == OtherworldLook.facet_material() and n.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "a world's own look replaces it")
	CrispPixels.dress(n, fox)
	fails += _ok(n.material == OtherworldLook.facet_material(), "...and shifting there keeps the world's look")
	n.free()
	var b := Node2D.new()
	CrispPixels.dress(b, fox)
	OtherworldLook.apply(b, { "brick": { "cell": 2 } })
	CrispPixels.dress(b, fox)
	fails += _ok(b.material == null, "in the brick world it's plain bricks")
	b.free()
	return fails
