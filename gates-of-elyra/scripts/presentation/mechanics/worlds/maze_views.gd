extends RefCounted
## The Hedge Maze's own views (docs/worlds/maze.md), used by its director (maze.gd). Each draws only when what it shows
## changes: nothing here redraws every frame.


## THE TWINE: every strand of garden twine lying in the maze, each person's in their own colour, laid on the ground
## under everyone. Its points come from the server; the last two minutes of a point's life it fades.
class TwineView extends Node2D:
	const FADE_MS := 120000.0
	var colors: Array = []
	var rope: Texture2D = null       # a length of twine that repeats along x (an embroidered maze); none: plain lines
	var _points: Dictionary = {}     # "<by>:<seq>" -> { by, seq, x, y, b, c, until }
	var _strands: Array = []         # [{ pts: PackedVector2Array, alphas: PackedFloat32Array, color }]
	var _ends: Array = []            # [{ pos, color }]: the newest end of each person's twine
	var _thick := 1.0

	func add_point(p: Dictionary, now_ms: int) -> void:
		var key := "%s:%d" % [String(p.get("by", "")), int(p.get("seq", 0))]
		_points[key] = { "by": String(p.get("by", "")), "seq": int(p.get("seq", 0)), "x": float(p.get("x", 0)),
			"y": float(p.get("y", 0)), "b": bool(p.get("b", false)), "c": int(p.get("c", 0)),
			"until": now_ms + int(p.get("left_ms", 0)) }

	## Line width multiplier (the Mount's risen view thickens the twine so it still reads from above). Redraws only
	## when it changes by a visible amount.
	func set_thickness(t: float) -> void:
		if absf(t - _thick) < 0.08 and not (t == 1.0 and _thick != 1.0):
			return
		_thick = t
		queue_redraw()

	func clear_points() -> void:
		_points.clear()

	func point_count() -> int:
		return _points.size()

	## Drop what's been gathered up; true if anything is fading or went (so it's worth a redraw).
	func prune(now_ms: int) -> bool:
		var changed := false
		for k in _points.keys():
			var left: int = int(_points[k]["until"]) - now_ms
			if left <= 0:
				_points.erase(k)
				changed = true
			elif left < FADE_MS:
				changed = true
		return changed

	## Every point, for the companion's nose and the strands: [{ by, seq, x, y, b }].
	func points() -> Array:
		return _points.values()

	## Each person's newest point: { by: Vector2 }.
	func newest() -> Dictionary:
		var best: Dictionary = {}
		for p in _points.values():
			var by: String = p["by"]
			if not best.has(by) or int(p["seq"]) > int(best[by]["seq"]):
				best[by] = p
		var out := {}
		for by in best:
			out[by] = Vector2(float(best[by]["x"]), float(best[by]["y"]))
		return out

	func rebuild(now_ms: int) -> void:
		_strands.clear()
		_ends.clear()
		var runs := MzMaze.runs(_points.values())
		for who in runs:
			var color := Color(0.86, 0.72, 0.48)
			var last := Vector2.ZERO
			for run in runs[who]:
				var pts := PackedVector2Array()
				var alphas := PackedFloat32Array()
				for p in run:
					pts.append(Vector2(float(p["x"]), float(p["y"])))
					alphas.append(clampf(float(int(p["until"]) - now_ms) / FADE_MS, 0.0, 1.0))
					var ci := int(p["c"])
					if ci >= 0 and ci < colors.size():
						var c: Array = colors[ci]
						color = Color(float(c[0]), float(c[1]), float(c[2]))
				_strands.append({ "pts": pts, "alphas": alphas, "color": color })
				last = pts[pts.size() - 1]
			_ends.append({ "pos": last, "color": color })
		queue_redraw()

	func _draw() -> void:
		var shadow := Color(0.05, 0.08, 0.04, 0.35)
		for s in _strands:
			var pts: PackedVector2Array = s["pts"]
			var alphas: PackedFloat32Array = s["alphas"]
			var col: Color = s["color"]
			if rope != null:
				_lay_rope(pts, alphas, col)
				continue
			if pts.size() == 1:
				draw_circle(pts[0], 1.6 * _thick, Color(col, alphas[0]))
				continue
			for j in range(1, pts.size()):
				var a := minf(alphas[j - 1], alphas[j])
				if a <= 0.01:
					continue
				var p0 := pts[j - 1]
				var p1 := pts[j]
				# a little slack in the twine: it sags off the straight line between two points
				var mid := (p0 + p1) * 0.5 + (p1 - p0).orthogonal().normalized() * (1.5 if j % 2 == 0 else -1.5)
				draw_polyline(PackedVector2Array([p0 + Vector2(1, 1), mid + Vector2(1, 1), p1 + Vector2(1, 1)]), Color(shadow, shadow.a * a), 1.6 * _thick)
				draw_polyline(PackedVector2Array([p0, mid, p1]), Color(col, a), 1.4 * _thick)
		for e in _ends:
			var c: Color = e["color"]
			var p: Vector2 = e["pos"]
			if rope != null:
				var loop := PackedVector2Array()
				for i in 13:
					loop.append(p + Vector2(0, -3) + Vector2.from_angle(PI * 0.5 + TAU * i / 12.0) * Vector2(4.2, 3.0))
				loop.append(p + Vector2(5, 3))
				var full := PackedFloat32Array()
				full.resize(loop.size())
				full.fill(1.0)
				_lay_rope(loop, full, c)
				continue
			# the loose end: a little loop of twine
			draw_arc(p + Vector2(0, -1), 2.4 * _thick, 0.0, TAU, 10, c, 1.2 * _thick)
			draw_line(p + Vector2(1.5, 1) * _thick, p + Vector2(4, 4) * _thick, c, 1.2 * _thick)


	## A strand laid as real twine: the rope's picture along it, over its own shadow, held down here and there by a stitch.
	func _lay_rope(pts: PackedVector2Array, alphas: PackedFloat32Array, col: Color) -> void:
		var smooth := PackedVector2Array()
		var fade := PackedFloat32Array()
		for i in range(pts.size() - 1):
			var a := pts[maxi(0, i - 1)]
			var d := pts[mini(pts.size() - 1, i + 2)]
			for k in 4:
				smooth.append(pts[i].cubic_interpolate(pts[i + 1], a, d, k / 4.0))
				fade.append(lerpf(alphas[i], alphas[i + 1], k / 4.0))
		smooth.append(pts[pts.size() - 1])
		fade.append(alphas[pts.size() - 1])
		if smooth.size() < 2:
			return
		var half := 1.55 * _thick
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var along := PackedFloat32Array()
		var run := 0.0
		for i in smooth.size():
			var t := (smooth[mini(i + 1, smooth.size() - 1)] - smooth[maxi(i - 1, 0)]).normalized()
			if i > 0:
				run += smooth[i].distance_to(smooth[i - 1])
			left.append(smooth[i] + t.orthogonal() * half)
			right.append(smooth[i] - t.orthogonal() * half)
			along.append(run / (8.0 * _thick))
		for layer in 2:
			var off := Vector2(1.1, 1.5) if layer == 0 else Vector2.ZERO
			var tint := Color(0.03, 0.05, 0.07, 0.5) if layer == 0 else Color(minf(1.0, col.r * 1.25), minf(1.0, col.g * 1.25), minf(1.0, col.b * 1.25))
			for i in range(1, smooth.size()):
				var a0 := Color(tint, tint.a * fade[i - 1])
				var a1 := Color(tint, tint.a * fade[i])
				draw_primitive(PackedVector2Array([left[i - 1] + off, left[i] + off, right[i] + off, right[i - 1] + off]), PackedColorArray([a0, a1, a1, a0]),
					PackedVector2Array([Vector2(along[i - 1], 0), Vector2(along[i], 0), Vector2(along[i], 1), Vector2(along[i - 1], 1)]), rope)
		for i in range(3, smooth.size() - 2 if pts.size() != 14 else 0, 5):
			var t := (smooth[i + 1] - smooth[i - 1]).normalized()
			draw_line(left[i] + t * 0.6, right[i] - t * 0.6, Color(0.97, 0.90, 0.72, fade[i]), 0.8 * _thick, true)


## A dead end's TOPIARY: one frame of the atlas (shape x stage), standing in the Scenery so you walk round it.
class TopiaryView extends Sprite2D:
	const FW := 48
	const FH := 60
	const SHAPES := ["block", "cat", "fox", "rabbit", "bird", "wolf"]
	var shape := "block"
	var stage := 2
	var _k := 1              # texels of the picture a game px

	func setup(tex: Texture2D) -> void:
		texture = tex
		centered = false
		region_enabled = true
		offset = Vector2(-24, -56 + 8)
		_k = roundi(1.0 / HiArt.scale_of(tex.resource_path))
		offset *= _k
		HiArt.fit(self)
		show_as(-1, "block")

	## stage: MzMaze.Stage (-1 overgrown: the block).
	func show_as(st: int, sh: String) -> void:
		shape = sh if st >= 0 else "block"
		stage = 2 if st < 0 else st
		var col := maxi(0, SHAPES.find(shape))
		region_rect = Rect2(col * FW * _k, stage * FH * _k, FW * _k, FH * _k)


## THE HEDGE'S WEEK: what grows out of the hedge tops, for one patch of the maze (the maze is cut into patches so the
## renderer can leave the ones off screen alone). Redrawn only when the week turns.
class BloomPatch extends Node2D:
	var tex: Texture2D
	var spots: Array = []    # [{ pos, seed }]
	var _stage := 0
	var shown := 0

	func set_stage(st: int) -> void:
		_stage = st
		queue_redraw()

	func _draw() -> void:
		shown = 0
		if tex == null:
			return
		for s in spots:
			var fr := MzMaze.sprig_frame(int(s["seed"]), _stage)
			if fr < 0:
				continue
			shown += 1
			var p: Vector2 = s["pos"]
			draw_texture_rect_region(tex, Rect2(p - Vector2(5, 9), Vector2(10, 10)), Rect2(fr * 10, 0, 10, 10))
