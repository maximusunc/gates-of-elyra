extends SceneTree
## Headless smoke test for THE WORLD KIT (docs/world-kit.md): Dozewood's pieces, switched on from another world's
## spec. Loads the real World scene from a throwaway fixture (tests/world_fixtures/kit_test.json) and checks:
##   * lamps of two other prop types, with the world's own name and Use word;
##   * the fire re-skinned (its colours, no smoke, its own node name) and chimes with their own label and look;
##   * a world's own pickups (its `items`), named from the spec, counted by the garden and the kettle;
##   * daily finds: today's spots from DayClock, shown or hidden until you (and your companion) come by, Use says
##     Take, a claim is sent, the server's answer hides it and pays, refusals speak;
##   * the world's own director, found by its name (mechanics/worlds/kit_test.gd), with its own examine entry, Use
##     word and hook messages.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_world_kit.gd

const KIT_ID := "9e9e9e9e-0000-4000-8000-00000000c1d7"
const FIXTURE := "res://tests/world_fixtures/kit_test.json"
const ROD := { "item_def_id": 10, "name": "Fishing Rod", "category": "tool", "key": "rod", "quantity": 1 }

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _claims: Array = []
var _rings := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(KIT_ID, WorldData.load_json(FIXTURE))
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
			_net._my_id = "me"
			_kit_checks()
			_lamp_checks()
			_fire_checks()
		2:
			_pickup_checks()
		3:
			_daily_checks()
		5:
			_daily_answer_checks()
		6:
			_together_checks()
		8:
			_together_shown_checks()
			_director_checks()
			return _finish()
	return false


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


func _own():
	for d in _world._kit_dirs:
		if not d.has_method("live") and not (d.get_script() as Script).resource_path.ends_with("items_director.gd"):
			return d
	return null


func _kit_checks() -> void:
	_check(_world._kit_dirs.size() == 3, "the kit's daily finds, the world's own director and the items' are all there (%d)" % _world._kit_dirs.size())
	var own = _own()
	_check(own != null and (own.get_script() as Script).resource_path.ends_with("mechanics/worlds/kit_test.gd"), "the world's own director is found by its name")
	for d in _world._kit_dirs:
		_check(_world._fishing_dir.places.has(d), "each is one of the Use button's places")
	_check(ItemIcon.item_texture("kt_no_such_item") == null, "an item with no picture draws the plain fallback")


func _lamp_checks() -> void:
	var ld = _world._lamp_dir
	_check(ld.active() and ld.lamp_round().size() == 3, "lamps of two prop types (%d)" % ld.lamp_round().size())
	var e: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp"))
	_check(e.size() == 3 and String(e[0]["label"]) == "a brazier", "each on the examine list, by the world's name for it")
	_world._player.position = Vector2(100, -22)
	ld._ask(true)
	var a: Dictionary = ld.place_action()
	_check(String(a.get("verb", "")) == "Kindle" and String(a.get("icon", "")) == "coin", "Use says the world's word: %s" % [a])


func _fire_checks() -> void:
	var fv: FireView = _world._hangout_dir.fire_view()
	_check(fv != null and fv.name == "KitBrazier", "the fire is there, by its own name")
	_check(fv != null and fv.CORE.is_equal_approx(Color(0.9, 1.0, 1.0)) and not fv._smoke_on and is_equal_approx(fv._scale, 0.8), "re-skinned: its colours, no smoke, smaller")
	var cv: ChimesView = _world._hangout_dir.chimes_view()
	_check(cv != null and cv.METAL.is_equal_approx(Color(0.95, 0.9, 0.85)), "the chimes take the world's look")
	var ch: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("chime"))
	_check(ch.size() == 3 and String(ch[0]["label"]) == "a shell chime", "three chimes, by the world's name")
	_check(_world._tea_dir._ingredients == ["kt_petal"], "the kettle takes the world's own ingredient")
	_check(_world._garden_dir._seed_keys == ["kt_petal"], "the bed takes the world's own seed")
	var bed: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("garden_spot"))
	_check(bed.size() == 3 and String(bed[0]["label"]) == "the petal bed", "the bed, by the world's name")


func _pickup_checks() -> void:
	var petals: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("kt_petal"))
	_check(petals.size() == 2 and String(petals[0]["label"]) == "a fallen petal", "the world's own pickups, named by the spec")
	var stones: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return String(x.get("id", "")) == "kt_stone_1")
	_check(stones.size() == 1, "and the built-in ones still")
	_net._dispatch("harvest_got", { "id": "kt_petal_1", "key": "kt_petal", "name": "Kit Petal", "count": 1, "total": 1 })
	_check(_world._hint.text.contains("a fallen petal"), "picking one up says what it is: %s" % _world._hint.text)
	_net._dispatch("inventory", { "items": [ROD, { "item_def_id": 9901, "name": "Kit Petal", "category": "material", "key": "kt_petal", "quantity": 3 },
		{ "item_def_id": 245, "name": "Drowsy Blossom", "category": "material", "key": "drowsy_blossom", "quantity": 5 }] })
	_check(_world._tea_dir._herbs == 3, "the kettle counts the world's ingredient, not Dozewood's herbs (%d)" % _world._tea_dir._herbs)
	_check(_world._garden_dir._herbs == 3, "and so does the bed (%d)" % _world._garden_dir._herbs)


func _daily_checks() -> void:
	var dd = _daily()
	dd.send_claim = func(key: String, spot: int) -> void: _claims.append([key, spot])
	var today := DayClock.day_of(_net.server_unix_ms())
	var want: Array = DayClock.pick(today, 3, { "mode": "rotate", "per_day": 1 })
	var heap: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "shell_heap")
	_check(heap.size() == 1 and int(heap[0]["spot"]) == int(want[0]), "today's one spot, the same as the server's (%s)" % [heap])
	_check(heap.size() == 1 and bool(heap[0]["shown"]), "a find that shows always is there")
	var hidden: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "hidden")
	_check(hidden.size() == 1 and not bool(hidden[0]["shown"]), "a 'together' find waits to be found")
	var entry: Dictionary = _world._interactables.filter(func(x: Dictionary) -> bool: return String(x.get("daily_find", "")) == "hidden")[0]
	_check(bool(entry["_taken"]), "...and isn't on the examine list yet")
	var at: Vector2 = heap[0]["pos"]
	_world._player.position = at + Vector2(0, 200)
	var e: Dictionary = _world._interactables.filter(func(x: Dictionary) -> bool: return String(x.get("daily_find", "")) == "shell_heap" and not bool(x["_taken"]))[0]
	_check(dd.on_entry(e) and _claims.is_empty() and _world._hint.text.contains("Walk up"), "from afar a tap says to walk up, and sends nothing")
	_world._player.position = at + Vector2(0, 20)
	dd._asked_at = Vector2.INF
	dd._acc = 1.0
	dd.update(0.0)
	var a: Dictionary = dd.place_action()
	_check(String(a.get("verb", "")) == "Take", "beside it, Use says Take")
	dd.place_use()
	_check(_claims == [["shell_heap", int(want[0])]], "Use sends the claim (%s)" % [_claims])


func _daily_answer_checks() -> void:
	var dd = _daily()
	var spot := int(_claims[0][1])
	_net._dispatch("daily_find_ok", { "key": "shell_heap", "spot": spot, "coins": 2, "item": "kt_shell", "count": 1, "balance": 12 })
	_check(_world._hint.text.contains("2 coins and a shell"), "the server's answer says what you got: %s" % _world._hint.text)
	var heap: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "shell_heap")
	_check(heap.size() == 1 and not bool(heap[0]["shown"]), "and it's gone")
	_check(dd.place_action().is_empty(), "Use has nothing to take now")
	dd.configure(_world._world_data)
	heap = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "shell_heap")
	_check(heap.is_empty(), "come back today and it stays gone")
	_net._dispatch("daily_find_refused", { "key": "hidden", "spot": 0, "reason": "away" })
	_check(_world._hint.text.contains("Walk up"), "a refusal speaks: %s" % _world._hint.text)


func _together_checks() -> void:
	var dd = _daily()
	_world._player.position = Vector2(-300, 60)
	_world._companion.position = Vector2(-300, 500)
	dd._asked_at = Vector2.INF
	dd._look_round(_world._player.position)
	var hidden: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "hidden")
	_check(not bool(hidden[0]["shown"]), "you alone don't find a 'together' find")
	_world._companion.position = Vector2(-290, 40)
	dd._asked_at = Vector2.INF
	dd._look_round(_world._player.position)


func _together_shown_checks() -> void:
	var dd = _daily()
	var hidden: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "hidden")
	_check(bool(hidden[0]["shown"]), "walking there together finds it")
	_check(_world._hint.text.contains("Your companion found"), "and it says so: %s" % _world._hint.text)


func _director_checks() -> void:
	var own = _own()
	own.send_ring = func() -> void: _rings += 1
	var bell: Dictionary = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("kit_bell"))[0]
	_world._player.position = Vector2(100, 200)
	_check(own.on_entry(bell) and _rings == 0, "the world's own entry: from afar, a tap sends nothing")
	_world._player.position = Vector2(100, 20)
	own._acc = 1.0
	own.update(0.0)
	_check(String(own.place_action().get("verb", "")) == "Ring", "beside the bell, Use says Ring")
	own.place_use()
	_check(_rings == 1, "and rings it")
	_net._dispatch("w:rung", { "by": "me" })
	_check(own.rung == 1 and _world._hint.text == "Ding.", "the hook's answer arrives as a world event, w: stripped")


func _finish() -> bool:
	if _fails == 0:
		print("ALL WORLD KIT SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("WORLD KIT SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
