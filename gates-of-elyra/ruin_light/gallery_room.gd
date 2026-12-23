class_name RuinLightRoom
extends RefCounted
## The test Gallery's rules, with nothing about how it's drawn: where the room's things stand, keeping out of them, and turning the
## room's own units (x right, y away from you, z up) into game px and back. Pure: tests/test_ruin_light.gd.

const UNIT := 28.0          # game px to a unit
const LC := 0.6819984       # the camera leans 47 degrees back from straight down
const LS := 0.7313537
const MIN := Vector2(-10.7, -10.9)
const MAX := Vector2(11.2, 4.2)

## What you walk round: x, y, radius, and how high it stands (for the flame's shadows).
const POSTS := [
	Vector4(-4.9, 0.35, 0.40, 3.6), Vector4(0.9, 0.35, 0.40, 3.6), Vector4(6.7, 0.35, 0.40, 3.6),   # pillars
	Vector4(-4.9, -7.6, 0.38, 1.35), Vector4(6.7, -7.6, 0.38, 0.85),                                # broken ones
	Vector4(-7.0, 2.7, 0.90, 1.2), Vector4(-5.4, 3.2, 0.75, 0.9), Vector4(-8.2, 3.0, 0.55, 0.8),    # the fall
	Vector4(-4.3, 2.3, 0.40, 0.5), Vector4(9.0, -2.6, 0.70, 0.7), Vector4(10.3, -2.2, 0.42, 0.45),
	Vector4(9.7, -5.4, 0.42, 0.75), Vector4(8.6, 2.9, 0.16, 1.1), Vector4(11.05, -0.9, 0.16, 1.9),
]
## How far to keep from each (a pillar's foot is wider than the pillar).
const KEEP := [0.80, 0.80, 0.80, 0.80, 0.80, 1.05, 0.95, 0.70, 0.50, 0.85, 0.50, 0.70, 0.50, 0.35]
## The two fallen blocks that shut off the right-hand side.
const WALLED := Vector2(9.6, -2.4)


static func to_px(p: Vector2, z := 0.0) -> Vector2:
	return Vector2(p.x, -(p.y * LC + z * LS)) * UNIT


static func to_room(px: Vector2) -> Vector2:
	return Vector2(px.x, -px.y / LC) / UNIT


## `p` moved the least it takes to stand clear of everything.
static func settle(p: Vector2, body := 0.22) -> Vector2:
	for pass_ in 2:
		for i in POSTS.size():
			var c := Vector2(POSTS[i].x, POSTS[i].y)
			var d := p - c
			var r: float = KEEP[i] + body
			if d.length_squared() < r * r:
				p = c + (d.normalized() if d.length_squared() > 1e-6 else Vector2.DOWN) * r
		p = p.clamp(MIN, MAX)
	return p


## A step toward `to`, turning aside for whatever is in the way.
static func steer(from: Vector2, to: Vector2, step: float) -> Vector2:
	var way := (to - from).normalized()
	if from.x > 7.6 and (from.y - WALLED.y) * (to.y - WALLED.y) < 0.0 and absf(from.y - WALLED.y) < 2.2:
		way = (Vector2(7.6, WALLED.y) - from).normalized()      # no way through between the blocks and the wall: round the open end
	for i in POSTS.size():
		var c := Vector2(POSTS[i].x, POSTS[i].y) - from
		var ahead := c.dot(way)
		var r: float = KEEP[i] + 0.30
		if ahead <= 0.0 or ahead > r + 0.9 or ahead > from.distance_to(to) + r:
			continue
		var side := way.orthogonal()
		var off := c.dot(side)
		if absf(off) < r:
			way = (way + side * (-1.0 if off >= 0.0 else 1.0) * (1.0 - absf(off) / r) * 1.6).normalized()
	return settle(from + way * minf(step, from.distance_to(to)))
