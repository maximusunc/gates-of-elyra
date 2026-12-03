extends SceneTree
## Headless smoke test for LIVING IN HOLLOWSONG (docs/worlds/hollowsong.md): the world kit's pieces switched on from
## Hollowsong's spec, and the world's own director (mechanics/worlds/hollowsong.gd). Loads the real World scene from the
## fixture and checks:
##   * the Choir: the Sounding Stone (the fire re-skinned: no flames, no smoke), its six ledges, warmer with someone
##     sat there; wave, yawn, hum; a hum comes back off the walls and the canyon remembers it;
##   * the wind-harps: seven lamps by the world's word ("Pluck"); one waking shimmers its strings and is heard; all seven
##     at once and the canyon sings (once), your companion singing along;
##   * things to gather and the cairn field: Use says "Stack" with two of them;
##   * what the canyon kept: today's spot is the server's rule, hidden until you come near, and a call near it is
##     answered from the ground, with the way named;
##   * the Long Echo: a sound comes back a second time;
##   * the sunset slabs: lying back, your dusk comes down and the canyon gives you back your day;
##   * the swifts are up, and the secret is still the echo cave.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_hollowsong_living.gd

const HOLLOWSONG_ID := "dddddddd-dddd-dddd-dddd-dddddddddddd"
const FIXTURE := "res://tests/world_fixtures/hollowsong.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _ripples_before := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(HOLLOWSONG_ID, WorldData.load_json(FIXTURE))
		router.current_world = HOLLOWSONG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", HOLLOWSONG_ID)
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
			_harp_checks()
			_gather_checks()
			_secret_checks()
			_choir_checks()
		4:
			_choir_warm_checks()
		5:
			_chord_checks()
		7:
			_kept_checks()
		8:
			_kept_answer_checks()
			_long_echo_checks()
		10:
			_long_echo_after_checks()
			_slab_checks()
		12:
			_slab_after_checks()
			return _finish()
	return false


func _own():
	for d in _world._kit_dirs:
		if (d.get_script() as Script).resource_path.ends_with("mechanics/worlds/hollowsong.gd"):
			return d
	return null


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


func _seat(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	return -1


func _kit_checks() -> void:
	_check(_own() != null, "the world's own director is found by its name")
	_check(_daily() != null and _daily().active(), "the kit's daily finds are on")
	_check(_own().swifts_view() != null, "swifts wheel over the cliffs")


func _choir_checks() -> void:
	var hd = _world._hangout_dir
	var fv: FireView = hd.fire_view()
	_check(fv != null and fv.name == "HsSoundingStone", "the Sounding Stone glows, by its own name")
	_check(fv != null and not fv._smoke_on and not fv._flames_on, "no flames and no smoke: only the light in its bowl")
	_check(hd.fire_seats().size() == 6, "six ledges round it (%d)" % hd.fire_seats().size())
	_check(hd._gestures == ["wave", "yawn", "hum"], "wave, yawn and hum while seated")
	var i := _seat("hs_choir_ledge_2")
	_check(i >= 0, "a ledge is a seat")
	_world._seat_dir.sit_on(i)
	hd.fire()._cfg["rise_seconds"] = 0.05


func _choir_warm_checks() -> void:
	var hd = _world._hangout_dir
	_check(_world._player.is_sitting(), "sat on a ledge")
	for k in 3:
		hd._acc = 1.0
		hd.update(0.0)
	_check(hd.fire().warmth > 0.4, "the stone glows warmer with someone sat by it (%.2f)" % hd.fire().warmth)
	_check(_world._hint.text.contains("Choir"), "and says so, once: %s" % _world._hint.text)
	var own = _own()
	var n: int = own.ripples().active_count()
	var v: int = own.voices().size()
	own._on_own_gesture("hum")
	_check(own.ripples().active_count() > n, "a hum on the ledges comes back off the walls")
	_check(own.voices().size() == v + 1 and String(own.voices().back()["kind"]) == "hum", "and the canyon remembers it")
	_world._player.stand_up()


func _harp_checks() -> void:
	var ld = _world._lamp_dir
	var own = _own()
	_check(ld.active() and ld.lamp_round().size() == 7, "the seven wind-harps are lamps (%d)" % ld.lamp_round().size())
	_check(own.harp_ids().size() == 7 and own.harp_ids()[0] == "hs_harp_0", "the director knows them, west to east")
	var e: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp"))
	_check(not e.is_empty() and String(e[0]["label"]) == "a wind-harp", "each on the examine list, as a wind-harp")
	_world._player.position = (e[0]["pos"] as Vector2) + Vector2(0, 18)
	ld._ask(true)
	var a: Dictionary = ld.place_action()
	_check(String(a.get("verb", "")) == "Pluck", "beside one, Use says Pluck: %s" % [a])
	# one wakes (the server's lamp_lit, which everyone gets)
	var v: int = own.voices().size()
	_net._dispatch("lamp_lit", { "id": "hs_harp_0", "left_ms": 480000, "by": "someone" })
	_check(bool(own.strings_view().warm[0]), "its strings shimmer while it sings")
	_check(own.voices().size() == v + 1, "and the canyon heard it")
	_check(not own.singing(), "one harp is not the chord")


func _chord_checks() -> void:
	var own = _own()
	for i in 7:
		_net._dispatch("lamp_lit", { "id": "hs_harp_%d" % i, "left_ms": 480000, "by": "someone" })
	_check(own.singing() and own.chords() == 1, "all seven singing: the canyon sings (%d)" % own.chords())
	_check(_world._hint.text.contains("one long chord"), "and says so: %s" % _world._hint.text)
	_net._dispatch("lamp_lit", { "id": "hs_harp_3", "left_ms": 480000, "by": "someone" })
	_check(own.chords() == 1, "a top-up while they all sing is not a second chord")
	own.update(1.3)
	_check(own._sing_t > 0.0, "your companion lifts its head and sings along")


func _gather_checks() -> void:
	var stones: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("hs_flat_stone"))
	_check(stones.size() == 12 and String(stones[0]["label"]) == "a flat red stone", "flat stones along the riverbed (%d)" % stones.size())
	var all: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("hs_"))
	_check(all.size() == 30, "stones, feathers and sage (%d)" % all.size())
	var gd = _world._garden_dir
	_check(gd._seed_keys == ["hs_flat_stone", "hs_wren_feather", "hs_sage"], "the cairn field takes any of the three")
	var bed: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("garden_spot"))
	_check(bed.size() == 9 and String(bed[0]["label"]) == "the cairn field", "nine places in the cairn field")
	_net._dispatch("inventory", { "items": [
		{ "item_def_id": 1160, "name": "Flat Stone", "category": "material", "key": "hs_flat_stone", "quantity": 1 },
		{ "item_def_id": 1161, "name": "Wren Feather", "category": "material", "key": "hs_wren_feather", "quantity": 1 }] })
	_world._player.position = (bed[0]["pos"] as Vector2) + Vector2(0, 6)
	gd._ask(true)
	var a: Dictionary = gd.place_action()
	_check(String(a.get("verb", "")) == "Stack", "by a free place with two things, Use says Stack: %s" % [a])


func _secret_checks() -> void:
	var secret: Dictionary = _world._world_data.get("secret", {})
	_check(String((secret.get("reveal", {}) as Dictionary).get("type", "")) == "echo", "the secret is still the echo cave")
	_check(_seat("hs_sunset_slab_1") >= 0 and String(PlayerView.seats.seat(_seat("hs_sunset_slab_1"))["pose"]) == "lie", "the sunset slabs lie you down")


func _kept_checks() -> void:
	var dd = _daily()
	var own = _own()
	var today := DayClock.day_of(_net.server_unix_ms())
	var spots: Array = ((_world._world_data["hangout"] as Dictionary)["daily_finds"] as Array)[0]["spots"]
	var want: Array = DayClock.pick(today, spots.size(), { "mode": "shuffle", "per_day": 1, "salt": 23 })
	var kept: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "hs_kept")
	_check(kept.size() == 1 and int(kept[0]["spot"]) == int(want[0]), "today's kept pebble, where the server says (%s)" % [kept])
	_check(kept.size() == 1 and not bool(kept[0]["shown"]), "hidden until you come near")
	var at: Vector2 = WorldData.to_vec2(spots[int(want[0])])
	_check(own.kept_today() == at, "the director knows where it lies")
	_world._player.position = at + Vector2(-300, 0)
	own.set_long_echo(false)
	own.hear(at + Vector2(-300, 0), "hum")
	own.update(3.0)


func _kept_answer_checks() -> void:
	var own = _own()
	_check(own.answers() == 1, "a call near it is answered from the ground (%d)" % own.answers())
	_check(_world._scenery.get_node_or_null("HsKeptAnswer") != null, "a small bright ring where it lies")
	_check(_world._hint.text.contains("east"), "and the way is named: %s" % _world._hint.text)
	own.hear(_world._player.position + Vector2(-3000, 0), "hum")
	own.update(5.0)
	_check(own.answers() == 1, "a call far off isn't")


func _long_echo_checks() -> void:
	var own = _own()
	own.set_long_echo(true)
	_world._player.position = Vector2(360, -260)
	own.hear(Vector2(360, -260), "hum")
	_ripples_before = own.ripples().active_count()
	own.update(2.0)


func _long_echo_after_checks() -> void:
	var own = _own()
	_check(own.ripples().active_count() > _ripples_before, "on a Long Echo day everything comes back twice")
	_check(_world._hint.text.contains("twice"), "noticed once, quietly: %s" % _world._hint.text)
	own.set_long_echo(false)


func _slab_checks() -> void:
	var i := _seat("hs_sunset_slab_1")
	_check(_world._night_dir.active(), "the sunset's dusk is on (Deep Night's timing)")
	_world._seat_dir.sit_on(i)
	var nd = _world._night_dir
	nd.night()._raw = 1.0
	nd.night()._hold = 40.0
	nd.update(0.01)
	_check(_world.deep_night_level() > 0.9, "lying back, your dusk comes down (%.2f)" % _world.deep_night_level())
	var own = _own()
	own.update(0.01)
	own._recall_wait = 0.0
	own.update(0.05)


func _slab_after_checks() -> void:
	var own = _own()
	_check(own.recalled() >= 1, "the canyon gives back a voice (%d)" % own.recalled())
	_check(_world._hint.text.contains("giving back your day"), "and says so: %s" % _world._hint.text)


func _finish() -> bool:
	if _fails == 0:
		print("ALL HOLLOWSONG LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("HOLLOWSONG LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
