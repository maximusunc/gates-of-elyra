class_name PlayerFace
extends RefCounted
## What's drawn on the face of a player's 3D model, for a look (docs/player-3d-look-plan.md, step 4): the eyes, the mouth, the
## nose, the blush, the freckles and the glasses. None of them is modelled. The four smooth styles set small DRAWINGS on the head
## (tests/player_faces/face_drawings.gd, baked into assets/rig3d/player_faces.png by tests/bake_player_faces.gd). Pixel sets a few pixels where the model
## has a mark: STAMPS, laid out in data/rig3d/player.json ("stamps") as rows of letters, one a pixel.
##
## This only says which and where; PlayerStudio does it. tools/rig3d/styles.py and bake_pals.py do the same for the scripts.

const STYLES := ["soft", "button", "storybook", "inked"]      # the drawings' rows, two each: seen from the front, from the side
const TILE := 64                                              # a drawing's tile, in head units (the head's radius is 100)
const EYES := ["round", "dot", "calm", "happy", "big", "shut", "screen", "screen_shut"]      # the drawings' columns: two an eye (their left, their right),
const MOUTHS := ["smile", "open", "cat", "flat", "fang", "screen", "dino", "dino_fang"]      # ...one a mouth (a dino's own are its side view's),
const MOUTH := 16
const BLUSH := 24                                             # ...and the rest; from FRECKLES on, one colour, worked out from the skin
const FRECKLES := 25                                          # their left cheek, their right
const NOSE := 27
const NOSTRILS := 28                                          # a dino's: both, or the near one
const GLASSES := 29                                           # each round an eye, with half the bridge (from the side: the one, and its arm); and an arm
const COLUMNS := 32
const MOST := 11                                              # drawings on one face
enum {SIDE, BALL, FLAT, FLAT_SIDE}                             # how one lies: on the side of the head, on the ball of it, on a robot's front, on its side
const MOUTH_AT := {"critter": [62.0, 25.0, 106.0, 42.0], "dino": [55.0, 33.0, 98.0, 49.0]}      # on a muzzle: how low, how far out in front of the ball, and from the side
const VARIANTS := 3                                           # a stamp's widths, widest first: turned away it gets narrower


## How high the middle of an eye's drawing is: the big ones stand taller, and would leave their tile.
static func eye_middle(eyes: String) -> float:
	return 4.0 if eyes == "big" else (8.0 if eyes == "screen" else (10.0 if eyes == "screen_shut" else 12.0))


## The drawings on a face: [column, row, where on the head (right and down from its middle, in hundredths of its radius), how
## it lies there (SIDE...), and how far out in front of that]. They show on the skin; the mouth and nose on a beard or a
## muzzle too, and glasses on all of the head. facing: PlayerSheetPlan's; from behind there are none.
static func marks(look: Dictionary, facing: int, shut: bool, has_nose := false) -> Array:
	var out := []
	var kind: String = look["kind"]
	var robot := kind == "robot"
	var eyes := String(look["eyes_style"])
	if robot:
		eyes = "screen_shut" if shut else "screen"
	elif shut:
		eyes = "shut"
	var eye := maxi(EYES.find(eyes), 0) * 2
	var said := "screen" if robot else String(look["mouth_style"])
	if facing == PlayerSheetPlan.RIGHT:
		var on := FLAT_SIDE if robot else SIDE
		if kind == "dino":
			said = "dino_fang" if said == "fang" else "dino"
		var mouth := MOUTH + maxi(MOUTHS.find(said), 0)
		if look["blush"] and not robot:
			out.append([BLUSH, 1, 52.0, 40.0, on, 0.0])
		if look["freckles"] and not robot:
			out.append([FRECKLES, 1, 50.0, 36.0, on, 0.0])
		var high := 2.0 if robot else eye_middle(eyes) + (-14.0 if kind == "dino" else 6.0)
		out.append([eye, 1, 58.0 if robot else 60.0, high, on, 0.0])
		if kind == "dino":
			out.append([NOSTRILS, 1, 122.0, 8.0, on, 0.0])
		var at: Array = MOUTH_AT.get(kind, [0.0, 0.0, 58.0 if robot else 78.0, 42.0 if robot else 50.0])
		out.append([mouth, 1, at[2], at[3], on, 0.0])
		if look["glasses"] != "":
			var down := -16.0 if kind == "dino" else 0.0
			out.append_array([[GLASSES, 1, 58.0, 12.0 + down, on, 0.0], [GLASSES + 1, 1, 14.0, 6.0 + down, on, 0.0]])
	elif facing < PlayerSheetPlan.RIGHT:
		var on := FLAT if robot else BALL
		if look["blush"] and not robot:
			out.append_array([[BLUSH, 0, 62.0, 40.0, on, 0.0], [BLUSH, 0, -62.0, 40.0, on, 0.0]])
		if look["freckles"] and not robot:
			out.append_array([[FRECKLES, 0, 62.0, 36.0, on, 0.0], [FRECKLES + 1, 0, -62.0, 36.0, on, 0.0]])
		out.append_array([[eye, 0, 38.0, eye_middle(eyes), on, 0.0], [eye + 1, 0, -38.0, eye_middle(eyes), on, 0.0]])
		if kind == "dino":
			out.append([NOSTRILS, 0, 0.0, 30.0, on, 24.0])
		elif (look["nose"] or has_nose) and kind in ["person", "alien"]:
			out.append([NOSE, 0, 3.0, 30.0, on, 0.0])
		var at: Array = MOUTH_AT.get(kind, [46.0, 0.0])
		out.append([MOUTH + maxi(MOUTHS.find(said), 0), 0, 0.0, at[0], on, at[1]])
		if look["glasses"] != "":
			out.append_array([[GLASSES, 0, 33.0, 12.0, on, 0.0], [GLASSES + 1, 0, -33.0, 12.0, on, 0.0]])
			if facing != 0 and not robot:
				out.append([GLASSES + 2, 0, -82.0, 8.0, on, 0.0])
	return out


## What may be drawn on a part of the model, added up: 1 everything a face has, 2 the mouth and the nose, 4 the glasses.
static func takes(part: String, look: Dictionary) -> int:
	var glasses := 4 if look["glasses"] != "" else 0
	match part:
		"skin":
			return glasses if look["kind"] == "robot" else 1
		"mask":
			return 2 + glasses if look["kind"] == "critter" else 1
		"beard":
			return 2 + glasses
		"hair", "ear", "ear_in":
			return glasses
	return 0


## Which stamp each of the model's marks gets: {mark: the stamp's name in "stamps", or "" for none}
static func stamps(look: Dictionary) -> Dictionary:
	if look["kind"] == "robot":
		return {"blush_l": "screen", "blush_r": "screen", "nose": "screen_mouth", "mouth": "screen_mouth", "eye_l": "screen", "eye_r": "screen"}
	var cheek := ("both" if look["freckles"] else "blush") if look["blush"] else ("freckles" if look["freckles"] else "")
	return {"blush_l": cheek, "blush_r": cheek, "nose": "nose" if look["nose"] and look["kind"] in ["person", "alien"] else "", "mouth": "cat_muzzle" if look["kind"] == "critter" and look["mouth_style"] == "cat" else look["mouth_style"],
		"eye_l": look["eyes_style"], "eye_r": look["eyes_style"]}


## A robot's cheeks and nose are the eyes and the mouth its screen shows from the side: only drawn from there. Lying across the
## screen (`across`) both faces of its head show, so there it's one shut eye.
static func stamped(mark: String, look: Dictionary, facing: int, across: bool) -> bool:
	if look["kind"] == "robot" and across:
		return mark.begins_with("blush")
	return look["kind"] != "robot" or facing == PlayerSheetPlan.RIGHT or not (mark.begins_with("blush") or mark == "nose")


## A stamp's drawing with the eyes shut.
static func stamp_shut(stamp: String, mark: String) -> String:
	return "screen_shut" if stamp == "screen" else ("shut" if mark.begins_with("eye") else stamp)


## The part of the model a mark's stamp is drawn on.
static func stamped_on(mark: String, look: Dictionary) -> String:
	if mark == "mouth" and look["kind"] == "critter":
		return "mask"
	if look["beard"] != "" and (mark == "mouth" or mark == "nose" and look["kind"] == "robot"):
		return "beard"
	return "mask" if look["kind"] == "robot" else "skin"
