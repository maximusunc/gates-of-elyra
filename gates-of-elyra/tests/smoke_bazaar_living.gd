extends SceneTree
## Headless smoke test for THE BAZAAR's "living in the market" (docs/worlds/bazaar.md). Loads the real World scene from
## the fixture, swaps the director's sender for a recorder, plays the server's answers to it, and checks every piece:
##   * today's fresh-in shops (more on market day), a basket and a board at each;
##   * market talk: a keeper or walker near you says something, in a bubble over them;
##   * fresh in: by a fresh shop with your companion, it gets a taste;
##   * crying the wares: Use says Call out a few steps back from a shop and sends it; the server's answer gathers shoppers
##     there, more for two voices, and they go when the voices fade (the clock, nothing sent); not while the keeper is out;
##   * the travellers' pitches: Use says Set out by an empty one; the server's answer lays your things out; Use then says
##     Pack up; a friend's pitch reads aloud; it frees itself when its time is up;
##   * the pedlar: on one of her days she and the barrow are in the square, Use says Browse and asks the server what's on it;
##     her window lists it, a Buy is sent, the sale is marked; on other days neither is there, nor in your way;
##   * the drop of river-glass is in the alley until you've taken it.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_bazaar_living.gd

const BAZAAR_ID := "33333333-3333-3333-3333-333333333333"
const FIXTURE := "res://tests/world_fixtures/bazaar.json"
## The keepers' clock, pinned: 2026-12-07 00:00 UTC (a Monday, not market day; the pedlar's day, on the sea road), so the
## rounds are where the checks expect whatever the hour.
const PINNED_MS := 20794 * 86400000

var _world: Node
var _net: Node
var _lane: Node
var _bz: Node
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
		# Pin the shared clock (Net.server_unix_ms) to PINNED_MS, so the day's fresh stalls, market day and the
		# keepers' rounds are the same whenever the test runs (they read the real clock otherwise).
		_net._clock_offset_ms = float(PINNED_MS) - Time.get_unix_time_from_system() * 1000.0
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(BAZAAR_ID, _spec)
		router.current_world = BAZAAR_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", BAZAAR_ID)
		return false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_lane = _world.get_node_or_null("Kit_bazaar")
			_check(_lane != null and _lane.market != null, "the Bazaar's own director is loaded, and its market")
			if _lane == null or _lane.market == null:
				return _finish()
			_bz = _lane.market
			_bz.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
			_day_checks()
		2:
			_talk_checks()
		3:
			_fresh_checks()
		4:
			_cry_checks()
		5:
			_pitch_checks()
		6:
			_pedlar_checks()
		7:
			_drop_checks()
			return _finish()
	return false


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		print("  FAIL  ", label)
		_fails += 1


func _finish() -> bool:
	if _fails == 0:
		print("ALL BAZAAR LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("BAZAAR LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _hint() -> String:
	var l := _world.get_node_or_null("UI/HintLabel") as Label
	return l.text if l != null else ""


func _at(p: Vector2, c := Vector2.INF) -> void:
	_world._player.position = p
	_world._companion.position = c if c != Vector2.INF else p + Vector2(-14, 10)
	_bz._acc = 1.0
	_bz.update(0.01)


func _entry(pred: Callable) -> Dictionary:
	for e in _world._interactables:
		if pred.call(e):
			return e
	return {}


func _day_checks() -> void:
	print("the day")
	_check(_bz.stall(15).has("at") and _bz.stall(16).is_empty(), "sixteen shops to call out for")
	var fresh: Array = _bz.fresh_stalls()
	_check(fresh.size() == 3 and not _bz.is_market_day() and _bz._fresh_nodes.size() == 3, "three have something fresh in today")
	_bz._new_day(20792)
	_check(_bz.is_market_day() and _bz.fresh_stalls().size() == 6, "six on market day")
	_bz._new_day(20794)
	_check((_bz.rumours() as Array).size() > 0, "today's news from the other worlds: %d" % (_bz.rumours() as Array).size())
	for who in _spec["bazaar"]["people"]:
		if _lane.person(who) == null:
			_check(false, "%s has words but isn't here" % who)
	_check(_lane.person("ottoline") != null and _lane.person("benedek") != null, "everyone with words of their own is here")


func _talk_checks() -> void:
	print("market talk")
	var st: Dictionary = _bz.stall(0)
	_at((st["holder_at"] as Vector2) + Vector2(0, 20))
	_bz.debug_talk()
	_check(_bz.bubbles().showing() >= 1, "somebody near you says something")
	var said: Array = _bz.bubbles().texts()
	_check(not said.is_empty() and String(said[0]).length() > 8, "and it's a line: \"%s\"" % (said[0] if not said.is_empty() else ""))
	# far from everyone, nobody talks
	var before: int = _bz.bubbles().showing()
	_at(Vector2(-722, -368))
	_bz.debug_talk()
	_check(_bz.bubbles().showing() == before, "nobody near, nobody talks")


func _fresh_checks() -> void:
	print("fresh in")
	var i: int = int(_bz.fresh_stalls()[0])
	var st: Dictionary = _bz.stall(i)
	var holder_at: Vector2 = st["holder_at"]
	_at(holder_at + Vector2(100, 70))
	_bz._notice_wait = 0.0
	_bz._tick_fresh()
	_check(_bz._noticed.has(String(st["id"])), "your companion catches the smell from down the lane")
	_check(_hint().begins_with("Your companion has caught a smell"), "and says so: \"%s\"" % _hint())
	_at(holder_at + Vector2(0, 20), holder_at + Vector2(14, 20))
	_bz._tick_fresh()
	_check(_bz._tasted.has(String(st["id"])), "by the stall together, it has a taste (or a sniff)")


func _cry_checks() -> void:
	print("crying the wares")
	var st: Dictionary = _bz.stall(2)
	var id := String(st["id"])
	_at((st["holder_at"] as Vector2) + Vector2(0, 84))
	var a: Dictionary = _bz.place_action()
	_check(String(a.get("verb", "")) == "Call out", "Use says Call out a few steps back from a shop (got %s)" % a)
	var ball := {}
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://") + "../server/priv/items/play.json"))["items"]:
		if d["key"] == "ball":
			ball = { "item_def_id": int(d["id"]), "key": "ball", "name": d["name"], "category": d["category"], "quantity": 1, "use": d["use"],
				"attrs": d.get("attrs", {}), "color": d["color"] }
	_net._inventory = [ball]
	_net._has_inventory = true
	_net.inventory_received.emit([ball])
	_net.hotbar_received.emit([ball["item_def_id"], null, null, null, null])
	for p in _world._fishing_dir.places:
		if p.get_script().resource_path.ends_with("shop_director.gd"):   # (by name: a class here would load before Net is there)
			p.update(1.0)      # (it looks where you are on a slow timer)
	_world._fishing_dir.select_slot(0)
	_world._fishing_dir._refresh_use()
	_check(_world._use_button._verb == "Throw", "but with a ball in your hand it's yours to throw (got %s)" % _world._use_button._verb)
	_net.hotbar_received.emit([null, null, null, null, null])
	_world._fishing_dir._refresh_use()
	_check(_world._use_button._verb == "Call out", "and with nothing in your hand it's Call out again (got %s)" % _world._use_button._verb)
	_sent.clear()
	_bz.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "cry" and String(_sent[0][1]["stall"]) == id, "and sends the cry for that stall")
	_bz._on_world_event("cried", { "stall": id, "by": "me", "name": "Me", "criers": 1, "left_ms": 120000 })
	_check(_bz.crowd_at(id) == 4, "shoppers gather (got %d)" % _bz.crowd_at(id))
	var nodes: Array = _bz.crowd_nodes(id)
	_check(nodes.size() == 4 and (nodes[0] as Node).get_parent() == _world._scenery, "drawn as people in the lane")
	_check(_bz.bubbles().texts().size() > 0, "your call is over you")
	_bz._on_world_event("cried", { "stall": id, "by": "friend", "name": "Juniper Comet", "criers": 2, "left_ms": 120000 })
	_check(_bz.crowd_at(id) == 6, "a second voice draws more (got %d)" % _bz.crowd_at(id))
	_bz._on_world_event("cry_paid", { "coins": 4, "balance": 104 })
	_check(_hint().contains("4 coins"), "the stallholder's thanks: \"%s\"" % _hint())
	_bz.debug_shift_ms(121000)
	_bz.update(0.3)
	_check(_bz.crowd_at(id) == 0, "when the voices fade, the crowd drifts off")
	_at((st["holder_at"] as Vector2) + Vector2(0, 40))
	var use: Dictionary = _world._use_action() if _world.has_method("_use_action") else {}
	_check(use.is_empty() or String(use.get("verb", "")) == "Shop", "at the counter Use is still the shop's")
	_bz._on_world_event("cry_refused", { "reason": "keeper_out" })
	_check(_hint().contains("nobody minding"), "while the keeper is out there's no calling: \"%s\"" % _hint())
	# a newcomer is told who's gathered where
	_bz._on_world_event("crowds", { "crowds": [{ "stall": id, "criers": 1, "left_ms": 50000 }] })
	_check(_bz.crowd_at(id) == 4, "a crowd already gathered is there when you arrive")


func _pitch_checks() -> void:
	print("the travellers' pitches")
	var ids: Array = _bz.pitch_ids()
	_check(ids.size() == 4, "four pitches")
	var id := String(ids[0])
	var at: Vector2 = _bz.pitch_of(id)["at"]
	_at(at + Vector2(0, 34))
	var a: Dictionary = _bz.place_action()
	_check(String(a.get("verb", "")) == "Set out", "Use says Set out by an empty pitch (got %s)" % a)
	_sent.clear()
	_bz.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "pitch_set", "and asks the server to lay your things out")
	_bz._on_world_event("pitch", { "stall": id, "by": "me", "name": "Me", "left_ms": 900000,
		"items": [{ "key": "lf_cut_moth", "name": "Paper Moth", "cat": "trinket", "color": [1, 1, 1] }] })
	_bz._refresh_action()
	_check(String(_bz.place_action().get("verb", "")) == "Pack up", "your pitch: Use says Pack up")
	_check((_bz.pitch_of(id)["wares"].items as Array).size() == 1, "what you set out is laid on the rug")
	var e := _entry(func(x: Dictionary) -> bool: return String(x.get("id", "")) == id)
	_check(String(e.get("prompt", "")) == "Pack up" and String(e.get("label", "")) == "Me's pitch", "its bubble says so")
	# a friend's pitch, next door, reads aloud
	var id2 := String(ids[1])
	var at2: Vector2 = _bz.pitch_of(id2)["at"]
	_bz._on_world_event("pitch", { "stall": id2, "by": "friend", "name": "Juniper Comet", "left_ms": 1000,
		"items": [{ "key": "dh_owl_feather", "name": "Owl's Feather", "cat": "trinket" }, { "key": "golden_carp", "name": "Golden Carp", "cat": "rare_fish" }] })
	_at(at2 + Vector2(0, 34))
	var e2 := _entry(func(x: Dictionary) -> bool: return String(x.get("id", "")) == id2)
	_check(String(e2.get("prompt", "")) == "Examine" and _bz.place_action().is_empty() or String(_bz.place_action().get("verb", "")) == "Call out",
		"you can't set out on somebody else's pitch")
	_bz.on_entry(e2)
	_check(_hint() == "Juniper Comet's pitch: an owl's feather from Drifthallow and a golden carp.", "it reads aloud: \"%s\"" % _hint())
	# a neighbour remarks on it
	_check(_bz._remark_near(at2) != "", "people nearby have something to say about it")
	_bz.debug_shift_ms(2000)
	_bz.update(0.3)
	_check(String(_bz.pitch_of(id2)["by"]) == "", "when its time is up, it's free again")
	_bz._on_world_event("pitch", { "stall": id, "by": "", "name": "", "items": [], "left_ms": 0 })
	_check(_hint() == "You pack your things away again.", "packing up says so")


func _pedlar_checks() -> void:
	print("the pedlar")
	_bz._new_day(20794)
	_check(_bz.pedlar_here() and _bz._pedlar_road == 2, "on her day she's here, up the sea road")
	var barrow: Node2D = _lane._things["nim"]
	_check(barrow.visible and _lane.person("nim").visible, "she and her barrow stand in the square")
	var e := _entry(func(x: Dictionary) -> bool: return String(x.get("id", "")) == "lane_nim_1")
	_check(not e.is_empty() and not bool(e.get("_taken", false)) and String(e.get("label", "")) == "Nim the pedlar", "and you can walk up to her")
	_check((_bz.rumours() as Array).any(func(r: String) -> bool: return r.contains("pedlar") or r.contains("Nim")), "the lane says she's in")
	var at: Vector2 = e["pos"]
	_check(_blocked(at), "her barrow is in your way")
	_at(at + Vector2(0, 30))
	_check(_hint().contains("Nim the pedlar has come along the sea road"), "you notice her: \"%s\"" % _hint())
	_check(String(_bz.place_action().get("verb", "")) == "Browse", "Use says Browse by her barrow")
	_sent.clear()
	_bz.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "pedlar_open", "and asks the server what's on it")
	var items := [{ "key": "bz_bottled_ship", "name": "Ship in a Bottle", "cat": "trinket", "color": [0.5, 0.7, 0.6], "price": 18, "owned": false },
		{ "key": "bz_pink_conch", "name": "Pink Conch", "cat": "trinket", "color": [0.9, 0.7, 0.6], "price": 10, "owned": true },
		{ "key": "bz_woven_star", "name": "Woven Star", "cat": "trinket", "color": [0.8, 0.7, 0.4], "price": 8, "owned": false }]
	_bz._on_world_event("pedlar_stock", { "here": true, "road": 2, "items": items, "balance": 30 })
	var sheet: Node = _bz.pedlar_sheet()
	_check(sheet != null and sheet.row_count() == 3, "her window lists today's three curios")
	_sent.clear()
	sheet._buy("bz_woven_star")
	_check(_sent.size() == 1 and _sent[0][0] == "pedlar_buy" and String(_sent[0][1]["key"]) == "bz_woven_star", "Buy asks the server")
	_bz._on_world_event("pedlar_sold", { "key": "bz_woven_star", "name": "Woven Star", "coins": 8, "balance": 22 })
	_check(_hint().contains("woven star") and _hint().contains("8 coins"), "the sale: \"%s\"" % _hint())
	var owned := false
	for it in sheet.items:
		if String(it["key"]) == "bz_woven_star":
			owned = bool(it["owned"])
	_check(owned and sheet.balance == 22, "and her window marks it yours")
	_bz._on_world_event("pedlar_refused", { "reason": "have", "key": "bz_pink_conch" })
	_check(_hint().contains("one of those already"), "one each: \"%s\"" % _hint())
	sheet.close()
	# the day before she comes, the lane says so; on the day after, she's gone
	_bz._new_day(20793)
	_check(not _bz.pedlar_here() and not barrow.visible and not _lane.person("nim").visible and bool(e.get("_taken", false)), "on other days they're gone")
	_check(not _blocked(at), "and nothing stands in your way there")
	_check((_bz.rumours() as Array).any(func(r: String) -> bool: return r.contains("tomorrow")), "and the day before, the lane says she's due")
	_bz._new_day(20795)
	_check(not (_bz.rumours() as Array).any(func(r: String) -> bool: return r.contains("pedlar") and r.contains("tomorrow")), "but not when she isn't")


## Whether something solid stands at `p`.
func _blocked(p: Vector2) -> bool:
	return Solids.resolve(p, 7.0, Solids.build(_world._world_data, [], _world._collision_cfg), Rect2(-2000, -2000, 4000, 4000), 0.0).distance_to(p) > 0.5


func _drop_checks() -> void:
	print("the drop of river-glass")
	var drop: Node2D = _lane._things["drop"]
	var e := _entry(func(x: Dictionary) -> bool: return String(x.get("kind", "")) == "secret")
	_at(Vector2(-722, -340))
	_check(not e.is_empty() and drop.visible and drop.position.distance_to(e["pos"]) < 20.0, "it lies at the end of the alley, where you can pick it up")
	_world._world_art.take_interactable(int(e.get("render_index", -1)))
	_at(Vector2(-722, -340))
	_check(not drop.visible, "and is gone once you've taken it")
