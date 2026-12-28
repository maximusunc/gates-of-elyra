class_name PillowGround
extends Node2D
## The floor of a PILLOW world (Dozewood): one enormous duvet over one quad (assets/pillow_ground.gdshader). A world asks for it with a
## "ground" entity whose render is "pillow"; WorldArt then puts this node under everything in place of its own floor.
##
## It also keeps the world's warm light (assets/pillow_warm.gdshaderinc): the lamps, worked out once into a small map, and the fire. Everything
## that stands or walks there reads the same (`material_for`), so a cushion by the fire is warm on the side that faces it. PillowWood
## (its director's helper) hands those out, moves the fire and says where everyone's feet are.
##
## Entity keys: "art", the folder with duvet.png and duvet_n.png; "fire" [x, y].
## Cost: one quad, two small maps made once. Pure presentation.

const MARGIN := 700.0
const TEXEL := 8.0
const FEET := 24
const FLAT := 0.682

var fire := Vector2.INF
var _rect := Rect2()
var _map := Rect2()
var _lamps: Texture2D
var _mats: Dictionary = {}


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "pillow"


## What the ground needs to know of the spec: where its lamps are, and what stands about and how big its shadow is.
static func shapes(data: Dictionary) -> Dictionary:
	var index := WorldData.load_json("res://data/dz_pillow.json")
	var sizes: Dictionary = index["shadows"]
	var bulb := WorldData.to_vec2(index["bulb"])
	var lamps: Array = []
	var things: Array = []
	for t in data.get("trees", []):
		var s: Array = sizes.get(String(t[2]) if t is Array and t.size() > 2 else "round", [20, 60])
		things.append({ "pos": WorldData.to_vec2(t), "r": s[0], "h": s[1] })
	for p: Dictionary in data.get("props", []):
		var at := WorldData.to_vec2(p["position"])
		if sizes.has(p["type"]):
			things.append({ "pos": at, "r": sizes[p["type"]][0], "h": sizes[p["type"]][1] })
		if p["type"] == "lamp":
			lamps.append(at + Vector2(bulb.x, 0))
	return { "lamps": lamps, "things": things }


## shapes = { lamps: [Vector2 (its bulb's spot on the ground)], things: [{ pos, r (how wide a shadow), h (how tall) }] }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	_map = bounds.grow(240.0)
	var cfg := style.entity("ground")
	if cfg.has("fire"):
		fire = WorldData.to_vec2(cfg["fire"])
	var size := Vector2i((_map.size / TEXEL).ceil())
	_map.size = Vector2(size) * TEXEL
	_lamps = ImageTexture.create_from_image(_lamp_map(size, shapes))
	var m := _lit("res://assets/pillow_ground.gdshader")
	var art := String(cfg["art"])
	m.set_shader_parameter("duvet", load(art + "duvet.png"))
	m.set_shader_parameter("duvet_n", load(art + "duvet_n.png"))
	m.set_shader_parameter("map", ImageTexture.create_from_image(_shade_map(size, shapes)))
	material = m
	_mats["ground"] = m
	queue_redraw()


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


func _lit(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("lamps", _lamps)
	m.set_shader_parameter("map_rect", Vector4(_map.position.x, _map.position.y, _map.size.x, _map.size.y))
	m.set_shader_parameter("fire", fire if fire != Vector2.INF else Vector2(1e6, 1e6))
	return m


## What all things of a sort share: "stands", "own" (painted with the fire's light on already), "walks" (people and animals).
func material_for(sort: String) -> ShaderMaterial:
	if not _mats.has(sort):
		var m := _lit("res://assets/pillow_actor.gdshader" if sort == "walks" else "res://assets/pillow_light.gdshader")
		if sort == "own":
			m.set_shader_parameter("own", 1.0)
		_mats[sort] = m
	return _mats[sort]


## How high the fire burns this moment.
func set_blaze(k: float) -> void:
	for sort: String in _mats:
		(_mats[sort] as ShaderMaterial).set_shader_parameter("blaze", k)


## Where the duvet is pressed down: [x, y, how wide, how deep] each.
func set_feet(at: PackedVector4Array) -> void:
	var m := _mats["ground"] as ShaderMaterial
	m.set_shader_parameter("count", mini(at.size(), FEET))
	if not at.is_empty():
		var box := Rect2(at[0].x, at[0].y, 0, 0)
		for f in at:
			box = box.expand(Vector2(f.x, f.y))
		box = box.grow(72.0)
		m.set_shader_parameter("about", Vector4(box.position.x, box.position.y, box.end.x, box.end.y))
		at.resize(FEET)
		m.set_shader_parameter("feet", at)


## The footprints in view (PillowPrints' map) and the part of the world they're in.
func set_prints(map: Texture2D, box: Rect2) -> void:
	var m := _mats["ground"] as ShaderMaterial
	m.set_shader_parameter("prints", map)
	m.set_shader_parameter("prints_rect", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))


func _lamp_map(size: Vector2i, shapes: Dictionary) -> Image:
	var sum := PackedVector3Array()
	sum.resize(size.x * size.y)
	const REACH := 150.0
	for l: Vector2 in shapes.get("lamps", []):
		var a := Vector2i(((l - Vector2(REACH, REACH) - _map.position) / TEXEL).floor()).clamp(Vector2i.ZERO, size)
		var b := Vector2i(((l + Vector2(REACH, REACH) - _map.position) / TEXEL).ceil()).clamp(Vector2i.ZERO, size)
		for y in range(a.y, b.y):
			for x in range(a.x, b.x):
				var d := (l - _map.position - (Vector2(x, y) + Vector2(0.5, 0.5)) * TEXEL) / Vector2(1.0, FLAT)
				var far := d.length()
				var k := 1.1 / (1.0 + far * far / 1500.0) * smoothstep(REACH, REACH * 0.5, far)
				if k > 0.0:
					var to := d / sqrt(far * far + 1600.0)
					sum[y * size.x + x] += Vector3(to.x, to.y, 1.0) * k
	var things: Array = shapes.get("things", []).filter(func(t: Dictionary) -> bool: return fire != Vector2.INF and (t["pos"] as Vector2).distance_to(fire) < 300.0)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var s := sum[y * size.x + x]
			var p := _map.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * TEXEL
			var hid := 1.0
			var out := (p - fire) / Vector2(1.0, FLAT)
			if out.length_squared() < 420.0 * 420.0:
				for t in things:                       # what the fire can't see past
					var c: Vector2 = (t["pos"] - fire) / Vector2(1.0, FLAT)
					var way := c.normalized()
					var on := out.dot(way) - c.length()
					if on > 0.0:
						hid *= 1.0 - 0.8 * smoothstep(0.0, 10.0, on) * smoothstep(float(t["r"]) * (1.05 + on / 160.0), float(t["r"]) * 0.45, absf(out.cross(way))) * smoothstep(220.0, 40.0, on)
			var k := maxf(s.z, 0.0001)
			img.set_pixel(x, y, Color(0.5 + 0.5 * s.x / k, 0.5 + 0.5 * s.y / k, clampf(s.z, 0.0, 1.0), hid))
	return img


## r: the moon's shadow of whatever stands there (it comes from high on the left), g: the cloth's colour, slowly changing.
func _shade_map(size: Vector2i, shapes: Dictionary) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.0042
	noise.fractal_octaves = 2
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var dark := PackedFloat32Array()
	dark.resize(size.x * size.y)
	for t: Dictionary in shapes.get("things", []):
		var r := float(t["r"])
		var h := float(t["h"])
		var from: Vector2 = t["pos"]
		var along := Vector2(0.62, 0.10) * h
		var box := Rect2(from, Vector2.ZERO).expand(from + along).grow(r + 14.0)
		var a := Vector2i(((box.position - _map.position) / TEXEL).floor()).clamp(Vector2i.ZERO, size)
		var b := Vector2i(((box.end - _map.position) / TEXEL).ceil()).clamp(Vector2i.ZERO, size)
		for y in range(a.y, b.y):
			for x in range(a.x, b.x):
				var p := _map.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * TEXEL
				var u := clampf((p - from).dot(along) / maxf(along.length_squared(), 1.0), 0.0, 1.0)
				var d := ((p - from - along * u) / Vector2(1.0, 0.72)).length()
				var k := smoothstep(r + 12.0, r * 0.35, d) * (0.85 - 0.25 * u)
				var i := y * size.x + x
				dark[i] = 1.0 - (1.0 - dark[i]) * (1.0 - k)
	for y in size.y:
		for x in size.x:
			var p := _map.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * TEXEL
			img.set_pixel(x, y, Color(dark[y * size.x + x], clampf(0.42 + noise.get_noise_2dv(p / Vector2(1.0, 0.75)) * 1.1, 0.0, 1.0), 0.0))
	return img
