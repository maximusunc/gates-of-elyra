extends SceneTree
## Headless smoke test for THE RIVERBANK's "living by the river" (docs/worlds/riverbank.md). Loads the real World scene
## from the fixture and checks every piece is up, and that the old world is untouched (the hunt, the stones and
## driftwood to pick up):
##   * THE CURRENT: things go by where the clock says; standing in the shallows by a catchable one, Use says "Catch" and
##     the hook is asked; the server's word takes it off the river for everyone; your companion notices what's coming.
##   * THE WASH: what nobody caught lies on the gravel below the landing; Use says "Take" there.
##   * STICK RACES: on the Brook Bridge, Use says "Drop a stick"; sticks dropped together run down the brook, under the
##     bridge, out into the river, and the first out is named.
##   * THE WARM STONE: salamanders bask on the stone the sun is on; walk up and they slip away; sit still and they come
##     back one by one.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_riverbank_living.gd

const FIXTURE := "res://tests/world_fixtures/riverbank.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []


const PINNED_MS := 1796511750000
var _base := 0

func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(router.RIVERBANK_ID, _spec)
		router.current_world = router.RIVERBANK_ID
		router.arrival_portal_id = "riverbank_entry"
		router.pending_transition = true
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", router.RIVERBANK_ID)
		return false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			# pin the river's clock to a moment known to pass, so the run never depends on when it's run
			_base = PINNED_MS - (_rb().now_ms() - _rb().time_offset_ms)
			_rb().time_offset_ms = _base
			_kit_checks()
		2:
			_current_checks()
		3:
			_wash_checks()
		4:
			_stick_checks()
		5:
			_sun_checks()
		6:
			_windfall_checks()
			return _finish()
	return false


func _rb():
	for d in _world._kit_dirs:
		if d.has_method("catch_slot"):
			return d
	return null


func _kit_checks() -> void:
	var rb = _rb()
	_check(rb != null, "the Riverbank's own director is there")
	rb.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	var keys: Array = (_spec["items"] as Array).map(func(i: Dictionary) -> String: return String(i["key"]))
	_check(keys == ["rb_windfall_apple", "rb_heron_feather", "rb_red_float"], "the river's own things: %s" % [keys])
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == 11, "the stones and driftwood still lie by the water (%d)" % picks.size())
	_check(_world._hunt_dir._goal_active and _world._hunt_dir._rocks.size() == 24, "the salamander hunt is laid out as before")
	_check(PlayerView.seats.index_of("rb_sun_seat_0") >= 0 and PlayerView.seats.index_of("rb_sun_seat_4") >= 0, "the sunning stones are seats")
	_check(rb._brook != null and rb._brook.brook_tex != null and rb._brook.bridge_tex != null, "the brook and the bridge are drawn")
	_check(rb._front != null and rb._front.get_parent() == _world._scenery, "the bridge's downstream rail stands in the scenery")
	_check(rb._drift != null and rb._drift.tex != null and rb._sun != null, "the current and the warm stone have their drawing")
	_check(not _spec.has("hangout"), "none of the kit's furniture")


func _current_checks() -> void:
	var rb = _rb()
	_tick(rb, 0.3)
	_check(rb.live().size() >= 4, "things are going by on the river (%d)" % rb.live().size())
	var cur: Dictionary = _spec["riverbank"]["current"]
	var pick: Dictionary = {}
	for e in rb.live():
		if RbRiver.catchable(e["f"], cur) and (e["pos"] as Vector2).x > 200.0 and (e["pos"] as Vector2).x < 2400.0:
			pick = e
			break
	_check(not pick.is_empty(), "something catchable is on its way down")
	if pick.is_empty():
		return
	var slot := int(pick["slot"])
	# your companion sees it coming, before it reaches you
	var p: Vector2 = pick["pos"]
	_world._player.position = Vector2(p.x - 90.0, -10.0)
	_world._companion.position = Vector2(p.x - 100.0, 0.0)
	_tick(rb, 0.3)
	_check(rb._noticed.has(slot), "your companion has seen it coming")
	_check(_world._hint.text.contains("coming down the river"), "and you're told: %s" % _world._hint.text)
	# wade out to meet it
	p = RbRiver.floater_pos(pick["f"], rb.now_ms(), cur)
	_world._player.position = p + Vector2(-6, 0)
	_tick(rb, 0.3)
	_check(rb.near_catch() == slot, "in reach of it as it passes")
	_check(rb.place_action().get("verb", "") == "Catch", "Use says Catch")
	_check(not rb._drift.items.is_empty(), "it's drawn on the water")
	_sent.clear()
	rb.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "catch" and int(_sent[0][1]["slot"]) == slot, "the hook is asked for that one")
	_net._dispatch("w:take_ok", { "slot": slot, "item": String(RbRiver.floater(slot, cur)["key"]), "coins": 3, "balance": 12, "where": "river" })
	_check(_world._hint.text.contains("3 coins"), "the first of the day pays: %s" % _world._hint.text)
	var still := false
	for e in rb.live():
		still = still or int(e["slot"]) == slot
	_check(not still, "and it's off the river")
	# somebody else catching one takes it for us too
	var other := -1
	for e in rb.live():
		other = int(e["slot"])
		break
	if other >= 0:
		_net._dispatch("w:taken", { "slot": other, "by": "friend", "name": "Pale Heron" })
		var gone := true
		for e in rb.live():
			gone = gone and int(e["slot"]) != other
		_check(gone, "what a friend catches is gone for us too")


func _wash_checks() -> void:
	var rb = _rb()
	var cur: Dictionary = _spec["riverbank"]["current"]
	# look at a moment when something certainly lies there: just after a catchable one arrived
	var now: int = rb.now_ms()
	var p := RbRiver.period_ms(cur)
	var s := floori(float(now) / float(p))
	# (and not one the checks above already caught, which would never reach the Wash)
	while not RbRiver.catchable(RbRiver.floater(s, cur), cur) or int(RbRiver.floater(s, cur)["spot"]) < 0 or rb._taken.has(s):
		s -= 1
	var f := RbRiver.floater(s, cur)
	rb.time_offset_ms += int(f["t_arr"]) + 6000 - now
	var spot: Vector2 = WorldData.to_vec2(cur["wash"]["spots"][int(f["spot"])])
	_world._player.position = spot + Vector2(0, -8)
	_tick(rb, 0.3)
	var there := false
	for e in rb.washed_now():
		there = there or int(e["slot"]) == s
	_check(there, "what nobody caught lies at the Wash")
	_check(rb.near_wash() == int(f["spot"]) and rb.place_action().get("verb", "") == "Take", "beside it, Use says Take")
	_sent.clear()
	rb.place_use()
	_check(_sent.size() == 1 and int(_sent[0][1]["slot"]) == s, "the hook is asked for it")
	_net._dispatch("w:take_ok", { "slot": s, "item": "", "coins": 0, "balance": 12, "where": "wash" })
	_check(_world._hint.text.contains("Wash"), "picked up from the Wash: %s" % _world._hint.text)
	rb.time_offset_ms = _base


func _stick_checks() -> void:
	var rb = _rb()
	var brook: Dictionary = _spec["riverbank"]["brook"]
	_world._player.position = WorldData.to_vec2(brook["bridge"])
	_tick(rb, 0.3)
	_check(rb.place_action().get("verb", "") == "Drop a stick", "on the bridge, Use says Drop a stick")
	_sent.clear()
	rb.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "stick", "the hook is asked")
	var now: int = rb.now_ms()
	_net._dispatch("w:stick", { "by": "me", "name": "Me", "at": now, "seed": 101 })
	_net._dispatch("w:stick", { "by": "friend", "name": "Pale Heron", "at": now + 1500, "seed": 202 })
	_check(rb.sticks().size() == 2, "two sticks in the brook")
	_tick(rb, 1.0)
	_check(rb._brook.sticks.size() == 2, "both drawn, going down")
	var named := false
	for _k in 30:
		_tick(rb, 0.5)
		var h: String = _world._hint.text
		if h.contains("came out first"):
			named = true
			break
	_check(named, "the first out from under the bridge is named: %s" % _world._hint.text)
	_tick(rb, 2.0)
	_check(not rb._brook.tail.is_empty(), "and the river takes them on")
	rb.time_offset_ms = _base


func _sun_checks() -> void:
	var rb = _rb()
	var sun: Dictionary = _spec["riverbank"]["sun"]
	# the start of a turn of the sun, so it stays on one stone while we look
	var step := int(sun["stone_s"]) * 1000
	rb.time_offset_ms += (step - posmod(rb.now_ms(), step)) + 1000   # (on the pinned clock, like the rest)
	_world._player.position = Vector2(-120, -60)
	_tick(rb, 0.3)
	var st: Dictionary = rb.sun_state()
	_check(int(st["warm"]) >= 0 and int(st["count"]) >= 2 and int(st["out"]) == int(st["count"]), "left alone, salamanders bask on the warm stone (%d)" % int(st["count"]))
	var stone: Vector2 = WorldData.to_vec2(sun["stones"][int(st["warm"])])
	_world._companion.position = stone + Vector2(-200, 0)
	_world._player.position = stone + Vector2(-60, -10)
	_tick(rb, 0.3)
	_world._player.position = stone + Vector2(-20, -6)
	_tick(rb, 0.3)
	_check(int(rb.sun_state()["out"]) == 0, "walk up on them and they slip away")
	var seat: int = PlayerView.seats.index_of("rb_sun_seat_%d" % int(st["warm"]))
	_world._seat_dir.sit_on(seat)
	_check(_world._player.is_sitting(), "sat on the warm stone")
	_tick(rb, 11.0)
	_check(int(rb.sun_state()["out"]) >= 1, "keep still and they come back")
	_tick(rb, 8.0)
	_check(int(rb.sun_state()["out"]) == int(st["count"]), "all of them, one by one")
	_check(not rb._sun.lizards.is_empty() and rb._sun.warm_at != Vector2.INF, "drawn sunning in the warm light")
	_world._player.stand_up()
	rb.time_offset_ms = _base


func _windfall_checks() -> void:
	var rb = _rb()
	var cur: Dictionary = _spec["riverbank"]["current"]
	# noon on a windfall day (20362, one of the shared vectors)
	var at := 20362 * 86400000 + 43200000
	rb.time_offset_ms = at - (rb.now_ms() - rb.time_offset_ms)
	_check(RbRiver.is_windfall(DayClock.day_of(rb.now_ms()), cur), "a windfall day")
	_tick(rb, 0.3)
	var apples: Array = rb.live().filter(func(e: Dictionary) -> bool: return String(e["f"]["key"]) == "apple")
	_check(apples.size() >= 3, "the river is full of apples (%d of %d)" % [apples.size(), rb.live().size()])
	if not apples.is_empty():
		_world._player.position = (apples[0]["pos"] as Vector2) + Vector2(0, -60)
		_tick(rb, 0.3)
		_check(_world._hint.text.contains("Apples"), "and you notice: %s" % _world._hint.text)
	rb.time_offset_ms = _base


## Run the director's frames, its clock moving with them.
func _tick(rb, secs: float) -> void:
	var n := int(ceil(secs / 0.05))
	for _k in n:
		rb.time_offset_ms += 50
		rb.update(0.05)


func _finish() -> bool:
	if _fails == 0:
		print("ALL RIVERBANK LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("RIVERBANK LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
