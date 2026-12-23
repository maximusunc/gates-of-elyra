class_name TestPlayerSheets
## Tests for how a live-drawn player's sheet is laid out (PlayerSheetPlan), and for who shares, keeps and lets go of one
## (PlayerSheets). What the pictures look like is tools/rig3d/check_player.py's, which needs a renderer.


static func run_all() -> int:
	var fails := 0
	print("TestPlayerSheets")
	for size in ["full", "others", "crowd"]:
		fails += _test_every_picture_has_a_place(size)
		fails += _test_what_is_asked_for_is_what_was_drawn(size)
	fails += _test_the_order()
	fails += _test_fewer_directions()
	fails += _test_sizes()
	fails += _test_sharing()
	fails += _test_the_model_has_it_all()
	fails += _test_every_face_can_be_drawn()
	return fails


## Every cell a shot fills is inside the sheet, and none is filled twice.
static func _test_every_picture_has_a_place(size: String) -> int:
	var plan := PlayerSheetPlan.of(size)
	var filled := {}
	var ok := true
	for shot in plan.shots:
		for y in shot["size"].y:
			for x in shot["size"].x:
				var at: Vector2i = shot["at"] + Vector2i(x, y)
				ok = ok and not filled.has(at) and at.x < plan.columns and at.y < plan.rows.size()
				filled[at] = true
		ok = ok and shot["facings"].size() * shot["wide"] <= PlayerStudio.PLACES
	return _check("%s: every picture has a place of its own" % size, ok)


## rect() finds each shot's own pictures.
static func _test_what_is_asked_for_is_what_was_drawn(size: String) -> int:
	var plan := PlayerSheetPlan.of(size)
	var cell := Vector2(plan.cell * PlayerSheetPlan.DENSITY)
	var ok := true
	for shot in plan.shots:
		var all: int = PlayerSheetPlan.FRAMES.get(shot["action"], 1)
		for i in shot["facings"].size():
			var r := plan.rect(shot["action"], float(shot["frame"]) / all, shot["facings"][i])
			var want := Rect2(Vector2(shot["at"]) * cell, cell)
			if shot["wide"] == 1:
				want.position.y += i * cell.y
			else:
				want.size.x *= 2.0
			ok = ok and r == want
	ok = ok and plan.rect("run", 1.0, 0) == plan.rect("run", 0.0, 0) and plan.rect("run", -0.01, 0) == plan.rect("run", 0.99, 0)
	return _check("%s: what's asked for is what was drawn there" % size, ok)


static func _test_the_order() -> int:
	var plan := PlayerSheetPlan.of("full")
	var ok: bool = plan.shots[0]["action"] == "idle" and plan.shots[0]["frame"] == 0
	var seen := {}
	var last := {}
	for shot in plan.shots:
		ok = ok and not last.has(shot["action"])
		seen[shot["action"]] = seen.get(shot["action"], 0) + 1
		if shot["last"]:
			last[shot["action"]] = true
	for action in seen:
		ok = ok and seen[action] == plan.count(action) and last.has(action)
	ok = ok and plan.shots[1]["action"] == "run"
	return _check("standing comes first, then the run; an action's last picture is marked", ok)


static func _test_fewer_directions() -> int:
	var plan := PlayerSheetPlan.of("crowd")
	return _check("in a crowd a diagonal is seen from the side", plan.row_of(1) == plan.row_of(2) and plan.row_of(3) == plan.row_of(2)
			and plan.row_of(0) != plan.row_of(2) and plan.row_of(4) != plan.row_of(0) and plan.count("walk") == 0)


static func _test_sizes() -> int:
	var full := PlayerSheetPlan.of("full")
	var others := PlayerSheetPlan.of("others")
	var crowd := PlayerSheetPlan.of("crowd")
	return _check("other people's are smaller, a crowd's smaller still, and none is too big for a phone",
			full.bytes() > others.bytes() * 2 and others.bytes() > crowd.bytes() * 1.5 and full.pixels().x <= 4096)


static func _test_sharing() -> int:
	var look := {"top_color": "#112233"}
	var a := PlayerSheets.acquire(look, "soft")
	var b := PlayerSheets.acquire(look, "soft")
	var c := PlayerSheets.acquire(look, "inked")
	var ok := a == b and a != c and a.users == 2 and not a.has("idle") and not a.whole()
	PlayerSheets.release(a)
	PlayerSheets.release(b)
	var again := PlayerSheets.acquire(look, "soft")
	ok = ok and again == a and a.users == 1
	PlayerSheets.release(again)
	PlayerSheets.release(c)
	for i in PlayerSheets.KEEP_SPARE + 3:
		PlayerSheets.release(PlayerSheets.acquire({"top_color": "#0000%02x" % i}, "soft"))
	ok = ok and PlayerSheets._sheets.size() == PlayerSheets.KEEP_SPARE and a.texture == null
	PlayerSheets.forget_spares()
	ok = ok and PlayerSheets._sheets.is_empty()
	PlayerSheets._node.free()
	PlayerSheets._node = null
	return _check("people who look the same share a sheet; one is kept a while after, not for ever", ok)


## The studio's own idea of the model is the model's: its poses, its parts, and the shaders' tables.
static func _test_the_model_has_it_all() -> int:
	var studio := PlayerStudio.new()
	var ok := studio._names.size() < PlayerStudio.PARTS and studio._names.slice(-PlayerStudio.STAMPS).all(func(n: String) -> bool: return studio._tones[n].has("stamp"))
	for shot in PlayerSheetPlan.of("full").shots:
		ok = ok and studio._anims.has_animation(shot["action"])
	for action in PlayerSheetPlan.FRAMES:
		ok = ok and is_equal_approx(studio._anims.get_animation(action).length * PlayerStudio.FPS, PlayerSheetPlan.FRAMES[action])
	# the blink is a single frame: an import that thins animations out loses it
	studio._stance("idle", 13)
	var eye := studio._from.find_bone("eye.L")
	ok = ok and studio._stances["idle 13"].size[eye].z + studio._stances["idle 13"].size[eye].y < 1.9
	studio.free()
	return _check("the model has every pose and part the studio asks for, and still blinks", ok)


## Every eye and mouth a look may ask for has its drawing (the smooth styles) and its pixels (Pixel), and the fullest face
## fits in what the shaders have room for.
static func _test_every_face_can_be_drawn() -> int:
	var choices: Dictionary = PlayerLook.rules()["choices"]
	var kind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rig3d/player.json"))
	var stamps: Dictionary = kind["stamps"]
	var ok := true
	for n in choices["eyes_style"].size() * choices["mouth_style"].size():
		for kind_ in choices["kind"]:
			var eyes: String = choices["eyes_style"][n % choices["eyes_style"].size()]
			var mouth: String = choices["mouth_style"][n / choices["eyes_style"].size()]
			var look := PlayerLook.clean({"kind": kind_, "eyes_style": eyes, "mouth_style": mouth, "nose": true, "blush": true, "freckles": true, "glasses": "#3a2a2a"})
			ok = ok and PlayerFace.EYES.has(eyes) and PlayerFace.MOUTHS.has(mouth)
			for facing in 5:
				for shut in [false, true]:
					var marks := PlayerFace.marks(look, facing, shut)
					ok = ok and marks.size() <= PlayerFace.MOST and marks.is_empty() == (facing > PlayerSheetPlan.RIGHT)
					for m in marks:
						ok = ok and m[0] < PlayerFace.COLUMNS
			var drawn := PlayerFace.stamps(look)
			for mark in drawn:
				ok = ok and (drawn[mark] == "" or stamps.has(drawn[mark]) and stamps.has(PlayerFace.stamp_shut(drawn[mark], mark)))
				ok = ok and PlayerFace.stamped_on(mark, look) in ["skin", "mask", "beard"]
	for name in stamps:
		if stamps[name] is Array:
			ok = ok and (stamps[name] as Array).size() <= PlayerFace.VARIANTS
			for rows in stamps[name]:
				for row in rows:
					ok = ok and String(row).length() == String(rows[0]).length() and row.length() <= PlayerStudio.STAMP_CELL
	# Pixel's glasses have a rim for every width an eye can be, and it goes right round it
	for name in stamps:
		if String(name).begins_with("eye"):
			for rows in stamps[name]:
				var rim: Variant = kind["rims"].get(str(String(rows[0]).length()))
				ok = ok and rim is Dictionary and String(rim["rows"][0]).length() <= PlayerStudio.STAMP_CELL and rim["rows"].size() <= PlayerStudio.STAMP_CELL
	var plain := PlayerLook.clean({"blush": false})
	ok = ok and PlayerFace.marks(plain, 0, false).size() == 3 and PlayerFace.stamps(plain)["blush_l"] == ""
	return _check("every eye and mouth can be drawn, in every style, and the fullest face fits", ok)


static func _check(label: String, cond: bool) -> int:
	print("  ", "ok   " if cond else "FAIL ", label)
	return 0 if cond else 1
