extends SceneTree
## Headless smoke test for LINGERLONG's "living there" (docs/worlds/lingerlong.md). Loads the real World scene from
## the fixture and checks every piece is up:
##   * the one world-kit piece, from the spec: the daily finds (the saved seat and the birthday cake), and the
##     gestures; and none of Dozewood's set-up re-skinned;
##   * Lingerlong's own director (mechanics/worlds/lingerlong.gd): the fountain's jets rise with company, a wave
##     answered is waving back, a birthday puts up the decorations (and takes them down), and sitting at the pool's
##     edge lets the evening come and the view drift out, then home again.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_lingerlong_living.gd

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(LINGERLONG_ID, _spec)
		router.current_world = LINGERLONG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", LINGERLONG_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_kit_checks()
		2:
			_fountain_checks()
		3:
			_wave_checks()
		4:
			_birthday_checks()
		5:
			_sunset_checks()
			return _finish()
	return false


func _ll():
	for d in _world._kit_dirs:
		if d.has_method("at_pool_edge"):
			return d
	return null


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


func _kit_checks() -> void:
	_check(_ll() != null and _daily() != null, "Lingerlong's own director and the kit's daily finds are both there")
	var keys: Array = (_spec["items"] as Array).map(func(i: Dictionary) -> String: return String(i["key"]))
	_check(keys.size() == 7 and keys[0] == "ll_cake_slice" and keys.has("ll_starfizz"), "the lounge's own things, a slice of cake and six drinks: %s" % [keys])
	_check(int(_spec["items"][0]["id"]) == 1202, "in Lingerlong's own item range")
	# none of Dozewood's set-up, re-skinned: no fire, chimes, lamps, garden bed or things to pick up
	var hang: Dictionary = _spec["hangout"]
	_check(not hang.has("fire") and not hang.has("chimes") and not hang.has("lamps") and not hang.has("garden")
		and not _spec.has("pickups"), "no gathering fire, chimes, lamps, bed or pickups here")
	_check(_world._hangout_dir.fire_view() == null and not _world._lamp_dir.active(), "...and none built")
	var finds: Array = hang["daily_finds"]
	var fk: Array = finds.map(func(f: Dictionary) -> String: return String(f["key"]))
	_check(fk == ["ll_saved_seat", "ll_birthday_cake"], "the saved seat and the birthday cake are the finds")
	for f in finds:
		var c := int(f.get("coins", 0))
		_check(c >= 3 and c <= 5, "%s pays a few coins (%d)" % [f["key"], c])
	_check((finds[0]["spots"] as Array).size() >= 12, "any bench round the fountain or lounger by the pool can be saved")
	_check(hang["gestures"] == ["wave", "yawn"], "you can wave and yawn while you sit")


func _fountain_checks() -> void:
	var ll = _ll()
	var fountain: FountainView = _world.fountain_view()
	_check(fountain != null, "the wishing fountain is there")
	for _k in 400:
		fountain._process(0.05)
	_check(ll.sitters() == 0 and ll.company() == 0.0 and fountain.swelling() == 0.0, "nobody round it: the jets as they are")
	var i: int = PlayerView.seats.index_of("fountain_bench_2_a")
	_world._seat_dir.sit_on(i)
	for _k in 120:
		ll.update(0.05)
	_check(ll.sitters() == 1, "sat on the bench ring, you count")
	_check(is_equal_approx(ll.company(), 0.25), "one sitter is a quarter of the company (%.2f)" % ll.company())
	_check(fountain.swelling() > 0.2, "and the jets stand taller for it (%.2f)" % fountain.swelling())
	_check(ll._said.has("fountain_sit"), "the fountain is explained once")
	_world._player.stand_up()
	for _k in 40:
		ll.update(0.05)
	_check(ll.sitters() == 0 and ll.company() > 0.1, "up again: the fountain settles slowly, not all at once (%.2f)" % ll.company())


func _wave_checks() -> void:
	var ll = _ll()
	var before: int = ll.answered
	ll._on_my_gesture("wave")
	_net.emit_signal("gestured", "peer-1", "wave")
	_check(ll.answered == before + 1, "a friend's wave just after yours is waving back")
	ll._clock += 100.0
	_net.emit_signal("gestured", "peer-1", "wave")
	_check(ll.answered == before + 1, "a wave long after isn't")
	_net.emit_signal("gestured", "peer-1", "yawn")
	ll._on_my_gesture("yawn")
	_check(ll.answered == before + 1, "a yawn isn't a wave")


func _birthday_checks() -> void:
	var ll = _ll()
	var rule: Dictionary = {}
	for f in _spec["hangout"]["daily_finds"]:
		if String(f["key"]) == "ll_birthday_cake":
			rule = f.get("rule", {})
	_check(not rule.is_empty() and rule.has("occasional"), "the cake has an occasional rule (about one day in eight)")
	ll.set_birthday(false)
	_check(ll.party_nodes().is_empty(), "an ordinary day: no decorations")
	ll.set_birthday(true)
	var balloons := 0
	var table := false
	var bunting := false
	for n in ll.party_nodes():
		if String(n.name).begins_with("LLBalloon"):
			balloons += 1
		table = table or String(n.name) == "LLCakeTable"
		bunting = bunting or String(n.name) == "LLBunting"
	_check(balloons == (_spec["lingerlong"]["birthday"]["balloons"] as Array).size() and balloons > 0, "balloons tied at the benches (%d)" % balloons)
	_check(table and bunting, "a cake on its table and bunting across the promenade")
	_world._player.position = WorldData.to_vec2(_spec["lingerlong"]["birthday"]["near"])
	for _k in 8:
		ll.update(0.05)
	_check(ll._said.has("birthday:%d" % ll.kit.today()), "walking in, the party is noticed")
	ll.set_birthday(false)
	_check(ll.party_nodes().is_empty(), "and taken down when the day is over")


func _sunset_checks() -> void:
	var ll = _ll()
	_check(not ll.at_pool_edge() and ll.evening() == 0.0, "away from the pool it is the plaza's afternoon")
	ll._night.lie_for = 0.2
	ll._night.fade_in = 0.5
	ll._night.linger = 0.3
	ll._night.fade_out = 0.4
	var i: int = PlayerView.seats.index_of("pool_edge_3")
	_check(i >= 0, "the pool's edge is a seat")
	_world._seat_dir.sit_on(i)
	_check(ll.at_pool_edge(), "sat there")
	for _k in 60:
		ll.update(0.05)
	_check(ll.evening() > 0.99, "the evening comes (%.2f)" % ll.evening())
	_check(ll.view() > 0.5, "and the view drifts out toward the edge (%.2f)" % ll.view())
	var ground = _world._world_art.plaza_ground()
	_check(ground != null and ground._held > 0.99, "the sky holds the evening on your screen")
	_world._player.stand_up()
	_check(not ll.at_pool_edge(), "up again")
	for _k in 200:
		ll.update(0.05)
	_check(ll.evening() == 0.0 and ll.view() == 0.0, "the afternoon comes back and the view comes home (%.2f, %.2f)" % [ll.evening(), ll.view()])
	_check(ground != null and ground._held == 0.0, "the sky lets go")


func _finish() -> bool:
	if _fails == 0:
		print("ALL LINGERLONG LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("LINGERLONG LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
