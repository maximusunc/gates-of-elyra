extends SceneTree
## Headless smoke test for CLICKTON's "living in the city of bricks" (docs/worlds/clickton.md). Loads the real World scene
## from the fixture, swaps the director's sender for a recorder, plays the server's answers to it, and checks every piece:
##   * none of the world kit's furniture (no fire, chimes, lamps, bed, kettle, daily finds or pickups);
##   * the Lot: Use says Build at the plate; steps go on as the server says, the model draws them; the last one finishes
##     it and a builder asks for the Lot's thanks; finished, Use says Take apart after its breather; left alone, it comes
##     apart by itself a step at a time (the clock, nothing sent) and the plan turns to the next page;
##   * the Harbour Wall: pick a brick at the counter, Use says Set brick by the wall and sends its colour; the server's
##     answer puts it in the wall (drawn), the wall's bubble says whose brick is near;
##   * rebuilt overnight: some buildings wear another colour today, the same every time; a visit after a day away finds
##     the ones that changed, and the companion notices one;
##   * the companion rebuilding itself: a shape-shift puts a burst of bricks over it.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_clickton_living.gd

const CLICKTON_ID := "88888888-8888-8888-8888-888888888888"
const FIXTURE := "res://tests/world_fixtures/clickton.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(CLICKTON_ID, _spec)
		router.current_world = CLICKTON_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", CLICKTON_ID)
		return false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_kit_checks()
		2:
			_yard_checks()
		3:
			_wall_checks()
		4:
			_rebuild_checks()
		5:
			_burst_checks()
			return _finish()
	return false


func _ck():
	for d in _world._kit_dirs:
		if d.has_method("steps_on"):
			return d
	return null


func _kit_checks() -> void:
	var ck = _ck()
	_check(ck != null, "Clickton's own director is there")
	ck.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	var hang: Dictionary = _spec.get("hangout", {})
	_check(hang.is_empty() and not _spec.has("pickups") and not _spec.has("items"),
		"none of the kit's furniture: no fire, chimes, lamps, bed, kettle, daily finds or pickups")
	_check(_world._scenery.get_node_or_null("CkModel") != null and _world._scenery.get_node_or_null("CkHarbourWall") != null
		and _world._scenery.get_node_or_null("CkPickCounter") != null, "the Lot's model, the Harbour Wall and the counter stand in the city")


func _stand(p: Vector2) -> void:
	_world._player.position = p
	_world._companion.position = p + Vector2(20, 6)


func _yard_checks() -> void:
	var ck = _ck()
	var y: Dictionary = _spec["clickton"]["yard"]
	var at := WorldData.to_vec2(y["at"])
	var m0: Dictionary = y["models"][0]
	_stand(at + Vector2(0, 40))
	ck._refresh_action()
	_check(String(ck.place_action().get("verb", "")) == "Build", "at the plate, Use says Build")
	ck.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "yard_add", "and asks the server to click the next step on")
	ck.apply_yard({ "kind": "add", "model": 0, "lefts": [300000], "finished": false, "fresh_ms": 0, "after": 0, "by": "me",
		"name": "Me", "builders": ["Me"] })
	_check(ck.steps_on() == 1 and ck.model_view().shown == 1, "one step on, and the model shows it")
	_check(ck.model_view().animating(), "its bricks drop in")
	var lefts: Array = []
	for j in int(m0["steps"]):
		lefts.append(600000 - j * 12000)
	_sent.clear()
	ck.apply_yard({ "kind": "add", "model": 0, "lefts": lefts, "finished": true, "fresh_ms": 30000, "after": 1, "by": "me",
		"name": "Me", "builders": ["Me", "Pebble Kettle"] })
	_check(ck.yard_finished() and ck.model_view().shown == int(m0["steps"]), "the last step finishes %s" % m0["name"])
	_check(_sent.size() == 1 and _sent[0][0] == "yard_claim", "a builder asks for the Lot's thanks")
	ck._refresh_action()
	_check(ck.place_action().is_empty(), "during its breather, Use offers nothing to take it apart")
	_check(String(ck._model_line()).find("Pebble Kettle") >= 0, "examined, it says who built it: %s" % ck._model_line())
	ck.debug_shift_ms(31000)
	ck._refresh_action()
	_check(String(ck.place_action().get("verb", "")) == "Take apart", "after it, Use says Take apart")
	# left alone, the top step comes off at its time, then the rest; bare, the plan turns to the next page
	ck.debug_shift_ms(600000 - 31000 - (int(m0["steps"]) - 1) * 12000 + 10)
	ck._tick_yard()
	_check(ck.steps_on() == int(m0["steps"]) - 1, "the top step comes off by itself (%d left)" % ck.steps_on())
	ck.debug_shift_ms(700000)
	ck._tick_yard()
	_check(ck.steps_on() == 0 and ck.yard_model() == 1, "all back in the bin; the plan is open at the next model")
	_check(String(ck._plan_line()).find(String(y["models"][1]["name"])) >= 0 or String(ck._plan_line()).find("rocket") >= 0,
		"the plan reads: %s" % ck._plan_line())
	ck.debug_shift_ms(-ck._shift_ms)


func _wall_checks() -> void:
	var ck = _ck()
	var h: Dictionary = _spec["clickton"]["harbour"]
	var bins: Array = h["counter"]["bins"]
	_stand(WorldData.to_vec2(bins[3]) + Vector2(0, -10))
	_sent.clear()
	ck.pick(3)
	_check(ck.holding() == 3, "picked a %s brick at the counter" % h["colors"][3]["name"])
	var by_wall := Vector2(float(h["x0"]) + 200, float(h["foot"]) - 16)
	_stand(by_wall)
	ck._tick_wall()
	ck._refresh_action()
	_check(String(ck.place_action().get("verb", "")) == "Set brick", "by the wall, Use says Set brick")
	ck.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "wall_set" and int(_sent[0][1]["color"]) == 3, "and sends its colour")
	ck.apply_wall([{ "slot": 30, "color": 1, "by": "friend", "name": "Pebble Kettle", "age_ms": 86400000 }])
	ck.apply_wall_brick({ "slot": 27, "color": 3, "by": "me", "name": "Me", "was": -1 })
	_check(ck.wall_bricks().size() == 2 and ck.holding() == -1, "it's in the wall, beside a friend's; your hand is empty")
	_check(ck.wall_view().mine == 27 and (ck.wall_view().bricks as Dictionary).has(30), "the wall draws both")
	ck.apply_wall_brick({ "slot": 27, "color": 5, "by": "me", "name": "Me", "was": 27 })
	_check(ck.wall_bricks().size() == 2 and int(ck.wall_bricks()[27]["color"]) == 5, "set again: the same slot, a new colour")
	_stand(CkAlmanac.slot_center(30, float(h["x0"]), float(h["foot"]), int(h["cols"]), int(h["rows"]), 8, 6) + Vector2(0, -16))
	_check(String(ck._wall_line()).find("Pebble Kettle") >= 0, "the wall's bubble names the brick beside you: %s" % ck._wall_line())


func _rebuild_checks() -> void:
	var ck = _ck()
	var rb: Dictionary = _spec["clickton"]["rebuild"]
	var today: int = ck.kit.today()
	var _save: Node = root.get_node("/root/SaveStore")
	var recoloured := 0
	for v in _world._scenery.get_children():
		if v is BuildingView and (rb["buildings"] as Dictionary).has(String(v.spec["id"])):
			var pal: Array = rb["palettes"][rb["buildings"][String(v.spec["id"])]]
			if CkAlmanac.rebuilt_color(String(v.spec["id"]), today, pal.size(), float(rb["rate"]), int(rb["look_back"])) >= 0:
				recoloured += 1
	_check(recoloured > 0, "some buildings wear another colour today (%d)" % recoloured)
	for v in _world._scenery.get_children():
		if v is BuildingView and String(v.spec["id"]) == "crooked_cottage":
			_check(not (rb["buildings"] as Dictionary).has("crooked_cottage"), "the cottage with the secret is never rebuilt")
	# a visit after a while away: pretend we were last here ten days ago
	ck._changed.clear()
	ck._notices = 0
	var settings: Dictionary = _save.load_json("user://settings.json")
	var keep: Variant = settings.get("ck_last_day", null)
	settings["ck_last_day"] = today - 10
	_save.save_json("user://settings.json", settings)
	ck._apply_rebuild(_spec)
	if keep == null:
		settings.erase("ck_last_day")
	else:
		settings["ck_last_day"] = keep
	_save.save_json("user://settings.json", settings)
	var changed: Array = ck.changed_buildings()
	_check(changed.size() > 0, "ten days away, some buildings have changed (%d)" % changed.size())
	# (one whose new colour has the same name as its old one isn't worth pointing out)
	var c: Dictionary = changed.filter(func(x: Dictionary) -> bool: return String(x["now_name"]) != String(x["was_name"]))[0]
	_stand(c["pos"] + Vector2(0, 40))
	ck._tick_rebuild()
	var comp = _world._companion
	_check(ck._notices == 1 and comp._point_t > 0.0, "your companion notices the first one and shows you")
	for i in 40:
		comp._decay_animation(0.1)
	_check(comp._point_t == 0.0, "and a moment later it's free to come along with you")


func _burst_checks() -> void:
	var ck = _ck()
	_stand(Vector2(0, 590))
	ck._on_form_changed()
	_check(_world._companion.get_node_or_null("CkBurst") != null, "a shape-shift puts a burst of bricks over your companion")


func _finish() -> bool:
	if _fails == 0:
		print("ALL CLICKTON LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("CLICKTON LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
