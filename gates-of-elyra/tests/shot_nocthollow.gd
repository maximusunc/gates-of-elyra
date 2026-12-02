extends SceneTree
## Dev tool: screenshots of LIVING IN NOCTHOLLOW (docs/worlds/nocthollow.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_nocthollow.gd -- <out_dir> [stage ...]
## Stages: "circle" (you and two friends on the Starfall's tuffets, the star burning high, a friend waving, the crystals
## ringing), "circle_empty" (nobody there: the star resting low), "bed" (the star-bed beside the circle, its spots at every
## stage), "bed_open" (every spot open, all five kinds), "waylights" (a vein with two waylights woken gold and one dim),
## "mote" (today's star-mote, your companion looking at it), "bright" (a bright night on the Mere: every lily-light
## blazing, and the mere-drop up the shore), "far_night" (lying back on the Rise under the far night, a star falling),
## "gather" (starmoss to pick up by the circle).

const NOCTHOLLOW_ID := "66666666-6666-6666-6666-666666666666"
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
	{ "equipped": { "hair": "base:hair_spiky", "headwear": "base:headband", "accessory": "base:glasses" }, "colors": { "top_color": "moss", "hair_color": "ember", "skin_tone": "fair" } },
]

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["circle", "bed", "waylights", "far_night"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(NOCTHOLLOW_ID, WorldData.load_json("res://tests/world_fixtures/nocthollow.json"))
		router.current_world = NOCTHOLLOW_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", NOCTHOLLOW_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		var layer := _world.get_node_or_null("DebugOverlay") as CanvasLayer
		if layer != null:
			layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	var hd = _world._hangout_dir
	if stage == "circle":
		hd.fire()._cfg["rise_seconds"] = 0.3
		if t == 140:
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "wave")
			if hd.chimes_view() != null:
				hd.chimes_view().ring(1)
				hd.chimes_view().ring(3)
	if stage == "circle_empty":
		hd.fire()._cfg["fall_seconds"] = 0.3
	if stage == "far_night":
		var nd = _world._night_dir
		nd.night()._raw = 1.0
		nd.night()._hold = 45.0
		if t < 150:
			_own()._star_wait = 999.0   # the shot's star is the visit's first (the one that points the way)
		if t == 150:
			var own = _own()
			own._star_wait = 0.0
		if t == 155:
			pass
	if stage == "mote" and t > 2 and t < 150:
		var dd = _daily()
		if dd != null:
			var l: Array = dd.live().filter(func(x: Dictionary) -> bool: return x["key"] == "star_mote")
			if not l.is_empty():
				_world._companion.glance_toward(l[0]["pos"])
	if t == 157 and stage == "far_night":
		_shot(stage)
	elif t == 162 and stage != "far_night":
		_shot(stage)
	if t == 166:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _own():
	for d in _world._kit_dirs:
		if (d.get_script() as Script).resource_path.ends_with("mechanics/worlds/nocthollow.gd"):
			return d
	return null


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


func _next() -> void:
	_at += 1
	_start = _frames
	var seats: SeatLogic = PlayerView.seats
	var net := root.get_node("/root/Net")
	net._my_id = "me"
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world.show_hint("")   # each shot shows only its own line
	for pid in _world._presence_dir._remote_pairs.keys():
		_world._presence_dir._on_peer_left(pid)
	match String(_stages[_at]):
		"circle":
			_sit_me("nh_star_seat_2")
			_peer_on(seats, "nh_star_seat_0", 0)
			_peer_on(seats, "nh_star_seat_5", 1)
		"circle_empty":
			_world._player.position = Vector2(40, 990)
			_world._companion.position = Vector2(70, 1000)
		"bed", "bed_open":
			var now: int = net.server_unix_ms()
			var h := 3600000
			var plots: Array = []
			var kinds := ["starbell", "glass_orchid", "moonwhorl", "lantern_pod", "skyfoam"]
			if String(_stages[_at]) == "bed":
				var ages := [2, 25, 45, 90, 600, 21 * 60 + 20, -1, 75, 5]
				for i in ages.size():
					if int(ages[i]) >= 0:
						plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - int(ages[i]) * 60000, "by": "x%d" % i, "name": "Quiet Lantern" })
			else:
				for i in 9:
					plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - (2 + i) * h, "by": "x%d" % i, "name": "Quiet Lantern" })
			net._dispatch("garden", { "full": true, "plots": plots, "grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })
			_world._player.position = Vector2(150, 914)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(110, 924)
		"waylights":
			var lamps: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp"))
			var ids: Array = []
			for e in lamps:
				ids.append(String(e["lamp"]))
			ids.sort()
			# the vein from the Mere's south shore east toward the steppe: wake two, leave the next dim
			var near: Array = lamps.filter(func(x: Dictionary) -> bool: return (x["pos"] as Vector2).distance_to(Vector2(420, 260)) < 400)
			near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).y < (b["pos"] as Vector2).y)
			for k in mini(2, near.size()):
				net._dispatch("lamp_lit", { "id": String(near[k]["lamp"]), "left_ms": 600000, "by": "x" })
			var mid: Vector2 = (near[0]["pos"] as Vector2) if not near.is_empty() else Vector2(400, 200)
			_world._player.position = mid + Vector2(-40, 90)
			_world._companion.position = mid + Vector2(-70, 100)
		"mote":
			var dd = _daily()
			var l: Array = dd.live().filter(func(x: Dictionary) -> bool: return x["key"] == "star_mote")
			var at: Vector2 = l[0]["pos"] if not l.is_empty() else Vector2.ZERO
			_world._player.position = at + Vector2(-50, 30)
			_world._companion.position = at + Vector2(-20, 34)
		"bright":
			var own = _own()
			own.set_bright(true)
			# the mere-drop at its south-shore spot, shown as if you'd walked there together
			var dd = _daily()
			var f: Dictionary = {}
			for fi in dd._finds.size():
				if dd._finds[fi]["key"] == "mere_drop":
					var e := { "pos": dd._finds[fi]["spots"][0], "label": "a mere-drop", "id": "daily_mere_drop_0", "_taken": true }
					var view = dd.DailyFindView.new()
					view.position = e["pos"]
					view.setup(dd._finds[fi]["look"], "nh_mere_drop")
					_world._scenery.add_child(view)
			_world._player.position = Vector2(90, -250)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(126, -268)
		"far_night":
			_sit_me("nh_rise_bed_1")
		"gather":
			var moss: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("nh_starmoss"))
			moss.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).distance_to(Vector2(0, 900)) < (b["pos"] as Vector2).distance_to(Vector2(0, 900)))
			_world._player.position = (moss[0]["pos"] as Vector2) + Vector2(10, 44)
			_world._companion.position = (moss[0]["pos"] as Vector2) + Vector2(-24, 50)


func _index(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	push_error("no seat " + id)
	return 0


func _sit_me(id: String) -> void:
	var i := _index(id)
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
	_world._seat_dir.sit_on(i)


func _peer_on(seats: SeatLogic, id: String, look: int) -> void:
	var s: Dictionary = seats.seat(_index(id))
	var at: Vector2 = s["at"]
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	var face: Vector2 = s.get("face", Vector2.DOWN)
	net.emit_signal("state_received", pid, { "p": at, "pf": face, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	var rp = pair["player"]
	rp.position = at
	rp.set_remote_state(at, face)
	var rc = pair.get("companion")
	if rc != null:
		rc.position = at + Vector2(26, 12)
		rc.set_remote_state(at + Vector2(26, 12), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/nocthollow_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
