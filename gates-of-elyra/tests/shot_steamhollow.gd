extends SceneTree
## Dev tool: screenshots of living in STEAMHOLLOW (docs/worlds/steamhollow.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_steamhollow.gd -- <out_dir> [stage ...]
## Stages: "soak" (you and two friends in the Grand Soak: sandals on the edge, the mist lifted over the water, a shape in
## the steam), "soak_alone" (just you in the water: a smaller clearing), "steaming" (just out of a long soak, walking
## off steaming), "bell" (the fog bell rung: it swings, the mist shivers back, your companion turns toward it),
## "hearing" (a friend out of sight in the mist; settled beside you, your companion listens toward them), "lanterns" (by
## the Grand Soak, two way-lights lit and their rooms in the mist), "lost_bell" (the bronze bell found, near today's
## lost glass bell, your companion listening, the bell showing), "floats" (a FLOAT day: lanterns drifting on the Soak),
## "thin" (a THIN day at the landing).
## "arrive", "secret", "great" and "maple" (the great trees, and a stump), "green", "vent", "lantern" (carried), "inside" (the perspective view), "village" (the boardwalk by the Pine Bath, a friend there).
## Saves <out_dir>/steam_<stage>.png.

const ID := "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
const LOOKS := [
	{ "hair": "long", "top": "tee", "top_color": "#c9603d", "hair_color": "#e3cf9a", "skin": "#8a5a3c" },
	{ "hair": "mohawk", "top_color": "#6f8a4a", "hair_color": "#b5442e", "skin": "#f6d8bf", "scarf": "#d0a33a" },
	{ "hair": "short", "top": "tee", "top_color": "#7a5a96", "hair_color": "#5a5470", "skin": "#f0bfa4" },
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
			_stages = ["soak", "soak_alone", "steaming", "bell", "hearing", "lanterns", "lost_bell", "floats", "thin"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/steamhollow.json")
		net.prime_world_spec(ID, spec)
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
		for d in _world._kit_dirs:
			if d.has_method("set_odd"):
				_own = d
		_own.send_ring = func() -> void: pass
		_next()
		return false
	var t := _frames - _start
	RenderingServer.render_loop_enabled = t < 40 or t >= 118   # (the frames nobody sees needn't be drawn)
	var stage := String(_stages[_at])
	if stage == "soak" or stage == "soak_alone":
		if t == 60:
			_own._shapes._next = 0.0
	if stage == "steaming" and t == 10:
		_own._soaked = 60.0
	if stage == "steaming" and t == 20:
		_world._player.stand_up()
		_place(_world._player.position + Vector2(0, 30), _world._companion.position)
	if stage == "bell" and t == 110:
		_own.ring(false)
	if (stage == "lost_bell" or stage == "hearing") and t > 2 and t < 150:
		# stand still with your companion beside you (it listens)
		_world._player.velocity = Vector2.ZERO
	if stage == "village":
		if t == 4:
			_world._companion.apply_remote_form("fox", 0)
		if t > 4:
			_world._companion.position = Vector2(-404, 340)
			_world._player.velocity = Vector2.ZERO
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
	if _at > 0 and String(_stages[_at - 1]) == "steaming":
		var st: Node = _world._player.get_node_or_null("BatherSteam")
		if st != null:
			st.queue_free()
	for pid in _world._presence_dir._remote_pairs.keys():
		_world._presence_dir._on_peer_left(pid)
	match String(_stages[_at]):
		"soak":
			_sit_me("sh_soak_7")
			_peer_on("sh_soak_5", 0)
			_peer_on("sh_soak_9", 1)
		"soak_alone":
			_sit_me("sh_soak_6")
		"steaming":
			_sit_me("sh_soak_2")
		"bell":
			var b: Vector2 = _own._bell_at
			_place(b + Vector2(-70, 60), b + Vector2(-96, 66))
		"hearing":
			_place(Vector2(-262, -380), Vector2(-246, -370))
			_peer_at(Vector2(-262, -40) + Vector2(260, 40), 2)
		"lanterns":
			_place(Vector2(-262, -230), Vector2(-240, -220))
			net._dispatch("lamp_lit", { "id": "sh_toro_0", "left_ms": 600000, "by": "x" })
			net._dispatch("lamp_lit", { "id": "sh_toro_2", "left_ms": 600000, "by": "x" })
		"lost_bell":
			net._discoveries = ["faint_bell"]
			var at2 := _live("lost_bell")
			_place(at2 + Vector2(-50, 10), at2 + Vector2(-80, 16))
			_own.look_round()
		"floats":
			_own.set_odd(SteamAlmanac.FLOAT)
			_place(Vector2(-60, -40), Vector2(-30, -30))
		"village":
			_place(Vector2(-428, 322), Vector2(-404, 332))
			_peer_at(Vector2(-340, 338), 2, Vector2(-318, 350))
		"arrive":
			_place(Vector2(-60, 905), Vector2(-86, 915))
		"secret":
			_world._examine_prompt.modulate.a = 0.0
			_place(Vector2(-1186, -758), Vector2(-1150, -748))
		"great":
			_place(Vector2(30, -1010), Vector2(60, -1000))
			for tv in _world._scenery.find_children("*", "Node2D", true, false):
				if tv is TreeView and tv.position.distance_to(Vector2(30, -1010)) < 120.0 and not tv.is_great:
					tv.set_felled_now()
					break
		"inside":   # the same street in the perspective view (Developer mode, P)
			_place(Vector2(-300, 340), Vector2(-270, 330))
			_world._perspective.set_on(true)
		"maple":
			_place(Vector2(-1310, 700), Vector2(-1280, 706))
		"green":
			_place(Vector2(-760, 740), Vector2(-790, 736))
		"vent":
			_place(Vector2(300, -530), Vector2(330, -524))
		"lantern":
			root.get_node("/root/Net")._dispatch("hotbar", { "slots": [null, 4, null, null, null] })
			root.get_node("/root/Net")._dispatch("inventory", { "items": [{ "item_def_id": 4, "name": "Lantern", "category": "tool", "key": "lantern", "quantity": 1 }] })
			_world._fishing_dir.select_slot(1)
			_place(Vector2(-300, 322), Vector2(-270, 330))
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
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-14, 4)
	_world._seat_dir.sit_on(i)


func _peer_on(id: String, look: int) -> void:
	var s: Dictionary = PlayerView.seats.seat(_index(id))
	_peer_at(s["at"], look, s["off"])


func _peer_at(at: Vector2, look: int, comp: Variant = null) -> void:
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var c: Vector2 = comp if comp != null else at + Vector2(22, 14)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": c, "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "look": (LOOKS[look] as Dictionary).duplicate(true),
		"companion_form": { "species": ["rabbit", "fox", "cat"][look % 3], "variant": 0 } })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = c
	pair["companion"].set_remote_state(c, Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/steam_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
