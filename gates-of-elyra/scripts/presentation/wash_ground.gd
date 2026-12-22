class_name WashGround
extends Node2D
## The floor of a WATERCOLOUR world (Ebbmere): sand floated on in washes (assets/wash_ground.gdshader over one quad), warm
## where it lies high and dry, cool and violet where the sea has lain, with the rings each tide left as it dried. A world asks
## for it with a "ground" entity whose render is "wash"; WorldArt then puts this node under everything in place of its own
## floor. The sea itself is TideLayer's, over it; both read the same seabed, so the drying rings run where the water's edge does.
##
## Entity keys: "sheet" (tools/gen_ebbmere_wash.py), "colors" (any of the shader's colours by name).
##
## Cost: one quad, nothing per frame. Pure presentation.

const MARGIN := 900.0
const SHADE_TEXEL := 8.0

var _rect := Rect2()


## True if the art direction asks for a watercolour floor.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "wash"


## shapes = { tide: the spec's tide block, trees: [Vector2] }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/wash_ground.gdshader")
	mat.set_shader_parameter("sheet", load(String(cfg["sheet"])))
	mat.set_shader_parameter("soft", load(String(cfg["soft"])))
	var colors: Dictionary = cfg.get("colors", {})
	for key in colors:
		mat.set_shader_parameter(key, WorldData.to_color(colors[key]))
	var field := TideField.from_spec((shapes["tide"] as Dictionary).get("field", {}))
	if not field.is_empty():
		mat.set_shader_parameter("seabed", ImageTexture.create_from_image(field.to_image()))
		var r := field.rect()
		mat.set_shader_parameter("field_rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	mat.set_shader_parameter("shade_rect", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	mat.set_shader_parameter("shade", ImageTexture.create_from_image(_shade_map(bounds, shapes.get("trees", []))))
	material = mat
	queue_redraw()


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## The shade under each tree, thrown a little to the right.
static func _shade_map(bounds: Rect2, trees: Array) -> Image:
	var size := Vector2i((bounds.size / SHADE_TEXEL).ceil())
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	for t in trees:
		var q: Vector2 = ((t as Vector2) + Vector2(9, 7) - bounds.position) / SHADE_TEXEL
		for y in range(maxi(0, int(q.y) - 3), mini(size.y, int(q.y) + 4)):
			for x in range(maxi(0, int(q.x) - 5), mini(size.x, int(q.x) + 6)):
				var k := 1.0 - smoothstep(0.2, 1.0, ((Vector2(x + 0.5, y + 0.5) - q) / Vector2(4.4, 1.9)).length())
				img.set_pixel(x, y, Color(maxf(k, img.get_pixel(x, y).r), 0, 0))
	return img
