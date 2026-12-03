extends SceneTree
## Dev tool: screenshots of living in DRIFTHALLOW (docs/worlds/drifthallow.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_drifthallow.gd -- <out_dir> [stage ...]
## Stages: "angels" (you and a friend lying in the Lying Field, angels pressed either side), "tracks" (your fox leading
## you along the hare's night line), "find" (the end of the owl's line, what it left), "play" (the shapes your
## companion leaves playing), "song" (Glasswater singing, the crack across it), "clear" (a clear-ice day), "lookback"
## (stopping after a long walk). Saves <out_dir>/dh_<stage>.png.

const ID := "99999999-9999-9999-9999-999999999999"
const LOOK := { "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } }

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _own = null
var _spec: Dictionary
var _song_ms := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["angels", "tracks", "find", "play", "song", "clear", "lookback"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/drifthallow.json")
		net.prime_world_spec(ID, _spec)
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
		root.get_node("/root/Net")._my_id = "me"
		for d in _world._kit_dirs:
			if d.has_method("today_trail"):
				_own = d
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	var p: Vector2 = _world._player.position
	var c: Vector2 = _world._companion.position
	match stage:
		"tracks":
			_world._companion.postpone_form_drift(30.0)
			if p.distance_to(c) > 50.0:
				_world._player.position = p.move_toward(c, 1.7)
		"song":
			_own.sing_at(_song_ms + int(t * 16.6) + 400)
			_world._camera.hold_view(Vector2(-110, 270), 0.7)   # the whole lake, where the cracks run
		"lookback":
			if t < 220:
				_world._player.position = Vector2(-700 + t * 4.0, 940 + sin(t * 0.05) * 50.0)
				_world._companion.position = _world._player.position + Vector2(-18 + sin(t * 0.13) * 40.0, 16 + cos(t * 0.09) * 30.0)
	var at: int = { "tracks": 420, "lookback": 560, "song": 40 }.get(stage, 170)
	if t == at:
		_shot(stage)
	if t == at + 4:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _next() -> void:
	_at += 1
	_start = _frames
	_world._camera.end_hold()
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world._companion.instruct_form("fox")
	match String(_stages[_at]):
		"angels":
			var m = _own.marks()
			for k in [0, 4]:
				var at: Vector2 = PlayerView.seats.seat(_index("dh_angel_%d" % k))["at"]
				_own._press_angel(at)
				m.add(at + Vector2(22, 8), "curl", 300.0, 0.1)
			m.age_all(40.0)
			_sit_me("dh_angel_2")
			_peer_on("dh_angel_3")
		"tracks":
			_own.set_trail(0)
			var tr: Dictionary = _spec["dh_life"]["tracks"]["trails"][0]
			var s := WorldData.to_vec2(tr["start"])
			_place(s + Vector2(-10, 50), s + Vector2(30, 30))
		"find":
			_own.set_trail(2)
			var tr2: Dictionary = _spec["dh_life"]["tracks"]["trails"][2]
			var e := WorldData.to_vec2((tr2["trail"] as Array).back())
			_own._reach_end(false)
			_place(e + Vector2(-34, 26), e + Vector2(26, 20))
		"play":
			var base := Vector2(-260, 820)
			_place(base, base + Vector2(30, 10))
			var m2 = _own.marks()
			m2.add(base + Vector2(-60, -30), "dive", 90.0, 0.1)
			m2.add(base + Vector2(60, -40), "wings", 90.0, 0.1)
			m2.add(base + Vector2(-50, 40), "roll", 90.0, 0.1)
			for k in 4:
				m2.add(base + Vector2(40 + k * 16, 30 + (k % 2) * 8), "hop", 90.0, 0.1, 0.0)
			m2.age_all(5.0)
		"song":
			var s2 := DhSnow.ice_song(1_800_000_000_000, _spec["dh_life"]["ice"]["sing"])
			_song_ms = int(s2["start_ms"])
			_place(Vector2(-60, 470), Vector2(-30, 480))
		"clear":
			_own.set_clear_ice(1)
			_place(Vector2(140, 420), Vector2(110, 430))
		"lookback":
			_own.set_clear_ice(0)
			_own.reset_look()
			_place(Vector2(-700, 940), Vector2(-720, 950))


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


func _peer_on(id: String) -> void:
	var at: Vector2 = PlayerView.seats.seat(_index(id))["at"]
	var pid := "peer-1"
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.UP, "c": at + Vector2(22, 14), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": LOOK.duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.UP)
	pair["companion"].position = at + Vector2(22, 14)
	pair["companion"].set_remote_state(at + Vector2(22, 14), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/dh_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
