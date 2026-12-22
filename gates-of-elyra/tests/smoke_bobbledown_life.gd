extends SceneTree
## Headless smoke test for LIVING IN BOBBLEDOWN (docs/worlds/bobbledown.md): loads the real World scene from the
## fixture and checks each piece that makes the round world somewhere to come back to:
##   * none of the kit's furniture (no fire, no lamp round, no bed, no pickups): just benches to sit on, and the rock
##     sugar as the kit's daily-find payout behind sugar rain;
##   * double bubbles: your bubble and your companion's join with a shared wall, and let go with a plip;
##   * the Burbler's breathing: only the spots holding a breath (or what one became) can be touched; the breath in the
##     air is drawn near you; a tap pops the newest for everyone (a flare) and asks the server to pay; a friend's pop
##     arrives as a flare; the server's answer is shown; what it became can be read; your companion shows you where the
##     newest came down, and comes along again after;
##   * the Lullaby Stand: a tap rings a note for everyone (a flare), any flare plays it, and the lullaby played through
##     makes the Burbler sigh a big bubble out of the water;
##   * sugar rain on the rock sugar's days, the gumdrops a little taller;
##   * bubble-gazing: lying on a dreaming pillow, the bubbles come.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_bobbledown_life.gd

const BOBBLEDOWN_ID := "77777777-7777-7777-7777-777777777777"

var _world: Node
var _frames := 0
var _done := false
var _fails := 0
var _flares: Array = []
var _pops := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _done:
		return true
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(BOBBLEDOWN_ID, WorldData.load_json("res://tests/world_fixtures/bobbledown.json"))
		router.current_world = BOBBLEDOWN_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", BOBBLEDOWN_ID)
		return false
	if _frames < 8:
		return false
	_done = true
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	var own = _own()
	own.send_flare = func(id: String) -> void: _flares.append(id)
	own.send_pop = func() -> void: _pops += 1

	_kit_checks()
	_join_checks()
	_breath_checks()
	_showing_checks()
	_lullaby_checks()
	_sugar_checks()
	_gaze_checks()

	print("")
	if _fails == 0:
		print("ALL BOBBLEDOWN LIFE CHECKS PASSED")
	else:
		print("BOBBLEDOWN LIFE CHECKS FAILED: %d" % _fails)
	quit(_fails)
	return true


func _own():
	for d in _world._kit_dirs:
		if d.has_method("sugar_today"):
			return d
	return null


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


func _kit_checks() -> void:
	var own = _own()
	_check(own != null and (own.get_script() as Script).resource_path.ends_with("mechanics/worlds/bobbledown.gd"), "Bobbledown's own director is there")
	_check(_world._hangout_dir.fire_view() == null, "no gathering fire")
	_check(not _world._lamp_dir.active(), "no lamp round")
	_check(_world._interactables.filter(func(x: Dictionary) -> bool: return x.has("garden_spot")).is_empty(), "no shared bed")
	_check(_world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup")).is_empty(), "nothing lying about to gather")
	var seats: SeatLogic = PlayerView.seats
	var benches := 0
	var pillows := 0
	for i in seats.size():
		var id := String(seats.seat(i)["id"])
		if id.contains("_bench_"):
			benches += 1
		elif id.begins_with("bd_pillow_"):
			pillows += 1
	_check(benches == 8 and pillows == 3, "the candy benches are seats now, and the pillows lie you down (%d, %d)" % [benches, pillows])
	_check(ItemIcon.item_texture("bd_rock_sugar") != null, "rock sugar has its picture")
	var dd = _daily()
	var keys: Array = dd._finds.map(func(f: Dictionary) -> String: return String(f["key"]))
	_check(keys == ["rock_sugar"], "the only daily find is the sugar rain's rock sugar (%s)" % [keys])


func _join_checks() -> void:
	var own = _own()
	var me: Node2D = _world._player
	var comp: Node2D = _world._companion
	var mine := me.get_node_or_null("VisitorBubble") as VisitorBubble
	var its := comp.get_node_or_null("VisitorBubble") as VisitorBubble
	_check(mine != null and its != null and VisitorBubble.live().has(mine), "you and your companion each have a bubble")
	me.position = Vector2(300, 700)
	comp.position = Vector2(334, 700)
	own._look_for_joins()
	own._place_walls()
	_check(own.joined_count() == 1, "side by side, the two bubbles join (%d)" % own.joined_count())
	var front := me.get_node("VisitorBubbleFront") as VisitorBubble
	var walls: Array = front.joins.filter(func(j: Dictionary) -> bool: return bool(j["wall"]))
	var cwalls: Array = (comp.get_node("VisitorBubbleFront") as VisitorBubble).joins.filter(func(j: Dictionary) -> bool: return bool(j["wall"]))
	_check(mine.joins.size() == 1 and front.joins.size() == 1 and walls.size() + cwalls.size() == 1, "and one of them draws the shared wall")
	_check(mine._hidden(Vector2(mine.radius, 0)) or not mine._hidden(Vector2(-mine.radius, 0)), "the rim inside the other isn't drawn")
	for i in 20:
		own._look_for_joins()
	comp.position = Vector2(400, 700)
	own._look_for_joins()
	own._place_walls()
	_check(own.joined_count() == 0 and mine.joins.is_empty(), "apart, they let go")
	_check(own._fx.busy(), "with a little plip")


func _breath_checks() -> void:
	var own = _own()
	var b: BurblerBreath = own.breath()
	_check(b != null and b.spots.size() == 12, "the Burbler breathes, and its breaths come down in twelve places")
	own._look_at_breaths()
	var spots: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("bd_spot"))
	var open: Array = spots.filter(func(x: Dictionary) -> bool: return not bool(x.get("_taken", false)))
	var now: int = root.get_node("/root/Net").server_unix_ms()
	var lying := b.lying(now)
	_check(spots.size() == 12 and open.size() == lying.size() and open.size() >= 4, "only the spots holding a breath can be touched (%d of %d)" % [open.size(), spots.size()])
	_check(own._views.size() == lying.size(), "each is drawn (%d)" % own._views.size())
	var newest: Dictionary = spots.filter(func(x: Dictionary) -> bool: return bool(x.get("bd_newest", false)))[0]
	_check(String(newest["prompt"]) == "Pop" and String(newest["label"]) == "a breath, just settled", "the newest is still in its bubble: %s" % newest["label"])
	# the breath in the air, wherever it is right now, is drawn when you're near it
	var t := (b.index_at(now) + 1) * b.period_ms() + 80000
	var a := b.aloft(t)
	_check(not a.is_empty() and String(a["phase"]) == BurblerBreath.DRIFT, "a breath is drifting over at that time")
	# far from it: tapping the newest says to walk up
	_world._player.position = (newest["pos"] as Vector2) + Vector2(400, 0)
	_check(own.on_entry(newest) and _flares.is_empty() and _pops == 0, "from far off it says walk up: %s" % _world._hint.text)
	_world._player.position = (newest["pos"] as Vector2) + Vector2(20, 10)
	_world._companion.position = (newest["pos"] as Vector2) + Vector2(-30, 10)
	_check(own.on_entry(newest), "beside it, a tap pops it")
	_check(_flares == [newest["id"]] and _pops == 1, "for everyone near (a flare) and the server is asked to pay (%s, %d)" % [_flares, _pops])
	_check(own.is_popped(int(newest["bd_k"])) and String(newest["prompt"]) == "Examine" and String(newest["label"]).begins_with("a little "),
		"there's what it became: %s" % newest["label"])
	root.get_node("/root/Net")._dispatch("w:breath_ok", { "coins": 3, "balance": 40, "k": int(newest["bd_k"]) })
	_check(_world._hint.text.contains("3 coins"), "the server pays: %s" % _world._hint.text)
	own.on_entry(newest)
	_check(_pops == 1, "and isn't asked again today")
	# a friend's pop arrives as a flare on the newest breath's spot
	own._popped.clear()
	own._look_at_breaths()
	_check(String(newest["prompt"]) == "Pop", "(a fresh breath, for the next check)")
	var before: int = own.popped_count
	own._spot_last[int(newest["bd_spot"])] = 0.0
	_world._world_art.flare_interactable(int(newest["render_index"]))
	own.update(0.05)
	_check(own.popped_count == before + 1, "a friend's pop pops it here too")
	var older: Array = spots.filter(func(x: Dictionary) -> bool: return not bool(x.get("_taken", false)) and not bool(x.get("bd_newest", false)))
	_check(not older.is_empty() and own.on_entry(older[0]) and _world._hint.text.contains("a little while ago"), "the older ones can be read: %s" % _world._hint.text)


func _showing_checks() -> void:
	var own = _own()
	var c = _world._companion
	own._popped.clear()
	own._shown_k = own._newest - 1
	_world._player.position = (own._lying[0]["pos"] as Vector2) + Vector2(60, 40)
	own._companion_shows_breath()
	_check(c._point_t > 0.0, "your companion shows you where the newest has come down")
	for i in 40:
		c._decay_animation(0.1)
	_check(c._point_t == 0.0, "and a moment later it's free to come along with you")


func _lullaby_checks() -> void:
	var own = _own()
	_flares.clear()
	var notes: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("bd_note"))
	_check(notes.size() == 7, "seven note-bubbles on the Lullaby Stand (%d)" % notes.size())
	var by_note := {}
	for e in notes:
		by_note[int(e["bd_note"])] = e
	_world._player.position = own._stand_at + Vector2(0, 40)
	own.update(0.1)
	_check(own.on_entry(by_note[2]) and _flares == ["bd_note_2"], "a tap rings a note for everyone (%s)" % [_flares])
	var heard: AudioStreamPlayer2D = own._rings.filter(func(r: Dictionary) -> bool: return r["id"] == "bd_note_2")[0]["player"]
	own.update(0.1)
	_check(heard.stream != null and heard.playing, "and it sounds")
	_check(not own.on_entry({ "id": "green_sign" }), "other things are left to the rest of the world")
	# A friend's ring arrives as a flare: it sounds just the same.
	var r6: Dictionary = own._rings.filter(func(r: Dictionary) -> bool: return r["id"] == "bd_note_6")[0]
	_world._world_art.flare_interactable(int(r6["ri"]))
	own.update(0.1)
	_check((r6["player"] as AudioStreamPlayer2D).playing, "a friend's ring sounds here too")
	# The lullaby, played through (r6 just counted as its first note). A second goes by between notes, so their
	# lights have faded by the time each is rung again (no frames run here, so fade them by hand).
	var before: int = own.sung_count
	for r in own._rings:
		(_world._world_art._interactables[int(r["ri"])] as Dictionary)["flare"] = 0.0
		r["last"] = 0.0
	for n in [5, 4, 3, 2, 1, 0]:
		own.on_entry(by_note[n])
		own.update(0.4)
	_check(own.sung_count == before + 1, "the lullaby played through (%d)" % own.sung_count)
	_check(own._fx.has_big_bubble(), "and the Burbler sighs a big bubble out of the water")
	_check(_world._hint.text.contains("Burbler"), "with its line: %s" % _world._hint.text)
	_check(own._sigh_at.distance_to(own._stand_at) < 240.0, "in view of the stand")


func _sugar_checks() -> void:
	var own = _own()
	var dd = _daily()
	var rule: Dictionary = dd._finds[0]["rule"]
	var today: int = DayClock.day_of(root.get_node("/root/Net").server_unix_ms())
	var agree := true
	var days := 0
	for d in range(today, today + 90):
		var on: bool = own.sugar_today(d)
		days += 1 if on else 0
		if on != (not DayClock.pick(d, 8, rule).is_empty()):
			agree = false
	_check(agree and days >= 6 and days <= 14, "sugar rain falls on the rock sugar's days, now and then (%d in 90)" % days)
	_check(own._gumdrops.size() > 20, "the gumdrops are found (%d)" % own._gumdrops.size())
	own.set_sugar(true)
	_check(own.is_sugar() and (own._gumdrops[0] as Node2D).scale.y > 1.0, "on a sugar day the gumdrops grow a little")
	_check(own._fx.busy(), "and the sugar falls")
	own.set_sugar(false)
	_check((own._gumdrops[0] as Node2D).scale == Vector2.ONE, "and settle back after")


func _gaze_checks() -> void:
	var own = _own()
	var seats: SeatLogic = PlayerView.seats
	var pillow := -1
	for i in seats.size():
		if String(seats.seat(i)["id"]) == "bd_pillow_1":
			pillow = i
	_check(pillow >= 0, "the dreaming pillows are seats")
	_world._seat_dir.sit_on(pillow)
	for i in 40:
		own.update(0.25)
	_check(own.gaze_level() > 0.5, "lying on a pillow, bubble-gazing comes on (%.2f)" % own.gaze_level())
	_check(own._fx.gaze_count() > 0, "and bubbles drift over (%d)" % own._fx.gaze_count())
	_world._player.stand_up()
	for i in 40:
		own.update(0.25)
	_check(own.gaze_level() < 0.05, "up again, it fades (%.2f)" % own.gaze_level())


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
