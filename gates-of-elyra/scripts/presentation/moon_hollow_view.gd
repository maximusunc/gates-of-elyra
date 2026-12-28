class_name MoonHollowView
extends Node2D
## THE MOON-HOLLOW, lit (Dozewood's Shared Dreams, issue #188). The glade itself is an ordinary flat prop (a dip in the
## moss with seven pale stones in its rim, `dz_moon_hollow`), drawn with the ground by WorldArt; on an ordinary night
## this node draws nothing and does nothing. After a shared dream (SharedDreamDirector.set_lit) it eases in over a few
## seconds, on your own screen: a faint shaft of moonlight coming down, a pale pool filling the dip, the seven stones
## glowing in slow turns, and a few motes of light rising out of the moss.
##
## It stands in the y-sorted Scenery at the dip's NORTH rim (`SORT_LIFT` above its centre, `place`), so anyone standing
## in the glade is drawn over its light, and the trees behind it under the shaft of moonlight. Cost: drawn at 12 fps,
## and only while lit and on screen (hidden and idle otherwise).

const FPS := 12.0
const STONES := 7
const RIM := Vector2(23.0, 8.2)     # the stones' ring in the prop's art (tools/pixelart/dozewood.py, _p_moon_hollow)
const MOON := Color(0.84, 0.90, 1.0)
const MOTES := 9
const SORT_LIFT := 30.0   # px from the dip's centre up to where this node stands (its y-sort point)

var _lit_target := 0.0
var _lit := 0.0
var _time := 0.0
var _since_draw := INF
var _check := 0.0
var _stones: Sprite2D = null         # in a pillow wood: its seven pompoms, lit
var _rim := RIM
var _motes: Array = []   # [{ x, phase, speed }]


func _ready() -> void:
	visible = false
	set_process(false)
	if Sewn.on():
		_rim = Vector2(39.0, 25.5)
		_stones = Sewn.sprite("moonstones", Vector2(0, SORT_LIFT), 0.0, "own")
		_stones.show_behind_parent = true
		add_child(_stones)
	var rng := RandomNumberGenerator.new()
	rng.seed = 188
	for k in MOTES:
		_motes.append({ "x": rng.randf_range(-24.0, 24.0), "phase": rng.randf(), "speed": rng.randf_range(0.08, 0.16) })


## Stand it at the glade whose dip is centred on `at`.
func place(at: Vector2) -> void:
	position = at - Vector2(0, SORT_LIFT)


## The centre of the glade's dip.
func glade() -> Vector2:
	return position + Vector2(0, SORT_LIFT)


## Light it (true: eases in) or let it go dark again (false: eases out, then idles).
func set_lit(on: bool) -> void:
	_lit_target = 1.0 if on else 0.0
	if on:
		set_process(true)


func is_lit() -> bool:
	return _lit_target > 0.5


## How far it has lit up, 0..1 (eased).
func level() -> float:
	return _lit


func _process(delta: float) -> void:
	_lit += (_lit_target - _lit) * (1.0 - exp(-0.9 * delta))
	if _lit_target <= 0.0 and _lit < 0.01:
		_lit = 0.0
		visible = false
		set_process(false)
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		var vis := ViewCull.visible_world_rect(self, 160.0)
		visible = not vis.has_area() or vis.has_point(global_position + Vector2(0, SORT_LIFT))
	if not visible:
		return
	_time += delta
	_since_draw += delta
	if _since_draw >= 1.0 / FPS:
		_since_draw = 0.0
		queue_redraw()


func _draw() -> void:
	var a := smoothstep(0.0, 1.0, _lit)
	if a <= 0.01:
		return
	draw_set_transform(Vector2(0, SORT_LIFT))   # everything below is drawn round the dip's centre
	var breathe := 0.92 + 0.08 * sin(_time * 0.7)
	# a faint shaft of moonlight from somewhere above the trees
	# (three nested, so its edges are soft rather than ruled)
	for k in 3:
		var w := 1.0 - 0.3 * float(k)
		var shaft := PackedVector2Array([Vector2(16 - 30 * w, -170), Vector2(16 + 30 * w, -170), Vector2(34 * w, 2), Vector2(-34 * w, 2)])
		var fa := 0.09 * a * breathe
		draw_polygon(shaft, PackedColorArray([Color(MOON, 0.0), Color(MOON, 0.0), Color(MOON, fa), Color(MOON, fa)]))
	# the pool of moonlight filling the dip, and its brighter heart
	SoftGlow.draw(self, Vector2.ZERO, 84.0, Color(MOON, 0.45 * a * breathe), 0.42)
	SoftGlow.draw(self, Vector2(1, 1), 34.0, Color(0.95, 0.97, 1.0, 0.62 * a * breathe), 0.36)
	# the seven stones, glowing in slow turns
	for k in STONES:
		var ang := float(k) / float(STONES) * TAU + 0.45
		var p := Vector2(cos(ang) * _rim.x, sin(ang) * _rim.y)
		var pulse := 0.55 + 0.45 * sin(_time * 0.9 - float(k) * TAU / float(STONES))
		SoftGlow.draw(self, p, 9.0, Color(0.86, 0.92, 1.0, 0.75 * a * pulse), 0.8)
		if _stones == null:
			draw_rect(Rect2(p - Vector2(1, 0.5), Vector2(2, 1)), Color(0.97, 0.98, 1.0, 0.9 * a * pulse))
	if _stones != null:
		_stones.modulate.a = a
	# motes rising out of the moss and fading
	for m in _motes:
		var t := fposmod(_time * float(m["speed"]) + float(m["phase"]), 1.0)
		var p := Vector2(float(m["x"]) + sin(_time * 0.6 + float(m["phase"]) * 9.0) * 3.0, 2.0 - t * 70.0)
		var ma := sin(t * PI) * a
		SoftGlow.draw(self, p, 5.0, Color(0.86, 0.92, 1.0, 0.6 * ma), 1.0)
		draw_rect(Rect2(p - Vector2(0.5, 0.5), Vector2(1, 1)), Color(1, 1, 0.94, 0.85 * ma))
