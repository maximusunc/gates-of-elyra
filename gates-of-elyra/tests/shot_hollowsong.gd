extends SceneTree
## Dev tool: screenshots of LIVING IN HOLLOWSONG (docs/worlds/hollowsong.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_hollowsong.gd -- <out_dir> [stage ...]
## Stages: "choir" (you and two friends on the ledges facing the Answering Wall, humming together, the wall giving it
## back), "harps" (by a wind-harp while all seven sing: strings shimmering, the canyon's chord rippling back), "kept" (a call answered from the
## ground where today's song-pebble lies), "dusk" (lying back on a sunset slab while the canyon gives you back your
## day), "swifts" (swifts wheeling under the north rim), "gather" (flat stones along the dry riverbed),
## "arch" / "howl" (by the Great Arch, before and after a wolf's howl), "landing" (where you arrive), "wrong" (a howl in the north-east:
## the violet answer and its bearing line), "cave" (the crack open, the answering stone on its threshold), "bend" (Cottonwood Bend's
## golden trees), "flats" (Hoodoo Flats), "slabs" (the sunset slabs before anyone lies down), "stair", "pools".

const HOLLOWSONG_ID := "dddddddd-dddd-dddd-dddd-dddddddddddd"
const LOOKS := [
	{ "hair": "long", "top": "tee", "top_color": "#c9603d", "hair_color": "#e3cf9a", "skin": "#8a5a3c" },
	{ "hair": "mohawk", "top_color": "#6f8a4a", "hair_color": "#b5442e", "skin": "#f6d8bf", "glasses": "#2b211c", "scarf": "#d0a33a" },
]

const WRONG_AT := 14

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
	if stage == "choir" and t == 80:
		var friend: Node2D = _world._presence_dir.peer_avatar("peer-1")
		GestureFx.show_on(friend, "hum")
		GestureFx.show_on(_world._player, "hum")
		own.hear(_world._player.position, "hum")
		own.wall_hum("me", _world._player.position)
		own.wall_hum("peer-1", friend.position)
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
	if stage == "wrong" and t == WRONG_AT:
		_world._companion._set_form("wolf", 0)
		_world._secret_dir.try_howl()
	if stage == "arch" or stage == "howl":
		_world._hint.visible = false
		_world._companion.position = Vector2(-18, -20)
		if t == 3:
			_world._companion._set_form("wolf", 0)
		if stage == "howl" and t == 146:
			_world._secret_dir.try_howl()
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
	_world._camera.end_hold()
	match String(_stages[_at]):
		"arch", "howl":
			_world._player.position = Vector2(26, -28)
			_world._player.look_toward(Vector2.LEFT)
			_world._companion.position = Vector2(30, 14)
			_world._companion.instruct_form("wolf")
			_world._companion.postpone_form_drift(30.0)
			_world._camera.hold_view(Vector2(20, -112), 1.0)
			_peer_at(Vector2(84, -10), Vector2.DOWN, 0)
		"landing":
			_stand(_world._player.position if _at == 0 else WorldData.to_vec2(WorldData.load_json("res://tests/world_fixtures/hollowsong.json")["player_spawn"]))
		"bend":
			_stand(Vector2(1500, 600))
			_peer_at(Vector2(1575, 620), Vector2.LEFT, 1)
		"flats":
			_stand(Vector2(300, 700))
		"stair":
			_stand(Vector2(-1400, -250))
		"pools":
			_stand(WorldData.to_vec2(WorldData.load_json("res://tests/world_fixtures/hollowsong.json")["ponds"][0]["center"]) + Vector2(20, 100))
		"slabs":
			_stand(Vector2(-1350, -850))
		"wrong":
			_stand(Vector2(820, -560))
			_world._companion.instruct_form("wolf")
			_world._companion.postpone_form_drift(30.0)
		"cave":
			_stand(Vector2(1180, -1010))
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


func _stand(at: Vector2) -> void:
	_world._player.position = at
	_world._player.look_toward(Vector2.DOWN)
	_world._companion.position = at + Vector2(-34, 6)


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
	_peer_at(s["at"], s.get("face", Vector2.DOWN), look)


func _peer_at(at: Vector2, face: Vector2, look: int) -> void:
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": face, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "look": (LOOKS[look] as Dictionary).duplicate(true), "companion_form": { "species": ["fox", "rabbit"][look], "variant": 0 } })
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
