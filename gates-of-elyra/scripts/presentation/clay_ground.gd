class_name ClayGround
extends Node2D
## The ground of a world in MODELLING CLAY (the Riverbank): thumbed dabs of it for grass, path and sand, one baked picture (floor.png) with everybody's shadow
## already on it; and a river of rolled clay ropes, which is the moving part. A world asks for it with a "ground" entity whose render is "clay"; WorldArt then puts
## this node under everything in place of its own floor.
##
## The river is ONE quad and one shader (assets/clay_river.gdshader). Nine ropes were photographed straight (ropes.png); for each spot the shader works out which
## rope lies there, where along it, and how much of it has gone by, so nothing is made or moved on our side. How the ropes bend round the rocks doesn't change,
## so that is worked out once, into a small map (`_bends`). The brook is a strip of ropes laid along its path.
##
## It also counts the pictures (StopMotion): 12 a second for whoever is alive, 6 for the river and the leaves. Only then are the shaders told anything.
##
## Entity keys: "tiles", the folder of pictures; "floor" [x, y, w, h], where the floor's picture goes; "rocks" [[x, y, r], ...]; "brook" [[x, y], ...].
## Cost: a quad for the river (two looks at a picture a dot), one for the floor, and a small map of footprints. Pure presentation.

const TEXEL := 2.0           # the map of the ropes' bends
const PX := 3.0              # texels a game px, in everything that stands
const FIRST := 34.0          # the first rope's middle, and how far down they go
const SHADES := 64

var poses := StopMotion.POSES      # a second (the trial page can ask for smooth ones, to compare)
var _mats: Dictionary = {}
var _rocks: Array = []
var _t := 0.0
var _said := -1
var _flown := -1.0
var _shades: MultiMesh


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "clay"


## Where the land ends and the river begins.
static func bank(x: float) -> float:
	return 31.0 + 4.0 * sin(x * 0.021) + 2.5 * sin(x * 0.053 + 1.0)


## Where the rope that lies `b` down the river has got to at `x`: they wander, and part round the rocks.
static func rope(x: float, b: float, rocks: Array) -> float:
	var y := b + 3.0 * sin(x * 0.020 + b * 0.05) + 1.6 * sin(x * 0.047 - b * 0.11)
	for r: Array in rocks:
		if float(r[1]) <= 28.0:
			continue
		var o: float = y - float(r[1]) - 4.0
		y = float(r[1]) + 4.0 + (1.0 if o >= 0.0 else -1.0) * sqrt(o * o + _parting(x, r))
	return maxf(y, bank(x) + 3.0 + (b - FIRST) * 0.25)


static func _parting(x: float, r: Array) -> float:
	var wide := float(r[2]) * 1.12 + 2.0
	var near := (x - float(r[0])) / (1.15 * wide)
	return maxf(0.0, wide * wide * 0.60 * exp(-near * near * 0.62) - 9.0)      # (they close up again not far off)


func build(bounds: Rect2, style: ArtStyle) -> void:
	show_behind_parent = true
	var cfg := style.entity("ground")
	var art := String(cfg["tiles"])
	_rocks = cfg.get("rocks", [])
	var f: Array = cfg["floor"]
	var wet := Rect2(bounds.position.x - 40.0, 20.0, bounds.size.x + 80.0, bounds.end.y + 40.0 - 20.0)
	var river := _mat("river", "res://assets/clay_river.gdshader")
	river.set_shader_parameter("ropes", load(art + "ropes.png"))
	river.set_shader_parameter("bends", _bends(wet))
	river.set_shader_parameter("rect", Vector4(wet.position.x, wet.position.y, wet.size.x, wet.size.y))
	_quad("River", wet, river)
	for i in _rocks.size():                # the white clay that's pushed up in front of a rock
		if float(_rocks[i][1]) > 28.0:
			_ring(art, _rocks[i])
	var floor_ := Sprite2D.new()
	floor_.name = "Floor"
	floor_.texture = load(art + "floor.png")
	floor_.centered = false
	floor_.position = Vector2(f[0], f[1])
	floor_.scale = Vector2(f[2], f[3]) / floor_.texture.get_size()
	floor_.material = _mat("floor", "res://assets/clay_floor.gdshader")
	add_child(floor_)
	if cfg.has("brook"):
		_brook(art, cfg["brook"], f[1])
	_shades = MultiMesh.new()
	_shades.transform_format = MultiMesh.TRANSFORM_2D
	_shades.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	_shades.mesh = q
	_shades.instance_count = SHADES
	_shades.visible_instance_count = 0
	var under := MultiMeshInstance2D.new()
	under.name = "Shades"
	under.multimesh = _shades
	under.material = _mat("shade", "res://assets/clay_shade.gdshader")
	under.z_index = 0
	add_child(under)
	var brook: Array = (cfg.get("brook", []) as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	for who in ["people", "walks"]:
		var m := _mat(who, "res://assets/clay_actor.gdshader")
		m.set_shader_parameter("person", who == "people")
		m.set_shader_parameter("brook_n", brook.size())
		brook.resize(16)
		for i in 16:
			if brook[i] == null:
				brook[i] = Vector2.ZERO
		m.set_shader_parameter("brook", PackedVector2Array(brook))
		brook = brook.slice(0, (cfg.get("brook", []) as Array).size())
	for sort: String in { "tree": 0.030, "tuft": 0.10, "reed": 0.055, "still": 0.0 }:
		_mat(sort, "res://assets/clay_card.gdshader").set_shader_parameter("lean", { "tree": 0.030, "tuft": 0.10, "reed": 0.055, "still": 0.0 }[sort])
	_process(0.0)


## The bridge's planks, between the brook and everybody's shadow.
func add_deck(s: Node2D) -> void:
	add_child(s)
	move_child(s, get_node("Shades").get_index())


func material_for(sort: String) -> ShaderMaterial:
	return _mats[sort]


func rocks() -> Array:
	return _rocks


func seconds() -> float:
	return _t


func _mat(n: String, shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	_mats[n] = m
	return m


func _quad(n: String, r: Rect2, m: ShaderMaterial) -> void:
	var p := Polygon2D.new()
	p.name = n
	p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	p.material = m
	add_child(p)


## For each spot of the river: which rope it's on (as how far down it would lie in a straight river, less where it is), how lit it is,
## and how far from the gap behind and before a rock.
func _bends(wet: Rect2) -> ImageTexture:
	var size := Vector2i((wet.size / TEXEL).ceil())
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBAH)
	for i in size.x:
		var x := wet.position.x + (i + 0.5) * TEXEL
		var edge := bank(x)
		var near: Array = []
		for r: Array in _rocks:
			if float(r[1]) > 28.0 and absf(x - float(r[0])) < 90.0:
				near.push_front([float(r[1]) + 4.0, _parting(x, r)])        # (undone last first)
		for j in size.y:
			var y := wet.position.y + (j + 0.5) * TEXEL
			var b := y
			var open := 9.0                    # px from where the ropes have parted round a rock (under 0: in the gap)
			for r: Array in near:
				var o: float = b - r[0]
				var apart := o * o - float(r[1])
				open = minf(open, absf(o) - sqrt(r[1]) if float(r[1]) > 2.0 else 9.0)
				b = r[0] + (1.0 if o >= 0.0 else -1.0) * sqrt(maxf(apart, 0.0))
			var at := b
			for _k in 3:
				at = b - 3.0 * sin(x * 0.020 + at * 0.05) - 1.6 * sin(x * 0.047 - at * 0.11)
			b = minf(at, FIRST + (y - edge - 3.0) * 4.0)
			img.set_pixel(i, j, Color(b - y, smoothstep(-3.0, 13.0, y - edge), open, 1.0))
	return ImageTexture.create_from_image(img)


func _brook(art: String, path: Array, top: float) -> void:
	var m := _mat("brook", "res://assets/clay_brook.gdshader")
	m.set_shader_parameter("ropes", load(art + "brook.png"))
	var at := PackedVector2Array()
	var uv := PackedVector2Array()
	var tri := PackedInt32Array()
	var y := top
	while y <= 58.0:
		var x: float = path[0][0]
		for i in path.size() - 1:
			if minf(y, 36.0) >= float(path[i][1]):
				x = remap(clampf(minf(y, 36.0), path[i][1], path[i + 1][1]), path[i][1], path[i + 1][1], path[i][0], path[i + 1][0])
		var down := smoothstep(24.0, 40.0, y)
		x -= 26.0 * pow(maxf(0.0, (y - 30.0) / 28.0), 2.0)          # the river takes it along
		var wide := 11.0 * (1.0 + 0.5 * smoothstep(20.0, 44.0, y))
		for s in [-1.0, 1.0]:
			at.append(Vector2(x + s * wide, y - 3.0 * maxf(0.0, (y - 44.0) / 14.0) + 4.7 * down))
			uv.append(Vector2(s, y))
		y += 4.0 if y < 24.0 else 2.0
	for i in at.size() / 2 - 1:
		tri.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = tri
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var n := MeshInstance2D.new()
	n.name = "Brook"
	n.mesh = mesh
	n.material = m
	add_child(n)


## Two arcs of white clay in front of a rock, pushed outward and made again: three pictures that take turns.
class Ring extends Sprite2D:
	var all: Array = []
	var now := 0
	func turn(k: int) -> void:
		now = (now + 1) % 3
		texture = all[now]
		offset = texture.get_meta("foot") * -1.0


func _ring(art: String, r: Array) -> void:
	var s := Ring.new()
	s.all = [ClayThings.picture(art, "ring_0"), ClayThings.picture(art, "ring_1"), ClayThings.picture(art, "ring_2")]
	s.centered = false
	s.position = Vector2(r[0], r[1])
	s.scale = Vector2.ONE / PX * (float(r[2]) + 4.0) / 19.0
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.turn(0)
	add_child(s)
	s.add_to_group("clay_rings")


func _process(delta: float) -> void:
	_t += delta
	var k := int(_t * poses)
	if k == _said:
		return
	_said = k
	StopMotion.picture += 1
	for who in ["people", "walks"]:
		_mats[who].set_shader_parameter("picture", k % 1024 if poses <= StopMotion.POSES else 0)
	var t := floorf(_t * poses * 0.5) * 2.0 / poses
	if t != _flown:
		_flown = t
		for n in ["river", "brook", "tree", "tuft", "reed"]:
			if _mats.has(n):
				_mats[n].set_shader_parameter("time", t)
		for c in get_children():
			if c is Ring:
				c.turn(k)


## Who stands where: [feet, how wide, how dark] each. Their own small shadow on the clay.
func set_shades(who: Array) -> void:
	var n := mini(who.size(), SHADES)
	_shades.visible_instance_count = n
	for i in n:
		var w: float = who[i][1]
		_shades.set_instance_transform_2d(i, Transform2D(Vector2(w, 0), Vector2(0, w * 0.52), (who[i][0] as Vector2) + Vector2(-w * 0.28, -w * 0.10)))
		_shades.set_instance_custom_data(i, Color(who[i][2], 0, 0, 0))


## The footprints in view (PillowPrints' map) and the part of the world they're in.
func set_prints(map: Texture2D, box: Rect2) -> void:
	_mats["floor"].set_shader_parameter("prints", map)
	_mats["floor"].set_shader_parameter("prints_rect", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
