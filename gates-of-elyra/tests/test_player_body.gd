class_name TestPlayerBody
## Tests for the body sliders on the player's 3D model (PlayerBody).
##
## Pins the design: the starter body is drawn exactly as it was animated; on any other, bones stay joined and only change
## length and thickness, feet that were on the ground stay on it, the head keeps its shape, and the heights come out as
## they did when players were drawn in 2D, so a look saved then is as tall now.

const MODEL := "res://assets/rig3d/player.glb"
const FPS := 24.0
const TALL := {"height": 1.3, "legs_len": 1.25, "build": 1.3, "head": 1.15, "belly": 1.0}
const SMALL := {"height": 0.8, "legs_len": 0.8, "build": 0.8, "head": 0.85}

static var _scene: Node3D
static var _from: Skeleton3D
static var _player: AnimationPlayer
static var _body: PlayerBody


static func run_all() -> int:
	var fails := 0
	print("TestPlayerBody")
	if not _load():
		return _check("the model loads", false)
	fails += _test_the_starter_body_is_untouched()
	fails += _test_bones_stay_joined()
	fails += _test_feet_stay_on_the_ground()
	fails += _test_the_head_keeps_its_shape()
	fails += _test_heights_are_what_they_were()
	fails += _test_lying_keeps_the_feet_in_place()
	fails += _test_the_belly()
	fails += _test_only_what_is_worn_shows()
	_scene.free()
	return fails


static func _load() -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(MODEL), state) != OK:
		return false
	_scene = doc.generate_scene(state, FPS)
	_from = _scene.find_children("*", "Skeleton3D", true, false)[0]
	_player = _scene.find_children("*", "AnimationPlayer", true, false)[0]
	_body = PlayerBody.new(_scene)
	return true


## Sets the animated skeleton to one frame. (The model isn't in the tree here, so the tracks are read by hand.)
static func _at(action: String, frame: int) -> void:
	_from.reset_bone_poses()
	var a := _player.get_animation(action)
	for t in a.get_track_count():
		var i := _from.find_bone(a.track_get_path(t).get_concatenated_subnames())
		match a.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				_from.set_bone_pose_position(i, a.position_track_interpolate(t, frame / FPS))
			Animation.TYPE_ROTATION_3D:
				_from.set_bone_pose_rotation(i, a.rotation_track_interpolate(t, frame / FPS))
			Animation.TYPE_SCALE_3D:
				_from.set_bone_pose_scale(i, a.scale_track_interpolate(t, frame / FPS))
	_body.pose(action.begins_with("lie"))


static func _where(bone: String) -> Vector3:
	return _body.bone(bone).origin


static func _was(bone: String) -> Vector3:
	return _animated(_from.find_bone(bone)).origin


## Where the animation puts a bone, by hand: Godot only works that out for a skeleton in the tree.
static func _animated(i: int) -> Transform3D:
	var up := _from.get_bone_parent(i)
	return _from.get_bone_pose(i) if up < 0 else _animated(up) * _from.get_bone_pose(i)


static func _test_the_starter_body_is_untouched() -> int:
	_body.set_look({})
	var worst := 0.0
	for action in [["idle", 5], ["walk", 3], ["run", 4], ["sit", 0], ["lie", 0], ["hold", 0]]:
		_at(action[0], action[1])
		for i in _from.get_bone_count():
			var a := _animated(i)
			var b := _body.flat.get_bone_pose(i)
			worst = maxf(worst, a.origin.distance_to(b.origin))
			for k in 3:
				worst = maxf(worst, a.basis[k].distance_to(b.basis[k]))
	return _check("the starter body is posed exactly as it was animated (%f)" % worst, worst < 0.0005)


static func _test_bones_stay_joined() -> int:
	var fails := 0
	for look in [TALL, SMALL]:
		_body.set_look(look)
		var s := PlayerBody.sizes(look)
		for frame in [0, 4, 11]:
			_at("run", frame)
			for bones in [["thigh.L", "shin.L", s.legs], ["shin.R", "foot.R", s.legs], ["upper_arm.L", "forearm.L", s.trunk], ["forearm.R", "hand.R", s.trunk]]:
				var now := _where(bones[0]).distance_to(_where(bones[1]))
				var was := _was(bones[0]).distance_to(_was(bones[1]))
				if absf(now - was * float(bones[2])) > 0.001:
					fails += _check("%s to %s is %.3f times as long, not %.3f" % [bones[0], bones[1], now / was, bones[2]], false)
	return fails + _check("arms and legs change length and stay joined", fails == 0)


static func _test_feet_stay_on_the_ground() -> int:
	var worst := 0.0
	var px := 0.0
	for look in [TALL, SMALL, {"build": 1.3}, {"legs_len": 1.25}]:
		_body.set_look(look)
		var limb: float = PlayerBody.sizes(look).limb
		for action in [["idle", 16], ["walk", 8], ["run", 16], ["sit", 1], ["hold", 1]]:
			for frame in int(action[1]):
				_at(action[0], frame)
				for foot in ["foot.L", "foot.R"]:
					var high := _was(foot).y - PlayerBody.ANKLE       # how far its ankle is off the height it stands at
					if absf(high) < 0.01:
						worst = maxf(worst, absf(_where(foot).y - PlayerBody.ANKLE * limb))
	px = worst * 32.0
	return _check("a foot on the ground stays on it, for any legs (%.2f px off)" % px, px < 0.35)


static func _test_the_head_keeps_its_shape() -> int:
	_body.set_look(TALL, 1.24, 0.8)
	_at("run", 4)
	var b := _body.bone("head").basis
	var want := 1.15 * 1.24
	var ok := true
	for k in 3:
		ok = ok and absf(b[k].length() - want) < 0.001
	var fails := _check("the head only gets bigger or smaller, whatever the body does", ok and absf(b.x.dot(b.y)) < 0.001)
	_body.set_look({"head_shape": "wide"})
	_at("idle", 0)
	b = _body.bone("head").basis
	var sizes := [b.x.length(), b.y.length(), b.z.length()]
	sizes.sort()
	return fails + _check("a wide head is wider, and no taller", absf(sizes[0] - 1.0) < 0.001 and absf(sizes[2] - PlayerStyles.head_width("wide")) < 0.001)


static func _test_heights_are_what_they_were() -> int:
	var fails := 0
	_body.set_look({})
	_at("idle", 0)
	var plain := _where("upper_arm.L").y
	# how high the shoulders were beside the starter's, when players were drawn in 2D
	for was in [[TALL, 1.418], [SMALL, 0.746], [{"height": 1.3}, 1.279], [{"legs_len": 0.8}, 0.914], [{"height": 0.8, "legs_len": 1.25}, 0.9]]:
		_body.set_look(was[0])
		_at("idle", 0)
		var now := _where("upper_arm.L").y / plain
		if absf(now - was[1]) > 0.03:
			fails += _check("%s: shoulders at %.2f of the starter's, and they were at %.2f" % [was[0], now, was[1]], false)
	return fails + _check("the sliders make you as tall as they always have", fails == 0)


static func _test_lying_keeps_the_feet_in_place() -> int:
	var worst := 0.0
	for look in [TALL, SMALL]:
		_body.set_look(look)
		for action in ["lie", "lie_up"]:
			_at(action, 0)
			worst = maxf(worst, ((_where("foot.L") + _where("foot.R")) - (_was("foot.L") + _was("foot.R"))).length() / 2.0)
	return _check("lying down, feet stay where they were and the head reaches further", worst < 0.001)


static func _test_the_belly() -> int:
	var mi: MeshInstance3D = _scene.find_child("top_sweater", true, false)
	var k := mi.find_blend_shape_by_name("belly")
	if k < 0:
		return _check("the clothes have a belly to grow", false)
	_body.set_look({"belly": 0.6})
	var fails := _check("the slider grows it", is_equal_approx(mi.get_blend_shape_value(k), 0.6))
	_body.set_look({})
	fails += _check("and takes it away", mi.get_blend_shape_value(k) == 0.0)
	_at("idle", 0)
	var thin := _where("hand.L").x
	_body.set_look({"belly": 1.0})
	_at("idle", 0)
	return fails + _check("the arms make room for it", _where("hand.L").x > thin + 0.03)


## Every hairstyle, pair of ears, top and bottom a look may ask for is in the model, and only the ones asked for are drawn.
static func _test_only_what_is_worn_shows() -> int:
	var ok := true
	var choices: Dictionary = PlayerLook.rules()["choices"]
	for field in PlayerBody.WORN:
		for one in choices[field]:
			_body.set_look({field: one})
			var shown := []
			for mi: MeshInstance3D in _scene.find_children(field + "_*", "MeshInstance3D", true, false):
				if mi.visible:
					shown.append(String(mi.name))
			if shown != ([] if one in ["none", ""] else ["%s_%s" % [field, one]]):
				ok = _check("%s %s shows %s" % [field, one, shown], false) == 0
	_body.set_look({})
	var fails := _check("every kind, hairstyle, ear, top, bottom and tail is there, and only the one worn shows", ok and _shows("body"))
	# arms and legs are only there where the clothes end; a scarf or beard only if it has a colour
	fails += _check("long sleeves and trousers cover the arms and legs", not _shows("skin_arms") and not _shows("skin_legs"))
	fails += _check("no scarf or beard unless asked for", not _shows("scarf") and not _shows("beard_person"))
	_body.set_look({"top": "tee", "bottom": "shorts", "scarf": "#5f8a5a", "beard": "#7a4a2e"})
	fails += _check("short ones don't", _shows("skin_arms") and _shows("skin_legs"))
	fails += _check("a scarf and a beard, when they have a colour", _shows("scarf") and _shows("beard_person"))
	_body.set_look({"top": "dress", "bottom": "trousers", "belly": 0.6})
	var dress: MeshInstance3D = _scene.find_child("top_dress", true, false)
	for kind: String in ["critter", "dino", "alien", "robot"]:
		_body.set_look({"kind": kind, "hair": "curly", "ear": "cat", "beard": "#7a4a2e", "horns": "#f4e6cc", "belly_color": "#f4e6cc", "top": "coat"})
		var own: String = "beard_person" if kind == "critter" else "beard_" + kind
		var bare: bool = kind == "robot"
		fails += _check("a %s has its own head and a beard that fits it, horns and a belly%s" % [kind, ", and no hair or ears" if bare else ""],
			_shows(own) and _shows("horns") and _shows("patch_coat") and not _shows("patch_short") and not _shows("kind_person") and _shows("hair_curly") != bare and _shows("ear_cat") != bare)
	_body.set_look({"top": "dress", "bottom": "trousers", "belly": 0.6})
	fails += _check("a round belly pushes out whatever top is worn", is_equal_approx(dress.get_blend_shape_value(dress.find_blend_shape_by_name("belly")), 0.6))
	_body.set_look({})
	return fails


static func _shows(mesh: String) -> bool:
	return (_scene.find_child(mesh, true, false) as MeshInstance3D).visible


static func _check(what: String, ok: bool) -> int:
	print("  %s: %s" % ["ok" if ok else "FAIL", what])
	return 0 if ok else 1
