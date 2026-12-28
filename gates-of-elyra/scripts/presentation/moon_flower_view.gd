class_name MoonFlowerView
extends RefCounted
## DEEP NIGHT's MOON-FLOWERS, drawn (Dozewood, issue #189): one Sprite2D per kind standing in the y-sorted Scenery at
## its spot (so you walk in front of a flower or behind it), a frame of `dz_moon_flowers.png` each, with a soft light
## of its own colour under it. Only the kinds open today are ever shown, and only at deep night on your own screen:
## DeepNightDirector says which are open (`set_open`) and how strongly the night shows them (`set_alpha`).
##
## Nothing here runs per frame: a sprite is touched only when the night eases in or out (a few seconds), or the day
## turns. The night wash (CanvasModulate) darkens everything, so a shown flower is drawn brighter than white
## (`GLOW_BOOST`) to stay luminous against it.

const GLOW_BOOST := Color(1.9, 1.85, 1.7)
const FELT_BOOST := Color(1.55, 1.55, 1.45)

var _sprites: Array = []     # Sprite2D per kind
var _open: Dictionary = {}   # kind index -> true, today
var _alpha := 0.0


## One sprite per kind (`spots`: Vector2 per kind) in `scenery`, cut from `atlas` (`frame` px each, the plant's foot at
## `foot` in it). `glows` is each kind's light colour (Color per kind).
func setup(scenery: Node2D, atlas: Texture2D, frame: Vector2i, foot: Vector2, spots: Array, glows: Array) -> void:
	free_all()
	for i in spots.size():
		var sp := Sprite2D.new()
		sp.name = "MoonFlower%d" % i
		sp.texture = atlas
		sp.hframes = maxi(1, spots.size())
		sp.frame = i
		sp.centered = false
		var k := Sewn.scale_of(atlas)
		sp.offset = -foot / k
		sp.scale = Vector2(k, k)
		Sewn.light(sp)
		sp.position = spots[i]
		sp.visible = false
		sp.self_modulate = GLOW_BOOST if k == 1.0 else FELT_BOOST
		var glow := Glow.new()
		glow.color = glows[i] if i < glows.size() else Color(0.9, 0.92, 1.0)
		glow.position = Vector2(0, -float(frame.y) * 0.45) / k
		glow.scale = Vector2.ONE / k
		glow.show_behind_parent = true
		sp.add_child(glow)
		scenery.add_child(sp)
		_sprites.append(sp)


## Which kinds are open today (indices).
func set_open(indices: Array) -> void:
	_open = {}
	for i in indices:
		_open[int(i)] = true
	_apply()


## How strongly the night shows them (0 hidden .. 1 fully open).
func set_alpha(a: float) -> void:
	a = clampf(a, 0.0, 1.0)
	if is_equal_approx(a, _alpha):
		return
	_alpha = a
	_apply()


func _apply() -> void:
	for i in _sprites.size():
		var sp: Sprite2D = _sprites[i]
		var on := _alpha > 0.01 and _open.has(i)
		sp.visible = on
		if on:
			sp.modulate = Color(1, 1, 1, _alpha)
			# opening: it rises a little out of the moss as the night comes down
			sp.scale = Vector2(sp.scale.x, sp.scale.x * lerpf(0.55, 1.0, _alpha))


## Whether kind `i`'s flower is showing (tests).
func showing(i: int) -> bool:
	return i >= 0 and i < _sprites.size() and (_sprites[i] as Sprite2D).visible


func sprite(i: int) -> Sprite2D:
	return _sprites[i] if i >= 0 and i < _sprites.size() else null


func free_all() -> void:
	for sp in _sprites:
		if is_instance_valid(sp):
			(sp as Node).queue_free()
	_sprites = []


## A soft light under a moon-flower: drawn once.
class Glow extends Node2D:
	var color := Color(0.9, 0.92, 1.0)

	func _draw() -> void:
		SoftGlow.draw(self, Vector2(0, 10), 40.0, Color(color.r, color.g, color.b, 0.55), 0.55)
		SoftGlow.draw(self, Vector2(0, -3), 20.0, Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, 0.9), 0.9)
