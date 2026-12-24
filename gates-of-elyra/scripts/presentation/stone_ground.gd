class_name StoneGround
extends Node2D
## The Ruin's ground: buried halls seen from above (assets/ru_stone.gdshader over one quad). A world asks for it with
## a "ground" entity whose render is "stone"; WorldArt then puts this node under everything in place of its own floor.
##
## The spec's `stone` block is the whole layout as a grid (tools/gen_ruin_world.py writes it):
##   cell      cell size in px (16)            origin  [x, y] of the grid's top-left      w, h  cells
##   mats      base64 of zlib'd bytes, one a cell: 1 a masonry wall, 2 the hill's earth, 10.. a floor (the
##             atlas's row 0, in order: flagstone, worn, mossy, rubble, grass, forest, path, hall, sanctum)
##   sdf       base64 of zlib'd bytes, one a cell: 128 + the signed distance to the rock's edge / sdf_unit
##             (inside rock positive), sampled filtered, so edges are smooth and corners round off
##   sdf_unit  px per step (2)                 wall_h  a wall's height in px (48)
## Collision is not read from here: the same generator writes the walls' edges as `fences`.
##
## A wall's top hangs over the floor north of it. That strip is drawn by RuinLipView (the spec's buildings with view
## "ruin_lip") with this node's lip_material, so it sorts with the people standing behind it.
##
## Cost: one quad and two small textures, built once per world; nothing per frame. Pure presentation.

const MARGIN := 700.0

## The overhang's material (this shader in mode 1), shared by every RuinLipView in the world.
static var lip_material: ShaderMaterial = null
## Whether the halls up now are the engraved ones (their other drawers ask).
static var etched := false

var _rect := Rect2()
var _mat: ShaderMaterial


## True if the art direction asks for the buried halls' ground.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "stone"


## The bytes of one of the block's grids (base64 of zlib), or an empty array if it won't decode.
static func decode(b64: String, size: int) -> PackedByteArray:
	if b64 == "":
		return PackedByteArray()
	var raw := Marshalls.base64_to_raw(b64)
	var out := raw.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	return out if out.size() == size else PackedByteArray()


func build(bounds: Rect2, style: ArtStyle, block: Dictionary) -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	etched = String(cfg.get("medium", "")) == "etch"
	if etched:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var w := int(block.get("w", 0))
	var h := int(block.get("h", 0))
	var mats := decode(String(block.get("mats", "")), w * h)
	var sdf := decode(String(block.get("sdf", "")), w * h)
	if mats.is_empty() or sdf.is_empty():
		push_warning("StoneGround: the stone block didn't decode")
		return
	var mat_img := Image.create_from_data(w, h, false, Image.FORMAT_R8, mats)
	var sdf_img := Image.create_from_data(w, h, false, Image.FORMAT_R8, sdf)
	if etched:   # (some renderers blend 8-bit texels in 8 bits: 2 px steps, which fine lines show)
		sdf_img.convert(Image.FORMAT_RH)
	var atlas: Texture2D = load(String(cfg.get("atlas", "res://assets/sprites/ru_halls.png")))
	_mat = _make(ImageTexture.create_from_image(mat_img), ImageTexture.create_from_image(sdf_img), atlas, block, cfg, 0)
	material = _mat
	lip_material = _make(_mat.get_shader_parameter("mat_tex"), _mat.get_shader_parameter("sdf_tex"), atlas, block, cfg, 1)
	queue_redraw()


func _make(mat_tex: Texture2D, sdf_tex: Texture2D, atlas: Texture2D, block: Dictionary, cfg: Dictionary, mode: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var etch := String(cfg.get("medium", "")) == "etch"   # the same halls, engraved
	m.shader = load("res://assets/etch_ground.gdshader" if etch else "res://assets/ru_stone.gdshader")
	if etch:
		m.set_shader_parameter("dense", 1.0 / HiArt.scale_of(atlas.resource_path))
	m.set_shader_parameter("mat_tex", mat_tex)
	m.set_shader_parameter("sdf_tex", sdf_tex)
	m.set_shader_parameter("atlas", atlas)
	m.set_shader_parameter("origin", WorldData.to_vec2(block.get("origin", [0, 0])))
	m.set_shader_parameter("cell", float(block.get("cell", 16)))
	m.set_shader_parameter("gsize", Vector2(float(block.get("w", 1)), float(block.get("h", 1))))
	m.set_shader_parameter("sdf_unit", float(block.get("sdf_unit", 2)))
	m.set_shader_parameter("wall_h", float(block.get("wall_h", 48)))
	m.set_shader_parameter("tile", float(cfg.get("tile", 128)))
	m.set_shader_parameter("mode", mode)
	for key in ["coping", "deep_dark", "ao", "warp"]:
		if cfg.has(key):
			m.set_shader_parameter(key, float(cfg[key]))
	return m


func _draw() -> void:
	if _mat != null:
		draw_rect(_rect, Color.WHITE)
