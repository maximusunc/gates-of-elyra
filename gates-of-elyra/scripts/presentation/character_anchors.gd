class_name CharacterAnchors
extends RefCounted
## The one place to ask where a character's parts are drawn: a player, a companion, an ambient pal or one of the
## game's own people. Everything that attaches to a character (a glow or shadow on the floor, a wading line, a
## held item, an emote over its head, a reflection) asks here instead of keeping its own number, so a change to
## the sprites or sheets moves every attachment with them.
##
## The rule every character drawer keeps: the node's origin is its GROUND point, and a standing character's feet
## are drawn exactly on it (y = 0), whatever its sheet, style, kind or size. A hovering creature's body is drawn in
## the air over it; a seated or perched one is lifted off it. tests/test_character_feet.gd holds every drawer to it.
##
## Anchors, in the character's local space (y down, so up is negative):
##   "ground"   where it stands on the floor: always (0, 0). Glows, shadows, wading, footprints.
##   "feet"     the drawn feet: (0, 0) standing; lifted while perched, seated or in the air.
##   "middle"   the middle of the body.
##   "hand"     where a held thing is gripped (a person; an animal's mouth height).
##   "shoulder" a person's shoulder (a rod's butt rests here).
##   "top"      the top of the head (an emote, a name, a bubble sits just over it).
## A character view answers with `func anchor(name: String) -> Vector2`; any other node gets a person-sized guess.

const DEFAULTS := {
	"ground": Vector2.ZERO, "feet": Vector2.ZERO, "middle": Vector2(0, -11),
	"hand": Vector2(0, -9), "shoulder": Vector2(0, -10), "top": Vector2(0, -23),
}


## Where `name` is drawn on `actor`, in its local space.
static func of(actor: Node, name: String) -> Vector2:
	if name == "ground":
		return Vector2.ZERO
	if actor != null and actor.has_method("anchor"):
		return actor.anchor(name)
	return DEFAULTS.get(name, Vector2.ZERO)


## `name` in global (canvas) coordinates.
static func global(actor: Node2D, name: String) -> Vector2:
	return actor.to_global(of(actor, name)) if actor != null else Vector2.ZERO


## An animal drawn by PalSprite from `sheet` (PalView.sheet_info's "sheet"): its anchors, with its feet `lift` px
## up off the ground (a perch, a hop). The head's top is read off the sheet (head_top); the rest follow from it.
static func of_animal(sheet: Dictionary, name: String, lift := 0.0) -> Vector2:
	var frame: Array = sheet.get("frame", [32, 32])
	var sc := float(sheet.get("scale", 1.0))
	var size := float(sheet.get("size", sc))
	var bottom := PalSprite.cell_bottom(sheet, 0)          # the cell's bottom edge, below the feet
	var top := bottom - float(frame[1]) * sc + float(sheet.get("head_top", 3.0)) * size
	var feet := -float(sheet.get("hover", 0.0)) * size - lift   # standing on the ground, or a floater's underside
	top -= lift
	match name:
		"feet": return Vector2(0, feet)
		"top": return Vector2(0, top)
		"middle": return Vector2(0, lerpf(feet, top, 0.45))
		"hand", "shoulder": return Vector2(0, lerpf(feet, top, 0.6))
	return Vector2.ZERO
