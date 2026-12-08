class_name RigPainter
extends RefCounted
## Turns the rig's shapes (a RigCanvas) into ONE triangle list, in drawing order, so a whole
## sprite sheet is one draw call: curves flattened to short segments, shading clipped to its
## shape, lines widened into polygons with round joins and caps, Storybook's pencil hatching
## and Inked's halftone dots laid as geometry inside the shading.
##
## Draw the result with RenderingServer.canvas_item_add_triangle_array(item, indices, points,
## colors). Pure CPU work: no nodes, no rendering, so it can run anywhere (and be tested).

var points := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
## Per point: (0, 0) for a plain fill; a pattern's area carries its pattern-space position, offset by
## PATTERN_HATCH or PATTERN_DOTS, and RigSheets' bake shader draws the hatching or dots per pixel. Far
## cheaper than laying them as geometry (which `geometry_patterns` still does, for big pictures).
var uvs := PackedVector2Array()
var geometry_patterns := false
## The patterns' tile is at least this many output pixels (at game size the rig's own tile is about one).
var pattern_min_px := 0.0
var seg_px := 2.0         # curves become segments about this long, in output pixels
var min_stroke := 0.0     # thinnest line drawn, in output pixels (the pixel style: 1)
var failed := 0           # polygons the triangulator refused (should stay 0)

const HATCH_COLOR := Color(0x3b / 255.0, 0x26 / 255.0, 0x47 / 255.0, 0.38)
const DOT_COLOR := Color(0x14 / 255.0, 0x10 / 255.0, 0x14 / 255.0, 0.55)
const TILE := 7.0         # the patterns' tile, in the shape's own units (as the SVG patterns)
const PATTERN_HATCH := 10000.0
const PATTERN_DOTS := 20000.0


func clear() -> void:
	points.clear()
	colors.clear()
	indices.clear()
	uvs.clear()
	failed = 0


## Add every shape of a pose. out_xf maps the rig canvas (e.g. 300 x 580) to output pixels.
func paint(canvas: RigCanvas, out_xf: Transform2D) -> void:
	var out_scale := _scale(out_xf)
	for s in canvas.shapes:
		_shape(s, out_xf, out_scale)


func triangle_count() -> int:
	return indices.size() / 3


# ------------------------------------------------------------ one shape

func _shape(s: RigShape, out_xf: Transform2D, out_scale: float) -> void:
	var xf := out_xf * s.xf
	var subs := flatten(s.path, xf)
	var clips: Array = []
	if s.clip != null:
		for c in flatten(s.clip, out_xf * s.clip_xf):
			var cp := _clean(c[0])
			if cp.size() >= 3:
				clips.append(cp)
		if clips.is_empty():
			return
	if s.pattern != "":
		_pattern(s, subs, clips, xf)
		return
	if s.filled:
		for sub in subs:
			_fill_clipped(sub[0], clips, s.fill)
	if s.stroked:
		var w := s.width * (_scale(xf) if s.width_scales else out_scale)
		w = maxf(w, min_stroke)
		for sub in subs:
			for poly in _stroke_polys(sub[0], sub[1], w):
				_fill_clipped(poly, clips, s.stroke)


func _fill_clipped(poly: PackedVector2Array, clips: Array, col: Color) -> void:
	if clips.is_empty():
		fill(poly, col)
		return
	poly = _clean(poly)
	if poly.size() < 3:
		return
	for cp in clips:
		for piece in Geometry2D.intersect_polygons(poly, cp):
			fill(piece, col)


## The pattern styles: the shading's area (already inside its shape) gets pencil strokes
## (hatch) or halftone dots, laid out in the shape's own space so they scale with it.
func _pattern(s: RigShape, subs: Array, clips: Array, xf: Transform2D) -> void:
	var areas: Array = []
	for sub in subs:
		var poly := _clean(sub[0])
		if poly.size() < 3:
			continue
		if clips.is_empty():
			areas.append(poly)
		else:
			for cp in clips:
				areas.append_array(Geometry2D.intersect_polygons(poly, cp))
	if areas.is_empty():
		return
	var hatch := s.pattern == "hatch"
	var rot := Transform2D(deg_to_rad(40.0 if hatch else 45.0), Vector2.ZERO)
	var to_out := xf * rot              # pattern space -> output
	var to_pat := to_out.affine_inverse()
	if not geometry_patterns:
		# One fill per area; the shader draws the pattern. Positions in tiles, the tile kept at least
		# pattern_min_px output pixels across.
		var grow := maxf(1.0, pattern_min_px / maxf(TILE * _scale(to_out), 0.0001))
		var to_tiles := Transform2D(0.0, Vector2.ONE / (TILE * grow), 0.0, Vector2.ZERO) * to_pat
		var offset := Vector2(PATTERN_HATCH if hatch else PATTERN_DOTS, 0.0)
		for area in areas:
			_fill_uv(area, HATCH_COLOR if hatch else DOT_COLOR, to_tiles, offset)
		return
	for area in areas:
		# the area's bounds in pattern space, then one primitive per tile across it
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for pt in area:
			var q: Vector2 = to_pat * pt
			lo = lo.min(q)
			hi = hi.max(q)
		var x0 := floorf(lo.x / TILE)
		var x1 := floorf(hi.x / TILE)
		if hatch:
			# the SVG hatch is a 2.2-wide line on the tile's left edge, which the tile clips to 1.1
			for i in range(int(x0), int(x1) + 1):
				var x := i * TILE
				var r := PackedVector2Array([to_out * Vector2(x, lo.y), to_out * Vector2(x + 1.1, lo.y),
						to_out * Vector2(x + 1.1, hi.y), to_out * Vector2(x, hi.y)])
				for piece in Geometry2D.intersect_polygons(r, area):
					fill(piece, HATCH_COLOR)
		else:
			var y0 := floorf(lo.y / TILE)
			var y1 := floorf(hi.y / TILE)
			for j in range(int(y0), int(y1) + 1):
				for i in range(int(x0), int(x1) + 1):
					var dot := PackedVector2Array()
					var c := Vector2(i * TILE + 3.5, j * TILE + 3.5)
					for k in 8:
						dot.append(to_out * (c + Vector2.from_angle(TAU * k / 8.0) * 2.0))
					for piece in Geometry2D.intersect_polygons(dot, area):
						fill(piece, DOT_COLOR)


static func _scale(xf: Transform2D) -> float:
	return (xf.x.length() + xf.y.length()) / 2.0


# ------------------------------------------------------------ flattening

## A path's subpaths as polylines in output space: [[PackedVector2Array, closed], ...].
func flatten(path: RigPath, xf: Transform2D) -> Array:
	var c := path.cmds
	var subs: Array = []
	var cur := PackedVector2Array()
	var p := Vector2.ZERO
	var start := Vector2.ZERO
	var i := 0
	var n := c.size()
	while i < n:
		match int(c[i]):
			RigPath.MOVE:
				if cur.size() > 1:
					subs.append([cur, false])
				p = Vector2(c[i + 1], c[i + 2])
				start = p
				cur = PackedVector2Array([xf * p])
				i += 3
			RigPath.LINE:
				p = Vector2(c[i + 1], c[i + 2])
				cur.append(xf * p)
				i += 3
			RigPath.CUBIC:
				var e := Vector2(c[i + 5], c[i + 6])
				_cubic(cur, xf * p, xf * Vector2(c[i + 1], c[i + 2]), xf * Vector2(c[i + 3], c[i + 4]), xf * e)
				p = e
				i += 7
			RigPath.QUAD:
				var a := xf * p
				var b := xf * Vector2(c[i + 1], c[i + 2])
				var e := Vector2(c[i + 3], c[i + 4])
				var d := xf * e
				var k := _steps(a.distance_to(b) + b.distance_to(d))
				for st in range(1, k + 1):
					var u := float(st) / k
					cur.append(a.lerp(b, u).lerp(b.lerp(d, u), u))
				p = e
				i += 5
			RigPath.ARC:
				var e := Vector2(c[i + 6], c[i + 7])
				_arc(cur, xf, p, e, absf(c[i + 1]), absf(c[i + 2]), deg_to_rad(c[i + 3]), c[i + 4] != 0.0, c[i + 5] != 0.0)
				p = e
				i += 8
			RigPath.CLOSE:
				if cur.size() > 1:
					subs.append([cur, true])
				cur = PackedVector2Array([xf * start])
				p = start
				i += 1
			_:
				i += 1
	if cur.size() > 1:
		subs.append([cur, false])
	return subs


func _steps(len_px: float) -> int:
	return clampi(int(ceil(len_px / seg_px)), 1, 32)


func _cubic(cur: PackedVector2Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	var k := _steps(a.distance_to(b) + b.distance_to(c) + c.distance_to(d))
	for s in range(1, k + 1):
		var u := float(s) / k
		var v := 1.0 - u
		cur.append(a * (v * v * v) + b * (3.0 * v * v * u) + c * (3.0 * v * u * u) + d * (u * u * u))


## An SVG arc (endpoint form) as points: the SVG spec's centre conversion (F.6.5).
func _arc(cur: PackedVector2Array, xf: Transform2D, p0: Vector2, p1: Vector2, rx: float, ry: float,
		rot: float, large: bool, sweep: bool) -> void:
	if rx == 0.0 or ry == 0.0:
		cur.append(xf * p1)
		return
	var cs := cos(rot)
	var sn := sin(rot)
	var dx := (p0.x - p1.x) / 2.0
	var dy := (p0.y - p1.y) / 2.0
	var x1 := cs * dx + sn * dy
	var y1 := -sn * dx + cs * dy
	var lam := (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
	if lam > 1.0:
		rx *= sqrt(lam)
		ry *= sqrt(lam)
	var num := rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
	var den := rx * rx * y1 * y1 + ry * ry * x1 * x1
	var co := sqrt(maxf(0.0, num / den)) if den > 0.0 else 0.0
	if large == sweep:
		co = -co
	var cxp := co * rx * y1 / ry
	var cyp := -co * ry * x1 / rx
	var cx := cs * cxp - sn * cyp + (p0.x + p1.x) / 2.0
	var cy := sn * cxp + cs * cyp + (p0.y + p1.y) / 2.0
	var t1 := atan2((y1 - cyp) / ry, (x1 - cxp) / rx)
	var t2 := atan2((-y1 - cyp) / ry, (-x1 - cxp) / rx)
	var dt := t2 - t1
	if sweep and dt < 0.0:
		dt += TAU
	elif not sweep and dt > 0.0:
		dt -= TAU
	var k := _steps(absf(dt) * maxf(rx, ry) * _scale(xf))
	for s in range(1, k + 1):
		var a := t1 + dt * float(s) / k
		var px := cx + rx * cos(a) * cs - ry * sin(a) * sn
		var py := cy + rx * cos(a) * sn + ry * sin(a) * cs
		cur.append(xf * Vector2(px, py))


# ------------------------------------------------------------ filling and stroking

static func _clean(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in poly:
		if out.is_empty() or out[out.size() - 1].distance_squared_to(v) > 0.0004:
			out.append(v)
	if out.size() > 2 and out[0].distance_squared_to(out[out.size() - 1]) < 0.0004:
		out.remove_at(out.size() - 1)
	return out


## Fill one polygon: triangulate it and append (index order keeps the drawing order).
func fill(poly: PackedVector2Array, col: Color) -> void:
	poly = _clean(poly)
	if poly.size() < 3 or col.a <= 0.0:
		return
	var tri := Geometry2D.triangulate_polygon(poly)
	if tri.is_empty():
		# self-crossing: let the clipper untangle it into simple pieces
		for piece in Geometry2D.merge_polygons(poly, PackedVector2Array()):
			var t2 := Geometry2D.triangulate_polygon(piece)
			if t2.is_empty():
				if absf(_area(piece)) >= 1.0:   # a sliver under a pixel (a dot cut at an edge) is no loss
					failed += 1
				continue
			_append(piece, t2, col)
		return
	_append(poly, tri, col)


static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	var n := poly.size()
	for i in n:
		a += poly[i].cross(poly[(i + 1) % n])
	return a / 2.0


func _append(poly: PackedVector2Array, tri: PackedInt32Array, col: Color) -> void:
	var base := points.size()
	points.append_array(poly)
	var n := poly.size()
	var c0 := colors.size()
	colors.resize(c0 + n)
	uvs.resize(c0 + n)   # new entries are (0, 0): a plain fill
	for v in n:
		colors[c0 + v] = col
	for ix in tri:
		indices.append(base + ix)


## A pattern's area: filled, each point carrying its pattern-space position (plus the pattern's offset).
func _fill_uv(poly: PackedVector2Array, col: Color, to_tiles: Transform2D, offset: Vector2) -> void:
	poly = _clean(poly)
	if poly.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(poly)
	if tri.is_empty():
		return
	var base := points.size()
	_append(poly, tri, col)
	for v in poly.size():
		uvs[base + v] = to_tiles * poly[v] + offset


## A polyline widened into polygons with round joins and caps. A closed loop is cut into
## two overlapping halves, so neither piece has a hole.
func _stroke_polys(pts: PackedVector2Array, closed: bool, width: float) -> Array:
	var out: Array = []
	if width <= 0.0 or pts.size() < 2:
		return out
	var runs: Array = []
	if closed:
		var n := pts.size()
		var loop := pts.duplicate()
		loop.append(pts[0])
		var half := n / 2
		runs.append(loop.slice(0, half + 1))
		runs.append(loop.slice(half, n + 1))
	else:
		runs.append(pts)
	for r in runs:
		out.append_array(Geometry2D.offset_polyline(r, width / 2.0, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND))
	return out
