class_name ClayGround
extends Node2D
## The ground of a world in MODELLING CLAY (the Riverbank): thumbed dabs of it for grass, path and sand, baked in a few big pictures (floor_0.. .png) with the
## shadows of what never moves already on them; and a river of rolled clay ropes, which is the moving part. A world asks for it with a "ground" entity whose render
## is "clay"; WorldArt then puts this node under everything in place of its own floor.
##
## The river is ONE quad and one shader (assets/clay_river.gdshader). Nine ropes were photographed straight (ropes.png); for each spot the shader works out which
## rope lies there, where along it, and how much of it has gone by, so nothing is made or moved on our side. How the ropes bend round the rocks doesn't change,
## so that is worked out beforehand, into a small map (bends.exr). The brook is a strip of ropes laid along its path.
##
## It also counts the pictures (StopMotion): 12 a second for whoever is alive, 6 for the river and the leaves. Only then are the shaders told anything.
##
## Entity keys: "tiles", the folder of pictures; "index", where each thing is in its sheet and where it goes in the world. Both are made by
## tools/riverbank_look/ (plan.py is the one place the plan is written). Cost: a quad for the river (two looks at a picture a dot), a few for the floor, and a small
## map of footprints. Pure presentation.

const PX := 3.0              # texels a game px, in everything that stands
const BANK_SEED := 4.313185307179586           # (WorldArt's own for a river from (-200, 30): where the water really starts)
const SHADES := 64

var poses := StopMotion.POSES      # a second (the trial page can ask for smooth ones, to compare)
var _mats: Dictionary = {}
var _art := ""
var _index: Dictionary = {}
var _cut: Dictionary = {}
var _t := 0.0
var _rings: Array = []
var _said := -1
var _flown := -1.0
var _shades: MultiMesh


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "clay"


## Where the land ends and the river begins.
static func bank(x: float) -> float:
	return 30.0 + WorldArt.river_bank_offset(x, BANK_SEED)


## Where something coming down the river at `p` is carried, round whatever rock is in its way, as the ropes are.
func round_rocks(p: Vector2) -> Vector2:
	for r: Array in _index["rocks"]:
		var wide := float(r[2]) * 1.12 + 2.0
		var near := (p.x - float(r[0])) / (1.15 * wide)
		if int(r[3]) == 1 and absf(near) < 4.0:
			var o: float = p.y - float(r[1]) - 4.0
			p.y = float(r[1]) + 4.0 + (1.0 if o >= 0.0 else -1.0) * sqrt(o * o + maxf(0.0, wide * wide * 0.60 * exp(-near * near * 0.62) - 9.0))
	return p


func build(bounds: Rect2, style: ArtStyle) -> void:
	show_behind_parent = true
	var cfg := style.entity("ground")
	_art = String(cfg["tiles"])
	_index = WorldData.load_json(String(cfg["index"]))
	var w: Array = _index["bends"]
	var wet := Rect2(w[0], w[1], w[2], w[3])
	var river := _mat("river", "res://assets/clay_river.gdshader")
	river.set_shader_parameter("ropes", load(_art + "ropes.png"))
	river.set_shader_parameter("bends", load(_art + "bends.exr"))
	river.set_shader_parameter("rect", Vector4(wet.position.x, wet.position.y, wet.size.x, wet.size.y))
	_quad("River", wet, river)
	for r: Array in _index["rocks"]:                # the white clay that's pushed up in front of a rock
		if int(r[3]) == 1:
			_ring(r)
	var f: Array = _index["floor"]
	_mat("floor", "res://assets/clay_floor.gdshader")
	for i in int(_index["tiles"]):
		var t := Sprite2D.new()
		t.name = "Floor%d" % i
		t.texture = load(_art + "floor_%d.png" % i)
		t.centered = false
		t.position = Vector2(f[0] + f[2] * i, f[1])
		t.scale = Vector2(f[2], f[3]) / t.texture.get_size()
		t.material = _mats["floor"]
		add_child(t)
	var path: Array = _index["brook"]
	_brook(_art, path, f[1])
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
	add_child(under)
	var brook := PackedVector2Array()
	for i in 16:
		brook.append(WorldData.to_vec2(path[mini(i, path.size() - 1)]))
	for who in ["people", "walks"]:
		var m := _mat(who, "res://assets/clay_actor.gdshader")
		m.set_shader_parameter("person", who == "people")
		m.set_shader_parameter("brook_n", mini(path.size(), 16))
		m.set_shader_parameter("brook", brook)
	for sort: String in { "tree": 0.030, "tuft": 0.10, "reed": 0.055, "still": 0.0 }:
		_mat(sort, "res://assets/clay_card.gdshader").set_shader_parameter("lean", { "tree": 0.030, "tuft": 0.10, "reed": 0.055, "still": 0.0 }[sort])
	_process(0.0)


## One picture out of the sheet, with where its foot is ("foot", texels from its top left corner) and what sort of thing it is ("sort").
func picture(n: String) -> AtlasTexture:
	if not _cut.has(n):
		var a: Array = (_index["things"] as Dictionary)[n]
		_cut[n] = _piece("things.png", a, Vector2(a[4], a[5]))
		_cut[n].set_meta("sort", String(a[6]))
	return _cut[n]


## The shadow of something that may go away, or null.
func shade(n: String) -> AtlasTexture:
	var k := "shade/" + n
	if not _cut.has(k):
		var a: Variant = (_index["shades"] as Dictionary).get(n)
		_cut[k] = _piece("shades.png", a, Vector2(a[4], a[5])) if a != null else null
	return _cut[k]


func _piece(sheet: String, a: Array, foot: Vector2) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = load(_art + sheet)
	t.region = Rect2(a[0], a[1], a[2], a[3])
	t.set_meta("foot", foot)
	return t


func art() -> String:
	return _art


func index() -> Dictionary:
	return _index


## Something lying flat on the clay, under everybody's shadow: a shadow, the bridge's planks, a stick in the brook (which goes under those).
func lay(n: Node2D, in_brook := false) -> void:
	add_child(n)
	move_child(n, get_node("Brook" if in_brook else "Shades").get_index() + (1 if in_brook else 0))


func material_for(sort: String) -> ShaderMaterial:
	return _mats[sort]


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


func _ring(r: Array) -> void:
	var s := Ring.new()
	s.all = [picture("ring_0"), picture("ring_1"), picture("ring_2")]
	s.centered = false
	s.position = Vector2(r[0], r[1])
	s.scale = Vector2.ONE / PX * (float(r[2]) + 4.0) / 19.0
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.turn(0)
	add_child(s)
	_rings.append(s)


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
		var view := ViewCull.visible_world_rect(self, 40.0)
		for c: Ring in _rings:
			if view.has_point(c.position):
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
