class_name TestPalSheets
## The animal sheets match what data/pals.json says about them, whatever their cell size and density (the animals are
## baked from 3D rigs: wider cells, two sheet pixels to a game pixel), and everything that reads a sheet by hand
## (portraits, how it is sampled, the brick rebuild) follows.


static func run_all() -> int:
	print("TestPalSheets")
	var fails := 0
	fails += _test_sheets_fit_the_registry()
	fails += _test_rigged_animals_keep_their_size()
	fails += _test_portraits()
	fails += _test_dressing()
	fails += _test_redrawn_in_a_medium()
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
			var rows := (sheet["rows"] as Dictionary).size()
			var want := Vector2(cols * int(sheet["frame"][0]), rows * int(sheet["frame"][1]))
			if size != want:
				fails += _ok(false, "%s_%d is %s, but its cells make %s" % [sp, v, size, want])
			checked += 1
	return fails + _ok(checked > 20, "every animal sheet is as big as its cells say (%d sheets)" % checked)


static func _test_rigged_animals_keep_their_size() -> int:
	var fails := 0
	var tops := {}
	for sp in ["fox", "wolf", "cat", "rabbit", "bird"]:
		var info := PalView.sheet_info(sp, 0)
		if info.is_empty():
			fails += _ok(false, "the %s has a sheet" % sp)
			continue
		var s: Dictionary = info["sheet"]
		fails += _ok(is_equal_approx(float(s["scale"]) * float(s["density"]), 1.0), "a denser sheet is drawn smaller, so the %s keeps its size" % sp)
		fails += _ok(bool(s["smooth"]) and not bool(s["crisp"]), "the %s is drawn smooth, like the players" % sp)
		tops[sp] = CharacterAnchors.of_animal(s, "top").y
		fails += _ok(tops[sp] < -8.0 and tops[sp] > -24.0, "its head is about where a %s's is (%.1f)" % [sp, tops[sp]])
	fails += _ok(tops.size() == 5 and tops["wolf"] < tops["fox"], "a wolf stands over a fox")
	fails += _ok(tops.size() == 5 and tops["rabbit"] > tops["cat"] + 1.0 and tops["bird"] > tops["rabbit"] + 2.0, "a rabbit is smaller than a cat, and a bird smaller still")
	return fails + _ok(tops.size() == 5 and tops["cat"] > tops["wolf"] + 2.0, "a cat's head is measured, not the tail it holds up behind it")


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
	var drawn: Dictionary = PalView.sheet_info("glimmerhop", 0)["sheet"]
	var n := Node2D.new()
	CrispPixels.dress(n, fox)
	var fails := _ok(n.material == null and n.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "worn as a fox, a node is drawn smooth")
	CrispPixels.dress(n, { "crisp": true })
	fails += _ok(n.material == CrispPixels.material() and n.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "in finer pixel art, it gets the crisp shader")
	CrispPixels.dress(n, drawn)
	fails += _ok(n.material == null and n.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "wearing a hand-drawn sheet, it gives it back")
	# a world's own look wins, whichever comes first
	CrispPixels.dress(n, fox)
	OtherworldLook.apply(n, { "facet": {} })
	fails += _ok(n.material == OtherworldLook.facet_material(), "a world's own look replaces it")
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


## Underroot and the other worlds with a medium of their own redraw a whole sheet, 3 texels to a game px. Too wide for a
## phone's textures, it is folded; it must never be left as it is, which is a plain-pixel animal in a painted world.
static func _test_redrawn_in_a_medium() -> int:
	var fails := 0
	var folded := 0
	for sp in ["cat", "fox", "wolf", "rabbit", "bird"]:
		var info := PalView.sheet_info(sp, 0)
		var s: Dictionary = info["sheet"]
		var frame := Vector2(s["frame"][0], s["frame"][1])
		var cells := Vector2i((info["tex"] as Texture2D).get_size() / frame)
		var cell := frame * ScratchLook.OUT_PX / float(s["density"])
		var plan := ScratchLook.layout(cells, cell)
		var size: Vector2i = plan["size"]
		var cfg := { "wrap": plan["wrap"], "wrap_rows": cells.y }
		folded += 1 if int(plan["wrap"]) > 0 else 0
		var places := {}
		var inside := size.x <= ScratchLook.MAX_SIDE and size.y <= ScratchLook.MAX_SIDE
		for r in cells.y:
			for c in cells.x:
				var at := PalSprite.cell_at(cfg, c, r)
				places[at] = true
				inside = inside and (at.x + 1) * cell.x <= size.x and (at.y + 1) * cell.y <= size.y
		fails += _ok(inside and places.size() == cells.x * cells.y, "redrawn, the %s's sheet fits (%s), every cell in its own place" % [sp, size])
	fails += _ok(folded > 0 and PalSprite.cell_at({}, 9, 2) == Vector2i(9, 2), "a wide one is folded, any other is as it was")
	for medium in ScratchLook.MEDIUMS:
		fails += _ok((load(ScratchLook.MEDIUMS[medium]) as Shader).code.contains("uniform float fine"),
			"redrawn in %s, an animal's sheet keeps its smallest marks" % medium)
	var n := Node2D.new()
	OtherworldLook.apply(n, { "ink": {} })
	CrispPixels.dress(n, PalView.sheet_info("fox", 0)["sheet"])
	fails += _ok(n.material == null and n.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "and there it's drawn as smooth art, not crisp pixels")
	n.free()
	return fails
