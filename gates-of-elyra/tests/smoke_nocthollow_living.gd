extends SceneTree
## Headless smoke test for LIVING IN NOCTHOLLOW (docs/worlds/nocthollow.md): the world kit's pieces switched on from
## Nocthollow's spec, and the world's own director (mechanics/worlds/nocthollow.gd). Loads the real World scene from the
## fixture and checks:
##   * the Starfall circle: the fire re-skinned as starfire (no smoke, its own node), its six tuffets, burning brighter
##     with someone sat round it; the gestures; the singing crystals;
##   * the waylights: every one a lamp, by the world's name and word ("Wake");
##   * things to gather (the planet's own items) and the star-bed that takes any two of them;
##   * today's star-mote: one of its spots, the same as the server's rule, Use says Take, a claim is sent and paid;
##   * the Mere's bright nights: the mere-drop's spots come only on a bright night, the lily-lights blaze when it is;
##   * lying back on the Rise: the far night comes down, and a star falls toward today's star-mote, named by its way;
##   * a companion brushing a lumen-bloom lights it;
##   * the secret (stillness by the Mere) is still there, and the Mere's bench is a seat.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_nocthollow_living.gd

const NOCTHOLLOW_ID := "66666666-6666-6666-6666-666666666666"
const FIXTURE := "res://tests/world_fixtures/nocthollow.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _claims: Array = []
var _lily := -1


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(NOCTHOLLOW_ID, WorldData.load_json(FIXTURE))
		router.current_world = NOCTHOLLOW_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", NOCTHOLLOW_ID)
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
			_circle_checks()
			_gather_checks()
			_secret_checks()
		4:
			_circle_warm_checks()
			_mote_checks()
		6:
			_mote_answer_checks()
			_bright_checks()
		12:
			_bright_lit_checks()
			_brush_checks()
			_far_night_checks()
		14:
			_far_night_star_checks()
			return _finish()
	return false


func _own():
	for d in _world._kit_dirs:
		if (d.get_script() as Script).resource_path.ends_with("mechanics/worlds/nocthollow.gd"):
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


func _circle_checks() -> void:
	var hd = _world._hangout_dir
	var fv: FireView = hd.fire_view()
	_check(fv != null and fv.name == "NhStarfire", "the Starfall burns, by its own name")
	_check(fv != null and not fv._smoke_on and fv._sparks_on and fv._flames_on, "starfire: flames and rising sparks, no smoke")
	_check(hd.fire_seats().size() == 6, "six tuffets round it (%d)" % hd.fire_seats().size())
	_check(hd._gestures == ["wave", "yawn", "hum"], "wave, yawn and hum while seated")
	var cv: ChimesView = hd.chimes_view()
	_check(cv != null and cv.METAL.is_equal_approx(Color(0.72, 0.96, 1.0)), "the singing crystals take the planet's look")
	var ch: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("chime"))
	_check(ch.size() == 5 and String(ch[0]["label"]) == "the singing crystals", "five crystals, by their name")
	var i := _seat("nh_star_seat_3")
	_check(i >= 0, "a tuffet is a seat")
	_world._seat_dir.sit_on(i)
	hd.fire()._cfg["rise_seconds"] = 0.05


func _circle_warm_checks() -> void:
	var hd = _world._hangout_dir
	_check(_world._player.is_sitting(), "sat on a tuffet")
	for k in 3:
		hd._acc = 1.0
		hd.update(0.0)
	_check(hd.fire().warmth > 0.4, "the star burns brighter with someone sat by it (%.2f)" % hd.fire().warmth)
	_check(_world._hint.text.contains("fallen star"), "and says so, once: %s" % _world._hint.text)
	_world._player.stand_up()


func _lamp_checks() -> void:
	var ld = _world._lamp_dir
	_check(ld.active() and ld.lamp_round().size() >= 20, "the waylights are lamps (%d)" % ld.lamp_round().size())
	var e: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp"))
	_check(not e.is_empty() and String(e[0]["label"]) == "a waylight", "each on the examine list, as a waylight")
	_world._player.position = (e[0]["pos"] as Vector2) + Vector2(0, 18)
	ld._ask(true)
	var a: Dictionary = ld.place_action()
	_check(String(a.get("verb", "")) == "Wake", "beside one, Use says Wake: %s" % [a])


func _gather_checks() -> void:
	var moss: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("nh_starmoss"))
	_check(moss.size() == 12 and String(moss[0]["label"]) == "a tuft of starmoss", "starmoss to gather (%d)" % moss.size())
	var all: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("nh_"))
	_check(all.size() == 32, "starmoss, glowspores and crystal slivers (%d)" % all.size())
	_check(_world._garden_dir._seed_keys == ["nh_starmoss", "nh_glowspore", "nh_crystal_sliver"], "the star-bed takes any of the three")
	var bed: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("garden_spot"))
	_check(bed.size() == 9 and String(bed[0]["label"]) == "the star-bed", "nine spots in the star-bed")
	_net._dispatch("inventory", { "items": [
		{ "item_def_id": 1260, "name": "Starmoss", "category": "material", "key": "nh_starmoss", "quantity": 1 },
		{ "item_def_id": 1262, "name": "Crystal Sliver", "category": "material", "key": "nh_crystal_sliver", "quantity": 1 }] })
	_check(_world._garden_dir._herbs == 2, "one of each counts as two (%d)" % _world._garden_dir._herbs)


func _secret_checks() -> void:
	_check(_seat("nh_mere_bench") >= 0, "the Mere's bench is a seat now")
	var secret: Dictionary = _world._world_data.get("secret", {})
	_check(String((secret.get("reveal", {}) as Dictionary).get("type", "")) == "stillness", "the secret is still stillness by the Mere")


func _mote_checks() -> void:
	var dd = _daily()
	dd.send_claim = func(key: String, spot: int) -> void: _claims.append([key, spot])
	var today := DayClock.day_of(_net.server_unix_ms())
	var spots: Array = ((_world._world_data["hangout"] as Dictionary)["daily_finds"] as Array)[0]["spots"]
	var want: Array = DayClock.pick(today, spots.size(), { "mode": "shuffle", "per_day": 1, "salt": 31 })
	var motes: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "star_mote")
	_check(motes.size() == 1 and int(motes[0]["spot"]) == int(want[0]), "today's star-mote, where the server says (%s)" % [motes])
	_check(motes.size() == 1 and bool(motes[0]["shown"]), "it shows from afar: a gold glint in the dark")
	_check(_own().mote_today() == WorldData.to_vec2(spots[int(want[0])]), "the director knows where it lies")
	var at: Vector2 = motes[0]["pos"]
	_world._player.position = at + Vector2(0, 20)
	dd._asked_at = Vector2.INF
	dd._acc = 1.0
	dd.update(0.0)
	_check(String(dd.place_action().get("verb", "")) == "Take", "beside it, Use says Take")
	dd.place_use()
	_check(_claims == [["star_mote", int(want[0])]], "Use sends the claim (%s)" % [_claims])


func _mote_answer_checks() -> void:
	var spot := int(_claims[0][1]) if not _claims.is_empty() else 0
	_net._dispatch("daily_find_ok", { "key": "star_mote", "spot": spot, "coins": 3, "item": "nh_stardust", "count": 1, "balance": 9 })
	_check(_world._hint.text.contains("3 coins and a pinch of stardust"), "it pays a little: %s" % _world._hint.text)


func _bright_checks() -> void:
	var own = _own()
	var dd = _daily()
	var today := DayClock.day_of(_net.server_unix_ms())
	var bright := NhSky.bright(today, { "occasional": { "every": 6, "salt": 17 }, "mode": "rotate", "per_day": 1 })
	var drops: Array = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "mere_drop")
	_check(own.is_bright() == bright, "tonight is bright exactly when the rule says (%s)" % bright)
	_check(drops.size() == (1 if bright else 0), "the mere-drop is out only on a bright night (%d)" % drops.size())
	_check(drops.is_empty() or not bool(drops[0]["shown"]), "and waits to be found together")
	_check(own.lilies().size() == 10, "the Mere's ten lily-lights (%d)" % own.lilies().size())
	_lily = int(own.lilies()[0])
	own.set_bright(true)
	_world._player.position = Vector2(0, -260)
	own._said_bright = false
	own._seen_acc = 2.0


func _bright_lit_checks() -> void:
	var own = _own()
	var it: Dictionary = _world._world_art._interactables[_lily]
	_check(float(it.get("warm_to", 0.0)) == 1.0 and _world._world_art.prop_warmth(_lily) > 0.0, "on a bright night the lily-lights blaze (%.2f, rising)" % _world._world_art.prop_warmth(_lily))
	_check(_world._hint.text.contains("brighter tonight"), "noticed once, quietly: %s" % _world._hint.text)
	own.set_bright(false)


func _brush_checks() -> void:
	var own = _own()
	var props: Array = _world._world_data["props"]
	var ri := -1
	for i in props.size():
		if String(props[i]["type"]) == "lumen_bloom" and bool(props[i].get("flare", false)):
			ri = i
			break
	var p := WorldData.to_vec2(props[ri]["position"])
	_world._world_art._interactables[ri]["flare"] = 0.0
	_world._companion.position = p + Vector2(3, 0)
	own._acc = 1.0
	own.update(0.0)
	_check(float(_world._world_art._interactables[ri]["flare"]) > 0.9, "a companion trotting past a lumen-bloom lights it")
	_world._world_art._interactables[ri]["flare"] = 0.0
	own._acc = 1.0
	own.update(0.0)
	_check(float(_world._world_art._interactables[ri]["flare"]) < 0.1, "...and not again while it rests")


func _far_night_checks() -> void:
	var i := _seat("nh_rise_bed_1")
	_check(i >= 0 and String(PlayerView.seats.seat(i)["pose"]) == "lie", "the Rise's moss beds lie you down")
	_check(_world._night_dir.active(), "the far night is on (Deep Night's timing)")
	_world._seat_dir.sit_on(i)
	var nd = _world._night_dir
	nd.night()._raw = 1.0
	nd.night()._hold = 45.0
	nd.update(0.01)
	_check(_world.deep_night_level() > 0.9, "lying back, your sky comes down close (%.2f)" % _world.deep_night_level())
	var own = _own()
	own._star_wait = 0.0
	own.update(0.05)


func _far_night_star_checks() -> void:
	var own = _own()
	_check(own.stars_seen() >= 1, "a star falls")
	_check(_world._scenery.get_node_or_null("NhFallingStar") != null, "drawn across the sky")
	var mote: Variant = own.mote_today()
	var way := NhSky.compass(_world._player.position, mote) if mote != null else ""
	_check(way != "" and _world._hint.text.contains(way), "the first falls toward today's star-mote: %s" % _world._hint.text)


func _finish() -> bool:
	if _fails == 0:
		print("ALL NOCTHOLLOW LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("NOCTHOLLOW LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
