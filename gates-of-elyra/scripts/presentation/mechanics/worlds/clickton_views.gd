extends RefCounted
## CLICKTON's views for its director (mechanics/worlds/clickton.gd): the model on the Lot, the Harbour Wall's set bricks
## and the little burst when a companion rebuilds itself. Each redraws only when something changes or while it animates.


## The Lot's model: one frame of its baked atlas (row 0: after k steps), and while a step goes on or comes off, that
## step's own pixels (row 1) dropping in or lifting away over the frame beneath it.
class ModelView extends Node2D:
	const DROP_S := 0.32
	const LIFT_S := 0.4
	var atlases: Array = []        # Texture2D per model
	var frames: Array = []         # Vector2i frame size per model
	var feet: Array = []           # Vector2 foot per model
	var model := 0
	var shown := 0                 # steps drawn
	var _anim := 0.0               # 0..1 through the current step's drop or lift
	var _anim_step := -1           # the step animating (1-based), or -1
	var _anim_up := false          # lifting away (true) or dropping in

	## Show `k` steps of model `m`. `animate` drops the new step in (or lifts the old one off) when k moved by one.
	func set_state(m: int, k: int, animate: bool) -> void:
		if m == model and k == shown:
			return
		if animate and m == model and absi(k - shown) == 1:
			_anim_up = k < shown
			_anim_step = maxi(k, shown)
			_anim = 0.0
			set_process(true)
		else:
			_anim_step = -1
		model = m
		shown = k
		queue_redraw()

	func animating() -> bool:
		return _anim_step >= 0

	func _ready() -> void:
		set_process(false)

	func _process(delta: float) -> void:
		_anim += delta / (LIFT_S if _anim_up else DROP_S)
		if _anim >= 1.0:
			_anim_step = -1
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		if model < 0 or model >= atlases.size() or atlases[model] == null:
			return
		var tex: Texture2D = atlases[model]
		var fs: Vector2i = frames[model]
		var foot: Vector2 = feet[model]
		var dst := Rect2(-foot.x, -foot.y, fs.x, fs.y)
		if _anim_step < 0:
			draw_texture_rect_region(tex, dst, Rect2(shown * fs.x, 0, fs.x, fs.y))
			return
		var p := clampf(_anim, 0.0, 1.0)
		var under := _anim_step - 1
		draw_texture_rect_region(tex, dst, Rect2(under * fs.x, 0, fs.x, fs.y))
		var e := 1.0 - pow(1.0 - p, 3.0)
		var off := Vector2(0, -12.0 * (1.0 - e)) if not _anim_up else Vector2(0, -14.0 * p)
		var a := e if not _anim_up else 1.0 - p
		draw_texture_rect_region(tex, Rect2(dst.position + off, dst.size), Rect2(_anim_step * fs.x, fs.y, fs.x, fs.y),
			Color(1, 1, 1, a))


## The Harbour Wall's coloured bricks: each set brick's front face over its pale slot, with a lit left edge and a seam.
class WallView extends Node2D:
	var cols := 57
	var rows := 3
	var stud := 8.0
	var course := 6.0
	var colors: Array = []         # Color per colour index
	var bricks: Dictionary = {}    # slot -> { color, by, name, set_ms }
	var mine := -1
	var _glow := 0.0               # a moment's gleam on our own brick, just set

	func _ready() -> void:
		set_process(false)

	func changed() -> void:
		queue_redraw()

	func gleam() -> void:
		_glow = 1.0
		set_process(true)

	func _process(delta: float) -> void:
		_glow = maxf(0.0, _glow - delta / 1.2)
		if _glow <= 0.0:
			set_process(false)
		queue_redraw()

	## The top-left of slot `s`'s front face, in this node's space (its origin is the wall's first brick's foot).
	func slot_rect(s: int) -> Rect2:
		var c := CkAlmanac.slot_center(s, 0.0, 0.0, cols, rows, stud, course)
		return Rect2(c.x - stud * 0.5, c.y - course * 0.5, stud, course)

	func _draw() -> void:
		for s in bricks:
			var b: Dictionary = bricks[s]
			var ci := int(b["color"])
			if ci < 0 or ci >= colors.size():
				continue
			var col: Color = colors[ci]
			var r := slot_rect(int(s))
			draw_rect(r, col)
			draw_rect(Rect2(r.position, Vector2(1, r.size.y)), col.lightened(0.16))
			draw_rect(Rect2(r.position + Vector2(r.size.x - 1, 0), Vector2(1, r.size.y)), col.darkened(0.18))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), col.darkened(0.3))
			draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col.lightened(0.12))
			if int(s) == mine and _glow > 0.0:
				draw_rect(r.grow(1.0), Color(1, 1, 0.85, 0.6 * _glow), false, 1.0)


## A companion rebuilding itself: a handful of little bricks flying out from it on their own arcs and clicking back in.
class Burst extends Node2D:
	var colors: Array = []
	var n := 14
	var seconds := 0.7
	var reach := 16.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta / maxf(0.05, seconds)
		if _t >= 1.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for i in n:
			var p := CkAlmanac.burst_offset(i, n, _t, reach)
			var c: Color = colors[i % colors.size()] if not colors.is_empty() else Color.WHITE
			draw_rect(Rect2(p + Vector2(-2, -1.5), Vector2(4, 3)), c)
			draw_rect(Rect2(p + Vector2(-2, -1.5), Vector2(4, 1)), c.lightened(0.25))
