extends SceneTree
## Dev tool: pictures of the water tools (docs/shops-kit.md) in a world with water, to LOOK at. Needs a renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --rendering-driver opengl3 \
##     --fixed-fps 60 --script res://tests/shot_water_tools.gd -- <out_dir> [riverbank|vale] [shot ...]

const ID := "9e9e9e9e-0000-4000-8000-0000000a7e2b"
var shots: Array = ["willow", "long", "night", "pan", "pan_fast", "magnet", "pots"]   # (pots last: they stay)

var _world: Node
var _net: Node
var _frames := 0
var _out := "user://"
var _fixture := "riverbank"
var _bank := Vector2(130, 8)
var _face := Vector2.DOWN
var _at := -1
var _t := 0


func _catalog() -> Array:
	var path := ProjectSettings.globalize_path("res://").path_join("../server/priv/items/water.json")
	var out: Array = []
	for it in JSON.parse_string(FileAccess.get_file_as_string(path))["items"]:
		var d: Dictionary = it
		d["item_def_id"] = int(d["id"])
		d["quantity"] = 1
		out.append(d)
	return out


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		_out = args[0] if args.size() > 0 else _out
		_fixture = args[1] if args.size() > 1 else _fixture
		if _fixture == "vale":
			_bank = Vector2(760, 712)       # north of the lake
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/%s.json" % _fixture))
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as Control
	if gate != null:
		gate.visible = false        # (there's no server here)
	if _frames < 60:
		return false
	if _frames == 60:
		_world.get_node("DebugOverlay").visible = false
		_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_net._my_id = "me"
		_net._inventory = _catalog()
		_net._has_inventory = true
		_net.inventory_received.emit(_net._inventory)
		if OS.get_cmdline_user_args().size() > 2:
			shots = Array(OS.get_cmdline_user_args().slice(2))
		_next()
		return false
	_t += 1
	var w = _world
	var fd = w._fishing_dir
	var shot: String = shots[_at]
	match shot:
		"willow", "long", "night":
			if _t == 40:
				fd.use_item()
				_net.fish_hooked.emit(20000, 0.15, 1.0)
		"pan", "pan_fast":
			if _t == 40:
				fd.use_item()
			if _t > 40:
				var pan = fd.items.of("pan")
				var up: bool = pan._round != null and pan._round.speed < (0.62 if shot == "pan" else 2.0)
				w._use_button._down = -1 if up else -2
		"magnet":
			if _t == 40:
				fd.use_item()
			if _t > 40:
				var mag = fd.items.of("magnet")
				if mag._sense != null:
					mag._sense.time = 2.0 + mag._sense.time * 0.0
					mag._sense.time = asin(mag._sense.spot) * mag._sense.period / TAU + mag._sense.period * 2.0
		"pots":
			if _t == 20:
				var by := _bank + _face * 46.0
				_net.item_event.emit("crab_pot", "dropped", { "by": "me", "name": "Me", "at": [by.x - 20, by.y], "ripe_in_ms": 600000 })
				_net.item_event.emit("crab_pot", "dropped", { "by": "f", "name": "Mossy Wren", "at": [by.x + 30, by.y - 14], "ripe_in_ms": 600000 })
	if _t == (150 if shot.begins_with("pan") else 110):
		_shot(shot)
	if _t == (158 if shot.begins_with("pan") else 118):
		w._use_button._down = -2
		fd._reel_in_quietly(false)
		if _at + 1 >= shots.size():
			quit(0)
			return true
		_next()
	return false


func _next() -> void:
	_at += 1
	_t = 0
	var w = _world
	var slot := { "willow": 2000, "long": 2001, "night": 2002, "pan": 2005, "pan_fast": 2005, "magnet": 2007, "pots": 2006 }
	w._player.position = _bank
	w._companion.position = _bank + Vector2(-30, -8)
	w._player.look_toward(_face)
	_net.hotbar_selected = 0
	_net.hotbar_received.emit([slot[shots[_at]], 2003, null, null, null])
	w._fishing_dir.select_slot(0)
	w._camera.hold_view(_bank + Vector2(0, 4), 3.0)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _fixture, tag])
	print("SHOT ", tag)
