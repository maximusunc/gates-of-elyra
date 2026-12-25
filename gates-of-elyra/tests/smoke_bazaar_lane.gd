extends SceneTree
## Headless smoke test for the NEW BAZAAR (docs/bazaar-revamp-design.md): the real World scene from its fixture. Its own director
## is there; the pictures, keepers and crowd are up; you and your companion are drawn in its line and lit by the hour; you can't
## walk in among the goods, and can walk up the stairs; a keeper puts up their board, walks off and comes back; and only
## Developer mode's menu offers the way there.
## Run on its own:
##   godot --headless --fixed-fps 60 --path gates-of-elyra --script res://tests/smoke_bazaar_lane.gd

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _day := Color.WHITE
var _held_ms := 0       # the hour the clock is held at: a busy machine mustn't let the keeper get ahead of us
var _trip := 0          # when the tea seller next sets off, ms


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var id := WorldRouter.LANE_ID
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/bazaar_lane.json"))
		root.get_node("/root/WorldRouter").current_world = id
		root.get_node("/root/WorldRouter").arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", id)
		return false
	paused = false
	if _held_ms > 0:
		_net._clock_offset_ms += float(_held_ms - _net.server_unix_ms())
	if _frames < 8:
		return false
	_step += 1
	var lane := _lane()
	match _step:
		1:
			_check(lane != null, "the Bazaar's own director is found by its name")
			if lane == null:
				return _done()
			_world._companion.mark_met(0.0)
			_check(lane._keepers.size() == 16 and lane._walkers.size() >= 16, "sixteen keepers, and people about on every terrace")
			_check(String(_world._player.get_meta("redrawn_in", "")) == "line" and String(_world._companion.get_meta("redrawn_in", "")) == "line", "you're both drawn in its line")
			_check(_world._player.scale.x > 1.0 and _world._companion.scale.x > 1.0, "and as tall as the people there")
			lane._held = 0.0
			_world._player.position = Vector2(-20, 20)
			_clear_of_everyone()
			_trip = _sets_off("tea")
			_check(_trip > 0, "the tea seller steps out now and then")
			_at_ms(_trip - 1000)
		20:
			var k := _keeper("tea")
			_check(k.get_parent() == k.inside and k.position == k.home and not k.board.visible, "until then they're behind their counter, no board up")
			_at_ms(_trip + 1200)
		40:
			_check(_keeper("tea").cell.x % 4 == 2, "they bend down for their board")
			_at_ms(_trip + 3300)
		60:
			var k := _keeper("tea")
			_check(k.board.visible and k.board.up == 1.0 and k.position == k.home, "and stand it on the counter, and are still there")
			_day = _world._player.modulate
			_at_ms(_trip + 9000)
			lane._held = 1.0
		120:
			var k := _keeper("tea")
			_check(k.get_parent() == _world.find_child("Scenery", true, false) and k.position.distance_to(k.home) > 60.0 and k.board.visible, "then they've walked off among everyone, the board still up")
			_check(lane.evening() == 1.0 and not _world._player.modulate.is_equal_approx(_day), "evening comes, and you're lit by it")
			_check(_world._player.modulate.a == 1.0, "and all there")
			_at_ms(_trip + int(KeeperRounds.trip(lane._rounds, "tea", _trip)["total_ms"]) + 1500)
			Input.action_press("ui_up")
		240:
			Input.action_release("ui_up")
			var k := _keeper("tea")
			_check(k.get_parent() == k.inside and k.position == k.home and not k.board.visible, "and in the end they're back, and the board is down")
			_check(_world._player.position.y > -28.0 and _world._player.position.y < 2.0, "you can walk up to a shop, not in among its goods (%.1f)" % _world._player.position.y)
			_check(is_equal_approx(_world._camera._base_zoom, 1.35), "the camera is nearer here")
			_check(not _offers(), "nothing offers the way here in the ordinary menu")
			_world._player.position = Vector2(-212, 20)
			Input.action_press("ui_up")
		420:
			Input.action_release("ui_up")
			_check(_world._player.position.y < -190.0, "the stairs take you up to Makers' Row (%.1f)" % _world._player.position.y)
			return _done()
	return false


## The next time `shop`'s keeper sets off, ms.
func _sets_off(shop: String) -> int:
	var rounds: Dictionary = _lane()._rounds
	var from: int = _net.server_unix_ms()
	for i in 6000:
		var t := KeeperRounds.trip(rounds, shop, from + i * 30000)
		if not t.is_empty():
			return from + i * 30000 - int(t["elapsed_ms"])
	return 0


func _at_ms(ms: int) -> void:
	_held_ms = ms
	_net._clock_offset_ms += float(ms - _net.server_unix_ms())


func _keeper(shop: String) -> Node2D:
	for k in _lane()._keepers:
		if k.shop == shop:
			return k
	return null


func _clear_of_everyone() -> void:
	_world._companion.position = _world._player.position + Vector2(-30, 10)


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
