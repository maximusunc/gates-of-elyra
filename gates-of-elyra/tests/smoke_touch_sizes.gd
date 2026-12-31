extends SceneTree
## EVERY BUTTON BIG ENOUGH FOR A THUMB. Opens each window over the Vale and the HUD itself, and fails if anything you can tap is
## under FLOOR canvas units on either side, or hangs off the screen. (The canvas is 360 tall, so on a phone held sideways a unit is
## about one point; 44 points is the least Apple and Google ask for. See UiStyle.TOUCH.)
##   godot --headless --path gates-of-elyra --script res://tests/smoke_touch_sizes.gd
## With a renderer it also saves a picture of each, to look at:
##   xvfb-run -a -s "-screen 0 1688x780x24" godot --path . --resolution 1688x780 --fixed-fps 60 --script res://tests/smoke_touch_sizes.gd -- <dir> [only,these]

const FLOOR := 44.0
const DIR := "res://scripts/presentation/"
const BAG := [
	{ "item_def_id": 10, "key": "rod", "name": "Fishing Rod", "category": "tool", "quantity": 1, "desc": "For any water, in any world.", "use": "rod" },
	{ "item_def_id": 11, "key": "lantern", "name": "Lantern", "category": "tool", "quantity": 1, "desc": "Pushes the dark back round you, and thins the fog." },
	{ "item_def_id": 12, "key": "axe", "name": "Axe", "category": "tool", "quantity": 1, "desc": "Fells a tree in a few good swings." },
	{ "item_def_id": 13, "key": "shears", "name": "Shears", "category": "tool", "quantity": 1, "desc": "Mind the points. And the plants." },
	{ "item_def_id": 200, "key": "minnow", "name": "Silver Minnow", "category": "fish", "quantity": 4, "sell": 2, "desc": "Quick and bright." },
	{ "item_def_id": 201, "key": "perch", "name": "Speckled Perch", "category": "fish", "quantity": 2, "sell": 3, "desc": "Spotted like a pebble." },
	{ "item_def_id": 203, "key": "bream", "name": "Reed Bream", "category": "fish", "quantity": 1, "sell": 6, "desc": "Slow and broad." },
	{ "item_def_id": 220, "key": "moonscale_koi", "name": "Moonscale Koi", "category": "rare_fish", "quantity": 1, "desc": "It holds a little moonlight." },
	{ "item_def_id": 241, "key": "sea_glass", "name": "Sea-glass", "category": "material", "quantity": 2, "desc": "Worn smooth by a long time rolling." },
	{ "item_def_id": 242, "key": "driftwood", "name": "Driftwood", "category": "material", "quantity": 3, "desc": "Silver-grey and light." },
	{ "item_def_id": 243, "key": "stone", "name": "River stone", "category": "material", "quantity": 3, "desc": "Cool and heavy." }]

var _world
var _net
var _f := 0
var _i := -1
var _t := 0
var _out := ""
var _only: PackedStringArray = []
var _panel
var _fails := 0
var _windows: Array = []
var _notes


func _need(id: int, key: String, name: String, q: int) -> Dictionary:
	return { "item_def_id": id, "key": key, "name": name, "category": "material", "quantity": q }


func _shop(bal := 128) -> Dictionary:
	return { "id": "tinker", "name": "The Tinker", "keeper": "Tamsin", "greeting": "If it is broken, good. If it is not, also good.", "balance": bal, "entries": [
		{ "id": "lantern", "key": "lantern", "name": "Lantern", "category": "tool", "desc": "A driftwood frame, a sea-glass window, and a firefly who'd like to stay.", "coins": 10, "count": 1,
			"needs": [_need(241, "sea_glass", "Sea-glass", 1), _need(244, "firefly", "Firefly", 1), _need(242, "driftwood", "Driftwood", 1)] },
		{ "id": "axe", "key": "axe", "name": "Axe", "category": "tool", "desc": "A river stone knocked to an edge.", "coins": 0, "count": 1, "owned": true, "needs": [_need(242, "driftwood", "Driftwood", 3)] },
		{ "id": "hammer", "key": "hammer", "name": "Hammer", "category": "tool", "desc": "Listen to it. It tells you when.", "coins": 35, "count": 1, "needs": [_need(243, "stone", "River stone", 3)] },
		{ "id": "straw_hat", "unlock": "hat:straw", "key": "straw_hat", "name": "Straw hat", "category": "clothes", "desc": "For long days in the sun.", "coins": 40, "count": 1, "needs": [], "color": [0.9, 0.8, 0.5] },
		{ "id": "worms", "key": "worms", "name": "Worms", "category": "bait", "desc": "They like you.", "coins": 2, "count": 5, "needs": [] },
		{ "id": "house", "special": "house", "name": "A house", "key": "", "category": "", "desc": "", "line": "Four walls and a roof of your own.", "coins": 0, "count": 1, "needs": [] }],
		"buys": { "categories": ["fish"], "prices": [{ "key": "stone", "item_def_id": 243, "coins": 1 }] } }


const FRIENDS := { "home_closed": false,
	"incoming": [{ "id": "p9", "name": "Amber Otter" }],
	"friends": [{ "id": "p1", "name": "Mossy Wren", "home_now": true, "online": true }, { "id": "p2", "name": "Quiet Heron", "online": true },
		{ "id": "p3", "name": "Silver Fern", "online": false }, { "id": "p4", "name": "Bright Marten", "online": false }] }


## [name, how to open it (returns the window, or null for the HUD itself), what to do once it's up]
func _list() -> void:
	var W := "mechanics/worlds/"
	_windows = [
		["hud", func(): return _hud("rest"), null],
		["hud_trick", func(): return _hud("trick"), null],
		["hud_notes", func(): return _hud("notes"), null],
		["hud_shapes", func(): return _hud("shapes"), null],
		["hud_menu", func(): return _hud("menu"), null],
		["hud_menu_dev", func(): return _hud("dev"), null],
		["bag", func(): return _new("bag_panel.gd"), null],
		["bag_fill_slot", func(): return _new("bag_panel.gd", { "fill_slot": 3 }), null],
		["shop_buy", _open_shop, null],
		["shop_ready", _open_shop, func(p): p.pick("hammer")],
		["shop_sell", _open_shop, func(p): p._tab(true)],
		["shop_full_bar", _open_shop, func(_p):
			_net._dispatch("shop_done", { "shop": "tinker", "entry": "shears", "key": "shears", "name": "Shears", "count": 1, "balance": 88 })
			_net._dispatch("hotbar", { "slots": [10, 11, 12, 200, 201] })],
		["sound", func(): return _new("sound_panel.gd"), null],
		["friends", func(): return _new("friends_panel.gd"), null],
		["player_card", func(): return _new("choice_card.gd", { "title": "Mossy Wren", "text": "Someone you've met here.", "choices": [
			{ "id": "befriend", "label": "Befriend", "gold": true }, { "id": "invite", "label": "Invite home" }, { "id": "pour", "label": "Pour them a cup" },
			{ "id": "send_home", "label": "Send home" }, { "id": "block", "label": "Block" }] }), null],
		["question", func(): return _new("choice_card.gd", { "modal": true, "title": "Safari on iPhone wants to join you. Let it in?",
			"text": "It will play as you, with your companion. Only say yes if it's yours.",
			"choices": [{ "id": "allow", "label": "Let it in" }, { "id": "no", "label": "Not now", "gold": true }] }), null],
		["devices", func(): return _new("devices_panel.gd", { "companion_met": true }), func(_p): _devices()],
		["devices_code", func(): return _new("devices_panel.gd", { "companion_met": true }), func(p):
			_devices()
			_net._dispatch("link_code", { "code": "abcdefgh", "expires_in": 600 })
			_net._dispatch("recovery_words", { "words": ["lantern", "otter", "fern", "moss", "fox", "lark"] })],
		["link_join", func(): return _new("link_join_panel.gd", { "warn_met": true }), func(p):
			p.box.set_code("ABCDEFGH")
			p.box._on_join()],
		["recovery_words", func(): return _new("recovery_words_panel.gd"), func(_p):
			_net._dispatch("recovery_words", { "words": ["lantern", "otter", "fern", "moss", "fox", "lark"] })],
		["welcome", func(): return _new("welcome_panel.gd", { "card_ids": ["welcome"], "modal": true, "storage_forgets": true, "offer_link": true }), null],
		["welcome_find", func(): return _new("welcome_panel.gd", { "card_ids": ["find"], "modal": true }), null],
		["welcome_keep", func(): return _new("welcome_panel.gd", { "card_ids": ["keep"], "modal": true }), null],
		["world_picker", func(): return _new("world_picker.gd"), func(p): p.receive(1, 0, _worlds(), true)],
		["creator", func(): return _new("creator_screen.gd"), null],
		["creator_body", func(): return _new("creator_screen.gd"), func(p): p._show_tab(1)],
		["creator_clothes", func(): return _new("creator_screen.gd"), func(p): p._show_tab(4)],
		["colour_picker", func(): return _new("colour_picker_sheet.gd"), null],
		["journal", func(): return _new("journal_panel.gd"), func(_p): _net._dispatch("journal", _journal())],
		["carpenter", func(): return _new("carpenter_panel.gd"), null],
		["tank", func(): return _new("tank_panel.gd", { "arrange": func(): pass }), null],
		["cabinet", func(): return _new("cabinet_panel.gd", { "arrange": func(): pass }), null],
		["furnish", func(): return _new("furnish_panel.gd", { "director": _house() }), null],
		["furnish_spot", func(): return _new("furnish_panel.gd", { "director": _house(), "spot_id": "%s" % _house().spots()[0]["id"] }), null],
		["nook_arrange", _nook.bind("arrange"), null],
		["nook_settle", _nook.bind("settle"), null],
		["nook_shelf", _nook.bind("shelf"), null],
		["nook_knit", _nook.bind("knit"), func(p): p._show_knit()],
		["nook_book", _nook.bind("book"), null],
		["drinks", func(): return _inner(W + "lingerlong_bar.gd", "DrinkSheet", { "balance": 6, "greeting": "Evening. What will it be?", "special": "b", "drinks": [
			{ "key": "a", "name": "Dusk Cordial", "price": 2, "blurb": "Plum, and something quieter." }, { "key": "b", "name": "Slow Amber", "price": 2, "blurb": "Tastes of a late window." }] }), null],
		["pedlar", func(): return _inner(W + "bazaar_views.gd", "PedlarSheet", { "title": "Nim, a pedlar", "balance": 40, "tale": "I came over the far road.", "items": [
			{ "key": "a", "name": "A brass whistle", "cat": "trinket", "price": 12, "line": "It only plays one note." },
			{ "key": "b", "name": "A folded map", "cat": "trinket", "price": 60, "line": "Of nowhere, very exactly." }] }), null],
		["bottle_write", func(): return _inner(W + "ebbmere_views.gd", "ComposeSheet", _bottle()), null],
		["bottle_read", func(): return _inner(W + "ebbmere_views.gd", "NoteSheet", { "words": ["The sea was flat as a plate", "and I thought of you"], "doodle": 1, "sign": "Mossy Wren" }), null],
		["kite", func(): return _inner(W + "loftreach_kite_views.gd", "KiteSheet", _kite()), null],
	]


func _inner(file: String, name: String, props := {}) -> Node:
	var p = load(DIR + file).get_script_constant_map()[name].new()
	for k in props:
		p.set(k, props[k])
	return p


func _worlds() -> Array:
	var out: Array = []
	for w in [["The Bazaar", "A souk up a hillside, sixteen shops and somebody in each.", 3], ["Dozewood", "A drowsy forest at a long lilac dusk.", 2],
			["Ebbmere", "Tidal flats, wet sand that holds the sky.", 0], ["Lingerlong", "A candlelit lounge floating in the sky.", 5], ["Clickton", "A small city made of bricks.", 0]]:
		out.append({ "world_id": String(w[0]), "name": w[0], "blurb": w[1], "featured": true, "players": w[2], "accent": [0.5, 0.7, 0.6] })
	return out


func _journal() -> Dictionary:
	return { "owner": "", "name": "", "entries": [
		{ "world_id": "maze", "world_name": "The Maze", "keepsake": { "label": "A hedge seed", "color": [0.4, 0.7, 0.4] }, "found_line": "It hums a little when you turn left.", "found_at": "2026-12-01" }] }


func _devices() -> void:
	var now := int(Time.get_unix_time_from_system() * 1000.0)
	_net._dispatch("devices", { "devices": [{ "id": "d1", "name": "Windows PC", "last_seen_ms": now, "current": true },
		{ "id": "d2", "name": "Chrome on Android", "last_seen_ms": now - 3 * 3_600_000, "current": false }] })


func _bottle() -> Dictionary:
	var cfg: Dictionary = _find_in(WorldData.load_json("res://tests/world_fixtures/ebbmere.json"), "doodles")
	return { "slots": cfg.get("slots", []), "doodles": (cfg.get("doodles", []) as Array).size(), "doodle_names": cfg.get("doodle_names", []),
		"sign": "Mossy Wren", "parts": [0, 0, 0] }


func _kite() -> Dictionary:
	return { "cfg": _find_in(WorldData.load_json("res://tests/world_fixtures/loftreach.json"), "tails") }


## The first dictionary anywhere in `d` holding `key`.
func _find_in(d: Variant, key: String) -> Dictionary:
	if d is Dictionary:
		if d.has(key):
			return d
		for k in d:
			var r := _find_in(d[k], key)
			if not r.is_empty():
				return r
	elif d is Array:
		for v in d:
			var r := _find_in(v, key)
			if not r.is_empty():
				return r
	return {}


func _house() -> Node:
	var d = load(DIR + "mechanics/furnish_director.gd").new()   # (loaded as it runs: it names autoloads, which come after this script)
	var v = load(DIR + "house_view.gd").new()
	v.house = { "spots": [{ "id": "k_table", "label": "The kitchen table", "room": "kitchen", "fits": "table" }, { "id": "k_rug", "label": "The kitchen floor", "room": "kitchen", "fits": "rug" }], "placed": {} }
	d._view = v
	d._mine = true
	return d


func _nook(which: String) -> Node:
	var spec := WorldData.load_json("res://tests/world_fixtures/dozewood.json")
	var acts := NookActivities.from_spec(spec["hangout"]["nooks"]["activities"])
	var books := NookBooks.load_default()
	match which:
		"arrange":
			return _new("nook_panel.gd", { "rules": NookRules.from_spec(spec["hangout"]["nooks"]), "nook": 0, "can_arrange": true, "arrangement": {},
				"on_change": func(_a): pass, "on_release": func(): pass })
		"book":
			return _new("nook_reading_panel.gd", { "books": books, "book_key": String(books.books()[0]["key"]) })
	return _new("nook_activity_panel.gd", { "offered": acts.offered("cushion"), "books": books, "acts": acts, "species": "fox",
		"start_on_shelf": which == "shelf" })


## The HUD itself, as somebody connected sees it: the world's own refresh is stopped, since it only offers things in a live session.
func _hud(how: String) -> Node:
	_world.set_process(false)
	_world.get_node("UI/Lobby").visible = false
	_world._gear._close()
	_world._radial._close()
	_world._gear.set_place("The Vale", 2)
	_world._gear.set_profile("Mossy Wren", "K7Q-2MX")
	var items: Array = []
	for id in GearMenu.GRID_ORDER + GearMenu.DEV + ["return", "leave"]:
		items.append({ "id": id, "label": { "return": "Return to the Vale", "dev_mode": "Developer mode: On (fast bond)",
			"live_body": "Companion from its sheet (dev)" }.get(id, String(id).capitalize()) })
	_world._gear.set_items(items)
	var acts := [{ "id": "pet", "label": "Pet" }, { "id": "call", "label": "Call" }, { "id": "seek", "label": "Go look" }]
	if how == "trick":
		acts.append({ "id": "howl", "label": "Howl" })
	for sp in ["fox", "wolf", "cat", "rabbit", "bird"]:
		acts.append({ "id": "form:" + sp, "label": sp })
	_world._radial.visible = true
	_world._radial.set_actions(acts)
	_world._gesture_bar.set_gestures(["wave", "yawn", "hum"])
	_world._gesture_bar.set_shown(how in ["rest", "trick"])
	_world._use_button.set_item("rod", "tool", Color.WHITE)
	_world._use_button.set_verb("Find water")
	_world._hint.text = "Wander with arrows / WASD or drag.  Step up to something and Examine to look closer."
	_world._hint.modulate.a = 1.0
	_world._layout_hint()
	_world._examine_prompt.point_at(_world._player.position)
	if _notes != null:
		_notes.queue_free()
		_notes = null
		_world.make_room_for_notes([], 0.0)
	match how:
		"notes":   # the harp's nine strings, the longest row there is
			_notes = load(DIR + "mechanics/items/play.gd").get_script_constant_map()["NoteRow"].new()
			_notes.notes = range(9)
			_world.get_node("UI").add_child(_notes)
			_notes.keep_clear(_world.make_room_for_notes(_notes.buttons(), 46.0))
			_world._layout_hint()
		"shapes": _world._radial._open_row()
		"menu": _world._gear._open_sheet()
		"dev":
			_world._gear._open_sheet()
			_world._gear._dev_open = true
			_world._gear._build_sheet()
	return null


func _new(file: String, props := {}) -> Node:
	var p = load(DIR + file).new()
	for k in props:
		p.set(k, props[k])
	return p


func _open_shop() -> Node:
	return _new("shop_panel.gd", { "shop_id": "tinker", "shop_name": "The Tinker", "host": _world })


func _process(_delta: float) -> bool:
	_f += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		if args.size() > 1:
			_only = args[1].split(",")
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(router.VALE_ID, WorldData.load_json("res://tests/world_fixtures/vale.json"))
		router.current_world = router.VALE_ID
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", router.VALE_ID)
		_list()
		print("SmokeTouchSizes")
		paused = false
		return false
	paused = false
	if _f == 20:
		_net._dispatch("inventory", { "items": BAG })
		_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
	if _f < 60:
		return false
	_t += 1
	if _out != "":
		# Only the frames near each picture are drawn (the creator's little pictures of you need more of them). With no drawing
		# a frame is over at once, so run it with --fixed-fps 60, and take this out if the game ever gets GPU particles.
		RenderingServer.render_loop_enabled = _t > 34 or (_i >= 0 and _i < _windows.size() and String(_windows[_i][0]).begins_with("creator"))
	if _t == 1:
		_i += 1
		while _i < _windows.size() and _only.size() > 0 and not (String(_windows[_i][0]) in _only):
			_i += 1
		if _i >= _windows.size():
			print("ALL TOUCH SIZE CHECKS PASSED" if _fails == 0 else "TOUCH SIZES FAILED: %d" % _fails)
			quit(1 if _fails > 0 else 0)
			return true
		_net._dispatch("hotbar", { "slots": [10, 11, 12, null, null] })
		_net._dispatch("friends", FRIENDS)
		_panel = (_windows[_i][1] as Callable).call()
		if _panel != null:   # (a window stands on its own; the HUD goes back to how it rests)
			_world._gear._close()
			_world._radial._close()
			_world._gesture_bar.set_shown(false)
			_world._examine_prompt.hide_prompt()
		if _panel != null and not (_panel as Node).is_inside_tree():
			_world.get_node("UI").add_child(_panel)
		if String(_windows[_i][0]).begins_with("shop"):
			_net.shop_received.emit(_shop())
	elif _t == 4 and _windows[_i][2] != null:
		(_windows[_i][2] as Callable).call(_panel)
	elif _t == (40 if _out != "" else 12):
		var name := String(_windows[_i][0])
		if _out != "":
			root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
		var small: Array = []
		var seen := [0]
		_measure(_panel if _panel != null else _world.get_node("UI"), Rect2(Vector2.ZERO, root.get_viewport().get_visible_rect().size), small, seen)
		if small.is_empty() and seen[0] > 0:
			print("  PASS  %s: %d things to tap, all big enough" % [name, seen[0]])
		else:
			_fails += 1
			print("  FAIL  %s: %s" % [name, ", ".join(small) if seen[0] > 0 else "nothing to tap"])
		if _panel != null:
			_panel.queue_free()
			_panel = null
		_t = 0
	return false


## A button, a field, a slider, a HUD tile, the Use button, or one of the few things that hear taps on their own (a colour square).
func _is_tapped(ctl: Control) -> bool:
	if ctl is HudTile:
		return ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE
	return ctl is BaseButton or ctl is LineEdit or ctl is Slider or ctl == _world._use_button._button or String(ctl.name).begins_with("Note")


## Everything tappable under `n`: big enough, and on the screen (`clip` is what shows: a list cuts off what's scrolled away).
func _measure(n: Node, clip: Rect2, small: Array, seen: Array) -> void:
	for c in n.get_children():
		if c is CanvasLayer or not (c is Control):
			continue
		var ctl := c as Control
		if not ctl.visible:
			continue
		if _is_tapped(ctl):
			seen[0] += 1
			var said := "%s \"%s\" %.0f x %.0f" % [ctl.name, ctl.get("text") if ctl.get("text") != null else "", ctl.size.x, ctl.size.y]
			if ctl.size.x < FLOOR - 0.5 or ctl.size.y < FLOOR - 0.5:
				small.append(said)
			elif clip.size.x > 0.0 and not clip.grow(1.0).encloses(ctl.get_global_rect()):
				small.append("off the screen: " + said + str(ctl.get_global_rect()))
		_measure(ctl, Rect2() if ctl is ScrollContainer or clip.size.x <= 0.0 else clip, small, seen)
