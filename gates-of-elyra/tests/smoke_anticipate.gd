extends SceneTree
## Headless smoke test for ANTICIPATION's wiring (L-2 / L-3): the real World scene tells the companion what
## places there are and what the player does, and the companion's mind makes a guess from them. Checks:
##   * the companion knows the world's examinables, seats and way out as places, and hands its mind only the
##     ones near the player;
##   * sitting down, examining a thing and leaving by the portal are each noted as a habit;
##   * walking at a bench, the mind's guess becomes that bench.
## The rules themselves are unit-tested in tests/test_anticipate.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_anticipate.gd

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _seat_i := -1
var _seat_key := ""
var _saw_bench := false
var _walk_frames := 0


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
	# The walk up to the bench takes game time, not a count of frames: hold this step until we're nearly there.
	if _step == 69:
		var g: Dictionary = c.debug_state().get("player_goal", {})
		_saw_bench = _saw_bench or String(g.get("id", "")).begins_with("sit:fountain_bench_6_")
		_walk_frames += 1
		var seat_at: Vector2 = PlayerView.seats.seat(_seat_i)["at"]
		if not _saw_bench and _world._player.position.distance_to(seat_at) > 50.0 and _walk_frames < 3000:
			return false
	_step += 1
	match _step:
		1:
			_world._player.position = Vector2(20, 380)
		6:
			_places_checks()
		7:
			# sit on a bench
			var seats: SeatLogic = PlayerView.seats
			_seat_i = seats.index_of("fountain_bench_6_a")
			_seat_key = "sit:fountain_bench_6_a"
			_world._player.position = seats.stand_point(_seat_i)
			_world._seat_dir._age = INF
			_world._seat_dir.update(0.016)
			_world._fishing_dir._refresh_use()
			_world._fishing_dir.use_item()
		12:
			_check(_world._player.is_sitting(), "the player is sitting")
			_check(String(c.debug_state().get("habit_from", "")) == _seat_key, "sitting down is noted (%s)" % str(c.debug_state().get("habit_from", "")))
			_check(c._brain.get_self().habits.knows(c._world_id, _seat_key), "and learned as a habit of this world")
			_check((c.self_dict().get("habits", {}) as Dictionary).has("worlds"), "the habits are in the self that is saved")
		13:
			# get up, and step well away
			Input.action_press("ui_down")
		16:
			Input.action_release("ui_down")
			var seat: Dictionary = PlayerView.seats.seat(_seat_i)
			_world._player.position = (seat["at"] as Vector2) + Vector2(0, -230)
		17:
			# walk straight at the bench (from behind it: the fountain is in front)
			Input.action_press("ui_down")
		70:
			_check(_saw_bench, "walking at the bench, its guess becomes the bench")
			Input.action_release("ui_down")
		72:
			# examine something the world lists
			var entry: Dictionary = {}
			for e in _world._interactables:
				if String(e.get("id", "")) != "":
					entry = e
					break
			c.notify_interaction(entry["pos"], String(entry["id"]), entry.get("tags", []))
			_check(c._brain.get_self().habits.knows(c._world_id, "examine:" + String(entry["id"])), "examining a thing is learned as a habit")
			c.notify_interaction(Vector2.ZERO, "not_a_listed_thing", [])
			_check(not c._brain.get_self().habits.knows(c._world_id, "examine:not_a_listed_thing"), "something the world doesn't list is not")
		74:
			var portal: Dictionary = _world._portals[0]
			c.note_player_event("leave:" + String(portal["id"]))
			_check(c._brain.get_self().habits.knows(c._world_id, "leave:" + String(portal["id"])), "leaving by the portal is learned as a habit")
			return _finish()
	return false


func _places_checks() -> void:
	var c = _world._companion
	var kinds := {}
	for p in c._places:
		kinds[String(p["kind"])] = int(kinds.get(String(p["kind"]), 0)) + 1
	_check(int(kinds.get("sit", 0)) == 161, "every seat is a place it knows (%d)" % int(kinds.get("sit", 0)))
	_check(int(kinds.get("examine", 0)) > 0, "the things you can examine are places (%d)" % int(kinds.get("examine", 0)))
	_check(int(kinds.get("leave", 0)) >= 1, "and so is the way out (%d)" % int(kinds.get("leave", 0)))
	_check(c._near_places.size() > 0 and c._near_places.size() < c._places.size(),
		"its mind is handed only the places near you (%d of %d)" % [c._near_places.size(), c._places.size()])
	var far := false
	for p in c._near_places:
		far = far or (p["pos"] as Vector2).distance_to(_world._player.position) > 900.0
	_check(not far, "none of them far away")


func _finish() -> bool:
	if _fails == 0:
		print("ALL ANTICIPATE SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("ANTICIPATE SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	if label == "":
		return
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
