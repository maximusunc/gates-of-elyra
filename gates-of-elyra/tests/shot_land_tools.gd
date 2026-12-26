extends SceneTree
## Dev tool: LOOK at the net, the hammer and the spade in a real world's seed. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 --rendering-driver opengl3 \
##     --script res://tests/shot_land_tools.gd -- <world> <out_dir>
## For each tool the world allows: stands you by a winged thing, a rock and a buried spot, uses it, and saves pictures.

var _world: Node
var _net: Node
var _name := "vale"
var _out := "user://"
var _shots: Array = []          # [tool, tag, seconds after which to shoot]
var _wait := 1.5
var _step := 0
var _cfg: Dictionary
var _spec: Dictionary
var _items


func _process(delta: float) -> bool:
	if _world == null:
		var args := OS.get_cmdline_user_args()
		_name = args[0]
		_out = args[1]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(ProjectSettings.globalize_path("res://").path_join("../server/priv/world_seeds/%s.json" % _name))
		_cfg = WorldData.load_json("res://data/land.json")
		var id := "5407e5ee-0000-4000-8000-000000000002"
		_net.prime_world_spec(id, _spec)
		router.current_world = id
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", id)
		paused = false
		return false
	paused = false
	# (there's no server: keep the connection gate and its words out of the picture)
	var gate := _world.get_node_or_null("UI/Lobby") as Control
	if gate != null:
		gate.visible = false
	_wait -= minf(delta, 0.05)
	if _wait > 0.0:
		return false
	var player = _world._player
	var pal = _world._companion
	_step += 1
	_wait = 1.5
	match _step:
		1:
			pal.mark_met(1.0)
			_items = _world._fishing_dir.items
			_net._inventory = []
			for t in [["net", 2020], ["hammer", 2021], ["spade", 2022]]:
				_net._inventory.append({ "item_def_id": t[1], "key": t[0], "name": t[0].capitalize(), "category": "tool", "quantity": 1, "use": t[0], "attrs": {} })
			_net._has_inventory = true
			_net.inventory_received.emit(_net._inventory)
			_net.hotbar_received.emit([2020, 2021, 2022, null, null])
			_world._fishing_dir.select_slot(0)
		2:
			# the wings: beside the settled one nearest where you arrive
			var d = _items.of("net")
			var best := -1
			var near := INF
			var at := Vector2.ZERO
			var ms: int = _net.server_unix_ms()
			for slot in int(d._net.get("slots", 0)):
				var p := LandSpots.period_of(_cfg, d._net, slot, ms)
				var w := LandSpots.wing(_cfg, d._net, slot, p)
				if w.is_empty():
					continue
				var f := LandSpots.flight(_cfg, d._net, slot, p, w, ms + 2000)
				var dist: float = player.position.distance_to(Vector2(f["x"], f["y"]))
				if f["settled"] and dist < near:
					near = dist
					best = slot
					at = Vector2(f["x"], f["y"])
			if best < 0:
				_step = 3
				return false
			player.position = at + Vector2(-26, 12)
			pal.position = at + Vector2(-52, 26)
			d._trail.clear()
		3:
			player.look_toward(Vector2(1, -0.3))
			for slot in _items.of("net")._wings:
				var wg = _items.of("net")._wings[slot]
				if wg["view"].position.distance_to(player.position) < 60.0:
					print("wing ", slot, " ", wg["view"].kind, " visible=", wg["view"].visible, " d=", wg["view"].position - player.position, " settled=", wg["view"].settled)
			_shot("net")
			_world._fishing_dir.use_item()
			_wait = 0.16
		4:
			_shot("net_swing")
			_wait = 0.2
		5:
			_world._fishing_dir.select_slot(1)
			var h = _items.of("hammer")
			if h._rocks.is_empty():
				_step = 8
				return false
			# the nearest rock that no big tree stands in front of
			var trees: Array = _spec.get("trees", [])
			var r: Dictionary = h._rocks[0]
			var near := INF
			for k: Dictionary in h._rocks:
				var at := Vector2(k["x"], k["y"])
				var hidden := false
				for t: Array in trees:
					var kind := String(t[2]) if t.size() > 2 else ""
					if ("oak" in kind or "beech" in kind or "fir" in kind or "willow" in kind or "cedar" in kind) and absf(float(t[0]) - at.x) < 70.0 and float(t[1]) - at.y > -20.0 and float(t[1]) - at.y < 150.0:
						hidden = true
				if not hidden and at.distance_to(player.position) < near:
					near = at.distance_to(player.position)
					r = k
			var rc: Array = r["rect"]
			var stand := Vector2(float(r["x"]) - float(r["r"]) - 14.0, float(r["y"]) + 6.0) if rc.is_empty() else Vector2(r["x"], float(rc[1]) + float(rc[3]) + 14.0)
			player.position = stand
			pal.position = stand + Vector2(-30, 16)
		6:
			_world._fishing_dir.use_item()
			_wait = 0.42
		7:
			_shot("hammer")
			var h = _items.of("hammer")
			var down: Dictionary = LandSpots.rock_near(h._rocks, player.position.x, player.position.y, 40.0)
			if not down.is_empty():
				_net.harvested.emit(String(down["id"]), 60000, "")
			_wait = 1.8
		8:
			_shot("scar")
		9:
			_world._fishing_dir.select_slot(2)
			var s = _items.of("spade")
			var found := false
			var day: int = s.kit.today()
			for ring in 8:
				for cx in range(-ring, ring + 1):
					for cy in range(-ring, ring + 1):
						var spot := LandSpots.buried(_cfg, s._world, day, cx + floori(player.position.x / 240.0), cy + floori(player.position.y / 240.0))
						if not found and not spot.is_empty():
							found = true
							player.position = Vector2(spot[0] - 14.0, spot[1] + 2.0)
							pal.position = player.position + Vector2(-34, 18)
			if not found:
				_step = 14
				return false
			_wait = 3.0
		10:
			player.look_toward(Vector2(1, 0))
			_shot("sniff")
			_world._fishing_dir.use_item()
			_wait = 0.85
		11:
			_shot("dig")
			_wait = 1.8
		12:
			_shot("hole")
		_:
			if _step > 13:
				quit(0)
	return false


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s_%s.png" % [_out, _name, tag]
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)
