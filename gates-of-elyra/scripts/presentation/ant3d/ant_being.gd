class_name AntBeing
extends Node3D
## Someone in the garden (AntGarden) as the 3D model itself: you, a friend, a companion. Told each frame where they are in the flat world,
## it works out how fast they're going and puts their legs through the stride that covers that ground; standing, sitting, lying down or
## curled up asleep is whatever the flat game says they're doing. It decides nothing.

const HERE := "res://assets/ant3d/"
const PX := 32.0

# What's sewn onto a top lies so close to it that the two fight over who's in front: held this far off it.
const OVER := { "bib": 0.008, "band": 0.008, "seam": 0.008, "trim": 0.010, "patch": 0.010, "gold": 0.013 }
# How long one time through a pose takes.
const SECONDS := { "idle": 4.0, "hold": 4.0, "sit": 4.0, "lie": 5.0, "lie_up": 5.0, "curl": 5.0 }

const CHANGES := 0.12         # seconds from one thing it does to the next

var species := "person"
var scent: Array[ShaderMaterial] = []           # what its scent is painted with,
var ghosts: Array[MeshInstance3D] = []          # ...on a second skin, there only while it can be smelled
var _skel: Skeleton3D
var _anims: AnimationPlayer
var _body: PlayerBody
var _stances := {}
var _before: Array[Transform3D] = []      # an animal's bones as they were when it last changed what it's doing
var _since := 0.0
var _was := Vector2.INF
var _facing := PI             # radians, 0 is toward the south
var _speed := 0.0
var _phase := 0.0
var _clock := 0.0
var _up := 0.0
var _held: Node3D
var _now := ""
var _gaits: Array = []        # [action, stride in px, from this speed, beats a second (wings)]


static func person(look: Dictionary, paint: Callable) -> AntBeing:
	var b := AntBeing.new()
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
			mi.set_surface_override_material(i, paint.call(c, 0.9 if part.begins_with("eye") else 0.0, OVER.get(part, 0.0)))
	b._body.follow(_meshes(scene))
	b._body.set_look(look, 1.06, 1.0)
	b._gaits = [["walk", 30.0, 0.0], ["run", 54.0, 42.0]]
	_layers(scene)
	return b


static func animal(kind: String, variant: int, paint: Callable) -> AntBeing:
	var b := AntBeing.new()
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
			mi.set_surface_override_material(i, paint.call(Color(String(coat.get(role, coat["base"]))), 0.9 if region == "eyes" else 0.0, 0.0))
		var ghost := mi.duplicate() as MeshInstance3D
		var m := ShaderMaterial.new()
		m.shader = load(HERE + "scent_through.gdshader")
		m.render_priority = 5
		b.scent.append(m)
		for i in mi.mesh.get_surface_count():
			ghost.set_surface_override_material(i, m)
		ghost.set_meta("scent", true)
		ghost.visible = false
		b.ghosts.append(ghost)
		mi.get_parent().add_child(ghost)
	# (the same strides its sheet goes by: the slowest is a walk only where it has one of its own, as the cat has)
	var gaits: Array = WorldData.load_json("res://data/pals.json")["species"][kind]["gaits"]
	var names: Array = Array(b._anims.get_animation_list())
	var steps: Array = ["walk", "trot", "run"] if gaits.size() > 2 else [["hop", "trot"], ["run", "fly"]]
	for i in gaits.size():
		var g: Dictionary = gaits[i]
		for name: String in (steps[i] if steps[i] is Array else [steps[i]]):
			if names.has(name):
				b._gaits.append([name, float(g.get("stride", 0.0)), float(g.get("from", 0.0)), float(g.get("beat", 0.0))])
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
		mi.layers = 1
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.has_meta("scent"):
			continue
		var twin := mi.duplicate() as MeshInstance3D       # what the sun sees of them (AntGarden._seen_by)
		for i in mi.mesh.get_surface_count():
			twin.set_surface_override_material(i, null)
		twin.material_override = cast(false)
		twin.layers = 4
		mi.get_parent().add_child(twin)


static var _casts: Array[ShaderMaterial] = []

## What a thing is drawn with in the pictures of what the sun sees.
static func cast(plant: bool) -> ShaderMaterial:
	if _casts.is_empty():
		for which in ["cast", "cast_plant"]:
			var m := ShaderMaterial.new()
			m.shader = load(HERE + which + ".gdshader")
			_casts.append(m)
	return _casts[1 if plant else 0]


func facing() -> float:
	return _facing


## `at`: where they are in the flat world. `how`: size; up (units off the ground); face (the way they look, a Vector2 of the flat world);
## pose ("" on their feet) and, for one that's over by itself, how far through it they are (`through`, 0..1).
func go(at: Vector2, delta: float, how := {}) -> void:
	if _was == Vector2.INF or _was.distance_to(at) > 60.0:
		_was = at
		_speed = 0.0
	var step := at - _was
	_was = at
	_clock += delta
	_speed = lerpf(_speed, step.length() / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta))
	var pose: String = how.get("pose", "")
	var face: Vector2 = how.get("face", Vector2.ZERO)
	if _speed > 8.0 and pose == "" and step.length() > 0.05:
		face = step
	if face.length() > 0.05:
		_facing = lerp_angle(_facing, atan2(face.x, face.y), 1.0 - exp(-11.0 * delta))
	_up = lerpf(_up, float(how.get("up", 0.0)), 1.0 - exp(-14.0 * delta))
	position = Vector3(at.x / PX, _up, at.y / PX)
	rotation.y = _facing
	scale = Vector3.ONE * maxf(float(how.get("size", 1.0)), 0.05)
	if pose != "" and _anims.has_animation(pose):
		_show(pose, float(how["through"]) if how.has("through") else fposmod(_clock / float(SECONDS.get(pose, 4.0)), 1.0))
	elif _speed < 5.0:
		_show("idle", fposmod(_clock / 4.0, 1.0))
	else:
		var g: Array = _gaits[0]
		for one in _gaits:
			if _speed >= one[2]:
				g = one
		# a bigger animal takes longer steps; wings beat by time, not by the ground covered
		_phase = fposmod(_phase + (delta * g[3] if g.size() > 3 and g[3] > 0.0 else step.length() / (g[1] * scale.x)), 1.0)
		_show(g[0], _phase)
	if _held != null:
		var hand := _body.bone("socket.hand") if _body != null else Transform3D.IDENTITY
		_held.position = hand.origin
	visible = true


## Carries on where another left off (it has just changed shape, or clothes).
func take_after(was: AntBeing) -> void:
	_was = was._was
	_facing = was._facing
	_speed = was._speed
	_up = was._up


## Something in their hand, upright wherever the hand goes.
func hold(thing: Node3D) -> void:
	if _held != null:
		_held.queue_free()
	_held = thing
	if thing != null:
		add_child(thing)


func held() -> Node3D:
	return _held


## Where something long hangs across their back, from one hip up past the other shoulder, leaning back clear of
## their head (they're big): it goes with the chest.
func on_back() -> Transform3D:
	if _body == null:
		return Transform3D(Basis.IDENTITY, _held.position)
	var chest := _body.bone("chest").orthonormalized()
	var wide := _body.size_of("chest")
	var clear := 0.30 * _body.size_of("head")
	return chest * Transform3D(Basis(Vector3.RIGHT, -clear) * Basis(Vector3.BACK, -0.72) * Basis(Vector3.UP, PI), Vector3(-0.15 * wide, -0.13 * _body.size_of("trunk"), -0.115 * wide))


## Where the hand is, in the garden.
func hand() -> Vector3:
	return transform * _body.bone("socket.hand").origin if _body != null else position


func _show(action: String, t: float) -> void:
	if not _anims.has_animation(action):
		return
	var a := _anims.get_animation(action)
	if _body == null:
		if action != _now:
			_before.clear()
			if _now != "":
				for i in _skel.get_bone_count():
					_before.append(_skel.get_bone_pose(i))
			_since = _clock
			_anims.play(action, 0.0)
			_anims.speed_scale = 0.0
		_now = action
		_anims.seek(t * a.length, true)
		# From one to the next in a moment. (The player's own blending counts its own time, which stands still here: it would never let the
		# first pose go.)
		var k := (_clock - _since) / CHANGES
		if k < 1.0:
			for i in _before.size():
				_skel.set_bone_pose(i, (_before[i] as Transform3D).interpolate_with(_skel.get_bone_pose(i), k))
		return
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
		_stances[key] = _body.stance(action.begins_with("lie"))
	if key == _now:
		return
	_now = key
	_body.take(_stances[key])
