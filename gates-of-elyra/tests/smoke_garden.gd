extends SceneTree
## Headless smoke test for DOZEWOOD's Night Garden (docs/dozewood-replay-design.md, "Third pass", D; issue #184).
## Loads the real World scene from the fixture and, standing in for the server with its own messages, checks:
##   * the bed lies beside the Hollow Fire with its spots, each on the examine list, all empty;
##   * with no herbs Use doesn't offer "Plant" and examining a spot only says what it's for (nothing sent);
##   * with two herbs, by a free spot, Use says "Plant" and a planting asks the server (nothing grows until it says);
##   * the server's `garden` makes the sprout spring up, tagged with the planter's name; one seed a day;
##   * its stage follows the clock: leafy, a bud, open (glowing), wilted, then gone and the spot free again;
##   * an open flower reads its tag and presses into the Dream-book (the hook gets the bloom);
##   * a friend's planting arrives and shows, its tag reads their name;
##   * the join's whole bed is exactly what grows, and a rebuilt world picks it up again;
##   * a refusal says why; your companion sniffs a flower that opened lately.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_garden.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"
const ROD := { "item_def_id": 10, "name": "Fishing Rod", "category": "tool", "key": "rod", "quantity": 1 }
const MIN := 60000
const HOUR := 3600000

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _sent: Array = []
var _pressed: Array = []
var _t0 := 0
var _now := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json(FIXTURE))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			_layout_checks()
		2:
			_no_herb_checks()
		3:
			_plant_checks()
		4:
			_planted_checks()
		5:
			_growth_checks()
		6:
			_friend_checks()
		7:
			_wilt_checks()
		8:
			_join_checks()
		9:
			_refusal_and_notice_checks()
			return _finish()
	return false


func _gd():
	return _world._garden_dir


func _layout_checks() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_net._my_id = "me"
	var gd = _gd()
	_check(gd.active(), "Dozewood has a Night Garden")
	var g: NightGarden = gd.garden()
	_check(g.size() >= 8 and g.size() <= 12, "a handful of spots (%d)" % g.size())
	var entries: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("garden_spot"))
	_check(entries.size() == g.size(), "each spot can be tapped or examined")
	var fire: Vector2 = WorldData.to_vec2(_world._world_data["hangout"]["fire"]["center"])
	var mid: Vector2 = (g.position_of(0) + g.position_of(g.size() - 1)) * 0.5
	_check(mid.distance_to(fire) < 160.0 and mid.distance_to(fire) > 80.0, "the bed lies beside the fire (%d px)" % int(mid.distance_to(fire)))
	var bed: Array = _world._world_art._interactables.filter(func(it: Dictionary) -> bool: return String(it.get("type", "")) == "dz_garden_bed")
	_check(bed.size() == 1 and _world.get_node("Scenery").has_node("night_garden"), "the bed is drawn (its soil and moss border)")
	_t0 = 20500 * NightGarden.DAY_MS + 10 * HOUR
	_now = _t0
	gd.now_ms = func() -> int: return _now
	gd.send_plant = func(spot: int) -> void: _sent.append(spot)
	var all_empty := true
	for i in g.size():
		all_empty = all_empty and g.stage(i, _now) == NightGarden.EMPTY and gd.view().frame_of(i) == -1
	_check(all_empty, "it starts empty")
	_world._player.position = g.position_of(1) + Vector2(0, -8)


func _no_herb_checks() -> void:
	var gd = _gd()
	_inventory([])
	gd._ask(true)
	_check(gd.place_action().is_empty(), "no herbs: Use doesn't offer Plant")
	gd.examine_spot(1)
	_check(_sent.is_empty(), "examining an empty spot with no herbs sends nothing")
	_check(_world._hint.text.contains("Two herbs"), "it says what the spot is for: %s" % _world._hint.text)


func _plant_checks() -> void:
	var gd = _gd()
	_inventory([{ "item_def_id": 245, "name": "Drowsy Blossom", "category": "material", "key": "drowsy_blossom", "quantity": 1 },
		{ "item_def_id": 247, "name": "Lilac Sleepbud", "category": "material", "key": "sleepbud", "quantity": 1 }])
	_check(gd.herbs() == 2, "two herbs in the bag")
	gd._ask(true)
	var a: Dictionary = gd.place_action()
	_check(String(a.get("verb", "")) == "Plant" and String(a.get("icon", "")) == "sprout", "by a free spot, Use says Plant")
	gd.place_use()
	_check(_sent == [1], "a planting asks the server for that spot (%s)" % str(_sent))
	_check(gd.garden().stage(1, _now) == NightGarden.EMPTY, "...and nothing grows until it says")
	# far off: a tap says how and sends nothing
	_world._player.position = gd.garden().position_of(1) + Vector2(0, 200)
	gd._wait = 0.0
	gd.examine_spot(4)
	_check(_sent == [1] and _world._hint.text.contains("Walk up"), "from afar a tap says to walk up: %s" % _world._hint.text)
	_world._player.position = gd.garden().position_of(1) + Vector2(0, -8)


func _planted_checks() -> void:
	var gd = _gd()
	_net._dispatch("garden", { "full": false, "plots": [{ "spot": 1, "kind": "moonbell", "at": _now, "by": "me", "name": "Mossy Wren" }],
		"grow_ms": HOUR, "open_ms": 20 * HOUR, "wilt_ms": HOUR })
	var v: GardenView = gd.view()
	_check(gd.garden().stage(1, _now) == NightGarden.SPROUT, "the server's garden makes it a sprout")
	_check(v.frame_of(1) == 0 and v.sprite(1).visible, "a sprout shows, at once (frame %d)" % v.frame_of(1))
	_check(v.sprite(1).get_parent() == _world._scenery, "it stands in the depth-sorted scenery")
	_check(_world._hint.text.contains("tag"), "planting says so: %s" % _world._hint.text)
	_inventory([])
	gd._ask(true)
	_check(gd.place_action().is_empty(), "and the herbs are gone")
	_inventory([{ "item_def_id": 245, "name": "Drowsy Blossom", "category": "material", "key": "drowsy_blossom", "quantity": 4 }])
	gd._ask(true)
	_check(gd.place_action().is_empty(), "one seed a day: no Plant even with herbs")
	gd.examine_spot(2)
	_check(_world._hint.text.contains("tomorrow") and _sent == [1], "examining another spot says tomorrow: %s" % _world._hint.text)
	gd.examine_spot(1)
	_check(_world._hint.text.contains("Mossy Wren") and _world._hint.text.contains("an hour"), "the sprout's tag reads the planter: %s" % _world._hint.text)


func _growth_checks() -> void:
	var gd = _gd()
	var v: GardenView = gd.view()
	_now = _t0 + 30 * MIN
	gd._refresh(true)
	_check(v.frame_of(1) == 1, "at half an hour it's leafy (frame %d)" % v.frame_of(1))
	_now = _t0 + 50 * MIN
	gd._refresh(true)
	_check(v.frame_of(1) == 2, "then a bud (frame %d)" % v.frame_of(1))
	gd.examine_spot(1)
	_check(_world._hint.text.contains("10 minutes"), "the bud says how long: %s" % _world._hint.text)
	_now = _t0 + 61 * MIN
	gd._refresh(true)
	_check(v.frame_of(1) == 3 and v.glowing(1), "after an hour it opens, glowing (frame %d)" % v.frame_of(1))
	_check(_world._hint.text.contains("opened"), "a flower opening near you is told: %s" % _world._hint.text)
	_check(gd.on_press.is_valid(), "the Dream-book is wired to the garden (Deep Night's press_garden)")
	_world._night_dir.send_press = func(_k: String, _f: String) -> void: pass
	gd.examine_spot(1)
	_check(_world._hint.text.contains("moonbell") and _world._hint.text.contains("Mossy Wren") and not _world._hint.text.contains("if you had one"),
		"an open flower reads its tag (and, with a Dream-book, doesn't wish for one): %s" % _world._hint.text)
	gd.on_press = func(bloom: Dictionary) -> void: _pressed.append(bloom)
	gd.examine_spot(1)
	_check(_pressed.size() == 1 and String(_pressed[0]["kind"]) == "moonbell" and String(_pressed[0]["name"]) == "Mossy Wren",
		"the Dream-book hook gets the bloom")
	gd.on_press = Callable()


func _friend_checks() -> void:
	var gd = _gd()
	var v: GardenView = gd.view()
	_net._dispatch("garden", { "full": false, "plots": [{ "spot": 6, "kind": "lampflower", "at": _now - 5 * MIN, "by": "friend", "name": "Dusky Owl" }],
		"grow_ms": HOUR, "open_ms": 20 * HOUR, "wilt_ms": HOUR })
	_check(v.sprite(6).visible and v.frame_of(6) == 2 * 5 + 0, "a friend's planting arrives as a sprout (frame %d)" % v.frame_of(6))
	_check(_world._hint.text.contains("Dusky Owl"), "and is told, nearby: %s" % _world._hint.text)
	gd.examine_spot(6)
	_check(_world._hint.text.contains("Dusky Owl"), "its tag reads their name: %s" % _world._hint.text)


func _wilt_checks() -> void:
	var gd = _gd()
	var v: GardenView = gd.view()
	_now = _t0 + 21 * HOUR + 30 * MIN
	gd._refresh(true)
	_check(v.frame_of(1) == 4 and not v.glowing(1), "after its while it wilts (frame %d)" % v.frame_of(1))
	gd.examine_spot(1)
	_check(_world._hint.text.contains("wilted"), "a wilted flower says so: %s" % _world._hint.text)
	_now = _t0 + 22 * HOUR + MIN
	gd._refresh(true)
	_check(v.frame_of(1) == -1 and not v.sprite(1).visible and gd.garden().is_free(1, _now), "then it's gone and the spot is free")
	_check(gd.garden().plot(1).is_empty(), "and forgotten")
	gd._ask(true)
	_check(String(gd.place_action().get("verb", "")) == "Plant", "a new day: Plant again")


func _join_checks() -> void:
	var gd = _gd()
	var v: GardenView = gd.view()
	_net._dispatch("garden", { "full": true, "plots": [{ "spot": 4, "kind": "starcup", "at": _now - 2 * HOUR, "by": "x", "name": "Pale Moth" }],
		"grow_ms": HOUR, "open_ms": 20 * HOUR, "wilt_ms": HOUR })
	_check(v.frame_of(4) == 1 * 5 + 3 and v.frame_of(6) == -1, "the join's bed is exactly what grows")
	gd.configure(_world._world_data)
	gd.now_ms = func() -> int: return _now
	gd._refresh(false)
	_check(gd.view().frame_of(4) == 8 and gd.garden().plot(6).is_empty(), "a rebuilt world picks it up again")
	var entries: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("garden_spot"))
	_check(entries.size() == 2 * gd.garden().size(), "(rebuilt in place, the world's own list is rebuilt with it)")


func _refusal_and_notice_checks() -> void:
	var gd = _gd()
	_net._dispatch("garden_refused", { "spot": 2, "reason": "taken" })
	_check(_world._hint.text.contains("just planted"), "a refusal says why: %s" % _world._hint.text)
	# a flower that opened a minute ago, you standing by it: your companion sniffs it now and then
	_net._dispatch("garden", { "full": false, "plots": [{ "spot": 0, "kind": "hushrose", "at": _now - HOUR - MIN, "by": "x", "name": "Pale Moth" }],
		"grow_ms": HOUR, "open_ms": 20 * HOUR, "wilt_ms": HOUR })
	_world._player.position = gd.garden().position_of(0) + Vector2(0, 30)
	var noticed := false
	for k in 60:
		gd._since_notice = INF
		gd._maybe_notice()
		if not gd._noticed.is_empty():
			noticed = true
			break
	_check(noticed and gd._noticed.has(0), "your companion sniffs a flower that opened lately")
	gd._since_notice = 0.0
	gd._noticed = {}
	gd._maybe_notice()
	_check(gd._noticed.is_empty(), "but not again straight away")


# ── helpers ──

func _inventory(items: Array) -> void:
	_net._dispatch("inventory", { "items": [ROD] + items })


func _finish() -> bool:
	if _fails == 0:
		print("ALL NIGHT GARDEN SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("NIGHT GARDEN SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
