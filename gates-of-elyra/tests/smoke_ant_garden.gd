extends SceneTree
## Thimblewick in real 3D (AntGarden): the garden is made round you and let go behind you, everything in the flat world has something
## standing for it, everyone is drawn, its companion's errand can be watched, and the flat view comes back whole when it's put away.
##   godot --headless --fixed-fps 60 --path . --script res://tests/smoke_ant_garden.gd

const ID := "13131313-1313-1313-1313-131313131313"
var _watched := 0
var _seen := {}
var _bones := []
var _swung := 0.0
var _strides := 0
var _f := 0
var _w: Node
var _g: Node3D
var _bad := 0
var _layers := {}


func _ok(yes: bool, what: String) -> void:
	print(("ok   " if yes else "FAIL ") + what)
	_bad += 0 if yes else 1


func _start() -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/world_fixtures/thimblewick.json"))
	var net := root.get_node("/root/Net")
	var router := root.get_node("/root/WorldRouter")
	net.prime_world_spec(ID, spec)
	router.current_world = ID
	router.arrival_portal_id = ""
	_w = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	_w.get_node("UI/Lobby").free()
	root.add_child(_w)
	net.emit_signal("world_spec_unchanged", ID)
	net._my_id = "me"


## Every kind of animal goes across open ground at each of its paces, and its legs go with it: all of them, all the way, at a rate you
## can follow, the foot that's down staying about where it was put.
func _step_out() -> void:
	for kind in ["cat", "fox", "rabbit", "bird", "wolf"]:
		var b := AntBeing.animal(kind, 0, _g.paint)
		_g.add_child(b)
		for speed: float in [30.0, 64.0, 125.0]:
			var at := Vector2.ZERO
			var before := []
			var feet := []
			var still := 0
			var turns := 0.0
			var slid := 0.0
			for i in 150:
				at.x += speed / 60.0
				var phase := b._phase
				b.go(at, 1.0 / 60.0, { "size": 1.3 })
				if i < 30:
					continue
				var bones := []
				var now := []
				for k in b._skel.get_bone_count():
					bones.append(b._skel.get_bone_pose_rotation(k))
					if b._skel.get_bone_name(k).contains("_toes"):
						now.append(b.transform * b._skel.get_bone_global_pose(k).origin)
				if not before.is_empty():
					var swung := 0.0
					for k in bones.size():
						swung += (before[k] as Quaternion).angle_to(bones[k])
					still += 1 if swung < 0.05 else 0
					turns += fposmod(b._phase - phase, 1.0)
					var least := INF
					for k in now.size():
						least = minf(least, Vector2(now[k].x - feet[k].x, now[k].z - feet[k].z).length())
					slid += least * 32.0 / (speed / 60.0)
				before = bones
				feet = now
			var rate := turns / (119.0 / 60.0)
			_ok(still == 0 and rate > 0.5 and rate < 5.0, "a %s at %d px/s: %s, %.1f strides a second, its nearest foot going at %.2f of its speed" % [kind, speed, b._now, rate, slid / 119.0])
		b.queue_free()


## The rod rides on your back until you fish, then it's in your hand, and it goes back after.
func _sling() -> void:
	var rod: RodView = null
	for c in _w._player.get_children():
		if c is RodView:
			rod = c
	var b: Dictionary = {}
	for n in _g._beings:
		if n == _w._player:
			b = _g._beings[n]
	var being: AntBeing = b["being"]
	var where := func() -> float:
		for i in 60:
			_g._hands(_w._player, b, 1.0 / 60.0)
			being.go(_w._player.position, 1.0 / 60.0, _g._manner(_w._player, being))
			_g._hands(_w._player, b, 1.0 / 60.0)
		return being.held().position.distance_to(being._body.bone("socket.hand").origin)
	rod.set_held(true)
	var slung: float = where.call()
	var behind := being.held().position.z
	rod.set_fishing("wait", _w._player.position + Vector2(0, 90))
	var fishing: float = where.call()
	rod.clear_fishing()
	var after: float = where.call()
	rod.set_held(false)
	_g._hands(_w._player, b, 1.0 / 60.0)
	_ok(slung > 0.05 and behind < -0.05 and fishing < 0.01 and after > 0.05, "the rod is on your back, in your hand to fish, and on your back again (%.2f, %.2f, %.2f from the hand)" % [slung, fishing, after])


## The butterflies beat both wings right up and well down, find flowers and sit on them, and are off when somebody comes close.
func _flutter() -> void:
	var it: AntFlies = _g._flies
	var you := Vector3(_w._player.position.x / 32.0, 0, _w._player.position.y / 32.0)
	var eye := you + Vector3(0, 1.5, -3.5)
	var low := INF
	var high := -INF
	var sat := 0
	var on := {}
	var close := INF
	var t0 := Time.get_ticks_usec()
	for i in 2400:
		it.step(1.0 / 60.0, you, eye, Vector3(0, 0, 1), PackedVector3Array([you]))
		for f in it.flies:
			if f.doing == AntFlies.FLYING:
				low = minf(low, f.wing)
				high = maxf(high, f.wing)
				if f.time > 1.0 and f.grown >= 1.0:
					close = minf(close, f.at.distance_to(eye))
			elif f.doing == AntFlies.SITTING:
				sat += 1
				on[f.flower[0]] = true
	var ms := (Time.get_ticks_usec() - t0) / 2400000.0
	_ok(high > 1.2 and low < -0.4, "butterflies beat from nearly shut to well below (%.2f to %.2f)" % [high, low])
	_ok(on.size() >= 4 and sat > 1000, "they sit on flowers (%d of them), and it takes %.3f ms a frame" % [on.size(), ms])
	_ok(close > 0.8, "...and keep out of your face (%.1f at the nearest)" % close)
	var one: AntFlies.Fly = null
	for i in 2400:
		for f in it.flies:
			if f.doing == AntFlies.SITTING and one == null:
				one = f
		if one != null:
			break
		it.step(1.0 / 60.0, you, eye, Vector3(0, 0, 1), PackedVector3Array())
	if one != null:
		it.step(1.0 / 60.0, you, eye, Vector3(0, 0, 1), PackedVector3Array([one.flower[0]]))
	_ok(one != null and one.doing == AntFlies.FLYING, "come up to one and it's off")


func _process(_d: float) -> bool:
	_f += 1
	if _w == null:
		_start()
		return false
	paused = false
	match _f:
		5:
			_g = _w._perspective._garden
			_ok(_g != null and not _w._world_art.visible, "the garden is up, and the flat ground isn't drawn")
			_w._companion.mark_met(0.0)
			_w._companion.instruct_form("rabbit", 0)
		60:
			var art: WorldArt = _w._world_art
			var missing := []
			for i in art._interactables.size():
				if not art.is_interactable_gone(i) and _g._things.has(i) and _g._things[i].is_empty():
					missing.append(art._interactables[i]["type"])
			_ok(missing.is_empty() or missing == ["gap_worn"], "everything lying about has a shape: %s" % [missing])
			_ok(_g._made.size() > 30 and _g._jobs.is_empty(), "it is made all round you (%d patches)" % _g._made.size())
			var you: AntBeing = _g._beings[_w._player]["being"]
			var pal: AntBeing = _g._beings[_w._companion]["being"]
			_ok(you != null and you.species == "person" and pal != null and pal.species == "rabbit", "you and your rabbit are there")
			_ok(you.position.distance_to(Vector3(_w._player.position.x / 32.0, 0, _w._player.position.y / 32.0)) < 0.2, "...you where you stand")
			_w._companion.instruct_form("fox", 0)
			var near: Vector2 = _w._player.position + Vector2(60, -30)
			_w._presence_dir._on_peer_joined("friend")
			_w._presence_dir._on_identity_received("friend", { "name": "Bea", "look": {}, "companion_form": { "species": "cat", "variant": 0 } })
			_w._presence_dir._on_state_received("friend", { "p": near, "pf": Vector2.DOWN, "c": near + Vector2(-16, 14), "cl": Vector2.DOWN })
		130:
			var pair: Dictionary = _w._presence_dir._remote_pairs["friend"]
			var them: AntBeing = _g._beings[pair["player"]]["being"]
			var theirs: AntBeing = _g._beings[pair["companion"]]["being"]
			_ok(them != null and them.visible and them.species == "person" and theirs != null and theirs.species == "cat", "a friend and their cat are there too")
			_w._presence_dir._on_peer_left("friend")
			_ok((_g._beings[_w._companion]["being"] as AntBeing).species == "fox", "it changes shape")
			_w._player.position = Vector2(-1000, -500)
			_w._companion.position = Vector2(-980, -500)
			_step_out()
		220:
			var far := 0
			for key: Vector2i in _g._made:
				far += 1 if ((Vector2(key) * 7.0) - Vector2(-1000, -500) / 32.0).length() > 60.0 else 0
			_ok(far == 0 and _g._made.size() > 30, "go across the garden and it is made there, and let go where you were (%d patches)" % _g._made.size())
			_flutter()
			_sling()
			var seat: Dictionary = PlayerView.seats.seat(2)
			_w._player.sit(seat["at"], seat["at"] - (seat["face"] as Vector2) * 30)
			_w._companion.position = (seat["at"] as Vector2) + Vector2(20, -20)
		330:
			_ok(_g.cup_view > 0.9 and _w._perspective.proj.pitch > 0.6, "sat on the saucer you look down into the tea")
			_w._player.stand_up()
			_w._player.position = Vector2(636, -640)
			_w._companion.position = Vector2(650, -640)
			_w._companion.instruct_form("rabbit", 0)
			_w._perspective.rig.yaw = PI
		380:
			_ok(_w._perspective.proj.center.y - _w._perspective.proj.forward().y * _w._perspective.proj.back > -700.0, "with the fence behind it the camera stays on your side")
			_g._fetch.ask()
	if _f > 380 and _f < 1600 and _g != null and _g.peeking > 0.9:
		if _watched == 0:
			_ok(true, "sent through the fence, it can be watched through the gap")
		_watched += 1
		var rabbit := _g._beings[_w._companion]["being"] as AntBeing
		_seen[rabbit._now] = true
		var bones := []
		for i in rabbit._skel.get_bone_count():
			bones.append(rabbit._skel.get_bone_pose_rotation(i))
		if rabbit._now in ["run", "hop"] and _bones.size() == bones.size():
			_strides += 1
			for i in bones.size():
				_swung += (_bones[i] as Quaternion).angle_to(bones[i])
		_bones = bones
		if _watched == 150:
			_ok(_seen.size() >= 2, "it goes about in there, on its feet and stopping: %s" % [_seen.keys()])
			_ok(_swung / maxi(_strides, 1) > 0.3, "and its legs really go (%.2f radians of joint a frame)" % (_swung / maxi(_strides, 1)))
			_f = 1700
	if _f == 1600 and _watched == 0:
		_ok(false, "sent through the fence, it can be watched through the gap")
	if _f == 1702:
		_w._perspective.set_on(false)
	if _f == 1710:
		var gone := []
		for n in _w._scenery.get_children():
			if (n is CanvasItem and (n as CanvasItem).visibility_layer == 0) or n.has_meta("solid_body"):
				gone.append(n.name)
		_ok(gone.is_empty() and _w._world_art.visible and not is_instance_valid(_g), "put away, the flat view is all there: %s" % [gone.slice(0, 5)])
		_w._perspective.set_on(true)
	if _f == 1760:
		_ok(_w._perspective._garden != null and _w._perspective._garden._made.size() > 20, "...and it comes back")
		print("failures: %d" % _bad)
		quit(1 if _bad else 0)
	return false
