extends SceneTree
## Headless smoke test for DOZEWOOD's Lamp Round (docs/dozewood-replay-design.md, "Third pass", C; issue #183).
## Loads the real World scene from the fixture and checks:
##   * every hanging lamp is on the examine list once, and they all start dim;
##   * beside a dim lamp Use says "Light", and a touch sends `light_lamp` (but lights nothing until the server says);
##   * from afar a tap only says how, and sends nothing;
##   * the server's `lamp_lit` lights it (its light eases warm), for anyone's touch;
##   * a lamp dims once its time is up;
##   * the join's `lamps` is exactly what's warm, and a rebuilt world picks it up again;
##   * out walking, your companion notices a dim lamp now and then;
##   * and that a tree chopped here gives feathers, not wood.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_lamps.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"
const L := "drowse_landing_dz_hanging_lamp_2"
const M := "drowse_landing_dz_hanging_lamp_3"
const N := "moss_hollows_dz_hanging_lamp_0"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _sent: Array = []
var _wait_until := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json(FIXTURE))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	if Time.get_ticks_msec() < _wait_until:
		return false
	_step += 1
	match _step:
		1:
			_layout_checks()
		3:
			_touch_checks()
		5:
			_lit_checks()
			_wait_until = Time.get_ticks_msec() + 1300
		6:
			_warm_light_checks()
			_wait_until = Time.get_ticks_msec() + 700
		8:
			_dimmed_checks()
		9:
			_join_checks()
		10:
			_notice_checks()
			_feather_checks()
			return _finish()
	return false


## This wood's trees are stuffed: chop one and out come feathers, not wood.
func _feather_checks() -> void:
	var net := root.get_node("/root/Net")
	var i := 0
	while _world._scenery.spec_tree(i) == null or _world._scenery.spec_tree(i).is_great:
		i += 1
	var tree: TreeView = _world._scenery.spec_tree(i)
	_check(tree.stuffing != null and tree.stuffing.get_width() > 12, "its trees are stuffed with feathers")
	tree.shake()
	_check(tree._bites.size() == 1, "a bite of the axe lets some out")
	net._dispatch("harvested", { "id": "t%d" % i, "left_ms": 60000, "by": net.local_id() })
	net._dispatch("harvest_got", { "id": "t%d" % i, "key": "dz_feather", "name": "Pillow Feather", "count": 2, "total": 5 })
	_check(tree.felled, "the tree goes down")
	_check(_world.hint_text() == "Feathers everywhere! +2 pillow feathers (you have 5).", "and you're told it was feathers (%s)" % _world.hint_text())
	_check(ItemIcon.item_texture("dz_feather") != null, "a feather has its picture in the bag")


func _ld():
	return _world._lamp_dir


func _layout_checks() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	var ld = _ld()
	_check(ld.active(), "Dozewood has the lamp round")
	var r: LampRound = ld.lamp_round()
	_check(r.size() >= 40, "every hanging lamp is one (%d)" % r.size())
	var entries: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("lamp"))
	var landing: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return String(e.get("id", "")) == "landing_lamp")
	_check(entries.size() == r.size(), "each can be tapped or examined (%d)" % entries.size())
	_check(landing.size() == 1 and landing[0].has("lamp"), "the landing's own lamp is tagged, not doubled")
	_check(r.warm_ids(Time.get_ticks_msec()).is_empty(), "they all start dim")
	var idx := int(ld._index[L])
	_check(String(_world._world_art._interactables[idx]["type"]) == "dz_hanging_lamp", "a lamp's light is its own prop's")
	_check(is_zero_approx(_world._world_art.prop_warmth(idx)), "resting, it glows faintly")
	ld.send_light = func(id: String) -> void: _sent.append(id)
	_world._player.position = r.position_of(L) + Vector2(0, 18)
	_world._companion.position = r.position_of(L) + Vector2(30, 24)


func _touch_checks() -> void:
	var ld = _ld()
	var r: LampRound = ld.lamp_round()
	ld._ask(true)   # the "which dim lamp is in reach?" answer is cached a quarter-second at a time: ask it now
	var a: Dictionary = ld.place_action()
	_check(String(a.get("verb", "")) == "Light", "beside a dim lamp, Use says Light")
	ld.place_use()
	_check(_sent == [L], "a touch sends light_lamp for it")
	_check(not ld.is_warm(L), "...but it lights only when the server says")
	var far: Dictionary = _world._interactables.filter(func(e: Dictionary) -> bool: return String(e.get("lamp", "")) == N)[0]
	_check(ld.on_entry(far) and _sent == [L], "a tap on a lamp far off sends nothing (it says how)")
	_check(r.position_of(N).distance_to(_world._player.position) > 200.0, "(that one is far off)")


func _lit_checks() -> void:
	var ld = _ld()
	var net := root.get_node("/root/Net")
	net._my_id = "me"
	net._dispatch("lamp_lit", { "id": L, "left_ms": 600000, "by": "me" })
	_check(ld.is_warm(L), "the server's lamp_lit lights it")
	_check(ld._lit_any, "and the first one you light says a little more")
	_check(ld.place_action().is_empty(), "a warm lamp doesn't offer Light")
	net._dispatch("lamp_lit", { "id": M, "left_ms": 400, "by": "friend" })
	_check(ld.is_warm(M), "a friend's touch lights one here too")
	net._dispatch("lamp_lit", { "id": "hammock_1", "left_ms": 400, "by": "friend" })
	_check(not ld.is_warm("hammock_1"), "only a lamp lights")


func _warm_light_checks() -> void:
	var ld = _ld()
	var w: float = _world._world_art.prop_warmth(int(ld._index[L]))
	_check(w > 0.95, "its light has eased warm (%.2f)" % w)


func _dimmed_checks() -> void:
	var ld = _ld()
	_check(not ld.is_warm(M), "once its time is up, it dims")
	var it: Dictionary = _world._world_art._interactables[int(ld._index[M])]
	_check(is_zero_approx(float(it.get("warm_to", -1.0))), "its light eases back to rest")
	_check(ld.is_warm(L), "the other stays warm")


func _join_checks() -> void:
	var ld = _ld()
	var net := root.get_node("/root/Net")
	net._dispatch("lamps", { "lit": [{ "id": N, "left_ms": 500000 }], "warm_ms": 600000 })
	_check(ld.is_warm(N) and not ld.is_warm(L), "the join's lamps is exactly what's warm")
	_check(is_equal_approx(float(_world._world_art._interactables[int(ld._index[N])]["warm_to"]), 1.0), "and it shows")
	ld.configure(_world._world_data)
	_check(ld.is_warm(N) and not ld.is_warm(L), "a rebuilt world picks the warm lamps up again")


func _notice_checks() -> void:
	var ld = _ld()
	var r: LampRound = ld.lamp_round()
	_world._player.position = r.position_of(L) + Vector2(0, 60)
	ld._speed = 60.0
	var noticed := false
	for k in 40:
		ld._since_notice = INF
		ld._maybe_notice()
		if not ld._noticed.is_empty():
			noticed = true
			break
	_check(noticed, "out walking, your companion notices a dim lamp nearby now and then")
	var id := String(ld._noticed.keys()[0]) if noticed else ""
	_check(id != "" and not ld.is_warm(id), "(a dim one)")
	ld._since_notice = 0.0
	var before: int = ld._noticed.size()
	ld._maybe_notice()
	_check(ld._noticed.size() == before, "but not again straight away")


func _finish() -> bool:
	if _fails == 0:
		print("ALL LAMP ROUND SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("LAMP ROUND SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
