class_name PaperGround
extends Node2D
## The floor of a CUT-PAPER world (Lanternfold): sheets of thin paper laid in rings round the great lantern, lit by it
## (assets/paper_ground.gdshader over one quad), with tufts, flowers and scraps of cut paper standing about. A world asks for it with a
## "ground" entity whose render is "paper"; WorldArt then puts this node under everything in place of its own floor.
##
## It also keeps what everything else there is lit by: the light map and the materials that read it (`material_for`), which
## PaperTheatre hands to the trees, the props and the screen.
##
## Entity keys: "tile", "light", "bits" (pictures, tools/gen_lanternfold_paper.py), "index" (data/lf_paper.json), "lantern" [x, y].
## Cost: one quad, and the bits in blocks that are drawn once and culled; nothing per frame. Pure presentation.

const MARGIN := 700.0
const BLOCK := 420.0
const STEP := 27.0
const TX := 3.0

var lantern := Vector2.ZERO
var index: Dictionary = {}
var _rect := Rect2()
var _map: Rect2
var _light: Texture2D
var _light_img: Image
var _mats := {}
var bits: Array = []                # [foot, name] of every small thing, for the shadows it throws


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "paper"


## shapes = { trees: [Vector2], clear: [[Vector2, r]] (nothing small stands there) }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	_map = bounds
	var cfg := style.entity("ground")
	lantern = WorldData.to_vec2(cfg.get("lantern", [0, 0]))
	index = WorldData.load_json(String(cfg["index"]))
	_light = load(String(cfg["light"]))
	_light_img = _light.get_image()
	if _light_img.is_compressed():
		_light_img.decompress()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/paper_ground.gdshader")
	mat.set_shader_parameter("tile", load(String(cfg["tile"])))
	mat.set_shader_parameter("lantern", lantern)
	_lit(mat)
	material = mat
	queue_redraw()
	_scatter(bounds, load(String(cfg["bits"])), shapes)


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


func _lit(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("light_map", _light)
	mat.set_shader_parameter("map_rect", Vector4(_map.position.x, _map.position.y, _map.size.x, _map.size.y))


## The one material all paper things of a sort share: "stands", "lies" (flat on the floor), "lamp" (has its own light behind it).
func material_for(sort: String) -> ShaderMaterial:
	if not _mats.has(sort):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/paper_light.gdshader")
		_lit(m)
		m.set_shader_parameter("flat_down", sort == "lies")
		m.set_shader_parameter("own", 1.0 if sort == "lamp" else 0.0)
		_mats[sort] = m
	return _mats[sort]


## The light where somebody stands.
func light_at(p: Vector2) -> Color:
	var q := (p - _map.position) / _map.size * Vector2(_light_img.get_size())
	var c := _light_img.get_pixel(clampi(int(q.x), 0, _light_img.get_width() - 1), clampi(int(q.y), 0, _light_img.get_height() - 1))
	return Color(c.r * 1.4, c.g * 1.4, c.b * 1.4)


## Tufts and flowers, in drifts, thickest under the trees; the same every time.
func _scatter(bounds: Rect2, tex: Texture2D, shapes: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1798
	var drift := FastNoiseLite.new()
	drift.seed = 5
	drift.frequency = 0.0052
	var where: Dictionary = index["bits"]
	var blocks := {}
	var y := bounds.position.y
	while y < bounds.end.y:
		var x := bounds.position.x
		while x < bounds.end.x:
			var at := Vector2(x + rng.randf() * STEP, y + rng.randf() * STEP)
			var roll := rng.randf()
			var pick := rng.randf()
			x += STEP
			var thick := drift.get_noise_2dv(at)
			if roll > 0.10 + 0.62 * smoothstep(0.02, 0.42, thick):
				continue
			if (shapes.get("clear", []) as Array).any(func(c: Array) -> bool: return (c[0] as Vector2).distance_to(at) < float(c[1])):
				continue
			var kind := drift.get_noise_2dv(at + Vector2(4000, 0))
			var n := "scrap_a" if pick < 0.10 else "scrap_b" if pick < 0.18 else "stone_a" if pick < 0.24 else ""
			if n == "":
				if pick > 0.74:
					n = "flower_a" if kind > 0.12 else "flower_c" if kind > -0.12 else "flower_b"
				elif pick > 0.64:
					n = "fern_a"
				else:
					n = ["tuft_a", "tuft_b", "tuft_c"][0 if kind > 0.05 else 2 if pick < 0.46 else 1]
			var key := Vector2i((at / BLOCK).floor())
			if not blocks.has(key):
				blocks[key] = []
			(blocks[key] as Array).append([at, n])
		y += STEP
	for key in blocks:
		var list: Array = blocks[key]
		list.sort_custom(func(p: Array, r: Array) -> bool: return p[0].y < r[0].y)
		bits.append_array(list)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for b in list:
			var r: Array = where[b[1]]
			var size := Vector2(r[2], r[3]) / TX
			var flip := int((b[0] as Vector2).x) % 2 == 0
			quad(pts, uvs, Rect2(b[0] - Vector2(size.x * 0.5, size.y - 5.0), size), Rect2(r[0], r[1], r[2], r[3]), tex.get_size(), flip)
		add_child(mesh_of(pts, uvs, PackedColorArray(), tex, material_for("lies"), "Bits_%d_%d" % [key.x, key.y]))


## One picture as two triangles (its corners in order: see mesh_of).
static func quad(pts: PackedVector2Array, uvs: PackedVector2Array, at: Rect2, from: Rect2, size: Vector2, flip := false) -> void:
	pts.append_array([at.position, Vector2(at.end.x, at.position.y), at.end, Vector2(at.position.x, at.end.y)])
	var a := from.position / size
	var b := from.end / size
	if flip:
		var x := a.x
		a.x = b.x
		b.x = x
	uvs.append_array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


## Quads (four corners each) as one mesh, so a block of them is one draw.
static func mesh_of(pts: PackedVector2Array, uvs: PackedVector2Array, colours: PackedColorArray, tex: Texture2D, mat: Material, n: String) -> MeshInstance2D:
	var order := PackedInt32Array()
	for i in range(0, pts.size(), 4):
		order.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not colours.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := MeshInstance2D.new()
	m.name = n
	m.mesh = mesh
	m.texture = tex
	m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	m.material = mat
	return m
