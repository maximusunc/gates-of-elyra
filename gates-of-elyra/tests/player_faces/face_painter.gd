class_name FacePainter
extends RefCounted
## Turns a face's drawing (a FaceCanvas) into ONE triangle list, in drawing order: curves flattened to short segments, what's
## inside a shape clipped to it, lines widened into polygons with round joins and caps.
##
## Draw the result with RenderingServer.canvas_item_add_triangle_array(item, indices, points, colors).

var points := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var seg_px := 2.0         # curves become segments about this long, in output pixels
var failed := 0           # polygons the triangulator refused (should stay 0)


## Add every shape of a drawing. out_xf maps the canvas to output pixels.
func paint(canvas: FaceCanvas, out_xf: Transform2D) -> void:
	var out_scale := _scale(out_xf)
	for s in canvas.shapes:
		var clips: Array = []
		if s.clip != null:
			for c in flatten(s.clip, out_xf * s.clip_xf):
				clips.append(_clean(c[0]))
		for sub in flatten(s.path, out_xf * s.xf):
			if s.filled:
				_fill_clipped(sub[0], clips, s.fill)
			if s.stroked:
				for poly in _stroke_polys(sub[0], sub[1], s.width * out_scale):
					_fill_clipped(poly, clips, s.stroke)


func _fill_clipped(poly: PackedVector2Array, clips: Array, col: Color) -> void:
	if clips.is_empty():
		fill(poly, col)
		return
	for cp in clips:
		for piece in Geometry2D.intersect_polygons(_clean(poly), cp):
			fill(piece, col)


static func _scale(xf: Transform2D) -> float:
	return (xf.x.length() + xf.y.length()) / 2.0


# ------------------------------------------------------------ flattening

## A path's subpaths as polylines in output space: [[PackedVector2Array, closed], ...].
func flatten(path: FacePath, xf: Transform2D) -> Array:
	var c := path.cmds
	var subs: Array = []
	var cur := PackedVector2Array()
	var p := Vector2.ZERO
	var start := Vector2.ZERO
	var i := 0
	var n := c.size()
	while i < n:
		match int(c[i]):
			FacePath.MOVE:
				if cur.size() > 1:
					subs.append([cur, false])
				p = Vector2(c[i + 1], c[i + 2])
				start = p
				cur = PackedVector2Array([xf * p])
				i += 3
			FacePath.LINE:
				p = Vector2(c[i + 1], c[i + 2])
				cur.append(xf * p)
				i += 3
			FacePath.CUBIC:
				var e := Vector2(c[i + 5], c[i + 6])
				_cubic(cur, xf * p, xf * Vector2(c[i + 1], c[i + 2]), xf * Vector2(c[i + 3], c[i + 4]), xf * e)
				p = e
				i += 7
			FacePath.QUAD:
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
			FacePath.ARC:
				var e := Vector2(c[i + 6], c[i + 7])
				_arc(cur, xf, p, e, absf(c[i + 1]), absf(c[i + 2]), deg_to_rad(c[i + 3]), c[i + 4] != 0.0, c[i + 5] != 0.0)
				p = e
				i += 8
			FacePath.CLOSE:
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
	for v in n:
		colors[c0 + v] = col
	for ix in tri:
		indices.append(base + ix)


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
