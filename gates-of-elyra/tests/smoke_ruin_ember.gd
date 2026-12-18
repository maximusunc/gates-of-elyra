extends SceneTree
## Headless smoke test for the Cistern's light (EmberGlow): woken, the ember glows in its bowl with its mote over it;
## sent to carry it, your companion takes the mote up and it goes with it, lighting it (a real 2D light, and drawn so
## the chamber's dark can't dim it); delivered, the mote eases into the brazier and goes out.
##   godot --headless --path gates-of-elyra --fixed-fps 60 --script res://tests/smoke_ruin_ember.gd

var _world: Node
var _frames := 0
var _phase := "boot"
var _t := 0.0
var _fails := 0
var _lw: Dictionary
var _follow := 0
var _carried := 0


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
				if bool(w["is_light"]):
					_lw = w
			_world._player.position = (_lw["source"] as Vector2) + Vector2(100, 60)
			_world._companion.position = (_lw["source"] as Vector2) + Vector2(130, 70)
			_fails += _check(ruin._ember_mote == null, "no glow before the ember is woken")
			for e in _world._interactables:
				if String(e.get("id", "")) == String(_lw["source_id"]):
					ruin.try_examine(e)
			_fails += _check(bool(_lw["kindled"]), "examining the ember wakes it")
			_phase = "lit"
			_t = 0.0
		"lit":
			if _t > 1.0:
				var mote: EmberGlow = ruin._ember_mote
				_fails += _check(mote != null and mote.visible, "the woken ember's mote glows")
				_fails += _check(mote.position.distance_to((_lw["source"] as Vector2) + Vector2(0, -16)) < 2.0, "over its bowl")
				_fails += _check(ruin._ember_bowl.visible, "and the bowl glows under it")
				var halo := mote.get_child(1) as Sprite2D
				_fails += _check((halo.material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "drawn so the dark can't dim it")
				_fails += _check(mote.get_child(0) is PointLight2D, "and it lights what is round it")
				ruin.try_seek()
				_fails += _check(String(_lw["carry_phase"]) == "to_source", "Go look sends the companion for it")
				_phase = "carry"
				_t = 0.0
		"carry":
			var mote: EmberGlow = ruin._ember_mote
			if String(_lw["carry_phase"]) == "to_brazier":
				_carried += 1
				var c: Vector2 = _world._companion.position
				if mote.visible and mote.position.distance_to(c + Vector2(0, -14)) < 14.0:
					_follow += 1
			elif String(_lw["carry_phase"]) == "delivered":
				_fails += _check(_carried > 30, "the companion carried it to the brazier (%d frames)" % _carried)
				_fails += _check(_follow >= _carried - 20, "the mote went with it, at its head (%d of %d frames)" % [_follow, _carried])
				ruin._on_ward_state([{ "id": String(_lw["id"]), "found": true, "open": true }])
				_phase = "delivered"
				_t = 0.0
			if _t > 30.0:
				_fails += _check(false, "the carry finished in time (phase %s)" % _lw["carry_phase"])
				return _finish()
		"delivered":
			if _t > 2.0:
				var mote: EmberGlow = ruin._ember_mote
				_fails += _check(not mote.visible, "delivered, the mote goes out")
				_fails += _check(mote.position.distance_to((_lw["plate"] as Vector2) + Vector2(0, -20)) < 12.0, "into the brazier")
				return _finish()
	return false


func _finish() -> bool:
	if _fails == 0:
		print("ALL RUIN EMBER CHECKS PASSED")
		quit(0)
	else:
		print("RUIN EMBER FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> int:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	return 0 if cond else 1
