extends SceneTree
## Headless smoke test for THE BAZAAR's "living in the market" (docs/worlds/bazaar.md). Loads the real World scene from
## the fixture, swaps the director's sender for a recorder, plays the server's answers to it, and checks every piece:
##   * the market's trade is untouched: the fishmonger, the tinker, the carpenter and the dye shop are where they were;
##   * goods on the counters, and today's fresh-in stalls (more on market day);
##   * market talk: a stallholder or walker near you says something, in a bubble over them;
##   * fresh in: by a fresh stall with your companion, it gets a taste; its keeper says what's in;
##   * crying the wares: Use says Call out by a minded stall and sends it; the server's answer gathers shoppers there,
##     more for two voices, and they go when the voices fade (the clock, nothing sent);
##   * the travellers' pitches: Use says Set out by an empty one; the server's answer lays your things out; Use then says
##     Pack up; a friend's pitch reads aloud; it frees itself when its time is up;
##   * the stallholders turn to watch you go by.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_bazaar_living.gd

const BAZAAR_ID := "33333333-3333-3333-3333-333333333333"
const FIXTURE := "res://tests/world_fixtures/bazaar.json"

var _world: Node
var _net: Node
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
			_bz = _world.get_node_or_null("Kit_bazaar")
			_check(_bz != null, "the Bazaar's own director is loaded")
			if _bz == null:
				return _finish()
			_bz.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
			_market_checks()
		2:
			_goods_checks()
		3:
			_talk_checks()
		4:
			_fresh_checks()
		5:
			_cry_checks()
		6:
			_pitch_checks()
		7:
			_turn_checks()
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
	_bz._last_pos = Vector2.INF
	_bz._acc = 1.0
	_bz.update(0.01)


func _entry(pred: Callable) -> Dictionary:
	for e in _world._interactables:
		if pred.call(e):
			return e
	return {}


func _market_checks() -> void:
	print("the market itself")
	var fish := _entry(func(e: Dictionary) -> bool: return String(e.get("buys", "")) == "fish")
	var tinker := _entry(func(e: Dictionary) -> bool: return bool(e.get("crafts", false)))
	var carp := _entry(func(e: Dictionary) -> bool: return String(e.get("builds", "")) == "house")
	var shop := _entry(func(e: Dictionary) -> bool: return String(e.get("kind", "")) == "shopkeeper")
	_check(not fish.is_empty() and not tinker.is_empty() and not carp.is_empty() and not shop.is_empty(),
		"the fishmonger, the tinker, the carpenter and the colour merchant are all still there")
	_check(not fish.is_empty() and (fish["pos"] as Vector2).distance_to(Vector2(844, 331)) < 1.0, "the fishmonger hasn't moved")
	# a tap on them is still theirs: the director never claims them
	_check(not _bz.on_entry(fish) and not _bz.on_entry(tinker) and not _bz.on_entry(carp), "the director leaves the trade alone")


func _goods_checks() -> void:
	print("goods and fresh in")
	var gv: Node2D = _bz.goods_view()
	_check(gv != null and gv.get_parent() == _world._world_art, "the goods are drawn in the flat layer, over the stalls")
	_check(_bz.stall_count() >= 40, "every minded stall is known (%d)" % _bz.stall_count())
	var fresh: Array = _bz.fresh_stalls()
	_check(fresh.size() == (6 if _bz.is_market_day() else 3), "today's fresh stalls: %d (market day: %s)" % [fresh.size(), _bz.is_market_day()])
	_check(gv.fresh == fresh, "the goods view shows them")
	_check(_bz.rumours() is Array, "today's rumours from the other worlds: %d" % (_bz.rumours() as Array).size())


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
	_at(Vector2(-375, 290))
	_bz.debug_talk()
	_check(_bz.bubbles().showing() == before, "nobody near, nobody talks")


func _fresh_checks() -> void:
	print("fresh in")
	var i: int = int(_bz.fresh_stalls()[0])
	var st: Dictionary = _bz.stall(i)
	var holder_at: Vector2 = st["holder_at"]
	_at(holder_at + Vector2(0, 160) * (holder_at - (st["at"] as Vector2)).normalized())
	_bz._notice_wait = 0.0
	_bz._tick_fresh()
	_check(_bz._noticed.has(String(st["id"])), "your companion catches the smell from down the lane")
	_check(_hint().begins_with("Your companion has caught a smell"), "and says so: \"%s\"" % _hint())
	_at(holder_at + (holder_at - (st["at"] as Vector2)).normalized() * 20.0, holder_at + Vector2(14, 20))
	_bz._tick_fresh()
	_check(_bz._tasted.has(String(st["id"])), "by the stall together, it has a taste (or a sniff)")
	var e := _entry(func(x: Dictionary) -> bool: return String(x.get("id", "")) == String(st["holder"]))
	_check(not e.is_empty() and _bz.on_entry(e), "examining its keeper is the director's")
	_check(_hint().contains("Have a look"), "and they say what's fresh in: \"%s\"" % _hint())


func _cry_checks() -> void:
	print("crying the wares")
	var st: Dictionary = _bz.stall(2)
	var id := String(st["id"])
	_at((st["holder_at"] as Vector2) + ((st["holder_at"] as Vector2) - (st["at"] as Vector2)).normalized() * 24.0)
	var a: Dictionary = _bz.place_action()
	_check(String(a.get("verb", "")) == "Call out", "Use says Call out by a minded stall (got %s)" % a)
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
	_check(not (_bz.goods_view().pitches as Array).is_empty(), "what you set out is drawn on the counter")
	var e := _entry(func(x: Dictionary) -> bool: return String(x.get("bz_pitch", "")) == id)
	_check(String(e.get("prompt", "")) == "Pack up" and String(e.get("label", "")) == "Me's pitch", "its bubble says so")
	# a friend's pitch, next door, reads aloud
	var id2 := String(ids[1])
	var at2: Vector2 = _bz.pitch_of(id2)["at"]
	_bz._on_world_event("pitch", { "stall": id2, "by": "friend", "name": "Juniper Comet", "left_ms": 1000,
		"items": [{ "key": "dh_owl_feather", "name": "Owl's Feather", "cat": "trinket" }, { "key": "golden_carp", "name": "Golden Carp", "cat": "rare_fish" }] })
	_at(at2 + Vector2(0, 34))
	var e2 := _entry(func(x: Dictionary) -> bool: return String(x.get("bz_pitch", "")) == id2)
	_check(String(e2.get("prompt", "")) == "Examine" and _bz.place_action().is_empty() or String(_bz.place_action().get("verb", "")) == "Call out",
		"you can't set out on somebody else's pitch")
	_bz.on_entry(e2)
	_check(_hint() == "Juniper Comet's pitch: an owl's feather from Drifthallow and a golden carp.", "it reads aloud: \"%s\"" % _hint())
	# a neighbour remarks on it
	_check(_bz._remark_near(at2) != "", "the stallholders nearby have something to say about it")
	_bz.debug_shift_ms(2000)
	_bz.update(0.3)
	_check(String(_bz.pitch_of(id2)["by"]) == "", "when its time is up, it's free again")
	_bz._on_world_event("pitch", { "stall": id, "by": "", "name": "", "items": [], "left_ms": 0 })
	_check(_hint() == "You pack your things away again.", "packing up says so")


func _turn_checks() -> void:
	print("the stallholders watch you go by")
	var st: Dictionary = _bz.stall(5)
	_at((st["holder_at"] as Vector2) + Vector2(20, 20))
	_check(_bz.turned().has(String(st["holder"])), "the stallholder you pass turns to look")
	_at(Vector2(-375, 290))
	_check(not _bz.turned().has(String(st["holder"])), "and turns back to the lane when you've gone")
