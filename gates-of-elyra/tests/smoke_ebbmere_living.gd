extends SceneTree
## Headless smoke test for EBBMERE's "living on the flats" (docs/worlds/ebbmere.md). Loads the real World scene from
## the fixture and checks every piece is up, through the world's own director (mechanics/worlds/ebbmere.gd) and its
## server hook's events (fed in through Net._dispatch, as the channel would):
##   * none of the world kit's furniture: no fire, chimes, lamps, garden, things lying about or daily finds;
##   * footprints: on the tide's sand they stay till the water reaches them; on a sparkle day they glow on wet sand only;
##   * the Building Sands: Use says Build on dry sand, a castle arrives for everyone, and the rising water takes it;
##   * the tide pools: what each tide leaves, open while the sea is under the rim; a rare find is paid by the server;
##   * the slipway: Launch at high water, and the ebb carries the boat out;
##   * the lamplighters' bench: the evening, the view and the beam, and back home.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_ebbmere_living.gd

const EBBMERE_ID := "14141414-1414-1414-1414-141414141414"
const FIXTURE := "res://tests/world_fixtures/ebbmere.json"
const P := 360000

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(EBBMERE_ID, _spec)
		router.current_world = EBBMERE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", EBBMERE_ID)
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
			_ebb().send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
			_kit_checks()
		2:
			_print_checks()
		3:
			_castle_checks()
		4:
			_pool_checks()
		5:
			_boat_checks()
		6:
			_bench_checks()
			return _finish()
	return false


func _ebb():
	for d in _world._kit_dirs:
		if d.has_method("castle_spots"):
			return d
	return null


## Set both the tide's director and ours to `phase` of the way through tide `cycle`, and step ours once.
func _at(cycle: int, phase: float) -> void:
	var ms := cycle * P + int(phase * P)
	_world._secret_dir.tide_director().debug_set_time_ms(ms)
	_ebb().debug_set_time_ms(ms)
	_ebb().update(0.3)


func _cycle() -> int:
	return int(_net.server_unix_ms() / P)


func _kit_checks() -> void:
	var eb = _ebb()
	_check(eb != null, "Ebbmere's own director is there")
	for k in ["items", "pickups", "hangout"]:
		_check(not _spec.has(k), "no %s in the spec" % k)
	_check(_world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") or x.has("lamp") or x.has("garden_spot")).is_empty(),
		"nothing of the world kit's furniture to examine")
	_check(eb.castle_spots().size() == 12 and eb.pools().size() == 15, "twelve castle spots and fifteen pools")
	var art: Node = _world._world_art
	var tl: Node = art.get_node_or_null("TideLayer")
	var pl: Node = art.get_node_or_null("EbbPoolLife")
	_check(tl != null and pl != null and pl.get_index() < tl.get_index(), "the pools' life lies under the water")
	_check(art.get_node_or_null("EbbPrints") != null and art.get_node("EbbPrints").get_index() > tl.get_index(), "prints lie over it")


func _print_checks() -> void:
	var eb = _ebb()
	_at(_cycle(), 0.5)
	var td = _world._secret_dir.tide_director()
	var f: TideField = td.field()
	var wet := Vector2.INF
	var tide_sand := Vector2.INF
	for x in range(-1200, 1600, 40):
		for y in range(-900, 900, 24):
			var p := Vector2(x, y)
			var e := f.elev_at(p + Vector2(0, 6))
			if f.is_deep(p):
				continue
			if wet == Vector2.INF and e > eb.level() + 0.004 and e < eb.level() + 0.05:
				wet = p
			if tide_sand == Vector2.INF and e > eb.level() + 0.15 and e < 0.7:
				tide_sand = p
	_check(wet != Vector2.INF and tide_sand != Vector2.INF, "there is wet sand and higher sand at low water")
	var pv = eb.prints_view()
	eb.set_sparkle(true)
	_walk(tide_sand, Vector2(1, 0), 10)
	var high: Array = pv.prints().filter(func(pr: Dictionary) -> bool: return pr["pos"].distance_to(tide_sand) < 160)
	_check(high.size() >= 4, "walking on the tide's sand leaves prints (%d)" % high.size())
	_check(high.filter(func(pr: Dictionary) -> bool: return bool(pr["tide"]) and not bool(pr["glow"])).size() == high.size(),
		"they are the tide's to take, and well above the water they don't glow")
	_walk(wet, Vector2(1, 0), 10)
	var low: Array = pv.prints().filter(func(pr: Dictionary) -> bool: return pr["pos"].distance_to(wet) < 160)
	_check(low.filter(func(pr: Dictionary) -> bool: return bool(pr["glow"])).size() >= 3, "on a sparkle day, prints on the wet sand glow")
	eb.set_sparkle(false)
	var before: int = pv.count()
	_at(_cycle() + 1, 0.0)   # high water
	for _k in 4:
		pv._process(0.6)
	var left: Array = pv.prints().filter(func(pr: Dictionary) -> bool: return pr["pos"].distance_to(wet) < 160)
	_check(left.is_empty() and pv.count() < before, "the high water takes them (%d -> %d)" % [before, pv.count()])


func _walk(from: Vector2, dir: Vector2, steps: int) -> void:
	var pv = _ebb().prints_view()
	_world._companion.position = from + Vector2(0, 400)
	for k in steps:
		_world._player.position = from + dir * 13.0 * k
		pv._process(0.05)


func _castle_checks() -> void:
	var eb = _ebb()
	_at(_cycle(), 0.5)
	var spot: Dictionary = eb.castle_spots()[0]
	_world._player.position = spot["pos"] + Vector2(0, 8)
	eb.update(0.3)
	_check(eb.place_action().get("verb", "") == "Build", "by dry building sand, Use says Build")
	_sent.clear()
	eb.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "castle_build" and int(_sent[0][1]["spot"]) == 0, "and asks the server to build")
	var left := int(EbbAlmanac.wash_in_s(_spec["tide"], float(spot["elev"]), eb.now_ms()) * 1000.0)
	_net._dispatch("w:castle", { "spot": 0, "left_ms": left, "moat": true, "by": "me", "name": "Me" })
	_check(eb.castles().has(0), "a castle stands for everyone")
	eb.update(0.3)
	_check(eb.place_action().is_empty(), "no second castle on the same sand")
	var low_i: int = eb.castle_spots().size() - 1
	_net._dispatch("w:castle", { "spot": low_i, "left_ms": 60000, "moat": false, "by": "friend", "name": "A Friend" })
	_check(eb.castles().has(low_i), "a friend's castle too")
	# the rising water: past the low castle's sand it is a mound, then gone
	_at(_cycle() + 1, 0.0)
	_check(float(eb.castles()[low_i]["mound"]) >= 0.0, "the rising water slumps it into a mound")
	for _k in 140:
		eb.update(0.2)
	_check(not eb.castles().has(low_i), "and then it's smooth sand again")
	_net._dispatch("w:castle_refused", { "reason": "wet", "spot": low_i })


func _pool_checks() -> void:
	var eb = _ebb()
	var cfg: Dictionary = _spec["ebbmere"]["pools"]
	var c := _cycle() + 3
	var rare_i := -1
	while rare_i < 0:
		for i in eb.pools().size():
			if EbbAlmanac.pool_rare(c, i, float(cfg["rare_chance"]), (cfg["rare"] as Array).size()) >= 0:
				rare_i = i
				break
		if rare_i < 0:
			c += 1
	_at(c, 0.5)
	var p: Dictionary = eb.pools()[rare_i]
	_check(bool(p["open"]), "at low water the pool is cut off from the sea")
	_check(int(p["rare"]) >= 0, "this tide left something rare in it")
	_world._player.position = p["pos"] + Vector2(0, float(p["r"]) + 10.0)
	_sent.clear()
	var entry: Dictionary = _world._interactables.filter(func(x: Dictionary) -> bool: return int(x.get("eb_pool", -1)) == rare_i)[0]
	eb.on_entry(entry)
	_check(_sent.size() == 1 and _sent[0][0] == "pool_look", "looking in asks the server to judge it")
	_net._dispatch("w:pool_ok", { "pool": rare_i, "coins": 4, "balance": 14, "rare": "a seahorse" })
	_check(eb._note_in > 0.0 and eb._note.contains("seahorse"), "and a moment later it's named")
	_at(c + 1, 0.0)
	_check(not bool(eb.pools()[rare_i]["open"]), "at high water every pool is the sea's")


func _boat_checks() -> void:
	var eb = _ebb()
	var slip: Dictionary = _spec["ebbmere"]["boats"]["slip"]
	_world._player.position = WorldData.to_vec2(slip["at"])
	_at(_cycle() + 5, 0.5)
	_check(eb.place_action().is_empty(), "at low water the slipway is dry")
	_at(_cycle() + 5, 0.97)
	_check(eb.place_action().get("verb", "") == "Launch", "at high water, Use says Launch")
	var c := _cycle() + 5
	_net._dispatch("w:boat", { "id": "me", "at": c * P + int(0.97 * P), "by": "me", "name": "Me" })
	_check(eb.boats().has("me"), "a little boat rides at the steps")
	_at(c + 1, 0.2)
	var bv: Node2D = _world._world_art.get_node("EbbBoats")
	_check(bv.boats.size() == 1 and bv.boats[0]["pos"].distance_to(WorldData.to_vec2(slip["at"])) > 60.0, "the ebb carries it down the creek")
	_at(c + 1, 0.55)
	_check(not eb.boats().has("me"), "and out to sea before the lowest water")


func _bench_checks() -> void:
	var eb = _ebb()
	_check(not eb.on_bench() and eb.evening() == 0.0, "away from the bench it is an ordinary afternoon")
	eb._night.lie_for = 0.2
	eb._night.fade_in = 0.5
	eb._night.linger = 0.3
	eb._night.fade_out = 0.4
	var i: int = PlayerView.seats.index_of("eb_watch_a")
	_check(i >= 0, "the lamplighters' bench is a seat")
	_world._seat_dir.sit_on(i)
	_check(eb.on_bench(), "sat on it")
	for _k in 40:
		eb.update(0.05)
	_check(eb.evening() > 0.99, "the evening comes down (%.2f)" % eb.evening())
	_check(eb.view() > 0.5, "and the view drifts out over the water (%.2f)" % eb.view())
	_check(eb.beam() != null and eb.beam().visible, "the lighthouse beam turns across the flats")
	_world._player.stand_up()
	_check(not eb.on_bench(), "up again")
	for _k in 200:
		eb.update(0.05)
	_check(eb.evening() == 0.0 and eb.view() == 0.0, "the evening lifts and the view comes home (%.2f, %.2f)" % [eb.evening(), eb.view()])
	_check(not eb.beam().visible, "and the beam is the lighthouse's own again")


func _finish() -> bool:
	if _fails == 0:
		print("ALL EBBMERE LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("EBBMERE LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
