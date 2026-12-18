extends SceneTree
## Headless smoke test for THE RUIN's KEEPING THE SANCTUARY (docs/worlds/the-ruin.md). Loads the real World scene from
## the fixture and checks every piece is up, and that the old Ruin is untouched (four wards, all shut, the gloom):
##   * KEEPING THE LAMPS: by a cold sconce Use says "Send the flame"; your companion fetches from the nearest torch,
##     carries a mote back and the hook is asked; the server's word lights it, eases the region's gloom, burns low at
##     the end; far from any fire it says so; a Call ends the errand.
##   * RUBBINGS: a dark carving says so; lit, with charcoal, Use says "Take a rubbing"; a few still seconds and the
##     hook is asked; afterwards it reads closer.
##   * THE PROCESSION: your companion stands on the other lane's first stone and keeps abreast; the stones glow;
##     walked together to the end, the Rite carving lights and "rite" is sent.
##   * THE LIGHT IN THE GROVE: where the clock says, the lily it rests on is open and can be picked; your companion
##     stretches out in the sun, and gets up when it moves on.
##   * THE WARDEN'S POST AND THE TALLY: the door opening sends "passed" once; a lily is laid; the lilies and your marks
##     show.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_ruin_living.gd

const FIXTURE := "res://tests/world_fixtures/ruin.json"
## A moment the grove light is known to rest at place 3 (with half a minute to spare), so the run never depends on when
## it's run.
const PINNED_MS := 1796511750000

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
		_net.prime_world_spec(router.RUIN_ID, _spec)
		router.current_world = router.RUIN_ID
		router.arrival_portal_id = "ruin_entry"
		router.pending_transition = true
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", router.RUIN_ID)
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
			_lamp_checks()
		3:
			_rub_checks()
		4:
			_procession_checks()
		5:
			_grove_checks()
		6:
			_post_checks()
			return _finish()
	return false


func _ru():
	for d in _world._kit_dirs:
		if d.has_method("errand") and d.has_method("lilies"):
			return d
	return null


func _life() -> Dictionary:
	return _spec["ru_life"]


func _sconce(id: String) -> Dictionary:
	for s in _life()["sconces"]:
		if String(s["id"]) == id:
			return s
	return {}


func _prop(id: String) -> Vector2:
	for p in _spec["props"]:
		if String(p["id"]) == id:
			return WorldData.to_vec2(p["position"])
	return Vector2.ZERO


func _stand(p: Vector2) -> void:
	_world._player.position = p
	_world._player.velocity = Vector2.ZERO


func _tick(ru, n := 1, dt := 0.26) -> void:
	for i in n:
		ru.update(dt)


func _give(items: Array) -> void:
	_net._inventory = items
	_net._has_inventory = true


func _sent_has(event: String) -> bool:
	for s in _sent:
		if String(s[0]) == event:
			return true
	return false


func _was_sent(event: String) -> Dictionary:
	for s in _sent:
		if String(s[0]) == event:
			return s[1]
	return {}


func _kit_checks() -> void:
	var ru = _ru()
	_check(ru != null, "the Ruin's own director is there")
	ru.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	# pin the shared clock
	ru.pin_clock(PINNED_MS)
	var keys: Array = (_spec["items"] as Array).map(func(i: Dictionary) -> String: return String(i["key"]))
	_check(keys == ["ru_charcoal", "ru_rubbing", "ru_grove_lily"], "the Ruin's own things: %s" % [keys])
	_check(_world._ruin._wards.size() == 4, "the four wards are as they were")
	var shut := true
	for w in _world._ruin._wards:
		if bool(w["open"]):
			shut = false
	_check(shut, "every ward starts shut")
	_check(not _world._ruin._region_glooms.is_empty(), "the descent gloom is there")
	_check(ru.sconces().size() == 17, "seventeen sconces (%d)" % ru.sconces().size())
	_check(ru.lilies().size() == 6 and ru.shaft() != null, "the grove's light and its six lilies")
	_check(ru.stones() != null and ru.stones().get_parent() == _world._world_art, "the flagstones lie on the floor")
	_check(PlayerView.seats.index_of("ru_tally_bench") >= 0 and PlayerView.seats.index_of("ru_grove_seat_a") >= 0,
		"the bench and the fallen stones are seats")
	_check(not _spec.has("hangout"), "none of the kit's furniture")
	_net.emit_signal("world_event", "ruin", { "sconces": [], "burn_ms": 10800000, "lilies": [], "tally": { "n": 0, "two": 0 }, "rubbed": [] })


func _lamp_checks() -> void:
	var ru = _ru()
	var thr := _sconce("ru_sc_thr")
	var at := WorldData.to_vec2(thr["at"])
	_stand(at + Vector2(0, -30))
	_tick(ru)
	var act: Dictionary = ru.place_action()
	_check(String(act.get("verb", "")) == "Send the flame", "by a cold sconce Use says Send the flame (%s)" % act.get("verb", ""))
	ru.place_use()
	var er: Dictionary = ru.errand()
	_check(not er.is_empty() and String(er["phase"]) == "fetch", "your companion goes for a flame")
	_check(not er.is_empty() and String((er["fire"] as Dictionary)["id"]).begins_with("entrance_torch"), "from the nearest torch")
	if er.is_empty():
		return
	_world._companion.position = (er["fire"] as Dictionary)["pos"]
	_tick(ru)
	_check(ru.carrying(), "it takes up the flame and carries it")
	_check(String(_world._presence_dir.local_carry()) == "flame", "and friends are told (our identity carries it)")
	_check(ru._mote is EmberGlow and ru._mote.visible, "it glows at its head, bright through the dark")
	_world._companion.position = (er["sconce"] as Dictionary)["stand"]
	_tick(ru)
	_check(String(_was_sent("lamp").get("id", "")) == "ru_sc_thr", "at the sconce the hook is asked to light it")
	_check(ru.errand().is_empty(), "the errand is done")
	_check(String(_world._presence_dir.local_carry()) == "", "and the flame is put down for friends too")
	_net.emit_signal("world_event", "sconce", { "id": "ru_sc_thr", "left_ms": 10800000, "by": "me", "name": "Me" })
	_tick(ru)
	var rec: Dictionary = ru._by_id["ru_sc_thr"]
	_check(rec["view"].stage == RuKeeping.Stage.LIT, "the server's word lights it")
	_check(float(_world._ruin._region_ease.get("threshold", 0.0)) > 0.0, "its region's gloom eases a little")
	_check(String((rec["entry"] as Dictionary)["prompt"]) == "", "a burning sconce asks nothing")
	_net.emit_signal("world_event", "sconce", { "id": "ru_sc_thr", "left_ms": 300000, "by": "x" })
	_tick(ru)
	_check(rec["view"].stage == RuKeeping.Stage.LOW, "in its last minutes it burns low")
	_check(String((rec["entry"] as Dictionary)["prompt"]) == "Send the flame", "and would take another flame")
	# far from any fire
	_stand(WorldData.to_vec2(_sconce("ru_sc_sanctum")["at"]) + Vector2(0, -30))
	_tick(ru)
	ru.place_use()
	_check(ru.errand().is_empty(), "with no fire in reach, nothing is fetched")
	# a Call ends an errand
	_stand(WorldData.to_vec2(_sconce("ru_sc_sp_thr")["at"]) + Vector2(0, 30))
	_world._companion.position = _world._player.position + Vector2(20, 0)
	_tick(ru)
	ru.place_use()
	_check(not ru.errand().is_empty() and String((ru.errand()["fire"] as Dictionary)["id"]) == "ru_sc_thr",
		"a lit sconce carries the flame on")
	_world._companion.issue_command("come")
	_tick(ru)
	_check(ru.errand().is_empty(), "a Call ends the errand")


func _rub_checks() -> void:
	var ru = _ru()
	var pos := _prop("rf_carving")
	_stand(pos + Vector2(0, 30))
	_give([{ "item_def_id": 1360, "quantity": 2 }])
	var entry: Dictionary = {}
	for e in _world._interactables:
		if String(e.get("id", "")) == "rf_carving":
			entry = e
	_check(not entry.is_empty(), "the carving is examinable")
	_check(not ru.carving_lit("rf_carving"), "in the dark")
	_check(ru.on_entry(entry), "a dark carving, with charcoal in hand, says it's too dark")
	_check(ru.rubbing().is_empty(), "and nothing is rubbed")
	_net.emit_signal("world_event", "sconce", { "id": "ru_sc_rock", "left_ms": 10800000, "by": "x" })
	_tick(ru)
	_check(ru.carving_lit("rf_carving"), "the sconce beside it lights it")
	_check(String(entry.get("prompt", "")) == "Take a rubbing", "lit, its bubble says Take a rubbing")
	var act: Dictionary = ru.place_action()
	_check(String(act.get("do", "")) == "rub", "and so does Use")
	ru.place_use()
	_check(not ru.rubbing().is_empty(), "the rubbing begins")
	_tick(ru, 14)
	_check(String(_was_sent("rub").get("id", "")) == "rf_carving", "a few still seconds and the hook is asked")
	_net.emit_signal("world_event", "rubbed", { "id": "rf_carving", "again": false })
	_check(ru.rubbed().has("rf_carving"), "it's remembered")
	_tick(ru)
	_check(String(entry.get("prompt", "")) == "", "it asks for no second rubbing")
	_check(ru.on_entry(entry), "and reads closer now")


func _procession_checks() -> void:
	var ru = _ru()
	var cfg: Dictionary = _life()["procession"]
	_world._companion.position = Vector2(0, 480)
	_stand(RuProcession.stone_pos(0, 0, cfg))
	_tick(ru)
	var act: Dictionary = ru.place_action()
	_check(String(act.get("do", "")) == "stone" and int(act.get("lane", -1)) == 1,
		"on a first flagstone Use offers to stand your companion on the other")
	ru.place_use()
	_check(not ru.solo().is_empty(), "your companion takes the other lane")
	var x := float(cfg["from_x"])
	var glowed := false
	while x <= float(cfg["end_x"]) + 24.0:
		_world._player.position = Vector2(x, float(cfg["lanes"][0]))
		_world._player.velocity = Vector2(60, 0)
		_world._companion.position = Vector2(x, float(cfg["lanes"][1]))
		_tick(ru)
		for g in ru.stones().glow:
			if g > 0.0:
				glowed = true
		x += 16.0
	_check(glowed, "the stones glow faintly under you both")
	_check(bool(ru.solo().get("done", false)), "walked to the end together, alone")
	_check(not _sent_has("rite"), "alone, no Rite")
	_stand(Vector2(0, 480))
	_tick(ru)
	_check(ru.solo().is_empty(), "off the colonnade, your companion steps off")
	# walked by two pairs (the procession worked out from drawn positions: a friend beside you)
	_stand(Vector2(float(cfg["from_x"]) + 10.0, float(cfg["lanes"][0])))
	ru._walk_together("friend", 1)
	_check(not ru.procession().is_empty(), "two walking abreast are in procession")
	_world._player.position = Vector2(float(cfg["end_x"]) + 4.0, float(cfg["lanes"][0]))
	ru._walk_together("friend", 1)
	_check(_sent_has("rite"), "at the far end, the Rite: the hook is told")
	_check(ru.carving_lit("gal_carving_rite"), "and the Rite carving is lit")


func _grove_checks() -> void:
	var ru = _ru()
	ru._proc = {}
	var g: Dictionary = _life()["grove"]
	var k := RuGroveLight.resting(ru.now_ms(), g)
	_check(k == 3, "the clock pinned: the light rests at place 3 (%d)" % k)
	var center := WorldData.to_vec2(g["center"])
	var lily: Dictionary = ru.lilies()[3]
	_stand(lily["at"] + Vector2(0, 16))
	_world._companion.position = _world._player.position + Vector2(30, 0)
	_tick(ru, 5)
	_check(ru.shaft().visible and ru.shaft().position.distance_to(WorldData.to_vec2(g["places"][3])) < 1.0,
		"the shaft of daylight rests where the clock says")
	_check(lily["view"].frame == RuGroveLight.Stage.OPEN, "the lily it rests on is open")
	_check(ru.lilies()[0]["view"].frame == RuGroveLight.Stage.CLOSED, "the others are closed")
	var act: Dictionary = ru.place_action()
	_check(String(act.get("verb", "")) == "Pick it", "Use says Pick it (%s)" % act.get("verb", ""))
	ru.place_use()
	_check(int(_was_sent("lily").get("k", -1)) == 3, "the hook is asked for that lily")
	_net.emit_signal("world_event", "lily_picked", { "k": 3 })
	_check(lily["view"].frame == 3, "on your screen, just its stem")
	_check(center.distance_to(_world._player.position) < 360.0, "you're in the grove")
	# the sun patch
	_world._companion.position = WorldData.to_vec2(g["places"][3])
	_tick(ru, 3)
	_check(ru.sunning(), "your companion stretches out in the patch of sun")
	ru.debug_shift_ms(40000)
	_tick(ru, 2)
	_check(not ru.sunning(), "the light moves on, and it gets up")


func _post_checks() -> void:
	var ru = _ru()
	var foot := WorldData.to_vec2(_life()["lantern"]["foot"])
	_sent.clear()
	_net.emit_signal("ward_state_received", [{ "id": "paired_hall", "open": false, "plates": {} }])
	_check(not _sent_has("passed"), "the door shut: nothing to count")
	_net.emit_signal("ward_state_received", [{ "id": "paired_hall", "open": true, "plates": {} }])
	_check(_sent_has("passed"), "the door opening is counted")
	_sent.clear()
	_net.emit_signal("ward_state_received", [{ "id": "paired_hall", "open": true, "plates": {} }])
	_check(not _sent_has("passed"), "once")
	_stand(foot + Vector2(0, 20))
	_give([{ "item_def_id": 1362, "quantity": 1 }])
	_tick(ru)
	var act: Dictionary = ru.place_action()
	_check(String(act.get("verb", "")) == "Lay it here", "by the lantern with a lily, Use says Lay it here (%s)" % act.get("verb", ""))
	ru.place_use()
	_check(_sent_has("lay"), "the hook is asked")
	_net.emit_signal("world_event", "lilies", { "lilies": [{ "name": "Me" }, { "name": "Ash Wren" }] })
	_check(ru.laid().size() == 2 and ru._laid.count == 2, "the lilies lie at the lantern")
	_net.emit_signal("world_event", "tally", { "n": 3, "two": 1, "by": ["me", "friend"] })
	_check(ru._marks.visible, "your two marks are fresh on the stone")
	_check(ru._tally_line().contains("3 times") and ru._tally_line().contains("Your two marks"), "the tally reads: %s" % ru._tally_line())


func _finish() -> bool:
	if _fails == 0:
		print("ALL RUIN LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("RUIN LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
