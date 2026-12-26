extends SceneTree
## Dev tool: TWO REAL PLAYERS on a REAL dev server, in the Bazaar. One buys some of the new things and uses each; the other stands
## beside them and checks that they hear of it and see it. Run both at once, each with a home of its own (a new player each):
##   for r in watch play; do XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra \
##     --resolution 1280x720 --script res://tests/e2e_two_players.gd -- ws://127.0.0.1:4000/ws $r <out_dir> & done; wait
## The watcher saves a picture of each moment. Not part of the headless suite (it needs the server).

const AT := Vector2(-58, 44)         # where the one who plays stands: open floor in the Square
const LOOK_FOR := {                  # what is used -> the news of it, in order
	"small_harp": "play:note", "ball": "ball:throw", "honey_buns": "eat:fed", "pet_biscuit": "treat:treated",
	"sparkler": "", "sky_lantern": "sky_lantern:up", "picnic_blanket": "blanket:spread",
}
const SHOP_OF := { "small_harp": "music", "ball": "toys", "honey_buns": "baker", "pet_biscuit": "baker", "sparkler": "toys",
	"picnic_blanket": "weaver", "sky_lantern": "lamps" }

var _url := ""
var _role := ""
var _out := ""
var _world: Node
var _net: Node
var _started := false
var _fails := 0
var _heard := {}
var _got := {}
var _bag := {}
var _theirs := {}       # what the other one's using, as their identity says


func _process(_delta: float) -> bool:
	paused = false
	if not _started:
		_started = true
		var args := OS.get_cmdline_user_args()
		_url = args[0]
		_role = args[1]
		_out = args[2]
		_net = root.get_node("/root/Net")
		_net.connected.connect(_on_connected)
		_net.connection_failed.connect(func() -> void: _over("could not reach the server"))
		_net.item_event.connect(func(u: String, e: String, p: Dictionary) -> void: _heard["%s:%s" % [u, e]] = p)
		_net.shop_done.connect(func(_d: Dictionary) -> void: _got["done"] = true)
		_net.shop_refused.connect(func(_s: String, _e: String, why: String) -> void: _got["refused"] = why)
		_net.inventory_received.connect(func(items: Array) -> void:
			for it: Dictionary in items:
				_bag[String(it["key"])] = int(it["item_def_id"]))
		_net.connect_to(_url)
	return false


func _on_connected() -> void:
	var router := root.get_node("/root/WorldRouter")
	router.current_world = WorldRouter.BAZAAR_ID
	router.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	while not _world._world_built:
		await process_frame
	_world._companion.mark_met(0.0)
	_world._fishing_dir.items.kit.presence.peer_using.connect(func(_id: String, _avatar: Node2D, u: Dictionary) -> void: _theirs = u)
	await _pause(1.0)
	for n in _world.find_children("*", "Control", true, false):      # (a new player's welcome card)
		if n is WelcomePanel:
			n.queue_free()
	if _role == "watch":
		_watch()
	else:
		_play()


func _pause(secs: float) -> void:
	await create_timer(secs).timeout


func _until(cond: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return false


func _check(ok: bool, what: String) -> bool:
	print("  PASS  " if ok else "  FAIL  ", "[%s] " % _role, what)
	_fails += 0 if ok else 1
	return ok


func _over(why := "") -> void:
	if why != "":
		_check(false, why)
	print("TWO PLAYERS [%s]: %s" % [_role, "OK" if _fails == 0 else "%d FAILED" % _fails])
	quit(mini(_fails, 1))


# ---- the one who plays

func _play() -> void:
	for i in 2:
		_net.send_item("dev", "stock")
		await _pause(0.8)
	var shops := {}
	for s: Dictionary in WorldData.load_json("res://tests/world_fixtures/bazaar.json")["shops"]:
		shops[s["id"]] = WorldData.to_vec2(s["at"])
	for key: String in SHOP_OF:
		_world._player.position = shops[SHOP_OF[key]] + Vector2(0, 14)
		await _pause(0.7)
		for attempt in 80:               # (the keeper may have stepped out)
			_got.clear()
			_net.shop_buy(SHOP_OF[key], key)
			await _until(func() -> bool: return not _got.is_empty(), 10.0)
			if _got.get("refused", "") not in ["away", "keeper_out"]:
				break
			await _pause(3.0)
		_check(_got.has("done"), "bought %s%s" % [key, "" if _got.has("done") else ": %s" % _got.get("refused", "no answer")])
	_world._player.position = AT
	_world._companion.position = AT + Vector2(-26, 10)
	await _pause(1.5)
	var fishing = _world._fishing_dir
	for key: String in LOOK_FOR:
		_heard.clear()
		_net.hotbar_put(0, int(_bag.get(key, 0)))
		await _pause(1.0)
		fishing.select_slot(1)
		fishing.select_slot(0)
		await _pause(1.0)
		if key == "picnic_blanket":
			_world._player.look_toward(Vector2.RIGHT)    # (open floor: lamps and pots stand the other ways)
			await _pause(0.6)
		_check(_world._use_button._verb != "" and not "Find" in _world._use_button._verb and _world._use_button._verb != "Call out", "with %s, Use says %s" % [key, _world._use_button._verb])
		fishing.use_item()
		if key == "small_harp":
			for n in [0, 2, 4, 7, 4, 2]:
				fishing.items.of("play").play_note(n)
				await _pause(0.35)
			fishing.use_item()
		await _pause(6.0)
		for e: String in _heard:
			if e.ends_with("refused"):
				_check(false, "%s was refused: %s" % [key, _heard[e]])
	await _pause(6.0)
	_over()


# ---- the one beside them

func _watch() -> void:
	_world._player.position = AT + Vector2(46, 4)
	_world._companion.position = AT + Vector2(70, 20)
	for key: String in LOOK_FOR:
		var news: String = LOOK_FOR[key]
		var ok := false
		if news == "":
			ok = await _until(func() -> bool: return _using().get("k", "") == key, 420.0)
			_check(ok, "sees them with the %s: %s" % [key, _using()])
		else:
			ok = await _until(func() -> bool: return _heard.has(news), 420.0)
			_check(ok, "hears of the %s (%s)" % [key, news])
		if not ok:
			return _over()
		await _pause(1.6)
		_shot(key)
	await _pause(2.0)
	_over()


func _using() -> Dictionary:
	return _theirs


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/two_%s.png" % [_out, tag])
