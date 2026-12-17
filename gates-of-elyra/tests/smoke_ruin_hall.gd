extends SceneTree
## Headless smoke test for the Ruin's Paired Hall, played alone: examine the loose wedge and your companion pushes it
## across the floor onto the nearer plate (it slides there, it doesn't appear); then "Go look" sends the companion to
## STAND ON the other plate (in its middle, not beside it); and each plate only counts as held once its weight has
## been on it for half a second. Net isn't joined, so we read what the controller would report (occ_sent).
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
			var plate_a: Vector2 = ruin._plate_pos(_hall, "a")
			_world._player.position = _wedge_start + Vector2(60, 10)
			_world._companion.position = _wedge_start + Vector2(90, 20)
			ruin.try_examine(_wedge)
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
			if _wedged_at < 0.0 and String(_hall["wedged"]) == "a":
				_wedged_at = _t
			if _a_sent_at < 0.0 and bool(_hall["occ_sent"]["a"]):
				_a_sent_at = _t
			if _a_sent_at >= 0.0:
				_fails += _check(_wedged_at >= 0.0, "the wedge came to rest on plate a (after %.1f s)" % _wedged_at)
				_fails += _check(_wedge_path >= 20, "the wedge slid across the floor (%d frames on the way)" % _wedge_path)
				_fails += _check((_wedge["pos"] as Vector2).distance_to(plate_a) <= 4.0, "it sits on the plate's middle")
				_fails += _check(_a_sent_at - _wedged_at >= 0.45, "plate a counted only after half a second (%.2f s)" % (_a_sent_at - _wedged_at))
				ruin.try_seek()
				_fails += _check(String(_hall["assigned"]) == "b", "Go look sends the companion to the other plate")
				_phase = "stand"
				_t = 0.0
			elif _t > 25.0:
				_fails += _check(false, "the push finished in time (wedged=%s, wedge at %s)" % [_hall["wedged"], _wedge["pos"]])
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
				return _finish()
			elif _t > 25.0:
				_fails += _check(false, "the companion reached plate b in time (closest %.1f px)" % _closest_b)
				return _finish()
	return false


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
