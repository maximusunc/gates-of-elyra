extends SceneTree
## Headless smoke test for a CARRIED LANTERN (usable items; docs/usable-items-design.md): loads the real World scene and plays
## the server's side by hand through Net. Selecting the lantern puts it in your hand and tells friends; the rod puts it away; a
## friend's lantern is drawn and lights the dark round them. (Having one made is the tinker's shop: smoke_shops.) Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_lantern_held.gd

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0

func _ok(cond: bool, label: String) -> void:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	if not cond:
		_fails += 1


func _build() -> void:
	var router := root.get_node("/root/WorldRouter")
	_net = root.get_node("/root/Net")
	router.current_world = router.BAZAAR_ID
	router.arrival_portal_id = "bazaar_way_home"
	router.pending_transition = true
	_net.prime_world_spec(router.BAZAAR_ID, WorldData.load_json("res://tests/world_fixtures/bazaar.json"))
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_net.emit_signal("world_spec_unchanged", router.BAZAAR_ID)
	paused = false


func _item(id: int, name: String, cat: String, key: String, qty: int) -> Dictionary:
	return { "item_def_id": id, "name": name, "category": cat, "key": key, "quantity": qty }


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		_build()
		return false
	if _frames < 6:
		return false
	if _frames > 2000:
		print("LANTERN HELD SMOKE FAILED: timed out at step %d" % _step)
		quit(1)
		return true
	match _step:
		0:
			print("SmokeLanternHeld")
			_world._player.set_process(false)
			_net._dispatch("inventory", { "items": [_item(10, "Fishing Rod", "tool", "rod", 1), _item(4, "Lantern", "tool", "lantern", 1)] })
			_net._dispatch("hotbar", { "slots": [10, 4, null, null, null] })
			_step = 3
		3:
			var fish = _world._fishing_dir
			fish.select_slot(1)
			_ok(fish.held_key() == "lantern" and _world._player.get_node("Lantern").visible, "select it: the lantern is in your hand")
			_ok(_world._presence_dir._held == "lantern", "friends are told you carry a lantern")
			# (our own lantern's light widens our own clear circle in a dark world: smoke_lantern.gd)
			_ok(_world._mist_pockets().is_empty(), "our own lantern adds no pocket (it widens our own light)")
			fish.select_slot(0)
			_ok(fish.held_key() == "rod" and not _world._player.get_node("Lantern").visible, "the rod again: the lantern is put away")
			# A friend with a lantern.
			_net.emit_signal("peer_joined", "friend")
			# Puppets are built once a position arrives and the drawing budget has run (SC-2): settle it now.
			var fp: Vector2 = _world._player.position + Vector2(30, 0)
			_net.emit_signal("state_received", "friend", { "p": fp, "pf": Vector2.DOWN, "c": fp + Vector2(-20, 10), "cl": Vector2.DOWN })
			_world._presence_dir.flush_puppets()
			_net.emit_signal("identity_received", "friend", { "held": "lantern" })
			_step = 4
		4:
			var pair: Dictionary = _world._presence_dir._remote_pairs.get("friend", {})
			var lantern = pair.get("lantern")
			_ok(lantern != null and lantern.visible, "a friend's lantern is drawn")
			var pockets: Array = _world._mist_pockets()
			_ok(pockets.size() == 1 and float(pockets[0]["radius"]) >= 200.0, "and it lights a big pocket of the dark round them")
			_step = 9
		9:
			print("")
			if _fails == 0:
				print("ALL LANTERN HELD SMOKE CHECKS PASSED")
				quit(0)
			else:
				print("LANTERN HELD SMOKE FAILED: %d" % _fails)
				quit(1)
			return true
	return false
