class_name GlowGround
extends Node2D
## The ground of a world that is ALWAYS AGLOW (Nocthollow's new look, docs/world-mediums-design.md): moss, a lake, threads of light along the ways people walk
## (assets/glow_ground.gdshader, glow_vein.gdshader). A world asks for it with a "ground" entity whose render is "glow"; WorldArt then puts this node under
## everything in place of its own floor.
##
## It also keeps the one light everything there is seen by (assets/glow_light.gdshaderinc): who is about and how still they are, and a small map of how much
## light there is where. `material_for` hands out materials that read both, so plants, creatures, people and moss always agree. GlowWood plants the plants,
## adds their light to the map and says each frame where everybody is.
##
## Cost: a grid of points over what's in view; two small maps, one drawn once, the other only when a new square of ground is planted. Pure presentation.

const ART := "res://assets/sprites/glow/"
const TEXEL := 8.0
const STEP := 32.0            # the grid's
const WHO := 12
const TURNS := { "thing": 0.0, "thing_b": 0.95, "thing_c": -0.85 }      # the same creature in other colours: how far round the wheel
const SHADERS := { "ground": "res://assets/glow_ground.gdshader", "vein": "res://assets/glow_vein.gdshader", "plant": "res://assets/glow_plant.gdshader",
	"thing": "res://assets/glow_thing.gdshader", "thing_b": "res://assets/glow_thing.gdshader", "thing_c": "res://assets/glow_thing.gdshader",
	"walks": "res://assets/glow_actor.gdshader", "people": "res://assets/glow_actor.gdshader", "mote": "res://assets/glow_mote.gdshader", "air": "res://assets/glow_air.gdshader" }

var planting: GlowPlanting
var _map := Rect2()
var _mats: Dictionary = {}
var _about: SubViewport       # the map: the water's edge, the ways, the clumps
var _light: SubViewport       # how much light there is, where
var _floor: MeshInstance2D
var _air: MeshInstance2D       # the light and mist in the air, over everything (GlowWood puts it there)
var _cells := Vector2i.ZERO
var _splats: Array = []       # added to the map already, to be let go of


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "glow"


## bounds: the world's; ways: chains of points people walk along.
func build(bounds: Rect2, data: Dictionary, ways: Array) -> void:
	show_behind_parent = true
	planting = GlowPlanting.new()
	planting.set_ways(ways)
	planting.set_regions(data.get("regions", []))
	for p: Dictionary in data.get("ponds", []):
		planting.ponds.append([WorldData.to_vec2(p["center"]), float(p["radius"])])
	_map = bounds.grow(300.0)
	var size := Vector2i((_map.size / TEXEL).ceil())
	_map.size = Vector2(size) * TEXEL
	_about = _view(size, "About")
	_light = _view(size, "Light")
	_light.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE          # (what's added later is added to what's there)
	var dark := ColorRect.new()
	dark.color = Color.BLACK
	dark.position = _map.position
	dark.size = _map.size
	_light.get_node("World").add_child(dark)
	_splats.append([dark, 0])
	_draw_about()
	for sort: String in SHADERS:
		var m := ShaderMaterial.new()
		m.shader = load(SHADERS[sort])
		m.set_shader_parameter("glow_map", _light.get_texture())
		m.set_shader_parameter("map_rect", Vector4(_map.position.x, _map.position.y, _map.size.x, _map.size.y))
		_mats[sort] = m
	_mats["ground"].set_shader_parameter("stuff", load(ART + "ground.png"))
	_mats["ground"].set_shader_parameter("map", _about.get_texture())
	for t: String in TURNS:
		_mats[t].set_shader_parameter("lights", load(ART + "things_glow.png"))
		_mats[t].set_shader_parameter("shapes", load(ART + "things_n.png"))
		_mats[t].set_shader_parameter("turn", TURNS[t])
	_mats["people"].set_shader_parameter("person", true)
	_mats["plant"].set_shader_parameter("shapes", load(ART + "plants_n.png"))
	_mats["ground"].set_shader_parameter("humps", _noise(256, 7, 0.022, true))
	_mats["air"].set_shader_parameter("wisps", _noise(128, 11, 0.03, false))
	_air = MeshInstance2D.new()
	_air.name = "Air"
	_air.material = _mats["air"]
	_floor = MeshInstance2D.new()
	_floor.name = "Moss"
	_floor.material = _mats["ground"]
	add_child(_floor)
	for w: Array in ways:
		_lay_vein(w)


func air() -> Node2D:
	return _air


## A cloudy picture whose edges meet; or, as slopes, which way each bit of ground shaped like it would face.
static func _noise(size: int, seed_: int, often: float, slopes: bool) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = often
	n.fractal_octaves = 3
	var img := n.get_seamless_image(size, size)
	if slopes:
		img.convert(Image.FORMAT_RGBA8)
		img.bump_map_to_normal_map(9.0)
	return ImageTexture.create_from_image(img)


func material_for(sort: String) -> ShaderMaterial:
	return _mats[sort]


## Everybody about: for each [where, how still, 1 (-1: an animal), a moment ago, a little before].
func set_people(who: Array) -> void:
	var dials := PackedVector4Array()
	var trail := PackedVector4Array()
	var box := Rect2()
	for i in mini(who.size(), WHO):
		var p: Array = who[i]
		var at: Vector2 = p[0]
		dials.append(Vector4(at.x, at.y, p[1], p[2]))
		trail.append(Vector4(p[3].x, p[3].y, p[4].x, p[4].y))
		box = Rect2(at, Vector2.ZERO) if i == 0 else box.expand(at)
		box = box.expand(p[3]).expand(p[4])
	var n := dials.size()
	dials.resize(WHO)
	trail.resize(WHO)
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("count", n)
		m.set_shader_parameter("dials", dials)
		m.set_shader_parameter("trail", trail)
		m.set_shader_parameter("about", Vector4(box.position.x, box.position.y, box.end.x, box.end.y))


## The moss goes along with the view, a whole step of its grid at a time.
func follow(view: Rect2) -> void:
	var n := Vector2i((view.size / STEP).ceil()) + Vector2i(3, 3)
	if n.x > _cells.x or n.y > _cells.y:
		_cells = Vector2i(maxi(n.x, _cells.x), maxi(n.y, _cells.y))
		_floor.mesh = _grid(_cells)
		_air.mesh = _floor.mesh
	_floor.position = (view.position / STEP).floor() * STEP - Vector2.ONE * STEP
	_air.position = _floor.position
	_mats["air"].set_shader_parameter("view", Vector4(view.position.x, view.position.y, view.size.x, view.size.y))


## New plants' light on what's round them: [where, colour, how far] each.
func add_light(pools: Array) -> void:
	if pools.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	mm.mesh = q
	mm.instance_count = pools.size()
	for i in pools.size():
		var r: float = pools[i][2]
		mm.set_instance_transform_2d(i, Transform2D(Vector2(r, 0), Vector2(0, r * 0.75), pools[i][0]))
		mm.set_instance_color(i, pools[i][1])
	var n := MultiMeshInstance2D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/glow_splat.gdshader")
	n.material = m
	_light.get_node("World").add_child(n)
	_splats.append([n, 0])
	_light.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(_delta: float) -> void:
	for s: Array in _splats.duplicate():       # (each is drawn into the map once, then goes)
		s[1] += 1
		if s[1] > 2:
			s[0].queue_free()
			_splats.erase(s)


func _view(size: Vector2i, n: String) -> SubViewport:
	var v := SubViewport.new()
	v.name = n
	v.size = size
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var world := Node2D.new()                 # what's put in here is where it is in the world
	world.name = "World"
	world.transform = Transform2D(0.0, Vector2.ONE / TEXEL, 0.0, -_map.position / TEXEL)
	v.add_child(world)
	add_child(v)
	return v


func _draw_about() -> void:
	var r := MeshInstance2D.new()
	var st := PackedVector2Array([_map.position, Vector2(_map.end.x, _map.position.y), _map.end, Vector2(_map.position.x, _map.end.y)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = st
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	r.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/glow_map.gdshader")
	var ponds := PackedVector3Array()
	for p: Array in planting.ponds:
		ponds.append(Vector3(p[0].x, p[0].y, p[1]))
	m.set_shader_parameter("count", mini(ponds.size(), 32))
	ponds.resize(32)
	m.set_shader_parameter("ponds", ponds)
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.028
	noise.fractal_octaves = 3
	m.set_shader_parameter("noise", ImageTexture.create_from_image(noise.get_seamless_image(128, 128)))
	r.material = m
	_about.get_node("World").add_child(r)
	for w: Array in planting.ways:
		for i in 5:                            # (worn most along the middle)
			var line := Line2D.new()
			line.points = PackedVector2Array(w)
			line.width = 58.0 - i * 10.0
			line.default_color = Color(0, 0.2, 0)
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			line.begin_cap_mode = Line2D.LINE_CAP_ROUND
			line.end_cap_mode = Line2D.LINE_CAP_ROUND
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			line.material = add
			_about.get_node("World").add_child(line)


func _grid(n: Vector2i) -> ArrayMesh:
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in n.y + 1:
		for x in n.x + 1:
			v.append(Vector2(x, y) * STEP)
			if x < n.x and y < n.y:
				var a := y * (n.x + 1) + x
				idx.append_array([a, a + 1, a + n.x + 2, a, a + n.x + 2, a + n.x + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _ends(at: Vector2, way: Array) -> bool:
	for w: Array in planting.ways:
		if w != way and w.any(func(p: Vector2) -> bool: return p.distance_to(at) < 14.0):
			return false
	return true


## A ribbon of threads along one way people walk, in lengths (so what's far off isn't drawn).
func _lay_vein(way: Array) -> void:
	const HALF := 30.0
	var gone := 0.0
	var fades := [_ends(way[0], way), _ends(way[-1], way)]
	for i in range(0, way.size() - 1, 6):
		var piece := way.slice(i, i + 7)
		var v := PackedVector2Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		var idx := PackedInt32Array()
		for j in piece.size():
			var here := i + j
			var d: Vector2 = (way[mini(here + 1, way.size() - 1)] - way[maxi(here - 1, 0)]).normalized()
			var side := d.orthogonal() * HALF
			if j > 0:
				gone += (piece[j - 1] as Vector2).distance_to(piece[j])
			var end := 1.0                             # (it thins out where a way ends, but not where it meets another)
			if fades[0]:
				end *= smoothstep(4.0, 60.0, (way[here] as Vector2).distance_to(way[0]))
			if fades[1]:
				end *= smoothstep(4.0, 60.0, (way[here] as Vector2).distance_to(way[-1]))
			for s in [-1.0, 1.0]:
				v.append(piece[j] + side * s)
				uv.append(Vector2(gone / 256.0, 0.5 + s * HALF / 256.0))
				col.append(Color(1, 1, 1, end))
			if j > 0:
				var a := j * 2
				idx.append_array([a - 2, a - 1, a, a - 1, a + 1, a])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var n := MeshInstance2D.new()
		n.mesh = mesh
		n.texture = load(ART + "ground.png")
		n.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		n.material = _mats["vein"]
		add_child(n)
