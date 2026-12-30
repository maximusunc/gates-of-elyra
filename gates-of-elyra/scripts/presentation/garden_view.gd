class_name GardenView
extends RefCounted
## DOZEWOOD's NIGHT GARDEN, drawn (issue #184): what grows in each spot of the bed. The bed itself (the soil and its
## moss border) is an ordinary prop (WorldArt, `dz_garden_bed`); this is the plantings on it.
##
## One Sprite2D per spot, standing in the y-sorted Scenery at the spot (so you walk in front of a flower or behind
## it), showing one frame of the garden atlas (`assets/sprites/pillow/blooms@3x.png`: a row per flower kind, a column per
## stage: sprout, leafy, bud, open, wilted; each with the planter's little tag). An open flower also gets a soft
## glow under it. GardenDirector says what each spot shows (`show_spot`); nothing here runs per frame: a sprite is
## only touched when its stage changes, and Godot skips drawing whatever is off screen.

const COLUMNS := 5    # sprout, leafy, bud, open, wilted (NightGarden's stages, less EMPTY)

var _sprites: Array = []      # Sprite2D per spot (hidden while empty)
var _glows: Array = []        # GlowDot per spot
var _scale := 1.0             # world px a texel of the atlas (HiArt)
var _shown: Array = []        # per spot: the frame shown (-1 empty)
var _kinds: Array = []        # the atlas's rows, by kind key
var _glow_colors: Dictionary = {}


## Lay the bed out: one sprite per spot (`spots`, Vector2 each) in `scenery`, cut from `atlas` (`frame` px a frame,
## the plant's foot at `foot` in it). `kinds` names the atlas's rows; `glows` (kind -> Color) is each open flower's light.
func setup(scenery: Node2D, atlas: Texture2D, frame: Vector2i, foot: Vector2, spots: Array, kinds: Array, glows: Dictionary) -> void:
	free_all()
	_scale = Sewn.scale_of(atlas)
	_kinds = kinds
	_glow_colors = glows
	var rows := maxi(1, kinds.size())
	for i in spots.size():
		var sp := Sprite2D.new()
		sp.name = "GardenPlant%d" % i
		sp.texture = atlas
		sp.hframes = COLUMNS
		sp.vframes = rows
		sp.centered = false
		sp.offset = -foot / _scale
		sp.scale = Vector2(_scale, _scale)
		if _scale < 1.0:
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sp.position = spots[i]
		sp.visible = false
		Sewn.light(sp)
		var glow := GlowDot.new()
		glow.position = Vector2(0, -float(frame.y) * 0.62)
		glow.visible = false
		glow.show_behind_parent = true
		glow.drawn = _scale == 1.0   # (smooth art has its own light drawn in)
		sp.add_child(glow)
		scenery.add_child(sp)
		_sprites.append(sp)
		_glows.append(glow)
		_shown.append(-1)


## Show spot `i` as a planting of `kind` at `stage` (NightGarden's: EMPTY hides it). `pop`: it was just planted, so it
## springs up.
func show_spot(i: int, kind: String, stage: int, pop := false) -> void:
	if i < 0 or i >= _sprites.size():
		return
	var sp: Sprite2D = _sprites[i]
	if stage == NightGarden.EMPTY:
		_shown[i] = -1
		sp.visible = false
		return
	var row := maxi(0, _kinds.find(kind))
	var f := row * COLUMNS + clampi(stage - 1, 0, COLUMNS - 1)
	var glow: GlowDot = _glows[i]
	glow.visible = stage == NightGarden.OPEN
	if glow.visible:
		glow.set_color(_glow_colors.get(kind, Color(0.9, 0.9, 1.0)))
	if _shown[i] == f and sp.visible:
		return
	_shown[i] = f
	sp.frame = f
	sp.visible = true
	if pop:
		sp.scale = Vector2(0.4, 0.4) * _scale
		var tw := sp.create_tween()
		tw.tween_property(sp, "scale", Vector2(_scale, _scale), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The frame spot `i` shows (-1: nothing grows there). Tests.
func frame_of(i: int) -> int:
	return _shown[i] if i >= 0 and i < _shown.size() else -1


## Whether spot `i`'s flower glows (it's open). Tests.
func glowing(i: int) -> bool:
	return i >= 0 and i < _glows.size() and (_glows[i] as GlowDot).visible


func sprite(i: int) -> Sprite2D:
	return _sprites[i] if i >= 0 and i < _sprites.size() else null


func free_all() -> void:
	for sp in _sprites:
		if is_instance_valid(sp):
			(sp as Node).queue_free()
	_sprites = []
	_glows = []
	_shown = []


## A soft light under an open night-flower: drawn once (and again only if its colour changes).
class GlowDot extends Node2D:
	var _color := Color(0.9, 0.9, 1.0)
	var drawn := true

	func set_color(c: Color) -> void:
		if c != _color:
			_color = c
			queue_redraw()

	func _draw() -> void:
		if not drawn:
			return
		SoftGlow.draw(self, Vector2.ZERO, 13.0, Color(_color.r, _color.g, _color.b, 0.45), 0.8)
		SoftGlow.draw(self, Vector2.ZERO, 5.0, Color(_color.r, _color.g, _color.b, 0.40), 1.0)
