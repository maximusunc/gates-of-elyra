class_name OilThings
extends Node2D
## What stands in a world painted in oils (OilGround): trees whose leaves are single strokes, each trembling by itself, and come away one by one when somebody
## is behind them; painted things; kites on their strings. Presentation only: what's solid is the spec's own.
##
## Its pictures are <tiles>/<name>.png, 3 texels a game px, with where each one's foot is in <name>.json and, for a tree, its moving strokes
## (tools/oilpaint/pack.py).

const PX := 3.0
const TICK := 12.0           # what's alive is painted afresh so many times a second

var _ground: OilGround
var _dir := ""
var _trees: Array[Dictionary] = []      # { at, box (its crown), leaves, card (materials), thin }
var _kites: Array[Kite] = []
var _look := 0.0


## A kite on a long string, leaning on the wind, with a tail of bows.
class Kite extends Node2D:
	var face: Texture2D
	var bow: Texture2D
	var up := Vector2(100, -170)
	var size := 1.0
	var p := 0.0
	var t := 0.0
	var _n := -1

	func at(s: float) -> Vector2:
		return up + Vector2(9.0 * sin(t * 0.9 + p) + 3.0 * sin(t * 2.1 + p * 2.0), 5.0 * sin(t * 1.3 + p * 1.7)) * s

	func _process(delta: float) -> void:
		t += delta
		var n := int(t * TICK + p)
		if n != _n:
			_n = n
			queue_redraw()

	func _draw() -> void:
		var end := at(1.0)
		var line := PackedVector2Array()
		for i in 17:
			var s := i / 16.0
			line.append(Vector2(0, -20).lerp(end, s) + Vector2(0, 16.0 * s * (1.0 - s) * 4.0 * 0.45) + Vector2(0, 0.8 * sin(t * 6.0 + s * 20.0) * s))
		draw_polyline(line, Color(0.99, 0.95, 0.84, 0.95), 0.9, true)
		var last := end + Vector2(0, 21.0 * size)
		for i in 5:
			var s := (i + 1) / 5.0
			var next := end + Vector2(-9.0 * s + 10.0 * s * sin(t * 3.1 - s * 4.0 + p), 21.0 + 42.0 * s) * size
			draw_line(last, next, Color(0.98, 0.88, 0.72), 0.8, true)
			draw_set_transform(next, sin(t * 4.0 + i * 1.3 + p) * 0.5, Vector2.ONE / PX * 0.72 * size)
			draw_texture(bow, -bow.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO)
			last = next
		draw_set_transform(end, 0.30 + 0.10 * sin(t * 1.7 + p) + 0.04 * sin(t * 5.3 + p), Vector2.ONE / PX * size)
		draw_texture(face, -face.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO)


## `data`: the spec. Its `oil` block says what stands where: things [[picture, x, y], ...], bridges [[picture, x, y, its near rope's two ends], ...], kites.
func setup(scenery: Node2D, ground: OilGround, style: ArtStyle, data: Dictionary) -> void:
	name = "OilThings"
	_ground = ground
	_dir = String(style.entity("ground")["tiles"])
	var oil: Dictionary = data["oil"]
	for b: Array in oil.get("bridges", []):
		var s := _stand(b[0], Vector2(b[1], b[2]))
		ground.add_child(s)
		_rope(scenery, s, Vector2(b[3], b[4]), Vector2(b[5], b[6]))
	for t: Array in oil.get("things", []):
		var at := Vector2(t[1], t[2])
		var about := WorldData.load_json(_dir + String(t[0]) + ".json")
		if about.has("leaves"):
			scenery.add_child(_tree(String(t[0]), at, about["leaves"]))
		else:
			scenery.add_child(_stand(t[0], at))
	var over := Node2D.new()
	over.name = "Kites"
	scenery.get_parent().add_child(over)
	scenery.get_parent().move_child(over, scenery.get_index() + 1)
	for k: Array in oil.get("kites", []):        # [x, y, which, how far over, how high, size]
		var n := Kite.new()
		n.position = Vector2(k[0], k[1])
		n.face = load(_dir + "kite_%d.png" % int(k[2]))
		n.bow = load(_dir + "bow_%d.png" % int(k[2]))
		n.up = Vector2(k[3], -k[4])
		n.size = k[5]
		n.p = _kites.size() * 1.9
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		over.add_child(n)
		_kites.append(n)


func _stand(n: String, at: Vector2) -> Sprite2D:
	var foot: Array = WorldData.load_json(_dir + n + ".json")["foot"]
	var s := Sprite2D.new()
	s.texture = load(_dir + n + ".png")
	s.centered = false
	s.offset = -Vector2(foot[0], foot[1])
	s.scale = Vector2.ONE / PX
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s


func _tree(n: String, at: Vector2, leaves: Array) -> Node2D:
	var node := Node2D.new()
	node.position = at
	var s := _stand(n, Vector2.ZERO)
	s.material = _ground.material_for("card", true)
	node.add_child(s)
	var box := Rect2(Vector2(leaves[0][0], leaves[0][1]), Vector2.ZERO)
	for l: Array in leaves:
		box = box.expand(Vector2(l[0], l[1]))
	var many := _ground.dabs(leaves, 0.5, 2, true)
	node.add_child(many)
	_trees.append({ "at": at, "box": Rect2(box.position + at, box.size).grow_individual(-8, 0, -8, 4), "leaves": many.material, "card": s.material, "thin": 0.0 })
	return node


## The rope nearest you goes over whoever is on the bridge: the same picture again, a narrow strip of it, in pieces that sort by where each one hangs.
func _rope(scenery: Node2D, from: Sprite2D, a: Vector2, b: Vector2) -> void:
	const PIECES := 7
	var size := from.texture.get_size()
	for i in PIECES:
		var p := a.lerp(b, float(i) / PIECES)
		var q := a.lerp(b, float(i + 1) / PIECES)
		var uv := PackedVector2Array([p + Vector2(0, -14), q + Vector2(0, -14), q + Vector2(0, 11), p + Vector2(0, 11)])
		var poly := Polygon2D.new()
		var foot := ((p + q) * 0.5 + from.offset) / PX + Vector2(0, 15)
		poly.position = from.position + foot
		poly.polygon = PackedVector2Array(Array(uv).map(func(v: Vector2) -> Vector2: return (v + from.offset) / PX - foot))
		poly.uv = uv
		poly.texture = from.texture
		poly.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		assert(size.x > 0)
		scenery.add_child(poly)


## `who`: where everybody's feet are. Trees thin out over whoever is behind them.
func see(who: Array, delta: float) -> void:
	for t in _trees:
		var want := 0.0
		for p: Vector2 in who:
			if p.y < t["at"].y and (t["box"] as Rect2).intersects(Rect2(p.x - 6, p.y - 30, 12, 28)):
				want = 0.90
		if is_equal_approx(t["thin"], want):
			continue
		t["thin"] = move_toward(t["thin"], want, delta * 2.0)
		t["leaves"].set_shader_parameter("thin", t["thin"])
		t["card"].set_shader_parameter("thin", minf(t["thin"] * 1.1, 1.0))
