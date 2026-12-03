extends SceneTree
## Headless smoke test for LIVING IN STEAMHOLLOW (docs/worlds/steamhollow.md). Loads the real World scene from the
## fixture and checks each piece:
##   * the world's own director, found by its name, and none of the old borrowed pieces (no fire, chimes, tea, pickups);
##   * the Grand Soak: ten places in the water; sit in one and your sandals are left on the edge, a ring at your chin, and
##     the mist over the water lifts, more with each friend in it; climb out after a long soak and you steam;
##   * steam-watching: while you soak, the steam makes shapes over the water (and not otherwise);
##   * hearing each other: a friend out of sight in the mist, and your companion, settled beside you, listens toward them;
##   * the fog bell: "Ring" beside it, asks the server; the server's word rings it, the mist shivers back, your
##     companion turns toward it;
##   * the way-lights: fifteen, lit for everyone through the kit's lamps, and a lit one holds a room in the mist;
##   * the lost bell: your companion listens for it only once you've found the bronze one, and stops when it's picked up;
##   * the mist's odd days: floating lanterns on the Soak, or the mist drawn back.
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
var _rings := 0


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
			_own().send_ring = func() -> void: _rings += 1
			_director_checks()
			_soak_start()
		40:
			_soak_checks()
			_watch_checks()
			_lamp_start()
		80:
			_steaming_checks()
			_hearing_checks()
			_bell_checks()
			_lost_checks()
			_odd_checks()
			_lamp_relit()
		160:
			_lamp_checks()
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


func _prop_pos(id: String) -> Vector2:
	for p in _spec["props"]:
		if String(p.get("id", "")) == id:
			return WorldData.to_vec2(p["position"])
	return Vector2.ZERO


## A friend standing at `at` (drawn by the real presence code).
func _peer_at(pid: String, at: Vector2) -> void:
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	_net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(20, 10), "cl": Vector2.DOWN })
	pd.flush_puppets()
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(20, 10)


func _peer_off(pid: String) -> void:
	_world._presence_dir._on_peer_left(pid)


func _director_checks() -> void:
	var own = _own()
	_check(own != null and (own.get_script() as Script).resource_path.ends_with("mechanics/worlds/steamhollow.gd"), "the world's own director is found by its name")
	_check(_daily() != null, "and the kit's daily finds")
	var h: Dictionary = _spec["hangout"]
	_check(not h.has("fire") and not h.has("chimes") and not h.has("tea") and not h.has("gestures"), "no borrowed fire, chimes, tea or gestures")
	_check((_spec.get("pickups", []) as Array).is_empty(), "nothing to pick up")
	var ch: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("chime") or x.has("pickup"))
	_check(ch.is_empty(), "and none drawn")


func _soak_start() -> void:
	var n := 0
	for i in 10:
		if _seat("sh_soak_%d" % i) >= 0:
			n += 1
	_check(n == 10, "ten places in the Grand Soak (%d)" % n)
	var own = _own()
	_check(own.soakers() == 0 and own.sandals_out().is_empty(), "nobody in the water yet")
	var i := _seat("sh_soak_3")
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-14, 4)
	_world._seat_dir.sit_on(i)
	_check(_world._player.is_sitting(), "slid into the water")


func _soak_checks() -> void:
	var own = _own()
	var i := _seat("sh_soak_3")
	for k in 40:
		own._update_soak(0.25)
	_check(own.soakers() == 1 and own.sandals_out() == [i], "your sandals left on the edge (%s)" % [own.sandals_out()])
	var alone: float = own.soak_radius()
	_check(alone > 40.0, "the mist lifts over the water (%.0f)" % alone)
	var j := _seat("sh_soak_7")
	_peer_at("friend", PlayerView.seats.seat(j)["at"])
	own.look_round()
	_check(own.soakers() == 2 and own.sandals_out().size() == 2, "a friend in the water counts too (%d)" % own.soakers())
	for k in 40:
		own._update_soak(0.25)
	_check(own.soak_radius() > alone + 20.0, "and the mist draws back further for the two of you (%.0f > %.0f)" % [own.soak_radius(), alone])


func _watch_checks() -> void:
	var own = _own()
	var shapes: SteamShapes = own.shapes()
	for k in 30:
		own._update_watch(0.5)
	_check(shapes.shown() >= 1, "while you soak the steam makes a shape (%d)" % shapes.shown())
	var fx: Array = _world._scenery.get_children().filter(func(c: Node) -> bool: return c.name.begins_with("SteamShape"))
	_check(fx.size() >= 1, "and it rises over the water")
	# out of the water after a long soak: you steam
	own._soaked = 60.0
	_world._player.stand_up()
	own._update_soak(0.1)
	own._update_watch(0.1)
	_check(shapes.shown() == 0, "getting out ends the shapes")
	_peer_off("friend")


func _steaming_checks() -> void:
	var own = _own()
	_check(_world._player.get_node_or_null("BatherSteam") != null, "out after a long soak, you're steaming")
	own.look_round()
	_check(own.soakers() == 0 and own.sandals_out().is_empty(), "the edge is bare again")


func _lamp_start() -> void:
	var ld = _world._lamp_dir
	_check(ld.active() and ld.lamp_round().size() == 15, "fifteen way-lights (%d)" % ld.lamp_round().size())
	var at := _prop_pos("sh_toro_0")
	_world._player.position = at + Vector2(0, 30)
	_world._companion.position = at + Vector2(20, 40)
	_own().look_round()
	_own()._build_pockets()
	var far: Array = _own().pockets().filter(func(p: Dictionary) -> bool: return (p["pos"] as Vector2).distance_to(at + Vector2(0, -12)) < 1.0)
	_check(far.is_empty(), "a dim one holds no room in the mist")
	_net._dispatch("lamp_lit", { "id": "sh_toro_0", "left_ms": 600000, "by": "x" })


## Back by the lit lantern (the other checks walked us off), for its warmth to come up.
func _lamp_relit() -> void:
	var at := _prop_pos("sh_toro_0")
	_world._player.position = at + Vector2(0, 30)
	_world._companion.position = at + Vector2(20, 40)


func _lamp_checks() -> void:
	_own().look_round()
	_own()._build_pockets()
	var at := _prop_pos("sh_toro_0") + Vector2(0, -12)
	var lit: Array = _own().pockets().filter(func(p: Dictionary) -> bool: return (p["pos"] as Vector2).distance_to(at) < 1.0 and float(p["radius"]) > 60.0)
	_check(lit.size() == 1, "a lit one opens a room in the mist round it (%s)" % [lit])


func _hearing_checks() -> void:
	var own = _own()
	var me := Vector2(-262, -380)
	_world._player.position = me
	_world._player.velocity = Vector2.ZERO
	_world._companion.position = me + Vector2(16, 10)
	_peer_at("near", me + Vector2(60, 0))
	own.look_round()
	_check(own.hearing_index() == -1, "a friend you can see: nothing to listen for")
	_peer_off("near")
	_peer_at("far", me + Vector2(320, 120))
	own.look_round()
	_check(own.hearing_index() == 0, "a friend out of sight in the mist is someone to listen for (%d)" % own.hearing_index())
	_world._companion._brain.get_self().bond = 1.0
	for k in 60:
		_world._player.velocity = Vector2.ZERO
		_world._companion.position = me + Vector2(16, 10)
		own._update_hearing(0.1)
	_check(own.hearing_tell(), "settled beside you, your companion listens toward them")
	_peer_off("far")
	own.look_round()
	own._update_hearing(0.1)
	_check(own.hearing_index() == -1 and not own.hearing_tell(), "they leave: it stops")


func _bell_checks() -> void:
	var own = _own()
	var b: Vector2 = WorldData.to_vec2(_spec["sh_life"]["fog_bell"]["at"])
	var e: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("sh_fog_bell"))
	_check(e.size() == 1 and String(e[0]["prompt"]) == "Ring", "the fog bell, to ring")
	_world._player.position = b + Vector2(300, 0)
	own.look_round()
	_check(own.place_action().is_empty(), "nothing to ring from afar")
	_world._player.position = b + Vector2(10, 20)
	own.look_round()
	_check(String(own.place_action().get("verb", "")) == "Ring", "beside it, Use says Ring")
	own.place_use()
	_check(_rings == 1, "and asks the server")
	_check(not own.bell_ringing(), "it waits for the server's word")
	_net.emit_signal("world_event", "rang", { "by": "someone" })
	_check(own.bell_ringing(), "the server's word rings it, for everyone")
	own._update_bell(0.5)
	own._build_pockets()
	var shiver: Array = own.pockets().filter(func(p: Dictionary) -> bool: return (p["pos"] as Vector2).distance_to(b) < 40.0 and float(p["radius"]) > 40.0)
	_check(shiver.size() >= 1, "the mist shivers back from it (%d)" % shiver.size())
	for k in 20:
		own._update_bell(0.5)
	_check(not own.bell_ringing(), "and it goes quiet")


func _lost_checks() -> void:
	var own = _own()
	var today := DayClock.day_of(_net.server_unix_ms())
	var f: Dictionary = (_spec["hangout"]["daily_finds"] as Array).filter(func(x: Dictionary) -> bool: return x["key"] == "lost_bell")[0]
	_check(own.lost_spot() == int(DayClock.pick(today, f["spots"].size(), f["rule"])[0]), "today's lost bell, at the server's spot (%d)" % own.lost_spot())
	var lost: Array = _daily().live().filter(func(l: Dictionary) -> bool: return l["key"] == "lost_bell")
	_check(lost.size() == 1 and not bool(lost[0]["shown"]), "it doesn't show from afar")
	_net._discoveries = []
	own.look_round()
	_check(not own.lost_listening(), "before the bronze bell is found, nobody listens for it")
	_net._discoveries = ["faint_bell"]
	own.look_round()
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
	own.look_round()
	_check(not own.lost_listening(), "and doesn't start again today")
	_check(ItemIcon.item_texture("sh_glass_bell") != null, "the glass bell has its picture")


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
