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
##   * your own kite (the table's sheet, made for a few coins, on the bar, Use says Fly, flown from your hand for
##     everyone, a friend's too, reeled in; your companion chases its tail, or as a bird flies up beside it) and a paper
##     bird (folded, let go, carried off by the wind, gone).
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_loftreach_living.gd

const LOFTREACH_ID := "12121212-1212-1212-1212-121212121212"
const FIXTURE := "res://tests/world_fixtures/loftreach.json"
## The shared clock is pinned here (2026-12-06 15:00 UTC), so today's cloud picture, the wind and the kites are the
## same whenever the test runs. (On a day the picture lands on Kite Green the kite table's Use outranks the tuft's.)
const PINNED_MS := 1796569200000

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
		_net._clock_offset_ms = float(PINNED_MS) - Time.get_unix_time_from_system() * 1000.0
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
			_kite_make_checks()
		8:
			_kite_fly_checks()
		9:
			_kite_companion_checks()
		10:
			_bird_checks()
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
	_check(keys == ["lr_cloudwool", "lr_lost_kite", "lr_kite", "lr_paper_bird"], "Loftreach's own things: %s" % [keys])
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


const KITE := 1222
const BIRD := 1223


func _inventory(items: Array) -> void:
	_net._dispatch("inventory", { "items": items })


func _hold(slot: int) -> void:
	_world._fishing_dir.select_slot(slot)


func _kite_make_checks() -> void:
	var lr = _lr()
	var k = lr.kites()
	_check(k != null and k.table_pos().is_finite(), "a kite-maker's table on Kite Green")
	_net._dispatch("w:kites_up", { "kites": [], "mine": null })
	_check(k.mine().is_empty() and k.fliers().is_empty(), "no kite of your own yet, nothing up")
	_world._player.position = k.table_pos() + Vector2(0, 26)
	_tick(lr, 0.3)
	var a: Dictionary = lr.place_action()
	_check(a.get("verb", "") == "Make a kite", "by the table, Use says Make a kite (%s)" % a.get("verb", ""))
	lr.place_use()
	var sh = k.sheet()
	_check(sh != null and is_instance_valid(sh), "and opens the table's sheet")
	_sent.clear()
	sh.make.call([1, 2, 3])
	_check(_sent.size() == 1 and _sent[0][0] == "kite_make" and _sent[0][1]["look"] == [1, 2, 3], "making it asks the hook, with the look chosen")
	_net._dispatch("w:kite_made", { "look": "1.2.3", "made": true, "coins": 5, "balance": 15 })
	_check(k.mine() == [1, 2, 3], "the server's word: it's yours, in that look")
	_check(_world._hint.text.contains("5 coins"), "and the tin takes its coins: %s" % _world._hint.text)
	_inventory([{ "item_def_id": KITE, "name": "Your Kite", "category": "trinket", "key": "lr_kite", "quantity": 1 }])
	_net._dispatch("hotbar", { "slots": [KITE, null, null, null, null] })
	_hold(0)
	_tick(lr, 0.3)
	_check(lr.place_action().get("verb", "") == "Fly", "kite in hand, Use says Fly (%s)" % lr.place_action().get("verb", ""))
	_sent.clear()
	lr.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "kite_fly" and bool(_sent[0][1]["on"]), "Fly lets it out (the hook is told)")


func _kite_fly_checks() -> void:
	var lr = _lr()
	var k = lr.kites()
	_net._dispatch("w:kite_flying", { "by": "me", "look": "1.2.3" })
	_tick(lr, 3.5)
	var mine: Dictionary = k.kite_of("me")
	_check(not mine.is_empty() and float(mine["up"]) > 0.95, "your kite climbs (%.2f)" % float(mine.get("up", 0.0)))
	var hand: Vector2 = mine.get("hand", Vector2.ZERO)
	_check(hand.distance_to(LrKite.hand(_world._player.position)) < 1.0, "on a line from your hand")
	var tip: Vector2 = mine.get("tip", Vector2.ZERO)
	_check(tip.y < hand.y - 60.0, "high up the line (%.0f px above your hand)" % (hand.y - tip.y))
	var wind: Vector2 = lr.wind_at(hand)
	_check((tip - hand).x * wind.x >= 0.0, "downwind")
	_check(lr.place_action().get("verb", "") == "Reel in", "Use now says Reel in")
	# a friend's kite, from their hand
	_peer_at("pal", _world._player.position + Vector2(120, 40))
	_net._dispatch("w:kite_flying", { "by": "pal", "look": "3.0.2" })
	_tick(lr, 1.5)
	var theirs: Dictionary = k.kite_of("pal")
	_check(not theirs.is_empty() and theirs["look"] == [3, 0, 2], "a friend's kite goes up, in its own look")
	_check(not theirs.is_empty() and (theirs["hand"] as Vector2).distance_to(LrKite.hand(_world._player.position + Vector2(120, 40))) < 1.0, "from their hand")
	_check(k.sky.visible and k.sky.kites.size() == 2, "both drawn in the sky (%d)" % k.sky.kites.size())
	_net._dispatch("w:kite_landed", { "by": "pal" })
	_tick(lr, 2.0)
	_check(not k.fliers().has("pal"), "they reel theirs in, it comes down and is gone")
	_world._presence_dir._on_peer_left("pal")


func _kite_companion_checks() -> void:
	var lr = _lr()
	var k = lr.kites()
	var c = _world._companion
	if c.current_form_species() == "bird":
		c.instruct_form("fox")
	c.position = _world._player.position + Vector2(-30, 12)   # it walked over beside you (the test teleported you)
	# in any other shape: it chases the tail's shadow
	var seen_chase := false
	for _i in 120:
		lr.update(0.05)
		if k.companion_state() == "chase":
			seen_chase = true
			break
	_check(seen_chase, "your companion races about under the kite (%s)" % c.current_form_species())
	# as a bird: it flies up beside your kite
	c.instruct_form("bird")
	var seen_aloft := false
	for _i in 200:
		lr.update(0.05)
		if k.companion_state() == "aloft":
			seen_aloft = true
			break
	_check(seen_aloft, "as a bird, it flies up beside your kite (%s)" % c.current_form_species())
	_tick(lr, 1.5)
	var tip: Vector2 = k.kite_of("me").get("tip", Vector2.ZERO)
	var bird = k._bird
	_check(bird != null and bird.visible and bird.position.distance_to(tip) < 60.0, "wing to wing with it")
	# reel in: it comes down, the companion comes home
	_sent.clear()
	lr.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "kite_fly" and not bool(_sent[0][1]["on"]), "Use reels it in")
	_net._dispatch("w:kite_landed", { "by": "me" })
	_tick(lr, 3.0)
	_check(k.fliers().is_empty() and not k.sky.visible, "it comes down; nothing left drawn")
	_check(k.companion_state() == "" and c.visible, "your companion is back beside you")


func _bird_checks() -> void:
	var lr = _lr()
	var k = lr.kites()
	_world._player.position = k.table_pos() + Vector2(0, 26)
	_inventory([])
	_net._dispatch("hotbar", { "slots": [null, null, null, null, null] })
	_tick(lr, 0.3)
	_check(lr.place_action().get("verb", "") == "Your kite", "back at the table, it knows you have one")
	lr.place_use()
	var sh = k.sheet()
	_sent.clear()
	sh.fold.call()
	_check(_sent.size() == 1 and _sent[0][0] == "bird_fold", "folding a paper bird asks the hook")
	_net._dispatch("w:bird_folded", { "held": 1, "paper": 2 })
	_check(_world._hint.text.contains("1 in hand"), "folded: %s" % _world._hint.text)
	_inventory([{ "item_def_id": BIRD, "name": "Paper Bird", "category": "trinket", "key": "lr_paper_bird", "quantity": 1 }])
	_net._dispatch("hotbar", { "slots": [BIRD, null, null, null, null] })
	_hold(0)
	_tick(lr, 0.3)
	_check(lr.place_action().get("verb", "") == "Let it go", "bird in hand, Use says Let it go")
	_sent.clear()
	lr.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "bird_release", "letting it go asks the hook")
	var at: Vector2 = _world._player.position
	_net._dispatch("w:bird_flown", { "by": "me", "name": "", "at": [at.x, at.y], "seed": 4242, "paper": 2, "t": 0 })
	_check(k.birds().size() == 1, "the wind takes it, for everyone")
	_tick(lr, 2.0)
	var p: Vector2 = k.bird_point(0)
	_check(p.is_finite() and p.distance_to(at) > 30.0, "carried off on the wind (%.0f px)" % (p.distance_to(at) if p.is_finite() else -1.0))
	var end := float(k.birds()[0]["end"])
	_tick(lr, end)
	_check(k.birds().is_empty(), "and gone (after %.0f s)" % end)
	# a friend's bird goes by, wherever it was let go
	_net._dispatch("w:bird_flown", { "by": "pal", "name": "Moss Wren", "at": [at.x + 40.0, at.y], "seed": 77, "paper": 0, "t": 0 })
	_check(k.birds().size() == 1 and _world._hint.text.contains("Moss Wren"), "a friend's bird goes by: %s" % _world._hint.text)
	_tick(lr, 40.0)
	_check(k.birds().is_empty() and not k.sky.visible, "gone too; nothing left drawn")


## A friend standing at `at` (drawn by the real presence code).
func _peer_at(pid: String, at: Vector2) -> void:
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	_net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(20, 10), "cl": Vector2.DOWN })
	pd.flush_puppets()
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(20, 10)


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
