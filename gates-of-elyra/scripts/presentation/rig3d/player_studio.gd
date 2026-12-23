class_name PlayerStudio
extends Node
## Draws people from the player's 3D model, a pose at a time, into their sprite sheets (PlayerSheets decides whose and when;
## docs/player-3d-look-plan.md, step 3). There's one studio, used for everyone.
##
## One SHOT is one pose from every direction at once. The model stands on five places side by side in one long offscreen
## picture (a STRIP), each copy turned its own way. They share one skeleton, so the pose is worked out once. Then, all on the
## graphics chip:
##   1. the strip, at four times a sheet's size, as FACTS: which part each texel is, how far away, in shade or not
##      (rig3d_person_code)
##   2. the smooth styles: the facts painted (rig3d_person_paint). Pixel: voted down to pixels, and its eyes and mouth placed
##      (rig3d_person_vote, rig3d_person_stamp)
##   3. shrunk, or finished, straight into the player's own sheet (rig3d_person_shrink, rig3d_person_pixel)
##
## A viewport (an offscreen picture) draws only when asked to. Godot draws the ones inside another first, and the rest in the
## order they were made; the strip is made before any sheet, so a whole shot is done within the frame that asked for it and
## nothing is ever read back to the CPU.

const K := 4                                              # strip texels a sheet pixel
const PLACES := 5
const PX_PER_UNIT := 32.0                                 # the Blender convention
const FPS := 24.0                                         # Blender's frame rate
const UNIT := 40.0 / 580.0 / PX_PER_UNIT                  # one of the 2D rig's units, in the model's
const HEAD := Vector3(0.0, 284.7 * 1.06, 4.0) * UNIT      # the middle of the head at rest (elyra_player.py: HEAD)
const MODEL := "res://assets/rig3d/player.glb"
const FACES := "res://assets/rig3d/player_faces.png"      # the smooth styles' drawn faces (tests/bake_player_faces.gd)
const FACE_TILE := 64.0                                   # a drawing's tile, in head units (the head's radius is 100)
const FACE_STYLES := ["soft", "button", "storybook", "inked"]   # two rows of tiles each: seen from the front, from the side
const FACE_US := 14.0                                     # degrees the drawn face is turned back toward us on a diagonal
const FACE_LIFT := 14.0                                   # and how much higher it sits, for being seen from above
const PARTS := 32                                         # the shaders' tables
const STAMPS := 5

const LINE := Color("#33251f")
const INK := Color("#141014")
const DARK_TO := Color("#3b2647")
const LIGHT_TO := Color("#fff4d8")
const PAPER := Color("#b9ab96")

var _live: Dictionary                # data/rig3d/player.json, "sheets"
var _tones: Dictionary               # ...and "tones": the Pixel style's parts
var _names: Array = []               # a part's number, less one -> its name; the stamps last
var _stamp_at: Array = []            # per stamp: [its bone, its middle in that bone's own space]
var _cell := Vector2i(64, 88)        # a sheet's picture, in its own pixels
var _elev := 0.0
var _figure: PlayerBody
var _from: Skeleton3D
var _anims: AnimationPlayer
var _places: Array[MeshInstance3D] = []
var _marks: Array[ShaderMaterial] = []     # the model's own eyes, mouth and blush
var _stances := {}                   # "run 3" -> PlayerBody.Stance
var _head_at: Vector3                # the middle of the head, in the head bone's own space
var _head_rest: Basis
var _code_vp: SubViewport
var _paint_vp: SubViewport
var _vote_vp: SubViewport
var _stamp_vp: SubViewport
var _paint: ShaderMaterial
var _vote: ShaderMaterial
var _stamp: ShaderMaterial
var _pixel_now := -1
var _dressed_for: Ink
var _bodied_for: Ink


## Everything about one look in one style that the shaders are told: worked out once a sheet.
class Ink extends RefCounted:
	var look := {}
	var style := {}
	var name := ""
	var pixel := false
	var head_k := 1.0
	var high_k := 1.0
	var fill := PackedVector4Array()
	var dark := PackedVector4Array()
	var line := PackedVector4Array()
	var glow := Vector4(1, 1, 1, -1)


# ------------------------------------------------------------------ a look's colours

static func _mix(a: Color, b: Color, t: float) -> Color:
	return Color(lerpf(a.r, b.r, t), lerpf(a.g, b.g, t), lerpf(a.b, b.b, t))


## A style's colours are a little muted (mixed with paper) or a little stronger (RigCanvas's own rule).
static func _toned(c: Color, mute: float) -> Color:
	if mute > 0.0:
		return _mix(c, PAPER, mute)
	var mean := (c.r + c.g + c.b) / 3.0
	return Color(c.r - (c.r - mean) * mute, c.g - (c.g - mean) * mute, c.b - (c.b - mean) * mute).clamp()


static func _vec(c: Color, a := 1.0) -> Vector4:
	return Vector4(c.r, c.g, c.b, a)


## Pixel's colours, each from the look's own: a line's is its part's, deeper. {role: Color}
static func pixel_colours(look: Dictionary) -> Dictionary:
	var out := {"eye": Color("#2a2030"), "outline": Color("#191419"), "shoes": Color(String(look["shoes"]))}
	var skin := Color(String(look["skin"]))
	out["skin"] = skin
	out["skin_line"] = Color(skin.r * 0.80, skin.g * 0.70, skin.b * 0.65)
	out["blush"] = _mix(skin, Color("#d96a50"), 0.35)
	out["mouth"] = Color(skin.r * 0.65, skin.g * 0.45, skin.b * 0.42)
	for role in ["hair", "top", "bottom"]:
		var c := Color(String(look[role + "_color"]))
		out[role] = c
		var deep := c
		deep.v *= 0.70
		deep.s = minf(1.0, deep.s * 1.04)
		out[role + "_line"] = deep
	return out


func ink(look: Dictionary, style_name: String) -> Ink:
	var k := Ink.new()
	k.look = look
	k.name = style_name
	k.style = RigParts.style(style_name)
	k.pixel = style_name == "pixel"
	for a: PackedVector4Array in [k.fill, k.dark, k.line]:
		a.resize(PARTS)
	if k.pixel:
		_pixel_ink(k)
	else:
		_smooth_ink(k)
	return k


func _pixel_ink(k: Ink) -> void:
	var c := pixel_colours(k.look)
	for i in _names.size():
		var t: Dictionary = _tones[_names[i]]
		k.fill[i + 1] = _vec(c[t["role"]], 1.0 if int(t.get("priority", 1)) <= 1 else 0.0)
		var own := 1.0 if t.get("self_lines", false) else 0.0
		if t.has("stamp"):
			own = _names.find(t["over"]) + 2.0      # what it may be drawn on (its part number, and one)
		k.line[i + 1] = _vec(c[t.get("line", "outline")], own)


func _smooth_ink(k: Ink) -> void:
	k.head_k = float(k.style["headk"])
	k.high_k = float(k.style["hk"])
	var mute := float(k.style.get("mute", 0.0))
	var tint: Variant = k.style.get("tint")
	var plain := INK if float(k.style.get("lw", 1.0)) > 1.2 else LINE
	for i in _names.size():
		if not _live["parts"].has(_names[i]):
			continue
		var p: Dictionary = _live["parts"][_names[i]]
		var raw := Color(String(k.look[p["colour"]]))
		k.fill[i + 1] = _vec(_toned(raw, mute), float(p["step"]))
		k.dark[i + 1] = _vec(_toned(_mix(raw, DARK_TO, float(p["darker"])), mute))
		k.line[i + 1] = _vec(_mix(raw, DARK_TO, float(tint)) if tint != null else plain)
	k.glow = _vec(_toned(_mix(Color(String(k.look["hair_color"])), LIGHT_TO, 0.16), mute), _names.find("hair") + 1.0)


# ------------------------------------------------------------------ a shot

## Draws one shot of a sheet's plan. `quad` is the sheet's own (new_quad), in its own viewport; this puts it in place and
## asks for everything to be drawn this frame.
func shoot(ink_: Ink, plan: PlayerSheetPlan, shot: Dictionary, quad: ColorRect, sheet_vp: SubViewport) -> void:
	if _bodied_for != ink_:
		_bodied_for = ink_
		_figure.set_look(ink_.look, ink_.head_k, ink_.high_k)
	_figure.take(_stance(shot["action"], shot["frame"]))
	_stand(shot)
	if _dressed_for != ink_:
		_dressed_for = ink_
		_wear(ink_)
	var wide: int = shot["wide"]
	var tall := float(_cell.y * K)
	var cut := PackedFloat32Array([tall, tall, tall, tall, tall])
	var cuts: Dictionary = (_live["place"].get(shot["action"], {}) as Dictionary).get("cut", {})
	var facings: PackedInt32Array = shot["facings"]
	for i in facings.size():
		var up: Variant = cuts.get(PlayerSheetPlan.ROWS[facings[i]])
		if up != null:
			cut[i] = tall - float(up) * PlayerSheetPlan.DENSITY * K
	for m: ShaderMaterial in ([_vote, _stamp] if ink_.pixel else [_paint]):
		m.set_shader_parameter("wide", float(wide))
		m.set_shader_parameter("cut", cut)
	if ink_.pixel:
		_place_stamps(shot)
		_vote_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_stamp_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_paint.set_shader_parameter("side_on", float(facings.find(PlayerSheetPlan.RIGHT)))
		_place_faces(shot, ink_)
		_paint_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_code_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var size := Vector2(shot["size"] * _cell)
	quad.position = Vector2(shot["at"] * _cell)
	quad.size = size
	(quad.material as ShaderMaterial).set_shader_parameter("size", size)
	sheet_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## The rectangle a sheet's shots are drawn through, in its own viewport.
func new_quad(ink_: Ink) -> ColorRect:
	var q := ColorRect.new()
	var m := ShaderMaterial.new()
	if ink_.pixel:
		m.shader = load("res://assets/rig3d_person_pixel.gdshader")
		m.set_shader_parameter("voted", _vote_vp.get_texture())
		m.set_shader_parameter("stamps", _stamp_vp.get_texture())
		m.set_shader_parameter("tone", ink_.fill)
		m.set_shader_parameter("line", ink_.line)
		m.set_shader_parameter("outline", _vec(pixel_colours(ink_.look)["outline"]))
		m.set_shader_parameter("first", float(_names.size() - STAMPS + 1))
		var near := PackedFloat32Array()
		near.resize(PARTS)
		for i in _names.size():
			near[i + 1] = float(_tones[_names[i]].get("line_step", 0.08))
		m.set_shader_parameter("near_step", near)
		m.set_shader_parameter("picture", Vector2(_cell))
	else:
		m.shader = load("res://assets/rig3d_person_shrink.gdshader")
		m.set_shader_parameter("painted", _paint_vp.get_texture())
		m.set_shader_parameter("cell", Vector2(_cell))
	q.material = m
	return q


func _stance(action: String, frame: int) -> PlayerBody.Stance:
	var key := "%s %d" % [action, frame]
	if not _stances.has(key):
		_from.reset_bone_poses()
		var a := _anims.get_animation(action)
		var t := frame / FPS
		for i in a.get_track_count():
			var bone := _from.find_bone(a.track_get_path(i).get_concatenated_subnames())
			match a.track_get_type(i):
				Animation.TYPE_POSITION_3D:
					_from.set_bone_pose_position(bone, a.position_track_interpolate(i, t))
				Animation.TYPE_ROTATION_3D:
					_from.set_bone_pose_rotation(bone, a.rotation_track_interpolate(i, t))
				Animation.TYPE_SCALE_3D:
					_from.set_bone_pose_scale(bone, a.scale_track_interpolate(i, t))
		_stances[key] = _figure.stance(action.begins_with("lie"))
	return _stances[key]


## Turns each copy of the model its own way and stands it in its place in the strip; the ones not needed step out.
func _stand(shot: Dictionary) -> void:
	var facings: PackedInt32Array = shot["facings"]
	var wide: int = shot["wide"]
	var across := float(_cell.x) / PlayerSheetPlan.DENSITY / PX_PER_UNIT
	var shift := _shift(shot)
	for i in PLACES:
		_places[i].visible = i < facings.size()
		if i < facings.size():
			var x := ((i + 0.5) * wide - PLACES * 0.5) * across
			_places[i].transform = Transform3D(Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facings[i]])), Vector3(x, 0, 0) + shift)


## How far the model moves for its picture to sit where the game's seats expect it.
func _shift(shot: Dictionary) -> Vector3:
	var by: Array = (_live["place"].get(shot["action"], {}) as Dictionary).get("shift", [0, 0])
	return (Vector3.RIGHT * float(by[0]) - _up() * float(by[1])) / PX_PER_UNIT


func _up() -> Vector3:
	return Vector3(0, cos(_elev), -sin(_elev))


## Where a point of the model is in its own picture, in texels.
func _on(p: Vector3, wide: int) -> Vector2:
	var per := PX_PER_UNIT * PlayerSheetPlan.DENSITY * K
	return Vector2(_cell.x * K * wide * 0.5 + p.x * per, (_cell.y - float(_live["foot"]) * PlayerSheetPlan.DENSITY) * K - p.dot(_up()) * per)


## A direction in the picture: right, down, toward us; in texels.
func _dir(d: Vector3) -> Vector3:
	return Vector3(d.x, -d.dot(_up()), d.dot(Vector3(0, sin(_elev), cos(_elev)))) * PX_PER_UNIT * PlayerSheetPlan.DENSITY * K


## Where to look for each eye, the mouth and each blush in each picture (the shader finds exactly where).
func _place_stamps(shot: Dictionary) -> void:
	var near := PackedVector4Array()
	near.resize(PLACES * STAMPS)
	var facings: PackedInt32Array = shot["facings"]
	var shift := _shift(shot)
	for s in STAMPS:
		var p: Vector3 = _figure.bone(_stamp_at[s][0]) * (_stamp_at[s][1] as Vector3)
		for i in facings.size():
			var at := _on(Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facings[i]])) * p + shift, shot["wide"])
			near[i * STAMPS + s] = Vector4(at.x, at.y, 16.0, 0.0)
	_stamp.set_shader_parameter("near", near)


## Sets the drawn face on the head in each picture, turned and tipped with it (draw_face in tools/rig3d/styles.py).
func _place_faces(shot: Dictionary, ink_: Ink) -> void:
	var turn := PackedVector4Array()
	var at := PackedVector4Array()
	turn.resize(PLACES * STAMPS)
	at.resize(PLACES * STAMPS)
	at.fill(Vector4(0, 0, -1, -1))
	var facings: PackedInt32Array = shot["facings"]
	var head := _figure.bone("head")
	var axes := (head.basis * _head_rest.inverse()).orthonormalized()      # x their left, y up, z the way they look
	var per: float = 74.0 / 100.0 * UNIT * PlayerBody.sizes(ink_.look, ink_.head_k).head      # one head unit, in the model's
	var middle := head * _head_at
	var shift := _shift(shot)
	var sheet_row := FACE_STYLES.find(ink_.name) * 2
	for i in facings.size():
		var facing: int = facings[i]
		if facing > PlayerSheetPlan.RIGHT:
			continue
		var r := Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facing]))
		var on := _on(r * middle + shift, shot["wide"])
		var left := _dir(r * axes.x * per)
		var up := _dir(r * axes.y * per)
		var ahead := _dir(r * axes.z * per)
		if facing == 1:
			var back := deg_to_rad(FACE_US)
			var l := left * cos(back) + ahead * sin(back)
			ahead = ahead * cos(back) - left * sin(back)
			left = l
		var lift := deg_to_rad(FACE_LIFT)
		var up2 := up * cos(lift) - ahead * sin(lift)
		var ahead2 := ahead * cos(lift) + up * sin(lift)
		var n := i * STAMPS
		for m: Array in _face_marks(facing, shot["lying"]):
			var p := Vector3.ZERO
			var tx := ahead
			var ty := -up
			if m[4]:
				var z := sqrt(10000.0 - m[2] * m[2] - m[3] * m[3])
				p = left * m[2] - up2 * m[3] + ahead2 * z
				if p.z < 0.0:
					n += 1
					continue
				tx = left - ahead2 * (m[2] / z)
				ty = -up2 - ahead2 * (m[3] / z)
			else:
				p = ahead * m[2] - up * m[3]
			# drawn for someone facing us: turned, it may get narrower but never wider
			var a := _no_wider(tx, left)
			var b := _no_wider(ty, left)
			var det := a.x * b.y - b.x * a.y
			if absf(det) > 0.0001:
				turn[n] = Vector4(b.y, -b.x, -a.y, a.x) / det
				var o := on + Vector2(p.x, p.y)
				at[n] = Vector4(FACE_TILE * 0.5 - (turn[n].x * o.x + turn[n].y * o.y), FACE_TILE * 0.5 - (turn[n].z * o.x + turn[n].w * o.y), m[0], m[1] + sheet_row)
			n += 1
	_paint.set_shader_parameter("face_turn", turn)
	_paint.set_shader_parameter("face_at", at)
	_paint.set_shader_parameter("face_lod", maxf(0.0, log(1.0 / (per * PX_PER_UNIT * PlayerSheetPlan.DENSITY * K)) / log(2.0)))


static func _no_wider(t: Vector3, left: Vector3) -> Vector2:
	var v := Vector2(t.x, t.y)
	return v * minf(1.0, left.length() / maxf(v.length(), 0.0001))


## What's drawn on the head: [the drawing's column, its row, where on the head (right and down from its middle, in
## hundredths of its radius), and whether that's on the ball of it, or on its side].
static func _face_marks(facing: int, shut: bool) -> Array:
	var eye := 3 if shut else 0
	if facing == PlayerSheetPlan.RIGHT:
		return [[5, 1, 52.0, 40.0, false], [eye, 1, 60.0, 18.0, false], [2, 1, 78.0, 50.0, false]]
	return [[5, 0, 62.0, 40.0, true], [5, 0, -62.0, 40.0, true], [eye, 0, 38.0, 12.0, true], [eye + 1, 0, -38.0, 12.0, true], [2, 0, 0.0, 46.0, true]]


## Tells the shaders about this look and style.
func _wear(k: Ink) -> void:
	if int(k.pixel) != _pixel_now:
		_pixel_now = int(k.pixel)
		for m in _marks:
			m.set_shader_parameter("hidden", 0.0 if k.pixel else 1.0)
	if k.pixel:
		return
	var st := k.style
	_paint.set_shader_parameter("fill", k.fill)
	_paint.set_shader_parameter("dark", k.dark)
	_paint.set_shader_parameter("ink", k.line)
	_paint.set_shader_parameter("glow", k.glow)
	_paint.set_shader_parameter("weight", float(st.get("lw", 1.0)) if st.get("line", false) else 0.0)
	_paint.set_shader_parameter("tinted", 1.0 if st.get("tint") != null else 0.0)
	_paint.set_shader_parameter("sketch", 1.0 if st.get("sketch", false) else 0.0)
	var pattern := String(st.get("pattern", ""))
	_paint.set_shader_parameter("dots", 1.0 if pattern == "dots" else 0.0)
	_paint.set_shader_parameter("pattern_ink", Vector4.ZERO if pattern == "" else (_vec(DARK_TO, 0.38) if pattern == "hatch" else _vec(INK, 0.55)))


# ------------------------------------------------------------------ building it

func _init() -> void:
	name = "PlayerStudio"
	var kind := WorldData.load_json("res://data/rig3d/player.json")
	_live = kind["sheets"]
	_tones = kind["tones"]
	_elev = deg_to_rad(float(kind["elevation"]))
	_cell = Vector2i(int(_live["cell"][0]), int(_live["cell"][1])) * PlayerSheetPlan.DENSITY
	for stamps in [false, true]:
		for part in _tones:
			if (_tones[part] as Dictionary).has("stamp") == stamps:
				_names.append(part)
	var strip := Vector2i(_cell.x * PLACES, _cell.y)
	_code_vp = SubViewport.new()
	_code_vp.size = strip * K
	_code_vp.own_world_3d = true
	_code_vp.transparent_bg = true
	_code_vp.msaa_3d = Viewport.MSAA_DISABLED
	_code_vp.positional_shadow_atlas_size = 0
	_paint_vp = _flat(strip * K)
	_vote_vp = _flat(strip)
	_stamp_vp = _flat(Vector2i(PLACES, STAMPS))
	for vp: SubViewport in [_code_vp, _paint_vp, _vote_vp, _stamp_vp]:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		vp.gui_disable_input = true
	_aim()
	_model()
	_paint = _pass("rig3d_person_paint", _paint_vp)
	_vote = _pass("rig3d_person_vote", _vote_vp)
	_stamp = _pass("rig3d_person_stamp", _stamp_vp)
	_tables()
	# one inside the next: Godot draws the innermost first
	_vote_vp.add_child(_code_vp)
	_stamp_vp.add_child(_vote_vp)
	_paint_vp.add_child(_stamp_vp)
	add_child(_paint_vp)


static func _flat(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	return vp


func _pass(shader: String, vp: SubViewport) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/%s.gdshader" % shader)
	m.set_shader_parameter("code", _code_vp.get_texture())
	m.set_shader_parameter("cell", Vector2(_cell * K))
	var q := ColorRect.new()
	q.size = vp.size
	q.material = m
	vp.add_child(q)
	return m


func _aim() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.1
	cam.far = 100.0
	var tall := float(_cell.y) / PlayerSheetPlan.DENSITY / PX_PER_UNIT
	cam.size = tall
	var fwd := Vector3(0, -sin(_elev), -cos(_elev))
	var centre := _up() * (tall * 0.5 - float(_live["foot"]) / PX_PER_UNIT)
	cam.look_at_from_position(centre - fwd * 20.0, centre, Vector3.UP)
	_code_vp.add_child(cam)


## The model, five times over, on one skeleton.
func _model() -> void:
	var scene := (load(MODEL) as PackedScene).instantiate() as Node3D
	_from = scene.find_children("*", "Skeleton3D", true, false)[0]
	_anims = scene.find_children("*", "AnimationPlayer", true, false)[0]
	_anims.get_parent().remove_child(_anims)      # read by hand (_stance), never played
	_anims.owner = null
	add_child(_anims)
	_figure = PlayerBody.new(scene)
	_head_rest = _figure.flat.get_bone_rest(_from.find_bone("head")).basis
	_head_at = _figure.flat.get_bone_rest(_from.find_bone("head")).affine_inverse() * HEAD
	_code_vp.add_child(scene)
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))      # always drawn: no working out if it's in view
	_dress(mi)
	_places.append(mi)
	for i in range(1, PLACES):
		var more := mi.duplicate() as MeshInstance3D
		mi.get_parent().add_child(more)
		_places.append(more)
	_figure.follow(_places)


func _dress(mi: MeshInstance3D) -> void:
	var shader: Shader = load("res://assets/rig3d_person_code.gdshader")
	var stamps := _names.slice(-STAMPS)
	_stamp_at.resize(STAMPS)
	for i in mi.mesh.get_surface_count():
		var part := mi.mesh.surface_get_material(i).resource_name.trim_prefix("region.")
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("part", _names.find(part) + 1.0)
		var p: Dictionary = _live["parts"].get(part, {})
		var tilt := deg_to_rad(float(p.get("tilt", 15.0)))
		m.set_shader_parameter("shade_from", float(p.get("shade_from", 2.0)))
		m.set_shader_parameter("light_far", Vector2(cos(tilt), sin(tilt)))
		m.set_shader_parameter("shines", 1.0 if part == "hair" else 0.0)
		m.set_shader_parameter("limb", 1.0 if p.get("limb", false) else 0.0)
		if part in stamps:
			_marks.append(m)
			var bone := {"eye_l": "eye.L", "eye_r": "eye.R"}.get(part, "head") as String
			var box: AABB = RenderingServer.mesh_get_surface(mi.mesh.get_rid(), i).get("aabb", AABB())
			_stamp_at[stamps.find(part)] = [bone, _figure.flat.get_bone_rest(_from.find_bone(bone)).affine_inverse() * box.get_center()]
		mi.set_surface_override_material(i, m)


## What the shaders need to know once.
func _tables() -> void:
	var stamp := PackedVector4Array()
	var votes := PackedFloat32Array()
	stamp.resize(PARTS)
	votes.resize(PARTS)
	for i in _names.size():
		var t: Dictionary = _tones[_names[i]]
		votes[i + 1] = float(t.get("priority", 1))
		if t.has("stamp"):
			stamp[i + 1] = Vector4(float(t["stamp"][0]), float(t["stamp"][1]), _names.find(t["over"]) + 1.0, 1.0)
	for m: ShaderMaterial in [_vote, _stamp]:
		m.set_shader_parameter("stamp", stamp)
	_vote.set_shader_parameter("votes", votes)
	_stamp.set_shader_parameter("first", float(_names.size() - STAMPS + 1))
	_stamp.set_shader_parameter("voted", _vote_vp.get_texture())
	_paint.set_shader_parameter("faces", load(FACES))
	_paint.set_shader_parameter("face_tile", FACE_TILE)
	_paint.set_shader_parameter("skin", _names.find("skin") + 1.0)
	_paint.set_shader_parameter("joined", Vector2(_names.find(_live["joined"][0]) + 1.0, _names.find(_live["joined"][1]) + 1.0))
