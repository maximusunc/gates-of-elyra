extends SceneTree
## Headless smoke test for LOFTREACH's "living up there" (docs/worlds/loftreach.md). Loads the real World scene from the
## fixture and checks every piece is up:
##   * the world kit's plain parts, from the spec: the kite stakes as lamps, the lost kite as a daily find, the two
##     hammocks over the drop;
##   * Loftreach's own director (mechanics/worlds/loftreach.gd): a kite let out climbs (and folds again); the wind turns
##     every vane toward the lost kite's island edge and the cloud sea drifts with it; the day's cloud picture hangs over
##     its island, and once the bird has read it the tuft shows there (Use says Take, the hook is asked, the server's
##     word puts it away); lying in a hammock drifts the view out over the drop and parts the cloud on the world below;
##     a bridge gives under a foot.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_loftreach_living.gd

const LOFTREACH_ID := "12121212-1212-1212-1212-121212121212"
const FIXTURE := "res://tests/world_fixtures/loftreach.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _wait := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []
var _stake := ""


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(LOFTREACH_ID, _spec)
		router.current_world = LOFTREACH_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", LOFTREACH_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_kit_checks()
		2:
			_kite_up()
			_wait = 40
		3:
			_kite_checks()
		4:
			_wind_checks()
		5:
			_cloud_checks()
		6:
			_drop_checks()
		7:
			_bridge_checks()
			return _finish()
	return false


func _lr():
	for d in _world._kit_dirs:
		if d.has_method("picture_center"):
			return d
	return null


func _kit_checks() -> void:
	var lr = _lr()
	_check(lr != null, "Loftreach's own director is there")
	lr.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	var keys: Array = (_spec["items"] as Array).map(func(i: Dictionary) -> String: return String(i["key"]))
	_check(keys == ["lr_cloudwool", "lr_lost_kite"], "Loftreach's own things: %s" % [keys])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1220 and int(i["id"]) <= 1239
	_check(ids_ok, "in Loftreach's own item range")
	_check(lr._stakes.size() == 6, "six kite stakes on the green (%d)" % lr._stakes.size())
	_check(lr.vane_count() >= 3, "every vane has an arrow (%d)" % lr.vane_count())
	_check(PlayerView.seats.index_of("lr_kite_hammock") >= 0 and PlayerView.seats.index_of("lr_pasture_hammock") >= 0, "two hammocks to lie in")
	var h: Dictionary = _spec["hangout"]
	_check(not h.has("fire") and not h.has("garden") and not h.has("chimes"), "no fire, no garden, no chimes: nobody else's furniture")
	_check(not lr.tuft_shown(), "no tuft until the bird has read the clouds")


func _kite_up() -> void:
	var lr = _lr()
	_stake = String(lr._stakes.keys()[0])
	_check(float(lr._air._kite_up.get(_stake, 0.0)) < 0.04, "a kite left alone lies folded by its stake")
	_world._player.position = lr._stake_pos[0] + Vector2(20, 10)
	_net.emit_signal("lamp_lit", _stake, 60000, "me")


func _kite_checks() -> void:
	var lr = _lr()
	_tick(lr, 0.1)
	var up := float(lr._air._kite_up.get(_stake, 0.0))
	_check(up > 0.25, "let out, it climbs into the wind (%.2f)" % up)
	_check(lr._said.has("kite_up"), "and your companion watches it go: %s" % _world._hint.text)


func _wind_checks() -> void:
	var lr = _lr()
	lr.set_turned(-1)
	_tick(lr, 6.0)
	var normal: Vector2 = lr._normal
	_check(absf(angle_difference(lr.vane_angle(0), normal.angle())) < 0.25, "an ordinary day: every vane points the usual way")
	var d0: Vector2 = lr._layer._drift_to
	lr.set_turned(2)
	_check(lr.turned_at().is_finite(), "the wind has turned, toward a lost kite")
	_tick(lr, 12.0)
	var ok := true
	for i in lr.vane_count():
		var p: Vector2 = lr._vanes.vanes[i]["pos"]
		var want: float = (lr.turned_at() - p).angle()
		ok = ok and absf(angle_difference(lr.vane_angle(i), want)) < 0.3
	_check(ok, "every vane has swung round to point at it")
	_check(lr._air._wind.dot((lr.turned_at() - lr._stake_pos[0]).normalized()) > 0.95, "the kites stream that way too")
	var d1: Vector2 = lr._layer._drift_to
	_check(d1.normalized().dot(d0.normalized()) < 0.99, "and the cloud sea drifts with it")
	_world._player.position = lr._vanes.vanes[0]["pos"] + Vector2(10, 20)
	_tick(lr, 0.5)
	_check(lr._said.has("wind"), "near a vane, you notice: %s" % _world._hint.text)
	lr.set_turned(-1)


func _cloud_checks() -> void:
	var lr = _lr()
	var t: Dictionary = lr.today_picture()
	_check(int(t["island"]) >= 0 and int(t["shape"]) >= 0, "the clouds drew something today (island %d, picture %d)" % [int(t["island"]), int(t["shape"])])
	_check(not lr._air._day_puffs.is_empty() and lr._air._day_at.distance_to(lr.picture_center()) < 1.0, "it hangs over its island")
	lr.read_picture()
	_check(lr.picture_read() and lr.tuft_shown(), "once the bird has read it, the tuft is down on that island")
	_check(_world._hint.text.length() > 0, "and you're told what it was: %s" % _world._hint.text)
	_world._player.position = lr.tuft_pos() + Vector2(0, 14)
	_tick(lr, 0.3)
	_check(_world._hint.text.length() > 0, "walking up to it: %s" % _world._hint.text)
	_check(lr.place_action().get("verb", "") == "Take", "beside it, Use says Take")
	_sent.clear()
	lr.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "cloud_gift" and int(_sent[0][1]["spot"]) == int(t["island"]), "the hook is asked for today's tuft")
	_net._dispatch("w:cloud_gift_ok", { "coins": 3, "item": "lr_cloudwool", "count": 1, "balance": 23 })
	_check(not lr.tuft_shown(), "taken: gone from the grass for today")
	_check(lr.place_action().is_empty(), "and Use has nothing to take")


func _drop_checks() -> void:
	var lr = _lr()
	lr._night.lie_for = 0.2
	lr._night.fade_in = 0.5
	lr._night.linger = 0.3
	lr._night.fade_out = 0.4
	var i: int = PlayerView.seats.index_of("lr_kite_hammock")
	_world._seat_dir.sit_on(i)
	_check(lr.on_drop(), "lying in the hammock over the drop")
	_tick(lr, 3.0)
	_check(lr.drop_level() > 0.99, "the view drifts out over the edge (%.2f)" % lr.drop_level())
	_check(lr._layer.below_amount() > 0.99 and lr._holding, "the cloud parts on the world far below")
	_world._player.stand_up()
	_tick(lr, 3.0)
	_check(lr.drop_level() == 0.0 and not lr._holding and lr._layer.below_amount() == 0.0, "up again: the cloud closes, the view comes home")


func _bridge_checks() -> void:
	var lr = _lr()
	var b: Dictionary = _spec["sky"]["bridges"][0]
	var a := WorldData.to_vec2(b["a"])
	var e := WorldData.to_vec2(b["b"])
	_world._player.position = a.lerp(e, 0.5)
	lr.update(0.05)
	var len := a.distance_to(e)
	var mid: float = lr._layer.bridge_dip_at(String(b["id"]), len * 0.5)
	var end: float = lr._layer.bridge_dip_at(String(b["id"]), 2.0)
	_check(mid > 2.0 and mid > end, "the bridge gives under your foot (%.1f px mid, %.1f at the end)" % [mid, end])
	_world._player.position = a + Vector2(0, -300)
	_world._companion.position = a + Vector2(0, -320)
	lr.update(0.05)
	_check(lr._layer.bridge_dip_at(String(b["id"]), len * 0.5) < 0.1, "and springs back when nobody is on it")


func _tick(lr, secs: float) -> void:
	var n := int(ceil(secs / 0.05))
	for _k in n:
		lr.update(0.05)


func _finish() -> bool:
	if _fails == 0:
		print("ALL LOFTREACH LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("LOFTREACH LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
