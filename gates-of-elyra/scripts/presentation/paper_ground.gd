class_name PaperGround
extends Node2D
## The floor of a CUT-PAPER world (Lanternfold): sheets of pale paper laid one over another (assets/paper_ground.gdshader over one
## quad), with tufts, flowers and scraps of cut paper standing about. A world asks for it with a "ground" entity whose render is
## "paper"; WorldArt then puts this node under everything in place of its own floor.
##
## It also keeps the world's ONE LIGHT (assets/paper_lamp.gdshaderinc): what the great lantern reaches and what stands in its way,
## worked out beforehand (tools/paperart/cast.py), and the materials that read it (`material_for`), which PaperTheatre hands to the
## trees, the props, the screen and whoever walks there.
##
## Entity keys: "art" (the folder of its pictures, tools/gen_lanternfold_paper.py), "index" (data/lf_paper.json), "lantern" [x, y],
## "white" (0 to 1: how far everything's paper is plain white).
## Cost: one quad, and the bits in blocks that are drawn once and culled; nothing per frame. Pure presentation.

const MARGIN := 700.0
const BLOCK := 420.0
const TX := 3.0
const TILE := Vector2(24, 32)       # one thing's own picture in tiles.png (cast.py)

var lantern := Vector2.ZERO
var index: Dictionary = {}
var _rect := Rect2()
var _map: Rect2
var _art := ""
var _white := 0.0
var _mats := {}


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "paper"


## `ponds`: [{ center, radius, seed }], cut down into the sheets.
func build(bounds: Rect2, style: ArtStyle, ponds: Array) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	_map = bounds
	var cfg := style.entity("ground")
	lantern = WorldData.to_vec2(cfg.get("lantern", [0, 0]))
	index = WorldData.load_json(String(cfg["index"]))
	_art = String(cfg["art"])
	_white = float(cfg.get("white", 0.0))
	var mat := lit("res://assets/paper_ground.gdshader")
	mat.set_shader_parameter("tile", load(_art + "ground.png"))
	mat.set_shader_parameter("pools", ImageTexture.create_from_image(ScratchGround._pool_map(bounds, Vector2i((bounds.size / ScratchGround.POOL_TEXEL).ceil()), ponds)))
	material = mat
	queue_redraw()
	_bits(load(_art + "bits@3x.png"))


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## A material of this shader that knows about the lantern.
func lit(shader: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	for n: String in ["vis", "ramp", "drum"]:
		mat.set_shader_parameter(n, load(_art + n + ".png"))
	mat.set_shader_parameter("map_rect", Vector4(_map.position.x, _map.position.y, _map.size.x, _map.size.y))
	mat.set_shader_parameter("lantern", lantern)
	mat.set_shader_parameter("white", _white)
	return mat


## The material all paper things of a sort share: "stands", "lies" (flat on the floor), "walks" (people and animals), "lamp" (the great
## lantern itself), "stage" (the screen, which the lantern stands in front of).
func material_for(sort: String) -> ShaderMaterial:
	if not _mats.has(sort):
		var m := lit("res://assets/paper_light.gdshader")
		m.set_shader_parameter("tiles", load(_art + "tiles.png"))
		m.set_shader_parameter("flat_down", sort == "lies")
		m.set_shader_parameter("walks", sort == "walks")
		m.set_shader_parameter("own", 1.0 if sort == "lamp" else 0.0)
		m.set_shader_parameter("drum_k", 0.0 if sort in ["stage", "lamp"] else 0.7 if sort == "walks" else 1.0)
		m.set_shader_parameter("keeps", sort in ["stage", "walks", "lamp"])
		m.set_shader_parameter("open", sort == "stage")
		_mats[sort] = m
	return _mats[sort]


## The material of one thing that never moves: it knows what falls on it. `box`: its picture, px from its foot. `fold`: how sharply it
## is folded down the middle.
## `panes`: its windows are lit through.
func material_at(foot: Vector2, box: Rect2, fold: float, panes := false) -> ShaderMaterial:
	var at: Variant = (index["tiles"] as Dictionary).get("%d,%d" % [roundi(foot.x), roundi(foot.y)])
	var m := material_for("stands").duplicate() as ShaderMaterial
	m.set_shader_parameter("fold", fold)
	m.set_shader_parameter("panes", 1.0 if panes else 0.0)
	if at != null:
		var size := (load(_art + "tiles.png") as Texture2D).get_size()
		var k := TILE / size
		m.set_shader_parameter("tile", Vector4(float(at[0]) * k.x, float(at[1]) * k.y, k.x, k.y))
		m.set_shader_parameter("box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
	return m


## Tufts, flowers and scraps, where the tool put them (their shadows are in the light already).
func _bits(tex: Texture2D) -> void:
	var where: Dictionary = index["bits"]
	var blocks := {}
	for b: Array in index["scatter"]:
		var key := Vector2i((Vector2(b[1], b[2]) / BLOCK).floor())
		if not blocks.has(key):
			blocks[key] = [PackedVector2Array(), PackedVector2Array()]
		var r: Array = where[b[0]]
		var size := Vector2(r[2], r[3]) / TX
		quad(blocks[key][0], blocks[key][1], Rect2(Vector2(b[1], b[2]) - Vector2(size.x * 0.5, size.y - 5.0), size), Rect2(r[0], r[1], r[2], r[3]), tex.get_size())
	for key in blocks:
		add_child(mesh_of(blocks[key][0], blocks[key][1], tex, material_for("lies"), "Bits_%d_%d" % [key.x, key.y]))


## One picture as two triangles (its corners in order: see mesh_of).
static func quad(pts: PackedVector2Array, uvs: PackedVector2Array, at: Rect2, from: Rect2, size: Vector2) -> void:
	pts.append_array([at.position, Vector2(at.end.x, at.position.y), at.end, Vector2(at.position.x, at.end.y)])
	var a := from.position / size
	var b := from.end / size
	uvs.append_array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


## Quads (four corners each) as one mesh, so a block of them is one draw.
static func mesh_of(pts: PackedVector2Array, uvs: PackedVector2Array, tex: Texture2D, mat: Material, n: String) -> MeshInstance2D:
	var order := PackedInt32Array()
	for i in range(0, pts.size(), 4):
		order.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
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
