class_name LiveRig
extends Node
## A character drawn LIVE from its 3D model, in the game's pixel look: give it a pose (LivePose's dials) and it gives
## back a small picture, ready to draw like a one-cell sprite sheet (docs/3d-character-rigs-plan.md, "Drawn live").
## The player's own companion is drawn this way; everyone else's keeps its baked sheet.
##
## It's the baker's picture (tools/rig3d/bake_pals.py), made by the graphics chip instead, in three small steps:
##   1. the model, posed, at four times the game's size, writing codes (assets/rig3d_code.gdshader)
##   2. those codes voted down to the game's own pixels (assets/rig3d_vote.gdshader)
##   3. cleaned up, lined, outlined and coloured in (assets/rig3d_finish.gdshader)
## tests/check_live_rig.gd draws the baker's own poses both ways and compares them pixel by pixel.
##
## Each step has a small viewport (an offscreen picture) of its own, one inside the next. Godot draws a viewport's
## children before the viewport itself, so the whole chain finishes in the frame that asked for it: no lag, and nothing
## is ever read back to the CPU. A viewport only draws when told to (UPDATE_ONCE), so a companion holding still costs
## nothing.
##
## Everything about a kind of animal is data, `data/rig3d/<kind>.json`: its tones and coats (shared with the baker) and
## its "live" block, which says how far each bone goes for each dial.

const DIR := "res://data/rig3d/"
const K := 4                                # code texels a game pixel (the vote shader's K)
const PX_PER_UNIT := 32.0                   # the Blender convention
const FPS := 24.0                           # Blender's frame rate: frame N is at N / 24 s
const LIGHT := Vector3(-0.55, 0.75, 0.5)    # toward the light: the screen's upper left, in front (the baker's)
const TONES := 16                           # the shaders' tables
const HEADINGS := 16                        # how many ways it can face: the sheet's eight, and one between each
## Its lines and outline are drawn one colour level redder than its coat says. Nobody could see it, but it leaves the eyes
## the only thing in exactly their colour, so a shader that wants to keep them (assets/facet_actor.gdshader) can tell.
const LINE_TELL := Vector4(1.0 / 255.0, 0.0, 0.0, 0.0)

## What the shaders and the model cost to set up is paid once a session, not once a world: kind -> Kind.
static var _kinds: Dictionary = {}
static var _shaders: Array = []


## One kind of animal, loaded and worked out once.
class Kind extends RefCounted:
	var name := ""
	var data: Dictionary
	var scene: PackedScene
	var cell := 44
	var foot := 9
	var elevation := 0.0
	var bones: Array = []           # [Bone], parents first
	var walk_frames := 0
	var hips_walk: Array = []       # the walk's own bob: the first bone's position per frame
	var tone_of: Dictionary = {}    # region -> [base index, shade index]
	var tones: Array = []           # index -> { role, line, plain, self_lines } (0: empty)
	var gaps: PackedFloat32Array    # per heading: how far the lowest paw is drawn below the ground line (px), measured


## One bone the pose moves, and by how much for each dial.
class Bone extends RefCounted:
	var index := -1                 # in the Skeleton3D
	var parent := -1                # in Kind.bones (-1: the root, which never moves)
	var rest := Quaternion.IDENTITY
	var at := Vector3.ZERO
	var under := Quaternion.IDENTITY  # the bones between that one and it, which the pose never moves, folded into one
	var walk: Array = []            # its rotation in each frame of the walk, or empty
	var turns := false
	var grows := false
	var pitch: Array = []           # [[dial, degrees], ...]
	var yaw: Array = []
	var roll: Array = []
	var y: Array = []
	var z: Array = []
	var scale: Array = []
	var wide: Array = []            # ...and on top of that, side to side,
	var tall: Array = []            # and up and down,
	var side := 0                   # which are these of its own axes, at rest
	var up := 1


var kind: Kind
var _code_vp: SubViewport
var _vote_vp: SubViewport
var _finish_vp: SubViewport
var _finish: ShaderMaterial
var _model: Node3D
var _skel: Skeleton3D
var _top := -1
var _turned: Array[Quaternion] = []   # per Kind.bones, this pose's model-space rotation (reused)
var _coat := -1
var _head_top := 0.0


## Whether there is a model to draw this animal from.
static func has(species: String) -> bool:
	return species != "" and _kind(species) != null


## A rig for `species`, or null if there's no model of it. Add it to the tree before asking it for pictures.
static func make(species: String) -> LiveRig:
	var k := _kind(species)
	if k == null:
		return null
	var rig := LiveRig.new()
	rig.kind = k
	rig.name = "LiveRig_" + species
	rig._build()
	return rig


## The picture. It's always the same texture, redrawn in place.
func texture() -> Texture2D:
	return _finish_vp.get_texture()


## The picture's layout, as PalSprite and CharacterAnchors read a sheet's: one cell, already facing the right way.
func sheet() -> Dictionary:
	return {
		"frame": [kind.cell, kind.cell], "cols": 1, "rows": {}, "idle_cols": 0, "fly_row": -1, "scale": 1.0, "size": 1.0,
		"feet": [float(kind.foot)], "head_top": 0.0, "faces_itself": true,
	}


## Which coat it wears (a sheet's variant number): its colours, from the kind's "variants".
func set_coat(variant: int) -> void:
	var coats: Array = kind.data.get("variants", [])
	variant = clampi(variant, 0, maxi(0, coats.size() - 1))
	if variant == _coat or coats.is_empty():
		return
	_coat = variant
	var coat: Dictionary = coats[variant]
	var tone := PackedVector4Array()
	var line := PackedVector4Array()
	tone.resize(TONES)
	line.resize(TONES)
	for i in kind.tones.size():
		if i == 0:
			continue
		var t: Dictionary = kind.tones[i]
		var c := Color.html(String(coat[t.role]))
		var l := Color.html(String(coat[t.line]))
		tone[i] = Vector4(c.r, c.g, c.b, 1.0 if t.plain else 0.0)
		line[i] = Vector4(l.r, l.g, l.b, 1.0 if t.self_lines else 0.0) + LINE_TELL
	var o := Color.html(String(coat["outline"]))
	_finish.set_shader_parameter("tone", tone)
	_finish.set_shader_parameter("line", line)
	_finish.set_shader_parameter("outline", Vector4(o.r, o.g, o.b, 1.0) + LINE_TELL)


## Is this a picture of an animal in this coat (one of a kind's "variants"), and not the blank or the scramble a graphics
## chip that can't do this would leave? Enough of it is drawn, and nearly all of that in the coat's own colours.
static func is_a_picture(img: Image, coat: Dictionary) -> bool:
	if img == null or img.is_empty():
		return false
	var colours: Array[Color] = []
	for role in coat:
		if String(coat[role]).begins_with("#"):
			colours.append(Color.html(String(coat[role])))
	var solid := 0
	var known := 0
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			solid += 1
			for i in colours.size():
				if absf(c.r - colours[i].r) + absf(c.g - colours[i].g) + absf(c.b - colours[i].b) < 0.05:
					known += 1
					seen[i] = true
					break
	return solid >= 40 and known >= solid * 0.9 and seen.size() >= 3


## Its own latest picture, read back from the graphics chip and looked at. Any of its coats will do, since it may have
## changed since that picture was drawn. Slow, so not every day: LiveBody asks once.
func drew_itself() -> bool:
	var img := texture().get_image()
	return (kind.data["variants"] as Array).any(func(coat: Dictionary) -> bool: return is_a_picture(img, coat))


## Draw this pose, facing `heading` (one of HEADINGS, 0 = right, on round clockwise as the screen is seen), this far
## into its walk (`stride` 0..1 of the walk's own legs, at its frame `frame`). The picture is ready in this same frame.
func show_pose(dials: PackedFloat32Array, heading: int, stride: float, frame: int) -> void:
	_pose(dials, stride, frame)
	_model.rotation.y = PI * 0.5 - float(heading) * TAU / float(HEADINGS)
	_head_top = _top_of()
	_code_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vote_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_finish_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## How far below the ground line the lowest paw is drawn, facing that way (px): the baker's camera looks down a little,
## so the nearer paws stand lower on the screen. Whoever draws the picture lifts it this much, so the feet are on the
## origin (CharacterAnchors' rule) and it doesn't bob as it turns.
func foot_gap(heading: int) -> float:
	return kind.gaps[posmod(heading, HEADINGS)]


## The top of its head in this pose, in px above the ground line (an emote sits just over it).
func head_top() -> float:
	return _head_top


# ------------------------------------------------------------------ the pose

## Every bone's rotation: its place in the walk, then each dial's share, turned about the model's own axes (so a head
## turns about the upright, however the body under it is tipped).
func _pose(dials: PackedFloat32Array, stride: float, frame: int) -> void:
	var walking := stride > 0.0 and kind.walk_frames > 0
	if walking:
		frame = posmod(frame, kind.walk_frames)
	for i in kind.bones.size():
		var b: Bone = kind.bones[i]
		var over := _turned[b.parent] * b.under if b.parent >= 0 else b.under
		var own := b.rest
		if walking and not b.walk.is_empty():
			own = b.rest.slerp(b.walk[frame], stride) if stride < 1.0 else b.walk[frame]
		if b.turns:
			var turn := Quaternion.from_euler(Vector3(_sum(b.pitch, dials), _sum(b.yaw, dials), _sum(b.roll, dials)) * (PI / 180.0))
			_turned[i] = turn * over * own
			own = over.inverse() * _turned[i]
		else:
			_turned[i] = over * own
		_skel.set_bone_pose_rotation(b.index, own.normalized())
		var moves := not (b.y.is_empty() and b.z.is_empty())
		if moves or (i == 0 and not kind.hips_walk.is_empty()):
			var at := b.at
			if walking and i == 0 and not kind.hips_walk.is_empty():
				at = at.lerp(kind.hips_walk[frame], stride)
			_skel.set_bone_pose_position(b.index, at + over.inverse() * Vector3(0.0, _sum(b.y, dials), _sum(b.z, dials)))
		if b.grows:
			var size := Vector3.ONE * maxf(0.02, 1.0 + _sum(b.scale, dials))
			size[b.side] *= 1.0 + _sum(b.wide, dials)
			size[b.up] *= 1.0 + _sum(b.tall, dials)
			_skel.set_bone_pose_scale(b.index, size)


static func _sum(terms: Array, dials: PackedFloat32Array) -> float:
	var v := 0.0
	for t in terms:
		v += dials[t[0]] * t[1]
	return v


## Where `socket.top` is on the screen, up from the ground line.
func _top_of() -> float:
	if _top < 0:
		return 20.0
	var p := _skel.get_bone_global_pose(_top).origin
	var toward := p.rotated(Vector3.UP, _model.rotation.y).z
	return (p.y * cos(kind.elevation) - toward * sin(kind.elevation)) * PX_PER_UNIT


# ------------------------------------------------------------------ building it

func _build() -> void:
	if _shaders.is_empty():
		for n in ["rig3d_code", "rig3d_vote", "rig3d_finish"]:
			_shaders.append(load("res://assets/%s.gdshader" % n))
	var size := Vector2i(kind.cell, kind.cell)
	_code_vp = SubViewport.new()
	_code_vp.size = size * K
	_code_vp.own_world_3d = true
	_code_vp.transparent_bg = true
	_code_vp.msaa_3d = Viewport.MSAA_DISABLED
	_code_vp.positional_shadow_atlas_size = 0
	_vote_vp = _flat_viewport(size, false)
	_finish_vp = _flat_viewport(size, true)
	for vp: SubViewport in [_code_vp, _vote_vp, _finish_vp]:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		vp.gui_disable_input = true

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.1
	cam.far = 100.0
	cam.size = float(kind.cell) / PX_PER_UNIT
	var fwd := Vector3(0, -sin(kind.elevation), -cos(kind.elevation))
	var up := Vector3(0, cos(kind.elevation), -sin(kind.elevation))
	var centre := up * (float(kind.cell) * 0.5 - float(kind.foot)) / PX_PER_UNIT
	cam.look_at_from_position(centre - fwd * 20.0, centre, Vector3.UP)
	_code_vp.add_child(cam)

	_model = kind.scene.instantiate() as Node3D
	for n in _model.find_children("*", "AnimationPlayer", true, false):
		n.free()   # its poses were read once, into the kind; nothing plays here
	_skel = _model.find_children("*", "Skeleton3D", true, false)[0]
	_top = _skel.find_bone("socket.top")
	_turned.resize(kind.bones.size())
	if DisplayServer.get_name() != "headless":   # nothing's drawn there, and its stand-in renderer grumbles
		_dress()
	_code_vp.add_child(_model)

	var vote := ShaderMaterial.new()
	vote.shader = _shaders[1]
	vote.set_shader_parameter("code", _code_vp.get_texture())
	_finish = ShaderMaterial.new()
	_finish.shader = _shaders[2]
	_finish.set_shader_parameter("voted", _vote_vp.get_texture())
	_vote_vp.add_child(_code_vp)
	_vote_vp.add_child(_quad(vote, size))
	_finish_vp.add_child(_vote_vp)
	_finish_vp.add_child(_quad(_finish, size))
	add_child(_finish_vp)
	set_coat(0)


static func _flat_viewport(size: Vector2i, see_through: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.transparent_bg = see_through
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	return vp


static func _quad(mat: ShaderMaterial, size: Vector2i) -> ColorRect:
	var q := ColorRect.new()
	q.size = size
	q.material = mat
	return q


## Every surface writes its region's code.
func _dress() -> void:
	var regions: Dictionary = kind.data["tones"]
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			var region := src.resource_name.trim_prefix("region.") if src != null else ""
			if not regions.has(region):
				push_warning("LiveRig: a surface of %s is region '%s', which its tones don't list" % [kind.name, region])
				continue
			var t: Dictionary = regions[region]
			var idx: Array = kind.tone_of[region]
			var mat := ShaderMaterial.new()
			mat.shader = _shaders[0]
			mat.set_shader_parameter("base_index", float(idx[0]))
			mat.set_shader_parameter("shade_index", float(idx[1]))
			mat.set_shader_parameter("shade_below", float(t.get("shade_below", -2.0)))
			mat.set_shader_parameter("priority", float(t.get("priority", 1)))
			mat.set_shader_parameter("light_dir", LIGHT.normalized())
			mi.set_surface_override_material(i, mat)


# ------------------------------------------------------------------ a kind, worked out once

static func _kind(species: String) -> Kind:
	if _kinds.has(species):
		return _kinds[species]
	_kinds[species] = _load_kind(species)
	return _kinds[species]


static func _load_kind(species: String) -> Kind:
	var path := DIR + species + ".json"
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return null
	var data := WorldData.load_json(path)
	var live: Dictionary = data.get("live", {})
	var model := "res://" + String(data.get("model", ""))
	if live.is_empty() or not ResourceLoader.exists(model):
		return null
	var k := Kind.new()
	k.name = species
	k.data = data
	k.scene = load(model) as PackedScene
	if k.scene == null:
		return null
	k.cell = int(live.get("cell", 44))
	k.foot = int(live.get("foot", 9))
	k.elevation = deg_to_rad(float(data.get("elevation", 20.0)))
	_number_tones(k)
	var scene := k.scene.instantiate()
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	_read_bones(k, skel, live.get("bones", {}))
	_read_walk(k, scene, skel, String(live.get("walk", "")))
	k.gaps = PackedFloat32Array(live.get("gaps", []))
	if k.gaps.size() != HEADINGS:
		push_warning("LiveRig: %s needs %d 'gaps'; tools/rig3d/check_live.py measures them" % [species, HEADINGS])
		k.gaps.resize(HEADINGS)
	scene.free()
	return k


## The tone table, numbered as the baker numbers it (tests/bake_rig3d_codes.gd `_dress`): a region's base, then its shade.
static func _number_tones(k: Kind) -> void:
	k.tones = [{}]
	var regions: Dictionary = k.data["tones"]
	for region in regions:
		var t: Dictionary = regions[region]
		var shade := String(t.get("shade", ""))
		var plain := int(t.get("priority", 1)) <= 1
		var own := bool(t.get("self_lines", false))
		var first := k.tones.size()
		k.tones.append({ "role": t["role"], "line": t.get("line", "outline"), "plain": plain, "self_lines": own })
		if shade != "":
			k.tones.append({ "role": shade, "line": "outline", "plain": plain, "self_lines": own })
		k.tone_of[region] = [first, k.tones.size() - 1]


static func _read_bones(k: Kind, skel: Skeleton3D, table: Dictionary) -> void:
	var slot_of := {}
	for bone_name in table:
		var b := Bone.new()
		b.index = skel.find_bone(bone_name)
		if b.index < 0:
			push_warning("LiveRig: %s has no bone '%s'" % [k.name, bone_name])
			continue
		var rest := skel.get_bone_rest(b.index)
		b.rest = rest.basis.get_rotation_quaternion()
		b.at = rest.origin
		# The nearest bone above it that the pose moves; anything between them stays at rest and is folded in.
		var p := skel.get_bone_parent(b.index)
		while p >= 0 and not slot_of.has(p):
			var pr := skel.get_bone_rest(p).basis.get_rotation_quaternion()
			b.under = pr * b.under
			p = skel.get_bone_parent(p)
		if p >= 0:
			b.parent = slot_of[p]
		var row: Dictionary = table[bone_name]
		var own_axes := skel.get_bone_global_rest(b.index).basis.inverse()
		b.side = (own_axes * Vector3.RIGHT).abs().max_axis_index()
		b.up = (own_axes * Vector3.UP).abs().max_axis_index()
		for channel in ["pitch", "yaw", "roll", "y", "z", "scale", "wide", "tall"]:
			var terms: Array = []
			for dial in row.get(channel, {}):
				var d := LivePose.DIALS.find(dial)
				if d < 0:
					push_warning("LiveRig: %s's %s asks for a dial there isn't, '%s'" % [k.name, bone_name, dial])
					continue
				terms.append([d, float(row[channel][dial])])
			b.set(channel, terms)
		b.turns = not (b.pitch.is_empty() and b.yaw.is_empty() and b.roll.is_empty())
		b.grows = not (b.scale.is_empty() and b.wide.is_empty() and b.tall.is_empty())
		slot_of[b.index] = k.bones.size()
		k.bones.append(b)


## The walk's own frames, read from the model's action, for the bones the pose drives.
static func _read_walk(k: Kind, scene: Node, skel: Skeleton3D, action: String) -> void:
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty() or not (players[0] as AnimationPlayer).has_animation(action):
		return
	var anim := (players[0] as AnimationPlayer).get_animation(action)
	k.walk_frames = maxi(1, roundi(anim.length * FPS))
	for t in anim.get_track_count():
		var bone_name := String(anim.track_get_path(t).get_concatenated_subnames())
		var at := skel.find_bone(bone_name)
		var i := k.bones.find_custom(func(b: Bone) -> bool: return b.index == at)
		if i < 0:
			push_warning("LiveRig: %s's %s moves '%s', which its live bones don't list" % [k.name, action, bone_name])
			continue
		for f in k.walk_frames:
			var when := float(f) / FPS
			if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				(k.bones[i] as Bone).walk.append(anim.rotation_track_interpolate(t, when))
			elif anim.track_get_type(t) == Animation.TYPE_POSITION_3D and i == 0:
				k.hips_walk.append(anim.position_track_interpolate(t, when))
