extends SceneTree
## Dev tool: a brand-new player's first visit, on a REAL dev server. They wake in the Vale's glade, meet their companion, walk down, the
## Gateway wakes, they go home by the round door and come back out of it. Not part of the headless suite (it needs the server).
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path gates-of-elyra --script res://tests/e2e_newcomer.gd -- ws://127.0.0.1:4000/ws

var _net: Node
var _router: Node
var _step := 0
var _began := 0
var _since := 0
var _fails := 0


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if _net == null:
		_net = root.get_node("/root/Net")
		_router = root.get_node("/root/WorldRouter")
		_net.connected.connect(func() -> void:
			_router.current_world = _router.VALE_ID
			_router.arrival_portal_id = ""
			change_scene_to_file("res://scenes/world.tscn"), CONNECT_ONE_SHOT)
		_net.connect_to(OS.get_cmdline_user_args()[0])
		_began = now
		return false
	if now - _began > 45000:
		_ok(false, "in time (stuck at step %d; %s; built %s)" % [_step, current_scene, current_scene.get("_world_built") if current_scene != null else null])
		return _finish()
	var w := current_scene
	if w == null or not w.get("_world_built") or w.get("_transitioning"):
		_since = now
		return false
	var here: String = _router.current_world
	var vale: Node = w.get_node_or_null("Kit_vale")
	if _step in [0, 1, 2, 4] and (here != _router.VALE_ID or vale == null):
		return false
	match _step:
		0:
			if not w._encounter_dir.is_settled():
				_since = now
			if now - _since < 100:
				return false
			_ok(w.is_newcomer() and w.gate_asleep(), "someone new wakes, and the Gateway sleeps")
			_ok(w._player.position.distance_to(WorldData.to_vec2(w._world_data["player_spawn"])) < 40.0, "in the glade")
			_ok(vale.evening() == 0.0, "in the morning")
			_close(w)
			w._companion.mark_met(0.0)
			w._on_companion_found(true)
			_next(now)
		1:
			if now - _since < 800:
				return false
			w._player.position = vale._gate.position + Vector2(0, 46)
			w._companion.position = w._player.position + Vector2(-26, 10)
			_next(now)
		2:
			if w.gate_asleep():
				return false
			_ok(not w._gateway_hidden, "they walk up together and it wakes")
			_close(w)
			w._player.position = vale._door["pos"] + Vector2(0, 12)
			w._invalidate_nearest()
			var near: int = w._nearest_interactable()
			_ok(near >= 0 and String(w._interactables[near].get("id", "")) == "home_door", "the round door offers itself")
			w._try_interact()
			_next(now)
		3:
			if not here.contains("home"):
				return false
			if now - _since < 1500:
				return false
			_ok(here == _router.home_id(_net.local_id()), "it leads to their own home")
			var way: Dictionary = {}
			for p in w._portals:
				way = p
			w.travel_to(way["target_world"], way.get("target_portal", ""), "")
			_next(now)
		4:
			if now - _since < 1500:
				return false
			_ok(w._player.position.distance_to(WorldData.to_vec2(w._world_data["wood"]["door"])) < 50.0, "and coming back they step out of it")
			_ok(not w.gate_asleep() and w._companion.is_met(), "the Gateway's awake for good")
			return _finish()
	return false


func _close(w: Node) -> void:
	for s in w.get_node("UI").get_children():
		if s is CozySheet:
			s.closed.emit()
			s.queue_free()


func _next(now: int) -> void:
	_step += 1
	_since = now


func _finish() -> bool:
	print("NEWCOMER'S VISIT FINE" if _fails == 0 else "NEWCOMER'S VISIT FAILED: %d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true


func _ok(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1
