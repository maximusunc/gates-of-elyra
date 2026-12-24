class_name TestPlayerFaces
## Tests for the drawings the players' faces are baked from (tests/player_faces): that every one is there in every smooth
## style and can be turned into triangles. How they look is checked by eye, on a baked picture.


static func run_all() -> int:
	var fails := 0
	print("TestPlayerFaces")
	fails += _test_paths()
	fails += _test_colours()
	fails += _test_every_face_draws()
	fails += _test_nothing_leaves_its_tile()
	return fails


static func _check(label: String, cond: bool) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1


static func _test_paths() -> int:
	var built := FacePath.new().m(1, 2).l(-3.5, 4).q(0, 0, 5, 6).c(1, 1, 2, 2, 3, 3).z()
	return _check("a path written out is the path built", FacePath.parse("M1,2 L-3.5,4 Q0,0 5,6 C1,1 2,2 3,3 Z").cmds == built.cmds)


static func _test_colours() -> int:
	var soft := FaceCanvas.new(PlayerStyles.style("soft"))
	var story := FaceCanvas.new(PlayerStyles.style("storybook"))
	return _check("Soft keeps a colour, Storybook mutes it, white stays white",
			soft.tone("#c9603d") == "#c9603d" and story.tone("#c9603d") != "#c9603d" and story.tone("#fff") == "#fff")


## The columns with nothing to draw from the side: what's seen there is drawn once, in the first of a pair (and a nose's
## profile is modelled).
static func _bare(col: int) -> bool:
	return col < PlayerFace.MOUTH and col % 2 == 1 or col in [PlayerFace.FRECKLES + 1, PlayerFace.NOSE, PlayerFace.GLASSES + 2]


static func _test_every_face_draws() -> int:
	var fails := 0
	for style: String in PlayerFace.STYLES:
		var ok := true
		for col in PlayerFace.COLUMNS:
			for side in [false, true]:
				var one := FaceCanvas.new(PlayerStyles.style(style))
				FaceDrawings.draw(one, side, col)
				var p := FacePainter.new()
				p.paint(one, Transform2D.IDENTITY)
				var bare: bool = _bare(col) if side else col in [PlayerFace.MOUTH + 6, PlayerFace.MOUTH + 7]      # (a dino's mouth is its side view's)
				if p.failed > 0 or p.indices.is_empty() != bare:
					ok = false
					print("        %s, column %d, %s" % [style, col, "from the side" if side else "from the front"])
		fails += _check("%s draws every eye, mouth and the rest" % style, ok)
	return fails


## (Each half of a pair of glasses' bridge ends in a round cap just over the edge, to meet the other.)
static func _test_nothing_leaves_its_tile() -> int:
	var ok := true
	for style: String in PlayerFace.STYLES:
		for col in PlayerFace.COLUMNS:
			for side in [false, true]:
				var one := FaceCanvas.new(PlayerStyles.style(style))
				var middle := FaceDrawings.draw(one, side, col)
				var p := FacePainter.new()
				p.paint(one, Transform2D(0.0, -middle))
				var room := PlayerFace.TILE / 2.0 + (4.5 if col in [PlayerFace.GLASSES, PlayerFace.GLASSES + 1] else 0.0)
				var most := Vector2.ZERO
				for at in p.points:
					most = most.max(at.abs())
				if most.x > room or most.y > room:
					ok = false
					print("        %s, column %d reaches %s" % [style, col, most])
	return _check("every drawing stays in its tile", ok)
