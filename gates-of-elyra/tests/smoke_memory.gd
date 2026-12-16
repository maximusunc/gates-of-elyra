extends SceneTree
## Headless smoke test for MEMORY's wiring (L-7): the real World scene tells the companion's mind where it is,
## who else's companion is near, and what was felt. Checks:
##   * arriving counts a visit to this world, and it is new ground;
##   * a director's moment (a catch) is laid down as a place, in the self that is saved;
##   * the presence director hands over other pairs' companions near ours, never a blocked player's;
##   * the debug readout carries what it recalls.
## The rules themselves are unit-tested in tests/test_companion_memory.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_memory.gd

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _fakes: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(LINGERLONG_ID, WorldData.load_json(FIXTURE))
		router.current_world = LINGERLONG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", LINGERLONG_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	var c = _world._companion
	var mem: CompanionMemory = c._brain.get_self().memory
	_step += 1
	match _step:
		2:
			_check(mem.visits(c._world_id) == 1, "arriving counts a visit to this world (%d)" % mem.visits(c._world_id))
			_check(mem.newness() == 1.0, "and it is new ground")
			c.note_moment("catch", _world._player.position)
			_check(mem.places().size() == 1, "a catch is laid down as a place")
			var saved: Dictionary = c.self_dict().get("memory", {})
			_check((saved.get("worlds", {}) as Dictionary).has(c._world_id), "in the self that is saved")
			# Two other pairs' companions beside ours; one of them belongs to someone we've blocked.
			var net := root.get_node("/root/Net")
			net._friends = { "blocked": ["peer_blocked"] }
			for id in ["peer_ok", "peer_blocked"]:
				var n := Node2D.new()
				n.position = c.position + Vector2(60, 0)
				_world.add_child(n)
				_fakes.append(n)
				_world._presence_dir._remote_pairs[id] = { "companion": n, "tier": 0, "awake": true }
			var near: Array = _world._presence_dir.companions_near(c.position, 300.0)
			_check(near.size() == 1 and String(near[0]["id"]) == "peer_ok", "the presence director names the companions near ours, never a blocked player's")
			_check(_world._presence_dir.companions_near(c.position + Vector2(2000, 0), 300.0).is_empty(), "and none that are far away")
			for id in ["peer_ok", "peer_blocked"]:
				_world._presence_dir._remote_pairs.erase(id)
			_check(c._others_source.is_valid(), "the companion knows who to ask")
			c.set_others_source(func(p: Vector2, _r: float) -> Array: return [{ "id": "peer_ok", "pos": p + Vector2(60, 0) }])
			c._others_accum = 10.0
		6:
			_check(c._others.size() == 1, "its mind is handed them (%d)" % c._others.size())
			var d: Dictionary = c.debug_state().get("memory", {})
			_check(d.has("favourite") and d.has("newness") and int(d.get("places", 0)) == 1, "the debug readout carries what it recalls")
			c.set_others_source(_world._presence_dir.companions_near)
			for n in _fakes:
				n.queue_free()
			root.get_node("/root/Net")._friends = {}
			return _finish()
	return false


func _finish() -> bool:
	if _fails == 0:
		print("ALL MEMORY SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("MEMORY SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
