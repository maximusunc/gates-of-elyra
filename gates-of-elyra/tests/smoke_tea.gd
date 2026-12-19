extends SceneTree
## Headless smoke test for DOZEWOOD's drowse-tea (docs/dozewood-replay-design.md, "Third pass", B; issue #182).
## Loads the real World scene from the fixture and, standing in for the server with its own messages, checks:
##   * herbs grow about the wood (pickups, three kinds, drawn), and examining one asks the server for it;
##   * the kettle hangs over the Hollow Fire and is on the examine list; Use says "Brew" by it only with two herbs;
##   * a brew asks the server; its answer makes the kettle sing and the cup lands in the bag and on the hotbar;
##   * with the cup selected: standing, Use says "Sit to sip"; sat by the fire, "Sip" (over "Brew" and "Stand up");
##   * a sip asks the server; its answer shows steam in your hands and a saucer by your companion, and your
##     companion drifts off at a nap spot in half the time for a while (DreamGate's fill scale), then as ever;
##   * a friend's sip shows on them (steam, and a saucer by their companion);
##   * a player's card offers "Pour them a cup" while you carry one, and a pour said by the server is told.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_tea.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"
const ROD := { "item_def_id": 10, "name": "Fishing Rod", "category": "tool", "key": "rod", "quantity": 1 }

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _brews := 0
var _sips := 0
var _friend = null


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
			_herb_checks()
		2:
			_kettle_checks()
		3:
			_brew_checks()
		4:
			_cup_checks()
		6:
			_sip_checks()
		8:
			_drowse_checks()
		9:
			_friend_arrives()
		12:
			_friend_checks()
		13:
			_pour_checks()
		14:
			_elsewhere_checks()
			return _finish()
	return false


func _td():
	return _world._tea_dir


func _herb_checks() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_net._my_id = "me"
	var herbs: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return String(e.get("kind", "")) == "pickup")
	_check(herbs.size() >= 20, "herbs grow about the wood (%d)" % herbs.size())
	var kinds := {}
	for e in herbs:
		kinds[String((e["tags"] as Array)[1])] = true
	_check(kinds.has("drowsy_blossom") and kinds.has("moss_mint") and kinds.has("sleepbud"), "three kinds: %s" % str(kinds.keys()))
	var views: Array = _world._scenery.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Pickup_herb_"))
	_check(views.size() == herbs.size(), "each one drawn in the scenery")
	var near: Array = herbs.filter(func(e: Dictionary) -> bool: return (e["pos"] as Vector2).distance_to(Vector2(250, 790)) < 500.0)
	_check(near.size() >= 3, "a few grow near the landing and the fire (%d)" % near.size())
	# picking one up: the server's answer (gather -> harvested + harvest_got + inventory), standing in for it
	var e: Dictionary = herbs[0]
	_net._dispatch("harvested", { "id": String(e["pickup"]), "left_ms": 180000, "by": "me" })
	_net._dispatch("harvest_got", { "id": String(e["pickup"]), "key": "moss_mint", "name": "Moss-mint", "count": 1, "total": 1 })
	_check(bool(e.get("_taken", false)), "a picked herb is gone (for a while)")
	_check(_world._hint.text.contains("moss-mint") and _world._hint.text.contains("kettle"), "the first herb says what it's for: %s" % _world._hint.text)
	_inventory([{ "item_def_id": 246, "name": "Moss-mint", "category": "material", "key": "moss_mint", "quantity": 1 }])


func _kettle_checks() -> void:
	var td = _td()
	_check(td.has_kettle(), "Dozewood has a kettle")
	_check(_world._hangout_dir.fire_view().has_kettle(), "it hangs over the Hollow Fire")
	var k: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("kettle"))
	_check(k.size() == 1, "the kettle is on the examine list")
	td.send_brew = func() -> void: _brews += 1
	td.send_sip = func(_item: String) -> void: _sips += 1
	_world._player.position = Vector2(250, 822)
	_world._companion.position = Vector2(280, 830)
	_check(td.at_kettle(), "standing south of the fire, you're at the kettle")
	_check(td.place_action().is_empty(), "with one herb, Use doesn't offer Brew")
	td.on_entry(k[0])
	_check(_brews == 0 and _world._hint.text.contains("two herbs"), "examining it says two herbs make a cup")
	_inventory([{ "item_def_id": 246, "name": "Moss-mint", "category": "material", "key": "moss_mint", "quantity": 1 },
		{ "item_def_id": 247, "name": "Lilac Sleepbud", "category": "material", "key": "sleepbud", "quantity": 1 }])
	_check(String(td.place_action().get("verb", "")) == "Brew", "with two, Use says Brew")
	_world._player.position = Vector2(250, 1000)
	_check(td.place_action().is_empty(), "but not from across the clearing")
	_world._player.position = Vector2(250, 822)


func _brew_checks() -> void:
	var td = _td()
	_world._fishing_dir.update(0.016)
	_check(_world._use_button._verb == "Brew", "the use button shows Brew")
	td.place_use()
	_check(_brews == 1, "Brew asks the server")
	_check(td.place_action().is_empty(), "and waits for its answer")
	_net._dispatch("tea_brewed", { "cups": 1, "used": [] })
	_inventory([{ "item_def_id": 248, "name": "Cup of Drowse-tea", "category": "drink", "key": "drowse_tea", "quantity": 1 }])
	_net._dispatch("hotbar", { "slots": [10, 248, null, null, null] })
	_check(_world._hangout_dir.fire_view().brewing(), "the kettle sings")
	var flavour := TeaAlmanac.flavour_name(DreamAlmanac.day_of(_net.server_unix_ms()), WorldData.load_json("res://data/tea.json")["flavours"])
	_check(_world._hint.text.contains(flavour), "you pour a cup of today's tea (%s)" % flavour)
	_check(td.cups() == 1 and td.herbs() == 0, "one cup, no herbs left")


func _cup_checks() -> void:
	var fd = _world._fishing_dir
	fd.select_slot(1)
	fd.update(0.016)
	_check(String(fd._selected_item().get("key", "")) == "drowse_tea", "the cup is the selected item")
	_check(not _td().can_sip(), "standing, it can't be sipped")
	_world._player.position = Vector2(250, 1000)
	fd.update(0.016)
	_check(_world._use_button._verb == "Sit to sip", "Use says Sit to sip (%s)" % _world._use_button._verb)
	fd.use_item()
	_check(_sips == 0 and _world._hint.text.contains("sit"), "Use says to sit first")
	_world._seat_dir.sit_on(_index("fire_log_sw_a"))


func _sip_checks() -> void:
	var fd = _world._fishing_dir
	var td = _td()
	_check(_world._player.is_sitting(), "sat on a log by the fire")
	_check(td.can_sip(), "sitting with a cup, it can be sipped")
	fd.update(0.016)
	_check(fd._place.is_empty() and _world._use_button._verb == "Sip", "the cup's Sip takes the button over Stand up")
	fd.use_item()
	_check(_sips == 1, "Sip asks the server")
	var before: int = _net.tea_until_ms
	_net._dispatch("tea_sipped", { "left": 0 })
	_inventory([])
	_check(_world._player.get_node_or_null("TeaSip") != null, "steam rises from a cup in your hands")
	var saucers: Array = td.saucers()
	_check(saucers.size() == 1, "your companion gets a saucer")
	_check(saucers.size() == 1 and (saucers[0] as Node2D).position.distance_to(_world._companion.position) < 20.0, "set down just by it")
	_check(_net.tea_until_ms > _net.server_unix_ms() + 250_000 and _net.tea_until_ms > before, "the cup works for a while (5 minutes)")
	_check(_world._hint.text.contains("nap spot"), "and in a wood with nap spots, it says so: %s" % _world._hint.text)
	_check(td.cups() == 0, "the cup is gone")


func _drowse_checks() -> void:
	var doze = _world._secret_dir._doze
	doze.update(0.016)
	var g: DreamGate = doze.gate()
	_check(is_equal_approx(g.fill_scale(), 0.5), "after a cup, your companion drifts off in half the time")
	_check(is_equal_approx(g.fill_seconds(0.0), 8.0), "(16 s for a fresh one becomes 8)")
	var keep: int = _net.tea_until_ms
	_net.tea_until_ms = _net.server_unix_ms() - 1
	doze.update(0.016)
	_check(is_equal_approx(g.fill_scale(), 1.0), "once it wears off, as ever")
	_net.tea_until_ms = keep


func _friend_arrives() -> void:
	var pd = _world._presence_dir
	pd._on_peer_joined("friend")
	var at: Vector2 = PlayerView.seats.seat(_index("fire_log_se_a"))["at"]
	_net.emit_signal("state_received", "friend", { "p": at + Vector2(0, 30), "pf": Vector2.UP, "c": at + Vector2(20, 30), "cl": Vector2.UP })
	pd.flush_puppets()
	_friend = pd._remote_pairs["friend"]["player"]
	_net.emit_signal("state_received", "friend", { "p": at, "pf": Vector2.UP, "c": at + Vector2(16, 6), "cl": Vector2.UP })
	_net.emit_signal("identity_received", "friend", { "name": "Mossy Wren", "companion_look": {}, "look": {} })


func _friend_checks() -> void:
	var td = _td()
	var before: int = td.saucers().size()
	td._since_friend_line = INF
	_net._dispatch("sipped", { "by": "friend" })
	_check(_friend.get_node_or_null("TeaSip") != null, "a friend's sip: steam in their hands")
	var comp = _world._presence_dir.peer_companion("friend")
	_check(comp == null or td.saucers().size() == before + 1, "and a saucer by their companion (drawn: %s)" % str(comp != null))
	_check(_world._hint.text.contains("Mossy Wren"), "a friend near you sipping is told: %s" % _world._hint.text)
	_net._dispatch("sipped", { "by": "me" })
	_check(td.saucers().size() == before + (1 if comp != null else 0), "our own relay echo does nothing")


func _pour_checks() -> void:
	var sd = _world._social_dir
	var sheets_before := _sheet_count()
	sd.tap_player("friend")
	_check(not _card_has("pour"), "no cup: the card offers no pour")
	_close_sheets(sheets_before)
	_inventory([{ "item_def_id": 248, "name": "Cup of Drowse-tea", "category": "drink", "key": "drowse_tea", "quantity": 2 }])
	sd.tap_player("friend")
	_check(_card_has("pour"), "with a cup, the card offers Pour them a cup")
	_close_sheets(sheets_before)
	_net._dispatch("tea_given", { "to": "friend", "name": "Mossy Wren", "left": 1 })
	_check(_world._hint.text.contains("Mossy Wren") and _td().cups() == 1, "a pour is told: %s" % _world._hint.text)
	_net._dispatch("tea_poured", { "from": "friend", "name": "Mossy Wren" })
	_check(_world._hint.text.contains("pours you a cup"), "and a cup poured for you: %s" % _world._hint.text)
	_net._dispatch("tea_refused", { "act": "give", "reason": "away" })
	_check(_world._hint.text.contains("nearer"), "too far to pour: %s" % _world._hint.text)


## Another world (Lingerlong: benches, no kettle, no nap spots): a cup still sips while you sit, with no word about naps.
func _elsewhere_checks() -> void:
	var td = _td()
	var ll := WorldData.load_json("res://tests/world_fixtures/lingerlong.json")
	td.configure(ll, null, {})
	_check(not td.has_kettle() and td.place_action().is_empty(), "Lingerlong has no kettle: nothing to brew")
	_inventory([{ "item_def_id": 248, "name": "Cup of Drowse-tea", "category": "drink", "key": "drowse_tea", "quantity": 1 }])
	_check(_world._player.is_sitting() and td.can_sip(), "but a cup sips wherever you sit")
	td._sip_wait = 0.0
	_net._dispatch("tea_sipped", { "left": 0 })
	_check(_world._player.get_node_or_null("TeaSip") != null and not _world._hint.text.contains("nap spot"),
		"steam, and no word about naps where there are none: %s" % _world._hint.text)


# ── helpers ──

func _inventory(items: Array) -> void:
	_net._dispatch("inventory", { "items": [ROD] + items })


func _sheet_cards() -> Array:
	var out: Array = []
	for n in _all(_world):
		if n is ChoiceCard:
			out.append(n)
	return out


func _sheet_count() -> int:
	return _sheet_cards().size()


func _card_has(id: String) -> bool:
	var cards := _sheet_cards()
	if cards.is_empty():
		return false
	for c in (cards[-1] as ChoiceCard).choices:
		if String((c as Dictionary).get("id", "")) == id:
			return true
	return false


func _close_sheets(keep: int) -> void:
	var cards := _sheet_cards()
	for i in range(keep, cards.size()):
		(cards[i] as Node).get_parent().remove_child(cards[i])
		(cards[i] as Node).queue_free()


func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


func _index(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	return -1


func _finish() -> bool:
	if _fails == 0:
		print("ALL DROWSE-TEA SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("DROWSE-TEA SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
