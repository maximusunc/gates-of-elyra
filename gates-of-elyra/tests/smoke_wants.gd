extends SceneTree
## Headless smoke test for WANTS' wiring (L-6): in the real World scene the companion's mind is handed
## the places about and whether you are busy, a want it opens moves the real body, and letting one go
## reaches the body as a breath let out. Checks:
##   * the world's own places give it somewhere to want to take you;
##   * bonded, curious and with you standing about, it asks (the brain's behaviour is "want");
##   * a want you don't answer ends in the "sigh" cue, which the body shows;
##   * the debug readout carries what it wants.
## The rules themselves are unit-tested in tests/test_companion_wants.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_wants.gd

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _cues: Array = []
var _asked_at := -1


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
	var s: CompanionSelf = c._brain.get_self()
	var w: CompanionWants = s.wants
	_step += 1
	if _step == 2:
		c.reacted.connect(func(cue: String) -> void: _cues.append(cue))
		c.position = _world._player.position + Vector2(40, 0)
		s.bond = 1.0
		var player_pos: Vector2 = _world._player.position
		var list: Array = w.candidates(player_pos, c._near_places, func(_k): return false, [])
		_check(c._near_places.size() > 0 and list.size() > 0, "the world's own places give it somewhere to want to take you (%d of %d about)" % [list.size(), c._near_places.size()])
		w._consider = 0.0
		w._backoff = 0.0
		w._still = 10.0
	elif _step > 2 and _asked_at < 0:
		# Keep the itch up until the chance comes off (it is a roll, weighed up now and then).
		s.needs.curiosity = 1.0
		s.needs.energy = 1.0
		w._consider = 0.0
		if w.active():
			_asked_at = _step
			_check(w.kind == "show" and w.dest_id != "", "bonded, curious and with you standing about, it asks you along (to %s)" % w.dest_id)
		elif _step > 600:
			_check(false, "bonded, curious and with you standing about, it asks you along")
			return _finish()
	elif _asked_at >= 0 and _step == _asked_at + 3:
		_check(c._brain.behavior() == "want", "the want has the body (%s)" % c._brain.behavior())
		var d: Dictionary = c.debug_state().get("wants", {})
		_check(String(d.get("kind", "")) == "show" and d.has("backoff"), "the debug readout carries what it wants")
		w._tug = 99   # as if every tug had gone unanswered
	elif _asked_at >= 0 and _step == _asked_at + 6:
		_check(_cues.has("sigh") and c._sigh > 0.0, "a want you don't answer ends in a breath let out, which the body shows")
		_check(not w.active() and float(w.snapshot()["backoff"]) > 100.0, "and it leaves you be for a good while")
		return _finish()
	return false


func _finish() -> bool:
	if _fails == 0:
		print("ALL WANTS SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("WANTS SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
