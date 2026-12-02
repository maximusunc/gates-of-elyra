extends SceneTree
## Headless smoke test for LIVING IN STEAMHOLLOW (docs/worlds/steamhollow.md). Loads the real World scene from the
## fixture and checks each piece:
##   * the foot bath: its brazier (the kit's fire, by its own name), five stools, gestures, the glass chimes, and the
##     kettle taking the village's own yuzu and wild tea (picked up round the village);
##   * the stone lanterns: ten, lit for everyone through the kit's lamps, and a lit one holds a room in the mist;
##   * today's basket of spring eggs, at the server's spot;
##   * the lost bell: your companion listens for it only once you've found the bronze one, and stops when it's picked up;
##   * steam-watching: sat on a bench by the Grand Soak, the steam makes shapes (and nowhere else);
##   * the mist's odd days: floating lanterns on the Soak, or the mist drawn back;
##   * the world's own director, found by its name.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_steamhollow_living.gd

const ID := "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
const FIXTURE := "res://tests/world_fixtures/steamhollow.json"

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
			_foot_bath_checks()
			_pickup_checks()
			_lamp_start()
		80:
			_lamp_checks()
			_egg_checks()
			_lost_checks()
		81:
			_watch_checks()
		82:
			_odd_checks()
			return _finish()
	return false


func _own():
	for d in _world._kit_dirs:
		if d.has_method("set_odd"):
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
	_check(own != null and (own.get_script() as Script).resource_path.ends_with("mechanics/worlds/steamhollow.gd"), "the world's own director is found by its name")
	_check(_daily() != null, "and the kit's daily finds")


func _foot_bath_checks() -> void:
	var hd = _world._hangout_dir
	var fv: FireView = hd.fire_view()
	_check(fv != null and fv.name == "FootBathBrazier", "the foot bath's brazier is the kit's fire, by its own name")
	var stools := 0
	for s in ["w", "sw", "s", "se", "e"]:
		if _seat("sh_footbath_" + s) >= 0:
			stools += 1
	_check(stools == 5, "five stools round the foot bath (%d)" % stools)
	var ch: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("chime"))
	_check(ch.size() == 6, "six glass chimes (%d)" % ch.size())
	_check(_spec["hangout"]["gestures"] == ["wave", "yawn", "hum"], "gestures to make while sat there")
	_check(_world._tea_dir._ingredients == ["sh_yuzu", "sh_tea_sprig"], "the kettle takes the village's yuzu and wild tea")


func _pickup_checks() -> void:
	var yuzu: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("sh_yuzu"))
	var tea: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") and String(x["id"]).begins_with("sh_tea_sprig"))
	_check(yuzu.size() >= 6 and tea.size() >= 6, "yuzu and wild tea to pick up (%d, %d)" % [yuzu.size(), tea.size()])
	_check(String(yuzu[0]["label"]) == "a fallen yuzu", "named by the spec")
	_net._dispatch("inventory", { "items": [{ "item_def_id": 1320, "name": "Yuzu", "category": "material", "key": "sh_yuzu", "quantity": 1 },
		{ "item_def_id": 1321, "name": "Wild Tea", "category": "material", "key": "sh_tea_sprig", "quantity": 1 }] })
	_check(_world._tea_dir._herbs == 2, "a yuzu and a sprig make two for the kettle (%d)" % _world._tea_dir._herbs)
	_check(ItemIcon.item_texture("sh_yuzu") != null and ItemIcon.item_texture("sh_glass_bell") != null, "the items have their pictures")


func _lamp_start() -> void:
	var ld = _world._lamp_dir
	_check(ld.active() and ld.lamp_round().size() == 15, "fifteen stone lanterns (ten new round the Soak) (%d)" % ld.lamp_round().size())
	var e: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp"))
	_check(e.size() == 15 and String(e[0]["label"]) == "a stone lantern", "each by its name")
	var at := _prop_pos("sh_toro_0")
	_world._player.position = at + Vector2(0, 30)
	_world._companion.position = at + Vector2(20, 40)
	_own()._look_round()
	_own()._build_pockets()
	_check(_own().pockets().filter(func(p: Dictionary) -> bool: return float(p["radius"]) > 40.0).is_empty(), "a dim lantern holds no room in the mist")
	_net._dispatch("lamp_lit", { "id": "sh_toro_0", "left_ms": 600000, "by": "x" })


func _lamp_checks() -> void:
	_own()._look_round()
	_own()._build_pockets()
	var at := _prop_pos("sh_toro_0") + Vector2(0, -12)
	var lit: Array = _own().pockets().filter(func(p: Dictionary) -> bool: return (p["pos"] as Vector2).distance_to(at) < 1.0 and float(p["radius"]) > 10.0)
	_check(lit.size() == 1, "a lit one opens a room in the mist round it (%s)" % [lit])


func _prop_pos(id: String) -> Vector2:
	for p in _spec["props"]:
		if String(p.get("id", "")) == id:
			return WorldData.to_vec2(p["position"])
	return Vector2.ZERO


func _egg_checks() -> void:
	var today := DayClock.day_of(_net.server_unix_ms())
	var f: Dictionary = (_spec["hangout"]["daily_finds"] as Array).filter(func(x: Dictionary) -> bool: return x["key"] == "spring_eggs")[0]
	var want: Array = DayClock.pick(today, f["spots"].size(), f["rule"])
	var eggs: Array = _daily().live().filter(func(l: Dictionary) -> bool: return l["key"] == "spring_eggs")
	_check(eggs.size() == 1 and int(eggs[0]["spot"]) == int(want[0]) and bool(eggs[0]["shown"]), "today's basket of eggs, at the server's vent (%s)" % [eggs])


func _lost_checks() -> void:
	var own = _own()
	var today := DayClock.day_of(_net.server_unix_ms())
	var f: Dictionary = (_spec["hangout"]["daily_finds"] as Array).filter(func(x: Dictionary) -> bool: return x["key"] == "lost_bell")[0]
	_check(own.lost_spot() == int(DayClock.pick(today, f["spots"].size(), f["rule"])[0]), "today's lost bell, at the server's spot (%d)" % own.lost_spot())
	var lost: Array = _daily().live().filter(func(l: Dictionary) -> bool: return l["key"] == "lost_bell")
	_check(lost.size() == 1 and not bool(lost[0]["shown"]), "it doesn't show from afar")
	_net._discoveries = []
	own._look_round()
	_check(not own.lost_listening(), "before the bronze bell is found, nobody listens for it")
	_net._discoveries = ["faint_bell"]
	own._look_round()
	_check(own.lost_listening(), "once it is, your companion listens for today's")
	var spot: Vector2 = lost[0]["pos"]
	_world._player.position = spot + Vector2(-60, 0)
	_world._player.velocity = Vector2.ZERO
	_world._companion.position = spot + Vector2(-80, 10)
	for i in 40:
		own._update_lost(0.1)
	_check(own._lost_tell, "near it, settled beside you, it turns toward the sound")
	_net._dispatch("daily_find_ok", { "key": "lost_bell", "spot": own.lost_spot(), "coins": 4, "item": "sh_glass_bell", "count": 1, "balance": 9 })
	_check(not own.lost_listening() and not own._lost_tell, "picked up, it stops listening")
	own._look_round()
	_check(not own.lost_listening(), "and doesn't start again today")


func _watch_checks() -> void:
	var own = _own()
	var shapes: SteamShapes = own.shapes()
	_world._player.position = _prop_pos("sh_footbath_brazier") + Vector2(0, 80)
	for i in 30:
		own._update_watch(0.5)
	_check(shapes.shown() == 0, "no shapes while you're not sat by the Soak")
	var i := _seat("sh_soak_bench_1")
	_check(i >= 0, "a bench by the Grand Soak")
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
	_world._seat_dir.sit_on(i)
	_check(_world._player.is_sitting(), "sat on it")
	for k in 20:
		own._update_watch(0.5)
	_check(shapes.shown() >= 1, "the steam makes a shape (%d)" % shapes.shown())
	var fx: Array = _world._scenery.get_children().filter(func(c: Node) -> bool: return c.name.begins_with("SteamShape"))
	_check(fx.size() >= 1, "and it rises over the water")
	own._build_pockets()
	_check(own.pockets().size() >= 1, "the mist thins over the water while you watch")
	_world._player.stand_up()
	own._update_watch(0.1)
	_check(shapes.shown() == 0, "getting up ends it")


func _odd_checks() -> void:
	var own = _own()
	own.set_odd(SteamAlmanac.FLOAT)
	_check(own.odd_kind() == SteamAlmanac.FLOAT and own.floats().size() == 9, "a float day: nine paper lanterns on the Soak (%d)" % own.floats().size())
	var soak := Vector2(0, -190)
	var on_water := true
	for f in own.floats():
		var d: float = (f as Node2D).position.distance_to(soak)
		if d < 20.0 or d > 110.0:
			on_water = false
	_check(on_water, "drifting on the water")
	own.set_odd(SteamAlmanac.THIN)
	_check(own.odd_kind() == SteamAlmanac.THIN and own.floats().is_empty(), "a thin day: no lanterns, the mist draws back")
	own.set_odd(SteamAlmanac.NONE)
	_check(own.odd_kind() == SteamAlmanac.NONE and own.floats().is_empty(), "an ordinary day")


func _finish() -> bool:
	if _fails == 0:
		print("ALL STEAMHOLLOW LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("STEAMHOLLOW LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
