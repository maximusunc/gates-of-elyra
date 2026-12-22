class_name ScratchGround
extends Node2D
## The floor of a SCRATCHBOARD world (Underroot): a black board with light scratched out of it
## (assets/scratch_ground.gdshader over one quad). A world asks for it with a "ground" entity whose render is
## "scratch"; WorldArt then puts this node under everything in place of its own floor and water, as it does
## FacetGround for Glintwold.
##
## This node bakes two small maps once per world and hands them over: the colour of the scratches (each region's own,
## with patches of moss), thinning out under the walls and round the trunks; and how far each point is from the
## nearest pool's edge (the same organic outline the pools' collision uses). The floor's scratches crowd together where
## the light is stronger, so the shader also reads MistVeil's light: `light_material()` is what the veil hands it to.
##
## Entity keys: "cuts" (the scratches' tile, tools/gen_underroot.py), "tile" (world px it covers), "cut" (the scratches'
## colour), "moss" (a patch's), "moss_scale", "moss_threshold", "region_mix", "amount", "ink", "water_cut".
##
## Cost: one quad and one uniform write a frame. Pure presentation.

const MAP_TEXEL := 10.0     # world px a texel of the two maps
const POOL_TEXEL := 4.0        # ...and of the pools, finer so a bank is a clean curve
const MARGIN := 900.0       # how far past the bounds the board goes on (black, uncut)
const WALL_SOFT := 16.0     # the floor's scratches fade out over this much beside a wall

var _rect := Rect2()
var _mat: ShaderMaterial
var _time := 0.0


## True if the art direction asks for a scratchboard floor.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "scratch"


## shapes = { ponds: [{ center, radius, seed }], walls: [Rect2], trees: [Vector2], regions: [{ rect, color }] }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/scratch_ground.gdshader")
	var tile := String(cfg.get("cuts", ""))
	if ResourceLoader.exists(tile):
		_mat.set_shader_parameter("cuts", load(tile))
	for key in ["tile", "amount"]:
		if cfg.has(key):
			_mat.set_shader_parameter(key, float(cfg[key]))
	for key in ["ink", "water_cut"]:
		if cfg.has(key):
			_mat.set_shader_parameter(key, WorldData.to_color(cfg[key]))
	var size := Vector2i((bounds.size / MAP_TEXEL).ceil())
	_mat.set_shader_parameter("map_rect", Vector4(bounds.position.x, bounds.position.y, size.x * MAP_TEXEL, size.y * MAP_TEXEL))
	_mat.set_shader_parameter("tone", ImageTexture.create_from_image(_tone_map(bounds, size, cfg, shapes)))
	_mat.set_shader_parameter("pools", ImageTexture.create_from_image(_pool_map(bounds, Vector2i(Vector2(size) * MAP_TEXEL / POOL_TEXEL), shapes.get("ponds", []))))
	material = _mat
	queue_redraw()


## The material the light is handed to (MistVeil.light_receivers).
func light_material() -> ShaderMaterial:
	return _mat


func _process(delta: float) -> void:
	_time += delta
	if _mat != null:
		_mat.set_shader_parameter("now", _time)


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## rgb: the scratches' colour; a: how freely the floor is cut.
func _tone_map(bounds: Rect2, size: Vector2i, cfg: Dictionary, shapes: Dictionary) -> Image:
	var cut := WorldData.to_color(cfg.get("cut", [0.81, 0.69, 0.57]))
	var moss := WorldData.to_color(cfg.get("moss", [0.42, 0.70, 0.56]))
	var mix_r := float(cfg.get("region_mix", 0.3))
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = float(cfg.get("moss_scale", 0.011)) * MAP_TEXEL
	var thresh := float(cfg.get("moss_threshold", 0.22))
	var regions: Array = shapes.get("regions", [])
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := bounds.position + Vector2(x + 0.5, y + 0.5) * MAP_TEXEL
			var c := cut
			for r in regions:
				if (r["rect"] as Rect2).has_point(p):
					var rc: Color = r["color"]
					var top := maxf(rc.r, maxf(rc.g, rc.b))
					c = cut.lerp(Color(rc.r / top, rc.g / top, rc.b / top) * 0.85, mix_r)
					break
			c = c.lerp(moss, smoothstep(thresh, thresh + 0.18, noise.get_noise_2d(x, y)))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	for w in shapes.get("walls", []):
		_thin(img, bounds, w, WALL_SOFT, 0.0)
	for t in shapes.get("trees", []):
		_thin(img, bounds, Rect2((t as Vector2) - Vector2(10, 4), Vector2(20, 8)), 14.0, 0.25)
	return img


## The floor is cut less (down to `least`) inside `box`, easing back over `soft` px round it.
static func _thin(img: Image, bounds: Rect2, box: Rect2, soft: float, least: float) -> void:
	var g := box.grow(soft)
	var lo := Vector2i(((g.position - bounds.position) / MAP_TEXEL).floor()).clamp(Vector2i.ZERO, img.get_size())
	var hi := Vector2i(((g.end - bounds.position) / MAP_TEXEL).ceil()).clamp(Vector2i.ZERO, img.get_size())
	for y in range(lo.y, hi.y):
		for x in range(lo.x, hi.x):
			var p := bounds.position + Vector2(x + 0.5, y + 0.5) * MAP_TEXEL
			var d := p.distance_to(p.clamp(box.position, box.end))
			var c := img.get_pixel(x, y)
			c.a = minf(c.a, lerpf(least, 1.0, clampf(d / soft, 0.0, 1.0)))
			img.set_pixel(x, y, c)


## r: world px to the nearest pool's edge (under 0 in the water; 64 and over is "no pool near").
static func _pool_map(bounds: Rect2, size: Vector2i, ponds: Array) -> Image:
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RH)
	img.fill(Color(64.0, 0, 0))
	for pd in ponds:
		var c: Vector2 = pd["center"]
		var radius := float(pd["radius"])
		var reach := radius * 1.25 + 40.0
		var lo := Vector2i(((c - Vector2(reach, reach) - bounds.position) / POOL_TEXEL).floor()).clamp(Vector2i.ZERO, size)
		var hi := Vector2i(((c + Vector2(reach, reach) - bounds.position) / POOL_TEXEL).ceil()).clamp(Vector2i.ZERO, size)
		for y in range(lo.y, hi.y):
			for x in range(lo.x, hi.x):
				var off := bounds.position + Vector2(x + 0.5, y + 0.5) * POOL_TEXEL - c
				var d := off.length() - WorldArt.organic_radius(off.angle(), radius, float(pd["seed"]))
				if d < img.get_pixel(x, y).r:
					img.set_pixel(x, y, Color(d, 0, 0))
	return img
