class_name ChimesView
extends Node2D
## DOZEWOOD's hanging chimes (issue #185), drawn and sounded: two posts and a crossbar beside the Hollow Fire,
## a row of metal tubes hanging from it on threads. Ringing a tube (`ring`) swings it, flashes a soft gleam on
## it, and plays its note (an AudioStreamPlayer2D per tube: Godot's positional sound node, which gets quieter
## with distance from the camera, so a chime across the clearing sounds across the clearing). Every note is from
## one pentatonic scale, so any notes rung together, by anyone, sound right.
##
## Pure presentation: HangoutDirector says what to ring (yours, or a friend's relayed by the server) and how loud
## (`set_level_db`, following the Sound slider). It stands in Scenery, y-sorted at the posts' feet.
##
## Cost: a handful of rects and lines, redrawn only while a tube is still swinging (or the idle sway is on screen,
## at a low rate); hidden and idle off screen.

const POST_H := 34.0
const TUBE_W := 3.0
const SWAY_FPS := 8.0
# THE WORLD KIT (docs/world-kit.md, "Chimes"): `set_look` takes the spec's `hangout.chimes.look`, { wood, wood_lit, metal,
# metal_dark, gleam, thread } as [r, g, b] (thread may have an alpha); unset, Dozewood's exactly.
var WOOD := Color(0.34, 0.26, 0.26)
var WOOD_LIT := Color(0.54, 0.43, 0.38)
var METAL := Color(0.78, 0.80, 0.88)
var METAL_DARK := Color(0.46, 0.48, 0.58)
var GLEAM := Color(1.0, 0.94, 0.74)
var THREAD := Color(0.85, 0.82, 0.78, 0.8)


func set_look(look: Dictionary) -> void:
	if look.has("wood"): WOOD = WorldData.to_color(look["wood"])
	if look.has("wood_lit"): WOOD_LIT = WorldData.to_color(look["wood_lit"])
	if look.has("metal"): METAL = WorldData.to_color(look["metal"])
	if look.has("metal_dark"): METAL_DARK = WorldData.to_color(look["metal_dark"])
	if look.has("gleam"): GLEAM = WorldData.to_color(look["gleam"])
	if look.has("thread"):
		var t := WorldData.to_color(look["thread"])
		THREAD = Color(t.r, t.g, t.b, t.a if (look["thread"] as Array).size() > 3 else 0.8)
	queue_redraw()

var count := 6
var spacing := 7.0
var _swing: Array = []        # per tube: amplitude (radians), decays
var _phase: Array = []
var _gleam: Array = []        # per tube: 0..1, fades
var _tubes: Array = []        # in a pillow wood: the frame and each tube are pictures of their own (Sprite2D)
var _players: Array = []      # AudioStreamPlayer2D per tube
var _level_db := -14.0
var _time := 0.0
var _since_draw := 0.0
var _check := 0.0


## Lay out `n` tubes `gap` px apart, each with its note (paths to audio streams; a missing one stays silent).
func setup(n: int, gap: float, sounds: Array) -> void:
	count = maxi(1, n)
	spacing = gap
	_swing.resize(count)
	_phase.resize(count)
	_gleam.resize(count)
	for i in count:
		_swing[i] = 0.0
		_phase[i] = float(i) * 0.9
		_gleam[i] = 0.0
	for p in _players:
		(p as Node).queue_free()
	_players = []
	for i in count:
		var player := AudioStreamPlayer2D.new()
		player.name = "Note%d" % i
		player.max_distance = 700.0
		player.position = Vector2(tube_x(i), -POST_H + 10.0)
		var path := String(sounds[i]) if i < sounds.size() else ""
		if path != "" and ResourceLoader.exists(path):
			player.stream = load(path)
		add_child(player)
		_players.append(player)
	if Sewn.on():
		_sew()
	queue_redraw()


func _sew() -> void:
	for t in _tubes:
		(t as Node).queue_free()
	_tubes = []
	add_child(Sewn.sprite("chimeframe", Vector2.ZERO))
	for i in count:
		var t := Sprite2D.new()
		t.texture = Sewn.named("tubes")
		t.centered = false
		t.scale = Vector2.ONE / Sewn.TX
		t.position = Vector2(tube_x(i), -POST_H)
		t.offset = -Vector2(4, 1) * Sewn.TX
		Sewn.cut(t, i % 6, Vector2(8, 36))
		Sewn.light(t)
		add_child(t)
		_tubes.append(t)


## How far tube `i` leans just now.
func _angle(i: int) -> float:
	return sin(_time * 0.7 + float(_phase[i])) * 0.04 + float(_swing[i]) * sin(_time * 7.0 + float(_phase[i]))


## Where tube `i` hangs (x, in this node's space).
func tube_x(i: int) -> float:
	return (float(i) - float(count - 1) * 0.5) * spacing


## How loud a chime plays (dB; HangoutDirector follows the Sound slider). At or under -60 it is silent.
func set_level_db(db: float) -> void:
	_level_db = db


## Ring tube `i`: it swings and gleams, and its note plays.
func ring(i: int) -> void:
	if i < 0 or i >= count:
		return
	_swing[i] = 0.55
	_gleam[i] = 1.0
	# a struck tube nudges its neighbours a little
	for j in [i - 1, i + 1]:
		if j >= 0 and j < count:
			_swing[j] = maxf(float(_swing[j]), 0.15)
	var player: AudioStreamPlayer2D = _players[i] if i < _players.size() else null
	if player != null and player.stream != null and _level_db > -60.0:
		player.volume_db = _level_db
		player.play()
	queue_redraw()


func swinging() -> bool:
	for a in _swing:
		if float(a) > 0.01:
			return true
	return false


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		var vis := ViewCull.visible_world_rect(self, 160.0)
		var on := not vis.has_area() or vis.has_point(global_position)
		if on != visible:
			visible = on
	_time += delta
	var busy := false
	for i in count:
		if float(_swing[i]) > 0.0:
			_swing[i] = maxf(0.0, float(_swing[i]) * exp(-0.9 * delta) - 0.002 * delta)
			busy = true
		if float(_gleam[i]) > 0.0:
			_gleam[i] = maxf(0.0, float(_gleam[i]) - delta * 1.2)
			busy = true
	if not visible:
		return
	if busy:
		queue_redraw()
	else:
		# the slow idle sway in the breeze, at a low rate
		_since_draw += delta
		if _since_draw >= 1.0 / SWAY_FPS:
			_since_draw = 0.0
			queue_redraw()


func _draw() -> void:
	if not _tubes.is_empty():
		for i in count:
			var t: Sprite2D = _tubes[i]
			t.rotation = -_angle(i)
			t.self_modulate = Color.WHITE.lerp(Color(1.5, 1.4, 1.15), float(_gleam[i]))
		return
	var half := float(count - 1) * 0.5 * spacing + 8.0
	# the posts and the crossbar
	for sx in [-half, half]:
		draw_rect(Rect2(Vector2(sx - 1.5, -POST_H), Vector2(3.0, POST_H)), WOOD)
		draw_rect(Rect2(Vector2(sx - 1.5, -POST_H), Vector2(1.0, POST_H)), WOOD_LIT)
	draw_rect(Rect2(Vector2(-half - 3.0, -POST_H - 3.0), Vector2(half * 2.0 + 6.0, 3.0)), WOOD)
	draw_rect(Rect2(Vector2(-half - 3.0, -POST_H - 3.0), Vector2(half * 2.0 + 6.0, 1.0)), WOOD_LIT)
	# a soft shadow on the moss
	draw_rect(Rect2(Vector2(-half, -1.0), Vector2(half * 2.0, 2.0)), Color(0.08, 0.06, 0.16, 0.25))
	# the tubes: longest at the left (the low note), each on its thread
	for i in count:
		var top := Vector2(tube_x(i), -POST_H)
		var length := 14.0 - float(i) * 1.2
		var ang := _angle(i)
		var dir := Vector2(sin(ang), cos(ang))
		var hang := top + dir * 5.0
		draw_line(top, hang, THREAD, 1.0)
		var bottom := hang + dir * length
		var side := Vector2(dir.y, -dir.x) * (TUBE_W * 0.5)
		draw_colored_polygon(PackedVector2Array([hang - side, hang + side, bottom + side, bottom - side]), METAL_DARK)
		draw_line(hang - side * 0.4, bottom - side * 0.4, METAL, 1.0)
		var g := float(_gleam[i])
		if g > 0.0:
			SoftGlow.draw(self, (hang + bottom) * 0.5, 7.0 + 5.0 * g, Color(GLEAM, 0.45 * g), 1.0)
