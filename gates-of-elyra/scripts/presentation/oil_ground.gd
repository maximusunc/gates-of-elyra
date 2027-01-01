class_name OilGround
extends Node2D
## A world painted in OILS, where the brushstrokes are the wind (Loftreach): its sky, its land and every stroke that moves over them. A world asks for it with a
## "ground" entity whose render is "oil"; WorldArt then puts this node under everything in place of its own floor.
##
## What's kept is small: a soft picture of the land's colours (ground.png), a square of cloud that repeats (sky.png), and sixteen brushstrokes. The paint is laid
## by the graphics chip as it's looked at:
##   * the strokes that stay put, over one quad each for sky and land (assets/oil_sky, oil_ground);
##   * the strokes that move, a few thousand in two drawings (assets/oil_stroke): they stream along the clouds, and gusts comb them over the grass. They're
##     spread over the view, not the world, so a bigger world costs no more;
##   * the grass hanging over an island's edge, and the flowers (oil_dab, oil_card), one drawing each.
## The sky slides past at `DEPTH` of the land's pace, so it lies far below.
##
## Entity keys: "tiles", the folder of pictures (tools/oilpaint/pack.py); "edge", the json saying where the land's picture lies, its fringe and its flowers.
##
## Cost: about ten draws. Each frame it writes the time, the view and whoever throws a shadow into the materials; nothing is redrawn. `share` lays fewer strokes.

const DEPTH := 0.28
const SKY_LAID := 0.022      # strokes to a square px of view
const GRASS_LAID := 0.046
const SPARE := 70.0          # how far past the view they're spread
const FOLK := 10

var share := 1.0: set = set_share
var _rect := Rect2()
var _mats: Dictionary = {}
var _shared: Array[ShaderMaterial] = []      # every material that knows the wind (OilThings' too)
var _sky: Slab
var _strokes: Dictionary = {}                # "sky", "grass" -> MultiMeshInstance2D
var _folk := PackedVector4Array()
var _clock := 0.0
var _birds: Birds
var _dir := ""


## One big rectangle, drawn once.
class Slab extends Node2D:
	var rect := Rect2()
	func _draw() -> void:
		draw_rect(rect, Color.WHITE)


## White birds far down over the cloud: the one thing that says how high this is. Two strokes each, twelve pictures a second like everything that's alive here.
class Birds extends Node2D:
	const AT := [[-150, 884, 1.0, 0.0], [-131, 872, 0.85, 1.1], [-165, 900, 0.7, 2.0], [-60, 986, 0.75, 0.5], [-44, 972, 0.6, 3.0], [260, 1120, 0.9, 0.9], [284, 1112, 0.7, 2.4]]
	var t := 0.0
	var _n := -1
	func _process(delta: float) -> void:
		t += delta
		if int(t * 12.0) != _n:
			_n = int(t * 12.0)
			queue_redraw()
	func _draw() -> void:
		for b: Array in AT:
			var p: float = b[3]
			var k: float = b[2] * 1.1
			var at := Vector2(b[0], b[1]) + Vector2(fposmod(t * 12.0 + p * 40.0, 420.0) - 210.0, -fposmod(t * 4.6 + p * 15.3, 161.0) + 80.0) + Vector2(3.0 * sin(t * 0.9 + p), 2.0 * sin(t * 1.3 + p))
			var flap := 0.55 + 0.45 * sin(t * 7.0 + p * 2.0) * (1.0 if sin(t * 1.1 + p) > -0.2 else 0.2)
			for side in [-1.0, 1.0]:
				var up := PackedVector2Array()
				var low := PackedVector2Array()
				for i in 7:
					var q := i / 6.0
					var c := at + Vector2(side * q * 8.0 * k, -sin(q * 2.6) * 4.2 * k * flap + q * (1.0 - flap) * 2.4 * k)
					var w := 1.25 * k * (1.0 - 0.8 * q)
					up.append(c - Vector2(0, w))
					low.append(c + Vector2(0, w * 0.5))
				low.reverse()
				draw_colored_polygon(up + low, Color(1.0, 0.992, 0.957))


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "oil"


func build(style: ArtStyle) -> void:
	show_behind_parent = true
	var cfg := style.entity("ground")
	_dir = String(cfg["tiles"])
	var edge: Dictionary = WorldData.load_json(String(cfg["edge"]))
	var r: Array = edge["rect"]
	_rect = Rect2(r[0], r[1], r[2], r[3])
	_sky = Slab.new()
	_sky.material = material_for("sky")
	_mats["sky"].set_shader_parameter("sky", load(_dir + "sky.png"))
	add_child(_sky)
	_lay("sky", 9)
	_birds = Birds.new()
	add_child(_birds)
	var lie := Slab.new()
	lie.rect = _rect
	lie.material = material_for("ground")
	_mats["ground"].set_shader_parameter("under", load(_dir + "under.png"))
	add_child(lie)
	_lay("stroke", 4)
	add_child(dabs(edge["fringe"].map(func(f: Array) -> Array:      # [where it starts, how it hangs, half as wide as, colour]
		return [f[0] + f[2] * 0.5, f[1] + f[3] * 0.5, f[2], f[3], f[4], f[5], f[6], f[7]]), 0.0, 2))
	add_child(_plant(edge["flowers"]))
	_process(0.0)


## A material of this world's: it's told the time, the gusts, and who throws a shadow. `own`: one of its own, not shared.
func material_for(sort: String, own := false) -> ShaderMaterial:
	if _mats.has(sort) and not own:
		return _mats[sort]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/oil_%s.gdshader" % sort)
	m.set_shader_parameter("ground", load(_dir + "ground.png"))
	m.set_shader_parameter("ground_rect", Vector4(_rect.position.x, _rect.position.y, _rect.size.x, _rect.size.y))
	m.set_shader_parameter("gusts", load(_dir + "gusts.png"))
	m.set_shader_parameter("way", load(_dir + "way.png"))
	if sort in ["stroke", "dab"]:
		m.set_shader_parameter("brushes", load(_dir + "brushes.png"))
	_shared.append(m)
	if not own:
		_mats[sort] = m
	return m


func _lay(sort: String, pieces: int) -> void:
	var sky := sort == "sky"
	var n := MultiMeshInstance2D.new()
	n.name = "SkyStrokes" if sky else "GrassStrokes"
	n.material = material_for("stroke", true)
	n.material.set_shader_parameter("in_sky", sky)
	if sky:
		n.material.set_shader_parameter("skyc", load(_dir + "skyc.png"))
		n.material.set_shader_parameter("flow", load(_dir + "flow.png"))
	n.multimesh = _many(strip(pieces))
	add_child(n)
	_strokes[sort] = n


func _many(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2))
	return mm


## A ribbon a stroke is laid along: from -0.5 to 0.5 both ways, in so many pieces.
static func strip(pieces: int) -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in pieces + 1:
		for y in 2:
			v.append(Vector2(float(i) / pieces - 0.5, y - 0.5))
			uv.append(Vector2(float(i) / pieces, y))
		if i < pieces:
			idx.append_array([2 * i, 2 * i + 2, 2 * i + 3, 2 * i, 2 * i + 3, 2 * i + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Strokes that belong somewhere: each [x, y of its middle, x, y along it, half as wide as, r, g, b]. `held`: 0 by its start, 0.5 by its middle.
func dabs(list: Array, held: float, pieces: int, own := false) -> MultiMeshInstance2D:
	var mm := _many(strip(pieces))
	var rng := RandomNumberGenerator.new()
	rng.seed = list.size()
	mm.instance_count = list.size()
	for i in list.size():
		var s: Array = list[i]
		var along := Vector2(s[2], s[3]) * 1.12
		mm.set_instance_transform_2d(i, Transform2D(along, along.orthogonal().normalized() * float(s[4]) * -2.3, Vector2(s[0], s[1])))
		mm.set_instance_color(i, Color(s[5], s[6], s[7]))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var n := MultiMeshInstance2D.new()
	n.multimesh = mm
	n.material = material_for("dab", true)
	n.material.set_shader_parameter("held", held)
	if not own:
		n.name = "Fringe"
	return n


func _plant(list: Array) -> MultiMeshInstance2D:
	var q := QuadMesh.new()
	q.size = Vector2(1, -1)            # (the right way up in 2D)
	var mm := _many(q)
	mm.instance_count = list.size()
	for i in list.size():
		var f: Array = list[i]
		var k := 10.0 * float(f[3])
		mm.set_instance_transform_2d(i, Transform2D(Vector2(k, 0), Vector2(0, k), Vector2(f[0], f[1])))
		mm.set_instance_custom_data(i, Color(i % 8, float(f[2]), 0, 0))
	var n := MultiMeshInstance2D.new()
	n.name = "Flowers"
	n.multimesh = mm
	n.texture = load(_dir + "flowers.png")
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.material = material_for("card", true)
	n.material.set_shader_parameter("flowers", true)
	return n


## Whoever is about: [where their feet are, how tall, half as wide as] each. They throw shadows on the grass.
func set_folk(who: Array) -> void:
	_folk.clear()
	for i in mini(who.size(), FOLK):
		_folk.append(Vector4(who[i][0].x, who[i][0].y, who[i][1], who[i][2]))


func set_share(v: float) -> void:
	share = v
	for n: MultiMeshInstance2D in _strokes.values():
		n.material.set_shader_parameter("share", v)


## How many strokes are spread over the view (the land hides some of the sky's, and the other way about).
func laid() -> int:
	return int(share * (_strokes["sky"].multimesh.instance_count + _strokes["stroke"].multimesh.instance_count))


func clock() -> float:
	return _clock


func _process(delta: float) -> void:
	_clock += delta
	var view := ViewCull.visible_world_rect(self, 0.0)
	if not view.has_area():
		view = Rect2(_rect.get_center() - Vector2(320, 180), Vector2(640, 360))
	var eye := view.get_center()
	var slide := eye * (1.0 - DEPTH)
	_sky.position = eye
	var big := Rect2(-view.size * 0.5, view.size).grow(8.0)
	if not _sky.rect.encloses(big) or _sky.rect.size.x > big.size.x * 1.5:
		_sky.rect = big.grow(20.0)
		_sky.queue_redraw()
	_birds.position = slide - Vector2(0, 850.0 * (1.0 - DEPTH))
	var folk := _folk.duplicate()
	folk.resize(FOLK)
	for m in _shared:
		m.set_shader_parameter("clock", _clock)
	for sort in ["ground", "stroke"]:
		var m: ShaderMaterial = _mats[sort] if sort == "ground" else _strokes["stroke"].material
		m.set_shader_parameter("folk", folk)
		m.set_shader_parameter("folk_n", _folk.size())
	_mats["sky"].set_shader_parameter("slide", slide)
	var room := ((view.size + Vector2.ONE * SPARE * 2.0) / 20.0).ceil() * 20.0
	for sort: String in _strokes:
		var n: MultiMeshInstance2D = _strokes[sort]
		n.material.set_shader_parameter("middle", eye)
		n.material.set_shader_parameter("slide", slide)
		n.material.set_shader_parameter("room", room)
		var want := int(room.x * room.y * (SKY_LAID if sort == "sky" else GRASS_LAID))
		if absi(want - n.multimesh.instance_count) > want / 12:
			_deal(n.multimesh, want, sort == "sky")


## Gives each stroke its random numbers, its size and its sort.
func _deal(mm: MultiMesh, n: int, sky: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 if sky else 12
	mm.instance_count = 0
	mm.instance_count = n
	for i in n:
		var u := float(i) / n
		var s := Color(46.0, 4.6, 0.0) if u < 0.30 else Color(36.0, 3.0, 0.0) if u < 0.66 else Color(26.0, 2.7, 1.0)
		if not sky:
			s = Color(20.0, 3.0, 0.0) if u < 0.26 else Color(13.0, 1.6, 0.0)
		mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(rng.randf(), rng.randf())))
		mm.set_instance_color(i, Color(s.r * rng.randf_range(0.6, 1.35) * 1.1, s.g * rng.randf_range(0.7, 1.25), s.b, 1.0))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
