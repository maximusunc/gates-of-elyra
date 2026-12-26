extends SceneTree
## Headless smoke test for THE WATER TOOLS (docs/shops-kit.md), on the Riverbank's river: a bought rod casts further and is
## the one drawn; bait goes on the line; the pan is swirled and says what's in it; the magnet is lowered and felt for; a crab
## pot is dropped, seen and hauled; a friend's pan shows. The server's part is played by emitting Net's signals.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_water_tools.gd

const ID := "9e9e9e9e-0000-4000-8000-0000000a7e2a"
const BANK := Vector2(130, 6)        # the river starts at y 30

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _fd
var _items


func _ok(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1


func _bag() -> Array:
	var out: Array = []
	var spec := _catalog()
	for it in spec["items"]:
		if ["rod_long", "bait_bread", "pan", "magnet", "crab_pot"].has(it["key"]):
			var d: Dictionary = (it as Dictionary).duplicate(true)
			d["item_def_id"] = int(d["id"])
			d["quantity"] = 1
			out.append(d)
	return out


func _catalog() -> Dictionary:
	var path := ProjectSettings.globalize_path("res://").path_join("../server/priv/items/water.json")
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _select(slot: int) -> void:
	_fd.select_slot(slot)


func _run(seconds: float, each: Callable = Callable()) -> void:
	var t := 0.0
	while t < seconds:
		if each.is_valid():
			each.call()
		_fd.update(1.0 / 60.0)
		_items.update(1.0 / 60.0)
		t += 1.0 / 60.0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/riverbank.json"))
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
			_fd = w._fishing_dir
			_items = _fd.items
			_net._inventory = _bag()
			_net._has_inventory = true
			_net._my_id = "me"
			_net.inventory_received.emit(_net._inventory)
			_net.hotbar_received.emit([2001, 2003, 2005, 2007, 2006])
			w._player.position = BANK
			w._companion.position = BANK + Vector2(-26, -10)
		3:
			# ── a bought rod ──
			_select(0)
			_run(0.1)
			_ok(_fd.held_key() == "rod_long" and w._use_button._verb == "Cast", "the long rod is in hand, ready to cast")
			_ok(_items.held_view() == null, "and only drawn once, by the rod's own view")
			_fd.use_item()
			_ok(_fd._phase == "cast" and _fd._bobber.distance_to(BANK) > 100.0, "it casts out past the old rod's reach")
			_net.fish_hooked.emit(100, 0.2, 1.0)
			_run(0.2)
			_ok(_fd._phase == "bite", "something bites")
			_fd._reel_in_quietly()
			var rv = load("res://scripts/presentation/rod_view.gd").new()
			w._player.add_child(rv)
			rv.apply_remote("rod_night", { "b": [100, 100], "ph": "wait", "n": 0 })
			_ok(rv.is_held() and rv.key == "rod_night", "a friend's night rod shows as one")
			rv.queue_free()
		4:
			# ── bait ──
			_select(1)
			_run(0.3)
			_ok(w._use_button._verb == "Bait your line", "bait says it goes on the line")
			_fd.use_item()
			_net.item_event.emit("bait", "line", { "key": "bait_bread", "left": 10 })
			_ok("10 casts" in w._hint.text, "and says how long it lasts")
			_run(0.3)
			_ok(w._use_button._verb == "On: 10 casts left", "the button says what's left")
			_net.item_event.emit("bait", "line", { "key": "bait_bread", "left": 9 })
			_ok("9 casts left" in w._hint.text, "each cast counts it down")
		5:
			# ── the pan ──
			_select(2)
			_run(0.3)
			_ok(w._use_button._verb == "Pan", "the pan is ready at the water's edge")
			var pan = _items.of("pan")
			_fd.use_item()
			_ok(pan.busy() and _items.held_view().get("_on"), "a round begins, the dish held out")
			_run(5.2, func() -> void:
				w._use_button._down = -1 if pan._round != null and pan._round.speed < 0.6 else -2)
			w._use_button._down = -2
			_ok(not pan.busy(), "and ends after a few seconds")
			_net.item_event.emit("pan", "found", { "key": "gold_fleck", "name": "Gold Fleck" })
			_ok("gold fleck" in w._hint.text, "what was left in the dish is said")
			_net.harvested.emit(WaterTools.cell("pan", BANK), 60000, "")
			_run(0.3)
			_ok(w._use_button._verb == "Panned out here", "that bit of bank is worked over")
			w._player.position = BANK + Vector2(200, 0)
			_run(0.3)
			_ok(w._use_button._verb == "Pan", "and further along it isn't")
			w._player.position = Vector2(130, -200)
			_run(0.3)
			_ok(w._use_button._verb == "Find shallow water", "away from water it says what to look for")
			w._player.position = BANK
		6:
			# ── the magnet ──
			_select(3)
			_run(0.3)
			_ok(w._use_button._verb == "Lower it", "the magnet is ready")
			var mag = _items.of("magnet")
			_fd.use_item()
			_ok(mag.busy(), "down it goes")
			var tugged := 0.0
			for i in 600:
				_run(1.0 / 60.0)
				tugged = maxf(tugged, w._use_button._tug)
				if mag._sense.time > 1.4 and mag._sense.on_it():
					break
			_ok(tugged > 0.6 and mag._sense.on_it(), "the button swells as it passes something iron")
			_fd.use_item()
			_ok(not mag.busy() and w._use_button._tug == 0.0, "a grab brings it up")
			_net.item_event.emit("magnet", "found", { "key": "old_key", "name": "Old Key" })
			_ok("old key" in w._hint.text, "and says what came with it")
		7:
			# ── the crab pot ──
			_select(4)
			_run(0.3)
			_ok(w._use_button._verb == "Drop it in", "the pot is ready to drop")
			_net._inventory = _bag().filter(func(d: Dictionary) -> bool: return d["key"] != "crab_pot")
			_net.inventory_received.emit(_net._inventory)
			_net.item_event.emit("crab_pot", "pots", { "pots": [
				{ "by": "friend", "name": "Mossy Wren", "at": [420, 45], "ripe_in_ms": 0 }] })
			_net.item_event.emit("crab_pot", "dropped", { "by": _net.local_id(), "name": "Me", "at": [130, 45], "ripe_in_ms": 600000 })
			_run(0.5)
			_ok(String(_items.of("crab_pot").place_action().get("verb", "")) == "Haul up" and w._use_button._verb == "Haul up",
				"by your own pot, Use says Haul up")
			_fd.use_item()
			_ok("little longer" in w._hint.text, "an early haul asks first")
			_select(0)
			_run(0.3)
			_ok(w._use_button._verb == "Cast", "a quiet pot leaves a rod by the water to fish")
			_net.item_event.emit("crab_pot", "dropped", { "by": _net.local_id(), "name": "Me", "at": [130, 45], "ripe_in_ms": 0 })
			_run(0.5)
			_ok(w._use_button._verb == "Haul up", "one with something in it comes first")
			_select(4)
			w._player.position = Vector2(420, 6)
			_run(0.5)
			_fd.use_item()
			_ok("Mossy Wren's pot. It bobs." == w._hint.text, "a friend's pot just bobs")
			_net.item_event.emit("crab_pot", "gone", { "by": _net.local_id() })
			_net.item_event.emit("crab_pot", "hauled", { "got": [{ "name": "Rock Crab" }, { "name": "Odd Bottle" }], "ripe": true })
			_ok("a rock crab and an odd bottle" in w._hint.text, "what came up is said")
		8:
			# ── a friend with a pan ──
			var avatar = load("res://scripts/presentation/player_controller.gd").new()
			w._scenery.add_child(avatar)
			var view = load("res://scripts/presentation/held_item_view.gd").make("pan")
			avatar.add_child(view)
			_items.of("pan").on_peer("p1", avatar, { "k": "pan", "ph": "swirl", "n": 1 })
			_ok(view.get("_on"), "a friend's swirling is seen")
			_items.of("pan").on_peer("p1", avatar, {})
			_ok(not view.get("_on"), "and stops with them")
			print("smoke_water_tools: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
			quit(_fails)
	return false
