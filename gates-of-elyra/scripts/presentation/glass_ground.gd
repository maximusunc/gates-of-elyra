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
const SHORE_TEXEL := 8.0        # ...and per texel of the shore map: true distances, so a curve stays clean between texels
const MARGIN := 900.0

var _rect := Rect2()
var _mat: ShaderMaterial


## True if the art direction asks for a glass-painted floor.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "glass"


var shore_tex: ImageTexture = null   # how far each place is from the lake's edge, world px (under 0 in the water)...
var map_rect := Vector4()            # ...over this much of the world (x, y, w, h). Stillglass's night uses both


## shapes = { shore: the lake's one outline (PackedVector2Array; empty: its ponds), ponds: [{ center, radius, seed }], trees: [Vector2], big_trees: [Vector2], regions: [{ rect, color }] }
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
	var size := Vector2i((bounds.size / SHORE_TEXEL).ceil() * SHORE_TEXEL / MAP_TEXEL)
	map_rect = Vector4(bounds.position.x, bounds.position.y, size.x * MAP_TEXEL, size.y * MAP_TEXEL)
	_mat.set_shader_parameter("map_rect", map_rect)
	_mat.set_shader_parameter("tone", ImageTexture.create_from_image(_tone_map(bounds, size, cfg, shapes)))
	var shore: PackedVector2Array = shapes.get("shore", PackedVector2Array())
	shore_tex = ImageTexture.create_from_image(
		ScratchGround._pool_map(bounds, Vector2i(Vector2(size) * MAP_TEXEL / ScratchGround.POOL_TEXEL), shapes.get("ponds", [])) if shore.is_empty()
		else shore_map(bounds, Vector2i(Vector2(size) * MAP_TEXEL / SHORE_TEXEL), SHORE_TEXEL, shore))
	_mat.set_shader_parameter("pools", shore_tex)
	material = _mat
	queue_redraw()


## How far each texel is from one closed outline, world px, under 0 inside it. Each texel near the line is measured; the
## nearest stretch of the line is then handed from texel to texel, forward and back over the map, and each measures its own
## distance to it. Exact near the line, where it is drawn; a few px out at worst far out in the water, where it only drives
## a slow change of colour. Far cheaper than measuring every texel to every stretch.
static func shore_map(bounds: Rect2, size: Vector2i, texel: float, shore: PackedVector2Array) -> Image:
	const FAR := 64.0                        # nothing on land needs to know more than this
	var n := shore.size()
	var box := Rect2(shore[0], Vector2.ZERO)
	for p in shore:
		box = box.expand(p)
	box = box.grow(FAR)
	var lo := Vector2i(((box.position - bounds.position) / texel).floor()).clamp(Vector2i.ZERO, size)
	var hi := Vector2i(((box.end - bounds.position) / texel).ceil()).clamp(Vector2i.ZERO, size)
	var w := hi.x - lo.x
	var h := hi.y - lo.y
	var near := PackedInt32Array()
	near.resize(w * h)
	near.fill(-1)
	var dist := PackedFloat32Array()
	dist.resize(w * h)
	dist.fill(1.0e9)
	var origin := bounds.position + (Vector2(lo) + Vector2(0.5, 0.5)) * texel
	for i in n:
		var a := shore[i]
		var b := shore[(i + 1) % n]
		var s := Rect2(a, Vector2.ZERO).expand(b).grow(texel * 2.0)
		for y in range(maxi(0, int((s.position.y - origin.y) / texel)), mini(h, int((s.end.y - origin.y) / texel) + 1)):
			for x in range(maxi(0, int((s.position.x - origin.x) / texel)), mini(w, int((s.end.x - origin.x) / texel) + 1)):
				var p := origin + Vector2(x, y) * texel
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
				if d < dist[y * w + x]:
					dist[y * w + x] = d
					near[y * w + x] = i
	for sweep in 2:
		var step := 1 if sweep == 0 else -1
		for yy in h:
			var y := yy if sweep == 0 else h - 1 - yy
			for xx in w:
				var x := xx if sweep == 0 else w - 1 - xx
				var at := y * w + x
				var p := origin + Vector2(x, y) * texel
				var px := x - step
				var py := y - step
				if px >= 0 and px < w:
					_hand_on(near, dist, at, near[y * w + px], p, shore)
				if py >= 0 and py < h:
					_hand_on(near, dist, at, near[py * w + x], p, shore)
					if px >= 0 and px < w:
						_hand_on(near, dist, at, near[py * w + px], p, shore)
					if x + step >= 0 and x + step < w:
						_hand_on(near, dist, at, near[py * w + x + step], p, shore)
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RH)
	img.fill(Color(FAR, 0, 0))
	for y in h:
		for x in w:
			var d := dist[y * w + x]
			var wet := Geometry2D.is_point_in_polygon(origin + Vector2(x, y) * texel, shore)
			if wet:
				d = -d
			if d < FAR:
				img.set_pixel(lo.x + x, lo.y + y, Color(d, 0, 0))
	return img


static func _hand_on(near: PackedInt32Array, dist: PackedFloat32Array, at: int, i: int, p: Vector2, shore: PackedVector2Array) -> void:
	if i < 0 or i == near[at]:
		return
	var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, shore[i], shore[(i + 1) % shore.size()]))
	if d < dist[at]:
		dist[at] = d
		near[at] = i


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## rgb: the region's tint; a: the soft shade pooled under a tree.
static func _tone_map(bounds: Rect2, size: Vector2i, cfg: Dictionary, shapes: Dictionary) -> Image:
	var mix_r := float(cfg.get("region_mix", 0.15))
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for r in shapes.get("regions", []):
		var c := Color.WHITE.lerp(r["color"], mix_r)
		var box := Rect2((r["rect"] as Rect2).position - bounds.position, (r["rect"] as Rect2).size)
		img.fill_rect(Rect2i(Vector2i((box.position / MAP_TEXEL).round()), Vector2i((box.size / MAP_TEXEL).round())), Color(c.r, c.g, c.b, 0.0))
	for t in shapes.get("trees", []):
		_shade(img, size, (t as Vector2) + Vector2(5, 5) - bounds.position, Vector2(30.0, 12.5))
	for t in shapes.get("big_trees", []):
		_shade(img, size, (t as Vector2) + Vector2(10, 6) - bounds.position, Vector2(66.0, 25.0))
	return img


## The soft dark under a tree, `r` px across and down, kept in the map's alpha.
static func _shade(img: Image, size: Vector2i, q: Vector2, r: Vector2) -> void:
	for y in range(maxi(0, int((q.y - r.y) / MAP_TEXEL)), mini(size.y, int((q.y + r.y) / MAP_TEXEL) + 1)):
		for x in range(maxi(0, int((q.x - r.x) / MAP_TEXEL)), mini(size.x, int((q.x + r.x) / MAP_TEXEL) + 1)):
			var k := 1.0 - smoothstep(0.25, 1.0, ((Vector2(x + 0.5, y + 0.5) * MAP_TEXEL - q) / r).length())
			var c := img.get_pixel(x, y)
			if k > c.a:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, k))
