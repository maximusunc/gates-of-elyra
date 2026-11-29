class_name NookActivityFx
extends Node2D
## What a player sitting in their nook has in their hands (Dozewood, "Nook activities, as built"): an open storybook, or
## two needles and the knitting growing in their lap. A child of the avatar (so it moves and depth-sorts with it), shown
## for ourselves (NookActivityDirector) and for a friend (PresenceDirector, from their identity's `activity`). It draws in
## the avatar's lap, lifted with the seat's pose like the tea cup (TeaDirector.SipFx), and on the side it faces.
##
## Cost: it is redrawn only while something in it moves: a page turning (a few times a minute), the needles' click (a
## few times a second, while knitting). It never draws every frame.

const LAP := Vector2(0, -3)        # what's in your hands, held in the lap (x a little to the side you face)
const TURN_EVERY := 9.0            # s between page turns (a little random)
const TURN_FOR := 0.6
const CLICK_EVERY := 0.18          # s between the needles' clicks (a redraw)
const KINDS := ["read", "knit", "whittle"]
const WOOD := Color(0.86, 0.72, 0.52)
const WOOD_DARK := Color(0.62, 0.46, 0.30)
const BLADE := Color(0.82, 0.86, 0.92)

static var _books: NookBooks = null
## What can be made here (the yarn's colours), set by NookActivityDirector when a world with nooks is built.
static var acts: NookActivities = null

var kind := ""
var parts: Array = []
## How far through the piece is (0..1): ours from NookActivityDirector; a friend's grows slowly from when we saw them
## start (nothing about it is sent).
var progress := -1.0
var _color := Color(0.5, 0.5, 0.6)
var _turn := -1.0                  # how far through a page turn (0..1), or -1
var _next_turn := 4.0
var _click := 0.0
var _clicks := 0
var _age := 0.0
var _rng := RandomNumberGenerator.new()


## Show `activity` (an encoded string, NookActivities) on `avatar`; "" takes it away. Returns the node, or null.
static func show_on(avatar: Node2D, activity: String) -> NookActivityFx:
	var fx := avatar.get_node_or_null("NookActivity") as NookActivityFx
	var d := NookActivities.decode(activity)
	if d.is_empty() or not (String(d["kind"]) in KINDS):
		if fx != null:
			fx.name = "NookActivityDone"   # (so a new one can take the name this frame)
			fx.queue_free()
		return null
	if fx == null:
		fx = NookActivityFx.new()
		fx.name = "NookActivity"
		avatar.add_child(fx)
	fx.set_activity(String(d["kind"]), d["parts"])
	return fx


static func books() -> NookBooks:
	if _books == null:
		_books = NookBooks.load_default()
	return _books


func _ready() -> void:
	_rng.randomize()
	_next_turn = _rng.randf_range(3.0, TURN_EVERY)


func set_activity(k: String, p: Array) -> void:
	if k != kind or p != parts:
		_age = 0.0
	kind = k
	parts = p
	_color = Color(0.5, 0.5, 0.6)
	if kind == "read" and not parts.is_empty():
		var b := books().book(String(parts[0]))
		if not b.is_empty():
			_color = b["color"]
	elif kind == "knit" and acts != null:
		_color = acts.tint(NookActivities.encode(kind, parts))
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	match kind:
		"read":
			if _turn >= 0.0:
				_turn += delta / TURN_FOR
				if _turn >= 1.0:
					_turn = -1.0
					_next_turn = _rng.randf_range(TURN_EVERY * 0.6, TURN_EVERY * 1.4)
				queue_redraw()
				return
			_next_turn -= delta
			if _next_turn <= 0.0:
				_turn = 0.0
		"knit", "whittle":
			_click += delta
			if _click >= CLICK_EVERY * (1.6 if kind == "whittle" else 1.0):
				_click = 0.0
				_clicks += 1
				queue_redraw()


## Where the hands are: in the lap, on the side the avatar faces, lifted with the seat it sits on.
func _lap(base: Vector2) -> Vector2:
	var side := 0.0
	var raise := 0.0
	var p := get_parent()
	if p != null and p.has_method("facing"):
		var f: Vector2 = p.call("facing")
		side = clampf(f.x, -1.0, 1.0)
	if p is PlayerView and PlayerView.seats != null and (p as PlayerView).seat_index() >= 0:
		raise = float(PlayerView.seats.seat((p as PlayerView).seat_index()).get("pose_lift", 0.0))
	return base + Vector2(side * 4.0, -raise)


func _draw() -> void:
	match kind:
		"read":
			_draw_book(_lap(LAP))
		"knit":
			_draw_knitting(_lap(LAP))
		"whittle":
			_draw_whittling(_lap(LAP))


## An open storybook: its cover showing round the edges, two cream pages with a few lines of print, and now and then a
## page lifting over.
func _draw_book(c: Vector2) -> void:
	var cover := _color.darkened(0.15)
	var page := Color(0.97, 0.93, 0.84)
	var shade := Color(0.84, 0.78, 0.68)
	var ink := Color(0.42, 0.36, 0.40, 0.8)
	draw_rect(Rect2(c + Vector2(-6, -3), Vector2(12, 6)), cover)
	draw_rect(Rect2(c + Vector2(-5.5, -3.5), Vector2(5.2, 6)), page)
	draw_rect(Rect2(c + Vector2(0.3, -3.5), Vector2(5.2, 6)), page)
	draw_line(c + Vector2(0, -3.5), c + Vector2(0, 2.5), shade, 1.0)
	for y in [-2.0, 0.0]:
		draw_line(c + Vector2(-4.5, y), c + Vector2(-1.2, y), ink, 0.6)
		draw_line(c + Vector2(1.2, y), c + Vector2(4.5, y), ink, 0.6)
	if _turn >= 0.0:
		# the page lifts from the right, stands up, and lays itself down on the left
		var a := _turn * PI
		var w := 5.0 * cos(a)
		var lift := 2.5 * sin(a)
		var pts := PackedVector2Array([c + Vector2(0, -3.5), c + Vector2(w, -3.5 - lift), c + Vector2(w, 2.5 - lift), c + Vector2(0, 2.5)])
		draw_colored_polygon(pts, page.lightened(0.05))
		draw_polyline(PackedVector2Array([pts[1], pts[2]]), shade, 0.6)


## Knitting: two needles crossed over the lap, ticking against each other, the piece hanging from them, longer as it
## grows (striped rows in the yarn's colour), and a ball of the same yarn beside you.
func _draw_knitting(c: Vector2) -> void:
	var f := progress if progress >= 0.0 else clampf(0.15 + _age / 240.0, 0.15, 0.85)
	var yarn := _color
	var row_dark := _color.darkened(0.25)
	var needle := Color(0.86, 0.80, 0.66)
	var tick := 0.6 if _clicks % 2 == 0 else -0.6
	# the piece, hanging below the needles: 3..8 px long as it grows
	var top := c + Vector2(-4, -1)
	var length := lerpf(2.0, 6.0, f)
	draw_rect(Rect2(top, Vector2(8, length)), yarn)
	var y := 1.0
	while y < length:
		draw_line(top + Vector2(0, y), top + Vector2(8, y), row_dark, 0.5)
		y += 2.0
	# the needles, crossed, their tips clicking
	draw_line(c + Vector2(-6, 1 + tick), c + Vector2(3, -3), needle, 0.9)
	draw_line(c + Vector2(6, 1 - tick), c + Vector2(-3, -3), needle, 0.9)
	draw_circle(c + Vector2(-6, 1 + tick), 0.8, needle.darkened(0.3))
	draw_circle(c + Vector2(6, 1 - tick), 0.8, needle.darkened(0.3))
	# the ball of yarn beside you, and the strand running up to the work
	var ball := c + Vector2(9, 5)
	draw_circle(ball, 2.4, row_dark)
	draw_circle(ball + Vector2(-0.6, -0.6), 1.7, yarn)
	draw_line(ball + Vector2(-1.5, -1.5), top + Vector2(8, 0), yarn.darkened(0.1), 0.5)


## Whittling: a block of pale wood in one hand, rounding off as it goes (its corners cut away, a head appearing on
## top), the knife drawing toward you in strokes, and curls of shaving dropping into your lap.
func _draw_whittling(c: Vector2) -> void:
	var f := progress if progress >= 0.0 else clampf(0.15 + _age / 240.0, 0.15, 0.85)
	var stroke := _clicks % 3
	var block := c + Vector2(-2, 1)
	# the block: square at first, a body with a rounded head by the end
	var w := lerpf(5.0, 4.0, f)
	var h := lerpf(5.0, 4.0, f)
	draw_rect(Rect2(block + Vector2(-w * 0.5, -h + 2), Vector2(w, h)), WOOD)
	draw_line(block + Vector2(-w * 0.5, 2), block + Vector2(w * 0.5, 2), WOOD_DARK, 0.6)
	if f > 0.35:
		draw_circle(block + Vector2(0, -h + 1.5), lerpf(1.0, 1.9, (f - 0.35) / 0.65), WOOD)
	# the knife, drawing toward you a little with each stroke
	var pull := float(stroke) * 0.8
	var tip := block + Vector2(2.0 + pull, -2.0 + pull * 0.4)
	draw_line(tip, tip + Vector2(3, 1.5), BLADE, 0.9)
	draw_line(tip + Vector2(3, 1.5), tip + Vector2(6, 3), WOOD_DARK.darkened(0.3), 1.4)
	# shavings: a few little curls on their way down into the lap, a new one each stroke
	for k in 3:
		var t := fposmod(float(_clicks + k) / 3.0, 1.0)
		var p := block + Vector2(3.0 + k, 1.0 + t * 5.0)
		draw_arc(p, 0.9, 0.0, PI * 1.5, 5, Color(WOOD.lightened(0.15), 1.0 - t * 0.6), 0.6)
