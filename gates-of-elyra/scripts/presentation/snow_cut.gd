class_name SnowCut
extends RefCounted
## A shape pressed into a woodblock print's snow (Drifthallow): one flat blue with a cut edge, darker under the lip nearest
## the light and wiped away toward the other side, and a carved line along that lip. Footprints, angels, a fox's dive and
## the long line you look back along are all drawn with this, so they match the ground (assets/wood_ground.gdshader).
## Pure presentation; costs one small polygon and one short line a shape.

const LIGHT := Vector2(-0.42, -0.91)   # where the light comes from
const ROUND := 12

static var _unit := PackedVector2Array()


## `pts`: a simple polygon, either way round. `a`: how much of it is left, 1 (new) to 0 (filled back in).
static func shape(on: CanvasItem, pts: PackedVector2Array, a: float, shade: Color, key: Color, line := 0.6) -> void:
	var n := pts.size()
	if n < 3 or a <= 0.01:
		return
	var lo := INF
	var hi := -INF
	for p in pts:
		var d := p.dot(LIGHT)
		lo = minf(lo, d)
		hi = maxf(hi, d)
	var deep := shade.lerp(key, 0.42)
	var pale := shade.lerp(Color.WHITE, 0.30)
	var cols := PackedColorArray()
	for p in pts:
		var c := pale.lerp(deep, (p.dot(LIGHT) - lo) / maxf(0.001, hi - lo))
		cols.append(Color(c.r, c.g, c.b, a))
	on.draw_polygon(pts, cols)
	# the lip: every edge that faces the light, as unbroken runs
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(pts) else 1.0
	var ink := Color(key.r, key.g, key.b, a)
	var start := 0
	for i in n:                                        # begin where the lip does not
		if (pts[(i + 1) % n] - pts[i]).orthogonal().dot(LIGHT) * turn <= 0.0:
			start = i
			break
	var run := PackedVector2Array()
	for k in n + 1:
		var i := (start + k) % n
		var e := pts[(i + 1) % n] - pts[i]
		if k < n and e.orthogonal().normalized().dot(LIGHT) * turn > 0.25:
			if run.is_empty():
				run.append(pts[i])
			run.append(pts[(i + 1) % n])
		elif run.size() > 1:
			on.draw_polyline(run, ink, line, true)
			run = PackedVector2Array()


static func dent(on: CanvasItem, p: Vector2, r: Vector2, a: float, shade: Color, key: Color, line := 0.6) -> void:
	shape(on, oval(p, r), a, shade, key, line)


static func oval(p: Vector2, r: Vector2, turn := 0.0) -> PackedVector2Array:
	if _unit.is_empty():
		for i in ROUND:
			_unit.append(Vector2.from_angle(TAU * i / ROUND))
	return Transform2D(turn, r, 0.0, p) * _unit


## Several overlapping shapes cut as one (the first is what the rest are joined to).
static func joined(parts: Array) -> PackedVector2Array:
	var out: PackedVector2Array = parts[0]
	for i in range(1, parts.size()):
		var got := Geometry2D.merge_polygons(out, parts[i])
		var best := out
		for g in got:                                 # (holes and scraps come back too: keep the outline)
			if g.size() >= 3 and _extent(g) >= _extent(best):
				best = g
		out = best
	return out


static func _extent(pts: PackedVector2Array) -> float:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r.get_area()
