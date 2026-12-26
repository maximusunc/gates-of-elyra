extends SceneTree
## Headless smoke test for THE PLANT TOOLS (shears, picking pole, tap and pail, watering can), in the kit's throwaway world:
## each gets the button, does its thing, asks the server, and shows what the server says.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_plant_tools.gd

const KIT_ID := "9e9e9e9e-0000-4000-8000-00000000c1d7"
const BAG := [
	{ "item_def_id": 2060, "key": "shears", "name": "Shears", "category": "tool", "quantity": 1, "use": "shears", "attrs": {} },
	{ "item_def_id": 2061, "key": "picking_pole", "name": "Picking pole", "category": "tool", "quantity": 1, "use": "picking_pole", "attrs": { "fall_s": 1.0 } },
	{ "item_def_id": 2062, "key": "tap_pail", "name": "Tap and pail", "category": "tool", "quantity": 1, "use": "tap_pail", "attrs": {} },
	{ "item_def_id": 2063, "key": "watering_can", "name": "Watering can", "category": "tool", "quantity": 1, "use": "watering_can", "attrs": {} }]
const FLOWERS := Vector2(100, 80)

var _world: Node
var _net: Node
var _items: Node
var _frames := 0
var _step := 0
var _at := 0
var _fails := 0
var _drops: Array = []


func _ok(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1


func _verb() -> String:
	_items.set("_ready_age", INF)
	_world._fishing_dir.update(0.3)
	return _world._use_button._verb


func _hold(on: bool) -> void:
	_world._use_button._down = -1 if on else -2


func _dir(use_name: String):
	return _items.of(use_name)


func _stand(at: Vector2) -> void:
	_world._player.position = at
	_world._companion.position = at + Vector2(30, 0)


func _next(after: int) -> void:
	_step += 1
	_at = _frames + after


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/kit_test.json")
		spec["props"].append({ "id": "kt_flowers", "type": "wildflowers", "position": [FLOWERS.x, FLOWERS.y], "color": [0.9, 0.5, 0.7] })
		spec["landmarks"] = [{ "type": "great_tree", "position": [-200, -100] }]
		_net.prime_world_spec(KIT_ID, spec)
		router.current_world = KIT_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", KIT_ID)
		paused = false
		return false
	paused = false
	if _frames < 8 or _frames < _at:
		return false
	match _step:
		0:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_items = _world._fishing_dir.items
			_net._inventory = BAG.duplicate(true)
			_net._has_inventory = true
			_net.inventory_received.emit(_net._inventory)
			_net.hotbar_received.emit([10, 2060, 2061, 2062, 2063])
			_stand(FLOWERS + Vector2(0, 16))
			_world._fishing_dir.select_slot(1)
			_next(4)
		1:
			_ok(_verb() == "Hold to snip", "beside flowers, shears say Hold to snip (%s)" % _verb())
			_hold(true)
			_world._fishing_dir.use_item()
			_ok(_dir("shears").busy() and _items.held_view().snipping, "the blades start down the stem")
			_next(20)
		2:
			var d = _dir("shears")
			d.update(0.5)
			var far: float = d._done.get("kt_flowers", 0.0)
			_hold(false)
			d.update(0.05)
			_ok(not d.busy() and far > 0.2 and far < 1.0, "letting go early leaves it part way (%.2f)" % far)
			_hold(true)
			_world._fishing_dir.use_item()
			_ok(d._mark.at >= far - 0.01, "and it carries on where it was")
			d.update(1.3)
			_ok(not d.busy() and not d._done.has("kt_flowers"), "one long snip finishes it")
			_hold(false)
			_net.harvested.emit("cut:kt_flowers", 240000, "me")
			_net.item_event.emit("shears", "cut", { "node": "kt_flowers", "name": "Dye flower", "n": 1, "total": 1 })
			_ok(d._cut.has("kt_flowers") and "dye flower" in _world._hint.text, "cut, and said")
			_items.set("_down", {})
			d.update(1.0)
			_ok(not d._cut.has("kt_flowers"), "it grows back")
			_ok(not d._tufts.is_empty(), "this green world has tufts today (%d)" % d._tufts.size())
			# the picking pole, under a tree
			_world._fishing_dir.select_slot(2)
			_stand(Vector2(-300, -176))
			_next(4)
		3:
			_ok(_verb() == "Shake", "under a tree the pole says Shake (%s)" % _verb())
			_world._fishing_dir.use_item()
			_net.harvested.emit("p0", 240000, "me")
			_net.item_event.emit("picking_pole", "shaken", { "tree": 0, "drops": ["apple", "apple", "hazelnut"] })
			var d = _dir("picking_pole")
			_ok(d._falls.size() == 3 and d.busy(), "three things fall")
			_drops = d._falls.duplicate()
			# walk under the first, then stay away from the rest
			d.update(0.5)
			_stand(_drops[0].position)
			d.update(0.75)
			_stand(Vector2(-300, -100))
			d.update(3.0)
			_ok(d._caught == [0] and d._falls.is_empty(), "walk under one and it's caught; the rest roll away (%s)" % str(d._caught))
			_net.item_event.emit("picking_pole", "got", { "items": [{ "name": "Apple", "n": 1 }] })
			_ok("1 apple" in _world._hint.text, "what was caught is said")
			_stand(Vector2(-300, -176))
			_ok(_verb() == "Resting", "the tree rests (%s)" % _verb())
			# tap and pail, on the great tree
			_world._fishing_dir.select_slot(3)
			_stand(Vector2(-200, -70))
			_next(4)
		4:
			var d = _dir("tap_pail")
			_net.item_event.emit("tap_pail", "pails", { "pails": [], "mine": 0, "most": 3 })
			_ok(_verb() == "Hang it", "by a great tree, Hang it (%s)" % _verb())
			_world._fishing_dir.use_item()
			_net.item_event.emit("tap_pail", "hung", { "pail": { "node": "l0", "x": -200, "y": -100, "owner": _net.local_id(), "name": "Me", "gives": "syrup", "left_ms": 3600000 } })
			_ok(d._pails.has("l0") and _verb() == "Peek in", "a pail hangs there, and can be peeked in (%s)" % _verb())
			_world._fishing_dir.use_item()
			_ok("about 60 min" in _world._hint.text, "it says how long (%s)" % _world._hint.text)
			d._pails["l0"]["full_at"] = 0
			d.update(1.1)
			_ok(_verb() == "Empty it" and d._pails["l0"]["view"].texture.resource_path.ends_with("pail_syrup.png"), "full, it shows it and says Empty it")
			d._pails["l0"]["owner"] = "somebody"
			_ok(_verb() == "Empty it for them", "a friend's full pail can be emptied for them")
			_world._fishing_dir.select_slot(0)
			_ok(_verb() == "Empty it for them", "with empty hands too")
			_net.item_event.emit("tap_pail", "got", { "name": "Syrup", "n": 1, "for": "Moss Wren" })
			_ok("Moss Wren" in _world._hint.text, "and you keep a taste")
			_net.item_event.emit("tap_pail", "emptied", { "node": "l0" })
			_ok(not d._pails.has("l0"), "the pail comes down")
			_net.item_event.emit("tap_pail", "for_you", { "name": "Moss Wren", "item": "Syrup", "n": 2, "mine": 0 })
			_ok("for you" in _world._hint.text, "the owner hears of it")
			# the watering can
			_world._fishing_dir.select_slot(4)
			_stand(Vector2(0, 0))
			_next(4)
		5:
			_ok(_verb() == "Hold to pour", "the can says Hold to pour (%s)" % _verb())
			_hold(true)
			_world._fishing_dir.use_item()
			var d = _dir("watering_can")
			d.update(0.2)
			_ok(d.busy() and _items.held_view().pouring, "water pours while held")
			_net.item_event.emit("watering_can", "bloom", { "add": [[1, 10, 0, 3], [2, 20, 0, 4]], "drop": [], "ttl_ms": 300000 })
			_ok(d._layer.flowers.size() == 2, "flowers come up where it lands")
			_net.item_event.emit("watering_can", "bloom", { "add": [[3, 30, 0, 5]], "drop": [1], "ttl_ms": 300000 })
			_ok(d._layer.flowers.size() == 2 and not d._layer.flowers.has(1), "the oldest give way")
			_hold(false)
			d.update(0.1)
			_ok(not d.busy() and not _items.held_view().pouring, "let go and it stops")
			_net.item_event.emit("watering_can", "blooms", { "list": [[9, 0, 10, 1, 299990]], "ttl_ms": 300000 })
			_ok(d._layer.flowers.keys() == [9], "a newcomer is told what's up")
			_next(6)
		6:
			var d = _dir("watering_can")
			d.update(0.5)
			_ok(d._layer.flowers.is_empty(), "and they fade")
			print("smoke_plant_tools: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
			quit(_fails)
	return false
