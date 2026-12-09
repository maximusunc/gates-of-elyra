extends SceneTree
## Dev tool: a dropped connection against a REAL server. Loads the World scene, lets the gate connect, then
## (1) cuts the socket from under it and (2) fakes a heartbeat the server never answered, and checks each time
## that the world comes back by itself, with no gate: the quiet reconnect (Lobby + ReconnectPlan) and the
## heartbeat watchdog (Net + HeartbeatWatch). Needs a running, seeded server at Net's default address (see
## server/README.md). Not part of the headless suite.
##   godot --headless --path gates-of-elyra --script res://tests/e2e_reconnect.gd

const ID_PATH := "user://e2e_reconnect_id.json"
const LIMIT_S := 40.0

var _world: Node
var _net: Node
var _lobby: Node
var _hint: Label
var _fails := 0
var _phase := "boot"
var _t := 0.0
var _loads := 0
var _saw_line := false


func _process(delta: float) -> bool:
	_t += delta
	if _world == null:
		_net = root.get_node("/root/Net")
		var ident: Node = load("res://scripts/world/player_identity.gd").new()
		ident.path = ID_PATH
		root.add_child(ident)
		_net.identity = ident
		_net.save_loaded.connect(func(_c) -> void: _loads += 1)
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_lobby = _world.get_node("UI/Lobby")
		_hint = _world.get_node("UI/HintLabel")
		return false
	if _t > LIMIT_S:
		_check(false, "timed out in phase %s (loads %d, paused %s, gate: %s)" % [_phase, _loads, paused, _lobby._status.text])
		return _finish()
	if paused and (not _lobby.visible or _lobby.modulate.a < 1.0) and _hint.text.begins_with("Lost touch for a moment"):
		_saw_line = true
	match _phase:
		"boot":
			if _loads >= 1 and not paused and not _lobby.visible:
				_check(true, "connected and in the world")
				_phase = "cut"
				_saw_line = false
				_net._socket.close()   # the link drops (as when a phone sleeps or the wifi changes)
		"cut":
			if _lobby.visible and _lobby.modulate.a >= 1.0 and _lobby._retry_button.visible:
				_check(false, "the gate came up instead of reconnecting: " + _lobby._status.text)
				return _finish()
			if _loads >= 2 and not paused:
				_check(_saw_line, "a cut link paused the world with the soft line, and no gate")
				_check(true, "…and it came back by itself")
				_phase = "silent"
				_saw_line = false
				_t = 0.0
				_net._hb.sent("never", Time.get_ticks_msec() - HeartbeatWatch.REPLY_TIMEOUT_MS)
		"silent":
			if _loads >= 3 and not paused:
				_check(_saw_line, "an unanswered heartbeat dropped the link and the world paused softly")
				_check(true, "…and it came back by itself")
				return _finish()
	return false


func _check(cond: bool, label: String) -> void:
	print(("  PASS  " if cond else "  FAIL  ") + label)
	if not cond:
		_fails += 1


func _finish() -> bool:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ID_PATH))
	print("ALL RECONNECT E2E CHECKS PASSED" if _fails == 0 else "RECONNECT E2E FAILED: %d" % _fails)
	quit(_fails)
	return true
