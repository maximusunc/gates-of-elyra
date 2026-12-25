extends SceneTree
## Headless smoke test for the Bazaar's NEW LANE (docs/bazaar-revamp-design.md): the real World scene from its fixture. Its own
## director is there; the pictures, keepers and crowd are up; you and your companion are drawn in the lane's line and lit by the
## hour; you can't walk in among the goods; and only Developer mode's menu offers the way there.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_bazaar_lane.gd

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _day := Color.WHITE


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var id := WorldRouter.LANE_ID
		root.get_node("/root/Net").prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/bazaar_lane.json"))
		root.get_node("/root/WorldRouter").current_world = id
		root.get_node("/root/WorldRouter").arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		root.get_node("/root/Net").emit_signal("world_spec_unchanged", id)
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	var lane := _lane()
	match _step:
		1:
			_check(lane != null, "the lane's own director is found by its name")
			if lane == null:
				return _done()
			_world._companion.mark_met(0.0)
			_check(lane._keepers.size() == 7 and lane._walkers.size() == 8, "seven keepers are in their shops, one is out, and eight people are about")
			var in_shops := true
			for k in lane._keepers:
				in_shops = in_shops and k.position.y < -30.0
			_check(in_shops, "every keeper is behind their counter")
			_check(String(_world._player.get_meta("redrawn_in", "")) == "line" and String(_world._companion.get_meta("redrawn_in", "")) == "line", "you're both drawn in the lane's line")
			_check(_world._player.scale.x > 1.0 and _world._companion.scale.x > 1.0, "and as tall as the people there")
			lane._held = 0.0
			_world._player.position = Vector2(-20, 20)
		60:
			_day = _world._player.modulate
			lane._held = 1.0
		120:
			_check(lane.evening() == 1.0 and not _world._player.modulate.is_equal_approx(_day), "evening comes, and you're lit by it")
			_check(_world._player.modulate.a == 1.0, "and all there")
			Input.action_press("ui_up")
		240:
			Input.action_release("ui_up")
			_check(_world._player.position.y > -14.0 and _world._player.position.y < 2.0, "you can walk up to a shop, not in among its goods (%.1f)" % _world._player.position.y)
			_check(is_equal_approx(_world._camera._base_zoom, 1.35), "the camera is nearer here")
			_check(not _offers(), "nothing offers the way here in the ordinary menu")
			return _done()
	return false


func _lane() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("evening"):
			return d
	return null


func _offers() -> bool:
	for it: Dictionary in _world._gather_gear_items():
		if it["id"] == "bazaar_lane":
			return true
	return false


func _check(ok: bool, label: String) -> void:
	print("  PASS  " if ok else "  FAIL  ", label)
	_fails += 0 if ok else 1


func _done() -> bool:
	print("smoke_bazaar_lane: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(_fails)
	return true
