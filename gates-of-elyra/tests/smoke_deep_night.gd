extends SceneTree
## Headless smoke test for DOZEWOOD's Deep Night and the Dream-book (docs/dozewood-replay-design.md, layer 3; #189).
## Loads the real World scene from the fixture and, standing in for the server with its own messages, checks:
##   * twelve moon-flowers are laid out, hidden, none examinable; four are open today (MoonAlmanac);
##   * lying in a hammock: still dusk for a few seconds, then YOUR sky goes to night (the wash and the vignette
##     deepen, lamps and motes lifted), and only then do today's four flowers show (and only those);
##   * getting up: the night holds a while; an open flower, walked up to, presses (asks the server) and the server's
##     answer says so (a new page, already, the twelfth); a refusal says why; a garden flower presses through the hook;
##   * after the hold the night eases back to dusk: the flowers close and can't be examined;
##   * the journal's Dream-book page shows what's pressed (drawn) and what isn't (an outline and a "?").
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_deep_night.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"
const DAY := 20420

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _sent: Array = []
var _base_tint := Color.WHITE
var _panel: Node = null


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json(FIXTURE))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			_layout_checks()
		2:
			_lie_checks()
		3:
			_press_checks()
		4:
			_dawn_checks()
		5:
			_journal_open()
		6, 7:
			pass
		8:
			_journal_checks()
			return _finish()
	return false


func _nd():
	return _world._night_dir


func _layout_checks() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_net._my_id = "me"
	var nd = _nd()
	_check(nd.active(), "Dozewood has Deep Night")
	nd.now_ms = func() -> int: return DAY * 86_400_000 + 3_600_000
	nd.send_press = func(kind: String, from: String) -> void: _sent.append([kind, from])
	nd._day = -1
	nd._check_day()
	_check(nd.open_today() == MoonAlmanac.open_today(DAY, 12, 4) and nd.open_today().size() == 4, "four of the twelve are open today: %s" % str(nd.open_today()))
	var entries: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("moon_flower"))
	_check(entries.size() == 12, "twelve moon-flowers on the examine list")
	_check(entries.all(func(e: Dictionary) -> bool: return _taken(e)), "none can be examined by day")
	var any_shown := false
	for i in 12:
		any_shown = any_shown or nd.view().showing(i)
	_check(not any_shown and nd.view().sprite(0).get_parent() == _world._scenery, "they're hidden (and stand in the depth-sorted scenery)")
	_check(nd.level() == 0.0, "it's dusk")
	_base_tint = _world._day_tint.color


func _hammock() -> int:
	var seats: SeatLogic = _world._seat_dir._seats
	for i in seats.size():
		if String(seats.seat(i)["pose"]) == "lie":
			return i
	return -1


func _lie_checks() -> void:
	var nd = _nd()
	var h := _hammock()
	_check(h >= 0, "there's a hammock")
	_world._seat_dir.sit_on(h)
	_check(_world._seat_dir.is_lying(), "lying in it")
	nd.update(3.0)
	_check(nd.level() == 0.0, "3 s in: still dusk")
	nd.update(1.5)
	_check(nd.level() > 0.0 and nd.level() < 0.5, "a moment more and the night begins (%.2f)" % nd.level())
	_check(_world._hint.text.contains("night"), "it says so: %s" % _world._hint.text)
	_check(not nd.flowers_shown(), "the flowers aren't out yet")
	for i in 8:
		nd.update(1.0)
	_check(is_equal_approx(nd.level(), 1.0) and is_equal_approx(_world.deep_night_level(), 1.0), "deep night")
	var t: Color = _world._day_tint.color
	_check(t.r < _base_tint.r - 0.2 and t.b > t.r, "the wash is deep blue (%s)" % str(t))
	_check(_world._world_art._night > 0.99 and _world._ambient_life._night > 0.99, "lamps and motes lifted")
	_check(_world._ambient_life._fireflies_wanted() > int(float(_world._ambient_life._ff_cfg.get("count", 0)) * _world._ambient_life._quality), "more motes")
	_check(nd.flowers_shown(), "the moon-flowers are out")
	var ok := true
	for i in 12:
		ok = ok and nd.view().showing(i) == nd.open_today().has(i)
	_check(ok, "today's four show, and only those")
	var e: Dictionary = _entry(nd.open_today()[0])
	_check(not _taken(e), "an open one can be examined now")
	_check(_taken(_entry(_closed())), "a closed one still can't")


func _press_checks() -> void:
	var nd = _nd()
	_world._player.stand_up()
	_check(not _world._seat_dir.is_lying(), "up and about")
	nd.update(30.0)
	_check(is_equal_approx(nd.level(), 1.0) and nd.flowers_shown(), "the night holds after getting up")
	var i: int = nd.open_today()[0]
	var k: Dictionary = nd._kinds[i]
	_world._player.position = (k["at"] as Vector2) + Vector2(200, 0)
	nd.on_entry(_entry(i))
	_check(_sent.is_empty() and _world._hint.text.contains("Walk up"), "from afar: walk up to it: %s" % _world._hint.text)
	_world._player.position = (k["at"] as Vector2) + Vector2(10, 4)
	_check(nd.on_entry(_entry(i)), "a tap on it is handled")
	_check(_sent == [[String(k["key"]), "moon"]], "standing by it, it asks the server (%s)" % str(_sent))
	_net._dispatch("flower_pressed", { "kind": k["key"], "from": "moon", "new": true, "moon": 1, "of": 12, "complete": false })
	_check(_world._hint.text.contains("Dream-book") and _world._hint.text.contains(String(k["name"])) and _world._hint.text.contains("1 of the twelve"),
		"pressed: %s" % _world._hint.text)
	_net._dispatch("flower_pressed", { "kind": k["key"], "from": "moon", "new": false, "moon": 1, "of": 12, "complete": false })
	_check(_world._hint.text.contains("already"), "again: it's there already: %s" % _world._hint.text)
	_net._dispatch("flower_refused", { "kind": k["key"], "from": "moon", "reason": "closed" })
	_check(_world._hint.text.contains("closed"), "a refusal says why: %s" % _world._hint.text)
	_net._dispatch("flower_pressed", { "kind": k["key"], "from": "moon", "new": true, "moon": 12, "of": 12, "complete": true })
	_check(_world._hint.text.contains("all twelve"), "the twelfth: %s" % _world._hint.text)
	# the Night Garden's open flowers press through the garden's hook
	_check(_world._garden_dir.on_press.is_valid(), "the Night Garden's dream-book hook is wired")
	_sent.clear()
	_world._garden_dir.on_press.call({ "kind": "moonbell", "name": "Mossy Wren", "by": "x", "at": 0, "spot": 1 })
	_check(_sent == [["moonbell", "garden"]], "a garden bloom presses too (%s)" % str(_sent))
	_net._dispatch("flower_pressed", { "kind": "moonbell", "from": "garden", "new": true, "moon": 12, "of": 12, "complete": false })
	_check(_world._hint.text.contains("moonbell") and _world._hint.text.contains("Night Garden"), "and says so: %s" % _world._hint.text)


func _dawn_checks() -> void:
	var nd = _nd()
	nd.update(60.0)
	nd.update(5.0)
	_check(nd.level() < 1.0 and nd.level() > 0.0, "after the hold the night eases back (%.2f)" % nd.level())
	_check(_world._hint.text.contains("dusk"), "it says so: %s" % _world._hint.text)
	for i in 20:
		nd.update(1.0)
	_check(nd.level() == 0.0 and _world.deep_night_level() == 0.0, "dusk again")
	_check(not nd.flowers_shown() and not nd.view().showing(nd.open_today()[0]), "the flowers have closed")
	_check(_taken(_entry(nd.open_today()[0])), "and can't be examined")
	var t: Color = _world._day_tint.color
	_check(absf(t.r - _base_tint.r) < 0.1, "the wash is the wood's own again (%s)" % str(t))


func _journal_open() -> void:
	_world._social_dir.open_journal("", "book")
	_panel = null
	for c in root.find_children("*", "", true, false):
		if c.has_method("show_page") and c.has_method("_render"):
			_panel = c
	_check(_panel != null and _panel.page == "book", "the journal opens on the Dream-book page")
	var key := String(_nd()._kinds[_nd().open_today()[0]]["key"])
	_net._dispatch("journal", { "owner": "me", "name": "Me", "entries": [],
		"dream_book": { "pages": ["moon:" + key, "garden:hushrose"], "lines": [] } })


func _journal_checks() -> void:
	if _panel == null:
		_check(false, "no journal panel")
		return
	var key := String(_nd()._kinds[_nd().open_today()[0]]["key"])
	var book: Node = _panel.find_child("DreamBook", true, false)
	_check(book != null, "the Dream-book page is shown")
	if book == null:
		return
	_check(book.find_child("Pressed_" + key, true, false) != null, "the pressed moon-flower is drawn")
	_check(book.find_child("Unpressed_" + String(_nd()._kinds[_closed()]["key"]), true, false) != null, "the others are outlines")
	_check(book.find_child("Pressed_hushrose", true, false) != null, "the garden's pressed bloom is in its row")
	var grid: GridContainer = book.find_child("MoonGrid", true, false)
	_check(grid != null and grid.get_child_count() == 12, "twelve in the moon-flower grid")
	var qs := 0
	for c in grid.get_children():
		var l: Label = c.get_child(1)
		if l.text == "?":
			qs += 1
	_check(qs == 11, "eleven still a \"?\" (%d)" % qs)
	_panel.show_page("finds")
	_check(_panel.find_child("DreamBook", true, false) == null or _panel.find_child("DreamBook", true, false).is_queued_for_deletion(), "the Finds tab goes back to the finds")
	var direct := DreamBookPage.build({ "pages": [], "lines": ["A line from an odd night."] })
	_check(direct.find_child("MoonGrid", true, false) != null and _has_text(direct, "A line from an odd night."), "the odd nights' lines have their place")
	direct.free()


func _has_text(n: Node, s: String) -> bool:
	if n is Label and (n as Label).text.contains(s):
		return true
	for c in n.get_children():
		if _has_text(c, s):
			return true
	return false


func _taken(e: Dictionary) -> bool:
	return bool(e.get("_taken", false))


func _entry(i: int) -> Dictionary:
	for e in _world._interactables:
		if int(e.get("moon_flower", -1)) == i:
			return e
	return {}


func _closed() -> int:
	for i in 12:
		if not _nd().open_today().has(i):
			return i
	return -1


func _finish() -> bool:
	if _fails == 0:
		print("ALL DEEP NIGHT SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("DEEP NIGHT SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
