extends WorldKitDirector
## THE BAZAAR's market life (docs/worlds/bazaar.md): what people say, bring, call out and set out, over the lane that bazaar.gd
## draws and stands its people in (`lane`, which makes this one and passes everything on to it). Every road ends up in the
## Bazaar, so it is where things and news from everywhere are seen, cried, smelled and talked over. The shared parts go through
## the world's own server hook (Server.Worlds.Bazaar, `w:` events); the rules are the pure BzAlmanac (scripts/world, tested).
## From the spec's `bazaar` block (written by tools/bazaar_living.py):
##
##   * MARKET TALK (`talk`, `people`): keepers, walkers and people sat about talk as you pass: a keeper's own words, or the news
##     from another world, from that world's own shared clock (an odd night in Dozewood, the tide at Ebbmere), so what's said is
##     true. Sit down and you hear more, and from further.
##   * FRESH IN (`fresh`, `goods`): a few shops a UTC day have something fresh in (a heaped basket and a chalk board; more on
##     market day, Saturday). Your companion catches the smell, goes to look, and gets a taste or a sniff.
##   * CRYING THE WARES (`cry`): Use a few steps back from a shop ("Call out"; at the counter Use is "Shop") and you call out for
##     it; shoppers drift over for everyone, more when friends call too, and drift off when the voices fade. The keeper's
##     thanks once a day. Not while the keeper is out.
##   * THE TRAVELLERS' PITCHES (`pitches`): four empty rugs. Use ("Set out") lays out what you've brought from other worlds,
##     chosen by the server from what you carry, under your name for a while; people nearby recognise it.
##   * THE PEDLAR (`pedlar`): Nim comes in from the far road one UTC day in four (BzAlmanac.pedlar_road, a DayClock twin on the
##     server) with a barrow of three curios from that road; "Browse" opens PedlarSheet and the server sells them (a ledgered
##     coin sink, one of each per player). On other days neither is there, nor in your way.
##   * The hidden drop of river-glass is out of the picture once you've taken it.
##
## Cost: a 0.25 s tick; per frame only shoppers on their way to or from a shop are moved; what's drawn is drawn once, again only
## when the day or a pitch changes; a speech bubble follows its speaker only while it shows.

const Views := preload("res://scripts/presentation/mechanics/worlds/bazaar_views.gd")
const TICK := 0.25
const CLOTHS := [Color(0.72, 0.24, 0.22), Color(0.26, 0.46, 0.58), Color(0.86, 0.62, 0.22), Color(0.44, 0.58, 0.32),
	Color(0.56, 0.32, 0.56), Color(0.82, 0.46, 0.34)]
const CROWD := "abcdefghijl"      # the crowd's sheets a shopper may wear
const WALK := 44.0                # px a second, coming over to a shop

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)
var lane: Node                    # bazaar.gd

var _cfg: Dictionary = {}
var _data: Dictionary = {}
var _stalls: Array = []           # [{ id, at, holder_at, goods, side }]
var _stall_i: Dictionary = {}     # shop id -> index
var _goods: Dictionary = {}
var _bubbles: Views.Bubbles
var _rng := RandomNumberGenerator.new()
var _acc := 0.0
var _shift_ms := 0
var _said: Dictionary = {}

# the day
var _day := -999999
var _fresh: Array = []
var _fresh_nodes: Array = []
var _market := false
var _rumours: Array = []

# talk
var _talk_wait := 6.0
var _said_pool: Dictionary = {}
var _said_today: Dictionary = {}

# fresh in
var _noticed: Dictionary = {}
var _tasted: Dictionary = {}
var _notice_wait := 0.0

# crying
var _crowds: Dictionary = {}      # shop id -> { n, until, nodes: [people], seed }
var _coming: Array = []           # shoppers on their way: [{ node, from, to, start, face, leave }]

# pitches
var _pitches: Dictionary = {}     # prop id -> { at, by, name, items, until, entry, wares }

# the pedlar
var _pcfg: Dictionary = {}
var _pedlar_road := -1
var _pedlar_entry: Dictionary = {}
var _pedlar_sheet: Node = null
var _pedlar_said: Dictionary = {}

var _drop_entry: Dictionary = {}

var _action: Dictionary = {}
var _action_kind := ""
var _action_id := ""


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	_data = data
	_cfg = data.get("bazaar", {})
	_rng.seed = 0xB1440
	_goods = _cfg.get("goods", {})
	_pcfg = _cfg.get("pedlar", {})
	for s: Dictionary in _cfg.get("stalls", []):
		_stall_i[String(s["id"])] = _stalls.size()
		_stalls.append({ "id": String(s["id"]), "at": WorldData.to_vec2(s["at"]), "holder_at": WorldData.to_vec2(s["holder_at"]),
			"goods": String(s["goods"]), "side": lane.side_of(String(s["id"])) })
	for e: Dictionary in kit.interactables:
		if String(e.get("kind", "")) == "secret":
			_drop_entry = e
		elif String(e.get("id", "")) == "lane_nim_1":
			_pedlar_entry = e
			e["label"] = String((_pcfg.get("words", {}) as Dictionary).get("label", "the pedlar"))
			e["prompt"] = "Browse"
			e["reach"] = float(_pcfg.get("reach", 60.0))
	_build_pitches()
	_bubbles = Views.Bubbles.new()
	_bubbles.name = "BzTalk"
	_bubbles.layer = 1
	add_child(_bubbles)
	_new_day(DayClock.day_of(now_ms()))
	_talk_wait = _rng.randf_range(3.0, 6.0)
	_acc = TICK


## The shared clock (the server's unix ms) plus a test shift.
func now_ms() -> int:
	return kit.now_ms() + _shift_ms


func debug_shift_ms(ms: int) -> void:
	_shift_ms += ms
	_acc = TICK


func _line(block: String, key: String) -> String:
	return String(((_cfg.get(block, {}) as Dictionary).get("lines", {}) as Dictionary).get(key, ""))


func _say_once(key: String, text: String) -> void:
	if text == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(text)


func update(delta: float) -> void:
	if delta <= 0.0:
		return
	_acc += delta
	_talk_wait -= delta
	_notice_wait -= delta
	if not _coming.is_empty():
		_move_shoppers()
	if _acc < TICK:
		return
	_acc = 0.0
	var day := DayClock.day_of(now_ms())
	if day != _day:
		_new_day(day)
	if _market and not _said.has("market_day") and _talk_wait < 4.0:
		_say_once("market_day", _line("fresh", "market_day"))
	lane.show_thing("drop", not _drop_entry.is_empty() and not kit.world_art.is_interactable_gone(int(_drop_entry.get("render_index", -1))))
	_tick_pedlar()
	_tick_crowds()
	_tick_pitches()
	_tick_fresh()
	if _talk_wait <= 0.0:
		_talk()
	for n: Node2D in _fresh_nodes:
		n.modulate = lane.light_at(n.position)
	_refresh_action()


# -------------------------------------------------------------------------------------------------------------- the day
func _new_day(day: int) -> void:
	_day = day
	var fresh: Dictionary = _cfg.get("fresh", {})
	_market = BzAlmanac.is_market_day(day, fresh)
	_fresh = BzAlmanac.fresh_today(day, _stalls.size(), fresh)
	_rumours = BzAlmanac.rumours_today(day, now_ms(), (_cfg.get("talk", {}) as Dictionary).get("rumours", []))
	_said_today.clear()
	for n: Node in _fresh_nodes:
		n.queue_free()
	_fresh_nodes.clear()
	for i: int in _fresh:
		var st: Dictionary = _stalls[i]
		var f := Views.FreshIn.new()
		for c in (_goods[st["goods"]] as Dictionary).get("heap", []):
			f.heap.append(WorldData.to_color(c))
		f.side = -float(st["side"])                       # (clear of the end the keeper comes out by)
		f.position = (st["holder_at"] as Vector2) + Vector2(-float(st["side"]) * 25.0, 7.0)
		f.modulate = lane.light_at(f.position)
		kit.scenery.add_child(f)
		_fresh_nodes.append(f)
	_set_pedlar_day(day)
	_block_the_way()


## The baskets, and Nim's barrow while it's here, are in your way like anything else standing about.
func _block_the_way() -> void:
	var fences: Array = (_data.get("fences", []) as Array).filter(func(f: Dictionary) -> bool: return not f.has("fresh"))
	for f: Node2D in _fresh_nodes:
		var end := f.position + Vector2(f.side * 20.0, -1.0)
		fences.append({ "fresh": true, "from": [f.position.x - f.side * 5.0, f.position.y - 1.0], "to": [end.x, end.y], "thickness": 4.0 })
	_data["fences"] = fences
	for p: Dictionary in _data.get("props", []):
		if String(p["id"]) == "lane_nim_1":
			p["solid"] = pedlar_here()
	kit.host.rebuild_world_solids()


## Today's fresh shops (indices), and whether it's market day.
func fresh_stalls() -> Array:
	return _fresh


func is_market_day() -> bool:
	return _market


func stall(i: int) -> Dictionary:
	return _stalls[i] if i >= 0 and i < _stalls.size() else {}


func rumours() -> Array:
	return _rumours


# ---------------------------------------------------------------------------------------------------------- market talk
func _talk() -> void:
	var talk: Dictionary = _cfg.get("talk", {})
	var seated := kit.player.is_sitting()
	var gap: Array = talk.get("gap_seated" if seated else "gap", [7.0, 15.0])
	_talk_wait = _rng.randf_range(float(gap[0]), float(gap[1]))
	var me := kit.player.position
	var near := float(talk.get("near_seated" if seated else "near", 90.0))
	var options: Array = []
	for p: Dictionary in lane.people():
		if (p["node"] as Node2D).position.distance_to(me) < near and p["doing"] != "sign":
			options.append(p)
	if options.is_empty():
		_talk_wait = minf(_talk_wait, 2.0)
		return
	var pick: Dictionary = options[_rng.randi() % options.size()]
	var who: Node2D = pick["node"]
	var line := _line_for(pick)
	if line == "":
		return
	_bubbles.say(who, Vector2.ZERO, line, float(talk.get("show_s", 5.0)))
	if kit.companion.is_met() and _rng.randf() < 0.5:
		kit.companion.glance_toward(who.position + Vector2(0, -12))


## What somebody (lane.people) says: a keeper with something fresh in cries it; someone beside a set-out pitch remarks on what's
## on it; people with a name have their own words; and anyone passes on a rumour from another world (one of today's, about half
## the time) or the market's own talk.
func _line_for(p: Dictionary) -> String:
	var who := String(p["who"])
	if who == "nim":
		return _pedlar_greet()
	var words: Dictionary = (_cfg.get("people", {}) as Dictionary).get(who, {})
	match String(p["doing"]):
		"back":
			return String(words.get("back", ""))
		"out":
			return _one_of(words.get("out", []))
	if _stall_i.has(who) and int(_stall_i[who]) in _fresh and _rng.randf() < 0.6:
		return _cry_of(String(_stalls[int(_stall_i[who])]["goods"]))
	var remark := _remark_near((p["node"] as Node2D).position)
	if remark != "" and _rng.randf() < 0.7:
		return remark
	if not words.is_empty() and _rng.randf() < 0.5:
		return _one_of(words.get("home", []))
	if _said_today.size() < _rumours.size() and _rng.randf() < float((_cfg.get("talk", {}) as Dictionary).get("today_share", 0.5)):
		return String(_rumours[BzAlmanac.next_line(_rumours.size(), _said_today, _rng.randi())])
	var talk: Dictionary = _cfg.get("talk", {})
	var pool: Array = (talk.get("always", []) as Array) + (talk.get("bazaar", []) as Array)
	return String(pool[BzAlmanac.next_line(pool.size(), _said_pool, _rng.randi())])


func _one_of(lines: Array) -> String:
	return String(lines[_rng.randi() % lines.size()]) if not lines.is_empty() else ""


func _cry_of(goods: String) -> String:
	return _one_of((_goods.get(goods, {}) as Dictionary).get("cries", []))


## A neighbour's remark on something set out on a pitch near `at`, or "".
func _remark_near(at: Vector2) -> String:
	var pcfg: Dictionary = _cfg.get("pitches", {})
	for id in _pitches:
		var p: Dictionary = _pitches[id]
		if String(p["by"]) == "" or (p["items"] as Array).is_empty() or (p["at"] as Vector2).distance_to(at) > 150.0:
			continue
		var it: Dictionary = (p["items"] as Array)[_rng.randi() % (p["items"] as Array).size()]
		var w := BzAlmanac.world_of(String(it.get("key", "")), String(it.get("cat", "")), pcfg)
		var r := String((pcfg.get("remarks", {}) as Dictionary).get(w, ""))
		if r != "":
			return r
	return ""


## Say something now (a test, or a screenshot).
func debug_talk() -> void:
	_talk()


func bubbles() -> Views.Bubbles:
	return _bubbles


# ------------------------------------------------------------------------------------------------------------- fresh in
func _tick_fresh() -> void:
	if not kit.companion.is_met():
		return
	var fresh: Dictionary = _cfg.get("fresh", {})
	var me := kit.player.position
	var reach := float(fresh.get("taste_reach", 60.0))
	for i: int in _fresh:
		var st: Dictionary = _stalls[i]
		var id := String(st["id"])
		if lane.keeper_out(id):
			continue
		var at: Vector2 = st["holder_at"]
		var d := me.distance_to(at)
		var g: Dictionary = _goods.get(String(st["goods"]), {})
		if not _tasted.has(id) and d < reach and kit.companion.position.distance_to(at) < reach + 20.0:
			_tasted[id] = true
			_noticed[id] = true
			kit.hint(String(g.get("taste", g.get("nose", ""))))
			kit.companion.delight_at(at + Vector2(0, -10))
			_bubbles.say(lane.person(id), Vector2.ZERO, _cry_of(String(st["goods"])), 4.0)
			return
		if not _noticed.has(id) and _notice_wait <= 0.0 and d < float(fresh.get("notice", 230.0)) and d > 70.0:
			_noticed[id] = true
			_notice_wait = float(fresh.get("gap_s", 22.0))
			kit.hint(_line("fresh", "noticed") % String(g.get("fresh", "")))
			kit.companion.glance_toward(at)
			kit.companion.issue_command("visit", at + Vector2(0, 12))
			return


# ----------------------------------------------------------------------------------------------------- crying the wares
func _cry_stall_near(at: Vector2) -> int:
	var best := -1
	var best_d := float((_cfg.get("cry", {}) as Dictionary).get("reach", 112.0))
	for i in _stalls.size():
		var d := (_stalls[i]["holder_at"] as Vector2).distance_to(at)
		if d < best_d:
			best_d = d
			best = i
	return best


func cry() -> void:
	var i := _cry_stall_near(kit.player.position)
	if i < 0:
		kit.hint(_line("cry", "far"))
		return
	send_world.call("cry", { "stall": String(_stalls[i]["id"]) })


func _on_cried(p: Dictionary) -> void:
	var id := String(p.get("stall", ""))
	if not _stall_i.has(id):
		return
	var st: Dictionary = _stalls[int(_stall_i[id])]
	var by := String(p.get("by", ""))
	var mine := by != "" and by == Net.local_id()
	var criers := int(p.get("criers", 1))
	var before := crowd_at(id)
	_set_crowd(id, criers, int(p.get("left_ms", 0)))
	# the crier's own voice, over them
	var who: Node2D = kit.player if mine else kit.presence.peer_avatar(by)
	if who != null:
		_bubbles.say(who, Vector2.ZERO, _cry_of(String(st["goods"])), 4.0)
	var near := kit.player.position.distance_to(st["at"]) < 420.0
	if mine:
		if _said.has("cry_first"):
			kit.hint(_line("cry", "again"))
		else:
			_say_once("cry_first", _line("cry", "first"))
		if kit.companion.is_met():
			kit.companion.delight_at(st["holder_at"])
	elif near and String(p.get("name", "")) != "":
		kit.hint(_line("cry", "friend") % [String(p.get("name", "")), String((_goods.get(String(st["goods"]), {}) as Dictionary).get("name", "shop"))])
	if criers >= 2 and before > 0 and near:
		_say_once("cry_together", _line("cry", "together"))


func _set_crowd(id: String, criers: int, left_ms: int) -> void:
	var c: Dictionary = _crowds.get(id, { "n": 0, "until": 0, "nodes": [], "seed": int(_stall_i.get(id, 0)) * 7 + 3 })
	c["until"] = now_ms() + left_ms
	var want := BzAlmanac.crowd_size(criers, _cfg.get("cry", {})) if left_ms > 0 else 0
	c["n"] = want
	_crowds[id] = c
	_fill_crowd(id)


## Bring the crowd at a shop to its size: new shoppers walk over and fade in; when it shrinks they walk off and fade.
func _fill_crowd(id: String) -> void:
	var c: Dictionary = _crowds[id]
	var st: Dictionary = _stalls[int(_stall_i[id])]
	var nodes: Array = c["nodes"]
	var want := int(c["n"])
	var spots := BzAlmanac.crowd_spots(st["at"], (st["holder_at"] as Vector2) + Vector2(0, -14), maxi(want, 1), int(c["seed"]), 22.0)
	while nodes.size() < want:
		var k := nodes.size()
		var spot: Vector2 = spots[k]
		var p: Node2D = lane.new_person("crowd_%s.png" % CROWD[(int(c["seed"]) + k * 5) % CROWD.length()])
		p.position = spot + Vector2(_rng.randf_range(-34, 34), 44.0)
		p.modulate.a = 0.0
		kit.scenery.add_child(p)
		p.create_tween().tween_property(p, "modulate:a", 1.0, 0.5)
		_walk_to(p, spot, false)
		nodes.append(p)
	while nodes.size() > want:
		var p: Node2D = nodes.pop_back()
		_walk_to(p, p.position + Vector2(_rng.randf_range(-46, 46), 48.0), true)
		p.create_tween().tween_property(p, "modulate:a", 0.0, 0.9).set_delay(0.4)


func _walk_to(p: Node2D, to: Vector2, leave: bool) -> void:
	_coming = _coming.filter(func(w: Dictionary) -> bool: return w["node"] != p)
	_coming.append({ "node": p, "from": p.position, "to": to, "start": Time.get_ticks_msec(), "leave": leave })


func _move_shoppers() -> void:
	for w: Dictionary in _coming.duplicate():
		var p: Node2D = w["node"]
		var from: Vector2 = w["from"]
		var to: Vector2 = w["to"]
		var gone := (Time.get_ticks_msec() - int(w["start"])) / 1000.0 * WALK
		var there := gone >= from.distance_to(to)
		p.position = to if there else from.move_toward(to, gone)
		lane.step(p, { "moving": not there, "gone": gone, "face": Vector2.UP if there else to - from })
		lane.light_someone(p, p.position, 1.0)
		if there:
			_coming.erase(w)
			if w["leave"]:
				p.queue_free()


func _tick_crowds() -> void:
	var now := now_ms()
	for id: String in _crowds:
		var c: Dictionary = _crowds[id]
		if int(c["n"]) > 0 and now >= int(c["until"]):
			c["n"] = 0
			_fill_crowd(id)
			if kit.player.position.distance_to(_stalls[int(_stall_i[id])]["at"]) < 200.0:
				kit.hint(_line("cry", "thinned"))
		for p: Node2D in c["nodes"]:
			lane.light_someone(p, p.position, 0.5)


## How many shoppers stand at stall `id` now.
func crowd_at(id: String) -> int:
	return int((_crowds.get(id, {}) as Dictionary).get("n", 0))


func crowd_nodes(id: String) -> Array:
	return (_crowds.get(id, {}) as Dictionary).get("nodes", [])


# ---------------------------------------------------------------------------------------------- the travellers' pitches
func _build_pitches() -> void:
	for s: Dictionary in (_cfg.get("pitches", {}) as Dictionary).get("stalls", []):
		var id := String(s["id"])
		var at := WorldData.to_vec2(s["at"])
		var entry: Dictionary = {}
		for e: Dictionary in kit.interactables:
			if String(e.get("id", "")) == id:
				entry = e
		entry["reach"] = float((_cfg["pitches"] as Dictionary).get("reach", 56.0))
		var w := Views.Wares.new()
		w.position = at
		kit.scenery.add_child(w)
		_pitches[id] = { "at": at, "by": "", "name": "", "items": [], "until": 0, "entry": entry, "wares": w }
	_show_pitches()


func _apply_pitch(p: Dictionary) -> void:
	var id := String(p.get("stall", ""))
	if not _pitches.has(id):
		return
	var pt: Dictionary = _pitches[id]
	var was := String(pt["by"])
	pt["by"] = String(p.get("by", ""))
	pt["name"] = String(p.get("name", ""))
	pt["items"] = p.get("items", []) if p.get("items", []) is Array else []
	pt["until"] = now_ms() + int(p.get("left_ms", 0))
	var mine := String(pt["by"]) != "" and String(pt["by"]) == Net.local_id()
	if mine and was != Net.local_id():
		kit.hint(_line("pitches", "set"))
		# your companion settles in front of your pitch, like a shop cat
		if kit.companion.is_met():
			kit.companion.issue_command("visit", (pt["at"] as Vector2) + Vector2(14, 26))
	elif not mine and was == Net.local_id() and was != "" and String(pt["by"]) == "":
		kit.hint(_line("pitches", "packed"))
	_show_pitches()


func _show_pitches() -> void:
	for id: String in _pitches:
		var pt: Dictionary = _pitches[id]
		var held := String(pt["by"]) != ""
		var e: Dictionary = pt["entry"]
		e["label"] = ("%s's pitch" % String(pt["name"])) if held else "an empty pitch"
		e["prompt"] = "Pack up" if held and String(pt["by"]) == Net.local_id() else ("Examine" if held else "Set out")
		var w: Views.Wares = pt["wares"]
		w.items = pt["items"] if held else []
		w.mark = CLOTHS[BzAlmanac.cloth_of(String(pt["by"]), CLOTHS.size())]
		w.queue_redraw()
	kit.invalidate_nearest()


func _tick_pitches() -> void:
	var now := now_ms()
	var changed := false
	for id: String in _pitches:
		var pt: Dictionary = _pitches[id]
		if String(pt["by"]) != "" and now >= int(pt["until"]):
			pt["by"] = ""
			pt["items"] = []
			changed = true
		(pt["wares"] as Node2D).modulate = lane.light_at(pt["at"])
	if changed:
		_show_pitches()


func _pitch_near(at: Vector2) -> String:
	for id: String in _pitches:
		if (_pitches[id]["at"] as Vector2).distance_to(at) < float((_cfg["pitches"] as Dictionary).get("reach", 56.0)):
			return id
	return ""


func pitch_of(id: String) -> Dictionary:
	return _pitches.get(id, {})


func pitch_ids() -> Array:
	return _pitches.keys()


func _use_pitch(id: String) -> void:
	var pt: Dictionary = _pitches[id]
	var pcfg: Dictionary = _cfg["pitches"]
	if (pt["at"] as Vector2).distance_to(kit.player.position) > float(pcfg.get("reach", 56.0)) + 10.0:
		kit.hint(_line("pitches", "far"))
		return
	var by := String(pt["by"])
	if by != "" and by == Net.local_id():
		send_world.call("pitch_pack", { "stall": id })
	elif by != "":
		kit.hint(_line("pitches", "theirs") % [String(pt["name"]), BzAlmanac.describe_wares(pt["items"], pcfg)])
	else:
		send_world.call("pitch_set", { "stall": id })


## A pitch set out with a few things (a screenshot): returns where it is.
func debug_pitch() -> Vector2:
	var id := String(_pitches.keys()[0])
	_apply_pitch({ "stall": id, "by": Net.local_id(), "name": "Juniper Comet", "left_ms": 900000, "items": [
		{ "key": "lf_cut_moth", "name": "Paper Moth", "cat": "trinket", "color": [0.94, 0.90, 0.80] },
		{ "key": "dh_owl_feather", "name": "Owl's Feather", "cat": "trinket", "color": [0.78, 0.70, 0.58] },
		{ "key": "tw_marble", "name": "Glass Marble", "cat": "material", "color": [0.5, 0.7, 0.9] },
		{ "key": "sh_glass_bell", "name": "Glass Bell", "cat": "trinket", "color": [0.7, 0.9, 0.86] }] })
	return _pitches[id]["at"]


# ----------------------------------------------------------------------------------------------------------- the pedlar
func _set_pedlar_day(day: int) -> void:
	_pedlar_road = BzAlmanac.pedlar_road(day, _pcfg)
	var here := _pedlar_road >= 0
	lane.show_thing("nim", here)
	lane.person("nim").visible = here
	_pedlar_entry["_taken"] = not here
	_pedlar_said.clear()
	var words: Dictionary = _pcfg.get("words", {})
	# the market talks about her: she's here, or due tomorrow
	var extra: Array = words.get("here", []) if here else (words.get("due", []) if BzAlmanac.pedlar_due(day, _pcfg) else [])
	if not extra.is_empty():
		_rumours.append(String(extra[posmod(DayClock.mix(day, 31), extra.size())]))
	if not here and is_instance_valid(_pedlar_sheet):
		_pedlar_sheet.close()
	kit.invalidate_nearest()


func pedlar_here() -> bool:
	return _pedlar_road >= 0


func _road() -> Dictionary:
	var roads: Array = _pcfg.get("roads", [])
	return roads[_pedlar_road] if _pedlar_road >= 0 and _pedlar_road < roads.size() else {}


func _pedlar_greet() -> String:
	var r := _road()
	var pool: Array = (r.get("tales", []) as Array) + ((_pcfg.get("words", {}) as Dictionary).get("greet", []) as Array)
	return String(pool[_rng.randi() % pool.size()]) if not pool.is_empty() else ""


## Noticing her: a word as you come into the square, a greeting up close, your companion's nose.
func _tick_pedlar() -> void:
	if _pedlar_road < 0:
		return
	var words: Dictionary = _pcfg.get("words", {})
	var at: Vector2 = _pedlar_entry["pos"]
	var d := kit.player.position.distance_to(at)
	if d < float(_pcfg.get("notice", 220.0)) and not _pedlar_said.has("arrive"):
		_pedlar_said["arrive"] = true
		kit.hint(String(words.get("arrive", "")) % String(_road().get("tag", "up the far road")))
	if d < 80.0 and not _pedlar_said.has("greet"):
		_pedlar_said["greet"] = true
		_bubbles.say(lane.person("nim"), Vector2.ZERO, _pedlar_greet(), 5.0)
	if d < 120.0 and not _pedlar_said.has("smell") and kit.companion.is_met():
		_pedlar_said["smell"] = true
		kit.companion.glance_toward(at)
		kit.companion.issue_command("visit", at + Vector2(-34, 12))
		get_tree().create_timer(2.5).timeout.connect(func() -> void:
			if is_instance_valid(self) and _pedlar_road >= 0:
				kit.hint(String(words.get("smell", ""))))


## Look at what's on the barrow: the server says what's there today and what it costs.
func open_pedlar() -> void:
	if _pedlar_road < 0:
		return
	if kit.player.position.distance_to(_pedlar_entry["pos"]) > float(_pcfg.get("reach", 56.0)) + 16.0:
		kit.hint(String((_pcfg.get("words", {}) as Dictionary).get("far", "")))
		return
	send_world.call("pedlar_open", {})


func buy_curio(key: String) -> void:
	send_world.call("pedlar_buy", { "key": key })


func _on_pedlar_stock(p: Dictionary) -> void:
	var words: Dictionary = _pcfg.get("words", {})
	if not bool(p.get("here", false)):
		kit.hint(String(words.get("gone", "")))
		return
	kit.wallet(int(p.get("balance", 0)))
	var items: Array = []
	for it in p.get("items", []):
		if it is Dictionary:
			var row: Dictionary = (it as Dictionary).duplicate()
			row["line"] = String((_pcfg.get("lines", {}) as Dictionary).get(String(row.get("key", "")), ""))
			items.append(row)
	if is_instance_valid(_pedlar_sheet):
		_pedlar_sheet.refresh(items, int(p.get("balance", 0)))
		return
	var sheet := Views.PedlarSheet.new()
	sheet.title = String(words.get("label", "the pedlar"))
	sheet.road = String(_road().get("name", "the far road"))
	sheet.tale = _pedlar_greet()
	sheet.items = items
	sheet.balance = int(p.get("balance", 0))
	sheet.buy = buy_curio
	_pedlar_sheet = sheet
	sheet.closed.connect(func() -> void: _pedlar_sheet = null)
	if kit.host != null and kit.host.has_method("open_sheet"):
		kit.host.open_sheet(sheet)
	if kit.companion != null:
		kit.companion.notify_interaction(_pedlar_entry["pos"], "bz_pedlar", ["person", "market"])


func pedlar_sheet() -> Node:
	return _pedlar_sheet


func _on_pedlar_sold(p: Dictionary) -> void:
	var words: Dictionary = _pcfg.get("words", {})
	var bal := int(p.get("balance", 0))
	kit.wallet(bal)
	kit.hint(String(words.get("bought", "")) % [String(p.get("name", "")).to_lower(), int(p.get("coins", 0))])
	if kit.companion.is_met():
		kit.companion.delight_at(_pedlar_entry["pos"])
	if is_instance_valid(_pedlar_sheet):
		_pedlar_sheet.mark_owned(String(p.get("key", "")), bal)


func _on_pedlar_refused(p: Dictionary) -> void:
	var words: Dictionary = _pcfg.get("words", {})
	var line := String(words.get({ "have": "have", "coins": "coins", "gone": "gone", "away": "far" }.get(String(p.get("reason", "")), ""), ""))
	if line != "":
		kit.hint(line)
	if is_instance_valid(_pedlar_sheet):
		_pedlar_sheet.unbusy()


## Stand the clock on a day the pedlar is in, on her road `road` (a test, or a screenshot); returns where she stands.
func debug_pedlar_day(road := -1) -> Vector2:
	var day := DayClock.day_of(now_ms())
	for k in 64:
		var r := BzAlmanac.pedlar_road(day + k, _pcfg)
		if r >= 0 and (road < 0 or r == road):
			_shift_ms += k * 86400000
			_new_day(day + k)
			break
	return _pedlar_entry.get("pos", Vector2.ZERO)


# ------------------------------------------------------------------------------------------------------ examine and Use
func on_entry(entry: Dictionary) -> bool:
	if entry == _pedlar_entry:
		open_pedlar()
		return true
	if _pitches.has(String(entry.get("id", ""))):
		_use_pitch(String(entry["id"]))
		return true
	return false


func _refresh_action() -> void:
	_action = {}
	_action_kind = ""
	_action_id = ""
	if kit.player.is_sitting():
		return
	var me := kit.player.position
	if _pedlar_road >= 0 and me.distance_to(_pedlar_entry["pos"]) < float(_pcfg.get("reach", 60.0)):
		_action = { "verb": "Browse", "icon": "coin", "rank": 7 }
		_action_kind = "pedlar"
		return
	var pid := _pitch_near(me)
	if pid != "":
		var by := String(_pitches[pid]["by"])
		if by == "" or by == Net.local_id():
			_action = { "verb": "Pack up" if by != "" else "Set out", "icon": "coin", "rank": 4 }
			_action_kind = "pitch"
			_action_id = pid
			return
	var i := _cry_stall_near(me)
	if i >= 0 and not lane.keeper_out(String(_stalls[i]["id"])):
		_action = { "verb": "Call out", "icon": "coin", "rank": 3, "last": true }
		_action_kind = "cry"
		_action_id = String(_stalls[i]["id"])


func place_action() -> Dictionary:
	return _action


func place_look() -> void:
	_refresh_action()


func place_use() -> void:
	match _action_kind:
		"pitch":
			_use_pitch(_action_id)
		"cry":
			cry()
		"pedlar":
			open_pedlar()


# ----------------------------------------------------------------------------------------------------------- the server
func _on_world_event(event: String, p: Dictionary) -> void:
	match event:
		"cried":
			_on_cried(p)
		"cry_paid":
			kit.hint(_line("cry", "paid") % int(p.get("coins", 0)))
			kit.wallet(int(p.get("balance", 0)))
		"cry_refused":
			var why: String = { "away": "far", "keeper_out": "out" }.get(String(p.get("reason", "")), "")
			if why != "":
				kit.hint(_line("cry", why))
		"crowds":
			for c in p.get("crowds", []):
				if c is Dictionary and _stall_i.has(String(c.get("stall", ""))):
					_set_crowd(String(c["stall"]), int(c.get("criers", 1)), int(c.get("left_ms", 0)))
		"pitch":
			_apply_pitch(p)
		"pitches":
			for pt in p.get("pitches", []):
				if pt is Dictionary:
					_apply_pitch(pt)
		"pitch_refused":
			var key: String = { "taken": "taken", "nothing": "nothing", "away": "far" }.get(String(p.get("reason", "")), "")
			if key != "":
				kit.hint(_line("pitches", key))
		"pedlar_stock":
			_on_pedlar_stock(p)
		"pedlar_sold":
			_on_pedlar_sold(p)
		"pedlar_refused":
			_on_pedlar_refused(p)
		"pedlar_bought":
			# somebody else buys from her: said if you're by the barrow
			if _pedlar_road >= 0 and kit.player.position.distance_to(_pedlar_entry["pos"]) < 200.0:
				kit.hint(String((_pcfg.get("words", {}) as Dictionary).get("bought_friend", "")) % [String(p.get("name", "Somebody")),
					String(p.get("item", "curio")).to_lower()])
