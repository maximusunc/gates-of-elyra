class_name WashGround
extends Node2D
## The floor of a WATERCOLOUR world (Ebbmere): sand floated on in washes (assets/wash_ground.gdshader over one quad), warm
## where it lies high and dry, cool and violet where the sea has lain, with the rings each tide left as it dried. A world asks
## for it with a "ground" entity whose render is "wash"; WorldArt then puts this node under everything in place of its own
## floor. The sea itself is TideLayer's, over it; both read the same seabed, so the drying rings run where the water's edge does.
##
## What the sea has left lies on it (`_scatter`): weed, driftwood and feathers along the line the high water reaches, shells
## and worm-casts on the flats, grass and thrift up on the dunes; the tide covers it like anything else.
##
## Entity keys: "sheet" and "soft" (tools/gen_ebbmere_wash.py), "colors" (any of the shader's colours by name), "litter" (the
## little pictures, CELL each, in LITTER's order).
##
## Cost: one quad, and the litter in blocks that are drawn once and culled; nothing per frame. Pure presentation.

const MARGIN := 900.0
const SHADE_TEXEL := 8.0
const CELL := Vector2(12, 11)
const BLOCK := 480.0
const STEP := 46.0
## Where on the sheet each thing is, 8 to a row.
const LITTER := ["cockle", "cockle_pink", "whelk", "razor", "scallop", "starfish", "wrack", "wrack_small", "pebbles", "driftchip",
	"lugworm", "pinholes", "marram", "thrift", "feather", "glass"]
## What lies where, by how high the sand is: [from, to, how likely a spot has something, { what: weight }].
const LIES := [
	[0.27, 0.46, 0.34, { "starfish": 2, "lugworm": 6, "pinholes": 5, "scallop": 3, "wrack_small": 2, "pebbles": 2, "glass": 1 }],
	[0.46, 0.71, 0.36, { "lugworm": 7, "pinholes": 6, "cockle": 6, "cockle_pink": 5, "razor": 4, "whelk": 3, "pebbles": 3, "scallop": 2 }],
	[0.71, 0.81, 0.86, { "wrack": 9, "wrack_small": 6, "driftchip": 5, "cockle": 4, "cockle_pink": 3, "feather": 2, "whelk": 2, "pebbles": 4, "glass": 1 }],
	[0.81, 2.0, 0.40, { "marram": 8, "thrift": 5, "pebbles": 2, "driftchip": 1 }],
]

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
	if cfg.has("litter") and not field.is_empty():
		_scatter(bounds, field, load(String(cfg["litter"])))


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


## Lay the litter out, the same every time.
func _scatter(bounds: Rect2, field: TideField, tex: Texture2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var blocks := {}
	var y := bounds.position.y
	while y < bounds.end.y:
		var x := bounds.position.x
		while x < bounds.end.x:
			var at := Vector2(x, y) + Vector2(rng.randf(), rng.randf()) * STEP
			var e := field.elev_at(at)
			for band in LIES:
				if e >= float(band[0]) and e < float(band[1]) and rng.randf() < float(band[2]) * (0.45 + 0.75 * absf(sin(at.x * 0.011 + 1.7 * sin(at.y * 0.013)))):
					var what := _pick(band[3], rng)
					for _i in (rng.randi_range(1, 3) if what in ["cockle", "cockle_pink", "pinholes", "wrack", "thrift"] else 1):
						var key := Vector2i((at / BLOCK).floor())
						if not blocks.has(key):
							blocks[key] = []
						(blocks[key] as Array).append([at.round(), LITTER.find(what), rng.randf() < 0.5])
						at += Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(7.0, 14.0)
			x += STEP
		y += STEP
	for key in blocks:
		var b := Litter.new()
		b.name = "Litter_%d_%d" % [key.x, key.y]
		b.tex = tex
		b.things = blocks[key]
		add_child(b)


static func _pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return String(k)
	return String(weights.keys()[0])


## One block of the shore's litter: drawn once, and left out while it's off screen.
class Litter extends Node2D:
	var tex: Texture2D
	var things: Array = []         # [at, which, turned round]

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _draw() -> void:
		var k := 1.0 / HiArt.scale_of(tex.resource_path)
		for t in things:
			var i: int = t[1]
			var size := Vector2(-CELL.x if t[2] else CELL.x, CELL.y)
			draw_texture_rect_region(tex, Rect2((t[0] as Vector2) - CELL * 0.5, size), Rect2(Vector2(i % 8, i / 8) * CELL * k, CELL * k))
