extends Node3D
## You, or your companion, as the 3D model itself, standing in the garden (Garden3D). Told each frame where it is in the flat world, it
## works out which way it's going and how fast, and puts its legs through the stride that covers that ground. It decides nothing.

const HERE := "res://tools/antart/garden3d/"
const PX := 32.0

var species := "person"
var scent: Array[ShaderMaterial] = []
var _skel: Skeleton3D
var _anims: AnimationPlayer
var _body: PlayerBody
var _stances := {}
var _was := Vector2.INF
var _facing := PI             # radians, 0 is toward the south
var _speed := 0.0
var _phase := 0.0
var _clock := 0.0
var _still := 0.0
var _now := ""
var _gaits: Array = []        # [action, stride in px, from this speed]


static func person(look: Dictionary, paint: Callable) -> Node3D:
	var b: Node3D = new()
	var scene := (load("res://assets/rig3d/player.glb") as PackedScene).instantiate() as Node3D
	b.add_child(scene)
	b._skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	b._anims = scene.find_children("*", "AnimationPlayer", true, false)[0]
	b._body = PlayerBody.new(scene)
	b._body.set_look(look, 1.06, 1.0)
	var parts: Dictionary = WorldData.load_json("res://data/rig3d/player.json")["sheets"]["parts"]
	var marks := { "eye_l": Color("#1c1620"), "eye_r": Color("#1c1620"), "mouth": Color("#7a3b34"), "nose": Color(String(look["skin"])).darkened(0.18),
		"blush_l": Color(String(look["skin"])).lerp(Color("#e8605a"), 0.45), "blush_r": Color(String(look["skin"])).lerp(Color("#e8605a"), 0.45) }
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			mi.get_parent().remove_child(mi)
			mi.free()
			continue
		for i in mi.mesh.get_surface_count():
			var part := mi.mesh.surface_get_material(i).resource_name.trim_prefix("region.")
			var c := Color.WHITE
			if marks.has(part):
				c = marks[part]
			elif parts.has(part):
				c = PlayerStudio._colour(look, parts[part]["colour"])
			mi.set_surface_override_material(i, paint.call(c, 0.9 if part.begins_with("eye") else 0.0))
	b._body.follow(_meshes(scene))
	b._body.set_look(look, 1.06, 1.0)
	b._gaits = [["walk", 30.0, 0.0], ["run", 54.0, 42.0]]
	_layers(scene)
	return b


static func animal(kind: String, variant: int, paint: Callable) -> Node3D:
	var b: Node3D = new()
	b.species = kind
	var scene := (load(HERE + kind + ".glb") as PackedScene).instantiate() as Node3D
	b.add_child(scene)
	b._skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	b._anims = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var how := WorldData.load_json("res://data/rig3d/%s.json" % kind)
	var coat: Dictionary = how["variants"][clampi(variant, 0, how["variants"].size() - 1)]
	for mi: MeshInstance3D in _meshes(scene):
		for i in mi.mesh.get_surface_count():
			var region := mi.mesh.surface_get_material(i).resource_name.trim_prefix("region.")
			var role := String((how["tones"].get(region, {}) as Dictionary).get("role", "base"))
			mi.set_surface_override_material(i, paint.call(Color(String(coat.get(role, coat["base"]))), 0.9 if region == "eyes" else 0.0))
		var ghost := mi.duplicate() as MeshInstance3D
		var m := ShaderMaterial.new()
		m.shader = load(HERE + "scent.gdshader")
		m.render_priority = 5
		b.scent.append(m)
		for i in mi.mesh.get_surface_count():
			ghost.set_surface_override_material(i, m)
		ghost.set_meta("scent", true)
		mi.get_parent().add_child(ghost)
	var gaits: Array = WorldData.load_json("res://data/pals.json")["species"][kind]["gaits"]
	var names: Array = b._anims.get_animation_list()
	var amble := "hop" if names.has("hop") else ("trot" if names.has("trot") else "walk")
	b._gaits = [[amble, float(gaits[0].get("stride", 12.0)), 0.0]]
	var last: Dictionary = gaits.back()
	for fast in ["run", "fly", "lope"]:
		if names.has(fast):
			b._gaits.append([fast, float(last.get("stride", 30.0)), float(last.get("from", 60.0))])
			break
	_layers(scene)
	return b


static func _meshes(scene: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		out.append(mi)
	return out


static func _layers(scene: Node) -> void:
	for mi in _meshes(scene):
		mi.layers = 1 if mi.has_meta("scent") else 5       # (4: in the picture of what the sun sees of the two of you)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func facing() -> float:
	return _facing


## `at`: where it is in the flat world.
func go(at: Vector2, delta: float, size := 1.0) -> void:
	if _was == Vector2.INF or _was.distance_to(at) > 60.0:
		_was = at
	var step := at - _was
	_was = at
	_clock += delta
	_speed = lerpf(_speed, step.length() / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta))
	if step.length() > 0.05:
		_facing = lerp_angle(_facing, atan2(step.x, step.y), 1.0 - exp(-11.0 * delta))
	position = Vector3(at.x, 0, at.y) / PX
	rotation.y = _facing
	scale = Vector3.ONE * maxf(size, 0.05)
	if _speed < 5.0:
		_still += delta
		_show("idle", fposmod(_clock / 4.0, 1.0))
	else:
		_still = 0.0
		var g: Array = _gaits[0]
		for one in _gaits:
			if _speed >= one[2]:
				g = one
		_phase = fposmod(_phase + step.length() / g[1], 1.0)
		_show(g[0], _phase)


func _show(action: String, t: float) -> void:
	if not _anims.has_animation(action):
		return
	var a := _anims.get_animation(action)
	if _body == null:
		if action != _now:
			_anims.play(action, 0.12)
			_anims.speed_scale = 0.0
		_now = action
		_anims.seek(t * a.length, true)
		return
	_now = action
	const FRAMES := 32
	var frame := int(t * FRAMES) % FRAMES
	var key := "%s %d" % [action, frame]
	if not _stances.has(key):      # (worked out once each, then kept)
		_skel.reset_bone_poses()
		var when := frame * a.length / FRAMES
		for i in a.get_track_count():
			var bone := _skel.find_bone(a.track_get_path(i).get_concatenated_subnames())
			match a.track_get_type(i):
				Animation.TYPE_POSITION_3D:
					_skel.set_bone_pose_position(bone, a.position_track_interpolate(i, when))
				Animation.TYPE_ROTATION_3D:
					_skel.set_bone_pose_rotation(bone, a.rotation_track_interpolate(i, when))
				Animation.TYPE_SCALE_3D:
					_skel.set_bone_pose_scale(bone, a.scale_track_interpolate(i, when))
		_stances[key] = _body.stance()
	_body.take(_stances[key])
