extends SceneTree
## Headless smoke test for STILLGLASS's "living by the lake" (docs/worlds/stillglass.md). Loads the real World scene from
## the fixture and checks every piece is up:
##   * the world kit's plain parts, from the spec: the lake's own items, skipping stones lying along the shore, the
##     listening steps and the looking stone to sit on, and the hum;
##   * Stillglass's own director (mechanics/worlds/stillglass.gd): skip a stone from a ledge (Use says "Skip", the hook
##     is asked, the server's word starts a flight whose touches ring the water, and an odd one ends with the gift's
##     line); hum on the steps and, when two hum together, the lake hums back; the reflected boat is where the clock says
##     and its lily shows only while it lies in; a kept night and the looking stone darken only the water, the stone
##     drifting the view out and home again.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_stillglass_living.gd

const STILLGLASS_ID := "ffffffff-ffff-ffff-ffff-ffffffffffff"
const FIXTURE := "res://tests/world_fixtures/stillglass.json"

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
		_net.prime_world_spec(STILLGLASS_ID, _spec)
		router.current_world = STILLGLASS_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", STILLGLASS_ID)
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
			_skip_checks()
		3:
			_hum_checks()
		4:
			_boat_checks()
		5:
			_night_checks()
			return _finish()
	return false


func _sg():
	for d in _world._kit_dirs:
		if d.has_method("on_looking_stone"):
			return d
	return null


func _kit_checks() -> void:
	var sg = _sg()
	_check(sg != null, "Stillglass's own director is there")
	sg.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	var keys: Array = (_spec["items"] as Array).map(func(i: Dictionary) -> String: return String(i["key"]))
	_check(keys == ["sg_skip_stone", "sg_mirror_pebble", "sg_lily"], "the lake's own things: %s" % [keys])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1340 and int(i["id"]) <= 1359
	_check(ids_ok, "in Stillglass's own item range")
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == (_spec["pickups"] as Array).size() and picks.size() >= 14, "skipping stones lie along the shore (%d)" % picks.size())
	_check(PlayerView.seats.index_of("sg_step_0") >= 0 and PlayerView.seats.index_of("sg_looking_stone") >= 0, "the steps and the looking stone are seats")
	_check(not (_spec["hangout"] as Dictionary).has("daily_finds") and _spec["hangout"]["gestures"] == ["hum"], "no daily find; sat down, the one gesture is a hum")
	_check(sg._layer != null and sg._night_mat != null and sg._mirror.visible, "the lake's night and the mirror are drawn through the water's own bitmap")


func _skip_checks() -> void:
	var sg = _sg()
	var ledge: Dictionary = _spec["stillglass"]["skip"]["ledges"][0]
	_world._player.position = WorldData.to_vec2(ledge["at"]) + Vector2(0, -10)
	_net._dispatch("inventory", { "items": [] })
	_tick(sg, 0.3)
	_check(sg.place_action().get("verb", "") == "Skip", "by a ledge, Use says Skip")
	sg.place_use()
	_check(_sent.is_empty(), "with no stone, nothing is thrown")
	_net._dispatch("inventory", { "items": [{ "key": "sg_skip_stone", "quantity": 3, "item_def_id": 1340 }] })
	_check(sg.stones() == 3, "three stones in the bag")
	sg.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "skip" and int(_sent[0][1]["ledge"]) == 0, "a stone is asked to be skipped from this ledge")
	_net._dispatch("w:skipped", { "by": "me", "ledge": 0, "hops": 5, "odd": false })
	_check(sg.flights().size() == 1, "the server's word starts it flying")
	var ripples_before: int = sg._layer._ripples.size()
	_tick(sg, 0.5)
	_check(sg._layer._ripples.size() > ripples_before, "its touches ring the water")
	_check(not sg._air.stones.is_empty() and not sg._mirror.stones.is_empty(), "the stone flies, and its reflection under it")
	_tick(sg, 4.0)
	_check(sg.flights().is_empty(), "and then it sinks")
	_net._dispatch("w:skipped", { "by": "me", "ledge": 0, "hops": 3, "odd": true })
	_net._dispatch("w:skip_gift", { "coins": 3, "item": "sg_mirror_pebble", "balance": 20 })
	var ghost := false
	for _k in 120:
		sg.update(0.05)
		if not sg.flights().is_empty() and sg._air.stones.is_empty() and not sg._mirror.stones.is_empty():
			ghost = true
	_check(ghost, "an odd skip: the stone has sunk, but its reflection skips on alone")
	_check(_world._hint.text.contains("pebble"), "and a mirror pebble comes back to your feet: %s" % _world._hint.text)
	_net._dispatch("w:skipped", { "by": "a friend", "ledge": 1, "hops": 4, "odd": false })
	_check(sg.flights().size() == 1 and not sg.flights()[0]["mine"], "a friend's stone crosses our lake too")
	_tick(sg, 4.0)


func _hum_checks() -> void:
	var sg = _sg()
	var i: int = PlayerView.seats.index_of("sg_step_1")
	_world._seat_dir.sit_on(i)
	_check(_world._player.seat_index() == i or _world._player.is_sitting(), "sat on the listening steps")
	var ripples: int = sg._layer._ripples.size()
	sg.on_hum("me", _world._player)
	_check(sg._layer._ripples.size() > ripples, "a hum rings the water under your reflection")
	_check(sg.answers() == 0, "alone, the lake only listens")
	var friend := PlayerView.new()
	friend.position = Vector2.ZERO
	sg.on_hum("friend", friend)
	_check(sg.answers() == 0, "someone humming away from the steps doesn't count")
	friend.queue_free()
	# a friend sat on the next step hums too
	var j: int = PlayerView.seats.index_of("sg_step_2")
	var pv := _world._player as PlayerView
	_world._player.stand_up()
	_world._seat_dir.sit_on(j)
	sg._time += 1.0
	sg.on_hum("friend", _world._player)
	_check(sg.answers() == 1, "two voices on the steps together: the lake hums back")
	_tick(sg, 2.0)
	_check(sg.answers() == 1, "once")
	pv.stand_up()


func _boat_checks() -> void:
	var sg = _sg()
	_tick(sg, 0.1)
	var st: Dictionary = sg.boat_state()
	var expect := StillLake.boat_state(_net.server_unix_ms(), _spec["stillglass"]["boat"])
	_check(int(st["moored"]) == int(expect["moored"]), "the boat is where the shared clock says (moored %d)" % int(st["moored"]))
	var route: Array = (_spec["stillglass"]["boat"]["route"] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	var info: Dictionary = sg.boat_info()
	var on_route := false
	for p in route:
		on_route = on_route or (info["pos"] as Vector2).distance_to(p) < 400.0
	# the drawn place follows within a fifth of a pixel (it isn't redrawn for less), so allow a pixel
	_check(on_route and sg._mirror.boat_pos.distance_to(info["pos"]) < 1.0, "it is drawn on the lake, on its route")
	# all the way across, a frame at a time: the drawn boat never falls behind
	var clock: float = _net._clock_offset_ms
	var worst := 0.0
	for k in 60 * 40:
		_net._clock_offset_ms = clock + k * 1000.0 / 60.0 * 14.0 if k % 60 == 0 else _net._clock_offset_ms + 1000.0 / 60.0
		sg._update_boat(1.0 / 60.0, false)
		worst = maxf(worst, sg._mirror.boat_pos.distance_to(sg.boat_info()["pos"]))
	_net._clock_offset_ms = clock
	_tick(sg, 0.1)
	_check(worst < 1.0, "and never falls behind while it crosses (worst %.2f px)" % worst)
	for k in 2:
		var e: Dictionary = sg.lily_entry(k)
		_check(bool(e["_taken"]) == (int(st["moored"]) != k), "post %d's lily is out only while the boat lies there" % k)
	# pulling away from the bank, a frame at a time: it goes less than a fifth of a pixel a frame, and its picture must keep up
	clock = _net._clock_offset_ms
	var whole := 2 * (int(sg._boat["moor_s"]) + int(sg._boat["cross_s"]))
	var into := posmod(int(_net.server_unix_ms() / 1000) + int(sg._boat.get("offset_s", 0)), whole)
	_net._clock_offset_ms += (posmod(int(sg._boat["moor_s"]) + 2 - into, whole)) * 1000.0
	worst = 0.0
	for k in 900:
		_net._clock_offset_ms += 1000.0 / 60.0
		sg._update_boat(1.0 / 60.0, false)
		worst = maxf(worst, sg._mirror.boat_pos.distance_to(sg.boat_info()["pos"]))
	_check(bool(sg.boat_info()["moving"]) and worst < 1.0, "pulling away from the bank, it's drawn where it is all the way (%.2f px off at most)" % worst)
	_net._clock_offset_ms = clock
	# force it in at the east post, then take the lily
	sg._moored = -2
	sg._boat_state = {}
	sg._boat = sg._boat.duplicate()
	var now: int = _net.server_unix_ms()
	var cfg: Dictionary = sg._boat
	var period := 2 * (int(cfg["moor_s"]) + int(cfg["cross_s"]))
	cfg["offset_s"] = posmod(-int(now / 1000) + int(cfg["moor_s"]) + int(cfg["cross_s"]) + 20, period)
	_tick(sg, 0.1)
	_check(int(sg.boat_state()["moored"]) == 1 and not bool(sg.lily_entry(1)["_taken"]), "in at the east post: its lily waits on the bank")
	_world._player.stand_up()
	_world._player.position = WorldData.to_vec2(_spec["stillglass"]["boat"]["posts"][1]["gift"]) + Vector2(0, -12)
	_tick(sg, 0.3)
	_check(sg.place_action().get("verb", "") == "Take", "beside it, Use says Take")
	_sent.clear()
	sg.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "boat_gift" and int(_sent[0][1]["post"]) == 1, "the hook is asked for the lily")
	_net._dispatch("w:boat_gift_ok", { "coins": 4, "item": "sg_lily", "balance": 24 })
	_check(bool(sg.lily_entry(1)["_taken"]), "taken: it's gone from the bank for today")


func _night_checks() -> void:
	var sg = _sg()
	sg.set_kept(false)
	_tick(sg, 6.0)
	_check(sg.night_level() == 0.0 and not sg._night.visible, "an ordinary day: the lake is silver")
	sg.set_kept(true)
	_tick(sg, 6.0)
	_check(sg.night_level() > 0.5 and sg._night.visible, "a kept night: the stars are out in the water (%.2f)" % sg.night_level())
	sg.set_kept(false)
	_tick(sg, 6.0)
	_check(sg.night_level() == 0.0, "and gone again on an ordinary day")
	sg._look_dn.lie_for = 0.2
	sg._look_dn.fade_in = 0.5
	sg._look_dn.linger = 0.3
	sg._look_dn.fade_out = 0.4
	var i: int = PlayerView.seats.index_of("sg_looking_stone")
	_world._seat_dir.sit_on(i)
	_check(sg.on_looking_stone(), "sat on the looking stone")
	_tick(sg, 3.0)
	_check(sg.looking_level() > 0.99 and sg.night_level() > 0.99, "the lake forgets it is day (%.2f)" % sg.looking_level())
	_check(sg._view > 0.5 and sg._holding, "and the view drifts out over the water (%.2f)" % sg._view)
	_world._player.stand_up()
	_tick(sg, 8.0)
	_check(sg.looking_level() == 0.0 and sg._view == 0.0 and not sg._holding, "up again: the day comes back, the view comes home")


func _tick(sg, secs: float) -> void:
	var n := int(ceil(secs / 0.05))
	for _k in n:
		sg.update(0.05)


func _finish() -> bool:
	if _fails == 0:
		print("ALL STILLGLASS LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("STILLGLASS LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
