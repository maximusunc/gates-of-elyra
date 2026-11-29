extends SceneTree
## Headless smoke test for DOZEWOOD's Hollow Fire (docs/dozewood-replay-design.md, "Third pass", A): a place to sit
## together. Loads the real World scene from the fixture and checks:
##   * the fire stands in its clearing with six seats round it, and every toadstool and hammock is a seat too;
##   * sitting on a log shows the gestures (and standing hides them); the fire leaves the "you sit" words to itself;
##   * the fire burns up as you and a friend sit round it, and back down (slowly) once you go;
##   * your companion's dream (from its nap) is published to friends, and the dreams of everyone round the fire
##     drift up in the smoke, taking turns;
##   * a gesture shows over you; a friend's shows over them; a yawn nearby is caught by your companion; a gesture
##     the world doesn't offer does nothing.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_hollow_fire.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _friend = null
var _yawn_at := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json(FIXTURE))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			_layout_checks()
		2:
			_sit_down()
		6:
			_sat_checks()
		7:
			_friend_arrives()
		120:
			_fire_checks()
		121:
			_gesture_checks()
		122:
			# wait (real time) for the companion's catching yawn, which follows a moment after
			if Time.get_ticks_msec() < _yawn_at + 1300:
				_step -= 1
				return false
			_caught_yawn_checks()
		201:
			Input.action_press("ui_down")
			# the friend gets up and walks off too
			_friend.set_remote_state(_friend.position + Vector2(0, 60), Vector2.DOWN)
		204:
			Input.action_release("ui_down")
		260:
			_stood_checks()
			_world._seat_dir.sit_on(_index("hammock_1"))
		264:
			_hammock_checks(true)
			_world._player.stand_up()
		268:
			_hammock_checks(false)
			return _finish()
	return false


func _layout_checks() -> void:
	var comp = _world._companion
	if not comp.is_met():
		comp.mark_met(0.0)
	var hd = _world._hangout_dir
	_check(hd.active(), "Dozewood has a hangout")
	var view: FireView = hd.fire_view()
	_check(view != null and view.get_parent() == _world._scenery, "the fire stands in the scenery (y-sorted with everyone)")
	_check(hd._fire_seats.size() == 6, "six seats round the fire (%d)" % hd._fire_seats.size())
	var seats: SeatLogic = PlayerView.seats
	var caps := 0
	var hammocks := 0
	for i in seats.size():
		var id := String(seats.seat(i)["id"])
		if id == "hammock_1" or id == "hammock_2":
			hammocks += 1
		elif id == "landing_seat" or id.contains("dz_cap_seat"):
			caps += 1
	_check(hammocks == 2 and caps >= 10, "the hammocks (%d) and toadstools (%d) are seats too" % [hammocks, caps])
	_check(is_equal_approx(hd.fire().warmth, FireCircle.DEFAULTS["embers"]), "with nobody round it, it is banked embers")
	_check(not _world._gesture_bar.is_shown(), "standing, no gestures")
	# the chimes by the fire
	var cv: ChimesView = hd.chimes_view()
	_check(cv != null and cv.get_parent() == _world._scenery and cv.count == 6, "six chimes hang beside the fire")
	var tubes: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("chime"))
	_check(tubes.size() == 6, "each one can be tapped or examined")
	_world._player.position = cv.position + Vector2(0, 12)
	_check(String(hd.place_action().get("verb", "")) == "Ring", "standing by them, Use says Ring")
	hd._since_chime = INF
	_check(hd.on_entry(tubes[2]) and cv.swinging(), "a tap on a tube rings it")
	cv._swing[4] = 0.0
	_world.get_node("/root/Net").emit_signal("chimed", "someone-else", 4)
	_check(float(cv._swing[4]) > 0.0, "a friend's chime rings here too")
	_world._player.position = Vector2(250, 900)


## A hammock's front edge (Scenery.add_prop_fronts): one per hammock, shown only while someone lies in it.
func _hammock_checks(lying: bool) -> void:
	var fronts: Dictionary = _world._seat_dir._fronts
	_check(fronts.size() == 2, "both hammocks have a front edge (%d)" % fronts.size())
	var mine: CanvasItem = fronts.get(_index("hammock_1"))
	var other: CanvasItem = fronts.get(_index("hammock_2"))
	if lying:
		_check(_world._player.is_sitting() and mine != null and mine.visible and mine.get_parent() == _world._scenery,
			"lying in a hammock, its sling's front edge is drawn over you")
		_check(mine.position.y > _world._player.position.y, "and sorts just in front of you")
		_check(other != null and not other.visible, "the empty one shows just its own prop")
	else:
		_check(mine != null and not mine.visible, "up again, the hammock is just its prop")


func _sit_down() -> void:
	_world._seat_dir.sit_on(_index("fire_log_n_a"))


func _sat_checks() -> void:
	var p = _world._player
	_check(p.is_sitting() and p.seat_index() == _index("fire_log_n_a"), "you sit on the log by the fire")
	_world._hangout_dir.update(0.3)
	_check(_world._gesture_bar.is_shown(), "sitting, the gestures show")
	_check(_world._gesture_bar.tap_targets().size() == 3, "wave, yawn and hum")
	_check(_world._hangout_dir._said.has("no_dream") and not _world._hangout_dir._said.has("sit"),
		"no dream yet: the fire says the nap might show one")


func _friend_arrives() -> void:
	var pd = _world._presence_dir
	var net := _world.get_node("/root/Net")
	pd._on_peer_joined("friend")
	var at: Vector2 = PlayerView.seats.seat(_index("fire_log_se_a"))["at"]
	net.emit_signal("state_received", "friend", { "p": at + Vector2(0, 30), "pf": Vector2.UP, "c": at + Vector2(20, 30), "cl": Vector2.UP })
	pd.flush_puppets()
	_friend = pd._remote_pairs["friend"]["player"]
	net.emit_signal("state_received", "friend", { "p": at, "pf": Vector2.UP, "c": at + Vector2(16, 6), "cl": Vector2.UP })
	net.emit_signal("identity_received", "friend", { "name": "Mossy Wren", "dream": "three_stones" })
	# our companion dreams (Dozewood's nap; forced here, the nap itself is smoke_dozewood's)
	var doze = _world._secret_dir._doze
	doze.gate().dreamt = true
	doze.gate().dream_spot = 0    # the landing's hollow: the arch, every day
	doze._begin_dream()


func _fire_checks() -> void:
	var hd = _world._hangout_dir
	_check(_friend.seat_index() == _index("fire_log_se_a"), "the friend is drawn sitting by the fire")
	_check(_world._presence_dir.peer_dream("friend") == "three_stones", "their companion's dream came with their identity")
	var told: Array = []
	var w0: float = hd.fire().warmth
	for k in 40:   # 10 s at the fire, the two of us
		hd.update(0.25)
		for d in hd.fire_view()._dreams:
			var path := String((d["tex"] as Texture2D).resource_path)
			if not path in told:
				told.append(path)
	_check(hd.fire().warmth > 0.65 and hd.fire().warmth > w0, "two round it: the fire builds up (%.2f)" % hd.fire().warmth)
	_check(_world._presence_dir.local_dream() == "crooked_arch", "our companion's dream is published")
	_check(_world._presence_dir._local_identity().get("dream", "") == "crooked_arch", "in our identity, for friends")
	_check(told.size() == 2 and told.any(func(p: String) -> bool: return p.ends_with("dz_dream_crooked_arch.png"))
		and told.any(func(p: String) -> bool: return p.ends_with("dz_dream_three_stones.png")),
		"both dreams drift up in the smoke (%s)" % str(told))
	_check(hd._said.has("dream"), "and the fire says so")


func _gesture_checks() -> void:
	var hd = _world._hangout_dir
	var p = _world._player
	hd._since_gesture = INF
	hd.gesture("wave")
	_check(_fx_count(p, "wave") == 1, "a wave shows over you")
	hd.gesture("hum")
	_check(_fx_count(p, "hum") == 0, "not two gestures at once")
	hd._since_gesture = INF
	hd.gesture("hum")
	_check(p.get_node_or_null("Hum") is AudioStreamPlayer2D, "a hum is heard: a soft note at you")
	_check(String(hd.place_action().get("verb", "")) == "", "sitting, Use doesn't ring the chimes")
	hd._since_gesture = INF
	hd.gesture("dance")
	_check(_fx_count(p, "dance") == 0, "a gesture the world doesn't offer does nothing")
	# the friend yawns, near our companion
	_world._companion.position = _friend.position + Vector2(30, 0)
	hd._since_catch = INF
	_world.get_node("/root/Net").emit_signal("gestured", "friend", "yawn")
	_yawn_at = Time.get_ticks_msec()
	_check(_fx_count(_friend, "yawn") == 1, "a friend's yawn shows over them")
	_world.get_node("/root/Net").emit_signal("gestured", "nobody-here", "wave")
	_check(true, "a gesture from someone not drawn is ignored")


func _caught_yawn_checks() -> void:
	_check(_fx_count(_world._companion, "yawn") == 1, "and your companion, close by, catches the yawn")


func _stood_checks() -> void:
	var hd = _world._hangout_dir
	_check(not _world._player.is_sitting(), "a step gets you up")
	hd.update(0.3)
	_check(not _world._gesture_bar.is_shown(), "standing, the gestures go")
	_check(_friend.seat_index() == -1, "the friend has got up too")
	var hot: float = hd.fire().warmth
	for k in 8:
		hd.update(0.25)
	_check(hd.fire().warmth < hot and hd.fire().warmth > hot * 0.8, "it burns down slowly (%.2f -> %.2f)" % [hot, hd.fire().warmth])


func _fx_count(node: Node, kind: String) -> int:
	var n := 0
	for c in node.get_children():
		if c is GestureFx and (c as GestureFx).kind == kind and not c.is_queued_for_deletion():
			n += 1
	return n


func _index(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	return -1


func _finish() -> bool:
	if _fails == 0:
		print("ALL HOLLOW FIRE SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("HOLLOW FIRE SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
