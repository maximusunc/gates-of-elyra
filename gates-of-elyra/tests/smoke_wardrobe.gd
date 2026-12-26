extends SceneTree
## Headless smoke test for CLOTHES FROM THE SHOPS, in the kit's throwaway world with a hatter put in it: a hat is shown on you in
## her window, buying it asks the server, once it's yours the window offers to put it on (and you're wearing it), and the creator
## then offers that hat beside the free things and still no other.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_wardrobe.gd

const KIT_ID := "9e9e9e9e-0000-4000-8000-00000000c1d7"
const ENTRY := { "id": "straw_hat", "unlock": "hat:straw", "name": "A straw hat", "category": "clothes", "key": "", "desc": "Wide.",
	"coins": 45, "count": 1, "line": "", "color": [0.85, 0.71, 0.42], "owned": false,
	"needs": [{ "item_def_id": 2001, "key": "straw", "name": "Straw", "category": "material", "quantity": 4, "color": [0.8, 0.7, 0.3] }] }
const SHOP := { "id": "hatter", "name": "The Hatter", "keeper": "Zahra", "greeting": "A very good head.", "balance": 100,
	"entries": [ENTRY], "buys": { "categories": [], "prices": [] } }

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
# (untyped, and loaded as they're needed: this script is compiled before the autoloads they name exist)
var _dir
var _creator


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
		spec["shops"] = [{ "id": "hatter", "at": [0, 40], "name": "The Hatter", "keeper": "Zahra", "gone": "Out." }]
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
			_dir.rounds = {}
			_dir.update(1.0)
			_dir.place_use()
		2:
			_net._inventory = [{ "item_def_id": 2001, "key": "straw", "name": "Straw", "category": "material", "quantity": 5 }]
			_net._has_inventory = true
			_net.shop_received.emit(SHOP.duplicate(true))
		4:
			var p = _dir._panel
			_ok(_find(p, "Buy_straw_hat") != null and not (_find(p, "Buy_straw_hat") as Button).disabled, "the hat can be made")
			var thumb = _thumb(p)
			_ok(thumb != null and String(thumb._look.get("hat", "")) == "straw" and thumb._look.get("hat_color") == "#d9b56b", "it's shown on you, in its colour")
			(_find(p, "Buy_straw_hat") as Button).pressed.emit()
			# What the server answers, in its order.
			_net.shop_done.emit({ "shop": "hatter", "entry": "straw_hat", "key": "", "name": "A straw hat", "count": 1, "balance": 55, "unlock": "hat:straw" })
			_ok("try it on" in p._says.text, "the hatter offers to try it on")
			_net._dispatch("look_unlocks", { "unlocks": ["hat:straw"] })
			var shop := SHOP.duplicate(true)
			shop["entries"][0]["owned"] = true
			_net.shop_received.emit(shop)
		6:
			var p = _dir._panel
			_ok(_texts(p).has("Yours already") and _find(p, "Buy_straw_hat") == null, "once yours, it says so and isn't sold again")
			var put := _find(p, "PutOn_straw_hat") as Button
			_ok(put != null and put.text == "Put it on", "and can be put on from here")
			put.pressed.emit()
			_ok(_world.my_look().get("hat") == "straw" and _world.my_look().get("hat_color") == "#d9b56b", "you're wearing it")
		8:
			var put := _find(_dir._panel, "PutOn_straw_hat") as Button
			_ok(put != null and put.text == "Wearing" and put.disabled, "and the window knows")
			_dir._panel.close()
			_world.open_creator()
		12:
			for c in _all(root):
				if c.get_script() != null and String(c.get_script().resource_path).ends_with("creator_screen.gd"):
					_creator = c
			_ok(_creator != null and _creator.editor.look.get("hat") == "straw", "the creator keeps it on")
			_ok(_creator.editor.offered("hat") == ["", "straw"] and not "robe" in _creator.editor.offered("top"), "and offers what you own, and no more")
			var tab := 0
			var tabs: Array = load("res://scripts/world/look_editor.gd").tabs()
			for i in tabs.size():
				if String(tabs[i].get("id")) == "clothes":
					tab = i
			_creator._show_tab(tab)
		14:
			var t := _texts(_creator)
			_ok(t.has("Straw") and not t.has("Witch") and not t.has("Robe"), "its tiles show your hat beside the free things")
			_ok(t.has("More at the tailor's and the hatter's, in the Bazaar."), "and say where more are sold")
			print("smoke_wardrobe: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
			quit(_fails)
	return false


func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			out.append_array(_all(c))
	return out


func _find(n: Node, node_name: String) -> Node:
	for c in _all(n):
		if c.name == node_name:
			return c
	return null


func _thumb(n: Node) -> Node:
	for c in _all(n):
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("rig_thumb.gd"):
			return c
	return null


func _texts(n: Node) -> Array:
	var out: Array = []
	for c in _all(n):
		if c is Label:
			out.append((c as Label).text)
	return out
