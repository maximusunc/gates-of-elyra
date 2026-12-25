extends SceneTree
## Headless smoke test for FOOD AND TREATS (docs/shops-kit.md), in the kit's throwaway world: eating asks the server and
## shows; the chip counts and goes; each effect's visible part (quicker feet and dust, the glow, glinting pickups, the
## companion romping); something shared with you arrives with a line; and a treat is set down, eaten and felt. The
## server's part is played by emitting Net's signals.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_food.gd

const ID := "9e9e9e9e-0000-4000-8000-00000000f00d"
const SETTINGS := "user://smoke_food_settings.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _fd
var _eat
var _treat
var _bond := 0.0


func _ok(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1


func _bag() -> Array:
	var path := ProjectSettings.globalize_path("res://").path_join("../server/priv/items/table.json")
	var out: Array = []
	for it in JSON.parse_string(FileAccess.get_file_as_string(path))["items"]:
		var d: Dictionary = (it as Dictionary).duplicate(true)
		d["item_def_id"] = int(d["id"])
		d["quantity"] = 2
		out.append(d)
	return out


func _fed(by: String, key: String, effect: String, to: Array = [], verb := "Drink", item := "Tea", name := "") -> void:
	_net.item_event.emit("eat", "fed", { "by": by, "key": key, "effect": effect, "left_ms": 480000, "to": to, "verb": verb,
		"item": item, "name": name })


func _run(seconds: float, each: Callable = Callable()) -> void:
	var t := 0.0
	while t < seconds:
		if each.is_valid():
			each.call()
		_fd.update(1.0 / 30.0)
		_fd.items.update(1.0 / 30.0)
		t += 1.0 / 30.0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/kit_test.json"))
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
		paused = false
		return false
	paused = false
	if _frames < 10:
		return false
	_step += 1
	var w = _world
	match _step:
		1:
			if not w._companion.is_met():
				w._companion.mark_met(0.0)
			DirAccess.remove_absolute(SETTINGS)
			_fd = w._fishing_dir
			_eat = _fd.items.of("eat")
			_treat = _fd.items.of("treat")
			_treat.settings_path = SETTINGS
			_ok(_eat != null and _treat != null, "food and treats have their directors in any world")
			_net._my_id = "me"
			_net._inventory = _bag()
			_net._has_inventory = true
			_net.inventory_received.emit(_net._inventory)
			_net.hotbar_received.emit([2100, 2108, 2106, 2103, 2104])
			w._player.position = Vector2(-80, -60)
			w._companion.position = Vector2(-50, -50)
		2:
			_fd.select_slot(0)
			_run(0.3)
			_ok(w._use_button._verb == "Drink", "a brew says Drink")
			_ok(_fd.items.held_view() != null, "and is in your hand")
			_fd.use_item()
			_fed("me", "spring_tea", "spring")
			_run(0.3)
			var chip = _eat.effects.chip()
			_ok(chip.visible and chip.text == "8 min" and chip.icon == "fx_spring", "a chip says what you have, and how long")
			_ok(is_equal_approx(w._player.pace, 1.15), "a spring in your step: you walk quicker")
			_ok(w._player.get_node_or_null("Eating") != null, "you're seen drinking it")
			_ok(w._player.get_node_or_null("FoodDust") != null, "and dust will fly")
			_ok("a little faster" in w._hint.text, "with one line about it")
			chip.pressed.emit()
			_ok("8 minutes left" in w._hint.text, "a tap on the chip says more")
		3:
			_fed("me", "ember_cup", "glow")
			_run(0.3)
			_ok("takes the place of spring in your step" in w._hint.text, "a new one says, once, what it replaces")
			_ok(is_equal_approx(w._player.pace, 1.0), "the old one is over")
		5:
			_ok(w._player.get_node_or_null("FoodGlow") != null and w._player.get_node_or_null("FoodDust") == null, "a glow about you instead")
			var veil := MistVeil.new()
			veil.set_glow(0.45)
			var soft: float = veil._lamp_target
			veil.set_lantern(true)
			veil.set_glow(0.45)
			_ok(is_equal_approx(soft, 0.45) and veil._lamp_target == 1.0, "in fog it opens less than a lantern, and they don't add up")
			veil.free()
			_fed("me", "keen_tart", "keen", [], "Eat", "Keen-eye Tart")
			_run(0.3)
			var glints := 0
			for v in w.pickup_views():
				if v.get_node_or_null("Glint") != null:
					glints += 1
			_ok(glints == w.pickup_views().size() and glints >= 3, "keen eyes: what can be picked up glints")
		7:
			# Shared with you by somebody else.
			_fed("friend", "honey_buns", "company", ["me"], "Share", "Honey Buns", "mossy otter")
			_ok("Mossy otter shared Honey Buns with you." in w._hint.text, "something shared arrives with who it was from")
			_ok(_eat.effects.mine() == "company" and w._player.get_node_or_null("Eating") != null, "it's yours, and you have a bite")
			w._companion._brain.get_self().needs.energy = 1.0
			_run(0.3)
		20:
			_ok(w._player.get_node_or_null("Glint") == null and w.pickup_views()[0].get_node_or_null("Glint") == null, "the glints end with their effect")
		60:
			_ok(w._companion.behavior() == "frisk", "good company: your companion romps (%s)" % w._companion.behavior())
			# It runs out.
			_eat.effects.holds.start("me", "company", 1, Time.get_ticks_msec() - 10)
			_run(0.3)
			_ok(not _eat.effects.chip().visible, "the chip goes when it ends")
		62:
			# A join tells us what we still have.
			_net.item_event.emit("eat", "who", { "list": [{ "id": "me", "effect": "strong", "left_ms": 90000 }] })
			_run(0.3)
			_ok(_eat.effects.chip().visible and _eat.effects.chip().text == "2 min", "after changing world it's still there")
		66:
			w._player.position = Vector2(280, -100)
		200:
			# The treat.
			w._companion.position = w._player.position + Vector2(50, 10)
			_bond = w._companion.bond_value()
			_fd.select_slot(1)
			_run(0.3)
			_ok(w._use_button._verb == "Give", "a treat says Give")
			_net.item_event.emit("treat", "treated", { "by": "me", "to": "me", "key": "pet_biscuit", "name": "" })
			_run(0.1)
			_ok(w._scenery.get_node_or_null("Treat") != null, "it's set down")
		_:
			if _step > 200 and _treat._scene.is_empty():
				_ok(_step > 230, "it takes a moment to eat (%d frames)" % (_step - 200))
				_ok(is_equal_approx(_treat.warmed, 0.004) and w._companion.bond_value() > _bond, "and warms the bond a little")
				_ok("delighted" in w._hint.text, "it's delighted")
				_treat._scene = { "key": "pet_biscuit", "phase": "wait", "t": 99.0 }
				w._companion._brain.issue_command("come")
				_run(0.05)
				_ok(is_equal_approx(_treat.warmed, 0.002), "the next one today warms it less")
				DirAccess.remove_absolute(SETTINGS)
				print("smoke_food: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
				quit(_fails)
			elif _step > 1500:
				_ok(false, "the treat scene never finished: %s" % str(_treat._scene))
				quit(1)
	return false
