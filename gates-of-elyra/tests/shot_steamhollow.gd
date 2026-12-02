extends SceneTree
## Dev tool: screenshots of living in STEAMHOLLOW (docs/worlds/steamhollow.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_steamhollow.gd -- <out_dir> [stage ...]
## Stages: "footbath" (you and three friends on the stools round the foot bath, the brazier burning up, the chimes
## ringing, a friend waving), "footbath_empty" (nobody there: banked coals), "lanterns" (by the Grand Soak, two stone
## lanterns lit and their rooms in the mist, one still dim), "eggs" (at today's basket of spring eggs), "lost_bell" (the
## bronze bell found, standing near today's lost glass bell, your companion listening, the bell showing), "steam" (sat
## by the Grand Soak, the mist thinned, a shape in the steam), "floats" (a FLOAT day: lanterns drifting on the Soak),
## "thin" (a THIN day at the landing).
## Saves <out_dir>/steam_<stage>.png.

const ID := "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
	{ "equipped": { "hair": "base:hair_spiky", "headwear": "base:headband" }, "colors": { "top_color": "moss", "hair_color": "ember", "skin_tone": "fair" } },
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_short" }, "colors": { "top_color": "violet", "hair_color": "slate", "skin_tone": "rose" } },
]

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0
var _own = null


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["footbath", "lanterns", "eggs", "lost_bell", "steam", "floats", "thin"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/steamhollow.json"))
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", ID)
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
		for d in _world._kit_dirs:
			if d.has_method("set_odd"):
				_own = d
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	var hd = _world._hangout_dir
	if stage == "footbath":
		hd.fire()._cfg["rise_seconds"] = 0.3
		if t == 140:
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "wave")
			if hd.chimes_view() != null:
				hd.chimes_view().ring(1)
				hd.chimes_view().ring(4)
	if stage == "footbath_empty":
		hd.fire()._cfg["fall_seconds"] = 0.3
	if stage == "lost_bell" and t > 2 and t < 150:
		# stand still with your companion beside you (it listens), a few steps from the bell
		_world._player.velocity = Vector2.ZERO
	if stage == "steam" and t == 100:
		_own._shapes._next = 0.0
	if t == 162:
		_shot(stage)
	if t == 166:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _next() -> void:
	_at += 1
	_start = _frames
	var net := root.get_node("/root/Net")
	if _world._player.is_sitting():
		_world._player.stand_up()
	for pid in _world._presence_dir._remote_pairs.keys():
		_world._presence_dir._on_peer_left(pid)
	match String(_stages[_at]):
		"footbath":
			_sit_me("sh_footbath_s")
			_peer_on("sh_footbath_w", 0)
			_peer_on("sh_footbath_sw", 1)
			_peer_on("sh_footbath_e", 2)
		"footbath_empty":
			_place(Vector2(300, 480), Vector2(330, 490))
		"lanterns":
			_place(Vector2(-262, -230), Vector2(-240, -220))
			net._dispatch("lamp_lit", { "id": "sh_toro_0", "left_ms": 600000, "by": "x" })
			net._dispatch("lamp_lit", { "id": "sh_toro_2", "left_ms": 600000, "by": "x" })
		"eggs":
			var at := _live("spring_eggs")
			_place(at + Vector2(-30, 14), at + Vector2(-52, 20))
		"lost_bell":
			net._discoveries = ["faint_bell"]
			var at2 := _live("lost_bell")
			_place(at2 + Vector2(-50, 10), at2 + Vector2(-80, 16))
			_own._lost_on = true
		"steam":
			_sit_me("sh_soak_bench_1")
		"floats":
			_own.set_odd(SteamAlmanac.FLOAT)
			_place(Vector2(-60, -40), Vector2(-30, -30))
		"thin":
			_own.set_odd(SteamAlmanac.THIN)
			_place(Vector2(0, 600), Vector2(30, 610))


func _live(key: String) -> Vector2:
	for d in _world._kit_dirs:
		if d.has_method("live"):
			for l in d.live():
				if l["key"] == key:
					return l["pos"]
	return Vector2.ZERO


func _place(p: Vector2, c: Vector2) -> void:
	_world._player.position = p
	_world._companion.position = c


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


func _peer_on(id: String, look: int) -> void:
	var at: Vector2 = PlayerView.seats.seat(_index(id))["at"]
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(22, 14), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(22, 14)
	pair["companion"].set_remote_state(at + Vector2(22, 14), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/steam_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
