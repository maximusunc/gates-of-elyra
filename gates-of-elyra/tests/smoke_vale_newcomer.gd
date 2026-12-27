extends SceneTree
## Headless smoke test for a newcomer's first walk through the Vale (docs/worlds/vale.md), offline. They wake in their own glade with
## the Gateway asleep under its overgrowth, the round door hidden, the light held at morning and nobody else drawn. Once they have
## their companion it all stays asleep until the two of them walk down to it; then it wakes, the door can be used, others fade in, and
## going home by the door brings you back out of it. Run on its own:
##   godot --headless --fixed-fps 60 --path gates-of-elyra --script res://tests/smoke_vale_newcomer.gd

const SETTINGS := "user://settings.json"

var _world: Node
var _vale: Node
var _frames := 0
var _step := 0
var _until := 0
var _fails := 0


func _process(_delta: float) -> bool:
	_frames += 1
	var router := root.get_node("/root/WorldRouter")
	var net := root.get_node("/root/Net")
	if _world == null:
		if FileAccess.file_exists(SETTINGS):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
		net.prime_world_spec(router.VALE_ID, WorldData.load_json("res://tests/world_fixtures/vale.json"))
		router.current_world = router.VALE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", router.VALE_ID)
		return false
	if _frames < 8:
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null:
		gate.visible = false
	if _frames < _until:
		return false
	var me: Node2D = _world._player
	match _step:
		0:
			_vale = _world.get_node("Kit_vale")
			var spawn := WorldData.to_vec2(_world._world_data["player_spawn"])
			_check(me.position.distance_to(spawn) < 1.0, "someone new wakes in the glade")
			_check(spawn.distance_to(_vale._gate.position) > 450.0, "which is well away from the Gateway")
			_world._companion._brain.get_self().met = false
			_world._encounter_dir.held = true
			_world._encounter_dir._save_settled = true
			net.emit_signal("peer_joined", "friend")
			net.emit_signal("state_received", "friend", { "p": spawn + Vector2(60, 0), "pf": Vector2.DOWN, "c": spawn + Vector2(40, 10), "cl": Vector2.DOWN })
			_wait(40)
		1:
			_check(_world.is_newcomer() and _world.gate_asleep(), "until they have a companion the Gateway sleeps")
			_check(_world._gateway_hidden and _vale._gate.visible and _vale._ivy.visible, "covered over, and so is the round door")
			_check(not _world._interactables.has(_vale._door), "there's no door to tap")
			_check(_vale.evening() == 0.0, "it's morning, whatever the clock says")
			_check(_world._presence_dir.drawn_nodes().is_empty(), "nobody else is drawn")
			me.position = _vale._gate.position + Vector2(0, 40)
			_wait(30)
		2:
			_check(not _vale._waking and _world.gate_asleep(), "walking up to it alone doesn't wake it")
			me.position = WorldData.to_vec2(_world._world_data["player_spawn"])
			_world._companion.mark_met(0.0)
			_world._on_companion_found(true)
			_wait(30)
		3:
			_check(_world.gate_asleep() and _world._gateway_hidden, "with their companion found, it's asleep still")
			_check(FileAccess.get_file_as_string(SETTINGS).contains("gate_asleep"), "and would be if they left now and came back")
			_check(_world._presence_dir.drawn_nodes().is_empty(), "they have the world to themselves a little longer")
			_check(_vale.evening() == 0.0, "and it's still morning")
			me.position += Vector2(90, 90)
			_wait(10)
		4:
			_check(not _world._presence_dir._alone, "on the walk down, others can be seen again")
			_check(_world._presence_dir.drawn_nodes().size() == 2 and _world._presence_dir.drawn_nodes()[0].modulate.a < 0.9, "fading in")
			me.position = _vale._gate.position + Vector2(0, 46)
			_world._companion.position = me.position + Vector2(-26, 10)
			_wait(20)
		5:
			_check(_vale._waking and _world._gateway_hidden, "the two of them walk up and it begins to wake")
			_check(float(_vale._over.get_shader_parameter("gone")) > 0.0, "the overgrowth is drawing back")
			_wait(230)
		6:
			_check(not _world.gate_asleep() and not _world._gateway_hidden, "it's awake")
			_check(not _vale._gate.visible and not _vale._ivy.visible, "nothing covers it, or the door")
			_check(not _world._gateway["armed"] and not _world._transitioning, "and it waits for a step of their own")
			_check(not FileAccess.get_file_as_string(SETTINGS).contains("gate_asleep"), "for good")
			_check(_world._interactables.has(_vale._door), "the round door is there to tap")
			_wait(260)
		7:
			_check(not root.find_children("*", "WelcomePanel", true, false).is_empty(), "the cards follow")
			_leave_by_the_door(router)
			return _finish()
	_step += 1
	return false


func _leave_by_the_door(router: Node) -> void:
	router.gateway_departure = { "world": router.VALE_ID, "portal": "home_door" }
	_check(router.resolve_arrival(router.VALE_ID, "home_portal") == "home_door", "coming home from home is by the same door")
	var door := WorldData.to_vec2(_world._world_data["wood"]["door"])
	_world._place_arrivals(_world._world_data, "home_door")
	_check(_world._player.position.distance_to(door) < 40.0 and _world._is_clear(_world._world_data, _world._player.position), "and sets you down on its step")
	var spots := {}
	var bad := 0
	for i in 40:
		_world._place_arrivals(_world._world_data, router.HUB_GATEWAY_ID)
		var p: Vector2 = _world._player.position
		spots[Vector2i(p / 12.0)] = true
		if not _world._is_clear(_world._world_data, p) or p.distance_to(_vale._gate.position) <= _world.GATEWAY_RANGE + 12.0:
			bad += 1
	_check(spots.size() > 25 and bad == 0, "travellers arrive all over the green, clear of everything (%d places, %d bad)" % [spots.size(), bad])


func _wait(frames: int) -> void:
	_until = _frames + frames


func _finish() -> bool:
	print("ALL VALE NEWCOMER CHECKS PASSED" if _fails == 0 else "VALE NEWCOMER FAILED: %d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1
