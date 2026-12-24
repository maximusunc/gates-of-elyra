class_name ScentTrail
extends Node2D
## The scent somebody leaves behind them, as an ant would know it (Thimblewick): a low, drifting ribbon of their colour along the way
## they walked, thinning until it's gone. One node draws everyone's, soft puffs run together, in the perspective view. Pure presentation.

const STEP := 9.0          # px walked between one breath of it and the next
const KEEP := 46           # ...and how many are kept
const LASTS := 9.0         # seconds

var view: PerspectiveView = null
var _trails: Dictionary = {}     # instance id -> { node, color, points: [[pos, born], ...] }
var _t := 0.0
var _puff: GradientTexture2D = null


func _ready() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
	_puff = GradientTexture2D.new()
	_puff.gradient = g
	_puff.width = 64
	_puff.height = 64
	_puff.fill = GradientTexture2D.FILL_RADIAL
	_puff.fill_from = Vector2(0.5, 0.5)
	_puff.fill_to = Vector2(1.0, 0.5)


func follow(node: Node2D, color: Color) -> void:
	_trails[node.get_instance_id()] = { "node": node, "color": color, "points": [] }


func _process(delta: float) -> void:
	_t += delta
	var any := false
	for id in _trails.keys():
		var tr: Dictionary = _trails[id]
		if not is_instance_valid(tr["node"]):
			_trails.erase(id)
			continue
		var pts: Array = tr["points"]
		var at: Vector2 = (tr["node"] as Node2D).global_position
		if pts.is_empty() or at.distance_to(pts[-1][0]) > STEP:
			pts.append([at, _t])
		while pts.size() > KEEP or (not pts.is_empty() and _t - float(pts[0][1]) > LASTS):
			pts.pop_front()
		any = any or pts.size() > 1
	visible = any
	if any:
		queue_redraw()


func _draw() -> void:
	if view == null or not view.is_on():
		return
	var mid := get_viewport_rect().size * 0.5
	var zoom := view.zoom()
	for tr in _trails.values():
		var pts: Array = tr["points"]
		if pts.size() < 2:
			continue
		var c: Color = tr["color"]
		var side := view.proj.right()
		for i in pts.size():
			var age := (_t - float(pts[i][1])) / LASTS
			var at: Vector2 = pts[i][0] + side * sin(i * 0.45 + _t * 0.6) * (3.0 + 12.0 * age)
			var p := view.proj.project3(at, 7.0 + 5.0 * sin(i * 0.62 + _t * 0.8) + age * 16.0)
			if p.z <= 0.0 or p.z > 3.4:
				continue
			var a := pow(1.0 - age, 1.3) * minf(1.0, age * 16.0) * clampf(3.4 - p.z, 0.0, 1.0) * 0.40
			var r := (9.0 + 15.0 * age) * p.z * zoom
			draw_texture_rect(_puff, Rect2(mid + Vector2(p.x, p.y) * zoom - Vector2(r, r * 0.8), Vector2(r, r * 0.8) * 2.0), false, Color(c, a))
