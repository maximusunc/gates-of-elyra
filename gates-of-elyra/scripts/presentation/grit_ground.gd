class_name GritGround
extends Node2D
## The floor of a PASTEL-ON-SANDPAPER world (Hollowsong): sand, red earth, the dry riverbed and its pools rubbed over dark, rough paper
## (assets/grit_ground.gdshader over one quad), with the long shadows of a low western sun: the cliffs' come from their
## footprints and heights, and each tree and prop lays one of its own. A world asks for it with a "ground" entity whose render
## is "grit"; WorldArt then puts this node under everything in place of its own floor.
##
## Entity keys: "sheet" and "grit" (tools/gen_hollowsong_grit.py), "colors" (any of the shader's colours by name), "shadow" (one tree's shadow, a
## picture), "prop_shadows" ({ prop type: how wide, px }), "litter" (the little pictures, CELL each) and "scatter" (what lies about:
## [cell, weight] pairs).
##
## Cost: one quad, and the shadows and litter in blocks that are drawn once and culled; nothing per frame. Pure presentation.

const GRIT := "res://assets/sprites/grit/grit.png"
const MARGIN := 900.0
const TEXEL := 8.0
const REACH := 32.0                    # px either side of an edge the map can tell
const SUN := Vector2(0.55, 0.12)       # where a shadow falls, px a px of height
const CELL := Vector2(16, 12)
const BLOCK := 480.0
const STEP := 58.0

var _rect := Rect2()


## Plain shapes drawn as chalk on this paper (EchoRipples, the harps' strings, the swifts): the material to give their node.
static func chalk() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/grit_chalk.gdshader")
	mat.set_shader_parameter("grit", load(GRIT))
	return mat


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "grit"


## shapes = { cliffs: the spec's buildings, river: Rect2, ponds: [{center, radius}], trees: [Vector2], great_trees: [Vector2], props: [{type, position}] }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/grit_ground.gdshader")
	var sheet: Texture2D = load(String(cfg["sheet"]))
	mat.set_shader_parameter("sheet", sheet)
	mat.set_shader_parameter("grit", load(String(cfg["grit"])))
	var colors: Dictionary = cfg.get("colors", {})
	for key in colors:
		mat.set_shader_parameter(key, WorldData.to_color(colors[key]))
	var area := bounds.grow(TEXEL * 4)
	var img := map_of(area, shapes)
	mat.set_shader_parameter("map", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("map_rect", Vector4(area.position.x, area.position.y, img.get_width() * TEXEL, img.get_height() * TEXEL))
	material = mat
	queue_redraw()
	_lay(bounds, cfg, shapes, img, area)


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## How far inside a cliff's shadow, the riverbed and a pool each place is (0.5 + px / 64), a texel every TEXEL px.
static func map_of(area: Rect2, shapes: Dictionary) -> Image:
	var size := Vector2i((area.size / TEXEL).ceil())
	var data := PackedByteArray()
	data.resize(size.x * size.y * 3)
	for b in shapes.get("cliffs", []):
		var tall := float(b.get("h", 60))
		for t in b.get("tiers", []):
			tall += float(t.get("h", 0)) * 0.6
		for r in b.get("solid_rects", [b["rect"]]):
			var foot := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
			var sweep := SUN * minf(tall, 190.0)
			# the footprint slid along the sun: a hexagon, as the planes of its six sides
			var a := foot.position
			var e := foot.end
			var pts := PackedVector2Array([a, Vector2(e.x, a.y), Vector2(e.x, a.y) + sweep, e + sweep, Vector2(a.x, e.y) + sweep, Vector2(a.x, e.y)])
			_stamp(data, size, area, 0, foot.merge(Rect2(foot.position + sweep, foot.size)), func(p: Vector2) -> float: return _inside(p, pts))
	var river: Rect2 = shapes.get("river", Rect2())
	if river.has_area():
		var box := river.grow_individual(400, 0, 400, 0)
		_stamp(data, size, area, 1, box, func(p: Vector2) -> float: return minf(p.y - box.position.y, box.end.y - p.y))
	for pd in shapes.get("ponds", []):
		var c: Vector2 = pd["center"]
		var rad := float(pd["radius"])
		_stamp(data, size, area, 2, Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0), func(p: Vector2) -> float:
			return PondShape.radius_at((p - c).angle(), rad, PondShape.seed_for(c)) - p.distance_to(c))
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, data)


static func _stamp(data: PackedByteArray, size: Vector2i, area: Rect2, channel: int, box: Rect2, how_far: Callable) -> void:
	var lo := Vector2i(((box.grow(REACH).position - area.position) / TEXEL).floor()).clamp(Vector2i.ZERO, size)
	var hi := Vector2i(((box.grow(REACH).end - area.position) / TEXEL).ceil()).clamp(Vector2i.ZERO, size)
	for y in range(lo.y, hi.y):
		for x in range(lo.x, hi.x):
			var d: float = how_far.call(area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * TEXEL)
			var v := int(clampf(0.5 + d / (REACH * 2.0), 0.0, 1.0) * 255.0)
			var i := (y * size.x + x) * 3 + channel
			if v > data[i]:
				data[i] = v


## How far inside a convex outline (clockwise on screen), px.
static func _inside(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in pts.size():
		var a := pts[i]
		var along := (pts[(i + 1) % pts.size()] - a).normalized()
		best = minf(best, along.cross(p - a))
	return best


## The trees' and props' shadows, and what lies about, in culled blocks; the same every time.
func _lay(bounds: Rect2, cfg: Dictionary, shapes: Dictionary, img: Image, area: Rect2) -> void:
	var blocks := {}
	var put := func(at: Vector2, thing: Array) -> void:
		var key := Vector2i((at / BLOCK).floor())
		if not blocks.has(key):
			blocks[key] = []
		(blocks[key] as Array).append(thing)
	var shadow: Texture2D = load(String(cfg["shadow"])) if cfg.has("shadow") else null
	if shadow != null:
		var full := shadow.get_size() * HiArt.scale_of(String(cfg["shadow"]))
		for t in shapes.get("trees", []):
			put.call(t, [shadow, Rect2((t as Vector2) + Vector2(-5, 8 - full.y * 0.62), full), Rect2()])
		for t in shapes.get("great_trees", []):
			put.call(t, [shadow, Rect2((t as Vector2) + Vector2(-10, 8 - full.y * 1.24), full * 2.0), Rect2()])
		var widths: Dictionary = cfg.get("prop_shadows", {})
		for p in shapes.get("props", []):
			if widths.has(String(p.get("type", ""))):
				var at := WorldData.to_vec2(p["position"])
				var w := float(widths[String(p["type"])])
				var box := Vector2(w, w * full.y / full.x)
				put.call(at, [shadow, Rect2(at + Vector2(-w * 0.10, 6 - box.y * 0.5), box), Rect2()])
	if cfg.has("litter"):
		var litter: Texture2D = load(String(cfg["litter"]))
		var k := 1.0 / HiArt.scale_of(String(cfg["litter"]))
		var weights: Array = cfg.get("scatter", [])
		var total := 0.0
		for w in weights:
			total += float(w[1])
		var rng := RandomNumberGenerator.new()
		rng.seed = 7711
		var y := bounds.position.y
		while y < bounds.end.y and total > 0.0:
			var x := bounds.position.x
			while x < bounds.end.x:
				var at := Vector2(x + rng.randf() * STEP, y + rng.randf() * STEP)
				var pick := rng.randf() * total
				var often := rng.randf()
				var n := rng.randi_range(1, 3)
				var texel := Vector2i((at - area.position) / TEXEL)
				if often < 0.62 and texel.x < img.get_width() and texel.y < img.get_height() and img.get_pixelv(texel).b < 0.44:
					var cell := 0
					for w in weights:
						pick -= float(w[1])
						if pick <= 0.0:
							cell = int(w[0])
							break
					for _i in (n if cell < 3 else 1):
						put.call(at, [litter, Rect2(at - CELL * Vector2(0.5, 0.8), CELL), Rect2(Vector2(cell % 4, cell / 4) * CELL * k, CELL * k)])
						at += Vector2.from_angle(rng.randf() * TAU) * Vector2(13, 8)
				x += STEP
			y += STEP
	for key in blocks:
		var b := Block.new()
		b.name = "Lie_%d_%d" % [key.x, key.y]
		b.things = blocks[key]
		add_child(b)


## What lies in one square of the ground, drawn once.
class Block extends Node2D:
	var things: Array = []             # [picture, where, which part (no area: all of it)]

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _draw() -> void:
		for t in things:
			if (t[2] as Rect2).has_area():
				draw_texture_rect_region(t[0], t[1], t[2])
			else:
				draw_texture_rect(t[0], t[1], false)
