extends SceneTree
## Headless smoke test for a dropped connection, with no server: loads the real World scene (the Vale) and
## tells the gate (Lobby) the link dropped. Checks:
##   * a drop doesn't bring up the gate: the world pauses with a soft "Lost touch for a moment" line;
##   * the companion arriving again steps back into the world ("Back in touch."), with no gate;
##   * when every quiet try fails, the gate shows, still trying by itself (a server restart can take a
##     minute or two), with Try again; only when every patient try fails too does it stop and say so;
##   * a first connect that fails keeps trying the same way, without blaming the player's connection;
##   * leaving on purpose says so, with Come back (and doesn't reconnect by itself);
##   * Net counts a heartbeat's answer (HeartbeatWatch), so a live link isn't dropped.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_reconnect.gd

const ID_PATH := "user://smoke_reconnect_id.json"

var _world: Node
var _net: Node
var _router: Node
var _lobby: Node
var _hint: Label
var _frames := 0
var _step := 0
var _wait := 0
var _fails := 0


func _process(_delta: float) -> bool:
	_frames += 1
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
	if _wait > 0:
		_wait -= 1
		return false
	match _step:
		0: _drop()
		1: _check_quiet()
		2: _come_back()
		3: _check_back()
		4: _drop_for_good()
		5: _check_gate()
		6: _give_up()
		7: _check_gave_up()
		8: _cold_fail()
		9: _leave()
		10: _check_heartbeat()
		_:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ID_PATH))
			print("ALL RECONNECT SMOKE CHECKS PASSED" if _fails == 0 else "RECONNECT SMOKE FAILED: %d" % _fails)
			quit(_fails)
			return true
	_step += 1
	_wait = 2   # let deferred calls land
	return false


func _check(cond: bool, label: String) -> void:
	print(("  PASS  " if cond else "  FAIL  ") + label)
	if not cond:
		_fails += 1


## As if we were in the world, playing, when the link dropped by itself.
func _in_world() -> void:
	_lobby = _world.get_node("UI/Lobby")
	_hint = _world.get_node("UI/HintLabel")
	_net._left_on_purpose = false
	_net._held = ""
	_lobby.visible = false
	paused = false


func _drop() -> void:
	_in_world()
	_net.disconnected.emit()


func _check_quiet() -> void:
	_check(paused, "a drop pauses the world (nothing counts while we're off)")
	_check(not _lobby.visible, "…but the gate doesn't come up")
	_check(_hint.text.begins_with("Lost touch for a moment") and _hint.modulate.a > 0.9, "…a soft line says so")
	_check(_lobby._plan.trying(), "…and a quiet try is on its way")


func _come_back() -> void:
	_net.save_loaded.emit(null)


func _check_back() -> void:
	_check(not paused and not _lobby.visible, "the companion arriving again steps back into the world, no gate")
	_check(_hint.text == "Back in touch.", "…saying so")
	_check(not _lobby._plan.trying(), "…and the next drop gets every try again")


func _drop_for_good() -> void:
	_in_world()
	_net.disconnected.emit()
	for i in ReconnectPlan.DELAYS.size():
		_net.connection_failed.emit()


func _check_gate() -> void:
	_check(_lobby.visible and paused, "when every quiet try fails, the gate shows over the paused world")
	_check(String(_lobby._status.text) == _lobby.STILL_TRYING_DROPPED, "…saying it's still trying (%s)" % _lobby._status.text)
	_check(_lobby._plan.trying() and not _lobby._plan.quiet() and _lobby._fox.trotting, "…and it is, by itself")
	_check(_lobby._retry_button.visible and _lobby._retry_button.text == "Try again" and not _lobby._second_button.visible,
		"…with Try again for sooner")
	_check(_hint.modulate.a == 0.0, "…and the soft line is gone from over it")


func _give_up() -> void:
	for i in ReconnectPlan.PATIENT_DELAYS.size():
		_net.connection_failed.emit()


func _check_gave_up() -> void:
	_check(_lobby.visible and String(_lobby._status.text) == _lobby.GAVE_UP,
		"when every patient try fails too, it stops and says so (%s)" % _lobby._status.text)
	_check(not _lobby._plan.trying() and not _lobby._fox.trotting, "…trying no more")
	_check(_lobby._retry_button.visible and _lobby._retry_button.text == "Try again", "…until Try again")


## As if the very first connect (or a Try again) failed.
func _cold_fail() -> void:
	_net.connection_failed.emit()
	_check(String(_lobby._status.text) == _lobby.STILL_TRYING_COLD and _lobby._plan.trying(),
		"a connect that fails keeps trying by itself (%s)" % _lobby._status.text)
	_check(not "your connection" in String(_lobby._status.text).to_lower(), "…without blaming the player's connection")
	_lobby._plan.succeeded()


func _leave() -> void:
	_in_world()
	_net._left_on_purpose = true
	_net.disconnected.emit()
	_check(_lobby.visible and String(_lobby._status.text).begins_with("You've left Elyra"), "leaving on purpose says so")
	_check(_lobby._retry_button.text == "Come back" and _lobby._main_action == "come_back", "…with Come back")
	_check(not _lobby._plan.trying(), "…and nothing reconnects by itself")


func _check_heartbeat() -> void:
	_net._hb.sent("40", 1000)
	_net._handle_frame(JSON.stringify([null, "40", "phoenix", "phx_reply", { "status": "ok", "response": {} }]))
	_check(not _net._hb.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS * 2), "Net counts a heartbeat's answer")
	_net._hb.sent("41", 1000)
	_check(_net._hb.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS), "…and notices one left unanswered")
	_net._hb.reset()
