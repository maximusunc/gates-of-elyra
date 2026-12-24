class_name LitRoom
extends Node2D
## ONE ROOM of a world painted by light (LitHalls, docs/world-mediums-design.md, "The Ruin, painted by light"): a picture baked from 3D
## (tools/ruin3d) whose every light can be lit, dimmed or put out by itself. This knows the room's pictures and what its lights are
## doing, and draws it; LitHalls says which rooms are about, which one you're in, and who is in them.
##
## Its pictures are fetched a file at a time as you come near, and let go when you're far off.

const DIR := "res://assets/ruin_light/"
const UNIT := 28.0          # game px to one of the room's units
const LC := 0.6819984       # the camera leans 47 degrees back from straight down
const LS := 0.7313537
const FEET := 8
const POSTS := 18
const BESIDE := 8
const COME := 0.5           # seconds for a room to come up once its pictures are here
const HUES := { "day": Vector3(0.62, 0.90, 0.68), "sky": Vector3(0.40, 0.62, 0.55), "fire": Vector3(1.0, 0.44, 0.14),
	"gold": Vector3(1.0, 0.58, 0.24), "pale": Vector3(0.50, 0.85, 0.80), "sun": Vector3(1.0, 0.90, 0.76), "sky_out": Vector3(0.45, 0.56, 0.59) }

enum { FAR, COMING, HERE }

var id := ""
var data: Dictionary = {}
var centre := Vector2.ZERO
var area := Rect2()                        # its floor, in the world
var view := Rect2()                        # what its picture covers
var state := FAR
var level_of: Callable                     # (room id, light's name) -> 0..1
var flame := Vector4(0, 0, 1, 0)           # the carried flame, in this room's units
var beam := Vector4(0, 0, 1, 0)            # and the daylight that moves
var open := 0.0                            # how much of it has come up out of the dark
var stand := 0.0                           # how much its back wall stands up over the room behind: 1 while you're in it

var _files: Dictionary = {}                # uniform -> path
var _todo: Array = []
var _pics: Dictionary = {}
var _quad: ColorRect
var _mat: ShaderMaterial
var _over: ColorRect                       # itself again, over its neighbours, as far as it `stand`s
var _over_mat: ShaderMaterial
var _next: Array = []                      # the rooms its picture meets: [LitRoom, is it laid over that one]
var _flames: Array = []                    # [ColorRect, light index, its own number]
var _shafts: Array = []
var _now := PackedFloat32Array()
var level := PackedFloat32Array()
var _t := 0.0


## A place in the world, in a room's units (x right, y away from you).
static func units(at: Vector2, middle: Vector2) -> Vector2:
	return Vector2(at.x - middle.x, -(at.y - middle.y) / LC) / UNIT


## And back, for something `z` units up.
static func px(p: Vector2, z: float, middle: Vector2) -> Vector2:
	return middle + Vector2(p.x, -(p.y * LC + z * LS)) * UNIT


func setup(room: String) -> void:
	id = room
	name = "Lit_" + room
	data = JSON.parse_string(FileAccess.get_file_as_string(DIR + room + ".json"))
	var v: Array = data["view"]
	view = Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])
	centre = view.get_center()
	var r: Array = data["room"]
	area = Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
	_now.resize(8)
	level.resize(8)
	_files = { "colour": "colour.webp", "shape": "shape.webp", "light_a": "room_light_a.webp", "floor_a": "floor_light_a.webp" }
	if (data["lights"] as Array).size() > 4:
		_files.merge({ "light_b": "room_light_b.webp", "floor_b": "floor_light_b.webp" })
	if bool(data.get("mirror", true)):
		_files["heights"] = "height.json"
	visible = false


func outside() -> bool:
	return data.has("outside")


## Ask for its pictures: one is fetched at each `fetch`, so no frame has to unpack them all.
func want() -> void:
	if state == FAR:
		state = COMING
		_todo = _files.keys()


## True once a picture has been unpacked (enough for one frame). `now`: don't wait for it.
func fetch(now := false) -> bool:
	if state != COMING:
		return false
	var k: String = _todo[0]
	var path := DIR + id + "_" + String(_files[k])
	if k == "heights":
		_pics[k] = LitRoom.heights_from(path)
		_fetched()
		return true
	if not now and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		if ResourceLoader.load_threaded_request(path) == OK:
			return true
	if not now and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return true
	_pics[k] = ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED else load(path)
	_fetched()
	return true


func _fetched() -> void:
	_todo.pop_front()
	if _todo.is_empty():
		state = HERE
		_build()


## How high the room stands, exactly (half floats, squeezed: pack.py), for its mirrors.
static func heights_from(path: String) -> ImageTexture:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var w := int(d["w"])
	var h := int(d["h"])
	var raw := Marshalls.base64_to_raw(d["halves"]).decompress(w * h * 2, FileAccess.COMPRESSION_DEFLATE)
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RH, raw))


func finish() -> void:
	want()
	while state == COMING:
		fetch(true)


## Let its pictures go.
func forget() -> void:
	if state != HERE:
		return
	state = FAR
	visible = false
	open = 0.0
	for c in get_children():
		c.queue_free()
	_flames.clear()
	_shafts.clear()
	_pics.clear()
	_mat = null
	_quad = null
	_over = null
	_over_mat = null


func _build() -> void:
	for i in 8:
		_now[i] = _level(i)
	_mat = ShaderMaterial.new()
	_mat.shader = load(DIR + "room.gdshader")
	for k in ["colour", "shape", "heights", "light_a", "light_b"]:
		if _pics.has(k):
			_mat.set_shader_parameter(k, _pics[k])
	_describe(_mat)
	var posts := PackedVector4Array()
	for p in data["posts"]:
		posts.append(Vector4(p[0], p[1], p[2], p[3]))
	posts.resize(POSTS)
	_mat.set_shader_parameter("pillars", posts)
	_mat.set_shader_parameter("centre", centre)
	_mat.set_shader_parameter("fade", Vector4(0.86, 1.6, 0.86, 0.6) if outside() else Vector4(0.62, 0.5, 0.62, 0.9))
	_mat.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.end.x, area.end.y))
	_over_mat = _mat.duplicate()
	_over_mat.set_shader_parameter("over", true)
	_meet(_mat, false)
	_meet(_over_mat, true)
	_quad = LitRoom.rect(self, view, _mat, 0)
	_over = LitRoom.rect(self, _strip(), _over_mat, 1)
	_over.visible = false
	var fm := LitRoom.flame_material()
	for f in data["flames"]:
		var tip := LitRoom.px(Vector2(f[0], f[1]), f[2], centre)
		_flames.append([LitRoom.flame_rect(self, tip, f[3], fm, 3), int(f[4]) + 2, randf(), tip])
	for s in data.get("shafts", []):
		_shafts.append(LitRoom.shaft_rect(self, LitRoom.px(Vector2(s[0], s[1]), 0.0, centre), float(s[2])))


## Which rooms' pictures it meets, and which of them it's laid over (LitHalls draws them in one order that never changes).
func neighbours(all: Array) -> void:
	_next.clear()
	var under := true
	for r: LitRoom in all:
		if r == self:
			under = false
		elif r.view.intersects(view) and _next.size() < BESIDE:
			_next.append([r, under])


## The only part of it that's ever laid down twice: the back wall, as far down as the rooms behind reach over it.
func _strip() -> Rect2:
	var low := view.position.y
	for n in _next:
		var r: LitRoom = n[0]
		if r.area.end.y <= area.position.y:
			low = maxf(low, r.view.end.y)
	return Rect2(view.position, Vector2(view.size.x, low - view.position.y))


## Tell a material about those rooms: `every` one, or only the ones under this.
func _meet(m: ShaderMaterial, every: bool) -> void:
	var floors := PackedVector4Array()
	var views := PackedVector4Array()
	for n in _next:
		var r: LitRoom = n[0]
		if every or n[1]:
			var a := r.area if not (outside() and r.outside()) else Rect2(1e5, 1e5, 1, 1)      # (one wood in three pictures: they thin out over each other)
			floors.append(Vector4(a.position.x, a.position.y, a.end.x, a.end.y))
			views.append(Vector4(r.view.position.x, r.view.position.y, r.view.end.x, r.view.end.y))
	floors.resize(BESIDE)
	views.resize(BESIDE)
	m.set_shader_parameter("beside", floors)
	m.set_shader_parameter("beyond", views)


## How much of each of those has come up.
func _come(every: bool) -> PackedFloat32Array:
	var c := PackedFloat32Array()
	for n in _next:
		if every or n[1]:
			c.append((n[0] as LitRoom).open if (n[0] as LitRoom).visible else 0.0)
	c.resize(BESIDE)
	return c


## How much of something burning on its wall at `p` can be seen: not once the room behind is laid over that wall, nor behind the back
## wall of a room nearer us.
func _in_sight(p: Vector2) -> float:
	var v := 1.0
	for n in _next:
		var r: LitRoom = n[0]
		if not r.visible:
			continue
		if not n[1] and r.view.grow(-12.0).has_point(p):
			v = minf(v, lerpf(1.0, stand, r.open))
		if r.stand > 0.0:
			v = minf(v, lerpf(1.0, LitHalls.behind(p, r), r.stand))
	return v


static func flame_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "flame.gdshader")
	return m


static func rect(on: Node, r: Rect2, m: Material, z: int) -> ColorRect:
	var q := ColorRect.new()
	q.position = r.position
	q.size = r.size
	q.material = m
	q.z_index = z
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(q)
	return q


## Ten times the flame each way: the rest is its glow.
static func flame_side(size: float) -> float:
	return size * 2.1 * UNIT * LS * 10.0


static func flame_rect(on: Node, at: Vector2, size: float, m: ShaderMaterial, z: int) -> ColorRect:
	var side := flame_side(size)
	return rect(on, Rect2(at - Vector2(side * 0.5, side * 0.62), Vector2(side, side)), m, z)


## The shaft of day down through a hole in the roof, falling at `at`.
static func shaft_rect(on: Node, at: Vector2, wide: float) -> ColorRect:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "day.gdshader")
	return rect(on, Rect2(at + Vector2(-95, -330) * Vector2(wide, 1.0), Vector2(300 * wide, 400)), m, 7)


## Tell a material about the room: its size, its lights, where they are.
func _describe(m: ShaderMaterial) -> void:
	m.set_shader_parameter("span", Vector2(data["span"][0], data["span"][1]))
	m.set_shader_parameter("height", data["height"])
	m.set_shader_parameter("sun", Vector3(data["sun"][0], data["sun"][1], data["sun"][2]))
	var tint := PackedVector3Array()
	var at := PackedVector3Array()
	var lights: Array = data["lights"]
	for i in 8:
		if i >= lights.size():
			tint.append(Vector3.ZERO)
			at.append(Vector3(0, 0, 50))
			continue
		var l: Dictionary = lights[i]
		var hue := String(l.get("hue", "fire"))
		tint.append((HUES[hue] as Vector3) * float(data["scale"][i]) * float(l.get("gain", 1.0)))
		at.append(Vector3(l["pos"][0], l["pos"][1], l["pos"][2]))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("lamp_at", at)


## In a doorway: how much of the light on someone at `p` is this room's, when they stand in another's.
func light_too(m: ShaderMaterial, p: Vector2, much: float, fresh: bool) -> void:
	m.set_shader_parameter("also", much)
	m.set_shader_parameter("also_at", LitRoom.units(p, centre))
	m.set_shader_parameter("also_level", level)
	if not fresh:
		return
	for k in [["also_tint", "tint"], ["also_lamp", "lamp_at"], ["also_sun", "sun"]]:
		m.set_shader_parameter(k[0], _mat.get_shader_parameter(k[1]))
	m.set_shader_parameter("also_floor_a", _pics.get("floor_a"))
	m.set_shader_parameter("also_floor_b", _pics.get("floor_b"))
	m.set_shader_parameter("also_map", _floor_map())


func _floor_map() -> Vector4:
	var f: Array = data["floor"]
	return Vector4(-float(f[0]) * 0.5, f[2], f[0], f[1])


## Someone's or something's material, in this room's light from now on.
func light(m: ShaderMaterial) -> void:
	_describe(m)
	m.set_shader_parameter("shape", _pics.get("shape"))
	m.set_shader_parameter("floor_a", _pics.get("floor_a"))
	m.set_shader_parameter("floor_b", _pics.get("floor_b"))
	m.set_shader_parameter("floor_map", _floor_map())
	share(m)


func share(m: ShaderMaterial) -> void:
	m.set_shader_parameter("level", level)
	m.set_shader_parameter("flame", flame)
	m.set_shader_parameter("beam", beam)


func light_named(which: String) -> float:
	for i in (data["lights"] as Array).size():
		if String(data["lights"][i]["name"]) == which:
			return _now[i]
	return 0.0


func _level(i: int) -> float:
	var lights: Array = data["lights"]
	return clampf(float(level_of.call(id, String(lights[i]["name"]))), 0.0, 1.0) if i < lights.size() else 0.0


static func flicker(t: float, k: float) -> float:
	return 1.0 + 0.07 * sin(t * 9.0 + k * 3.1) + 0.05 * sin(t * 14.7 + k * 1.7) + 0.05 * sin(t * 3.3 + k)


## Its lights now, and who throws a shadow in it. `feet`: everyone standing in it, `shade`: you and your companion.
func tick(delta: float, feet: PackedVector4Array, shade: Array) -> void:
	_t += delta
	for i in 8:
		_now[i] = move_toward(_now[i], _level(i), delta * 1.4) if delta > 0.0 else _level(i)
		var e := smoothstep(0.0, 1.0, _now[i])
		if i == 0:
			e *= 0.92 + 0.08 * sin(_t * 0.31)          # thin cloud
		elif i > 1:
			e *= LitRoom.flicker(_t, float(i))
		level[i] = e
	_quad.color.a = open
	_over.color.a = open * stand
	_over.visible = _over.color.a > 0.0 and _over.size.y > 0.0
	for m: ShaderMaterial in ([_mat, _over_mat] if _over.visible else [_mat]):
		m.set_shader_parameter("come", _come(m == _over_mat))
		m.set_shader_parameter("feet", feet)
		m.set_shader_parameter("you", shade[0])
		m.set_shader_parameter("fox", shade[1])
		share(m)
	for f in _flames:
		var v: float = level[f[1]] * smoothstep(0.35, 0.5, level[f[1]]) * open * _in_sight(f[3])      # (a coal only glows)
		(f[0] as ColorRect).color = Color(v, f[2], 0)
		(f[0] as ColorRect).visible = v > 0.01
	for s: ColorRect in _shafts:
		s.material.set_shader_parameter("level", level[0] * open)
		s.visible = level[0] * open > 0.01
