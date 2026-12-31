class_name LanternWhaleView
extends Node2D
## A DREAM THAT STAYS (Dozewood's Odd Nights, issue #190): when a shared dream finishes, the forest keeps a trace of it for
## everyone in the world for about ten minutes: a whale made of paper lanterns, swimming slowly high over the wood. It is
## high above, so it swims across the SKY of the screen the way high clouds do (OddNights.whale_at: a pure function of the
## time since the dream finished, so every screen agrees); it's drawn over the scenery (an absolute z), under the HUD.
##
## The whale: one great paper lantern in the shape of a whale, lit from inside, its ribs showing, waving slowly down its
## length; two small lanterns for its tail fluke, one for a fin, three more dangling from its belly on threads; a sleepy
## shut eye and a smile; a few motes of light falling from it. Pure presentation: the OddNightDirector hands it `start`/`until` (the server's wall clock);
## it reads Net.server_unix_ms() for the time, hides itself when there's none. Redrawn every frame only while it swims.

const LENGTH := 176.0
const HEIGHT := 28.0
const PAPER := Color(1.0, 0.90, 0.66)
const PAPER_COOL := Color(0.86, 0.84, 1.0)
const GLOW := Color(1.0, 0.78, 0.46)

var cross := 90.0
## Where "now" comes from (Net.server_unix_ms; a test swaps in its own clock).
var clock: Callable = func() -> int: return Net.server_unix_ms()
## The world point the screen is centred on, when there's no real framing (headless).
var fallback_center: Callable

var _start := 0
var _until := 0
var _state: Dictionary = {}


func _ready() -> void:
	z_as_relative = false
	z_index = 60
	visible = false
	set_process(false)


## Swim from `start_ms` to `until_ms` (the server's wall clock). A start in the past joins it part way through.
func swim(start_ms: int, until_ms: int) -> void:
	_start = start_ms
	_until = until_ms
	set_process(until_ms > start_ms)
	_tick()


func stop() -> void:
	_until = 0
	visible = false
	set_process(false)


## When it set off and when it's gone ([start_ms, until_ms], the server's wall clock).
func span() -> Array:
	return [_start, _until]


func is_swimming() -> bool:
	return is_processing() and visible


## The whale's latest place ({ pos (world), dir, alpha }), for tests.
func state() -> Dictionary:
	return _state


func _process(_delta: float) -> void:
	_tick()


func _tick() -> void:
	var now := int(clock.call())
	if now >= _until:
		stop()
		return
	var age := float(now - _start) / 1000.0
	var life := float(_until - _start) / 1000.0
	var w := OddNights.whale_at(age, life, cross)
	var rect := ViewCull.visible_world_rect(self, 0.0)
	if not rect.has_area():
		var c: Vector2 = fallback_center.call() if fallback_center.is_valid() else Vector2.ZERO
		rect = Rect2(c - Vector2(320, 180), Vector2(640, 360))
	var sp: Vector2 = w["pos"]
	global_position = rect.position + Vector2(rect.size.x * sp.x, rect.size.y * sp.y)
	_state = { "pos": global_position, "dir": float(w["dir"]), "alpha": float(w["alpha"]), "sway": float(w["sway"]) }
	visible = float(w["alpha"]) > 0.01
	if visible:
		queue_redraw()


func _draw() -> void:
	if _state.is_empty():
		return
	var a := float(_state["alpha"])
	var dir := float(_state["dir"])
	var sway := float(_state["sway"])
	# the spine: the head leads (in the swim's direction), the body trails behind with a slow wave down it
	var n := 14
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var spine: Array = []
	for i in n + 1:
		var u := float(i) / float(n)
		var c := _spine(u, dir, sway)
		var h := HEIGHT * _profile(u)
		spine.append(c)
		top.append(c + Vector2(0, -h))
		bottom.append(c + Vector2(0, h * 0.72))
	if Sewn.on():
		_draw_sewn(a, dir, sway)
		return
	# a soft warm haze round the whole of it
	SoftGlow.draw(self, _spine(0.35, dir, sway), LENGTH * 0.75, Color(GLOW.r, GLOW.g, GLOW.b, 0.26 * a), 0.5)
	# the tail fluke: two paper lanterns swept out to either side of the tail
	var tail: Vector2 = spine[n]
	var back := (tail - (spine[n - 1] as Vector2)).normalized()
	var flick := sin(sway - 3.4) * 0.35
	for sd in [-1.0, 1.0]:
		var off := back.rotated(sd * (1.05 + flick * sd)) * 15.0
		_lantern(tail + off + back * 4.0, 9.0, a * 0.95, false)
	# the body: one great paper lantern in the shape of a whale, lit from inside, its ribs showing. A round nose in front.
	var body := PackedVector2Array()
	var nose: Vector2 = spine[0]
	var hn := HEIGHT * _profile(0.0)
	for k in range(0, 9):   # the round nose, top to bottom
		var ang := -PI * 0.5 + PI * float(k) / 8.0
		var r := Vector2(cos(ang) * hn * 0.7 * dir, sin(ang) * (hn if ang < 0.0 else hn * 0.72))
		body.append(nose + r)
	for i in range(1, n + 1):
		body.append(bottom[i])
	for i in range(n, 0, -1):
		body.append(top[i])
	body.reverse()
	var cols := PackedColorArray()
	for q in body:
		var lit := clampf(0.5 - (q.y - nose.y) / (HEIGHT * 2.0), 0.0, 1.0)
		var col := PAPER.lerp(Color(1.0, 0.97, 0.86), lit)
		col.a = 0.86 * a
		cols.append(col)
	draw_polygon(body, cols)
	SoftGlow.draw(self, _spine(0.26, dir, sway), HEIGHT * 1.5, Color(1.0, 1.0, 0.94, 1.0 * a), 0.7)
	SoftGlow.draw(self, _spine(0.22, dir, sway), HEIGHT * 0.8, Color(1.0, 1.0, 0.98, 0.9 * a), 0.7)
	SoftGlow.draw(self, _spine(0.52, dir, sway), HEIGHT * 1.0, Color(1.0, 0.97, 0.84, 0.8 * a), 0.7)
	# a paler belly
	var belly := PackedVector2Array()
	for i in range(1, n):
		var u := float(i) / float(n)
		belly.append((spine[i] as Vector2) + Vector2(0, HEIGHT * _profile(u) * 0.30))
	for i in range(n - 1, 0, -1):
		belly.append(bottom[i] + Vector2(0, -1.0))
	draw_colored_polygon(belly, Color(PAPER_COOL.r, PAPER_COOL.g, PAPER_COOL.b, 0.55 * a))
	# the ribs of the lantern, and its outline
	for i in range(1, n, 2):
		draw_line(top[i], bottom[i], Color(0.66, 0.46, 0.32, 0.40 * a), 1.0, true)
	var rim := PackedVector2Array(body)
	rim.append(body[0])
	SoftGlow.draw(self, _spine(0.3, dir, sway), LENGTH * 0.5, Color(GLOW.r, GLOW.g, GLOW.b, 0.16 * a), 0.5)
	draw_polyline(rim, Color(0.58, 0.38, 0.28, 0.75 * a), 1.2, true)
	# a lantern fin under its chest
	var chest: Vector2 = spine[4]
	var fin := chest + Vector2(-dir * 10.0, HEIGHT * 0.9 + 6.0 + sin(sway * 0.8) * 2.0)
	_lantern(fin, 6.0, a * 0.95, false)
	# small lanterns dangling on threads from its belly, swaying
	for k in 3:
		var at: Vector2 = bottom[5 + k * 3]
		var hang := at + Vector2(sin(sway * 0.9 + k) * 3.0, 12.0 + 4.0 * k)
		draw_line(at, hang, Color(0.36, 0.26, 0.26, 0.55 * a), 1.0, true)
		_lantern(hang + Vector2(0, 4), 3.6, a, k == 1)
	# the head: a sleepy eye (a soft closed curve) and a little smile
	var head: Vector2 = spine[1]
	draw_arc(head + Vector2(dir * 4.0, -4.0), 3.0, 0.15 * PI, 0.85 * PI, 8, Color(0.36, 0.22, 0.20, 0.9 * a), 1.3, true)
	draw_arc(head + Vector2(dir * 10.0, 6.0), 4.0, 0.2 * PI, 0.8 * PI, 8, Color(0.42, 0.26, 0.22, 0.6 * a), 1.0, true)
	# motes of light drifting down from it
	for k in 6:
		var u := fposmod(sway * 0.06 + float(k) / 6.0, 1.0)
		var src: Vector2 = bottom[2 + k * 2]
		var mp := src + Vector2(sin(sway * 0.5 + k) * 6.0, 6.0 + u * 70.0)
		draw_circle(mp, 1.3, Color(1.0, 0.92, 0.70, (1.0 - u) * 0.8 * a))


## Sewn, in a pillow wood: one stuffed whale lit from inside, its picture bent along the swim.
func _draw_sewn(a: float, dir: float, sway: float) -> void:
	var tex := Sewn.named("whale")
	var size := tex.get_size() / Sewn.TX
	SoftGlow.draw(self, _spine(0.35, dir, sway), LENGTH * 0.8, Color(GLOW.r, GLOW.g, GLOW.b, 0.30 * a), 0.6)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var n := 12
	for row in 2:   # along the top, and back along the bottom
		for i in n + 1:
			var u := float(i if row == 0 else n - i) / n
			pts.append(_spine(u, dir, sway) + Vector2(0, size.y * (-0.5 if row == 0 else 0.5)))
			uvs.append(Vector2(1.0 - u, float(row)))
	draw_colored_polygon(pts, Color(1.12, 1.10, 1.02, a), uvs, tex)
	SoftGlow.draw(self, _spine(0.28, dir, sway), HEIGHT * 1.4, Color(1.0, 0.95, 0.78, 0.34 * a), 0.7)
	for k in 6:   # a little stuffing drifts down from it
		var u := fposmod(sway * 0.06 + float(k) / 6.0, 1.0)
		var p := _spine(0.2 + 0.1 * k, dir, sway) + Vector2(sin(sway * 0.5 + k) * 6.0, HEIGHT + u * 70.0)
		SoftGlow.draw(self, p, 3.2, Color(1.0, 0.96, 0.86, (1.0 - u) * 0.9 * a))


## A point along the spine (0 the nose .. 1 the tail), in local space: it swims `dir`-wards, waving more toward the tail.
func _spine(u: float, dir: float, sway: float) -> Vector2:
	return Vector2(dir * LENGTH * (0.45 - u), sin(sway - u * 3.2) * (2.0 + 8.0 * u * u))


## How deep the body is at `u`: a blunt round head, deepest just behind it, tapering to the tail.
static func _profile(u: float) -> float:
	if u < 0.22:
		return 0.62 + 0.38 * sin(u / 0.22 * PI * 0.5)
	return lerpf(1.0, 0.16, smoothstep(0.22, 1.0, u))


## One paper lantern: a soft glow, the paper oval (warm, or cool white), a bright core, and a rib down its middle.
func _lantern(c: Vector2, r: float, a: float, cool: bool) -> void:
	SoftGlow.draw(self, c, r * 2.4, Color(GLOW.r, GLOW.g, GLOW.b, 0.32 * a))
	var paper := PAPER_COOL if cool else PAPER
	draw_set_transform(c, 0.0, Vector2(1.0, 0.82))
	draw_circle(Vector2.ZERO, r, Color(paper.r, paper.g, paper.b, 0.92 * a), true, -1.0, true)
	draw_circle(Vector2(-r * 0.15, -r * 0.1), r * 0.62, Color(1.0, 0.97, 0.86, 0.85 * a), true, -1.0, true)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color(0.62, 0.42, 0.30, 0.55 * a), 1.0, true)
	draw_line(Vector2(0, -r), Vector2(0, r), Color(0.70, 0.50, 0.36, 0.35 * a), 1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
