class_name OilGround
extends Node2D
## A world painted in OILS, where the brushstrokes are the wind (Loftreach): its sky, its land and every stroke that moves over them. A world asks for it with a
## "ground" entity whose render is "oil"; WorldArt then puts this node under everything in place of its own floor.
##
## What's kept is small: a soft picture of the land's colours (ground.png), a square of cloud that repeats (sky.png), and sixteen brushstrokes. The paint is laid
## by the graphics chip as it's looked at:
##   * the strokes that stay put, over one quad each for sky and land (assets/oil_sky, oil_ground);
##   * the strokes that move, thousands in two drawings (assets/oil_stroke): they stream along the clouds, and gusts comb them over the grass. They're spread
##     over the view, not the world, so a bigger world costs no more; seen from high up there are no more of them, only bigger ones;
##   * the grass hanging over an island's edge, and the flowers (oil_dab, oil_card), a drawing each for every stretch of land.
## The sky slides past at `DEPTH` of the land's pace, so it lies far below.
##
## Entity keys: "tiles", the folder of pictures, and "index", the json that says how they fit (both from tools/oilpaint/install.py).
##
## Cost: about ten draws. A stroke works itself out from nothing but its number, so nothing is ever dealt out again, and the shaders keep their own time: a frame
## writes only the view and whoever throws a shadow. `share` lays fewer strokes, and `_keep_pace` turns it down by itself where a device can't keep up.

const PX := 3.0             # texels a game px, in everything that stands
const DEPTH := 0.28
const SKY_LAID := 0.022      # strokes to a square px of view
const GRASS_LAID := 0.046
const SKY_MOST := 9600       # and never more than this: past it they're laid bigger instead
const GRASS_MOST := 20000
const SPARE := 70.0          # how far past the view they're spread
const FOLK := 10
const LEAN := -0.3693        # the way the wind has brushed everything, in radians

var share := 1.0: set = set_share
var index: Dictionary = {}
var drift := Vector2.ZERO                    # how far the whole sea of cloud has gone by
var _rect := Rect2()
var _mats: Dictionary = {}
var _all: Array[ShaderMaterial] = []         # every material that knows the wind (OilLoft's too)
var _sky: Slab
var _far: Sprite2D = null                    # the country under the clouds, while they're open
var _strokes: Dictionary = {}                # "sky", "grass" -> MultiMeshInstance2D
var _dabs: Node = null                       # every stroke that belongs to a place, by name (dabs.scn)
var _folk := PackedVector4Array()
var _birds: Birds
var _dir := ""
var _kept: Dictionary = {}
var _room := Vector2.ZERO
var _was := Vector2.ZERO
var _still := 0.0
var _fresh := 1.0                            # the moving strokes are wiped while the view opens out, and laid again when it holds still
var _slow := 0.0
var _last := 0
var _since := 0.0
var _count := 0
var _watching := false


## One big rectangle, drawn once.
class Slab extends Node2D:
	var rect := Rect2()
	func _draw() -> void:
		draw_rect(rect, Color.WHITE)


## White birds far down over the cloud: the one thing that says how high this is. Two strokes each, twelve pictures a second like everything that's alive here.
class Birds extends Node2D:
	const AT := [[-150, 34, 1.0, 0.0], [-131, 22, 0.85, 1.1], [-165, 50, 0.7, 2.0], [-60, 136, 0.75, 0.5], [-44, 122, 0.6, 3.0], [260, 270, 0.9, 0.9], [284, 262, 0.7, 2.4],
		[520, -190, 0.9, 1.7], [541, -178, 0.7, 0.3]]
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


## One of its pictures, stood at `at` by its foot.
func stand(n: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = n
	s.texture = picture(n)
	s.centered = false
	s.offset = -foot(n)
	s.scale = Vector2.ONE / PX
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "oil"


func build(style: ArtStyle) -> void:
	show_behind_parent = true
	var cfg := style.entity("ground")
	_dir = String(cfg["tiles"])
	index = WorldData.load_json(String(cfg["index"]))
	var r: Array = index["rect"]
	_rect = Rect2(r[0], r[1], r[2], r[3])
	_dabs = (load(_dir + "dabs.scn") as PackedScene).instantiate()
	_sky = Slab.new()
	_sky.material = material_for("sky")
	_mats["sky"].set_shader_parameter("sky", load(_dir + "sky.png"))
	add_child(_sky)
	_lay("sky", 6)
	_birds = Birds.new()
	add_child(_birds)
	var lie := Slab.new()
	lie.rect = _rect
	lie.material = material_for("ground")
	_mats["ground"].set_shader_parameter("under", load(_dir + "under.png"))
	add_child(lie)
	_lay("stroke", 3)
	for sort in ["fringe", "flowers"]:
		for n: MultiMeshInstance2D in _dabs.get_children():
			if String(n.name).begins_with(sort):
				_dabs.remove_child(n)
				n.owner = null
				n.material = material_for("dab" if sort == "fringe" else "flower")
				if sort == "flowers":
					n.texture = load(_dir + "flowers.png")
					n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				add_child(n)
	_watching = DisplayServer.get_name() != "headless" and not "--fixed-fps" in OS.get_cmdline_args()
	_process(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_dabs):
		_dabs.free()


## Where the pictures are kept.
func folder() -> String:
	return _dir


func picture(n: String) -> Texture2D:
	if not _kept.has(n):
		_kept[n] = load(_dir + n + ("@2x.png" if n.begins_with("bridge_") else "@3x.png"))     # (something drawn from code doesn't hold on to its picture)
	return _kept[n]


## Where a picture's foot is, in its own texels.
func foot(n: String) -> Vector2:
	var f: Array = index["feet"][n]
	return Vector2(f[0], f[1])


## The strokes of a tree's leaves that move, laid over its picture (null: it has none).
func leaves(n: String) -> MultiMesh:
	var m := _dabs.get_node_or_null("leaves_" + n) as MultiMeshInstance2D
	return m.multimesh if m != null else null


## A material of this world's: it knows the gusts and the land. `own`: one of its own, not shared.
func material_for(sort: String, own := false) -> ShaderMaterial:
	if _mats.has(sort) and not own:
		return _mats[sort]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/oil_%s.gdshader" % { "leaves": "dab", "flower": "card", "flag": "card", "grass": "stroke" }.get(sort, sort))
	m.set_shader_parameter("ground", load(_dir + "ground.png"))
	m.set_shader_parameter("ground_rect", Vector4(_rect.position.x, _rect.position.y, _rect.size.x, _rect.size.y))
	m.set_shader_parameter("gusts", load(_dir + "gusts.png"))
	m.set_shader_parameter("way", load(_dir + "way.png"))
	if sort in ["stroke", "dab", "leaves"]:
		m.set_shader_parameter("brushes", load(_dir + "brushes.png"))
	match sort:
		"dab":
			m.set_shader_parameter("held", 0.0)
		"flower":
			m.set_shader_parameter("sort", 1)
		"flag":
			m.set_shader_parameter("sort", 2)
	_all.append(m)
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
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.mesh = strip(pieces)
	mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2))
	mm.instance_count = SKY_MOST if sky else GRASS_MOST
	mm.visible_instance_count = 1
	n.multimesh = mm
	add_child(n)
	_strokes[sort] = n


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


## Whoever is about: [where their feet are, how tall, half as wide as] each. They throw shadows on the grass.
func set_folk(who: Array) -> void:
	_folk.clear()
	for i in mini(who.size(), FOLK):
		_folk.append(Vector4(who[i][0].x, who[i][0].y, who[i][1], who[i][2]))


## The wind turns (one day in six): the gusts run its way, and the grass leans with them as far as grass can.
func set_wind(d: Vector2) -> void:
	var to := d.normalized()
	var lean := wrapf(to.angle() - LEAN, -PI * 0.5, PI * 0.5) + LEAN       # (a stroke has no head or tail)
	for m in _all:
		m.set_shader_parameter("wind", to)
		m.set_shader_parameter("lean", lean)


## The clouds part: `tex`, the country far below, at `at`, seen through a gap `radius` across, `amount` open.
func part(tex: Texture2D, at: Vector2, radius: float, amount: float) -> void:
	if _far != null and amount <= 0.0:                # (a big picture: it's held only while it's seen)
		_far.queue_free()
		_far = null
	if _far == null:
		if amount <= 0.0 or tex == null:
			return
		_far = Sprite2D.new()
		_far.texture = tex
		_far.scale = Vector2.ONE * HiArt.scale_of(tex.resource_path)
		_far.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_far.material = material_for("far")
		add_child(_far)
		move_child(_far, _sky.get_index() + 1)
	_far.visible = amount > 0.01
	_far.position = at
	var gap := Vector4(at.x, at.y, radius, amount)
	_mats["far"].set_shader_parameter("gap", gap)
	_strokes["sky"].material.set_shader_parameter("gap", gap)


func set_share(v: float) -> void:
	share = clampf(v, 0.2, 1.0)
	_room = Vector2.ZERO


## How many strokes are spread over the view (the land hides some of the sky's, and the other way about).
func laid() -> int:
	return _strokes["sky"].multimesh.visible_instance_count + _strokes["stroke"].multimesh.visible_instance_count


func _process(delta: float) -> void:
	var view := ViewCull.visible_world_rect(self, 0.0)
	if not view.has_area():
		view = Rect2(_rect.get_center() - Vector2(320, 180), Vector2(640, 360))
	var eye := view.get_center()
	var slide := eye * (1.0 - DEPTH) + drift
	_sky.position = eye
	var big := Rect2(-view.size * 0.5, view.size).grow(8.0)
	if not _sky.rect.encloses(big) or _sky.rect.size.x > big.size.x * 1.5:
		_sky.rect = big.grow(20.0)
		_sky.queue_redraw()
	var flock := Vector2(1900, 1250)                   # (they're wherever you look, sooner or later)
	_birds.position = ((eye * DEPTH) / flock).round() * flock + eye * (1.0 - DEPTH)
	_mats["sky"].set_shader_parameter("slide", slide)
	for sort: String in _strokes:
		_strokes[sort].material.set_shader_parameter("middle", eye)
	_strokes["sky"].material.set_shader_parameter("slide", slide)
	_shade(_mats["ground"])
	_shade(_strokes["stroke"].material)
	_spread(view.size, delta)
	if _watching:
		_keep_pace()


func _shade(m: ShaderMaterial) -> void:
	if not _folk.is_empty():
		var folk := _folk.duplicate()
		folk.resize(FOLK)
		m.set_shader_parameter("folk", folk)
	m.set_shader_parameter("folk_n", _folk.size())


## Spreads the moving strokes over a view this big. It's only done again when the view has outgrown them (the bird going up) or shrunk well inside them: they are
## wiped while it changes, leaving the paint beneath, and laid again once it holds still.
func _spread(size: Vector2, delta: float) -> void:
	_still = _still + delta if size.is_equal_approx(_was) else 0.0
	_was = size
	var fits := _room.x > 0.0 and size.x + 40.0 <= _room.x and size.y + 40.0 <= _room.y and _room.x * _room.y < (size.x + SPARE * 2.0) * (size.y + SPARE * 2.0) * 1.7
	var fresh := move_toward(_fresh, 1.0 if fits else 0.0, delta * 5.0)
	if not fits and (_room == Vector2.ZERO or (fresh <= 0.0 and _still > 0.1)):
		_room = ((size + Vector2.ONE * SPARE * 2.0) / 20.0).ceil() * 20.0
		for sort: String in _strokes:
			var sky := sort == "sky"
			var want := _room.x * _room.y * (SKY_LAID if sky else GRASS_LAID)
			var most := float(SKY_MOST if sky else GRASS_MOST)
			var n := maxi(1, int(minf(want, most) * share))
			var s: MultiMeshInstance2D = _strokes[sort]
			s.multimesh.visible_instance_count = n
			s.material.set_shader_parameter("laid", float(n))
			s.material.set_shader_parameter("room", _room)
			s.material.set_shader_parameter("grow", sqrt(maxf(1.0, want / most)) * lerpf(1.25, 1.0, share))
	if fresh != _fresh:
		_fresh = fresh
		for s: MultiMeshInstance2D in _strokes.values():
			s.material.set_shader_parameter("fresh", fresh)
			s.visible = fresh > 0.0


## A phone that can't keep up is given fewer, slightly bigger strokes, a step at a time, and is left at that. It's judged by the frames themselves, two seconds at a
## go, once the world has settled.
func _keep_pace() -> void:
	var now := Time.get_ticks_usec()
	var took := (now - _last) / 1e6
	_last = now
	if took > 0.25:                                  # (a hitch, a tab asleep: says nothing about the paint)
		_since = 0.0
		_count = 0
		return
	_slow += took
	if _slow < 4.0:
		return
	_since += took
	_count += 1
	if _since < 2.0:
		return
	if _count / _since < 56.0 and share > 0.45:
		share = share - 0.14
	_since = 0.0
	_count = 0
