class_name WoodGround
extends Node2D
## The floor of a WOODBLOCK world (Drifthallow): snow that is bare paper, its drifts a cut edge with blue wiped away below
## it, and ice printed from a plank (assets/wood_ground.gdshader over one quad). A world asks for it with a "ground" entity
## whose render is "wood"; WorldArt then puts this node under everything in place of its own floor and water.
##
## Bakes two small maps once per world: the blue each region's shade is printed in, with the trees' shadows, and how far
## each point is from the nearest pool's edge (the same organic outline the rest of the game uses).
##
## Entity keys: "sheet" (tools/gen_drifthallow_wood.py: a slow noise, the plank, cracks), "tile" (world px it covers), "drifts" (the
## snow's crests, a texel a world px), "shade" (the
## drifts' blue), "region_mix", "water" (the ice).
##
## Cost: one quad, nothing per frame. Pure presentation.

const MAP_TEXEL := 4.0
const MARGIN := 900.0
const SHADOW_DIR := Vector2(0.945, 0.327)

var _rect := Rect2()
var _mat: ShaderMaterial


## True if the art direction asks for a woodblock floor.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "wood"


## shapes = { ponds: [{ center, radius, seed }], trees: [Vector2], regions: [{ rect, color }] }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/wood_ground.gdshader")
	_mat.set_shader_parameter("sheet", load(String(cfg["sheet"])))
	_mat.set_shader_parameter("drifts", load(String(cfg["drifts"])))
	_mat.set_shader_parameter("tile", float(cfg.get("tile", 512.0)))
	if cfg.has("water"):
		_mat.set_shader_parameter("water", WorldData.to_color(cfg["water"]))
	var size := Vector2i((bounds.size / MAP_TEXEL).ceil())
	_mat.set_shader_parameter("map_rect", Vector4(bounds.position.x, bounds.position.y, size.x * MAP_TEXEL, size.y * MAP_TEXEL))
	_mat.set_shader_parameter("tone", ImageTexture.create_from_image(_tone_map(bounds, size, cfg, shapes)))
	_mat.set_shader_parameter("pools", ImageTexture.create_from_image(
		ScratchGround._pool_map(bounds, Vector2i(Vector2(size) * MAP_TEXEL / ScratchGround.POOL_TEXEL), shapes.get("ponds", []))))
	material = _mat
	queue_redraw()


## Hand another material (the clear ice, the skating round) this ground's maps, so it agrees with it to the pixel.
func lend_maps(to: ShaderMaterial) -> void:
	for key in ["sheet", "tile", "pools", "map_rect"]:
		to.set_shader_parameter(key, _mat.get_shader_parameter(key))


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## rgb: the shade's blue; a: a tree's shadow (half-way up is its cut edge).
func _tone_map(bounds: Rect2, size: Vector2i, cfg: Dictionary, shapes: Dictionary) -> Image:
	var shade := WorldData.to_color(cfg.get("shade", [0.70, 0.79, 0.86]))
	var mix_r := float(cfg.get("region_mix", 0.3))
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(shade.r, shade.g, shade.b, 0.0))
	for r in shapes.get("regions", []):
		var rc: Color = r["color"]
		var c := shade.lerp(Color(shade.r * rc.r, shade.g * rc.g, shade.b * rc.b), mix_r)
		var box := Rect2((r["rect"] as Rect2).position - bounds.position, (r["rect"] as Rect2).size)
		img.fill_rect(Rect2i(Vector2i((box.position / MAP_TEXEL).round()), Vector2i((box.size / MAP_TEXEL).round())), Color(c.r, c.g, c.b, 0.0))
	for t in shapes.get("trees", []):   # thrown to the lower right: broad by the foot, ending in a point
		var q: Vector2 = (t as Vector2) + Vector2(2, 1) - bounds.position
		for y in range(maxi(0, int((q.y - 12.0) / MAP_TEXEL)), mini(size.y, int((q.y + 34.0) / MAP_TEXEL))):
			for x in range(maxi(0, int((q.x - 14.0) / MAP_TEXEL)), mini(size.x, int((q.x + 58.0) / MAP_TEXEL))):
				var o := Vector2(x + 0.5, y + 0.5) * MAP_TEXEL - q
				var u := o.dot(SHADOW_DIR)
				var half := 8.5 * sqrt(maxf(0.0, 1.0 - pow((u - 12.0) / 20.0, 2.0))) if u < 12.0 else 8.5 * clampf(1.0 - (u - 12.0) / 38.0, 0.0, 1.0)
				var k := clampf(0.5 + (half - absf(o.dot(SHADOW_DIR.orthogonal()))) / 12.0, 0.0, 1.0) if half > 0.0 else 0.0
				var c := img.get_pixel(x, y)
				if k > c.a:
					img.set_pixel(x, y, Color(c.r, c.g, c.b, k))
	return img
