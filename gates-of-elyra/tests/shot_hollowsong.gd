extends SceneTree
## Dev tool: screenshots of LIVING IN HOLLOWSONG (docs/worlds/hollowsong.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_hollowsong.gd -- <out_dir> [stage ...]
## Stages: "choir" (you and two friends on the Choir's ledges, the Sounding Stone warm, a hum coming back off the walls),
## "harps" (by a wind-harp while all seven sing: strings shimmering, the canyon's chord rippling back), "cairns" (the
## cairn field at every stage), "cairns_open" (every cairn finished, all five kinds), "kept" (a call answered from the
## ground where today's song-pebble lies), "dusk" (lying back on a sunset slab while the canyon gives you back your
## day), "swifts" (swifts wheeling under the north rim), "gather" (flat stones along the dry riverbed).

const HOLLOWSONG_ID := "dddddddd-dddd-dddd-dddd-dddddddddddd"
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
			_stages = ["choir", "harps", "cairns", "kept", "dusk"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(HOLLOWSONG_ID, WorldData.load_json("res://tests/world_fixtures/hollowsong.json"))
		router.current_world = HOLLOWSONG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", HOLLOWSONG_ID)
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
	var own = _own()
	var hd = _world._hangout_dir
	if stage == "choir":
		hd.fire()._cfg["rise_seconds"] = 0.3
		if t == 128:
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "wave")
			GestureFx.show_on(_world._player, "hum")
			own.hear(_world._player.position, "hum")
	if stage == "harps" and t == 120:
		own.canyon_sings()
	if stage == "kept" and t == 120:
		own.hear(_world._player.position, "hum")
	if stage == "kept" and t > 120 and t < 160 and own.answers() == 0:
		own.update(0.05)
	if stage == "dusk":
		var nd = _world._night_dir
		nd.night()._raw = 1.0
		nd.night()._hold = 45.0
		if t == 140 or t == 150:
			own.give_back()
	if t == 162:
		_shot(stage)
	if t == 166:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _own():
	for d in _world._kit_dirs:
		if (d.get_script() as Script).resource_path.ends_with("mechanics/worlds/hollowsong.gd"):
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
	var own = _own()
	match String(_stages[_at]):
		"choir":
			_sit_me("hs_choir_ledge_1")
			_peer_on(seats, "hs_choir_ledge_3", 0)
			_peer_on(seats, "hs_choir_ledge_5", 1)
		"harps":
			for i in 7:
				net._dispatch("lamp_lit", { "id": "hs_harp_%d" % i, "left_ms": 480000, "by": "x" })
			_world._player.position = Vector2(-700, -440)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(-740, -436)
		"cairns", "cairns_open":
			var now: int = net.server_unix_ms()
			var h := 3600000
			var plots: Array = []
			var kinds := ["feather", "ochre", "balanced", "bell", "sage"]
			if String(_stages[_at]) == "cairns":
				var ages := [2, 25, 45, 90, 600, 21 * 60 + 20, -1, 75, 5]
				for i in ages.size():
					if int(ages[i]) >= 0:
						plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - int(ages[i]) * 60000, "by": "x%d" % i, "name": "Amber Wren" })
			else:
				for i in 9:
					plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - (2 + i) * h, "by": "x%d" % i, "name": "Amber Wren" })
			net._dispatch("garden", { "full": true, "plots": plots, "grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })
			_world._player.position = Vector2(-1290, 226)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(-1330, 232)
		"kept":
			var at: Vector2 = own.kept_today()
			_world._player.position = at + Vector2(-110, 50)
			_world._companion.position = at + Vector2(-140, 60)
		"dusk":
			own.hear(Vector2(-1100, -700), "hum")
			own.hear(Vector2(-1500, -500), "harp:1")
			_sit_me("hs_sunset_slab_1")
		"swifts":
			_world._player.position = Vector2(320, -540)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(290, -530)
		"gather":
			var st: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("hs_flat_stone"))
			st.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).distance_to(Vector2(-1300, 80)) < (b["pos"] as Vector2).distance_to(Vector2(-1300, 80)))
			_world._player.position = (st[0]["pos"] as Vector2) + Vector2(10, 44)
			_world._companion.position = (st[0]["pos"] as Vector2) + Vector2(-24, 50)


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
	var path := "%s/hollowsong_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
