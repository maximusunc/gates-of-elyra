extends SceneTree
## Headless smoke test for LIVING IN BOBBLEDOWN (docs/worlds/bobbledown.md): loads the real World scene from the
## fixture and checks each piece that makes the round world somewhere to come back to:
##   * the Warmbreath on the Shore Lawn (the kit's fire, re-skinned) with its five cloud cushions;
##   * the bubble-lamps (the kit's Lamp Round: "Blow");
##   * the Breathing Bed (the kit's garden) seeded with fizz-pearls and puff-fluff, which lie about to pick up;
##   * the stray breath and the rock sugar (the kit's daily finds; rock sugar only on an occasional day);
##   * the Lullaby Stand: a tap rings a note for everyone (a flare), any flare plays it, and the lullaby played through
##     sends up the Warmbreath's big bubble;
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

	_kit_checks()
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
	var fv: FireView = _world._hangout_dir.fire_view()
	_check(fv != null and fv.name == "Warmbreath", "the Warmbreath is there, by its own name")
	_check(fv != null and not fv._smoke_on, "it breathes, it doesn't smoke")
	var seats: SeatLogic = PlayerView.seats
	var cushions := 0
	for i in seats.size():
		if String(seats.seat(i)["id"]).begins_with("bd_warm_seat_"):
			cushions += 1
	_check(cushions == 5, "five cloud cushions round it (%d)" % cushions)
	var ld = _world._lamp_dir
	var bubble_lamps: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp") and String(x["id"]).begins_with("bd_lamp_"))
	_check(ld.active() and bubble_lamps.size() == 16, "sixteen bubble-lamps along the paths (%d)" % bubble_lamps.size())
	_world._player.position = Vector2(80, 420)
	ld._ask(true)
	_check(String(ld.place_action().get("verb", "")) == "Blow", "beside one, Use says Blow: %s" % [ld.place_action()])
	_check(_world._garden_dir._seed_keys == ["bd_fizz_pearl", "bd_puff_fluff"], "the Breathing Bed takes fizz-pearls and puff-fluff (%s)" % [_world._garden_dir._seed_keys])
	var bed: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("garden_spot"))
	_check(bed.size() == 7, "seven spots in the bed (%d)" % bed.size())
	var pearls: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("bd_fizz_pearl"))
	var fluff: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("bd_puff_fluff"))
	_check(pearls.size() == 12 and fluff.size() == 14, "fizz-pearls and puff-fluff lie about (%d, %d)" % [pearls.size(), fluff.size()])
	for k in ["bd_fizz_pearl", "bd_puff_fluff", "bd_rock_sugar"]:
		_check(ItemIcon.item_texture(k) != null, "%s has its picture" % k)
	var dd = _daily()
	var keys := {}
	for f in dd._finds:
		keys[String(f["key"])] = f
	_check(keys.has("stray_breath") and keys.has("rock_sugar"), "the stray breath and the rock sugar are daily finds")
	var today: int = DayClock.day_of(root.get_node("/root/Net").server_unix_ms())
	var strays: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "stray_breath")
	_check(strays.size() == 2, "two stray breaths a day (%d)" % strays.size())
	var sugar_days := 0
	for d in range(today, today + 90):
		if not DayClock.pick(d, 8, keys["rock_sugar"]["rule"]).is_empty():
			sugar_days += 1
	_check(sugar_days >= 6 and sugar_days <= 14, "rock sugar only on an occasional day (%d in 90)" % sugar_days)


func _lullaby_checks() -> void:
	var own = _own()
	own.send_flare = func(id: String) -> void: _flares.append(id)
	var notes: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("bd_note"))
	_check(notes.size() == 7, "seven note-bubbles on the Lullaby Stand (%d)" % notes.size())
	var by_note := {}
	for e in notes:
		by_note[int(e["bd_note"])] = e
	_world._player.position = Vector2(-60, 360)
	own.update(0.1)
	_check(own.on_entry(by_note[2]) and _flares == ["bd_note_2"], "a tap rings a note for everyone (%s)" % [_flares])
	var heard: AudioStreamPlayer2D = own._rings.filter(func(r: Dictionary) -> bool: return r["id"] == "bd_note_2")[0]["player"]
	own.update(0.1)
	_check(heard.stream != null and heard.playing, "and it sounds")
	_check(not own.on_entry({ "id": "bd_lamp_0" }), "other things are left to the kit")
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
	_check(own._fx.has_big_bubble(), "and the Warmbreath lets go its big bubble")
	_check(_world._hint.text.contains("Burbler"), "with its line: %s" % _world._hint.text)


func _sugar_checks() -> void:
	var own = _own()
	var dd = _daily()
	var rule: Dictionary = {}
	for f in dd._finds:
		if f["key"] == "rock_sugar":
			rule = f["rule"]
	var today: int = DayClock.day_of(root.get_node("/root/Net").server_unix_ms())
	var agree := true
	for d in range(today, today + 60):
		if own.sugar_today(d) != (not DayClock.pick(d, 8, rule).is_empty()):
			agree = false
	_check(agree, "sugar rain falls on the rock sugar's days")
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
