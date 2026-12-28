class_name SleepwalkerView
extends Node2D
## THE SLEEPWALKER (Dozewood's Odd Nights, issue #190), drawn: a vast, gentle, sleeping creature crossing the wood. It
## stands in the y-sorted Scenery at its feet, so trees in front of it hide it and it covers the ones behind (it walks
## through them, gently: nothing collides). Pure presentation: the OddNightDirector moves it (`show_state`, from the pure
## SleepwalkerPath) and it only draws: a slow four-frame walk facing the way it goes, its resting frame with a slow breath
## when it stops, a big soft shadow, and a few "z"s drifting up from its nightcap.
##
## Cost: its position moves every frame (one transform), but it redraws only when its frame changes or, at rest, a few
## times a second for the breath and the z's, and only while it's on screen.

const REDRAW := 1.0 / 10.0   # s between redraws at rest / for the z's

var _sheet: Texture2D = null
var _body: Sprite2D = null       # in a pillow wood it's a picture lit like everything else, so it has a node of its own
var _frame := Vector2(184, 124)
var _foot := Vector2(92, 120)
var _walk_frames := 4
var _rest_frame := 4
var _fps := 1.5
var _f := 0
var _facing := 1.0
var _resting := false
var _time := 0.0
var _acc := 0.0
var _rest_ease := 0.0


func setup(cfg: Dictionary) -> void:
	var path := String(cfg.get("sheet", ""))
	_sheet = Sewn.picture(path)
	_frame = WorldData.to_vec2(cfg.get("frame", [184, 124]))
	_foot = WorldData.to_vec2(cfg.get("foot", [92, 120]))
	_walk_frames = maxi(1, int(cfg.get("walk_frames", 4)))
	_rest_frame = int(cfg.get("rest_frame", 4))
	_fps = float(cfg.get("fps", 1.5))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _sheet is CanvasTexture:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_body = Sprite2D.new()
		_body.texture = _sheet
		_body.centered = false
		_body.offset = -_foot / Sewn.scale_of(_sheet)
		Sewn.light(_body)
		add_child(_body)


## Where it is and what it's doing (one SleepwalkerPath state), and the shared clock `t` (s) its gait is timed by.
func show_state(st: Dictionary, t: float) -> void:
	position = st["pos"]
	var dir: Vector2 = st["dir"]
	if absf(dir.x) > 0.2:
		_facing = signf(dir.x)
	var was := _f
	_resting = bool(st["resting"])
	_f = _rest_frame if _resting else int(floor(t * _fps)) % _walk_frames
	_time = t
	if _f != was:
		queue_redraw()


func is_resting() -> bool:
	return _resting


## Its sheet, and the part of it that shows it as it is now (texels).
func sheet() -> Texture2D:
	return _sheet


func region() -> Rect2:
	if _body != null:
		Sewn.cut(_body, _f, _frame)
		return _body.region_rect
	return Rect2(Vector2(float(_f) * _frame.x, 0.0), _frame)


func frame() -> int:
	return _f


func facing() -> float:
	return _facing


func _process(delta: float) -> void:
	_rest_ease = move_toward(_rest_ease, 1.0 if _resting else 0.0, delta * 0.5)
	_acc += delta
	if _acc < REDRAW:
		return
	_acc = 0.0
	var vis := ViewCull.visible_world_rect(self, _frame.x)
	if not vis.has_area() or vis.has_point(global_position):
		queue_redraw()


func _draw() -> void:
	# a big soft shadow under it
	SoftGlow.draw(self, Vector2(0, -2), _frame.x * 0.44, Color(0.06, 0.04, 0.14, 0.30), 0.22)
	if _sheet == null:
		draw_circle(Vector2(0, -50), 50.0, Color(0.46, 0.44, 0.60))
		return
	var breath := 1.0 + 0.012 * sin(_time * 1.3) * _rest_ease
	if _body != null:
		Sewn.cut(_body, _f, _frame)
		_body.scale = Vector2(_facing, breath) * Sewn.scale_of(_sheet)
	else:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, breath))
		draw_texture_rect_region(_sheet, Rect2(-_foot, _frame), region())
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _body != null:   # (its z's belong over it: a child is drawn after us)
		_body.show_behind_parent = true
	# z's drifting up from its nightcap (more of them while it rests)
	var head := Vector2((_frame.x - _foot.x - 16.0) * _facing, -_frame.y * (0.48 if _resting else 0.62))
	var n := 3 if _resting else 2
	for k in n:
		var u := fposmod(_time * 0.16 + float(k) / float(n), 1.0)
		var a := sin(u * PI) * (0.8 if _resting else 0.55)
		_z(head + Vector2((4.0 + u * 34.0) * _facing + sin(_time * 0.7 + k) * 3.0, -u * 38.0), 2.6 + 3.4 * u, a)


func _z(p: Vector2, s: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var col := Color(0.92, 0.94, 1.0, alpha)
	var shade := Color(0.30, 0.34, 0.60, alpha * 0.8)
	var o := Vector2(1, 1)
	draw_polyline(PackedVector2Array([p + Vector2(-s, -s) + o, p + Vector2(s, -s) + o, p + Vector2(-s, s) + o, p + Vector2(s, s) + o]), shade, 2.4, true)
	draw_polyline(PackedVector2Array([p + Vector2(-s, -s), p + Vector2(s, -s), p + Vector2(-s, s), p + Vector2(s, s)]), col, 1.8, true)
