extends SceneTree
## Dev tool: LOOK at the plant tools in any world fixture, playing the server. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://tests/shot_plant_tools.gd -- <fixture> <out_dir> <shears|pole|pail|can> [x,y]
## It goes to the nearest thing that tool works on (from x,y, else where you arrive) and saves <fixture>_<tool>_<n>.png.

var _world: Node
var _net: Node
var _frames := 0
var _fixture := "vale"
var _out := "user://"
var _tool := "shears"
var _from := Vector2.INF
var _spec: Dictionary
var _at := Vector2.ZERO
var _n := 0
var _quick := false      # "quick" (a slow world, Thimblewick in 3D): fewer frames, one picture


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		_fixture = args[0]
		_out = args[1]
		_tool = args[2]
		_quick = "quick" in args
		if args.size() > 3 and "," in args[3]:
			var xy := String(args[3]).split(",")
			_from = Vector2(float(xy[0]), float(xy[1]))
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		var id := "5407e5ee-0000-4000-8000-000000000001"
		_spec = WorldData.load_json("res://tests/world_fixtures/%s.json" % _fixture)
		_net.prime_world_spec(id, _spec)
		router.current_world = id
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", id)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null:
		gate.visible = false
	var start := 24 if _quick else 100
	if _frames == start:
		_setup()
	if _frames > start:
		_play((_frames - start) * (3 if _quick else 1))
	return false


func _nearest(list: Array, want: Callable = Callable()) -> Dictionary:
	var from := _from if _from != Vector2.INF else _world._player.position as Vector2
	var best: Dictionary = {}
	for e: Dictionary in list:
		if want.is_valid() and not want.call(e):
			continue
		if best.is_empty() or from.distance_squared_to(e["pos"]) < from.distance_squared_to(best["pos"]):
			best = e
	return best


func _setup() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_world._companion._brain.get_self().bond = 1.0
	var bag := []
	var ids := { "shears": 2060, "picking_pole": 2061, "tap_pail": 2062, "watering_can": 2063 }
	for k: String in ids:
		bag.append({ "item_def_id": ids[k], "key": k, "name": k.capitalize(), "category": "tool", "quantity": 1, "use": k, "attrs": {} })
	_net._inventory = bag
	_net._has_inventory = true
	_net.inventory_received.emit(bag)
	_net.hotbar_received.emit([10, 2060, 2061, 2062, 2063])
	_world._hint.visible = true
	var day := DayClock.day_of(_net.server_unix_ms())
	match _tool:
		"shears":
			var all := PlantRules.cuttable(_spec, day)
			var t := _nearest(all)
			_at = (t["pos"] as Vector2) if not t.is_empty() else _from
			_stand(_at + Vector2(-14, 8))
			_world._fishing_dir.select_slot(1)
			var near := all.filter(func(e: Dictionary) -> bool: return e["node"] != t.get("node") and _at.distance_to(e["pos"]) < 200.0)
			for i in near.size():
				if i % 2 == 0:
					_net.harvested.emit("cut:" + String(near[i]["node"]), 240000, "other")
			print("cuttable within 200: ", near.size(), " nearest ", t.get("kind"))
		"pole":
			var t := _nearest(PlantRules.shakeable(_spec))
			_at = t["pos"]
			_stand(_at + Vector2(-20, 22))
			_world._fishing_dir.select_slot(2)
		"pail":
			var t := _nearest(PlantRules.tappable(_spec))
			_at = t["pos"]
			var great: bool = t["great"]
			_stand(_at + Vector2(34 if great else 28, 20))
			_world._fishing_dir.select_slot(3)
		"can":
			_at = _from if _from != Vector2.INF else _world._player.position
			_stand(_at + Vector2(-50, 0))
			_world._fishing_dir.select_slot(4)
	_world._use_button._down = false


func _stand(at: Vector2) -> void:
	_world._player.position = at
	_world._companion.position = at + Vector2(-30, 14)


func _play(t: int) -> void:
	var items = _world._fishing_dir.items
	match _tool:
		"shears":
			if t == 60:
				_world._use_button._down = true
				_world._fishing_dir.use_item()
			if t == 84 or t == 81:
				_shot()
				if _quick:
					_leaving = true
			if t == 200:
				_shot()
				var d = items.of("shears")
				_world._use_button._down = false
				_leaving = true
			if t == 160:
				var p := _nearest(PlantRules.cuttable(_spec, DayClock.day_of(_net.server_unix_ms())))
				_net.harvested.emit("cut:" + String(p["node"]), 240000, "me")
		"pole":
			if t == 60:
				_world._fishing_dir.use_item()
				var node := int(_nearest(PlantRules.shakeable(_spec))["tree"])
				_net.harvested.emit("p%d" % node, 240000, "me")
				_net.item_event.emit("picking_pole", "shaken", { "tree": node, "drops": ["apple", "hazelnut", "big_cone"] })
			if t == 112:
				_shot()
			if t == 135:
				_shot()
				_leaving = true
		"pail":
			if t == 30:
				var node := String(_nearest(PlantRules.tappable(_spec))["node"])
				_net.item_event.emit("tap_pail", "pails", { "pails": [], "mine": 0, "most": 3 })
				_net.item_event.emit("tap_pail", "hung", { "pail": { "node": node, "x": _at.x, "y": _at.y, "owner": "me", "name": "Moss Wren",
					"gives": "resin" if _fixture == "drifthallow" else "syrup", "left_ms": 3600000 } })
			if t == 100:
				_shot()
				items.of("tap_pail")._pails.values()[0]["full_at"] = 0
			if t == 200:
				_shot()
				_leaving = true
		"can":
			if t == 30:
				_world._use_button._down = true
				_world._fishing_dir.use_item()
			if _quick and t > 30 and t <= 60:
				_world._player.position.x += 3.0
				var q: Vector2 = _world._player.position + Vector2(16, randf_range(-6, 8))
				_n += 1
				_net.item_event.emit("watering_can", "bloom", { "add": [[_n * 10, q.x, q.y, _n], [_n * 10 + 1, q.x - 8, q.y + 11, _n + 2]], "drop": [], "ttl_ms": 300000 })
			if _quick and t == 99:
				_shot()
				_leaving = true
			if not _quick and t > 30 and t <= 150:
				_world._player.position.x += 0.9
				if t % 8 == 0:
					var p: Vector2 = _world._player.position + Vector2(16, randf_range(-6, 8))
					_n += 1
					_net.item_event.emit("watering_can", "bloom", { "add": [[_n * 10, p.x, p.y, _n], [_n * 10 + 1, p.x - 6, p.y + 9, _n + 2]], "drop": [], "ttl_ms": 300000 })
			if not _quick and t == 150:
				_shot()
				_world._use_button._down = false
			if t == 340:
				_shot()
				_leaving = true


func _shot() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path := "%s/%s_%s_%d.png" % [_out, _fixture, _tool, _n_shot()]
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)
	if _leaving:
		quit()


var _shots := 0
var _leaving := false


func _n_shot() -> int:
	_shots += 1
	return _shots
