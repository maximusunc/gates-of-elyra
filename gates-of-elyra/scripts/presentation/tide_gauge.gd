class_name TideGauge
extends Node2D
## EBBMERE's tide pole: a white post with blue bands standing by the landing that always shows where the tide is, so the
## state of the water is readable at a glance (the lesson of every playtest: every state visible). The origin
## is the post's foot, so it stands in the y-sorted Scenery and you walk behind it. A little cork float rides up
## and down it with the water, pointing the way the tide is moving; a gold notch marks the level that counts as
## LOWEST tide (the sand-dollar's level), and the notch glows while the tide is under it. Purely presentation:
## the TideDirector hands it the level and the clock's state.

const ART := "res://assets/sprites/wash/"
const POST := Vector2(26, 66)     # (tide_pole@3x.png, its foot at FOOT)
const FOOT := Vector2(13, 62)
const BIT := Vector2(26, 14)      # (pole_bits@3x.png: the float, an arrow pointing up, the gold ring)

var _lo := 0.30
var _hi := 0.78
var _yield := 0.345
var _level := 0.5
var _rising := false
var _low := false
var _time := 0.0
var _post: Texture2D
var _bits: Texture2D
var _halo: Texture2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_post = load(ART + "tide_pole@3x.png")
	_bits = load(ART + "pole_bits@3x.png")
	_halo = load(ART + "halo.png")


func configure(tide: Dictionary) -> void:
	_lo = float(tide.get("level_low", 0.30))
	_hi = float(tide.get("level_high", 0.78))
	_yield = float(tide.get("yield_level", 0.345))


func set_state(level: float, rising: bool, low: bool) -> void:
	_level = level
	_rising = rising
	_low = low
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _low:
		queue_redraw()


func _y_of(level: float) -> float:
	return -4.0 - clampf((level - _lo) / maxf(0.001, _hi - _lo), 0.0, 1.0) * 46.0


func _draw() -> void:
	draw_texture_rect(_post, Rect2(-FOOT, POST), false)
	# the lowest tide's ring, gold, glowing while the water is under it
	var gy := _y_of(_yield)
	if _low:
		var g := 0.45 + 0.25 * sin(_time * 4.0)
		draw_texture_rect(_halo, Rect2(Vector2(-15, gy - 15), Vector2(30, 30)), false, Color(1.0, 0.82, 0.30, g))
	_bit(2, Vector2(0, gy))
	# the float, with an arrow for which way the water is going
	var fy := _y_of(_level)
	_bit(0, Vector2(0, fy))
	_bit(1, Vector2(16, fy), not _rising)


func _bit(i: int, at: Vector2, down := false) -> void:
	draw_texture_rect_region(_bits, Rect2(at - BIT * 0.5, Vector2(BIT.x, -BIT.y if down else BIT.y)), Rect2(Vector2(i * BIT.x, 0) * 3.0, BIT * 3.0))
