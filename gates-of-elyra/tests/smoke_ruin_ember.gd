extends SceneTree
## Headless smoke test for the Cistern's light (EmberGlow): woken, the ember glows in its bowl with its mote over it;
## sent to carry it, your companion takes the mote up and it goes with it, lighting it (a real 2D light, and drawn so
## the chamber's dark can't dim it); delivered, the mote eases into the brazier and goes out. Friends: a friend
## waking it lights it here too; while a friend's companion has the mote it isn't over the bowl here; our carry rides
## our identity (`carry`), and a friend's `carry` puts the same light on their companion here.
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
			# a friend breathed on it: the server says the light-ward is found
			ruin._on_ward_state([{ "id": String(_lw["id"]), "found": true, "open": false }])
			_fails += _check(bool(_lw["kindled"]), "a friend waking the ember wakes it here too")
			_phase = "friend_lit"
			_t = 0.0
		"friend_lit":
			if _t > 1.0:
				_fails += _check(ruin._ember_mote != null and ruin._ember_mote.visible and ruin._ember_bowl.visible, "and it glows here")
				# now a friend's companion takes the mote up (their identity carries it)
				_presence()._roster["friend"] = { "p": Vector2.ZERO, "pf": Vector2.DOWN, "c": Vector2.ZERO, "cl": Vector2.DOWN,
					"seen": false, "ident": { "carry": "ember" } }
				_phase = "friend_carry"
				_t = 0.0
		"friend_carry":
			if _t > 1.8:
				_fails += _check(not ruin._ember_mote.visible, "while a friend's companion has the mote, it isn't over the bowl here")
				_fails += _check(ruin._ember_bowl.visible, "though the bowl still glows")
				_presence()._roster.erase("friend")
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
				if _carried == 0:
					_fails += _check(_presence().local_carry() == "ember", "taking it up tells friends (our identity carries it)")
				_carried += 1
				var c: Vector2 = _world._companion.position
				if mote.visible and mote.position.distance_to(c + Vector2(0, -14)) < 14.0:
					_follow += 1
			elif String(_lw["carry_phase"]) == "delivered":
				_fails += _check(_carried > 30, "the companion carried it to the brazier (%d frames)" % _carried)
				_fails += _check(_follow >= _carried - 20, "the mote went with it, at its head (%d of %d frames)" % [_follow, _carried])
				_fails += _check(_presence().local_carry() == "", "and delivering it puts it down for them")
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
				# a friend's companion carrying a light, as drawn here: it wears the same glow, and loses it
				var rc := Node2D.new()
				_world.add_child(rc)
				var pair := { "companion": rc }
				_presence()._apply_remote_carry(pair, { "carry": "ember" })
				var g: Variant = pair.get("carry_glow")
				_fails += _check(g is EmberGlow and (g as Node).get_parent() == rc, "a friend's carried ember glows on their companion here")
				_presence()._apply_remote_carry(pair, { "carry": "flame" })
				_fails += _check(pair.get("carry_glow") is EmberGlow and pair.get("carry_glow") != g, "and a carried flame too")
				_presence()._apply_remote_carry(pair, { "carry": "<b>" })
				_fails += _check(not pair.has("carry_glow") and String(pair["carry"]) == "", "anything else is no light at all")
				return _finish()
	return false


func _presence() -> Node:
	return _world._presence_dir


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
