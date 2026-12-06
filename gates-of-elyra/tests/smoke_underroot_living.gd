extends SceneTree
## Headless smoke test for LIVING IN UNDERROOT (docs/worlds/underroot.md). Loads the real World scene from the fixture
## and checks each piece:
##   * the world's own director, found by its name, the items and their pictures, pebbles to pick up;
##   * the Lantern Room: five blankets to sit on, gestures with a hum; sitting there brings the glow-worms out over the
##     dark (a quad on the veil's layer), your companion's light dims, a hum swells them, and they go back in after;
##   * the small folk: ten doors, today's window lit (the daily find's spot), a pocket in the dark round it, your
##     companion pointing toward it from afar; a Lamplight night lights every window;
##   * cairns on Cairn Row: the kit's bed takes pebbles, Use says "Stack", an open cairn thins the dark;
##   * way-marks: the bubble says "Follow", and a tap sends your companion leading you there;
##   * the root-heart secret (smoke_underroot covers it) is untouched.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_underroot_living.gd

const ID := "cccccccc-cccc-cccc-cccc-cccccccccccc"
const FIXTURE := "res://tests/world_fixtures/underroot.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(ID, _spec)
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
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
			_director_checks()
			_room_start()
		40:
			_room_checks()
			_door_checks()
		41:
			_cairn_checks()
			_mark_checks()
		60:
			_lead_checks()
			return _finish()
	return false


func _own():
	for d in _world._kit_dirs:
		if d.has_method("follow_mark"):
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


func _director_checks() -> void:
	var own = _own()
	_check(own != null and (own.get_script() as Script).resource_path.ends_with("mechanics/worlds/underroot.gd"), "the world's own director is found by its name")
	_check(ItemIcon.item_texture("ur_pebble") != null and ItemIcon.item_texture("ur_seed_cake") != null
		and ItemIcon.item_texture("ur_thimble_lantern") != null, "the three items have their pictures")
	var pebbles: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("ur_pebble"))
	_check(pebbles.size() == 16 and String(pebbles[0]["label"]) == "a smooth cave pebble", "sixteen pebbles to pick up (%d)" % pebbles.size())
	_check(_spec["hangout"]["gestures"] == ["wave", "yawn", "hum"], "gestures to make while you sit")


func _room_start() -> void:
	var seats := 0
	for k in 5:
		if _seat("ur_lantern_seat_%d" % k) >= 0:
			seats += 1
	_check(seats == 5, "five blankets in the Lantern Room (%d)" % seats)
	var own = _own()
	_check(own.glow_level() == 0.0 and own.worms() == null, "nobody sitting: no glow-worms")
	var i := _seat("ur_lantern_seat_2")
	var s: Dictionary = PlayerView.seats.seat(i)
	_world._player.position = (s["at"] as Vector2)
	_world._companion.position = (s["at"] as Vector2) + Vector2(20, 10)
	_world._seat_dir.sit_on(i)


func _room_checks() -> void:
	var own = _own()
	own.look_round()
	_check(_world._player.is_sitting() and own.sitters() == 1, "sat on a blanket: one sitter (%d)" % own.sitters())
	for k in 40:
		own.update(0.5)
	_check(own.glow_level() > 0.4, "the glow-worms come out (%.2f)" % own.glow_level())
	var w = own.worms()
	_check(w != null and w.visible and w.get_parent() is MistVeil, "drawn over the dark, on the veil's layer")
	var veil: MistVeil = _world.get_node_or_null("MistVeil")
	_check(veil != null and veil._companion_radius < 60.0, "your companion's light is down while you sit (%.0f)" % (veil._companion_radius if veil != null else -1.0))
	var before: float = w.level()
	own._on_local_gesture("hum")
	own.update(0.1)
	_check(w.level() > before, "a hum makes them swell")
	_world._player.stand_up()
	for k in 20:
		own.update(0.5)
	own.look_round()
	_check(own.sitters() == 0 and own.glow_level() < 0.45, "standing up, they go back in, slowly (%.2f)" % own.glow_level())


func _door_checks() -> void:
	var own = _own()
	own.set_lamplight(0)
	var doors: Array = _spec["ur_life"]["doors"]
	_check(doors.size() == 10, "ten small folk's doors")
	var t: int = own.today_door()
	var lit := 0
	for i in doors.size():
		if own.window_lit(i):
			lit += 1
	_check(t >= 0 and own.window_lit(t) and lit == 1, "one of them is home today, its window lit (%d, %d lit)" % [t, lit])
	var cakes: Array = _daily().live().filter(func(l: Dictionary) -> bool: return l["key"] == "small_folk")
	_check(cakes.size() == 1 and int(cakes[0]["spot"]) == t, "its seed-cake is today's daily find")
	var win: Vector2 = WorldData.to_vec2(doors[t]["pos"]) + WorldData.to_vec2(_spec["ur_life"]["window"])
	_world._player.position = win + Vector2(0, 240)
	_world._companion.position = win + Vector2(20, 250)
	own.look_round()
	_check(own.pockets().any(func(p: Dictionary) -> bool: return (p["pos"] as Vector2).distance_to(win) < 1.0), "the lit window is a pocket in the dark")
	own._update_sense(0.1)
	_check(own._pointing, "your companion senses it through the roots and points")
	_world._player.position = win + Vector2(0, 60)
	own._update_sense(0.1)
	_check(not own._pointing, "and stops pointing once you're there")
	own.set_lamplight(1)
	var all := true
	for i in doors.size():
		all = all and own.window_lit(i)
	_check(all, "a Lamplight night: every window lit")
	own.set_lamplight(0)
	var free_day := -1
	for day in range(20700, 20720):
		if UrAlmanac.lamplight(day, _spec["ur_life"]["lamplight"]):
			free_day = day
	_check(free_day >= 0 and not DayClock.pick(free_day, 10, _spec["hangout"]["daily_finds"][1]["rule"]).is_empty(), "the lanterns come out on the Lamplight days")


func _cairn_checks() -> void:
	var own = _own()
	var gd = _world._garden_dir
	_check(gd.active() and gd.garden().size() == 9, "nine flat stones on Cairn Row")
	_net._dispatch("inventory", { "items": [{ "item_def_id": 1400, "name": "Cave Pebble", "category": "material", "key": "ur_pebble", "quantity": 2 }] })
	_check(gd.herbs() == 2, "two pebbles make a cairn (%d)" % gd.herbs())
	var at: Vector2 = gd.garden().position_of(4)
	_world._player.position = at + Vector2(0, 14)
	gd._ask(true)
	var a: Dictionary = own.place_action()
	_check(String(a.get("verb", "")) == "Stack", "Use by a free flat stone says Stack")
	var now: int = _net.server_unix_ms()
	var h := 3600000
	_net._dispatch("garden", { "full": true, "plots": [{ "spot": 4, "kind": "slate", "at": now - 2 * h, "by": "x", "name": "Mossy Wren" }],
		"grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })
	gd.update(1.1)
	own.look_round()
	_check(gd.view().glowing(4), "a glow-worm has come to live on the cairn")
	_check(own.pockets().any(func(p: Dictionary) -> bool: return (p["pos"] as Vector2).distance_to(at + Vector2(0, -16)) < 1.0), "and it thins the dark round it")


func _mark_checks() -> void:
	var marks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return String(x["id"]).begins_with("ur_waymark_"))
	_check(marks.size() >= 12, "way-marks at the turnings (%d)" % marks.size())
	_check(marks.all(func(x: Dictionary) -> bool: return String(x.get("prompt", "")) == "Follow"), "the bubble says Follow")
	var to_cairns: Array = marks.filter(func(x: Dictionary) -> bool: return String(x["label"]) == "a way-mark to Cairn Row")
	var m: Dictionary = to_cairns[0]
	_world._player.position = m["pos"] + Vector2(0, 20)
	_world._companion.position = m["pos"] + Vector2(20, 20)
	var own = _own()
	_check(own.on_entry(m), "a tap on one is the director's")
	_check(own.lead() != null and own.lead().is_leading() and own.lead_dest() == "cairns", "your companion leads you toward Cairn Row")


func _lead_checks() -> void:
	var own = _own()
	_check(own.lead() != null and _world._companion.position.distance_to(_world._player.position) > 5.0, "...and has set off")
	_world._companion.issue_command("come", _world._player.position)
	own.update(0.1)
	_check(own.lead() == null, "a Call ends the lead")


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		print("  FAIL  ", label)
		_fails += 1


func _finish() -> bool:
	if _fails == 0:
		print("SMOKE UNDERROOT LIVING: ALL PASSED")
	else:
		print("SMOKE UNDERROOT LIVING: %d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
