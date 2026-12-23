extends Node2D
## The Ruin's Gallery, painted by light: ONE TEST ROOM, to walk about in and judge (docs/world-mediums-design.md). It stands alone:
## open gallery_test.tscn and press F6. No server, and nothing in the real Ruin uses it.
##
## The room is one quad. What its stones are, and what each fixed light does to them, was worked out ahead (tools/ruin3d); the shader
## adds the lights up at whatever brightness they have now, and works out the flame your companion carries, with its shadows, live.

const Room := preload("res://ruin_light/gallery_room.gd")
const ART := "res://ruin_light/art/"
const SPEED := 4.2                 # units a second: the game's own walk
const COLOURS := [Vector3(0.62, 0.90, 0.68), Vector3(0.40, 0.62, 0.55), Vector3(1.0, 0.44, 0.14), Vector3(1.0, 0.44, 0.14),
	Vector3(1.0, 0.44, 0.14), Vector3(1.0, 0.44, 0.14), Vector3(1.0, 0.40, 0.12), Vector3(1.0, 0.50, 0.19)]
const FULL := [1.0, 0.58, 1.25, 1.25, 1.25, 1.25, 0.85, 1.5]
const NAMES := ["", "", "the first keeper's candles", "the second keeper's candles", "the waiting wolf's candles",
	"the last keeper's candles", "the brazier", "the lamp"]

var data: Dictionary
var lit := [1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0]    # what each light is heading for
var now := [1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0]
var lamp_at: Array[Vector3] = []
var you := Vector2(-1.1, -2.6)
var fox := Vector2(0.7, -3.2)
var you_v := Vector2.ZERO
var fox_v := Vector2.ZERO
var you_face := Vector2(0.5, -1)
var fox_face := Vector2(1, -0.2)
var stride := 0.0
var trot := 0.0
var errand := -1                   # the light your companion has been sent to
var still := 0.0
var t := 0.0
var flame := Vector4(1.4, -3.3, 1.0, 1.0)
var carrying := 1.0
var _goal := Vector2.INF
var _held := -1.0                  # how long the screen has been held
var _mats: Array[ShaderMaterial] = []
var _figs := {}
var _mirrors := {}                 # their reflections in the standing water
var _flames: Array = []            # [node, light index]
var _flame_mat: ShaderMaterial
var _day: ColorRect
var _cam: Camera2D
var _hint: Label
var _fps: Label
var _hint_left := 9.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.012, 0.018, 0.016))
	data = JSON.parse_string(FileAccess.get_file_as_string("res://ruin_light/room.json"))
	for l in data["lights"]:
		lamp_at.append(Vector3(l["pos"][0], l["pos"][1], l["pos"][2]))
	var size := Vector2(data["ux"], data["uv"]) * Room.UNIT
	var room := ColorRect.new()
	room.size = size
	room.position = -size * 0.5
	room.material = _light_material("room", { "colour": "room_colour", "shape": "room_shape", "light_a": "room_light_a", "light_b": "room_light_b" })
	add_child(room)
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = load("res://ruin_light/flame.gdshader")
	for f in data["flames"]:
		_add_flame(Vector2(f[0], f[1]), f[2], f[3], int(f[4]) + 2)
	room.material.set_shader_parameter("heights", load(ART + "room_height.exr"))
	var folk := Node2D.new()
	folk.y_sort_enabled = true
	add_child(folk)
	for who in ["you", "fox"]:
		var s := Sprite2D.new()
		s.texture = load(ART + who + "_colour.png")
		var cell: Array = data["cells"][who]
		s.hframes = int(cell[3])
		s.vframes = 5
		s.centered = false
		var k: float = cell[1] * Room.UNIT / (s.texture.get_height() / 5.0)
		s.scale = Vector2(k, k)
		s.offset = Vector2(-cell[0] * 0.5, -(cell[1] - cell[2])) * Room.UNIT / k
		s.material = _light_material("figure", { "form": who + "_shape", "shape": "room_shape", "floor_a": "floor_light_a", "floor_b": "floor_light_b" })
		s.material.set_shader_parameter("own", 1.0 if who == "fox" else 0.0)
		s.material.set_shader_parameter("grain", k)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		folk.add_child(s)
		_figs[who] = s
		var r: Sprite2D = s.duplicate()
		r.material = _light_material("figure", { "form": who + "_shape", "shape": "room_shape", "colour": "room_colour", "floor_a": "floor_light_a", "floor_b": "floor_light_b" })
		r.material.set_shader_parameter("mirror", 1.0)
		r.material.set_shader_parameter("grain", k)
		r.scale.y = -k
		add_child(r)
		move_child(r, 1)
		_mirrors[who] = r
	_add_flame(Vector2.ZERO, 0.0, 0.16, -1)
	_day = ColorRect.new()
	_day.size = Vector2(430, 360)
	_day.position = Vector2(-235, -224)
	_day.material = ShaderMaterial.new()
	_day.material.shader = load("res://ruin_light/day.gdshader")
	_day.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_day)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cam = Camera2D.new()
	_cam.limit_left = int(-size.x * 0.5)
	_cam.limit_right = int(size.x * 0.5)
	_cam.limit_top = int(-size.y * 0.5)
	_cam.limit_bottom = int(size.y * 0.5)
	add_child(_cam)
	_build_hud()
	_tick(0.0)


func _light_material(kind: String, tex: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://ruin_light/%s.gdshader" % kind)
	for k in tex:
		m.set_shader_parameter(k, load(ART + tex[k] + ".png"))
	m.set_shader_parameter("span", Vector2(data["ux"], data["uv"]))
	m.set_shader_parameter("height", data["height"])
	m.set_shader_parameter("sun", Vector3(data["sun"][0], data["sun"][1], data["sun"][2]))
	var tint := PackedVector3Array()
	for i in 8:
		tint.append(COLOURS[i] * float(data["scale"][i]) * FULL[i])
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("lamp_at", PackedVector3Array(lamp_at))
	m.set_shader_parameter("pillars", PackedVector4Array(Room.POSTS))
	_mats.append(m)
	return m


func _add_flame(p: Vector2, z: float, size: float, which: int) -> void:
	var r := ColorRect.new()          # ten times the flame each way: the rest is its glow
	var px := size * 2.1 * Room.UNIT * Room.LS * 10.0
	r.size = Vector2(px, px)
	r.position = Room.to_px(p, z) - Vector2(px * 0.5, px * 0.62)
	r.material = _flame_mat
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	_flames.append([r, which, randf(), px])


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hint = Label.new()
	_hint.text = "Walk with the arrow keys, or hold where you want to go. Tap candles, the brazier or the lamp to send your fox."
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -30
	_hint.offset_bottom = -10
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hint.add_theme_constant_override("outline_size", 4)
	layer.add_child(_hint)
	var row := HBoxContainer.new()
	row.position = Vector2(8, 8)
	layer.add_child(row)
	for b in [["Daylight", func(): lit[0] = 1.0 - lit[0]], ["Fox's flame", func(): carrying = 1.0 - carrying], ["All lights", _all]]:
		var q := Button.new()
		q.text = b[0]
		q.focus_mode = Control.FOCUS_NONE
		q.add_theme_font_size_override("font_size", 10)
		q.pressed.connect(b[1])
		row.add_child(q)
	_fps = Label.new()
	_fps.add_theme_font_size_override("font_size", 9)
	_fps.modulate = Color(1, 1, 1, 0.6)
	row.add_child(_fps)


func _all() -> void:
	var any := false
	for i in range(2, 8):
		any = any or lit[i] < 0.5
	for i in range(2, 8):
		lit[i] = 1.0 if any else 0.0


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_held = 0.0
		else:
			if _held >= 0.0 and _held < 0.25:
				_tap(get_global_mouse_position())
			else:
				_goal = Vector2.INF
			_held = -1.0


func _tap(px: Vector2) -> void:
	var near := 30.0
	var which := -1
	for i in range(2, 8):
		var d := px.distance_to(Room.to_px(Vector2(lamp_at[i].x, lamp_at[i].y), lamp_at[i].z))
		if d < near:
			near = d
			which = i
	if which >= 0:
		errand = which
		_say("Your fox goes to %s." % NAMES[which])
		return
	_goal = Room.to_room(px).clamp(Room.MIN, Room.MAX)


func _say(s: String) -> void:
	_hint.text = s
	_hint_left = 4.0


func _process(delta: float) -> void:
	_tick(minf(delta, 0.05))


func _tick(dt: float) -> void:
	t += dt
	_walk(dt)
	_companion(dt)
	_lights(dt)
	_cam.position = _cam.position.lerp(Room.to_px(you, 2.2), 1.0 - exp(-5.0 * dt)) if dt > 0.0 else Room.to_px(you, 2.2)
	_pose("you", you, you_face, 0 if you_v.length() < 0.4 else 1 + int(fposmod(stride, 1.0) * 8.0) % 8)
	_pose("fox", fox, fox_face, int(t * 6.0) % 8 if fox_v.length() < 0.35 else 8 + int(fposmod(trot, 1.0) * 8.0) % 8)
	for m in _mats:
		m.set_shader_parameter("flame", flame)
		m.set_shader_parameter("you", Vector4(you.x, you.y, 0.20, 1.18))
		m.set_shader_parameter("fox", Vector4(fox.x, fox.y, 0.20, 0.55))
	_hint_left -= dt
	_hint.modulate.a = clampf(_hint_left, 0.0, 1.0)
	_fps.text = "  %d fps" % Engine.get_frames_per_second()


func _walk(dt: float) -> void:
	var way := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	way += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if _held >= 0.0:
		_held += dt
		if _held > 0.25:
			_goal = Room.to_room(get_global_mouse_position()).clamp(Room.MIN, Room.MAX)
	if way.length() > 0.1:
		_goal = Vector2.INF
	elif _goal != Vector2.INF:
		var d := Room.to_px(_goal) - Room.to_px(you)
		if d.length() < 5.0:
			_goal = Vector2.INF
		else:
			way = (Room.to_px(Room.steer(you, _goal, 0.1)) - Room.to_px(you)).normalized()
	way = way.limit_length(1.0)
	# The same speed across the screen whichever way you go, as in the rest of the game.
	you_v = you_v.lerp(Vector2(way.x, -way.y / Room.LC) * SPEED, 1.0 - exp(-12.0 * dt))
	var was := you
	you = Room.settle(you + you_v * dt)
	if dt > 0.0:
		you_v = you_v.lerp((you - was) / dt, 0.5)
	if way.length() > 0.1:
		you_face = Vector2(way.x, way.y)
		still = 0.0
	still += dt
	stride += Room.to_px(you).distance_to(Room.to_px(was)) / (1.55 * Room.UNIT)


func _companion(dt: float) -> void:
	var to := fox
	var fast := SPEED * 1.12
	if errand >= 0:
		var l := lamp_at[errand]
		to = Room.settle(Vector2(l.x - signf(l.x) * (0.8 if errand >= 6 else 0.0), minf(l.y - (0.9 if errand != 7 else 0.2), Room.MAX.y)))
		if fox.distance_to(to) < 0.35:
			lit[errand] = 1.0 - lit[errand] if carrying > 0.5 else 0.0
			fox_face = Vector2(l.x - fox.x, -(l.y - fox.y))
			errand = -1
			still = 0.0
	else:
		var f := Vector2(you_face.x, -you_face.y).normalized()
		to = you + f * 1.5 + f.orthogonal() * 0.75       # just ahead and to one side, where its light is some use to you
		if you_v.length() < 0.5:
			to = fox if fox.distance_to(you) < 2.3 else you + (fox - you).normalized() * 1.7
			fast = SPEED * 0.7
			if still > 5.0 and carrying > 0.5:           # left to itself, it sees to a light that has gone out
				var best := 7.0
				for i in range(2, 8):
					var d := fox.distance_to(Vector2(lamp_at[i].x, lamp_at[i].y))
					if lit[i] < 0.5 and d < best:
						best = d
						errand = i
	var gap := fox.distance_to(to)
	var was := fox
	if gap > 0.12:
		fox = Room.steer(fox, to, fast * clampf(gap / 0.9, 0.25, 1.25) * dt)
	if dt > 0.0:
		fox_v = fox_v.lerp((fox - was) / dt, 1.0 - exp(-10.0 * dt))
	if fox_v.length() > 0.5:
		var want := Vector2(fox_v.x, -fox_v.y * Room.LC).normalized()
		fox_face = Vector2.from_angle(rotate_toward(fox_face.angle(), want.angle(), 9.0 * dt))
	trot += Room.to_px(fox).distance_to(Room.to_px(was)) / (1.75 * Room.UNIT)
	# The flame floats a little ahead of its nose, and lags as it turns.
	var ahead := Vector2(fox_face.x, -fox_face.y).normalized()
	var at := Vector3(fox.x + ahead.x * 0.85, fox.y + ahead.y * 0.85, 0.95 + 0.05 * sin(t * 2.1))
	var p := Vector3(flame.x, flame.y, flame.z).lerp(at, 1.0 - exp(-9.0 * dt)) if dt > 0.0 else at
	var glow := move_toward(flame.w, carrying * _flicker(9.0) , dt * 4.0) if dt > 0.0 else 1.0
	flame = Vector4(p.x, p.y, p.z, glow)


func _flicker(seed_: float) -> float:
	return 1.0 + 0.07 * sin(t * 9.0 + seed_ * 3.1) + 0.05 * sin(t * 14.7 + seed_ * 1.7) + 0.05 * sin(t * 3.3 + seed_)


func _lights(dt: float) -> void:
	var level := PackedFloat32Array()
	for i in 8:
		now[i] = move_toward(now[i], lit[i], dt * (0.45 if i == 0 else 1.6))
		var e := smoothstep(0.0, 1.0, float(now[i]))
		if i == 0:
			e *= 0.94 + 0.06 * sin(t * 0.31)      # thin cloud
		elif i > 1:
			e *= _flicker(float(i))
		level.append(e)
	level[1] = 0.45 + 0.55 * smoothstep(0.0, 1.0, float(now[0]))
	for m in _mats:
		m.set_shader_parameter("level", level)
	_day.material.set_shader_parameter("level", level[0])
	for f in _flames:
		var r: ColorRect = f[0]
		if f[1] < 0:
			r.position = Room.to_px(Vector2(flame.x, flame.y), flame.z) - Vector2(f[3] * 0.5, f[3] * 0.62)
			r.color = Color(flame.w, f[2], 0)
		else:
			r.color = Color(level[f[1]], f[2], 0)
		r.visible = r.color.r > 0.01


func _pose(who: String, p: Vector2, face: Vector2, col: int) -> void:
	var a := absf(rad_to_deg(Vector2(absf(face.x), face.y).angle() - PI * 0.5))    # 0 toward you, 90 to the side, 180 away
	var row := clampi(roundi(a / 45.0), 0, 4)
	var left := face.x < -0.05 and row > 0 and row < 4
	for s: Sprite2D in [_figs[who], _mirrors[who]]:
		s.frame_coords = Vector2i(col, row)
		s.flip_h = left
		s.position = Room.to_px(p)
		s.material.set_shader_parameter("at", p)
		s.material.set_shader_parameter("flip", -1.0 if left else 1.0)
