extends SceneTree
## Headless smoke test for THE SHOPS (docs/shops-kit.md), in the kit's throwaway world with a shop put in it: walking up offers
## "Shop", its window shows what the server says, buying and selling ask the server, a keeper who's out leaves only a sign (and an
## open window closes as they go), the bag puts a tool on the bar, and an item that does something gets the button.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_shops.gd

const KIT_ID := "9e9e9e9e-0000-4000-8000-00000000c1d7"
const ROUNDS := { "slot_s": 270, "min_slots": 6, "speed": 46, "sign_s": 3.6, "unsign_s": 2.4,
	"terraces": [{ "salt": 11, "keepers": [{ "shop": "tea", "trips": [{ "path": [[0, 0], [30, 40]], "stay": [60, 60] }] }] }] }
const SHOP := { "id": "tea", "name": "The Kettle", "keeper": "Sefa", "greeting": "Sit, sit.", "balance": 50,
	"entries": [
		{ "id": "hammer", "key": "hammer", "name": "Hammer", "category": "tool", "desc": "For rock.", "coins": 35, "count": 1, "owned": false,
			"needs": [{ "item_def_id": 243, "key": "stone", "name": "River stone", "category": "material", "quantity": 3, "color": [0.5, 0.5, 0.5] }] },
		{ "id": "house", "special": "house", "name": "A house", "key": "", "category": "", "desc": "", "line": "Four walls.", "coins": 0, "count": 1, "needs": [], "owned": false }],
	"buys": { "categories": ["fish"], "prices": [{ "key": "clay", "item_def_id": 2030, "coins": 3 }] } }
const BAG := [
	{ "item_def_id": 243, "key": "stone", "name": "River stone", "category": "material", "quantity": 3, "sell": 1 },
	{ "item_def_id": 2030, "key": "clay", "name": "Clay", "category": "material", "quantity": 4, "sell": 1 },
	{ "item_def_id": 200, "key": "minnow", "name": "Minnow", "category": "fish", "quantity": 1, "sell": 2 },
	{ "item_def_id": 2021, "key": "hammer", "name": "Hammer", "category": "tool", "quantity": 1, "use": "smoke_tool", "desc": "For rock.", "attrs": {} }]

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
# (untyped, and loaded as they're needed: this script is compiled before the autoloads they name exist)
var _dir
var _tool
var _bag


func _ok(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/kit_test.json")
		spec["shops"] = [{ "id": "tea", "at": [0, 40], "name": "The Kettle", "keeper": "Sefa", "gone": "Back when it boils." }]
		spec["rounds"] = ROUNDS
		_net.prime_world_spec(KIT_ID, spec)
		router.current_world = KIT_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", KIT_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			for d in _world._kit_dirs:
				if String((d.get_script() as Script).resource_path).ends_with("shop_director.gd"):
					_dir = d
			_ok(_dir != null, "a world with shops has their director")
			# (every keeper in, whatever the hour)
			_dir.rounds = {}
			_dir.update(1.0)
			_ok(String(_dir.place_action().get("verb", "")) == "Shop", "at the counter, Use says Shop")
			_dir.place_use()
		2:
			_net.shop_received.emit(SHOP.duplicate(true))
			_net._inventory = BAG.duplicate(true)
			_net._has_inventory = true
			_net.inventory_received.emit(_net._inventory)
		4:
			var p = _dir._panel
			_ok(is_instance_valid(p) and "Sit, sit." in p._says.text, "the window opens with the keeper's greeting")
			_ok(_texts(p).has("Hammer") and _texts(p).has("River stone") and _texts(p).has("3 of 3"), "it shows what's made, and what to bring")
			p._tab(true)
		5:
			# A tool bought while the bar is full: its slots show, and a tap puts it in one.
			var p = _dir._panel
			p._tab(false)
			_net._dispatch("shop_done", { "shop": "tea", "entry": "hammer", "key": "hammer", "name": "Hammer", "count": 1, "balance": 15 })
			_net._dispatch("hotbar", { "slots": [10, 2021, 2030, 200, null] })
			_ok(p._placing.is_empty(), "a tool that found a place on the bar needs nothing more")
			_net._dispatch("shop_done", { "shop": "tea", "entry": "hammer", "key": "hammer", "name": "Hammer", "count": 1, "balance": 15 })
			_net._dispatch("hotbar", { "slots": [10, 2030, 200, 243, 11] })
			_ok(String(p._placing.get("key", "")) == "hammer", "with a full bar, the shop asks where it goes")
			p.refresh_detail()
			_ok(p.find_child("Slot_5", true, false) != null, "and shows the five slots")
			(p.find_child("Slot_2", true, false) as Button).pressed.emit()
			_ok("clay is back in your bag" in p._placed, "a tap puts it there and says what came off")
			(p.find_child("PlacingDone", true, false) as Button).pressed.emit()
			p._shop["balance"] = 50
			p._tab(true)
		6:
			var t := _texts(_dir._panel)
			_ok(_dir._panel._tiles.keys() == ["2030", "200"] and t.has("Clay") and t.has("x4"), "it buys what this trade wants, and only that")
			_net.sold.emit(2030, 4, 12, 62)
			_ok("12 coins" in _dir._panel._says.text and int(_dir._panel._shop["balance"]) == 62, "a sale is said, and the coins counted")
			_net.shop_refused.emit("tea", "hammer", "have")
			_ok("one of those" in _dir._panel._says.text, "a refusal is said kindly")
			# The keeper steps out while the window is open.
			_dir.rounds = _out_now()
			_dir.update(1.0)
			_ok(_dir._panel._closed, "as the keeper goes, the window closes")
			_ok(String(_dir.place_action().get("verb", "")) == "Read", "and Use offers their sign to read")
			_dir.place_use()
			_ok("Back when it boils." in _world._hint.text, "which says they'll be back")
		8:
			# An item that does something.
			var items = _world._fishing_dir.items
			_tool = (load("res://tests/world_fixtures/item_probe.gd") as GDScript).new()
			items.add_child(_tool)
			_tool.item_setup(items.kit, items)
			items._by_use["smoke_tool"] = _tool
			items._all.append(_tool)
			_world._player.position = Vector2(-120, -120)
			_dir.place_look()
			_ok(_dir.place_action().is_empty(), "walking off lets go of the counter at once")
			_dir.update(1.0)
			_net.hotbar_received.emit([10, 2021, null, null, null])
			_world._fishing_dir.select_slot(1)
			_ok(String(_tool.held.get("key", "")) == "hammer", "a selected item goes to its own director")
			_world._fishing_dir.update(0.3)
			_ok(_world._use_button._verb == "Strike", "which names what Use does")
			_world._fishing_dir.use_item()
			_ok(_tool.used == 1, "and is told when it's used")
			_net.item_event.emit("dev", "stocked", { "balance": 500 })
			_ok("500 more coins" in _world._hint.text, "the developer's full bag is said")
			_world._fishing_dir.select_slot(0)
			_ok(_tool.held.is_empty(), "put away, it hears so")
			_bag = load("res://scripts/presentation/bag_panel.gd")
			_net._hotbar = [10, null, null, null, null]
			_ok(_bag.slot_of(10) == 0 and _bag.slot_of(2021) == -1 and _bag.usable(BAG[3]) and not _bag.usable(BAG[1]), "the bag knows what goes on the bar, and what is")
			print("smoke_shops: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
			quit(_fails)
	return false


## Rounds shifted so that Sefa is out right now.
func _out_now() -> Dictionary:
	var ms: int = _net.server_unix_ms()
	for salt in 4000:
		var r: Dictionary = ROUNDS.duplicate(true)
		r["min_slots"] = 1
		r["terraces"][0]["salt"] = salt
		var t := KeeperRounds.trip(r, "tea", ms)
		if not t.is_empty() and int(t["total_ms"]) - int(t["elapsed_ms"]) > 20000:
			return r
	return {}


func _texts(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Label:
			out.append((c as Label).text)
		out.append_array(_texts(c))
	return out
