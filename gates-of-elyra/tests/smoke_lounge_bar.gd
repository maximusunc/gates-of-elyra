extends SceneTree
## Headless smoke test for LINGERLONG's BAR and its tables (docs/worlds/lingerlong.md, "Drinks" and "Sitting at a
## table"). Loads the real World scene from the fixture (no server: what the server would say is dispatched by hand):
##   * the bartender stands behind the bar; by the counter Use says "Order", away from it nothing;
##   * the drinks sheet lists the bar's drinks, today's special among them, and ordering sends `order`;
##   * the server's `order_ok` sets a glass sliding along the counter, closes the sheet and says so;
##   * a drink in your bag is sipped like tea once you sit (any drink, by its key), with its own glass in your hands;
##   * sat at a table, your companion sits up with you by its shape: it hops onto the spot, and back down.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_lounge_bar.gd

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _wait := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []
var _sips: Array = []
var _from := Vector2.ZERO
var _perch: Dictionary = {}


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
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_bar_checks()
		2:
			_order_checks()
			_wait = 10
		3:
			_poured_checks()
		4:
			_sip_checks()
		5:
			_perch_start()
			_wait = 90
		6:
			_perch_up()
			_world._companion.set_resting(false)   # asked up (a Call, a pet): it hops down
			_wait = 90
		7:
			_perch_down()
			# the real thing: sat at the table, it comes and settles by its shape (whatever it is right now)
			var c = _world._companion
			c.position = _world._player.position + Vector2(-20, 14)
			c.velocity = Vector2.ZERO
			_world._seat_dir._rested = false
			_wait = 30
		8:
			var c = _world._companion
			var sp := String(c.current_form_species())
			_check(c.is_resting(), "sat at the table, your companion settles (%s)" % sp)
			_check(c.is_perched() == (sp in ["cat", "bird", "rabbit", "wolf", "fox"]), "by its shape: perched %s as a %s" % [c.is_perched(), sp])
			_check(c.is_tucked_under() == (sp in ["wolf", "fox"]), "a wolf or a fox is under the table, not up on something (%s)" % sp)
			if c.is_tucked_under():
				var side: Vector2 = c._side_on(Vector2(-1, 0.2).normalized())
				_check(side == Vector2.LEFT and c._side_on(Vector2(0.1, 1).normalized()) == side,
					"side on, so the table's leg doesn't hide it, and it stays that way round when it looks at you")
			_world._player.stand_up()   # you get up: so does it
			_wait = 90
		9:
			_check(not _world._companion.is_resting() and not _world._companion.is_perched(), "you get up, so does it")
			# a friend's companion, perched on their screen: up on ours too
			var pd = _world._presence_dir
			pd._on_peer_joined("peer-1")
			_net.emit_signal("state_received", "peer-1", { "p": Vector2(-300, 300), "pf": Vector2.DOWN, "c": Vector2(-280, 300), "cl": Vector2.DOWN })
			pd.flush_puppets()
			pd._apply_remote_identity("peer-1", { "perch": 22 })
			_wait = 120
		10:
			var rc = _world._presence_dir._remote_pairs["peer-1"].get("companion")
			_check(rc != null and absf(float(rc.get("_perch_shown")) - 22.0) < 0.5 and rc.is_resting(),
				"a friend's companion perched on their screen hops up on ours (%s)" % (rc.get("_perch_shown") if rc != null else "none"))
			_world._presence_dir._apply_remote_identity("peer-1", { "perch": 500 })
			_check(rc != null and float(rc.call("remote_perch")) <= 48.0, "never higher than a table, whatever it's told")
			_world._presence_dir._apply_remote_identity("peer-1", {})
			_wait = 120
		11:
			var rc = _world._presence_dir._remote_pairs["peer-1"].get("companion")
			_check(rc != null and absf(float(rc.get("_perch_shown"))) < 0.5 and not rc.is_resting(), "and hops down when they get up")
			return _finish()
	return false


func _ll():
	for d in _world._kit_dirs:
		if d.has_method("at_pool_edge"):
			return d
	return null


func _bar():
	var d = _ll()
	return d.bar if d != null else null


func _bar_checks() -> void:
	var bar = _bar()
	_check(bar != null and bar.active(), "the bar is open")
	_check(bar.special() != "", "with today's special (%s)" % bar.special())
	var bt: Variant = _world._scenery.get_node_or_null("StandingPerson_bartender")
	_check(bt is Node2D and bt.has_method("apply_look"), "the bartender stands behind the bar")
	if bt is Node2D:
		_check((bt as Node2D).position.y < -60.0, "...behind the counter (%s)" % (bt as Node2D).position)
	_world._player.position = Vector2(0, 400)
	bar.update(0.1)
	_check(bar.place_action().is_empty(), "out on the floor Use offers no drink")
	_world._player.position = Vector2(-600, -14)
	bar.update(0.1)
	_check(String(bar.place_action().get("verb", "")) == "Order", "by the counter Use says Order")
	var staff: Array = bar.bartenders()
	_check(staff.size() == 3, "three bartenders along the bar (%d)" % staff.size())
	var xs: Array = []
	for b in staff:
		xs.append(roundi((b as Node2D).position.x))
	xs.sort()
	_check(xs.size() == 3 and xs[1] - xs[0] > 100 and xs[2] - xs[1] > 100, "spread out along it (%s)" % [xs])
	var west: Node2D = bar.nearest_bartender(Vector2(-760, -14))
	var east: Node2D = bar.nearest_bartender(Vector2(-320, -14))
	_check(west != null and east != null and west != east and west.position.x < east.position.x, "whoever's nearest you serves you")
	_check(bar.on_entry({ "id": "bartender_3" }) or bar.sheet() != null, "examining any of them opens the drinks")
	if bar.sheet() != null:
		var sh = bar.sheet()
		bar._sheet = null
		sh.close()


func _order_checks() -> void:
	var bar = _bar()
	bar.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	bar.open_menu()
	var sheet = bar.sheet()
	_check(sheet != null, "the drinks sheet opens")
	if sheet == null:
		return
	_check(sheet.row_count() == 6, "six drinks on it (%d)" % sheet.row_count())
	_check(bar.place_action().is_empty(), "while it's open Use doesn't offer it again")
	sheet.press(2)
	var key := String(sheet.drinks[2]["key"])
	_check(_sent.size() == 1 and _sent[0][0] == "order" and String(_sent[0][1]["key"]) == key, "a drink pressed is ordered (%s)" % [_sent])
	_net._dispatch("w:order_ok", { "key": key, "paid": 0, "price": 2, "balance": 0, "special": false })


func _poured_checks() -> void:
	var bar = _bar()
	_check(bar.sheet() == null, "the sheet closes once it's poured")
	var glass := false
	for c in _world._scenery.get_children():
		if String(c.name).begins_with("CounterGlass"):
			glass = true
	_check(glass, "a glass slides along the counter")
	_check(_world.hint_text().contains("On the house") or _world.hint_text().contains("house"), "broke, it's on the house: %s" % _world.hint_text())


func _sip_checks() -> void:
	var tea = _world._tea_dir
	tea.send_sip = func(item: String) -> void: _sips.append(item)
	_net._dispatch("inventory", { "items": [
		{ "item_def_id": 1205, "key": "ll_starfizz", "name": "Starfizz", "category": "drink", "color": [0.56, 0.58, 0.98], "quantity": 1 }] })
	_check(tea.held("ll_starfizz") == 1, "a Starfizz in the bag")
	_check(not tea.can_sip("ll_starfizz"), "standing, it can't be sipped")
	var seats = _world._player.seats
	var i: int = seats.index_of("west_table_1_s")
	_check(i >= 0, "a chair at a table")
	_world._seat_dir.sit_on(i, true)
	_check(_world._player.is_sitting() and tea.can_sip("ll_starfizz"), "sat down, it can")
	tea.use_cup("ll_starfizz")
	_check(_sips == ["ll_starfizz"], "Use sips it by its key (%s)" % [_sips])
	_net._dispatch("tea_sipped", { "left": 0, "item": "ll_starfizz" })
	var fx: Variant = _world._player.get_node_or_null("TeaSip")
	_check(fx != null and String(fx.get("key")) == "ll_starfizz", "its own glass in your hands")
	_check(_world.hint_text().contains("Starfizz"), "and its own words: %s" % _world.hint_text())
	_check(tea.held("ll_starfizz") == 0, "...and it's gone")


func _perch_start() -> void:
	var seats = _world._player.seats
	var i: int = seats.index_of("west_table_1_s")
	var c = _world._companion
	_perch = TablePerch.choose("bird", i, seats, [])
	_check(String(_perch.get("kind", "")) == "table", "a bird would sit up on the table")
	c.set_resting(false)
	_world._seat_dir._rested = true   # (as if the seat had settled it: it leaves it be)
	c.position = _world._player.position + Vector2(-20, 14)
	_from = c.position
	c.perch(_perch["spot"], float(_perch["lift"]))


func _perch_up() -> void:
	var c = _world._companion
	_check(c.is_perched() and c.position.distance_to(_perch["spot"]) < 4.0, "it hops up onto the table (%s)" % c.position)
	_check(c.is_resting(), "and rests there")
	var ident: Dictionary = _world._presence_dir._local_identity()
	_check(int(ident.get("perch", -1)) == roundi(float(_perch["lift"])), "and friends are told how high it sits (%s)" % ident.get("perch"))


func _perch_down() -> void:
	var c = _world._companion
	_check(not c.is_perched() and not c.is_resting(), "asked up, it hops back down")
	_check(c.position.distance_to(_from) < 30.0, "to about where it was (%s from %s)" % [c.position, _from])
	_check(not _world._presence_dir._local_identity().has("perch"), "and friends are told it's down")


func _finish() -> bool:
	if _fails == 0:
		print("ALL LOUNGE BAR SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("LOUNGE BAR SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
