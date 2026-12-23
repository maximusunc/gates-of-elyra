class_name PlayerFace
extends RefCounted
## What's drawn on the face of a player's 3D model, for a look (docs/player-3d-look-plan.md, step 4): the eyes, the mouth, the
## nose, the blush, the freckles and the glasses. None of them is modelled. The four smooth styles set small DRAWINGS on the head, the 2D
## rig's own (assets/rig3d/player_faces.png, baked by tests/bake_player_faces.gd). Pixel sets a few pixels where the model
## has a mark: STAMPS, laid out in data/rig3d/player.json ("stamps") as rows of letters, one a pixel.
##
## This only says which and where; PlayerStudio does it. tools/rig3d/styles.py and bake_pals.py do the same for the scripts.

const STYLES := ["soft", "button", "storybook", "inked"]      # the drawings' rows, two each: seen from the front, from the side
const TILE := 64                                              # a drawing's tile, in head units (the head's radius is 100)
const EYES := ["round", "dot", "calm", "happy", "big", "shut"]      # the drawings' columns: two an eye (their left, their right),
const MOUTHS := ["smile", "open", "cat", "flat", "fang"]      # ...one a mouth,
const MOUTH := 12
const BLUSH := 17                                             # ...and the rest; from FRECKLES on, one colour, worked out from the skin
const FRECKLES := 18                                          # their left cheek, their right
const NOSE := 20
const GLASSES := 21                                           # each round an eye, with half the bridge (from the side: the one, and its arm); and an arm
const COLUMNS := 24
const MOST := 11                                              # drawings on one face
const VARIANTS := 3                                           # a stamp's widths, widest first: turned away it gets narrower


## How high the middle of an eye's drawing is: the big ones stand taller, and would leave their tile.
static func eye_middle(eyes: String) -> float:
	return 4.0 if eyes == "big" else 12.0


## The drawings on a face: [column, row, where on the head (right and down from its middle, in hundredths of its radius), and
## whether that's on the ball of it or on its side]. They show on the skin; the mouth and nose on a beard too, and glasses on all of the head. facing: PlayerSheetPlan's; from behind there are none.
static func marks(look: Dictionary, facing: int, shut: bool, has_nose := false) -> Array:
	var out := []
	var eyes := "shut" if shut else String(look["eyes_style"])
	var eye := maxi(EYES.find(eyes), 0) * 2
	var mouth := MOUTH + maxi(MOUTHS.find(look["mouth_style"]), 0)
	if facing == PlayerSheetPlan.RIGHT:
		if look["blush"]:
			out.append([BLUSH, 1, 52.0, 40.0, false])
		if look["freckles"]:
			out.append([FRECKLES, 1, 50.0, 36.0, false])
		out.append([eye, 1, 60.0, 6.0 + eye_middle(eyes), false])
		out.append([mouth, 1, 78.0, 50.0, false])
		if look["glasses"] != "":
			out.append_array([[GLASSES, 1, 58.0, 12.0, false], [GLASSES + 1, 1, 14.0, 6.0, false]])
	elif facing < PlayerSheetPlan.RIGHT:
		if look["blush"]:
			out.append_array([[BLUSH, 0, 62.0, 40.0, true], [BLUSH, 0, -62.0, 40.0, true]])
		if look["freckles"]:
			out.append_array([[FRECKLES, 0, 62.0, 36.0, true], [FRECKLES + 1, 0, -62.0, 36.0, true]])
		out.append_array([[eye, 0, 38.0, eye_middle(eyes), true], [eye + 1, 0, -38.0, eye_middle(eyes), true]])
		if look["nose"] or has_nose:
			out.append([NOSE, 0, 3.0, 30.0, true])
		out.append([mouth, 0, 0.0, 46.0, true])
		if look["glasses"] != "":
			out.append_array([[GLASSES, 0, 33.0, 12.0, true], [GLASSES + 1, 0, -33.0, 12.0, true]])
			if facing != 0:
				out.append([GLASSES + 2, 0, -82.0, 8.0, true])
	return out


## What may be drawn on a part of the model, added up: 1 everything a face has, 2 the mouth and the nose, 4 the glasses.
static func takes(part: String, look: Dictionary) -> int:
	var glasses := 4 if look["glasses"] != "" else 0
	match part:
		"skin":
			return 1
		"beard":
			return 2 + glasses
		"hair", "ear", "ear_in":
			return glasses
	return 0


## Which stamp each of the model's marks gets: {mark: the stamp's name in "stamps", or "" for none}
static func stamps(look: Dictionary) -> Dictionary:
	var cheek := ("both" if look["freckles"] else "blush") if look["blush"] else ("freckles" if look["freckles"] else "")
	return {"blush_l": cheek, "blush_r": cheek, "nose": "nose" if look["nose"] else "", "mouth": look["mouth_style"],
		"eye_l": look["eyes_style"], "eye_r": look["eyes_style"]}
