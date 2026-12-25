extends SceneTree
## Dev tool: go round every shop in THE NEW BAZAAR on a REAL dev server and have one of everything they sell made. Needs a running,
## seeded server with dev_tools on (MIX_ENV=dev has it), and connects as whoever user://player_id.json says, so give it a home of
## its own rather than spend your player's things:
##   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 640x360x24" godot --path gates-of-elyra --resolution 640x360 \
##     --script res://tests/e2e_bazaar.gd -- ws://127.0.0.1:4000/ws
## At each counter: the shop opens, everything in it is made (the bag filled again when the coins run low) and turns up in the bag,
## and something it buys can be sold to it. A keeper who has stepped out is waited for. Not part of the headless suite.

const WAIT := 12.0            # s an answer may take
const KEEPER_WAIT := 260.0    # s a keeper may be gone

var _url := "ws://127.0.0.1:4000/ws"
var _world: Node
var _net: Node
var _started := false
var _fails := 0
var _got := {}                # signal name -> its last answer
var _bag := {}                # item_def_id -> how many
var _made := 0


func _process(_delta: float) -> bool:
	paused = false
	if not _started:
		_started = true
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_url = args[0]
		_net = root.get_node("/root/Net")
		_net.connected.connect(_on_connected)
		_net.connection_failed.connect(func() -> void: _over("could not reach the server at " + _url))
		_net.shop_received.connect(func(s: Dictionary) -> void: _got["shop"] = s)
		_net.shop_done.connect(func(d: Dictionary) -> void: _got["done"] = d)
		_net.shop_refused.connect(func(_s: String, _e: String, why: String) -> void: _got["refused"] = why)
		_net.item_event.connect(func(_u: String, e: String, p: Dictionary) -> void: _got["item:" + e] = p)
		_net.inventory_received.connect(_on_bag)
		_net.sold.connect(func(_a = null, _b = null, _c = null, _d = null, _e = null) -> void: _got["sold"] = true)
		_net.connect_to(_url)
	return false


func _on_bag(items: Array) -> void:
	_bag = {}
	for it: Dictionary in items:
		_bag[int(it["item_def_id"])] = int(it.get("quantity", 1)) + int(_bag.get(int(it["item_def_id"]), 0))


func _on_connected() -> void:
	var router := root.get_node("/root/WorldRouter")
	router.current_world = WorldRouter.LANE_ID
	router.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_round()


func _check(ok: bool, what: String) -> bool:
	print("  PASS  " if ok else "  FAIL  ", what)
	_fails += 0 if ok else 1
	return ok


func _over(why := "") -> void:
	if why != "":
		_check(false, why)
	print("ALL BAZAAR E2E CHECKS PASSED (%d things made)" % _made if _fails == 0 else "BAZAAR E2E FAILED: %d" % _fails)
	quit(mini(_fails, 1))


## Wait for one of `keys` to be answered (each cleared before you ask). "" if nothing came.
func _answer(keys: Array, secs := WAIT) -> String:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		for k: String in keys:
			if _got.has(k):
				return k
		await process_frame
	return ""


func _pause(secs: float) -> void:
	await create_timer(secs).timeout


func _fill() -> void:
	_got.erase("item:stocked")
	_net.send_item("dev", "stock")
	if await _answer(["item:stocked"]) == "":
		return _over("the server didn't fill the bag: is it a dev server?")
	await _pause(0.3)


func _round() -> void:
	while not _world._world_built:
		await process_frame
	await _pause(1.0)
	await _fill()
	for s: Dictionary in _world._spec["shops"] if "_spec" in _world else WorldData.load_json("res://tests/world_fixtures/bazaar_lane.json")["shops"]:
		await _visit(s)
	_over()


func _visit(s: Dictionary) -> void:
	var id := String(s["id"])
	_world._player.position = WorldData.to_vec2(s["at"]) + Vector2(0, 14)
	await _pause(0.6)                                   # (the server hears where we stand a few times a second)
	var since := Time.get_ticks_msec()
	while true:
		_got.clear()
		_net.shop_open(id)
		if await _answer(["shop", "refused"]) != "refused" or Time.get_ticks_msec() - since > int(KEEPER_WAIT * 1000.0):
			break
		await _pause(3.0)
	if not _check(_got.has("shop"), "%s opens%s" % [s["name"], "" if _got.has("shop") else ": " + str(_got.get("refused", "no answer"))]):
		return
	var shop: Dictionary = _got["shop"]
	var bad := []
	var n := 0
	for e: Dictionary in shop["entries"]:
		if e.has("special") or bool(e.get("owned", false)):
			continue
		var short := false
		for need: Dictionary in e["needs"]:
			short = short or int(_bag.get(int(need["item_def_id"]), 0)) < int(need["quantity"])
		if short or int(_got["shop"]["balance"]) < int(e["coins"]) + 10:
			await _fill()
		var had := int(_bag.get(int(e.get("item_def_id", -1)), 0))
		_got.erase("done")
		_got.erase("refused")
		_got.erase("shop")
		_net.shop_buy(id, String(e["id"]))
		var a: String = await _answer(["done", "refused"])
		if a != "done":
			bad.append("%s (%s)" % [e["id"], _got.get("refused", "no answer")])
			_got["shop"] = shop
			continue
		if await _answer(["shop"]) == "":
			bad.append("%s (the shop wasn't sent again)" % e["id"])
			_got["shop"] = shop
		n += 1
		if e.has("item_def_id") and int(_bag.get(int(e["item_def_id"]), 0)) <= had:
			bad.append("%s (made, but not in the bag)" % e["id"])
	_made += n
	_check(bad.is_empty(), "%s: %d made%s" % [s["name"], n, "" if bad.is_empty() else ", but not " + ", ".join(bad)])
	for p: Dictionary in shop["buys"]["prices"]:
		if int(_bag.get(int(p["item_def_id"]), 0)) > 0:
			_got.erase("sold")
			_got.erase("refused")
			_net.shop_sell(id, int(p["item_def_id"]), 1)
			_check(await _answer(["sold", "refused"]) == "sold", "and buys %s" % p["key"])
			break
