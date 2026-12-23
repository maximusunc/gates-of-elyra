class_name LitRoom
extends Node2D
## A ROOM PAINTED BY LIGHT (docs/world-mediums-design.md, "The Ruin, painted by light"): while you're in it, a room of the world is
## shown as a picture baked from 3D (tools/ruin3d) whose every light can be lit, dimmed or put out by itself, with everyone in it
## baked and lit the same way (LitFigure). Only what is DRAWN changes. The world under it (its walls, taps, puzzle, server and friends)
## carries on exactly as it was, and is simply covered: this lies over the pixel world, and the people in the room are lifted over this.
##
## The screen dips to dark for a moment as you go in or out. Beyond the room's picture there is only the dark.
## The world's director says how brightly each light burns (`level_of`, by the names in the room's json) and who carries a flame.

const DIR := "res://assets/ruin_light/"
const UNIT := 28.0          # game px to one of the room's units
const LC := 0.6819984       # the camera leans 47 degrees back from straight down
const LS := 0.7313537
const Z := 40               # over everything of the pixel world; its people go a little higher
const DIP := 0.22           # seconds to dark, and back
const FEET := 8
const POSTS := 18
const DAY := Vector3(0.62, 0.90, 0.68)
const SKY := Vector3(0.40, 0.62, 0.55)
const FIRE := Vector3(1.0, 0.44, 0.14)

var level_of: Callable = func(_name: String) -> float: return 1.0
var actors: Callable = func() -> Array: return []      # everyone else about: [Node2D]
var things: Callable = func() -> Array: return []      # what's lying about to be picked up: [PickupView]
var flames_carried: Callable = func() -> Array: return []   # where a flame is being carried: [Vector2 world px, height px]
var centre := Vector2.ZERO
var stage := Rect2()                       # stand in here and the room is shown
var data: Dictionary = {}
var shown := false

var _name := ""
var _you: Node2D
var _fox: Node2D
var _world_art: CanvasItem
var _quad: ColorRect
var _mats: Array = []                      # [WeakRef to a figure's material]
var _room_mat: ShaderMaterial
var _flame_mat: ShaderMaterial
var _flames: Array = []                    # [ColorRect, light index, px, its own number]
var _carried: ColorRect
var _day: ColorRect
var _dark: ColorRect
var _figs: Dictionary = {}                 # actor instance id -> LitFigure
var _now := PackedFloat32Array()
var _flame := Vector4(0, 0, 1, 0)
var _t := 0.0
var _dip := 0.0
var _off := false                          # switched off, or leaving
var _tint: CanvasModulate
var _pixel_tint := Color.WHITE


static func ready_for(room: String) -> bool:
	return ResourceLoader.exists(DIR + "room.gdshader") and FileAccess.file_exists(DIR + room + ".json") and LitFigure.has("you")


## A place in the world, in the room's units (x right, y away from you).
static func units(px: Vector2, middle: Vector2) -> Vector2:
	return Vector2(px.x - middle.x, -(px.y - middle.y) / LC) / UNIT


## And back, for something `z` units up.
static func px(p: Vector2, z: float, middle: Vector2) -> Vector2:
	return middle + Vector2(p.x, -(p.y * LC + z * LS)) * UNIT


## Whether to show the room, standing at `p`: a little sticky, so a step back and forth in a doorway doesn't flicker.
static func wants(p: Vector2, area: Rect2, already: bool) -> bool:
	return area.grow(10.0 if already else -2.0).has_point(p)


func setup(room: String, area: Rect2, you: Node2D, fox: Node2D, world_art: CanvasItem, tint: CanvasModulate) -> void:
	_name = room
	stage = area
	_you = you
	_fox = fox
	_world_art = world_art
	_tint = tint
	z_as_relative = false
	z_index = Z
	data = JSON.parse_string(FileAccess.get_file_as_string(DIR + room + ".json"))
	var v: Array = data["view"]
	centre = Vector2(v[0] + v[2], v[1] + v[3]) * 0.5
	for f in ["colour", "shape", "room_light_a", "room_light_b"]:
		ResourceLoader.load_threaded_request(DIR + "%s_%s.webp" % [room, f])
	visible = false


func _build() -> void:
	_now.resize(8)
	for i in 8:
		_now[i] = _level(i)
	_room_mat = material_for("room")
	var posts := PackedVector4Array()
	for p in data["posts"]:
		posts.append(Vector4(p[0], p[1], p[2], p[3]))
	posts.resize(POSTS)
	_room_mat.set_shader_parameter("pillars", posts)
	_room_mat.set_shader_parameter("centre", centre)
	_room_mat.set_shader_parameter("fade", Vector4(2.6, 0.7, 2.6, 2.2))
	_quad = _rect(Rect2(centre - Vector2(1500, 1100), Vector2(3000, 2200)), _room_mat, 0)
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = load(DIR + "flame.gdshader")
	for f in data["flames"]:
		_flames.append(_flame_rect(LitRoom.px(Vector2(f[0], f[1]), f[2], centre), f[3], int(f[4]) + 2, 1))
	var c := _flame_rect(Vector2.ZERO, 0.17, -1, 6)
	_carried = c[0]
	var dm := ShaderMaterial.new()
	dm.shader = load(DIR + "day.gdshader")
	var s := LitRoom.px(Vector2(data["shaft"][0], data["shaft"][1]), 0.0, centre)
	_day = _rect(Rect2(s + Vector2(-95, -330), Vector2(300, 400)), dm, 6)
	_carried.set_meta("px", c[2])


func _rect(r: Rect2, m: ShaderMaterial, z: int) -> ColorRect:
	var q := ColorRect.new()
	q.position = r.position
	q.size = r.size
	q.material = m
	q.z_index = z
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(q)
	return q


func _flame_rect(at: Vector2, size: float, which: int, z: int) -> Array:
	var side := size * 2.1 * UNIT * LS * 10.0          # ten times the flame each way: the rest is its glow
	var r := _rect(Rect2(at - Vector2(side * 0.5, side * 0.62), Vector2(side, side)), _flame_mat, z)
	return [r, which, side, randf()]


## A material that knows the room: its pictures, and what its lights are doing.
func material_for(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + kind + ".gdshader")
	var pic := func(f: String) -> Texture2D: return load(DIR + "%s_%s" % [_name, f])
	m.set_shader_parameter("shape", pic.call("shape.webp"))
	if kind == "room":
		m.set_shader_parameter("colour", pic.call("colour.webp"))
		m.set_shader_parameter("heights", pic.call("height.exr"))
		m.set_shader_parameter("light_a", pic.call("room_light_a.webp"))
		m.set_shader_parameter("light_b", pic.call("room_light_b.webp"))
	else:
		m.set_shader_parameter("floor_a", pic.call("floor_light_a.webp"))
		m.set_shader_parameter("floor_b", pic.call("floor_light_b.webp"))
		var f: Array = data["floor"]
		m.set_shader_parameter("floor_map", Vector4(-float(f[0]) * 0.5, f[2], f[0], f[1]))
	m.set_shader_parameter("span", Vector2(data["span"][0], data["span"][1]))
	m.set_shader_parameter("height", data["height"])
	m.set_shader_parameter("sun", Vector3(data["sun"][0], data["sun"][1], data["sun"][2]))
	var tint := PackedVector3Array()
	var at := PackedVector3Array()
	var full: Array = data.get("full", [])
	for i in 8:
		var l: Dictionary = data["lights"][i]
		tint.append((DAY if i == 0 else SKY if i == 1 else FIRE) * float(data["scale"][i]) * float(full[i] if i < full.size() else 1.0))
		at.append(Vector3(l["pos"][0], l["pos"][1], l["pos"][2]))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("lamp_at", at)
	if kind != "room":
		_mats.append(weakref(m))
		m.set_shader_parameter("level", _now)
		m.set_shader_parameter("flame", _flame)
	return m


## Show or stop showing it from now on (the switch). Off, the world is drawn as it always was.
func set_on(on: bool) -> void:
	_off = not on


## Switched off for good: the world as it was, and this gone.
func put_away() -> void:
	_put(false)
	queue_free()


## At once, with no dip to dark (screenshots, tests).
func settle() -> void:
	_dip = 0.0
	_put(not _off and wants(_you.position, stage, shown))
	if shown:
		_tick(0.0)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	var want := not _off and _you != null and wants(_you.position, stage, shown)
	if want != shown:
		_dip = minf(1.0, _dip + delta / DIP)
		if _dip >= 1.0:
			_put(want)
	elif _dip > 0.0:
		_dip = maxf(0.0, _dip - delta / (DIP * 1.5))
	_darken()
	if shown:
		_tick(delta)


func _darken() -> void:
	if _dip <= 0.0:
		if _dark != null:
			_dark.get_parent().visible = false
		return
	if _dark == null:
		var layer := CanvasLayer.new()     # over the world, under the HUD
		layer.layer = 0
		add_child(layer)
		_dark = ColorRect.new()
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_dark)
	_dark.get_parent().visible = true
	_dark.color = Color(0.012, 0.018, 0.016, smoothstep(0.0, 1.0, _dip))


## What's lying about in the room to be picked up: drawn its way too, for the things that have been made for it.
func _lay(on: bool) -> void:
	for t: Node2D in things.call():
		if not is_instance_valid(t) or not stage.has_point(t.position) or not LitFigure.has(t.kind):
			continue
		if on:
			LitFigure.dress(t, self).lie(t.kind)
			t.z_index = Z + 3
		elif t.has_meta("lit_body"):
			(t.get_meta("lit_body") as LitFigure).undress()
			t.z_index = 0


func _put(on: bool) -> void:
	if on == shown:
		return
	shown = on
	if on and _quad == null:
		_build()
	visible = on
	_lay(on)
	if _world_art != null:
		_world_art.visible = not on      # (covered anyway: no need to draw it)
	if on:
		_pixel_tint = _tint.color
	else:
		_tint.color = _pixel_tint
		for id in _figs.keys():
			_release(id)


func _release(id: int) -> void:
	var f: Variant = _figs[id]
	_figs.erase(id)
	if is_instance_valid(f):
		var a := (f as LitFigure).get_parent() as Node2D
		if a != null:
			a.z_index = 0
		(f as LitFigure).undress()


## Everyone standing in the room is drawn its way; anyone past its walls is left under the dark.
func _gather() -> Array:
	var here: Array = []
	var ids := {}
	for a: Variant in [_you, _fox] + (actors.call() as Array):
		if a == null or not is_instance_valid(a) or not (a as Node2D).visible or not stage.grow(24.0).has_point((a as Node2D).position):
			continue
		if a is CompanionView and not LitFigure.has((a as CompanionView).current_form_species()):
			continue
		here.append(a)
		var id: int = (a as Node).get_instance_id()
		ids[id] = true
		if not _figs.has(id):
			(a as Node2D).z_index = Z + 3
			_figs[id] = LitFigure.dress(a, self)
	for id in _figs.keys():
		if not ids.has(id):
			_release(id)
	return here


func _level(i: int) -> float:
	return clampf(float(level_of.call(String(data["lights"][i]["name"]))), 0.0, 1.0)


func _flicker(k: float) -> float:
	return 1.0 + 0.07 * sin(_t * 9.0 + k * 3.1) + 0.05 * sin(_t * 14.7 + k * 1.7) + 0.05 * sin(_t * 3.3 + k)


func _tick(delta: float) -> void:
	_t += delta
	_tint.color = Color.WHITE
	var here := _gather()
	var level := PackedFloat32Array()
	for i in 8:
		_now[i] = move_toward(_now[i], _level(i), delta * 1.4) if delta > 0.0 else _level(i)
		var e := smoothstep(0.0, 1.0, _now[i])
		if i == 0:
			e *= 0.92 + 0.08 * sin(_t * 0.31)          # thin cloud
		elif i > 1:
			e *= _flicker(float(i))
		level.append(e)
	# The nearest flame anyone's companion is carrying.
	var best := INF
	var held := Vector2.INF
	var high := 24.0
	for f in flames_carried.call():
		var d := (f[0] as Vector2).distance_to(_you.position)
		if d < best and stage.grow(60.0).has_point(f[0]):
			best = d
			held = f[0]
			high = f[1]
	if held != Vector2.INF:
		var u := LitRoom.units(held, centre)
		var to := Vector3(u.x, u.y - 0.25, high / UNIT / LS + 0.05 * sin(_t * 2.1))
		var from := Vector3(_flame.x, _flame.y, _flame.z)
		var p := to if _flame.w <= 0.01 or delta <= 0.0 else from.lerp(to, 1.0 - exp(-14.0 * delta))
		_flame = Vector4(p.x, p.y, p.z, move_toward(_flame.w, _flicker(9.0), delta * 4.0) if delta > 0.0 else 1.0)
	else:
		_flame.w = move_toward(_flame.w, 0.0, delta * 3.0)
	var feet := PackedVector4Array()
	var shade := [Vector4(0, 99, 0.1, 0.1), Vector4(0, 99, 0.1, 0.1)]
	for a: Node2D in here:
		var at := LitRoom.units(a.position, centre)
		var person := a is PlayerView
		if feet.size() < FEET:
			feet.append(Vector4(at.x, at.y, 0.55 if person else 0.45, 0.33 if person else 0.41))
		if a == _you:
			shade[0] = Vector4(at.x, at.y, 0.20, 1.18)
		elif a == _fox:
			shade[1] = Vector4(at.x, at.y, 0.20, 0.55)
	feet.resize(FEET)
	_room_mat.set_shader_parameter("feet", feet)
	_room_mat.set_shader_parameter("you", shade[0])
	_room_mat.set_shader_parameter("fox", shade[1])
	_share(_room_mat, level)
	for k in range(_mats.size() - 1, -1, -1):
		var m: ShaderMaterial = _mats[k].get_ref()
		if m == null:
			_mats.remove_at(k)
		else:
			_share(m, level)
	_day.material.set_shader_parameter("level", level[0])
	_day.visible = level[0] > 0.01
	for f in _flames:
		(f[0] as ColorRect).color = Color(level[f[1]], f[3], 0)
		(f[0] as ColorRect).visible = level[f[1]] > 0.01
	_carried.visible = _flame.w > 0.02
	if _carried.visible:
		var side: float = _carried.get_meta("px")
		_carried.position = LitRoom.px(Vector2(_flame.x, _flame.y), _flame.z, centre) - Vector2(side * 0.5, side * 0.62)
		_carried.color = Color(_flame.w, 0.37, 0)


func _share(m: ShaderMaterial, level: PackedFloat32Array) -> void:
	m.set_shader_parameter("level", level)
	m.set_shader_parameter("flame", _flame)
