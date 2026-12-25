extends SceneTree
## Dev tool: LOOK at food and treats in a world (the server's part played here). Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://tests/shot_food.gd -- <fixture> <out_dir> <x> <y> [short]
## Saves: eat (a brew at your lips, the chip), share (held out, a friend beside you), spring (walking), glow, keen, treat.

var _world: Node
var _net: Node
var _frames := 0
var _fixture := "vale"
var _out := "user://"
var _at := Vector2.ZERO
var _fd
var _plan: Array = []      # [frame, Callable]


func _fed(key: String, effect: String, verb := "Drink", to: Array = [], by := "me") -> void:
	_net.item_event.emit("eat", "fed", { "by": by, "key": key, "effect": effect, "left_ms": 480000, "to": to, "verb": verb,
		"item": "Honey Buns" if verb == "Share" else "tea", "name": "" })


func _process(_delta: float) -> bool:
	_frames += 1
	paused = false
	if _net != null:
		_net._my_id = "me"            # (the gate, trying for a server, forgets who we are)
	if _world != null:
		var gate := _world.get_node_or_null("UI/Lobby") as Control
		if gate != null:
			gate.visible = false        # (there's no server here)
		var dbg := _world.get_node_or_null("DebugOverlay") as CanvasLayer
		if dbg != null:
			dbg.visible = false
	if _world == null:
		var args := OS.get_cmdline_user_args()
		_fixture = args[0]
		_out = args[1]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		var id := "5407e5ee-0000-4000-8000-000000000001"
		var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/%s.json" % _fixture)
		_at = Vector2(float(args[2]), float(args[3])) if args.size() > 3 else WorldData.to_vec2(spec["player_spawn"])
		_net.prime_world_spec(id, spec)
		router.current_world = id
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", id)
		return false
	if _frames == 100:
		_setup()
	if _frames > 1515:
		quit(0)
	for step in _plan:
		if _frames == int(step[0]):
			(step[1] as Callable).call()
	return false


func _setup() -> void:
	var w = _world
	w._companion.mark_met(1.0)
	w._companion._brain.get_self().bond = 1.0
	_fd = w._fishing_dir
	_net._my_id = "me"
	var bag: Array = []
	var path := ProjectSettings.globalize_path("res://").path_join("../server/priv/items/table.json")
	for it in JSON.parse_string(FileAccess.get_file_as_string(path))["items"]:
		var d: Dictionary = (it as Dictionary).duplicate(true)
		d["item_def_id"] = int(d["id"])
		d["quantity"] = 2
		bag.append(d)
	_net._inventory = bag
	_net._has_inventory = true
	_net.inventory_received.emit(bag)
	_net.hotbar_received.emit([2100, 2106, 2103, 2104, 2109])
	_fd.items.of("treat").settings_path = "user://shot_food_settings.json"
	w._player.position = _at
	w._companion.position = _at + Vector2(-28, 10)
	var join := func() -> void:
		_net.emit_signal("peer_joined", "friend")
		_net.emit_signal("state_received", "friend", { "p": _at + Vector2(-20, 14), "pf": Vector2.LEFT, "c": _at + Vector2(-2, 26), "cl": Vector2.LEFT })
	var walk := func() -> void: Input.action_press("ui_left")
	var halt := func() -> void: Input.action_release("ui_left")
	_plan = [
		[110, func() -> void: _fd.select_slot(0)],
		[150, func() -> void: _shot("held")],
		[152, func() -> void: _fed("spring_tea", "spring")],
		[182, func() -> void: _shot("eat")],
		[330, walk], [352, func() -> void: _shot("spring")], [354, halt],
		[380, join],
		[420, func() -> void:
			_fd.select_slot(1)
			_fed("honey_buns", "company", "Share", ["friend"])],
		[445, func() -> void: _shot("share")],
		[500, func() -> void: _shot("share_bite")],
		[640, func() -> void: _shot("company")],
		[660, func() -> void:
			_fd.select_slot(2)
			_fed("ember_cup", "glow")
			_fed("ember_cup", "glow", "Drink", [], "friend")],
		[900, func() -> void: _shot("glow")],
		[910, func() -> void:
			_fd.select_slot(3)
			_fed("keen_tart", "keen", "Eat")],
		[1080, func() -> void: _shot("keen")],
		[1090, func() -> void:
			_fd.select_slot(4)
			w._player.position = _at
			w._companion.position = _at + Vector2(-60, 6)
			_net.item_event.emit("treat", "treated", { "by": "me", "to": "me", "key": "pet_cream", "name": "" })],
		[1180, func() -> void: _shot("treat")],
		[1500, func() -> void: _shot("treat_done")],
		[1510, func() -> void: quit(0)],
	]
	if "short" in OS.get_cmdline_user_args():       # just the glow and the glints (a dark world, one with pickups)
		_plan = [
			[104, func() -> void:
				_fd.select_slot(2)
				_fed("ember_cup", "glow")],
			[220, func() -> void: _shot("glow")],
			[222, func() -> void:
				_fd.select_slot(3)
				_fed("keen_tart", "keen", "Eat")],
			[320, func() -> void: _shot("keen")],
			[326, func() -> void: quit(0)],
		]


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _fixture, tag])
	print("SHOT ", tag)
