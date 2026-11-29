class_name NookActivityFx
extends Node2D
## What a player sitting in their nook has in their hands (Dozewood, "Nook activities, as built"): an open storybook.
## A child of the avatar (so it moves and depth-sorts with it), shown for ourselves (NookActivityDirector) and for a
## friend (PresenceDirector, from their identity's `activity`). It draws in the avatar's lap, lifted with the seat's
## pose like the tea cup (TeaDirector.SipFx), and on the side it faces.
##
## Cost: it is redrawn only while something in it moves (a page turning, a few times a minute), never every frame
## otherwise; hidden, it doesn't process at all.

const LAP := Vector2(0, -3)        # the book, held in the lap (x a little to the side you face)
const TURN_EVERY := 9.0            # s between page turns (a little random)
const TURN_FOR := 0.6

static var _books: NookBooks = null

var kind := ""
var parts: Array = []
var _color := Color(0.5, 0.5, 0.6)
var _turn := -1.0                  # how far through a page turn (0..1), or -1
var _next_turn := 4.0
var _rng := RandomNumberGenerator.new()


## Show `activity` (an encoded string, NookActivities) on `avatar`; "" takes it away. Returns the node, or null.
static func show_on(avatar: Node2D, activity: String) -> NookActivityFx:
	var fx := avatar.get_node_or_null("NookActivity") as NookActivityFx
	var d := NookActivities.decode(activity)
	if d.is_empty() or not (String(d["kind"]) in ["read"]):
		if fx != null:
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
	kind = k
	parts = p
	_color = Color(0.5, 0.5, 0.6)
	if kind == "read" and not parts.is_empty():
		var b := books().book(String(parts[0]))
		if not b.is_empty():
			_color = b["color"]
	queue_redraw()


func _process(delta: float) -> void:
	if kind != "read":
		return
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
	if kind == "read":
		_draw_book(_lap(LAP))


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
