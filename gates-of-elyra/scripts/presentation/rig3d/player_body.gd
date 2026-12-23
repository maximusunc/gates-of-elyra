class_name PlayerBody
extends RefCounted
## The body sliders, on the player's 3D model (docs/player-3d-look-plan.md, step 2): height, build, head, legs and belly.
##
## The model comes with one skeleton, posed by its animations, and those only ever TURN bones. A slider changes how LONG and
## how THICK a bone is. Doing that on the same skeleton goes wrong: in a skeleton a bone's children take its scale too, so a
## stretched thigh stretches (and skews) the shin and the foot. So the mesh is moved to a second skeleton with the same
## bones, but no parents. Each time the animation has posed the first one, pose() works out where every bone of the second
## goes: turned the same way, joined end to end, each at its own size. Every animation then fits every body.
##
## Clothes and hair are skinned to the same bones, so they follow. The belly isn't a bone: it's a shape key in the model
## ("belly", elyra_player.py), a second place for every vertex that the mesh blends toward.
##
## The numbers are the 2D rig's (RigPerson), so a saved look has the same build either way.

const UNIT := 40.0 / 580.0 / 32.0        # one of the 2D rig's units, in the model's
const ANKLE := 18.0 * 1.06 * UNIT        # how high the ankle is, standing (elyra_player.py: J, STRETCH)
const BELLY_LEGS := 9.0 * UNIT           # a full belly sets each leg this much further out,
const BELLY_ARMS := 13.0                 # ...and holds the arms this many degrees away from it
const BUILD_ARMS := 8.0                  # a build of 2 would hold them out by this many

var flat: Skeleton3D                     # the one the mesh follows
var _from: Skeleton3D                    # the one the animations pose
var _meshes: Array[MeshInstance3D] = []
var _size: Array[Vector3] = []           # per bone: how much bigger it is along each of its own axes
var _limb: PackedInt32Array = []         # per bone: 0 trunk, 1 left arm, -1 right arm, 2 left leg, -2 right leg
var _sizes := {}
var _thighs: PackedInt32Array = []
var _feet: PackedInt32Array = []
var _blink: PackedInt32Array = []        # the eyes: the only bones an animation scales
var _hips := -1
var _chest := -1
var _aside: Vector3                      # their left, in the hips' own axes
var _ahead: Vector3                      # the way they face, in the chest's


## `scene`: the model as loaded. Its meshes are moved to the new skeleton.
func _init(scene: Node3D) -> void:
	_from = scene.find_children("*", "Skeleton3D", true, false)[0]
	flat = Skeleton3D.new()
	flat.name = "Body"
	for i in _from.get_bone_count():
		var rest := _from.get_bone_global_rest(i)
		flat.add_bone(_from.get_bone_name(i))
		flat.set_bone_rest(i, rest)
		_size.append(Vector3.ONE)
		_limb.append(_limb_of(_from.get_bone_name(i)))
	_from.get_parent().add_child(flat)
	flat.transform = _from.transform
	_hips = _from.find_bone("hips")
	_chest = _from.find_bone("chest")
	_aside = flat.get_bone_rest(_hips).basis.orthonormalized().inverse() * Vector3.RIGHT
	_ahead = flat.get_bone_rest(_chest).basis.orthonormalized().inverse() * Vector3.BACK
	for side in ["L", "R"]:
		_thighs.append(_from.find_bone("thigh." + side))
		_blink.append(_from.find_bone("eye." + side))
		_feet.append(_from.find_bone("foot." + side))
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mi.skeleton = mi.get_path_to(flat) if mi.is_inside_tree() else NodePath("../../" + flat.name)
		_meshes.append(mi)
	set_look({})


## How big each part of the body is, for a look (the sliders in data/rig/options.json) and a style's own proportions
## (data/rig/styles.json: headk, hk). Lengths: trunk (and arms), legs. Thickness: chest (across and through), hips, limbs.
static func sizes(look: Dictionary, head_k := 1.0, high_k := 1.0) -> Dictionary:
	var height := float(look.get("height", 1.0)) * high_k
	var build := float(look.get("build", 1.0))
	return {
		"trunk": height, "legs": height * float(look.get("legs_len", 1.0)), "head": float(look.get("head", 1.0)) * head_k,
		"chest": build, "hips": (46.0 * build + 6.0) / 52.0, "limb": (15.0 * sqrt(build) + 2.0) / 17.0,
		"belly": clampf(float(look.get("belly", 0.0)), 0.0, 1.0), "build": build,
	}


func set_look(look: Dictionary, head_k := 1.0, high_k := 1.0) -> void:
	_sizes = sizes(look, head_k, high_k)
	var s := _sizes
	for i in _size.size():
		var bone := _from.get_bone_name(i)
		match bone.get_slice(".", 0):
			"hips":
				_size[i] = _along(i, s.trunk, s.hips, s.chest)
			"spine", "chest":
				_size[i] = _along(i, s.trunk, s.chest, s.chest)
			"neck":
				_size[i] = _along(i, 1.0, s.head, s.head)
			"head", "eye":
				_size[i] = Vector3.ONE * s.head
			"upper_arm", "forearm":
				_size[i] = _along(i, s.trunk, s.limb, s.limb)
			"thigh", "shin":
				_size[i] = _along(i, s.legs, s.limb, s.limb)
			"hand", "foot", "toes":
				_size[i] = Vector3.ONE * s.limb
	for mi in _meshes:
		var k := mi.find_blend_shape_by_name("belly")
		if k >= 0:
			mi.set_blend_shape_value(k, s.belly)


## Takes on the pose the animation has just set. lying: the body isn't standing on its feet, so it's kept where its feet
## are instead of on the ground.
func pose(lying := false) -> void:
	var s := _sizes
	var at: Array[Vector3] = []
	var turned: Array[Basis] = []
	var before: Array[Transform3D] = []      # where the animation put each bone (Godot only works this out in the tree)
	for i in _from.get_bone_count():         # parents come first
		var up := _from.get_bone_parent(i)
		var was := _from.get_bone_pose(i)
		if up >= 0:
			was = before[up] * was
		before.append(was)
		var b := was.basis.orthonormalized()
		if up < 0:
			at.append(was.origin)
			turned.append(b)
			continue
		var over := before[up]
		var off := over.basis.orthonormalized().inverse() * (was.origin - over.origin)
		if i == _hips:
			at.append(was.origin)
		else:
			at.append(at[up] + turned[up] * (_size[up] * off))
		var limb := _limb[i]
		if absi(limb) == 1:
			var out: float = s.belly * BELLY_ARMS + (s.build - 1.0) * BUILD_ARMS
			b = Basis(turned[_chest] * _ahead, deg_to_rad(out) * signf(limb)) * b
		elif i in _thighs:
			at[i] += turned[_hips] * _aside * s.belly * BELLY_LEGS * signf(limb)
		turned.append(b)
	var move := Vector3.ZERO
	if lying:
		for i in _feet:
			move += (before[i].origin - at[i]) / _feet.size()
	else:
		# The legs are longer or shorter by one amount, so the whole step is: how high the hips ride above the ankle's own
		# height grows by it too, and a foot that was on the ground stays there.
		var ride := 0.0
		var now := 0.0
		for i in _thighs:
			ride += before[i].origin.y / _thighs.size()
			now += at[i].y / _thighs.size()
		move.y = ANKLE * s.limb + (ride - ANKLE) * s.legs - now
	for i in at.size():
		flat.set_bone_pose_position(i, at[i] + move)
		flat.set_bone_pose_rotation(i, turned[i].get_rotation_quaternion())
		var size := _size[i]
		if i in _blink:
			size *= _from.get_bone_pose_scale(i)
		flat.set_bone_pose_scale(i, size)


## Where a bone is now, in the model's own space.
func bone(name: String) -> Transform3D:
	return flat.transform * flat.get_bone_pose(flat.find_bone(name))      # it has no parent, so that's all of it


## A bone's size along itself (its own y, as Blender makes them), from side to side and front to back.
func _along(i: int, long: float, across: float, through: float) -> Vector3:
	var x := _from.get_bone_global_rest(i).basis.x
	var x_across := absf(x.x) >= absf(x.z)
	return Vector3(across if x_across else through, long, through if x_across else across)


static func _limb_of(bone: String) -> int:
	var side := 1 if bone.ends_with(".L") else -1
	match bone.get_slice(".", 0):
		"upper_arm", "forearm", "hand":
			return side
		"thigh", "shin", "foot", "toes":
			return side * 2
	return 0
