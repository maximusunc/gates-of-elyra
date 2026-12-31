class_name PillowGround
extends Node2D
## The floor of a PILLOW world (Dozewood): one enormous duvet over one quad (assets/pillow_ground.gdshader). A world asks for it with a
## "ground" entity whose render is "pillow"; WorldArt then puts this node under everything in place of its own floor.
##
## It also keeps the world's warm light (assets/pillow_warm.gdshaderinc): the lamps, drawn into a small map, and the fire. The ponds are satin. Everything
## that stands or walks there reads the same (`material_for`), so a cushion by the fire is warm on the side that faces it. PillowWood
## (its director's helper) hands those out, moves the fire and says where everyone's feet are.
##
## Entity keys: "art", the folder with duvet.png and duvet_n.png; "fire" [x, y].
## Cost: one quad, two small maps drawn once (and again only when a lamp or a tree changes). Pure presentation.

const MARGIN := 700.0
const TEXEL := 8.0
const FEET := 24
const FLAT := 0.682
const LAMP_REST := 0.34        # a paper lamp nobody has lit (its first lights are the lamps', in the props' order)

var fire := Vector2.INF
var warmth := 0.4              # how high the big fire burns, 0..1 (FireView's say)
var brewing := false           # the kettle over it is singing
var _rect := Rect2()
var _map := Rect2()
var _shade: SubViewport        # the map (assets/pillow_warm.gdshaderinc)
var _glow: SubViewport         # the lamps
var _shadows: MultiMesh
var _small: MultiMesh
var _hides: ColorRect
var _lights: Array = []        # [where, how bright, how far]
var _mats: Dictionary = {}


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "pillow"


## What the ground needs to know of the spec: where its lamps are, what stands about and how big its shadow is, and the ponds' banks.
static func shapes(data: Dictionary, style: ArtStyle, rings: Array) -> Dictionary:
	var index := Sewn.index()
	var sizes: Dictionary = index["shadows"]
	var bulb := WorldData.to_vec2(index["bulb"])
	var props := style.entity("props")
	var lamps: Array = []
	var things: Array = []
	for t in data.get("trees", []):
		var s: Array = sizes.get(String(t[2]) if t is Array and t.size() > 2 else "round", [20, 60])
		things.append({ "pos": WorldData.to_vec2(t), "r": s[0], "h": s[1] })
	for t in data.get("border_trees", []):
		things.append({ "pos": WorldData.to_vec2(t), "r": sizes["round"][0], "h": sizes["round"][1] })
	for t: Dictionary in data.get("landmarks", []):
		things.append({ "pos": WorldData.to_vec2(t["position"]), "r": sizes["great"][0], "h": sizes["great"][1] })
	for p: Dictionary in data.get("props", []):
		var at := WorldData.to_vec2(p["position"])
		var n := picture_of(props, String(p.get("id", "")), String(p["type"]), at)
		at += shift_of(props, String(p["type"]))
		if sizes.has(n):
			things.append({ "pos": at, "r": sizes[n][0], "h": sizes[n][1] })
		if n == "lamp":
			lamps.append(at + Vector2(bulb.x, 0))
	var chimes: Dictionary = (data.get("hangout", {}) as Dictionary).get("chimes", {})
	if chimes.has("at"):
		things.append({ "pos": WorldData.to_vec2(chimes["at"]), "r": sizes["chimeframe"][0], "h": sizes["chimeframe"][1] })
	return { "lamps": lamps, "things": things, "ponds": rings }


## The picture a prop is drawn with: the props entity's "pictures", by its id or else its type, one of several by where it stands.
static func picture_of(props: Dictionary, id: String, type: String, at: Vector2) -> String:
	var all: Dictionary = props.get("pictures", {})
	var names: Array = all.get(id, all.get(type, [type]))
	return String(names[WorldData.variant_at(at, names.size())]) if not names.is_empty() else ""


## Where its foot goes, from the prop's own place ("shift", by type).
static func shift_of(props: Dictionary, type: String) -> Vector2:
	return WorldData.to_vec2((props.get("shift", {}) as Dictionary).get(type, [0, 0]))


## shapes = { lamps: [Vector2 (its bulb's spot on the ground)], things: [{ pos, r (how wide a shadow), h (how tall) }], ponds: [its bank] }
func build(bounds: Rect2, style: ArtStyle, what: Dictionary) -> void:
	show_behind_parent = true
	Sewn.ground = self
	_rect = bounds.grow(MARGIN)
	_map = bounds.grow(240.0)
	var cfg := style.entity("ground")
	if cfg.has("fire"):
		fire = WorldData.to_vec2(cfg["fire"])
	var size := Vector2i((_map.size / TEXEL).ceil())
	_map.size = Vector2(size) * TEXEL
	_shade = _map_view(size, "Shade")
	_glow = _map_view(size, "Lamps")
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.0042 * TEXEL
	noise.fractal_octaves = 2
	var cloth := _full(_shade, "shader_type canvas_item; render_mode unshaded; uniform sampler2D n; void fragment() { COLOR = vec4(1.0, clamp(0.42 + (texture(n, UV).r * 2.0 - 1.0) * 1.1, 0.0, 1.0), 1.0, 1.0); }")
	cloth.set_shader_parameter("n", ImageTexture.create_from_image(noise.get_image(size.x, size.y, false, false, false)))
	_full(_glow, "shader_type canvas_item; render_mode unshaded; void fragment() { COLOR = vec4(0.0, 0.0, 0.0, 1.0); }")
	_shadows = _many(_shade, "res://assets/pillow_shade.gdshader")
	_small = _many(_glow, "res://assets/pillow_lamp.gdshader")
	set_things(what.get("things", []))
	for l: Vector2 in what.get("lamps", []):
		add_light(l, LAMP_REST)
	var m := _lit("res://assets/pillow_ground.gdshader")
	var art := String(cfg["art"])
	m.set_shader_parameter("duvet", load(art + "duvet.png"))
	m.set_shader_parameter("duvet_n", load(art + "duvet_n.png"))
	m.set_shader_parameter("water", ImageTexture.create_from_image(_water_map(size, what.get("ponds", []))))
	material = m
	_mats["ground"] = m
	queue_redraw()


func _exit_tree() -> void:
	if Sewn.ground == self:
		Sewn.ground = null


func _enter_tree() -> void:
	if not _mats.is_empty():
		Sewn.ground = self


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


func _lit(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("lamps", _glow.get_texture())
	m.set_shader_parameter("map", _shade.get_texture())
	m.set_shader_parameter("map_rect", Vector4(_map.position.x, _map.position.y, _map.size.x, _map.size.y))
	m.set_shader_parameter("fire", fire if fire != Vector2.INF else Vector2(1e6, 1e6))
	return m


# ---- the maps: drawn by the GPU, once, and again only when something in them changes (a SubViewport is a picture we can draw into)

func _map_view(size: Vector2i, n: String) -> SubViewport:
	var v := SubViewport.new()
	v.name = n
	v.size = size
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var world := Node2D.new()             # what's put in here is where it is in the wood
	world.name = "World"
	world.transform = Transform2D(0.0, Vector2.ONE / TEXEL, 0.0, -_map.position / TEXEL)
	v.add_child(world)
	add_child(v)
	return v


func _full(v: SubViewport, code: String) -> ShaderMaterial:
	var r := ColorRect.new()
	r.position = _map.position
	r.size = _map.size
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	r.material = m
	v.get_node("World").add_child(r)
	return m


func _many(v: SubViewport, shader: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	mm.mesh = q
	var n := MultiMeshInstance2D.new()
	n.multimesh = mm
	n.material = ShaderMaterial.new()
	(n.material as ShaderMaterial).shader = load(shader)
	v.get_node("World").add_child(n)
	return mm


## What throws the moon's shadow, and stands in the fire's way.
func set_things(things: Array) -> void:
	_shadows.instance_count = things.size()
	var near := PackedVector4Array()
	for i in things.size():
		var t: Dictionary = things[i]
		_shadows.set_instance_transform_2d(i, Transform2D(0.0, t["pos"]))
		_shadows.set_instance_custom_data(i, Color(float(t["r"]), float(t["h"]), 0, 0))
		if fire != Vector2.INF and near.size() < 32 and (t["pos"] as Vector2).distance_to(fire) < 300.0 and t["pos"] != fire:
			var c: Vector2 = (t["pos"] - fire) / Vector2(1.0, FLAT)
			near.append(Vector4(c.x, c.y, float(t["r"]), 0.0))
	if not near.is_empty():
		if _hides == null:
			_hides = ColorRect.new()
			_hides.position = fire - Vector2(420, 420)
			_hides.size = Vector2(840, 840)
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/pillow_hides.gdshader")
			_hides.material = m
			_shade.get_node("World").add_child(_hides)
		var hm := _hides.material as ShaderMaterial
		hm.set_shader_parameter("count", near.size())
		near.resize(32)
		hm.set_shader_parameter("things", near)
	_shade.render_target_update_mode = SubViewport.UPDATE_ONCE


## A small light on the ground at `at` (a lamp, a cottage's fire), `level` bright: its number, for set_light.
func add_light(at: Vector2, level: float, reach := 150.0) -> int:
	_lights.append([at, level, reach])
	_small.instance_count = _lights.size()              # (which forgets what was in it)
	for i in _lights.size():
		_small.set_instance_transform_2d(i, Transform2D(0.0, _lights[i][0]))
		_small.set_instance_custom_data(i, Color(_lights[i][1], _lights[i][2], 0, 0))
	_glow.render_target_update_mode = SubViewport.UPDATE_ONCE
	return _lights.size() - 1


func set_light(i: int, level: float) -> void:
	if absf(float(_lights[i][1]) - level) < 0.004:
		return
	_lights[i][1] = level
	_small.set_instance_custom_data(i, Color(level, _lights[i][2], 0, 0))
	_glow.render_target_update_mode = SubViewport.UPDATE_ONCE


## How far inside a pond each spot is. Where two ponds meet the corner of land between them is rounded off.
func _water_map(size: Vector2i, rings: Array) -> Image:
	const DEEP := 48.0
	const BLEND := 14.0
	var img := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	var got: Dictionary = {}
	for ring: PackedVector2Array in rings:
		var c := Vector2.ZERO
		for p in ring:
			c += p
		c /= ring.size()
		var far := PackedFloat32Array()             # how far its bank is, all the way round
		far.resize(128)
		for i in 128:
			var way := Vector2.from_angle(TAU * i / 128.0)
			for j in ring.size():
				var hit: Variant = Geometry2D.segment_intersects_segment(c, c + way * 2000.0, ring[j], ring[(j + 1) % ring.size()])
				if hit != null:
					far[i] = maxf(far[i], c.distance_to(hit))
		var most := 0.0
		for f in far:
			most = maxf(most, f)
		var a := Vector2i(((c - Vector2.ONE * (most + DEEP) - _map.position) / TEXEL).floor()).clamp(Vector2i.ZERO, size)
		var b := Vector2i(((c + Vector2.ONE * (most + DEEP) - _map.position) / TEXEL).ceil()).clamp(Vector2i.ZERO, size)
		for y in range(a.y, b.y):
			for x in range(a.x, b.x):
				var p := _map.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * TEXEL - c
				var u := fposmod(p.angle() / TAU, 1.0) * 128.0
				var i := int(u) % 128
				var d := lerpf(far[i], far[(i + 1) % 128], u - floorf(u)) - p.length()
				if d < -DEEP:
					continue
				var key := y * size.x + x
				if got.has(key):
					var o: float = got[key]
					var h := maxf(BLEND - absf(d - o), 0.0) / BLEND
					d = maxf(d, o) + h * h * BLEND * 0.25
				got[key] = d
				img.set_pixel(x, y, Color(clampf(0.5 + d / (DEEP * 2.0), 0.0, 1.0), 0, 0))
	return img


## What all things of a sort share: "stands", "own" (painted with the fire's light on already), "walks" (people and animals).
func material_for(sort: String) -> ShaderMaterial:
	if not _mats.has(sort):
		var m := _lit("res://assets/pillow_actor.gdshader" if sort == "walks" else "res://assets/pillow_light.gdshader")
		if sort == "own":
			m.set_shader_parameter("own", 1.0)
		elif sort == "walks":
			m.set_shader_parameter("tone", load("res://assets/pals/pillow/tone.png"))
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
