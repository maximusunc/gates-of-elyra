class_name GlassGround
extends Node2D
## The floor of a GLASS-PAINTED world (Stillglass): smooth enamel turf, and a lake of silver leaf behind the glass
## (assets/glass_ground.gdshader over one quad). A world asks for it with a "ground" entity whose render is "glass"; WorldArt
## then puts this node under everything in place of its own floor and water.
##
## Bakes two small maps once per world: each region's tint with the shade under the trees, and how far each point is from the
## lake's edge (the same organic outline the rest of the game uses, so the reflections agree with it).
##
## Entity keys: "sheet" and "meadow" (tools/gen_stillglass_glass.py), "tile" (world px the sheet covers), "region_mix",
## "colors" (any of the shader's colours by name).
##
## Cost: one quad, nothing per frame. Pure presentation.

const MAP_TEXEL := 4.0
const MARGIN := 900.0

var _rect := Rect2()
var _mat: ShaderMaterial


## True if the art direction asks for a glass-painted floor.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "glass"


## shapes = { ponds: [{ center, radius, seed }], trees: [Vector2], regions: [{ rect, color }] }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/glass_ground.gdshader")
	_mat.set_shader_parameter("sheet", load(String(cfg["sheet"])))
	_mat.set_shader_parameter("meadow", load(String(cfg["meadow"])))
	_mat.set_shader_parameter("tile", float(cfg.get("tile", 768.0)))
	var colors: Dictionary = cfg.get("colors", {})
	for key in colors:
		_mat.set_shader_parameter(key, WorldData.to_color(colors[key]))
	var size := Vector2i((bounds.size / MAP_TEXEL).ceil())
	_mat.set_shader_parameter("map_rect", Vector4(bounds.position.x, bounds.position.y, size.x * MAP_TEXEL, size.y * MAP_TEXEL))
	_mat.set_shader_parameter("tone", ImageTexture.create_from_image(_tone_map(bounds, size, cfg, shapes)))
	_mat.set_shader_parameter("pools", ImageTexture.create_from_image(
		ScratchGround._pool_map(bounds, Vector2i(Vector2(size) * MAP_TEXEL / ScratchGround.POOL_TEXEL), shapes.get("ponds", []))))
	material = _mat
	queue_redraw()


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## rgb: the region's tint; a: the soft shade pooled under a tree.
func _tone_map(bounds: Rect2, size: Vector2i, cfg: Dictionary, shapes: Dictionary) -> Image:
	var mix_r := float(cfg.get("region_mix", 0.15))
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for r in shapes.get("regions", []):
		var c := Color.WHITE.lerp(r["color"], mix_r)
		var box := Rect2((r["rect"] as Rect2).position - bounds.position, (r["rect"] as Rect2).size)
		img.fill_rect(Rect2i(Vector2i((box.position / MAP_TEXEL).round()), Vector2i((box.size / MAP_TEXEL).round())), Color(c.r, c.g, c.b, 0.0))
	for t in shapes.get("trees", []):
		var q: Vector2 = (t as Vector2) + Vector2(5, 5) - bounds.position
		for y in range(maxi(0, int((q.y - 14.0) / MAP_TEXEL)), mini(size.y, int((q.y + 14.0) / MAP_TEXEL) + 1)):
			for x in range(maxi(0, int((q.x - 32.0) / MAP_TEXEL)), mini(size.x, int((q.x + 32.0) / MAP_TEXEL) + 1)):
				var o := (Vector2(x + 0.5, y + 0.5) * MAP_TEXEL - q) / Vector2(30.0, 12.5)
				var k := 1.0 - smoothstep(0.25, 1.0, o.length())
				var c := img.get_pixel(x, y)
				if k > c.a:
					img.set_pixel(x, y, Color(c.r, c.g, c.b, k))
	return img
