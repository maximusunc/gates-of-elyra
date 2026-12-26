extends SceneTree
## Headless smoke test for the NET, the HAMMER and the SPADE (docs/shops-kit.md), in the kit's throwaway world: each tool is
## held and played through, the server's part by emitting Net's signals.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_land_tools.gd

const KIT_ID := "9e9e9e9e-0000-4000-8000-00000000c1d7"

var _world: Node
var _net: Node
var _fails := 0
var _step := 0
var _wait := 0.6           # seconds before the next step
var _items
var _d                     # the tool's director
var _cfg: Dictionary
var _spec: Dictionary
var _rock: Dictionary
var _spot: Vector2
var _slot := -1
var _ringed := false


func _ok(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1


func _process(delta: float) -> bool:
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/kit_test.json")
		_spec["trees"] = [[-200, -120, "vale_boulder"], [60, 140], [180, -90], [-140, 90], [220, 160]]
		_cfg = WorldData.load_json("res://data/land.json")
		_net.prime_world_spec(KIT_ID, _spec)
		router.current_world = KIT_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", KIT_ID)
		paused = false
		return false
	paused = false
	_wait -= minf(delta, 0.1)
	if _wait > 0.0:
		return false
	_step += 1
	_wait = 0.1
	var player = _world._player
	var pal = _world._companion
	match _step:
		1:
			if not pal.is_met():
				pal.mark_met(1.0)
			_items = _world._fishing_dir.items
			_ok(_items.of("net") != null and _items.of("hammer") != null and _items.of("spade") != null, "the three tools have their directors")
			_net._inventory = []
			for t in [["net", 2020], ["hammer", 2021], ["spade", 2022]]:
				_net._inventory.append({ "item_def_id": t[1], "key": t[0], "name": t[0], "category": "tool", "quantity": 1, "use": t[0], "attrs": {} })
			_net._has_inventory = true
			_net.inventory_received.emit(_net._inventory)
			_net.hotbar_received.emit([2020, 2021, 2022, null, null])
			_world._fishing_dir.select_slot(0)
			_d = _items.of("net")
			_wait = 0.8
		2:
			_ok(_items.held_view() != null and _items.held_view().key == "net", "the net is in your hand")
			_ok(int(_d._net["slots"]) >= 1, "there are wings about")
			# to one that's settled (or about to: try again until one is)
			for slot in _d._wings:
				var w: Dictionary = _d._wings[slot]
				if not (w["wing"] as Dictionary).is_empty():
					# (still resting there a couple of seconds on: the shared clock moves under us)
					var ms: int = _net.server_unix_ms()
					var f := LandSpots.flight(_cfg, _d._net, slot, int(w["period"]), w["wing"], ms)
					var later := LandSpots.flight(_cfg, _d._net, slot, int(w["period"]), w["wing"], ms + 2000)
					if f["settled"] and later["settled"] and LandSpots.period_of(_cfg, _d._net, slot, ms + 2000) == int(w["period"]):
						_slot = slot
						player.position = Vector2(f["x"] + 16.0, f["y"])
						_d._trail.clear()
			if _slot < 0:
				_step -= 1
				_wait = 1.0
			else:
				_wait = 0.7
		3:
			var view = _d._wings[_slot]["view"]
			_ok(view.visible and view.settled, "it's drawn, settled on its spot")
			_d.kit.player.position = view.position + Vector2(16, 0)
			_d._trail.clear()
			_ok(_d.ready_to({}) == { "ready": true, "verb": "Swing" }, "and Use says Swing")
			_world._fishing_dir.use_item()
			_ok(_items.held_view().is_moving() and _d._swings == 1, "the net sweeps")
			_net.item_event.emit("net", "caught", { "slot": _slot, "period": _d._wings[_slot]["period"], "key": "wing_blue", "name": "Meadow Blue", "n": 1, "count": 2 })
			_ok("Meadow Blue" in _world._hint.text and not view.visible, "a catch is said, and it's gone")
			_net.item_event.emit("net", "missed", { "reason": "gone" })
			_ok("Someone got there first" in _world._hint.text, "a miss is said kindly")
			# hurrying at one startles it
			_d._trail = [[0.9, view.position + Vector2(120, 0)], [0.0, view.position + Vector2(40, 0)]]
			_ok(_d.pace() > 48.0 and _d._rushing(view.position, 40.0), "rushing in is noticed")
			_d._trail = [[0.9, view.position + Vector2(52, 0)], [0.0, view.position + Vector2(40, 0)]]
			_ok(not _d._rushing(view.position, 40.0), "creeping isn't")
		4:
			var friend := PlayerViewStandIn()
			_d.on_peer("p1", friend, { "k": "net", "ph": "swing", "n": 1 })
			_ok(_items.view_of(friend) != null and _items.view_of(friend).is_moving(), "a friend's swing is seen")
			friend.queue_free()
			# ── the hammer ──
			_world._fishing_dir.select_slot(1)
			_d = _items.of("hammer")
			_ok(not _d._rocks.is_empty(), "the boulder is found in the spec")
			_rock = _d._rocks[0]
			player.position = Vector2(_rock["x"], float(_rock["y"]) + 24.0)
			_wait = 0.4
		5:
			_ok(String(_world._use_button._verb) == "Strike", "by it, Use says Strike")
			_world._fishing_dir.use_item()
			_ok(_items.held_view().is_moving() and _d.busy(), "the hammer comes down")
			_wait = 0.35
		6:
			_ok(_count(LandFx.Ring) == 1, "a ring goes out from the strike")
			_wait = 0.5
		7:
			_world._fishing_dir.use_item()
			_ok(_d._run == 1, "a tap as it fades is in time")
			_wait = 0.35
		8:
			_world._fishing_dir.use_item()
			_ok(_d._run == 0, "a hurried one still taps, out of time")
			_net.item_event.emit("hammer", "broke", { "rock": _rock["id"], "got": [{ "key": "stone", "name": "River Stone", "n": 2 }, { "key": "geode", "name": "Geode", "n": 1 }] })
			_ok("River Stone x2, Geode x1" in _world._hint.text, "what comes out is said")
			_net.harvested.emit(String(_rock["id"]), 60000, "")
			_wait = 0.8
		9:
			_ok(_d._scars.has(_rock["id"]), "the worked rock wears a scar")
			_ok(String(_d.ready_to({}).get("verb", "")) == "Resting", "and rests")
			# ── the spade ──
			_world._fishing_dir.select_slot(2)
			_d = _items.of("spade")
			var day: int = _d.kit.today()
			for cx in range(-3, 3):
				for cy in range(-3, 3):
					var at := LandSpots.buried(_cfg, _d._world, day, cx, cy)
					if not at.is_empty() and _spot == Vector2.ZERO:
						_spot = Vector2(at[0], at[1])
			_ok(_spot != Vector2.ZERO, "something is buried somewhere")
			player.position = _spot + Vector2(60, 0)
			pal.position = player.position + Vector2(-20, 0)
			_wait = 0.6
		10:
			_ok(_d._spot != null and (_d._spot as Vector2).distance_to(_spot) < 0.1, "your companion has its scent")
			_ok(pal._listen_t > 0.0, "and leans toward it")
			player.position = _spot + Vector2(10, 0)
			_wait = 2.5
		11:
			_ok(pal.position.distance_to(_spot) < 40.0, "it goes over to the spot (%.0f away)" % pal.position.distance_to(_spot))
			player.position = _spot + Vector2(10, 0)
			_world._fishing_dir.use_item()
			_ok(_d.busy(), "three strokes begin")
			_wait = 2.2
		12:
			_ok(not _d.busy() and _count(LandFx.Hole) == 1, "and leave a little hole")
			var key: String = _d._spot_key
			_net.item_event.emit("spade", "found", { "spot": key, "name": "Lost Button", "n": 1 })
			_ok("Lost Button" in _world._hint.text and _d._done.has(key), "the find is said, and that spot is done")
			_d.on_peer("p1", player, { "k": "spade", "ph": "dig", "n": 3, "at": [player.position.x + 20, player.position.y] })
			_ok(_count(LandFx.Hole) == 2, "a friend's hole shows too")
			_world._fishing_dir.select_slot(0)
			print("smoke_land_tools: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
			quit(_fails)
	return false


## A bare avatar for a friend (with a net in hand).
func PlayerViewStandIn() -> Node2D:
	var p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	p.set_remote()
	root.add_child(p)
	p.add_child((load("res://scripts/presentation/held_item_view.gd") as GDScript).make("net"))
	return p


func _count(cls) -> int:
	var n := 0
	for c in _world._scenery.get_children():
		if is_instance_of(c, cls) and not c.is_queued_for_deletion():
			n += 1
	return n
