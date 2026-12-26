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
## Clothes and hair are skinned to the same bones, so they follow. Every choice of hair, ears, top and bottom is a mesh of its
## own, named for the look that asks for it ("hair_bun"), and only the ones a look wears are shown (worn). The belly isn't a bone: it's a shape key in the model
## ("belly", elyra_player.py), a second place for every vertex that the mesh blends toward.
##
## The numbers are the 2D drawing's that came before this model, so a look saved then has the same build now.

const UNIT := 40.0 / 580.0 / 32.0        # one of the units the player was measured in (580 to a 40 px cell), in the model's
const ANKLE := 18.0 * 1.06 * UNIT        # how high the ankle is, standing (elyra_player.py: J, STRETCH)
const BELLY_LEGS := 9.0 * UNIT           # a full belly sets each leg this much further out,
const BELLY_ARMS := 13.0                 # ...and holds the arms this many degrees away from it
const BUILD_ARMS := 8.0                  # a build of 2 would hold them out by this many
const WORN := {"kind": "person", "hair": "bob", "ear": "round", "top": "sweater", "bottom": "trousers", "tail": "", "hat": ""}      # what a mesh's name may start with, and what a look wears if it doesn't say
const IF_ANY := ["scarf", "horns", "antennae"]      # worn if the look gives them a colour
const BEARDS := {"person": "person", "critter": "person"}      # a kind whose beard is another's: a critter's muzzle comes through it
const PATCHES := {"coat": "coat", "dress": "dress", "robe": "coat"}            # which belly patch fits a top; the short one fits the rest
const LONG_SLEEVES := ["sweater", "coat", "robe", "cape", "poncho", "waistcoat"]    # under any other top the arms are bare,
const LONG_LEGS := ["trousers", "baggy"]           # ...and under any other bottom, the legs
const OVER_A_SHIRT := ["cape", "poncho", "waistcoat"]      # their sleeves are the shirt's (the waistcoat carries its own shirt)
const SHIRTED := ["cape", "poncho"]                # worn over the shirt, which is a mesh of its own
const OVER_NO_PATCH := ["poncho", "waistcoat"]     # no belly patch shows under these
const HATS_ON_TOP := ["", "flowers"]               # nothing is pressed flat under these (the flowers press their own band)

## One pose of the animated skeleton, worked out as far as it goes without knowing the body, so a pose can be kept and put on
## many bodies.
class Stance extends RefCounted:
	var lying := false                   # not standing on its feet: it's kept where its feet are, not on the ground
	var at: Array[Vector3] = []          # per bone: where it is,
	var turned: Array[Basis] = []        # how it's turned,
	var off: Array[Vector3] = []         # where it starts, from the bone it hangs on and in that one's own axes,
	var size: Array[Vector3] = []        # and its own size (a blink)


var flat: Skeleton3D                     # the one the mesh follows
var _from: Skeleton3D                    # the one the animations pose
var _meshes: Array[MeshInstance3D] = []
var _up: PackedInt32Array = []           # per bone: the one it hangs on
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
		_up.append(_from.get_bone_parent(i))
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
## wide: the head's shape is how wide it is for its height.
static func sizes(look: Dictionary, head_k := 1.0, high_k := 1.0) -> Dictionary:
	var height := float(look.get("height", 1.0)) * high_k
	var build := float(look.get("build", 1.0))
	return {
		"trunk": height, "legs": height * float(look.get("legs_len", 1.0)), "head": float(look.get("head", 1.0)) * head_k,
		"chest": build, "hips": (46.0 * build + 6.0) / 52.0, "limb": (15.0 * sqrt(build) + 2.0) / 17.0,
		"wide": PlayerStyles.head_width(String(look.get("head_shape", "round"))),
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
			"spine", "chest", "cape":
				_size[i] = _along(i, s.trunk, s.chest, s.chest)
			"neck":
				_size[i] = _along(i, 1.0, s.head, s.head)
			"head":
				_size[i] = _along(i, s.head, s.head * s.wide, s.head * s.wide)
			"eye":
				_size[i] = Vector3.ONE * s.head
			"upper_arm", "forearm":
				_size[i] = _along(i, s.trunk, s.limb, s.limb)
			"thigh", "shin":
				_size[i] = _along(i, s.legs, s.limb, s.limb)
			"hand", "foot", "toes":
				_size[i] = Vector3.ONE * s.limb
			"tail1", "tail2", "tail3":                  # so it reaches the ground from most heights and stays in the picture,
				_size[i] = Vector3.ONE * clampf(s.legs, 0.8, 1.3)
			"brush1", "brush2":                         # ...and this one the shoulders
				_size[i] = Vector3.ONE * s.trunk
	for mi in _meshes:
		mi.visible = worn(mi.name, look)
		var hat := String(look.get("hat", ""))
		var keys := {"belly": s.belly, "hat": 0.0 if hat in HATS_ON_TOP else 1.0, "crown": 1.0 if hat == "flowers" else 0.0}
		for name: String in keys:
			var k := mi.find_blend_shape_by_name(name)
			if k >= 0:
				mi.set_blend_shape_value(k, keys[name])


## How big one part is, as `sizes` has it.
func size_of(part: String) -> float:
	return _sizes[part]


## Whether a look wears one of the model's meshes. What everyone has (the body) isn't named for a choice.
static func worn(mesh: String, look: Dictionary) -> bool:
	if mesh in IF_ANY:
		return String(look.get(mesh, "")) != ""
	var what := mesh.get_slice("_", 0)
	var kind := String(look.get("kind", WORN["kind"]))
	if what == "beard":
		return String(look.get("beard", "")) != "" and mesh == "beard_" + String(BEARDS.get(kind, kind))
	if mesh == "shirt":
		return look.get("top", WORN["top"]) in SHIRTED
	if what == "patch":
		return String(look.get("belly_color", "")) != "" and not look.get("top", WORN["top"]) in OVER_NO_PATCH and mesh == "patch_" + String(PATCHES.get(look.get("top", WORN["top"]), "short"))
	if kind == "robot" and what in ["hair", "ear"]:
		return false
	if mesh == "skin_arms":
		return not look.get("top", WORN["top"]) in LONG_SLEEVES
	if mesh == "skin_legs":
		return not look.get("bottom", WORN["bottom"]) in LONG_LEGS
	return not WORN.has(what) or mesh == "%s_%s" % [what, look.get(what, WORN[what])]


## Copies of the model that follow the same skeleton (each may stand somewhere else): the belly grows on all of them, and
## they wear the same.
func follow(meshes: Array[MeshInstance3D]) -> void:
	_meshes = meshes.duplicate()


## The pose the animation has just set.
func stance(lying := false) -> Stance:
	var s := Stance.new()
	s.lying = lying
	var all: Array[Transform3D] = []         # by hand: Godot only works these out for a skeleton in the tree
	for i in _from.get_bone_count():         # parents come first
		var up := _from.get_bone_parent(i)
		var was := _from.get_bone_pose(i)
		if up >= 0:
			was = all[up] * was
		all.append(was)
		s.at.append(was.origin)
		s.turned.append(was.basis.orthonormalized())
		s.off.append(s.turned[up].inverse() * (was.origin - s.at[up]) if up >= 0 else was.origin)
		s.size.append(_from.get_bone_pose_scale(i) if i in _blink else Vector3.ONE)
	return s


## Takes on the pose the animation has just set.
func pose(lying := false) -> void:
	take(stance(lying))


## Takes on a pose.
func take(p: Stance) -> void:
	var s := _sizes
	var at: Array[Vector3] = []
	var turned: Array[Basis] = []
	var arms_out: float = s.belly * BELLY_ARMS + (s.build - 1.0) * BUILD_ARMS
	var ahead := Vector3.ZERO
	for i in _up.size():
		var up := _up[i]
		var b := p.turned[i]
		if up < 0 or i == _hips:
			at.append(p.at[i])
		else:
			at.append(at[up] + turned[up] * (_size[up] * p.off[i]))
		var limb := _limb[i]
		if limb == 0:
			if i == _chest:
				ahead = b * _ahead
		elif absi(limb) == 1:
			if arms_out != 0.0:
				b = Basis(ahead, deg_to_rad(arms_out) * limb) * b
		elif up == _hips:
			at[i] += turned[_hips] * _aside * (s.belly * BELLY_LEGS * signf(limb))
		turned.append(b)
	var move := Vector3.ZERO
	if p.lying:
		for i in _feet:
			move += (p.at[i] - at[i]) / _feet.size()
	else:
		# The legs are longer or shorter by one amount, so the whole step is: how high the hips ride above the ankle's own
		# height grows by it too, and a foot that was on the ground stays there.
		var ride := 0.0
		var now := 0.0
		for i in _thighs:
			ride += p.at[i].y / _thighs.size()
			now += at[i].y / _thighs.size()
		move.y = ANKLE * s.limb + (ride - ANKLE) * s.legs - now
	for i in at.size():
		var b := turned[i]
		var size := _size[i] * p.size[i]
		flat.set_bone_pose(i, Transform3D(Basis(b.x * size.x, b.y * size.y, b.z * size.z), at[i] + move))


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
