extends SceneTree
## Headless smoke test for FARMEADOW's "living in the meadow" (docs/worlds/farmeadow.md). Loads the real World scene
## from the fixture and checks every piece through the world's own director (mechanics/worlds/farmeadow.gd), with its
## server hook's events fed in through Net._dispatch as the channel would:
##   * none of the world kit's furniture (no fire, chimes, lamps, garden, pickups or daily finds);
##   * the wind: the mills turn their caps into it and their sails go round; in a lull they stop;
##   * Kite Hill: Use by a post says "Fly a kite"; a kite up for everyone is drawn as a landmark, down the wind;
##     someone else's kite is theirs;
##   * hide and seek: Use in the paddock; your companion hides behind a stack, on the far side from the view; walk
##     round to it and it's found, and the day's find is asked of the server;
##   * the long walk: set out from the road's end, reach the keep's door and it's sent; the door frame's names; sit on
##     the keep's steps and the view turns back down the road, and is let go when you stand.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_farmeadow_living.gd

const FARMEADOW_ID := "15151515-1515-1515-1515-151515151515"
const FIXTURE := "res://tests/world_fixtures/farmeadow.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _wait := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []
var _facing0 := 0.0
var _hay_by := -1
var _sit_by := -1


func _hay_deadline() -> int:
	if _hay_by < 0:
		_hay_by = _frames + 1200
	return _hay_by


func _sit_deadline() -> int:
	if _sit_by < 0:
		_sit_by = _frames + 600
	return _sit_by


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(FARMEADOW_ID, _spec)
		router.current_world = FARMEADOW_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", FARMEADOW_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_fm().send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
			_kit_checks()
			_wind_checks_a()
			_wait = 30
		2:
			_wind_checks_b()
		3:
			_kite_checks()
		4:
			_hay_start()
			_wait = 30
		5:
			# wait (up to ~20 s) for it to reach its spot
			var h: Dictionary = _fm().hide_target()
			if _world._companion.position.distance_to(h["spot"]) > 12.0 and _frames < _hay_deadline():
				_step -= 1
				return false
			_hay_found()
			_wait = 5
		6:
			_walk_checks()
			_wait = 10
		7:
			_sit_checks()
			_wait = 30
		8:
			if absf(angle_difference(PerspectiveView.active.rig.yaw, PI)) > 0.1 and _frames < _sit_deadline():
				_step -= 1
				return false
			_sit_checks_b()
			_wait = 10
		9:
			_stand_checks()
			return _finish()
	return false


func _fm():
	for d in _world._kit_dirs:
		if d.has_method("posts"):
			return d
	return null


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		print("  FAIL  ", label)
		_fails += 1


func _sent_has(event: String) -> bool:
	for s in _sent:
		if s[0] == event:
			return true
	return false


func _tick(n := 2) -> void:
	for i in n:
		_fm().update(0.26)


func _kit_checks() -> void:
	var fm = _fm()
	_check(fm != null, "Farmeadow's own director is there")
	for k in ["hangout", "pickups"]:
		_check(not _spec.has(k), "no %s in the spec" % k)
	_check(_world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") or x.has("lamp") or x.has("garden_spot")).is_empty(),
		"nothing of the world kit's furniture to examine")
	_check(fm.mills().size() == 4 and fm.posts().size() == 5, "four mills in the wind and five kite posts")


func _wind_checks_a() -> void:
	var fm = _fm()
	var w: Vector2 = fm.wind()
	var off := 0.0
	for m in fm.mills():
		off = maxf(off, absf(angle_difference((m["tree"] as TreeView).facing, deg_to_rad(w.x))))
	_check(rad_to_deg(off) < 2.0, "every mill faces the wind on arrival (%.1f deg)" % rad_to_deg(off))
	# a wind with some strength in it: sails go round
	var cfg: Dictionary = _spec["farmeadow"]["wind"]
	var t: int = _net.server_unix_ms()
	while HzMeadow.wind_at(t, cfg).y < 0.5:
		t += 7000
	fm.debug_set_time_ms(t)
	_facing0 = float(fm.mills()[0]["phase"])


func _wind_checks_b() -> void:
	var fm = _fm()
	_check(not is_equal_approx(float(fm.mills()[0]["phase"]), _facing0), "in a breeze the sails go round")
	# the wind backs round: the caps follow, a few degrees a second
	var tv: TreeView = fm.mills()[0]["tree"]
	tv.facing = wrapf(tv.facing + PI / 2.0, 0.0, TAU)
	var before := absf(angle_difference(tv.facing, deg_to_rad(fm.wind().x)))
	for i in 24:
		fm._step_mills(1.0 / 12.0)
	var after := absf(angle_difference(tv.facing, deg_to_rad(fm.wind().x)))
	_check(after < before and before - after < deg_to_rad(15.0), "a cap turned off the wind comes round slowly (%.1f -> %.1f deg)" % [rad_to_deg(before), rad_to_deg(after)])
	# a lull: the sails stand still (on a mill you're looking at)
	var cfg: Dictionary = _spec["farmeadow"]["wind"]
	var t: int = _net.server_unix_ms()
	while HzMeadow.lull_factor(t, cfg) > 0.08:
		t += 5000
	fm.debug_set_time_ms(t)
	fm.update(0.3)
	tv.visible = true
	var ph := float(fm.mills()[0]["phase"])
	for i in 12:
		fm._step_mills(1.0 / 12.0)
	_check(is_equal_approx(float(fm.mills()[0]["phase"]), ph), "in a lull the sails stand still")
	fm.debug_set_time_ms(_net.server_unix_ms())


func _kite_checks() -> void:
	var fm = _fm()
	var post: Dictionary = fm.posts()[2]
	var p: Node2D = _world._player
	p.position = post["pos"] + Vector2(-20, 10)
	p.velocity = Vector2.ZERO
	_tick()
	_check(fm.place_action().get("verb", "") == "Fly a kite", "by a free post, Use says Fly a kite")
	fm.place_use()
	_check(_sent_has("kite") and int(_sent[-1][1]["post"]) == 2, "...and asks the server for that post")
	_net._dispatch("w:kite", { "post": 2, "left_ms": 600000, "by": "me", "name": "Me", "fresh": true })
	fm._step_kites(0.1)
	var v = post["view"]
	_check(v.up and v.is_great, "the kite is up, drawn as a landmark (seen from far down the road)")
	var down := HzMeadow.downwind(fm.wind().x)
	_check((v.ground - post["pos"]).dot(down) > 30.0, "it flies down the wind")
	_check(String(post["entry"]["label"]) == "Me's kite" and bool(post["mine"]), "it's yours")
	_net._dispatch("w:kite", { "post": 0, "left_ms": 600000, "by": "friend", "name": "Mossy Wren", "fresh": true })
	var other: Dictionary = fm.posts()[0]
	_check(other["view"].up and not bool(other["mine"]) and String(other["entry"]["label"]) == "Mossy Wren's kite", "a friend's kite: up for you too, and theirs")
	p.position = other["pos"] + Vector2(-10, 0)
	_tick()
	_check(fm.place_action().is_empty() or fm.place_action().get("verb", "") != "Fly a kite", "Use doesn't offer someone else's post")


func _hay_start() -> void:
	var fm = _fm()
	var hay: Dictionary = _spec["farmeadow"]["hay"]
	var r: Array = hay["rect"]
	var p: Node2D = _world._player
	p.position = Vector2((r[0][0] + r[1][0]) * 0.5, r[1][1] - 40)
	p.velocity = Vector2.ZERO
	_world._companion.position = p.position + Vector2(20, 10)
	_tick()
	_check(fm.place_action().get("verb", "") == "Hide and seek", "in the paddock, Use says Hide and seek")
	fm.place_use()
	_check(fm.is_hiding(), "...and your companion runs off to hide")
	var h: Dictionary = fm.hide_target()
	var stacks: Array = hay["stacks"]
	var st := WorldData.to_vec2(stacks[int(h["index"])])
	var eye: Vector2 = PerspectiveView.active.eye()
	_check((h["spot"] as Vector2).distance_to(eye) > st.distance_to(eye), "behind a haystack, on the far side from the view")


func _hay_found() -> void:
	var fm = _fm()
	var h: Dictionary = fm.hide_target()
	var c: Node2D = _world._companion
	_check(c.position.distance_to(h["spot"]) < 14.0, "it got there and keeps still (%.0f off)" % c.position.distance_to(h["spot"]))
	_world._player.position = c.position + Vector2(30, 10)
	_sent.clear()
	_tick()
	_check(not fm.is_hiding(), "walk round to it: found")
	_check(_sent_has("hay_find"), "...and the day's find is asked of the server")
	_net._dispatch("w:hay_ok", { "coins": 3, "item": "hz_egg", "balance": 10 })
	_sent.clear()
	fm.start_hide()
	_check(fm.is_hiding(), "it'll play again straight away")
	fm._found()
	_check(not _sent_has("hay_find"), "found again: no second ask the same day")


func _walk_checks() -> void:
	var fm = _fm()
	var walk: Dictionary = _spec["farmeadow"]["walk"]
	var p: Node2D = _world._player
	p.position = Vector2(-400, 600)
	_tick()
	_sent.clear()
	p.position = WorldData.to_vec2(walk["start"])
	_tick()
	_check(_sent_has("set_out"), "at the road's end you set out")
	p.position = WorldData.to_vec2(walk["keep"]) + Vector2(0, 300)
	_tick()
	_check(not _sent_has("arrived"), "not there yet")
	p.position = WorldData.to_vec2(walk["keep"]) + Vector2(10, 20)
	_tick()
	_check(_sent_has("arrived"), "at the keep's door: arrived")
	var door: Dictionary = {}
	for e in _world._interactables:
		if e.has("hz_door"):
			door = e
	_check(not door.is_empty() and fm._door_line().begins_with("The door frame"), "the door frame, with no names yet today")
	_net._dispatch("w:walk_ok", { "coins": 4, "balance": 14, "names": ["Me"] })
	_net._dispatch("w:walked", { "by": "x", "name": "Quiet Fern", "names": ["Me", "Quiet Fern"] })
	_check(fm._door_line().contains("Me and Quiet Fern"), "...and with today's walkers: %s" % fm._door_line())


func _sit_checks() -> void:
	var seats: SeatLogic = PlayerView.seats
	var i := seats.index_of("hz_keep_step_1")
	_check(i >= 0, "the keep's steps are seats")
	var s := seats.seat(i)
	_world._player.position = s["at"]
	_world._player.velocity = Vector2.ZERO
	_world._player.sit(s["at"], s["off"])
	_tick()


func _sit_checks_b() -> void:
	var fm = _fm()
	_check(fm.is_looking_back(), "sat on the keep's steps, you look back")
	var pv: PerspectiveView = PerspectiveView.active
	_check(absf(angle_difference(pv.rig.yaw, PI)) < 0.15, "...down the road to the south (%.0f deg)" % rad_to_deg(pv.rig.yaw))
	var keep := Vector2(40, -1880)
	_check((keep - pv.eye()).dot(pv.proj.forward()) < 0.0 and (_world._player.position - pv.eye()).dot(pv.proj.forward()) < 0.0,
		"...through your own eyes: neither you nor the keep in front of the view")
	_world._player.stand_up()
	_tick()


func _stand_checks() -> void:
	_check(not _fm().is_looking_back(), "stand up and the view is let go")


func _finish() -> bool:
	print("")
	if _fails == 0:
		print("ALL FARMEADOW LIVING CHECKS PASSED")
	else:
		print("FARMEADOW LIVING CHECKS FAILED: %d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
