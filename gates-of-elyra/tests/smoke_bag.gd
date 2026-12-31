extends SceneTree
## Headless smoke test for the BAG: loads the real World scene, plays the server's side by hand through Net, and opens it from
## the menu: it lists what you carry, grouped by what it is. Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_bag.gd

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _panel: Node = null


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
	var scene: PackedScene = load("res://scenes/world.tscn")
	_world = scene.instantiate()
	root.add_child(_world)
	_net.emit_signal("world_spec_unchanged", router.BAZAAR_ID)
	paused = false


func _items(minnows: int) -> Array:
	var out: Array = [
		{ "item_def_id": 10, "name": "Fishing Rod", "category": "tool", "key": "rod", "quantity": 1 },
		{ "item_def_id": 220, "name": "Moonscale Koi", "category": "rare_fish", "key": "koi", "color": [0.96, 0.94, 0.88], "quantity": 1 },
		{ "item_def_id": 240, "name": "Old Boot", "category": "material", "key": "old_boot", "color": [0.42, 0.3, 0.22], "sell": 1, "quantity": 1 },
	]
	if minnows > 0:
		out.append({ "item_def_id": 200, "name": "Silver Minnow", "category": "fish", "key": "minnow", "color": [0.78, 0.82, 0.86], "sell": 2, "quantity": minnows })
	return out


# Every Button under `n` (the panel's Sell pills), by its text.
func _buttons(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if c is Button:
			out.append((c as Button).text)
		_buttons(c, out)
	return out


# Panels are matched by script, not class name: naming them here would compile them before the Net autoload.
func _is(n: Node, script_file: String) -> bool:
	var sc: Variant = n.get_script()
	return sc != null and String((sc as Script).resource_path).ends_with(script_file)


func _labels(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if c is Label:
			out.append((c as Label).text)
		_labels(c, out)
	return out


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		_build()
		return false
	if _frames < 6:
		return false
	if _frames > 2000:
		print("BAG SMOKE FAILED: timed out at step %d" % _step)
		quit(1)
		return true
	match _step:
		0:
			print("SmokeBag")
			_net._dispatch("inventory", { "items": _items(3) })
			_world._on_gear_item("bag")
			_step = 3
		3:
			var bag: Node = null
			for c in _world.get_node("UI").get_children():
				if _is(c, "bag_panel.gd"):
					bag = c
			var labels := _labels(bag) if bag != null else []
			_ok(bag != null and labels.has("Fishing Rod") and labels.has("Moonscale Koi") and labels.has("Old Boot"), "the bag lists what you carry")
			_ok(labels.has("TOOLS") and labels.has("RARE FISH") and labels.has("ODDS AND ENDS"), "grouped by what it is")
			# (a slot tap asks the server; here we play its part)
			_ok(bag.picked == "10" and bag.find_child("Slot_3", true, false) != null, "the rod, not on the bar yet, is picked, with the bar's slots under it")
			(bag.find_child("Slot_3", true, false) as Button).pressed.emit()
			_ok(bag._said == "There, on your bar.", "a tap on a slot says it's there")
			_net._dispatch("hotbar", { "slots": [null, null, 10, null, null] })
			_step = 4
		4:
			_step = 5
		5:
			var bag: Node = null
			for c in _world.get_node("UI").get_children():
				if _is(c, "bag_panel.gd"):
					bag = c
			_ok(_labels(bag).has("On the bar") and bag.find_child("OffBar", true, false) != null, "its tile says so, and it can be taken off again")
			bag.pick("203") if bag._tiles.has("203") else bag.pick("200")
			_ok(bag.find_child("Slot_1", true, false) == null, "a fish has no place on the bar")
			bag.fill_slot = 0
			bag._fill_all()
			_ok(bag._tiles.keys() == ["10"] and _labels(bag).has("An empty slot"), "asked to fill a slot, it shows only what would go there")
			bag._on_tile("10")
			_ok(bag.fill_slot == -1 and bag._said == "There, moved over.", "and a tap on it puts it in")
			bag.free()
			_net._dispatch("hotbar", { "slots": [null, null, 10, null, null] })
			# (with no server to talk to here the world opens nothing, so listen for the bar's own ask)
			var asked: Array = []
			_world._hotbar.fill_pressed.connect(func(i: int) -> void: asked.append(i))
			_world._hotbar._tap_slot(3)
			_ok(asked.is_empty() and _world._hotbar._selected == 3, "one tap on an empty slot only selects it")
			_world._hotbar._tap_slot(3)
			_ok(asked == [3], "a second asks for the bag, to fill that slot")
			_world._hotbar._tap_slot(2)
			_world._hotbar._tap_slot(2)
			_ok(asked == [3], "a slot with something in it never does")
			_step = 9
		9:
			print("")
			if _fails == 0:
				print("ALL BAG SMOKE CHECKS PASSED")
				quit(0)
			else:
				print("BAG SMOKE FAILED: %d" % _fails)
				quit(1)
			return true
	return false
