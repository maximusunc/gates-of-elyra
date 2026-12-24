extends SceneTree
## Headless smoke test for the Ruin's Paired Hall, played alone: examine the loose wedge and your companion backs
## up dragging it across the floor onto the nearer plate (it slides there, it doesn't appear); then "Go look" sends the companion to
## STAND ON the other plate (in its middle, not beside it); and each plate only counts as held once its weight has
## been on it for half a second. The wedge is shared: the server's word puts it down, and a friend's drag trails it
## behind their companion here. Only a wolf is strong enough: a rabbit tugs and gives up (the wedge only rocks), and
## a wolf shifted into a rabbit mid-drag lets go (the wedge goes back). Net isn't joined, so we read what the controller would report (occ_sent).
##   godot --headless --path gates-of-elyra --fixed-fps 60 --script res://tests/smoke_ruin_hall.gd

var _world: Node
var _frames := 0
var _phase := "boot"
var _t := 0.0
var _fails := 0
var _hall: Dictionary
var _wedge: Dictionary
var _wedge_start := Vector2.ZERO
var _wedge_path := 0     # frames on which the wedge was somewhere between its start and its plate
var _wedged_at := -1.0
var _a_sent_at := -1.0
var _on_b_at := -1.0
var _b_sent_at := -1.0
var _closest_b := INF
var _friend: Node2D
var _friend_path := 0
var _backing := 0
var _tug_max := 0.0
var _tug_faced := 0


func _process(delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(router.RUIN_ID, WorldData.load_json("res://tests/world_fixtures/ruin.json"))
		router.current_world = router.RUIN_ID
		router.arrival_portal_id = "ruin_entry"
		router.pending_transition = true
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", router.RUIN_ID)
		return false
	if _frames < 6:
		return false
	# No server here, so the lobby gate pauses the tree; let the world run so the companion really walks.
	paused = false
	_t += delta
	var ruin = _world._ruin
	match _phase:
		"boot":
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			for w in ruin._wards:
				if bool(w["is_paired"]):
					_hall = w
			for e in _world._interactables:
				if String(e.get("id", "")) == String(_hall["wedge_id"]):
					_wedge = e
			_fails += _check(not _wedge.is_empty(), "the hall's wedge is an interactable")
			_wedge_start = _wedge["pos"]
			_flash_only_at_the_hall()
			_doors_stay_open()
			_fails += _check(_hall["wedge_forms"] == ["wolf"], "only a wolf can drag the wedge")
			_world._player.position = _wedge_start + Vector2(60, 10)
			_world._companion.position = _wedge_start + Vector2(90, 20)
			_world._companion.instruct_form("rabbit")
			_fails += _check(_world._companion.current_form_species() == "rabbit", "the companion is a rabbit")
			ruin.try_examine(_wedge)
			_fails += _check(bool((_hall["drag"] as Dictionary).get("try", false)), "a rabbit goes to try anyway")
			_phase = "tug"
			_t = 0.0
		"tug":
			var off: float = (_wedge["pos"] as Vector2).distance_to(_wedge_start)
			_tug_max = maxf(_tug_max, off)
			if String((_hall["drag"] as Dictionary).get("phase", "")) == "tug" and _world._companion._back_to is Vector2:
				_tug_faced += 1
			if (_hall["drag"] as Dictionary).is_empty():
				_fails += _check(_tug_max > 0.5 and _tug_max <= 2.5, "the wedge rocks as it tugs, but doesn't move (%.1f px at most)" % _tug_max)
				_fails += _check(_tug_faced > 30, "it faced the wedge while it tugged (%d frames)" % _tug_faced)
				_fails += _check(off < 0.5, "and lies where it was after")
				_fails += _check(String(_hall["wedged"]) == "" and _world._companion._back_to == null, "nothing set, and the companion walks normally")
				# A wolf takes hold; shifted to a rabbit mid-drag it has to let go.
				_world._companion.instruct_form("wolf")
				ruin.try_examine(_wedge)
				_fails += _check(not (_hall["drag"] as Dictionary).is_empty() and not bool((_hall["drag"] as Dictionary).get("try", false)), "a wolf takes hold of it")
				_phase = "letgo"
				_t = 0.0
			elif _t > 20.0:
				_fails += _check(false, "the rabbit's tug finished in time")
				return _finish()
		"letgo":
			if float((_hall["drag"] as Dictionary).get("along", 0.0)) > 10.0:
				_world._companion.instruct_form("rabbit")
				_phase = "letgo_check"
			elif _t > 20.0:
				_fails += _check(false, "the wolf got the wedge moving in time")
				return _finish()
		"letgo_check":
			_fails += _check((_hall["drag"] as Dictionary).is_empty(), "shifted into a rabbit, it lets go")
			_fails += _check((_wedge["pos"] as Vector2).distance_to(_wedge_start) < 0.5, "and the wedge goes back where it lay")
			_fails += _check(_world._companion._back_to == null, "and it walks normally again")
			_world._companion.instruct_form("wolf")
			_world._companion.position = _wedge_start + Vector2(90, 20)
			ruin.try_examine(_wedge)
			var plate_a: Vector2 = ruin._plate_pos(_hall, "a")
			_fails += _check(not (_hall["drag"] as Dictionary).is_empty(), "examining the wedge starts a push")
			_fails += _check(String(_hall["wedged"]) == "", "the wedge is not on the plate the moment it's examined")
			_fails += _check(_wedge_start.distance_to(plate_a) > 60.0, "the wedge starts well away from its plate")
			_phase = "push"
			_t = 0.0
		"push":
			var plate_a: Vector2 = ruin._plate_pos(_hall, "a")
			var wp: Vector2 = _wedge["pos"]
			if wp.distance_to(_wedge_start) > 8.0 and wp.distance_to(plate_a) > 8.0:
				_wedge_path += 1
				var c: Node2D = _world._companion
				if c._back_to is Vector2 and (c.velocity as Vector2).length() > 6.0:
					# backing up: it faces the wedge while it moves away from it
					if (c.velocity as Vector2).dot((c._back_to as Vector2) - c.position) < 0.0:
						_backing += 1
			if _wedged_at < 0.0 and String(_hall["wedged"]) == "a":
				_wedged_at = _t
			if _a_sent_at < 0.0 and bool(_hall["wedge_set_sent"]):
				_a_sent_at = _t
			if _a_sent_at >= 0.0:
				_fails += _check(_wedged_at >= 0.0, "the wedge came to rest on plate a (after %.1f s)" % _wedged_at)
				_fails += _check(_wedge_path >= 20, "the wedge slid across the floor (%d frames on the way)" % _wedge_path)
				_fails += _check(_backing >= _wedge_path / 2, "the companion backed up facing it (%d of %d frames)" % [_backing, _wedge_path])
				_fails += _check(_world._companion._back_to == null, "and walks normally once it's down")
				_fails += _check((_wedge["pos"] as Vector2).distance_to(plate_a) <= 4.0, "it sits on the plate's middle")
				_fails += _check(_a_sent_at - _wedged_at >= 0.45, "the server is told it's down only after half a second (%.2f s)" % (_a_sent_at - _wedged_at))
				_fails += _check(not bool(_hall["occ_sent"]["a"]), "the wedge's weight is the server's to count, not reported as ours")
				ruin.try_seek()
				_fails += _check(String(_hall["assigned"]) == "b", "Go look sends the companion to the other plate")
				_phase = "stand"
				_t = 0.0
			elif _t > 25.0:
				_fails += _check(false, "the push finished in time (wedged=%s, wedge at %s)" % [_hall["wedged"], _wedge["pos"]])
				return _finish()
		"friend":
			# a friend's companion walks the wedge's line toward plate a; the wedge trails behind it
			var plate_a: Vector2 = ruin._plate_pos(_hall, "a")
			var dir: Vector2 = (plate_a - _wedge_start).normalized()
			var goal: Vector2 = plate_a + Vector2(0, 2) + dir * ruin.WEDGE_LEAD
			_friend.position = _friend.position.move_toward(goal, 60.0 * delta)
			var wp: Vector2 = _wedge["pos"]
			if wp.distance_to(_wedge_start) > 8.0 and wp.distance_to(plate_a) > 8.0:
				_friend_path += 1
				_fails += 0 if absf((_friend.position - wp).dot(dir) - ruin.WEDGE_LEAD) <= 2.0 else _check(false, "the wedge trails the friend's companion")
			if _friend.position.distance_to(goal) < 0.5:
				_fails += _check(_friend_path >= 20, "a friend's drag slides the wedge here too (%d frames)" % _friend_path)
				_fails += _check(wp.distance_to(plate_a + Vector2(0, 2)) <= 1.0, "it reaches their plate with their companion")
				ruin.try_examine(_wedge)
				_fails += _check(String(_hall["wedged"]) == "", "it isn't ours to set down")
				ruin._on_ward_state([{ "id": "paired_hall", "open": false, "plates": { "a": true, "b": false },
					"wedge": { "plate": "a", "by": "friend", "set": true } }])
				_fails += _check(String(_hall["wedged"]) == "a" and (_hall["drag"] as Dictionary).is_empty(), "the server's set puts it down for us too")
				return _finish()
			elif _t > 20.0:
				_fails += _check(false, "the friend's drag finished in time")
				return _finish()
		"stand":
			var plate_b: Vector2 = ruin._plate_pos(_hall, "b")
			var d: float = (_world._companion.position as Vector2).distance_to(plate_b)
			_closest_b = minf(_closest_b, d)
			if _on_b_at < 0.0 and d <= ruin.HALL_ON_R:
				_on_b_at = _t
			if _b_sent_at < 0.0 and bool(_hall["occ_sent"]["b"]):
				_b_sent_at = _t
			if _b_sent_at >= 0.0 and _t - _b_sent_at > 2.0:
				_fails += _check(_closest_b <= 6.0, "the companion stands ON plate b (closest %.1f px)" % _closest_b)
				_fails += _check(d <= ruin.HALL_ON_R, "and stays on it (%.1f px)" % d)
				_fails += _check(_b_sent_at - _on_b_at >= 0.45, "plate b counted only after half a second on it (%.2f s)" % (_b_sent_at - _on_b_at))
				_friend_start()
				_phase = "friend"
				_t = 0.0
			elif _t > 25.0:
				_fails += _check(false, "the companion reached plate b in time (closest %.1f px)" % _closest_b)
				return _finish()
	return false


## The great door opens with a flash of light for whoever is in the hall or at its door, and nobody elsewhere in the Ruin.
func _flash_only_at_the_hall() -> void:
	var ruin = _world._ruin
	var hall: Rect2 = _hall["region_rect"]
	_fails += _check(hall.get_area() > 0.0, "the hall knows its room")
	for spot in [[hall.get_center(), true, "in the hall"], [ruin._plate_pos(_hall, "a"), true, "on a plate"],
			[Vector2(hall.get_center().x, hall.position.y - 40.0), true, "in its doorway"],
			[Vector2(0, 1520), false, "at the way in"], [Vector2(hall.end.x + 200.0, hall.get_center().y), false, "in the next room"]]:
		_world._player.position = spot[0]
		ruin._wake_paired_hall(_hall)
		var flashes := 0
		for n in ruin.get_children():
			if n is CanvasLayer and not n.is_queued_for_deletion():
				flashes += 1
				n.free()
		_fails += _check(flashes == (1 if spot[1] else 0), "the door's flash, %s: %s" % [spot[2], "seen" if spot[1] else "not seen"])


## The server echoes our own set wedge, then the room empties (the wedge lies free again, so it goes home); then a
## friend's companion takes it up.
func _friend_start() -> void:
	var ruin = _world._ruin
	ruin._on_ward_state([{ "id": "paired_hall", "open": false, "plates": { "a": true, "b": true },
		"wedge": { "plate": "a", "by": root.get_node("/root/Net").local_id(), "set": true } }])
	_fails += _check(String(_hall["wedged"]) == "a", "the server's echo of our set wedge keeps it on plate a")
	ruin._on_ward_state([{ "id": "paired_hall", "open": false, "plates": { "a": false, "b": false }, "wedge": null }])
	_fails += _check(String(_hall["wedged"]) == "" and (_wedge["pos"] as Vector2).distance_to(_wedge_start) < 0.5, "a freed wedge goes back where it lay")
	var plate_a: Vector2 = ruin._plate_pos(_hall, "a")
	var dir: Vector2 = (plate_a - _wedge_start).normalized()
	_friend = Node2D.new()
	_friend.position = _wedge_start + dir * ruin.WEDGE_LEAD
	_world.add_child(_friend)
	ruin.peer_lookup = func(id: String) -> Node2D: return _friend if id == "friend" else null
	ruin._on_ward_state([{ "id": "paired_hall", "open": false, "plates": { "a": false, "b": false },
		"wedge": { "plate": "a", "by": "friend", "set": false } }])
	_fails += _check(bool((_hall["drag"] as Dictionary).get("remote", false)), "a friend's drag is followed here")


func _finish() -> bool:
	if _fails == 0:
		print("ALL RUIN HALL CHECKS PASSED")
		quit(0)
	else:
		print("RUIN HALL FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> int:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	return 0 if cond else 1


## Opening one door mustn't shut the last: its collider used to come back with the next one's rebuild.
func _doors_stay_open() -> void:
	var net := root.get_node("/root/Net")
	net.emit_signal("ward_state_received", [{ "id": "threshold_gate", "found": true, "open": true }])
	net.emit_signal("ward_state_received", [{ "id": "cistern_light", "found": true, "open": true }])
	for at in [Vector2(480, 464), Vector2(-480, -720)]:
		var got: Vector2 = Solids.resolve(at, _world._player._body_radius, _world._player._solids, _world._player._bounds, _world._player._margin)
		_fails += _check(got.distance_to(at) < 0.5, "you can stand in the doorway at %s with both doors open" % at)
