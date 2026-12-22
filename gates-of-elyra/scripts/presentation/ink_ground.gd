class_name InkGround
extends Node2D
## The floor of an INK WASH world (Steamhollow): bare paper with pale washes, flicks of grass and hot pools
## (assets/ink_ground.gdshader over one quad). A world asks for it with a "ground" entity whose render is "ink"; WorldArt
## then puts this node under everything in place of its own floor and water, as it does ScratchGround for Underroot.
##
## Bakes two small maps once per world: the washes' colour (each region's own, deeper under the trees) and how far each
## point is from the nearest pool's edge (the same organic outline the pools' collision uses).
##
## Entity keys: "sheet" (the paper tile, tools/gen_steamhollow_ink.py), "tile" (world px it covers), "wash" (the washes'
## colour), "shade" (under trees), "region_mix", "water".
##
## Cost: one quad and one uniform write a frame. Pure presentation.

const MAP_TEXEL := 10.0
const MARGIN := 900.0

var _rect := Rect2()
var _mat: ShaderMaterial
var _time := 0.0


## True if the art direction asks for an ink wash floor.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "ink"


## shapes = { ponds: [{ center, radius, seed }], trees: [Vector2], regions: [{ rect, color }] }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/ink_ground.gdshader")
	var tile := String(cfg.get("sheet", ""))
	if ResourceLoader.exists(tile):
		_mat.set_shader_parameter("sheet", load(tile))
	if cfg.has("tile"):
		_mat.set_shader_parameter("tile", float(cfg["tile"]))
	if cfg.has("water"):
		_mat.set_shader_parameter("water", WorldData.to_color(cfg["water"]))
	var size := Vector2i((bounds.size / MAP_TEXEL).ceil())
	_mat.set_shader_parameter("map_rect", Vector4(bounds.position.x, bounds.position.y, size.x * MAP_TEXEL, size.y * MAP_TEXEL))
	_mat.set_shader_parameter("tone", ImageTexture.create_from_image(_tone_map(bounds, size, cfg, shapes)))
	_mat.set_shader_parameter("pools", ImageTexture.create_from_image(
		ScratchGround._pool_map(bounds, Vector2i(Vector2(size) * MAP_TEXEL / ScratchGround.POOL_TEXEL), shapes.get("ponds", []))))
	material = _mat
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _mat != null:
		_mat.set_shader_parameter("now", _time)


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## rgb: what the washes let through; a: how freely the ground is drawn.
func _tone_map(bounds: Rect2, size: Vector2i, cfg: Dictionary, shapes: Dictionary) -> Image:
	var wash := WorldData.to_color(cfg.get("wash", [0.60, 0.70, 0.62]))
	var shade := WorldData.to_color(cfg.get("shade", [0.46, 0.58, 0.54]))
	var mix_r := float(cfg.get("region_mix", 0.3))
	var regions: Array = shapes.get("regions", [])
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := bounds.position + Vector2(x + 0.5, y + 0.5) * MAP_TEXEL
			var c := wash
			for r in regions:
				if (r["rect"] as Rect2).has_point(p):
					var rc: Color = r["color"]
					c = wash.lerp(Color(wash.r * rc.r, wash.g * rc.g, wash.b * rc.b), mix_r)
					break
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.55))
	for t in shapes.get("trees", []):   # deeper washes and more grass round a tree's foot
		var q: Vector2 = ((t as Vector2) - bounds.position) / MAP_TEXEL
		for y in range(maxi(0, int(q.y) - 3), mini(size.y, int(q.y) + 5)):
			for x in range(maxi(0, int(q.x) - 5), mini(size.x, int(q.x) + 6)):
				var k := 1.0 - clampf(Vector2((x + 0.5 - q.x) / 5.0, (y + 0.5 - q.y - 0.4) / 3.2).length(), 0.0, 1.0)
				var c := img.get_pixel(x, y)
				var w := c.lerp(shade, k)
				img.set_pixel(x, y, Color(w.r, w.g, w.b, maxf(c.a, 0.55 + 0.45 * k)))
	return img
