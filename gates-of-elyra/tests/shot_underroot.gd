extends SceneTree
## Dev tool: screenshots of living in UNDERROOT (docs/worlds/underroot.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_underroot.gd -- <out_dir> [stage ...]
## Stages: "room" (you and two friends on blankets in the Lantern Room, the glow-worms out), "room_empty" (nobody
## there), "door" (today's small folk's door, its window lit and the seed-cake on the step), "door_far" (the lit window
## seen from down the tunnel, your companion pointing), "lamplight" (a Lamplight night: windows lit, a thimble lantern
## hung out), "cairns" (Cairn Row with cairns at every stage), "marks" (a turning with way-marks), "lead" (your companion
## leading you after a way-mark).
## Saves <out_dir>/ur_<stage>.png.

const ID := "cccccccc-cccc-cccc-cccc-cccccccccccc"
const LOOKS := [
	{ "hair": "long", "top": "tee", "top_color": "#c9603d", "hair_color": "#e3cf9a", "skin": "#8a5a3c" },
	{ "hair": "mohawk", "top_color": "#6f8a4a", "hair_color": "#b5442e", "skin": "#f6d8bf", "scarf": "#d0a33a" },
]

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0
var _own = null
var _spec: Dictionary


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["room", "door", "door_far", "lamplight", "cairns", "marks", "lead"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/underroot.json")
		net.prime_world_spec(ID, _spec)
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", ID)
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
		var layer := _world.get_node_or_null("DebugOverlay") as CanvasLayer
		if layer != null:
			layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		root.get_node("/root/Net")._my_id = "me"
		for d in _world._kit_dirs:
			if d.has_method("follow_mark"):
				_own = d
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if stage == "room":
		_own._room["rise"] = 1.0
	if stage == "lead" and t == 4:
		var m := _mark("a way-mark to the Lantern Room")
		_own.on_entry(m)
	if stage == "lead" and t > 4:
		# follow along behind it
		var c: Vector2 = _world._companion.position
		var p: Vector2 = _world._player.position
		if p.distance_to(c) > 60.0:
			_world._player.position = p.move_toward(c, 1.6)
	var at := 260 if stage == "lead" else 162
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
	var net := root.get_node("/root/Net")
	if _world._player.is_sitting():
		_world._player.stand_up()
	for pid in _world._presence_dir._remote_pairs.keys():
		_world._presence_dir._on_peer_left(pid)
	var doors: Array = _spec["ur_life"]["doors"]
	var win := WorldData.to_vec2(_spec["ur_life"]["window"])
	match String(_stages[_at]):
		"room":
			_sit_me("ur_lantern_seat_2")
			_peer_on("ur_lantern_seat_0", 0)
			_peer_on("ur_lantern_seat_4", 1)
		"room_empty":
			_place(Vector2(950, -600), Vector2(980, -600))
		"door":
			_own.set_lamplight(0)
			var d: Vector2 = WorldData.to_vec2(doors[_own.today_door()]["pos"])
			_place(d + Vector2(20, 40), d + Vector2(-20, 46))
		"door_far":
			_own.set_lamplight(0)
			var d2: Vector2 = WorldData.to_vec2(doors[_own.today_door()]["pos"]) + win
			_place(d2 + Vector2(0, 240), d2 + Vector2(22, 250))
		"lamplight":
			_own.set_lamplight(1)
			var dd = _daily()
			for f in dd._finds:
				if f["key"] == "lamplight":
					f["rule"] = { "mode": "every" }
			dd._day = -2147483648
			dd._refresh_day()
			var d3: Vector2 = WorldData.to_vec2(doors[0]["pos"])
			_place(d3 + Vector2(30, 30), d3 + Vector2(-10, 40))
		"cairns":
			_own.set_lamplight(0)
			var now: int = net.server_unix_ms()
			var h := 3600000
			var kinds := ["river", "slate", "leaning", "mossy", "tall"]
			var ages := [3, 25, 45, 90, 300, 21 * 60 + 20, -1, 75, 200]
			var plots: Array = []
			for i in ages.size():
				if int(ages[i]) >= 0:
					plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - int(ages[i]) * 60000, "by": "x%d" % i, "name": "Mossy Wren" })
			net._dispatch("garden", { "full": true, "plots": plots, "grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })
			_place(Vector2(930, 730), Vector2(900, 740))
		"marks":
			var m := _mark("a way-mark to Cairn Row")
			_place(m["pos"] + Vector2(-34, 24), m["pos"] + Vector2(-60, 30))
		"lead":
			var m2 := _mark("a way-mark to the Lantern Room")
			_place(m2["pos"] + Vector2(-20, 24), m2["pos"] + Vector2(-40, 30))


func _mark(label: String) -> Dictionary:
	for e in _world._interactables:
		if String(e.get("label", "")) == label:
			return e
	return {}


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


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
	pd._apply_remote_identity(pid, { "look": (LOOKS[look] as Dictionary).duplicate(true),
		"companion_form": { "species": ["rabbit", "fox"][look % 2], "variant": 0 } })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(22, 14)
	pair["companion"].set_remote_state(at + Vector2(22, 14), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/ur_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
