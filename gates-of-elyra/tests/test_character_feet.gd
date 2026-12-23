class_name TestCharacterFeet
## Every character drawer stands its feet exactly on the node's origin (CharacterAnchors). For each kind of sheet,
## this finds the lowest solid pixel of the standing pose in the ART itself and works out where the drawer puts it:
## it must be y = 0, within half a pixel. Change a drawer's placement or re-bake art with a different gap under
## the feet and this fails, instead of every glow, shadow and wading line quietly floating off.

const TOL := 0.5


static func run_all() -> int:
	var fails := 0
	print("TestCharacterFeet")
	fails += _test_animals_stand_on_the_origin()
	fails += _test_floaters_hover_over_it()
	fails += _test_people_stand_on_the_origin()
	fails += _test_the_classic_companion_stands_on_the_origin()
	fails += _test_anchors()
	return fails


# The row just under the lowest solid pixel (alpha over a half: faint glow or shading doesn't count) of cell
# (col, row) of `img`, in texels from the cell's top, or -1 if it's empty.
static func _lowest(img: Image, col: int, row: int, w: int, h: int) -> int:
	var low := PalView.lowest_solid(img, Rect2i(col * w, row * h, w, h))
	return low if low > 0 else -1


static func _image(path: String) -> Image:
	var tex: Texture2D = load(path)
	var img: Image = tex.get_image() if tex != null else null
	if img != null and img.is_compressed():
		img.decompress()
	return img


static func _test_animals_stand_on_the_origin() -> int:
	var fails := 0
	var species: Dictionary = PalView.registry().get("species", {})
	var checked := 0
	for sp in species:
		if PalView.hovers(sp):
			continue
		var info := PalView.sheet_info(sp, 0)
		if info.is_empty():
			continue
		var sheet: Dictionary = info["sheet"]
		var img := _image(PalView._sheet_path(PalView.registry(), sp, 0))
		var fw := int(sheet["frame"][0])
		var fh := int(sheet["frame"][1])
		var sc := float(sheet["scale"])
		var rows: Dictionary = sheet.get("rows", {})
		for facing in rows:
			var r := int(rows[facing])
			var low := _lowest(img, int(sheet.get("stand_col", 0)), r, fw, fh)
			if low < 0:
				continue
			# PalSprite.draw: the cell's top is at cell_bottom - fh * sc, a texel is sc world px
			var feet_y := PalSprite.cell_bottom(sheet, r) - fh * sc + low * sc
			if absf(feet_y) > TOL:
				printerr("  FAIL %s facing %s: feet drawn at y=%.2f, not 0" % [sp, facing, feet_y])
				fails += 1
			checked += 1
	if checked < 20:
		printerr("  FAIL only %d animal rows checked (no pal art?)" % checked)
		fails += 1
	if fails == 0:
		print("  ok   animals' feet are drawn on the origin (%d facings)" % checked)
	return fails


static func _test_floaters_hover_over_it() -> int:
	var fails := 0
	for sp in ["lumejelly", "puffkin", "bubblefin"]:
		var info := PalView.sheet_info(sp, 0)
		if info.is_empty():
			continue
		var feet := CharacterAnchors.of_animal(info["sheet"], "feet")
		if feet.y > 0.01:
			printerr("  FAIL %s's underside is below the ground (%.1f)" % [sp, feet.y])
			fails += 1
	if fails == 0:
		print("  ok   floaters are drawn in the air over the origin")
	return fails


static func _test_people_stand_on_the_origin() -> int:
	var fails := 0
	var dir := DirAccess.open(RigSheets.BAKED_DIR)
	var checked := 0
	if dir != null:
		for f in dir.get_files():
			if not f.ends_with(".png"):
				continue
			var img := _image(RigSheets.BAKED_DIR + f)
			if img == null:
				continue
			var k := RigSheets.SMOOTH_SCALE if img.get_height() == RigSheets.CELL * RigSheets.SMOOTH_SCALE * RigSheets.ROWS else 1
			var cell := RigSheets.CELL * k
			var sc := 1.0 / float(k)
			for row in RigSheets.ROWS:
				var low := _lowest(img, 8, row, cell, cell)   # col 8: standing (idle_frame)
				if low < 0:
					continue
				# SpriteActor.draw: the cell's top is at below - cell * sc
				var feet_y := float(RigSheets.FOOT) - cell * sc + low * sc
				if absf(feet_y) > TOL:
					printerr("  FAIL person %s row %d: feet drawn at y=%.2f, not 0" % [f, row, feet_y])
					fails += 1
				checked += 1
			if checked >= 24:
				break
	if checked == 0:
		printerr("  FAIL no baked person sheets to check")
		fails += 1
	if fails == 0:
		print("  ok   people's feet are drawn on the origin (%d facings)" % checked)
	return fails


static func _test_the_classic_companion_stands_on_the_origin() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/art.json").get("characters", {}).get("companion", {})
	var path := String(cfg.get("sprite", ""))
	if path == "" or not ResourceLoader.exists(path):
		print("  ok   (no classic companion art)")
		return 0
	var img := _image(path)
	var fh := int(cfg["frame"][1])
	var fw := int(cfg["frame"][0])
	for row in 3:
		var low := _lowest(img, 0, row, fw, fh)
		var feet_y := CompanionSprite.CELL_BOTTOM - fh + low
		if absf(feet_y) > TOL:
			printerr("  FAIL classic companion row %d: feet drawn at y=%.2f" % [row, feet_y])
			fails += 1
	if fails == 0:
		print("  ok   the classic companion's feet are drawn on the origin")
	return fails


static func _test_anchors() -> int:
	var fails := 0
	var info := PalView.sheet_info("cat", 0)
	if not info.is_empty():
		var s: Dictionary = info["sheet"]
		var feet := CharacterAnchors.of_animal(s, "feet")
		var top := CharacterAnchors.of_animal(s, "top")
		var perched := CharacterAnchors.of_animal(s, "feet", 20.0)
		if absf(feet.y) > 0.01 or top.y > -8.0 or absf(perched.y + 20.0) > 0.01:
			printerr("  FAIL cat anchors: feet %s top %s perched %s" % [feet, top, perched])
			fails += 1
	if CharacterAnchors.of(null, "ground") != Vector2.ZERO or CharacterAnchors.of(null, "top").y >= 0.0:
		printerr("  FAIL defaults")
		fails += 1
	if fails == 0:
		print("  ok   anchors: feet on the ground, the head above, a perch lifts both")
	return fails
