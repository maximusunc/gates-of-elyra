class_name BubbleJoin
extends RefCounted
## BOBBLEDOWN's double bubbles (docs/worlds/bobbledown.md): every visitor walks about in a soap bubble of their own
## (VisitorBubble), and two that come close join the way real soap bubbles do, one shared flat wall between them where
## each would have had its own curved one. This is the geometry, with no nodes: circles in, joins out.
##
## A pair joins when their centres come within `(r1 + r2) * join` and lets go past `(r1 + r2) * part` (a little
## further, so a pair walking side by side doesn't flicker). One bubble can't swallow another (a centre inside the
## other's rim never joins). A circle is { "c": Vector2, "r": float }.

var join := 0.92
var part := 1.02
var _joined := {}              # "a|b" (sorted ids) -> seconds joined


func _init(cfg: Dictionary = {}) -> void:
	join = float(cfg.get("join", join))
	part = maxf(join, float(cfg.get("part", part)))


## Whether two circles may share a wall at all (they overlap, and neither centre is inside the other's rim).
static func can_share(c1: Vector2, r1: float, c2: Vector2, r2: float) -> bool:
	var d := c1.distance_to(c2)
	return d < r1 + r2 and d > absf(r1 - r2) + 1.0 and d > maxf(r1, r2) * 0.35


## The two points where the circles' rims cross (the ends of the shared wall), or [] if they don't.
static func wall(c1: Vector2, r1: float, c2: Vector2, r2: float) -> Array:
	var d := c1.distance_to(c2)
	if d <= 0.0001 or d >= r1 + r2 or d <= absf(r1 - r2):
		return []
	var a := (r1 * r1 - r2 * r2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, r1 * r1 - a * a))
	var u := (c2 - c1) / d
	var m := c1 + u * a
	var n := Vector2(-u.y, u.x)
	return [m + n * h, m - n * h]


## Whether `p` lies inside circle (c, r), less a small margin (so the rim right at the wall still draws).
static func inside(p: Vector2, c: Vector2, r: float, margin := 0.6) -> bool:
	return p.distance_squared_to(c) < (r - margin) * (r - margin)


## One look at everyone's bubbles: `circles` is { id: { c, r } }, `dt` the seconds since the last look. Returns
## { "pairs": [[a, b], ...] joined now, "parted": [{ a, b, at: Vector2, held: float }] that just let go } (ids sorted
## in each pair, so the answer doesn't depend on the order they came in).
func step(circles: Dictionary, dt: float) -> Dictionary:
	var ids: Array = circles.keys()
	ids.sort()
	var now := {}
	var pairs: Array = []
	for i in ids.size():
		var a: Dictionary = circles[ids[i]]
		for j in range(i + 1, ids.size()):
			var b: Dictionary = circles[ids[j]]
			var key := "%s|%s" % [ids[i], ids[j]]
			var reach := (float(a["r"]) + float(b["r"])) * (part if _joined.has(key) else join)
			var d := (a["c"] as Vector2).distance_to(b["c"])
			if d < reach and can_share(a["c"], float(a["r"]), b["c"], float(b["r"])):
				now[key] = float(_joined.get(key, 0.0)) + dt
				pairs.append([ids[i], ids[j]])
	var parted: Array = []
	for key in _joined:
		if now.has(key):
			continue
		var ab: PackedStringArray = String(key).split("|")
		if circles.has(ab[0]) and circles.has(ab[1]):
			var mid: Vector2 = ((circles[ab[0]]["c"] as Vector2) + (circles[ab[1]]["c"] as Vector2)) * 0.5
			parted.append({ "a": ab[0], "b": ab[1], "at": mid, "held": float(_joined[key]) })
	_joined = now
	return { "pairs": pairs, "parted": parted }


## How long `a` and `b` have been joined (0 if they aren't).
func held(a: String, b: String) -> float:
	var key := "%s|%s" % ([a, b] if a < b else [b, a])
	return float(_joined.get(key, 0.0))
