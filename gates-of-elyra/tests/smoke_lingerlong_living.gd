extends SceneTree
## Headless smoke test for LINGERLONG's "living there" (docs/worlds/lingerlong.md). Loads the real World scene from
## the fixture and checks every piece is up:
##   * the world kit's pieces, from the spec: the fountain's glow round the bench ring and the gestures, the prisms to
##     turn, the blossoms and the Nobodies' vases, the saved seat and the birthday cake;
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
	_check(keys == ["ll_frangipani", "ll_jasmine", "ll_cake_slice"], "the plaza's own things: %s" % [keys])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1200 and int(i["id"]) <= 1219
	_check(ids_ok, "in Lingerlong's own item range")
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == (_spec["pickups"] as Array).size() and picks.size() >= 20, "blossoms and jasmine lie by the planters (%d)" % picks.size())
	var fv: FireView = _world._hangout_dir.fire_view()
	_check(fv != null, "the fountain has its glow")
	_check(fv != null and fv.get_parent() == _world._world_art, "...lying on the floor, under everyone")
	var benches := 0
	for s in _spec["seats"]:
		if String(s["id"]).begins_with("fountain_bench_"):
			benches += 1
	_check(benches >= 10, "the fountain benches ring it (%d places)" % benches)
	var ld = _world._lamp_dir
	_check(ld.active() and ld.lamp_round().size() == 11, "eleven prisms on their stands (%d)" % ld.lamp_round().size())
	var lamps: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp"))
	_check(lamps.size() == 11, "each one a prism to turn")
	_check(_world._garden_dir._seed_keys.has("ll_frangipani") and _world._garden_dir._seed_keys.has("ll_jasmine"),
		"the Nobodies' vases take blossoms and jasmine")
	var bed: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("garden_spot"))
	_check(bed.size() == 8, "a vase by every Nobody (%d)" % bed.size())
	var finds: Array = _spec["hangout"]["daily_finds"]
	var fk: Array = finds.map(func(f: Dictionary) -> String: return String(f["key"]))
	_check(fk == ["ll_saved_seat", "ll_birthday_cake"], "the saved seat and the birthday cake are the finds")
	for f in finds:
		var c := int(f.get("coins", 0))
		_check(c >= 3 and c <= 5, "%s pays a few coins (%d)" % [f["key"], c])
	var gestures: Array = _spec["hangout"]["gestures"]
	_check(gestures.has("wave") and gestures.has("hum"), "you can wave and hum while you sit")


func _fountain_checks() -> void:
	var ll = _ll()
	var fountain: FountainView = _world.fountain_view()
	_check(fountain != null, "the wishing fountain is there")
	var fire: FireView = _world._hangout_dir.fire_view()
	# (the glow only works while it's on screen: stand by it)
	fire._check = 999.0
	fire.visible = true
	# nobody round it: the glow dies away to nothing
	fire.set_warmth(0.0)
	for _k in 120:
		fire._process(0.05)
	for _k in 200:
		fountain._process(0.05)
	var before := fountain.swelling()
	_check(fire.warmth() < 0.01 and before < 0.01, "with nobody round it, no glow and the jets as they are")
	# three sitting round it (what the hangout sets from who is drawn seated on the bench ring)
	fire.set_warmth(0.6)
	for _k in 60:
		fire._process(0.05)
	for _k in 8:
		ll.update(0.05)
	_check(fire.warmth() > 0.0, "with company round it the glow comes up (%.2f)" % fire.warmth())
	_check(fountain.swelling() > before, "and the jets stand taller with it (%.2f -> %.2f)" % [before, fountain.swelling()])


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
