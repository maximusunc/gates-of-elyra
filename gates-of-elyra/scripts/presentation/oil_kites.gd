class_name OilKites
extends RefCounted
## Kites and paper birds as Loftreach paints them (tools/oilpaint): pictures in white that take whatever colours they're given, and tails that are strokes. The same
## in the sky (OilAir, KiteSky) and on the kite-maker's sheet.

const DIR := "res://assets/sprites/oil/"
const PX := 3.0
const STRING := Color(0.99, 0.95, 0.84)
const MADE := 20.0           # the size the pictures were painted at (half their 32 px to a unit, and a bit for paint)

static var _index: Dictionary = {}
static var _kept: Dictionary = {}     # (what's only drawn from code has to be held on to)


static func _picture(n: String) -> Texture2D:
	if not _kept.has(n):
		_kept[n] = load(DIR + n + "@3x.png")
	return _kept[n]


static func _put(ci: CanvasItem, n: String, at: Transform2D, tint: Color) -> void:
	if _index.is_empty():
		_index = WorldData.load_json("res://data/lr_oil.json")["feet"]
	var f: Array = _index[n]
	ci.draw_set_transform_matrix(at)
	ci.draw_texture(_picture(n), -Vector2(f[0], f[1]), tint)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The string from a hand or a stake up to a kite, `loose` px of slack in it.
static func draw_line(ci: CanvasItem, from: Vector2, to: Vector2, t: float, loose: float, alpha := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		pts.append(from.lerp(to, f) + Vector2(sin(t + f * 3.0) * 3.5 * f, loose * sin(PI * f) * (1.0 - f) + 0.8 * sin(t * 6.0 + f * 20.0) * f))
	ci.draw_polyline(pts, Color(STRING, 0.9 * alpha), 0.9, true)


## A kite at `tip`, `size` px, in `look` = { shape, main, accent, tail } (shape and tail are keys), swinging with `t`.
static func draw_kite(ci: CanvasItem, tip: Vector2, size: float, look: Dictionary, t: float, alpha := 1.0) -> void:
	var main := Color(look.get("main", Color(0.94, 0.36, 0.30)) as Color, alpha)
	var accent := Color(look.get("accent", Color(1.0, 0.86, 0.52)) as Color, alpha)
	var shape := String(look.get("shape", "diamond"))
	var tilt := 0.32 + 0.14 * sin(t * 1.3) + 0.04 * sin(t * 5.3)
	var low: float = { "delta": 0.25, "swallow": 0.55, "moon": 0.85 }.get(shape, 0.95)
	_tail(ci, tip - Vector2(sin(tilt), -cos(tilt)) * size * low, size, String(look.get("tail", "bows")), main, accent, t, alpha)
	var at := Transform2D(tilt, Vector2.ONE * size / 16.0 / PX, 0.0, tip)
	_put(ci, "kite_%s_main" % shape, at, main)
	_put(ci, "kite_%s_accent" % shape, at, accent)


static func _stroke(ci: CanvasItem, pts: PackedVector2Array, c: Color, wide: float) -> void:
	ci.draw_polyline(pts, c.darkened(0.16), wide, true)
	var lit := PackedVector2Array()
	for p in pts:
		lit.append(p + Vector2(-0.22, -0.18) * wide)
	ci.draw_polyline(lit, c.lightened(0.22), wide * 0.42, true)


static func _tail(ci: CanvasItem, base: Vector2, size: float, tail: String, main: Color, accent: Color, t: float, alpha: float) -> void:
	match tail:
		"ribbon", "streamers":
			var two := tail == "streamers"
			for side: float in ([-1.0, 1.0] if two else [0.0]):
				var pts := PackedVector2Array()
				for i in 12:
					var f := i / 11.0
					pts.append(base + Vector2(side * f * size * 0.5 - f * size * 0.3 + sin(t * 1.9 - f * 4.5 + side) * (1.5 + 4.5 * f), f * size * (2.0 if two else 2.5)))
				_stroke(ci, pts, main if side < 0.0 else accent, 1.9 if two else 3.0)
		"tassel":
			var end := base + Vector2(sin(t * 1.4) * 4.0, size * 1.4)
			ci.draw_line(base, end, Color(STRING, 0.8 * alpha), 0.8, true)
			for k in 5:
				var a := -0.6 + k * 0.3 + sin(t * 2.2 + k) * 0.15
				_stroke(ci, PackedVector2Array([end, end + Vector2(sin(a), cos(a)) * 7.0]), accent if k % 2 else main, 1.7)
		_:
			var n := 1 + int(size / 3.5)
			var last := base
			for i in n:
				var s := (i + 1.0) / n
				var next := base + Vector2(-9.0 * s + 9.0 * s * sin(t * 2.9 - s * 4.0), 6.5 * (i + 1))
				ci.draw_line(last, next, Color(STRING, 0.8 * alpha), 0.8, true)
				_put(ci, "bow", Transform2D(sin(t * 3.7 + i * 1.3) * 0.5, Vector2.ONE * (0.6 + size * 0.018) / PX, 0.0, next), accent if i % 2 else main)
				last = next


## A kite nobody has let out, lying by its stake with its tail in the grass.
static func draw_folded(ci: CanvasItem, at: Vector2, size: float, main: Color, accent: Color) -> void:
	var lie := Transform2D(Vector2(0.50, 0.13), Vector2(-0.34, 0.30), at + Vector2(12, 7))
	var pts := PackedVector2Array()
	for i in 9:
		pts.append(at + Vector2(6.0 - i * 2.2, 11.0 + 1.8 * sin(i * 1.3)))
	_stroke(ci, pts, accent, 1.3)
	for part: Array in [["main", main], ["accent", accent]]:
		_put(ci, "kite_diamond_" + part[0], lie.scaled_local(Vector2.ONE * size / 14.0 / PX), part[1])


## A paper bird at `p`, facing `look`, its wings at `flap` (0..1), folded from `paper`.
static func draw_paper_bird(ci: CanvasItem, p: Vector2, look: Vector2, flap: float, paper: Color, big: float, alpha: float) -> void:
	var f := look.normalized() if look.length() > 0.01 else Vector2.RIGHT
	var left := f.x < -0.05
	var nose := clampf(f.y, -0.6, 0.6) * 0.7
	_put(ci, "paper_%d" % clampi(roundi(flap * 2.0), 0, 2), Transform2D(-nose if left else nose, Vector2(-1 if left else 1, 1) * big * 0.42 / PX, 0.0, p), Color(paper, alpha))


## A butterfly, its wings `open` (0..1), dyed `c`.
static func draw_fly(ci: CanvasItem, p: Vector2, open: float, c: Color) -> void:
	var tex := _picture("butterfly")
	var cell := Vector2.ONE * tex.get_height()
	ci.draw_set_transform(p, 0.25 * sin(p.y), Vector2.ONE * 1.2 / PX)
	ci.draw_texture_rect_region(tex, Rect2(-cell * 0.5, cell), Rect2(Vector2(cell.x * clampi(int((1.0 - open) * 3.0), 0, 2), 0), cell), c)
	ci.draw_set_transform(Vector2.ZERO)
