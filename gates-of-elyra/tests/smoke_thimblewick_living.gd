extends SceneTree
## Headless smoke test for THIMBLEWICK's "living in the garden" (docs/worlds/thimblewick.md). Loads the real World
## scene from the fixture and checks every piece is up:
##   * the kit's plain parts, from the spec: the garden's own items, dandelion clocks lying about, six seats on the
##     saucer, the teaspoon as the kit's lamp state; and no fire, chimes, bed or daily find;
##   * OVER THE FENCE: today's thing waits at today's gap (the secret's fetch brings it, at any bond), is set down by
##     the companion through FetchDirector's world_find_dropped, offers Take, asks the hook, and the server's word pays
##     and puts the gap back to its ordinary finds; a newcomer told it's had today's sees nothing waiting;
##   * THE TEASPOON AND THE LEAVES: unstirred the leaves drift loose; stirred they go round; settled they draw today's
##     picture, nudged toward today's gap; sat on the saucer's edge you read them;
##   * THE WATERING: at a moment of the clock one bed has the can's shadow, then rain (drops drawn, a line, and under a
##     clover leaf another line), then drips; elsewhere it's dry;
##   * WISHES: with a clock in the bag Use says Blow, the hook is asked, and the server's word sends seeds sailing off.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_thimblewick_living.gd

const THIMBLEWICK_ID := "13131313-1313-1313-1313-131313131313"
const FIXTURE := "res://tests/world_fixtures/thimblewick.json"
const DAY := 20425        # today's thing: the little brass key, over the gap between the two leaning pickets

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
		_net.prime_world_spec(THIMBLEWICK_ID, _spec)
		router.current_world = THIMBLEWICK_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", THIMBLEWICK_ID)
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
		2:
			_lost_checks()
		3:
			_tea_checks()
		4:
			_shower_checks()
		5:
			_wish_checks()
			return _finish()
	return false


func _tw():
	for d in _world._kit_dirs:
		if d.has_method("lost_armed"):
			return d
	return null


func _kit_checks() -> void:
	var tw = _tw()
	_check(tw != null, "Thimblewick's own director is there")
	tw.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1380 and int(i["id"]) <= 1399 and String(i["key"]).begins_with("tw_")
	_check(ids_ok and (_spec["items"] as Array).size() == 8, "the garden's own things, in its own range")
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == (_spec["pickups"] as Array).size() and picks.size() >= 12, "dandelion clocks lie about (%d)" % picks.size())
	_check(PlayerView.seats.index_of("tw_saucer_0") >= 0 and PlayerView.seats.index_of("tw_saucer_5") >= 0, "the saucer's edge is somewhere to sit")
	var hang: Dictionary = _spec["hangout"]
	_check(not hang.has("fire") and not hang.has("chimes") and not hang.has("garden") and not hang.has("daily_finds"),
		"no fire, chimes, bed or daily find")
	_check(_world._lamp_dir.active() and _world._lamp_dir.lamp_round().has("tw_teaspoon"), "the teaspoon is the kit's lamp state")
	_check(tw._leaves != null and tw._rain != null and tw._seeds != null, "the leaves, the rain and the seeds have somewhere to draw")


func _lost_checks() -> void:
	var tw = _tw()
	tw.set_day(DAY)
	var today: Dictionary = tw.today_lost()
	_check(String(today.get("gap", "")) == "gap_hollow" and String(today.get("key", "")) == "tw_brass_key", "day %d: a brass key over the hollow gap" % DAY)
	_tick(tw, 0.6)
	var fetch = _world.find_child("FetchDirector", true, false)
	_check(fetch != null and tw.lost_armed(), "today's thing waits behind the fence")
	var gaps: Array = fetch.trip().gaps()
	var hollow: Dictionary = gaps.filter(func(g: Dictionary) -> bool: return g["id"] == "gap_hollow")[0]
	_check(hollow["finds"] == [{ "item": "tw_brass_key", "min_bond": 0.0 }], "the trip to that gap brings it, at any bond")
	_check(FetchTrip.find_for(hollow["finds"], 0.0)["item"] == "tw_brass_key", "even for a brand-new companion")
	_check(fetch.kept_items.has("tw_brass_key"), "and the garden lays it itself, not the fetch")
	# the companion sets it down (FetchDirector's drop, as at the end of a trip)
	var mouth: Vector2 = hollow["mouth"]
	_world._player.position = mouth + Vector2(10, 80)
	var at: Vector2 = _world._player.position + Vector2(18, 6)
	fetch._on_drop({ "item": "tw_brass_key", "pos": at, "warm": 0.0, "more": false, "gap": "gap_hollow" })
	var e: Dictionary = tw.lost_entry()
	_check(not e.is_empty() and String(e["prompt"]) == "Take" and _world._interactables.has(e), "it lies at your feet, to Take")
	_check(not tw.lost_armed() and hollow["finds"][0]["item"] == "pebble", "and the gap is back to its ordinary finds")
	_check(_world._hint.text.contains("key"), "the companion's line: %s" % _world._hint.text)
	_check(tw.place_action().get("verb", "") == "Take", "Use says Take")
	tw.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "lost_take", "the hook is asked")
	_net._dispatch("w:lost_ok", { "coins": 3, "item": "tw_brass_key", "balance": 23 })
	_check(tw.lost_entry().is_empty() and bool(e.get("_taken", false)), "taken: it's gone from the ground")
	_check(_world._hint.text.contains("3 coins"), "and paid: %s" % _world._hint.text)
	_tick(tw, 0.6)
	_check(not tw.lost_armed(), "nothing more waits today")
	# a newcomer who has had today's: nothing waits
	tw.set_day(DAY + 1)
	_tick(tw, 0.6)
	_check(tw.lost_armed(), "a new day: something new has come over")
	_net._dispatch("w:lost_state", { "given": true, "day": DAY + 1 })
	_check(not tw.lost_armed(), "told it's had today's, nothing waits")
	_sent.clear()


func _tea_checks() -> void:
	var tw = _tw()
	tw.set_day(DAY)
	var c := WorldData.to_vec2(_spec["thimblewick"]["tea"]["center"])
	_world._player.position = c + Vector2(0, 175)
	_tick(tw, 0.5)
	var loose: Array = tw.leaves()
	_check(loose.size() == 30, "thirty leaves float in the tea")
	var in_cup := true
	for p in loose:
		in_cup = in_cup and (p as Vector2).distance_to(c) <= 87.0
	_check(in_cup, "all of them inside the cup")
	_net._dispatch("lamp_lit", { "id": "tw_teaspoon", "left_ms": 150000, "by": "someone" })
	_check(tw.since_stir() >= 0.0 and tw.since_stir() < 1.0, "a stir (anyone's) reaches the cup")
	tw.stirred(1.5)   # (the test's frames don't move the real clock)
	_tick(tw, 0.2)
	var spun := float(tw.tea_now()["angle"])
	_check(spun > 1.0 and float(tw.tea_now()["settle"]) == 0.0, "the tea goes round (%.1f rad)" % spun)
	tw.stirred(60.0)
	_tick(tw, 0.3)
	_check(float(tw.tea_now()["settle"]) > 0.99, "a minute on, the leaves have settled")
	var pts: Array = tw.leaves()
	var pic: Array = tw._picture
	var drawn := true
	for i in pic.size():
		drawn = drawn and (pts[i] as Vector2).distance_to(tw._pic_center + Vector2(float(pic[i][0]), float(pic[i][1])) * float(tw._tea["cell"])) < 0.5
	_check(pic.size() >= 8 and drawn, "into today's picture (%d leaves)" % pic.size())
	_check(tw._pic_center.distance_to(c) > 20.0 and tw._pic_center.x < c.x and tw._pic_center.y < c.y, "lying toward today's gap (north-west)")
	_check(_world._hint.text.contains("Sit"), "standing near: a nudge to sit and read: %s" % _world._hint.text)
	var i: int = PlayerView.seats.index_of("tw_saucer_2")
	_world._seat_dir.sit_on(i)
	_tick(tw, 0.5)
	_check(_world._hint.text.contains("brass key") and _world._hint.text.contains("leaning"), "sat on the saucer: the leaves are read: %s" % _world._hint.text)
	_world._player.stand_up()
	_world._player.position = c + Vector2(0, 175)
	_tick(tw, 0.2)


func _shower_checks() -> void:
	var tw = _tw()
	var cfg: Dictionary = _spec["thimblewick"]["shower"]
	var period := int(cfg["period_s"]) * 1000
	var cycle := 2941583
	var base := cycle * period
	var bed := int(TwGarden.shower_at(base + 160000, cfg)["bed"])
	var r: Array = cfg["beds"][bed]["rect"]
	var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	# stand in the open, away from every clover
	var spot := rect.get_center()
	for k in 200:
		if not TwGarden.sheltered(spot, tw._clovers, 40.0):
			break
		spot += Vector2(23, 17)
	_world._player.position = spot
	tw.now_override = base + 20000
	_tick(tw, 0.3)
	_check(tw.shower_now()["phase"] == "dry" and not tw._rain.visible, "most of the time, dry")
	tw.now_override = base + 146000
	_tick(tw, 0.3)
	_check(tw.shower_now()["phase"] == "shadow" and tw._rain.visible and tw._rain.shadow >= 0.0, "the can's shadow slides over %s" % cfg["beds"][bed]["name"])
	_check(_world._hint.text.contains("shadow"), "and says so: %s" % _world._hint.text)
	tw.now_override = base + 160000
	_tick(tw, 0.3)
	_check(tw.shower_now()["phase"] == "rain" and not tw._rain.drops.is_empty(), "then rain: %d drops in view" % tw._rain.drops.size())
	_check(_world._hint.text.contains("clover"), "out in it: %s" % _world._hint.text)
	_check(tw._rain.wet_at != Vector2.INF, "splashing round your feet")
	var clover: Vector2 = tw._clovers.filter(func(v: Vector2) -> bool: return rect.has_point(v))[0]
	_world._player.position = clover + Vector2(4, 6)
	_tick(tw, 0.3)
	_check(tw.is_sheltered() and _world._hint.text.contains("drums"), "under a clover leaf you keep dry: %s" % _world._hint.text)
	tw.now_override = base + 200000
	_tick(tw, 0.3)
	_check(tw.shower_now()["phase"] == "drip" and _world._hint.text.length() > 0, "then it drips: %s" % _world._hint.text)
	# somewhere else entirely: no rain drawn
	tw.now_override = base + 160000
	_world._player.position = Vector2(0, -1000) if not rect.has_point(Vector2(0, -1000)) else Vector2(0, 150)
	_tick(tw, 0.3)
	_check(not tw._rain.visible or tw._rain.drops.is_empty(), "far from the bed, no rain")
	tw.now_override = base + 20000
	_tick(tw, 0.3)


func _wish_checks() -> void:
	var tw = _tw()
	_world._player.position = Vector2(-600, 700)
	_net._dispatch("inventory", { "items": [] })
	_tick(tw, 0.3)
	_check(tw.place_action().get("verb", "") != "Blow", "no clock, no Blow")
	_net._dispatch("inventory", { "items": [{ "key": "tw_clock", "quantity": 2, "item_def_id": 1387 }] })
	_check(tw.clocks() == 2 and tw.place_action().get("verb", "") == "Blow", "with a clock, Use says Blow")
	tw.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "blow", "the hook is asked")
	_net._dispatch("w:blown", { "by": "me", "x": -600.0, "y": 700.0 })
	_tick(tw, 2.0)
	_check(tw.puffs().size() == 1 and tw._seeds.seeds.size() == 22, "the seeds lift and sail")
	_check(_world._hint.text.contains("wish"), "a wish: %s" % _world._hint.text)
	var drift := 0.0
	for s in tw._seeds.seeds:
		drift += (s["pos"] as Vector2).x + 600.0
	_check(drift / 22.0 > 20.0, "off downwind")
	_net._dispatch("w:blown", { "by": "a friend", "x": -500.0, "y": 720.0 })
	_tick(tw, 0.1)
	_check(tw.puffs().size() == 2, "a friend's wish sails past too")
	_tick(tw, 17.0)
	_check(tw.puffs().is_empty() and tw._seeds.seeds.is_empty(), "and then they're gone")


func _tick(tw, secs: float) -> void:
	var n := int(ceil(secs / 0.05))
	for _k in n:
		tw.update(0.05)


func _finish() -> bool:
	if _fails == 0:
		print("ALL THIMBLEWICK LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("THIMBLEWICK LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
