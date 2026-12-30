class_name NookActivityFx
extends Node2D
## What a player sitting in their nook has in their hands (Dozewood, "Nook activities, as built"): an open storybook, two needles and
## the knitting growing from them, or a knife and a piece of wood turning into something. A child of the avatar (so it moves and
## depth-sorts with it), shown for ourselves (NookActivityDirector) and for a friend (PresenceDirector, from their identity's
## `activity`), held in the lap wherever the seat has lifted it.
##
## Everything in it is one of the wood's own soft pictures (assets/sprites/pillow/hands@3x.png, and made@3x.png for the thing being
## carved), lit like the rest of the wood. Nothing is redrawn: the pictures are only moved and turned.

const LAP := Vector2(0, -5)        # where the hands are, up from the seated figure's foot
const TURN_EVERY := 9.0            # s between page turns (a little random)
const TURN_FOR := 0.9
const STROKE := 1.35               # s a stroke of the knife takes, out and back
const TURN_AFTER := 4              # strokes before the piece is turned round in the hand
const CLICKS := 1.7                # stitches a second
const KINDS := ["read", "knit", "whittle"]
const FRAME := Vector2(24, 28)
const FOOT := Vector2(12, 24)
const PARTS := ["block", "rough", "knife", "curl", "pile", "needle", "yarn", "knit", "cover", "pages", "leaf"]
const CARVE := 0.52                # how big the piece is in the hands, beside how big it stands by the door
const BOOK := Vector2(0.86, 0.86)
const HEAP := Vector2(2.0, 2.5)    # where the shavings gather, on the floor by their feet
const WIDTHS := { "scarf": 0.72, "beanie": 0.95, "mittens": 0.62, "throw": 1.2 }      # how wide each knitted thing hangs

static var _books: NookBooks = null
## What can be made here (the yarn's colours, the carvings' pictures), set by NookActivityDirector when a world with nooks is built.
static var acts: NookActivities = null

var kind := ""
var parts: Array = []
## How far through the piece is (0..1): ours from NookActivityDirector; a friend's grows slowly from when we saw them
## start (nothing about it is sent).
var progress := -1.0
var _color := Color(0.5, 0.5, 0.6)
var _turn := -1.0                  # how far through a page turn (0..1), or -1
var _next_turn := 4.0
var _age := 0.0
var _rng := RandomNumberGenerator.new()
var _p: Dictionary = {}            # name -> Sprite2D
var _shape := ""                   # the picture the piece is wearing
var _strand: Line2D
var _at := Vector2.INF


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
	if k == kind and p == parts:
		return
	_age = 0.0
	_shape = ""
	kind = k
	parts = p
	_color = Color(0.5, 0.5, 0.6)
	if kind == "read" and not parts.is_empty():
		var b := books().book(String(parts[0]))
		if not b.is_empty():
			_color = b["color"]
	elif kind == "knit" and acts != null:
		_color = acts.tint(NookActivities.encode(kind, parts))
	for c in get_children():
		c.queue_free()
	_p = {}
	_strand = null
	match kind:
		"read":
			_part("cover").modulate = _color.lightened(0.15)
			_part("pages")
			_part("leaf").visible = false
		"knit":
			_part("yarn").modulate = _color
			_strand = Line2D.new()
			_strand.width = 0.55
			_strand.default_color = _color.lightened(0.1)
			_strand.antialiased = true
			add_child(_strand)
			_part("knit").modulate = _color
			_part("needle", "left")
			_part("needle", "right")
		"whittle":
			_part("pile")
			_part("block", "piece")
			_part("curl", "curl0")
			_part("curl", "curl1")
			_part("knife")
	_move()


func _process(delta: float) -> void:
	_age += delta
	if kind == "read":
		if _turn >= 0.0:
			_turn += delta / TURN_FOR
			if _turn >= 1.0:
				_turn = -1.0
				_next_turn = _rng.randf_range(TURN_EVERY * 0.6, TURN_EVERY * 1.4)
		else:
			_next_turn -= delta
			if _next_turn <= 0.0:
				_turn = 0.0
			elif _at == _lap():
				return      # (nothing moves between pages)
	_move()


## One of the pictures, as a child (`called`, when there are two of it).
func _part(picture: String, called := "") -> Sprite2D:
	var s := Sprite2D.new()
	_wear(s, "hands", PARTS.find(picture))
	add_child(s)
	_p[called if called != "" else picture] = s
	return s


static func _wear(s: Sprite2D, sheet: String, frame: int) -> void:
	s.texture = Sewn.named(sheet)
	s.centered = false
	Sewn.cut(s, frame, FRAME)
	s.offset = -FOOT * Sewn.TX
	s.scale = Vector2.ONE / Sewn.TX
	Sewn.light(s)


## Put a picture's foot at `at`, turned, this much its own size.
func _put(called: String, at: Vector2, turn := 0.0, size := Vector2.ONE) -> Sprite2D:
	var s: Sprite2D = _p[called]
	s.position = at
	s.rotation = turn
	s.scale = size / Sewn.TX
	return s


## Where the hands are: in the lap, on the side the avatar faces, lifted with the seat it sits on.
func _lap() -> Vector2:
	var side := 0.0
	var raise := 0.0
	var p := get_parent()
	if p != null and p.has_method("facing"):
		var f: Vector2 = p.call("facing")
		side = clampf(f.x, -1.0, 1.0)
	if p is PlayerView and PlayerView.seats != null and (p as PlayerView).seat_index() >= 0:
		raise = float(PlayerView.seats.seat((p as PlayerView).seat_index()).get("pose_lift", 0.0))
	return LAP + Vector2(side * 4.0, -raise)


func _move() -> void:
	_at = _lap()
	match kind:
		"read":
			_read(_at)
		"knit":
			_knit(_at)
		"whittle":
			_whittle(_at)


func _done() -> float:
	return clampf(progress, 0.0, 1.0) if progress >= 0.0 else clampf(0.15 + _age / 240.0, 0.15, 0.85)


## An open storybook, and now and then a page lifting over from the right to the left.
func _read(c: Vector2) -> void:
	var p := get_parent() as PlayerView
	if p == null or p.seat_index() < 0 or String(PlayerView.seats.seat(p.seat_index())["pose"]) != "lie":
		c.y += 3.5      # (open on your knees; lying down, held over your chest)
	_put("cover", c, 0.0, BOOK)
	_put("pages", c, 0.0, BOOK)
	var leaf := _put("leaf", c, 0.0, BOOK)
	leaf.visible = _turn >= 0.0
	if _turn >= 0.0:
		var a := smoothstep(0.0, 1.0, _turn) * PI
		leaf.scale.x *= cos(a)
		leaf.skew = -0.55 * sin(a) * signf(cos(a))
		leaf.position.y -= 1.2 * sin(a)


## Knitting: two needles crossed over the lap, their tips working past each other, what's done hanging from them, longer as it
## grows, and a ball of the same yarn beside you giving a little tug as it's used.
func _knit(c: Vector2) -> void:
	var beat := _age * CLICKS * TAU
	var push := sin(beat)
	var cross := c + Vector2(0, -2.0)
	_put("left", cross + Vector2(3.2 + 0.7 * push, -1.2 - 0.3 * push), -1.95 + 0.07 * push, Vector2(0.85, 0.75))
	_put("right", cross + Vector2(-3.2 + 0.7 * push, -1.2 + 0.3 * push), 1.95 + 0.07 * push, Vector2(0.85, 0.75))
	# only what's been knitted shows: the picture is cut off at the needles, and its bottom edge goes down as it grows
	var wide: float = WIDTHS.get(String(parts[0]) if not parts.is_empty() else "", 0.9)
	var long := lerpf(2.5, 10.0, _done())
	var s := _put("knit", cross + Vector2(0.15 * push, long * 0.8 - 0.4), 0.03 * sin(beat * 0.5), Vector2(wide, 0.8))
	var tx := Sewn.TX
	var top := FOOT.y - 1.0 - long
	s.region_rect = Rect2(Vector2(PARTS.find("knit") * FRAME.x, maxf(0.0, top)) * tx, Vector2(FRAME.x, FRAME.y - maxf(0.0, top)) * tx)
	s.offset = Vector2(-FOOT.x, maxf(0.0, top) - FOOT.y) * tx
	var tug := pow(maxf(0.0, sin(_age * 0.9)), 8.0)
	var ball := c + Vector2(-10.5 + 0.6 * tug, 6.0)
	_put("yarn", ball, 0.5 * floorf(_age * 0.9 / TAU + 0.25) + 0.5 * tug, Vector2.ONE * lerpf(0.95, 0.7, _done()))
	var end := cross + Vector2(-2.5 + 0.7 * push, -0.8)
	var from := ball + Vector2(1.0, -4.5)
	var sag := (from + end) * 0.5 + Vector2(-1.5, 2.6 - 1.6 * tug)
	var line := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		line.append(from.lerp(sag, t).lerp(sag.lerp(end, t), t))
	_strand.points = line


## Whittling: a block of wood in one hand, taking shape as it goes (a block, then a rough body and head, then the thing itself), the
## knife drawing down it in long strokes, a curl of wood coming off each and dropping by your feet. Every few strokes the piece is
## turned round and looked at.
func _whittle(c: Vector2) -> void:
	var f := _done()
	var n := int(_age / STROKE)
	var t := _age / STROKE - n
	var turning := n % (TURN_AFTER + 1) == TURN_AFTER
	var shape := "block" if f < 0.22 else ("rough" if f < 0.6 else "whole")
	if shape != _shape:
		_shape = shape
		var frame := int((acts.show_cfg().get("frames", {}) as Dictionary).get(NookActivities.frame_of(NookActivities.encode(kind, parts)), -1)) if acts != null else -1
		if shape == "whole" and frame >= 0:
			_wear(_p["piece"], "made", frame)
		else:
			_wear(_p["piece"], "hands", PARTS.find("block" if shape == "block" else "rough"))
	var hold := c + Vector2(-1.2, 3.6)
	var pull := smoothstep(0.08, 0.5, t) * (1.0 - smoothstep(0.62, 0.98, t))      # down the wood, then back up for the next
	var off := smoothstep(0.5, 0.66, t) * (1.0 - smoothstep(0.84, 1.0, t))         # ...clear of it on the way back
	var size := Vector2.ONE * CARVE * (1.0 if shape == "whole" else lerpf(1.12, 0.95, f))
	if turning:
		size.x *= absf(cos(smoothstep(0.1, 0.9, t) * PI))
		hold.y -= 1.5 * sin(t * PI)
		pull = 0.0
		off = smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.8, 1.0, t))
	_put("piece", hold + Vector2(0, 0.35 * pull), -0.10 - 0.06 * pull, size)
	# (the knife's picture has its blade to the left; its foot is under the guard, 9 px down)
	var knife := c + Vector2(4.6, -1.6).lerp(Vector2(4.9, 2.2), pull) + Vector2(2.2, -0.6) * off
	var lean := lerpf(0.5, 0.0, pull) + 0.15 * off
	_put("knife", knife + Vector2(0, 8.0).rotated(lean) * 0.64, lean, Vector2.ONE * 0.64)
	for k in 2:
		_curl(k, n, t, c)
	_put("pile", HEAP, 0.0, Vector2.ONE * lerpf(0.2, 0.7, sqrt(f)))


## A shaving: it curls up off the blade through the stroke, then drops and rolls to a stop on the heap. Two take turns.
func _curl(k: int, n: int, t: float, c: Vector2) -> void:
	var born := n if n % 2 == k else n - 1
	var age := (float(n - born) + t) * STROKE - 0.22
	var s: Sprite2D = _p["curl%d" % k]
	s.visible = born >= 0 and born % (TURN_AFTER + 1) != TURN_AFTER and age > 0.0 and age < 1.9
	if not s.visible:
		return
	var from := c + Vector2(2.2, 0.8)
	var at := from + Vector2(0.6, 2.4) * minf(age / 0.45, 1.0)
	var fall := maxf(0.0, age - 0.45)
	if fall > 0.0:
		var land := HEAP + Vector2(1.5 * sin(born * 2.1), -0.5)
		var u := minf(fall / 0.55, 1.0)
		at = at.lerp(Vector2(land.x, at.y), u) + Vector2(0, (land.y - at.y) * u * u - 3.0 * sin(u * PI))
	_put("curl%d" % k, at, age * 3.2 if fall < 0.55 else 4.0, Vector2.ONE * minf(0.25 + age * 1.4, 0.72))
	s.modulate.a = 1.0 - smoothstep(1.5, 1.9, age)
