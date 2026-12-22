extends SceneTree
## Dev tool: screenshots of STILLGLASS's "living by the lake" pieces (docs/worlds/stillglass.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_stillglass.gd -- <out_dir> [stage ...]
## Stages: "steps" (you and a friend on the listening steps, humming, the lake humming back), "skip" (a stone mid-flight
## from the south ledge, its reflection under it), "odd" (an odd skip: the stone has sunk and its reflection skips on
## alone), "boat" (the reflected boat lying in at the west post, its lily on the bank), "boat_cross" (the boat rowing
## itself across, in the water only), "kept" (a kept night: stars in the lake at midday), "looking" (sat on the looking
## stone, the lake's night down and the view drifted out), "pickups" (skipping stones on the south shore).

## "bank": the north bank, where the lake shows a pine that isn't there. Put "glass" first to see any stage as a glass
## painting (docs/world-mediums-design.md).

const SG_ID := "ffffffff-ffff-ffff-ffff-ffffffffffff"
const BANK := Vector2(-186, -284)
const LOOK := { "hair": "long", "top": "tee", "top_color": "#6f8a4a", "hair_color": "#e3cf9a", "skin": "#8a5a3c" }

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _shot_taken := false
var _shoot_at := -1.0           # the director's clock at which to shoot (-1: by frame count)
var _spec: Dictionary
var _mark := ""


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["steps", "skip", "odd", "boat", "boat_cross", "pickups", "kept", "looking"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/stillglass.json")
		if _stages.has("glass"):   # the world as it is, redrawn as a glass painting
			_stages.erase("glass")
			_overlay(_spec, WorldData.load_json("res://tests/world_fixtures/stillglass_glass.json"))
			_mark = "glass_"
		net.prime_world_spec(SG_ID, _spec)
		router.current_world = SG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", SG_ID)
		paused = false
		return false
	paused = false
	for gate in root.find_children("*", "Control", true, false):   # (with no server to reach, the gate keeps coming back)
		var sc: Script = gate.get_script()
		if sc != null and sc.resource_path.ends_with("/lobby.gd"):
			gate.visible = false
			gate.process_mode = Node.PROCESS_MODE_DISABLED
			gate.set_script(null)
	if _frames < 100:
		return false
	if _frames == 100:
		for n in (["DebugOverlay"] if _stages.has("bank") else ["DebugOverlay", "UI"]):
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		root.get_node("/root/Net")._my_id = "me"
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	var sg = _sg()
	# a frame under xvfb can be slow, so the moving pieces are shot by the director's own clock, not by frame count
	match stage:
		"bank":
			_world._hint.visible = false   # (it would sit right over the reflections)
			_world._player.position = BANK
			_world._companion.position = BANK + Vector2(-32, -24)
			_world._companion.postpone_form_drift(30.0)
			_world._player.look_toward(Vector2(-0.2, 1))
			_world._camera.hold_view(BANK + Vector2(0, 46), 1.0)
			if t == 3:
				_boat_at(int(_spec["stillglass"]["boat"]["moor_s"]) + 12)
				_world._companion._set_form("fox", 0)
				_world._player.look_toward(Vector2.DOWN)
		"steps":
			if t == 60:
				sg.on_hum("peer-1", _world._presence_dir.peer_avatar("peer-1"))
				GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "hum")
				sg._time += 0.5
				sg.on_hum("me", _world._player)
				_shoot_at = sg._time + 1.4
		"skip":
			if t == 60:
				sg.start_flight("me", 1, 6, false)
			if t > 60 and _shoot_at < 0.0 and not sg.flights().is_empty() and float(sg.flights()[0]["t"]) >= 0.42:
				_shoot_at = 0.0
		"odd":
			if t == 60:
				sg.start_flight("me", 0, 3, true)
			if t > 60 and _shoot_at < 0.0 and not sg.flights().is_empty() and sg._air.stones.is_empty():
				_shoot_at = sg._time + 0.35   # the stone has sunk: a moment later its reflection is out on its own
	if _shoot_at >= 0.0 and t < 160 and sg._time >= _shoot_at:
		_shoot_at = INF
		_start = _frames - 160
		t = 160
	if t == 162:
		_shot(stage)
	if t == 166:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _sg() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("on_looking_stone"):
			return d
	return null


func _stand(at: Vector2, comp: Vector2) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world._player.position = at
	_world._companion.position = comp


## Move the shared boat clock so that, right now, the boat is `phase_s` seconds into its loop.
func _boat_at(phase_s: int) -> void:
	var sg = _sg()
	var cfg: Dictionary = sg._boat.duplicate()
	var now_s := int(root.get_node("/root/Net").server_unix_ms() / 1000)
	var period := 2 * (int(cfg["moor_s"]) + int(cfg["cross_s"]))
	cfg["offset_s"] = posmod(phase_s - now_s, period)
	sg._boat = cfg
	sg._moored = -2


func _next() -> void:
	_at += 1
	_start = _frames
	_shot_taken = false
	_shoot_at = -1.0
	var sg = _sg()
	var cfg: Dictionary = _spec["stillglass"]
	match String(_stages[_at]):
		"steps":
			_peer_on("sg_step_3")
			_sit_me("sg_step_1")
		"skip", "odd":
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			# the south ledge throws north; the west one east, which keeps an odd skip's lone reflection in the picture
			var i := 1 if String(_stages[_at]) == "skip" else 0
			var lg: Dictionary = cfg["skip"]["ledges"][i]
			var at := WorldData.to_vec2(lg["at"])
			var d := WorldData.to_vec2(lg["dir"])
			_stand(at - d * 6.0, at - d * 30.0 + Vector2(0, 12))
			_world._player.look_toward(d)
		"boat":
			_boat_at(40)
			var g := WorldData.to_vec2(cfg["boat"]["posts"][0]["gift"])
			_stand(g + Vector2(-30, -18), g + Vector2(-56, -8))
		"boat_cross":
			_boat_at(int(cfg["boat"]["moor_s"]) + int(cfg["boat"]["cross_s"]) / 2)
			var route: Array = (cfg["boat"]["route"] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
			var pos: Vector2 = StillLake.boat_pos(route, { "moored": -1, "from": 0, "to": 1, "t": 0.5 })["pos"]
			# on the north bank above it, looking down at the water
			var y := pos.y - 120.0
			_stand(Vector2(pos.x - 20, y), Vector2(pos.x - 50, y + 10))
		"kept":
			sg.set_kept(true)
			sg._kept_level = float(cfg["kept_night"]["level"])
			var lg: Dictionary = cfg["skip"]["ledges"][1]
			var at := WorldData.to_vec2(lg["at"])
			_stand(at + Vector2(-60, 14), at + Vector2(-90, 22))
		"looking":
			sg.set_kept(false)
			sg._kept_level = 0.0
			sg._look_dn.lie_for = 0.2
			sg._look_dn.fade_in = 0.8
			_sit_me("sg_looking_stone")
		"pickups":
			for q in _spec["pickups"]:
				var p := WorldData.to_vec2(q["position"])
				if p.y > 300.0:
					_stand(p + Vector2(-30, -20), p + Vector2(-60, -10))
					break


func _index(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	push_error("no seat " + id)
	return 0


func _sit_me(id: String) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	var i := _index(id)
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
	_world._seat_dir.sit_on(i)


func _peer_on(id: String) -> void:
	var at: Vector2 = PlayerView.seats.seat(_index(id))["at"]
	var pid := "peer-1"
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "look": LOOK.duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(26, 12)
	pair["companion"].set_remote_state(at + Vector2(26, 12), Vector2.DOWN)


func _shot(tag: String) -> void:
	_shot_taken = true
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/stillglass_%s%s.png" % [_out, _mark, tag]
	img.save_png(path)
	print("SHOT saved ", path)


static func _overlay(on: Dictionary, over: Dictionary) -> void:
	for k in over:
		if on.get(k) is Dictionary and over[k] is Dictionary:
			_overlay(on[k], over[k])
		else:
			on[k] = over[k]
