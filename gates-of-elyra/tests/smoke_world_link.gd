extends SceneTree
## Headless smoke test for a world that breaks under you (ChannelRecovery), with no server: loads the real
## World scene (the Vale) and feeds Net the frames Phoenix sends when the server's side of our world
## crashes while the connection stays up. Checks:
##   * an old world's phx_error is ignored; our current join's is noticed;
##   * the first loss rejoins quietly: a "Reconnecting" line, the others there cleared, the world still live;
##   * a welcome brings it back ("Back in touch");
##   * breaking again soon after: the world pauses under the gate, "Something went wrong in <world>", with
##     Back to the Vale and Try again (only Try again when it's the Vale that broke);
##   * Try again, then a welcome: the gate steps aside;
##   * an "unmatched topic" answer to something we sent counts as a loss too.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_world_link.gd

const ID_PATH := "user://smoke_world_link_id.json"
const OTHER := "22222222-2222-2222-2222-222222222222"

var _world: Node
var _net: Node
var _router: Node
var _frames := 0
var _done := false
var _fails := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _done:
		return true
	if _world == null:
		_router = root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		var ident: Node = load("res://scripts/world/player_identity.gd").new()
		ident.path = ID_PATH
		root.add_child(ident)
		_net.identity = ident
		_net.prime_world_spec(_router.VALE_ID, WorldData.load_json("res://tests/world_fixtures/vale.json"))
		_router.current_world = _router.VALE_ID
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", _router.VALE_ID)
		return false
	if _frames == 3:
		_net.leave()   # no server here: drop the gate's connect attempt so it can't answer mid-test
	if _frames < 8:
		return false
	_done = true
	paused = false
	_check_flow()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ID_PATH))
	print("ALL WORLD LINK SMOKE CHECKS PASSED" if _fails == 0 else "WORLD LINK SMOKE FAILED: %d" % _fails)
	quit(_fails)
	return true


func _check(cond: bool, label: String) -> void:
	print(("  PASS  " if cond else "  FAIL  ") + label)
	if not cond:
		_fails += 1


## As if we'd joined `world_id` with join ref "7" and been welcomed.
func _in_world(world_id: String) -> void:
	_net._current_world = world_id
	_net._desired_world = world_id
	_net._world_join_ref = "7"
	_net._joined = true
	_net._join_in_flight = false
	_net._world_dead = false
	_net._recovery.reset()


func _frame(arr: Array) -> void:
	_net._handle_frame(JSON.stringify(arr))


func _crash(world_id: String) -> void:
	_frame([_net._world_join_ref, _net._world_join_ref, "world:" + world_id, "phx_error", { "reason": "channel_crash" }])


func _check_flow() -> void:
	var lobby: Node = _world.get_node("UI/Lobby")
	var hint: Label = _world.get_node("UI/HintLabel")
	var seen := { "lost": 0, "restored": 0, "broken": 0, "name": "" }
	_net.world_link_lost.connect(func(_w: String) -> void: seen["lost"] += 1)
	_net.world_link_restored.connect(func(_w: String) -> void: seen["restored"] += 1)
	_net.world_link_broken.connect(func(_w: String, n: String) -> void:
		seen["broken"] += 1
		seen["name"] = n)
	_net._world_specs[OTHER] = { "name": "Lingerlong", "spec": {}, "etag": "", "version": 1 }

	_in_world(OTHER)
	lobby.visible = false
	_frame(["3", "3", "world:someplace-else", "phx_error", { "reason": "channel_crash" }])
	_check(seen["lost"] == 0 and _net._joined, "an old world's crash is ignored")

	# A friend is here before it breaks.
	var presence: Node = _world._presence_dir
	_net.peer_joined.emit("friend-1")
	var had_friend: bool = presence._roster.has("friend-1")
	_crash(OTHER)
	_check(seen["lost"] == 1 and seen["broken"] == 0, "the first crash is retried quietly")
	_check(not _net._joined and not _net._can_send(), "…and nothing is sent to the dead world meanwhile")
	_check(hint.text.begins_with("Lost touch with the server") and hint.modulate.a > 0.9, "…saying so")
	_check(had_friend and not presence._roster.has("friend-1"), "…the others there are cleared, not left frozen")
	_check(not lobby.visible and not paused, "…and the world stays live")

	_net._dispatch("welcome", { "id": "me", "peers": [] })
	_check(seen["restored"] == 1 and _net._joined and hint.text == "Back in touch.", "a welcome brings it back")

	_crash(OTHER)
	_check(seen["broken"] == 1 and seen["name"] == "Lingerlong", "breaking again soon after gives up")
	_check(lobby.visible and paused, "…the world pauses under the gate")
	_check(String(lobby._status.text).begins_with("Something went wrong in Lingerlong"), "…naming the world")
	_check(lobby._retry_button.visible and lobby._retry_button.text == "Back to the Vale"
		and lobby._second_button.visible and lobby._second_button.text == "Try again", "…with Back to the Vale and Try again")

	lobby._on_second_pressed()
	_check(lobby._status.text == "Trying again…" and not lobby._retry_button.visible, "Try again tries again")
	_net._dispatch("welcome", { "id": "me", "peers": [] })
	_check(not paused and seen["restored"] == 2, "…and a welcome steps the gate aside")

	_crash(OTHER)
	_check(seen["broken"] == 2, "breaking straight after Try again shows the card again")

	_in_world(_router.VALE_ID)
	lobby.visible = false
	paused = false
	_crash(_router.VALE_ID)
	_crash(_router.VALE_ID)
	_check(lobby._retry_button.text == "Try again" and not lobby._second_button.visible, "when the Vale itself breaks, only Try again")

	_in_world(OTHER)
	lobby.visible = false
	paused = false
	var lost_before: int = seen["lost"]
	_frame([null, "12", "world:" + OTHER, "phx_reply", { "status": "error", "response": { "reason": "unmatched topic" } }])
	_check(seen["lost"] == lost_before + 1, "an 'unmatched topic' answer counts as a loss too")
	_frame([null, "13", "world:" + OTHER, "phx_reply", { "status": "error", "response": { "reason": "unmatched topic" } }])
	_check(seen["lost"] == lost_before + 1, "…once")
