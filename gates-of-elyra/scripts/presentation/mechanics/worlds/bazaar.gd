extends WorldKitDirector
## THE BAZAAR's own director: LIVING IN THE MARKET (docs/worlds/bazaar.md). Every road ends up in the Bazaar, so it is
## where things and news from everywhere are seen, cried, smelled and talked over. None of the world kit's furniture;
## the market's trade (the fishmonger, the tinker, the carpenter, the dye shop, trading) is untouched. The shared parts
## go through the world's own server hook (Server.Worlds.Bazaar, `w:` events); the rules are the pure BzAlmanac
## (scripts/world, tested). From the spec's `bazaar` block (written by tools/bazaar_living.py):
##
##   * GOODS ON THE COUNTERS: every plain stall shows what it sells (brass pots, glass, silk, rugs, lanterns).
##   * MARKET TALK (`talk`): the people in the lane talk as you pass, and what they say is the news from every other
##     world, from those worlds' own shared clocks (an odd night in Dozewood, the tide at Ebbmere, tonight's bill at
##     Lanternfold), so what's said is true. Sit on the fountain's rim and you hear more, and from further.
##   * FRESH IN (`fresh`, `goods`): a few stalls a UTC day have something fresh in (a heaped basket and a chalk board;
##     more on market day, Saturday). Your companion catches the smell, goes to look, and gets a taste or a sniff.
##   * CRYING THE WARES (`cry`): Use by a minded stall ("Call out") and you cry its wares; shoppers drift over to it for
##     everyone, more when friends call too, and drift off again when the voices fade. The stallholder's thanks once a day.
##   * THE TRAVELLERS' PITCHES (`pitches`): four empty stalls. Use ("Set out") lays out what you've brought from other
##     worlds, chosen by the server from what you carry, under your name for a while; the neighbours recognise it.
##   * The stallholders turn to watch you go by.
##   * THE KEEPERS (`keepers`, tools/bazaar_keepers.py): every stallholder has a name, and twelve of them have a round
##     on a 20-minute shared cycle (pure BzKeepers over the server's clock, so everyone sees the same): a stroll to the
##     fountain, a visit to a neighbour's stall, sweeping, beating a rug, crying their wares, along baked paths. The
##     four trade keepers (fishmonger, tinker, carpenter, colour merchant) come straight back to their stall when you
##     come near it (on your own screen), and their stalls serve wherever they are: the trade handlers run before
##     this director. Lines come from the keeper's own words.
##   * THE PEDLAR (`pedlar`): Nim comes in from the far road one UTC day in four (BzAlmanac.pedlar_road, a DayClock
##     twin on the server) with a barrow of three curios from that road; "Browse" opens PedlarSheet and the server sells
##     them (`w:pedlar_open`, `w:pedlar_buy`: a ledgered coin sink, one of each per player). Market talk tells of her.
##
## Cost: a 0.25 s tick (the day, the crowds' and pitches' time, the talk timer, the fresh stalls' noticing, Use's cache,
## the keepers' round states and the pedlar's noticing, and, only after you've moved, the stallholders near you); per
## frame only a keeper who is walking is moved; the goods are drawn once, again only when the day or a pitch changes; a
## speech bubble follows its speaker only while it shows.

const Views := preload("res://scripts/presentation/mechanics/worlds/bazaar_views.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const TICK := 0.25
const CLOTHS := [Color(0.72, 0.24, 0.22), Color(0.26, 0.46, 0.58), Color(0.86, 0.62, 0.22), Color(0.44, 0.58, 0.32),
	Color(0.56, 0.32, 0.56), Color(0.82, 0.46, 0.34)]

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

var _cfg: Dictionary = {}
var _stalls: Array = []           # [{ id, at, holder, holder_at, face, goods, plain }]
var _stall_i: Dictionary = {}     # stall id -> index
var _holder_i: Dictionary = {}    # holder id -> stall index
var _goods: Dictionary = {}
var _goods_view: Views.Goods
var _bubbles: Views.Bubbles
var _rng := RandomNumberGenerator.new()
var _acc := 0.0
var _shift_ms := 0
var _said: Dictionary = {}

# the day
var _day := -999999
var _fresh: Array = []
var _market := false
var _rumours: Array = []

# talk
var _walkers: Array = []          # nodes
var _holders: Dictionary = {}     # holder id -> node
var _people_found := false
var _talk_wait := 6.0
var _said_pool: Dictionary = {}
var _said_today: Dictionary = {}

# fresh in
var _noticed: Dictionary = {}
var _tasted: Dictionary = {}
var _notice_wait := 0.0

# crying
var _crowds: Dictionary = {}      # stall id -> { n, until, nodes: [PlayerView], seed }

# pitches
var _pitches: Dictionary = {}     # stall id -> { at, by, name, items, until, entry }

# stallholders turning to watch you
var _turned: Dictionary = {}      # holder id -> its own facing
var _last_pos := Vector2.INF

var _action: Dictionary = {}
var _action_kind := ""
var _action_id := ""

# the keepers: names, and the twelve with a round of their own (BzKeepers)
var _kcfg: Dictionary = {}
var _names: Dictionary = {}       # prop id -> { name, role }
var _keepers: Array = []          # [{ id, data, node, entry, state, recall: {} or { from, at_ms, path }, said_leg }]
var _keeper_i: Dictionary = {}    # prop id -> index into _keepers
var _moving: Array = []           # indices of keepers walking or pacing now (moved every frame, nothing else is)

# the pedlar
var _pcfg: Dictionary = {}
var _pedlar_road := -1
var _pedlar_node: PlayerView
var _barrow: Sprite2D
var _pedlar_entry: Dictionary = {}
var _pedlar_sheet: Node = null
var _pedlar_said: Dictionary = {}


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	_cfg = data.get("bazaar", {}) if data.get("bazaar", {}) is Dictionary else {}
	if _cfg.is_empty():
		return
	_rng.seed = 0xB1440
	_goods = _cfg.get("goods", {})
	for s in _cfg.get("stalls", []):
		if not (s is Dictionary):
			continue
		var st := { "id": String(s.get("id", "")), "at": WorldData.to_vec2(s.get("at", [0, 0])),
			"holder": String(s.get("holder", "")), "holder_at": WorldData.to_vec2(s.get("holder_at", [0, 0])),
			"face": WorldData.to_vec2(s.get("face", [0, 1])), "goods": String(s.get("goods", "")), "plain": bool(s.get("plain", false)) }
		_stall_i[st["id"]] = _stalls.size()
		_holder_i[st["holder"]] = _stalls.size()
		_stalls.append(st)
	_build_goods()
	_build_pitches()
	_build_keepers()
	_build_pedlar()
	_bubbles = Views.Bubbles.new()
	_bubbles.name = "BzTalk"
	_bubbles.layer = 1
	add_child(_bubbles)
	_new_day(kit.today())
	_talk_wait = _rng.randf_range(3.0, 6.0)
	_acc = TICK


## The shared clock (the server's unix ms) plus a test shift.
func now_ms() -> int:
	return kit.now_ms() + _shift_ms


func debug_shift_ms(ms: int) -> void:
	_shift_ms += ms
	_acc = TICK


## Pin the shared clock to `ms` (a test, or a screenshot).
func debug_pin_ms(ms: int) -> void:
	_shift_ms = ms - kit.now_ms()
	_acc = TICK


func _line(block: String, key: String) -> String:
	return String(((_cfg.get(block, {}) as Dictionary).get("lines", {}) as Dictionary).get(key, ""))


func _say_once(key: String, text: String) -> void:
	if text == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(text)


func update(delta: float) -> void:
	if delta <= 0.0 or _cfg.is_empty():
		return
	_acc += delta
	_talk_wait -= delta
	_notice_wait -= delta
	if not _moving.is_empty():
		_move_keepers(_moving)
	if _acc < TICK:
		return
	_acc = 0.0
	if not _people_found:
		_find_people()
	var day := DayClock.day_of(now_ms())
	if day != _day:
		_new_day(day)
	if _market and not _said.has("market_day") and _talk_wait < 4.0:
		_say_once("market_day", _line("fresh", "market_day"))
	_tick_keepers()
	_tick_pedlar()
	_tick_crowds()
	_tick_pitches()
	_tick_fresh()
	_tick_turn()
	if _talk_wait <= 0.0:
		_talk()
	_refresh_action()


# ------------------------------------------------------------------------------------------------------- the day
func _new_day(day: int) -> void:
	_day = day
	var fresh: Dictionary = _cfg.get("fresh", {})
	_market = BzAlmanac.is_market_day(day, fresh)
	_fresh = BzAlmanac.fresh_today(day, _stalls.size(), fresh)
	_rumours = BzAlmanac.rumours_today(day, now_ms(), (_cfg.get("talk", {}) as Dictionary).get("rumours", []))
	_said_today.clear()
	if _goods_view != null:
		_goods_view.fresh = _fresh
		_goods_view.queue_redraw()
	_set_pedlar_day(day)


## Today's fresh stalls (indices into the stalls), and whether it's market day.
func fresh_stalls() -> Array:
	return _fresh


func is_market_day() -> bool:
	return _market


func stall_count() -> int:
	return _stalls.size()


func stall(i: int) -> Dictionary:
	return _stalls[i] if i >= 0 and i < _stalls.size() else {}


func rumours() -> Array:
	return _rumours


# ---------------------------------------------------------------------------------------- goods on the counters
func _build_goods() -> void:
	_goods_view = Views.Goods.new()
	_goods_view.name = "BzGoods"
	for st in _stalls:
		_goods_view.stalls.append({ "at": st["at"], "holder_at": st["holder_at"], "goods": st["goods"], "plain": st["plain"] })
	for k in _goods:
		var g: Dictionary = _goods[k]
		var look: Dictionary = g.get("look", {})
		if not look.is_empty():
			var cols: Array = []
			for c in look.get("colors", []):
				cols.append(WorldData.to_color(c))
			_goods_view.looks[k] = { "shape": String(look.get("shape", "")), "colors": cols }
		var heap: Array = []
		for c in g.get("heap", []):
			heap.append(WorldData.to_color(c))
		_goods_view.heaps[k] = heap
	kit.world_art.add_child(_goods_view)


func goods_view() -> Node2D:
	return _goods_view


# ------------------------------------------------------------------------------------------------------- people
## The lane's walkers and the stallholders, as the ambient director spawned them (looked up once they exist).
func _find_people() -> void:
	if kit.scenery == null:
		return
	for n in kit.scenery.get_children():
		var nm := String(n.name)
		if nm.begins_with("AmbientPerson_"):
			_walkers.append(n)
		elif nm.begins_with("StandingPerson_"):
			var id := nm.substr("StandingPerson_".length())
			if _holder_i.has(id):
				_holders[id] = n
			if _keeper_i.has(id):
				_keepers[int(_keeper_i[id])]["node"] = n
	_people_found = not _holders.is_empty()


func _holder_node(stall_i: int) -> Node2D:
	if stall_i < 0 or stall_i >= _stalls.size():
		return null
	return _holders.get(String(_stalls[stall_i]["holder"]), null)


# --------------------------------------------------------------------------------------------------- market talk
func _talk() -> void:
	var talk: Dictionary = _cfg.get("talk", {})
	var seated := kit.player != null and kit.player.is_sitting()
	var gap: Array = talk.get("gap_seated" if seated else "gap", [7.0, 15.0])
	_talk_wait = _rng.randf_range(float(gap[0]), float(gap[1]))
	if kit.player == null:
		return
	var me := kit.player.position
	var near := float(talk.get("near_seated" if seated else "near", 70.0))
	var hold_near := float(talk.get("near_seated" if seated else "holder_near", 64.0))
	# who's close enough to overhear: stallholders first (they talk the most), then the lane's walkers
	var options: Array = []
	for id in _holders:
		var n: Node2D = _holders[id]
		if is_instance_valid(n) and n.position.distance_to(me) < hold_near:
			options.append([n, int(_holder_i[id])])
	for n in _walkers:
		if is_instance_valid(n) and (n as Node2D).visible and (n as Node2D).position.distance_to(me) < near:
			options.append([n, -1])
	# the trade keepers and the colour merchant talk too (they aren't among the minded stalls)
	for k in _keepers:
		var kn: Node2D = k["node"]
		if kn != null and is_instance_valid(kn) and not _holder_i.has(String(k["id"])) and kn.position.distance_to(me) < hold_near:
			options.append([kn, -1])
	if options.is_empty():
		_talk_wait = minf(_talk_wait, 2.0)
		return
	var pick: Array = options[_rng.randi() % options.size()]
	var who: Node2D = pick[0]
	var line := _keeper_line_of(who)
	if line == "":
		line = _line_for(int(pick[1]), who)
	if line == "":
		return
	_bubbles.say(who, Vector2.ZERO, line, float(talk.get("show_s", 5.0)))
	if kit.companion != null and kit.companion.is_met() and _rng.randf() < 0.5:
		kit.companion.glance_toward(who.position + Vector2(0, -12))


## What `who` says: a fresh stall's keeper cries what's in; a keeper beside a set-out pitch remarks on what's on it;
## anyone else passes on a rumour from another world (one of today's, about half the time) or the lane's own talk.
func _line_for(stall_i: int, who: Node2D) -> String:
	var talk: Dictionary = _cfg.get("talk", {})
	if stall_i >= 0:
		if stall_i in _fresh and _rng.randf() < 0.7:
			return _cry_of(String(_stalls[stall_i]["goods"]))
		var remark := _remark_near(who.position)
		if remark != "" and _rng.randf() < 0.7:
			return remark
	if not _rumours.is_empty() and _rng.randf() < float(talk.get("today_share", 0.5)) and _said_today.size() < _rumours.size():
		var i := BzAlmanac.next_line(_rumours.size(), _said_today, _rng.randi())
		return String(_rumours[i])
	var pool: Array = (talk.get("always", []) as Array) + (talk.get("bazaar", []) as Array)
	var j := BzAlmanac.next_line(pool.size(), _said_pool, _rng.randi())
	return String(pool[j]) if j >= 0 else ""


func _cry_of(goods: String) -> String:
	var cries: Array = (_goods.get(goods, {}) as Dictionary).get("cries", [])
	return String(cries[_rng.randi() % cries.size()]) if not cries.is_empty() else ""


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
	_find_people()
	_talk_wait = 0.0
	_talk()


func bubbles() -> Views.Bubbles:
	return _bubbles


# ------------------------------------------------------------------------------------------------------ fresh in
func _tick_fresh() -> void:
	if kit.player == null or kit.companion == null or not kit.companion.is_met():
		return
	var fresh: Dictionary = _cfg.get("fresh", {})
	var me := kit.player.position
	for i in _fresh:
		var st: Dictionary = _stalls[int(i)]
		var id := String(st["id"])
		var holder_at: Vector2 = st["holder_at"]
		var d := me.distance_to(holder_at)
		if not _tasted.has(id) and d < float(fresh.get("taste_reach", 60.0)) \
				and kit.companion.position.distance_to(holder_at) < float(fresh.get("taste_reach", 60.0)) + 20.0:
			_tasted[id] = true
			_noticed[id] = true
			var g: Dictionary = _goods.get(String(st["goods"]), {})
			kit.hint(String(g.get("taste", g.get("nose", ""))))
			kit.companion.delight_at(holder_at + Vector2(0, -10))
			var who := _holder_node(int(i))
			if who != null:
				_bubbles.say(who, Vector2.ZERO, _cry_of(String(st["goods"])), 4.0)
			return
		if not _noticed.has(id) and _notice_wait <= 0.0 and d < float(fresh.get("notice", 230.0)) and d > 70.0:
			_noticed[id] = true
			_notice_wait = float(fresh.get("gap_s", 22.0))
			var g2: Dictionary = _goods.get(String(st["goods"]), {})
			kit.hint(_line("fresh", "noticed") % String(g2.get("fresh", g2.get("name", ""))))
			kit.companion.glance_toward(holder_at)
			kit.companion.issue_command("visit", _front_of(st, 22.0))
			return


## A point on the lane in front of a stall's keeper, `out` px further into the lane.
func _front_of(st: Dictionary, out: float) -> Vector2:
	var d: Vector2 = (st["holder_at"] as Vector2) - (st["at"] as Vector2)
	d = d.normalized() if d.length() > 0.01 else Vector2.DOWN
	return (st["holder_at"] as Vector2) + d * out


## The first of today's fresh stalls (a screenshot stands you by it).
func debug_fresh_stall() -> Vector2:
	return (_stalls[int(_fresh[0])]["holder_at"] as Vector2) if not _fresh.is_empty() else Vector2.ZERO


# ------------------------------------------------------------------------------------------------ crying the wares
func _cry_stall_near(at: Vector2) -> int:
	var reach := float((_cfg.get("cry", {}) as Dictionary).get("reach", 62.0))
	var best := -1
	var best_d := reach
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
	var i: int = _stall_i[id]
	var st: Dictionary = _stalls[i]
	var by := String(p.get("by", ""))
	var mine := by != "" and by == Net.local_id()
	var criers := int(p.get("criers", 1))
	var before := int((_crowds.get(id, {}) as Dictionary).get("n", 0))
	_set_crowd(id, criers, int(p.get("left_ms", 0)))
	# the crier's own voice, over them
	var who: Node2D = kit.player if mine else (kit.presence.peer_avatar(by) if kit.presence != null else null)
	if who != null:
		_bubbles.say(who, Vector2.ZERO, _cry_of(String(st["goods"])), 4.0)
	var near := kit.player != null and kit.player.position.distance_to(st["at"]) < 420.0
	var goods_name := String((_goods.get(String(st["goods"]), {}) as Dictionary).get("name", "the stall"))
	if mine:
		if _said.has("cry_first"):
			kit.hint(_line("cry", "again"))
		else:
			_say_once("cry_first", _line("cry", "first"))
		if kit.companion != null and kit.companion.is_met():
			kit.companion.delight_at(st["holder_at"])
	elif near and String(p.get("name", "")) != "":
		kit.hint(_line("cry", "friend") % [String(p.get("name", "")), goods_name])
	if criers >= 2 and before > 0 and near:
		_say_once("cry_together", _line("cry", "together") % ("the " + goods_name + " stall"))


func _set_crowd(id: String, criers: int, left_ms: int) -> void:
	var c: Dictionary = _crowds.get(id, { "n": 0, "until": 0, "nodes": [], "seed": int(_stall_i.get(id, 0)) * 7 + 3 })
	c["until"] = now_ms() + left_ms
	var want := BzAlmanac.crowd_size(criers, _cfg.get("cry", {})) if left_ms > 0 else 0
	c["n"] = want
	_crowds[id] = c
	_fill_crowd(id)


## Bring the crowd at a stall to its size: new shoppers walk in from the lane; when it shrinks they walk off and fade.
func _fill_crowd(id: String) -> void:
	var c: Dictionary = _crowds[id]
	var st: Dictionary = _stalls[int(_stall_i[id])]
	var nodes: Array = c["nodes"]
	var want := int(c["n"])
	var spots := BzAlmanac.crowd_spots(st["at"], st["holder_at"], maxi(want, 1), int(c["seed"]))
	var looks: Array = _cfg.get("shoppers", [])
	var toward: Vector2 = (st["at"] as Vector2) - (st["holder_at"] as Vector2)
	while nodes.size() < want and not looks.is_empty():
		var k := nodes.size()
		var pp := PLAYER_SCENE.instantiate() as PlayerView
		pp.set_remote()
		pp.name = "BzShopper_%s_%d" % [id, k]
		pp.set_style(kit.style)
		kit.scenery.add_child(pp)
		pp.apply_look(looks[(int(c["seed"]) + k) % looks.size()], "soft")
		var spot: Vector2 = spots[k]
		var from := spot - toward.normalized() * 50.0 + Vector2(_rng.randf_range(-30, 30), 0)
		pp.position = from
		pp.set_remote_state(from, (spot - from))
		pp.set_remote_state(spot, toward)
		pp.modulate.a = 0.0
		pp.create_tween().tween_property(pp, "modulate:a", 1.0, 0.6)
		nodes.append(pp)
	while nodes.size() > want:
		var pp: PlayerView = nodes.pop_back()
		if is_instance_valid(pp):
			var away := pp.position - toward.normalized() * 60.0 + Vector2(_rng.randf_range(-40, 40), 0)
			pp.set_remote_state(away, away - pp.position)
			var tw := pp.create_tween()
			tw.tween_interval(0.8)
			tw.tween_property(pp, "modulate:a", 0.0, 0.8)
			tw.tween_callback(pp.queue_free)
	c["nodes"] = nodes


func _tick_crowds() -> void:
	var now := now_ms()
	for id in _crowds.keys():
		var c: Dictionary = _crowds[id]
		if int(c["n"]) > 0 and now >= int(c["until"]):
			c["n"] = 0
			_fill_crowd(id)
			if kit.player != null and kit.player.position.distance_to(_stalls[int(_stall_i[id])]["at"]) < 200.0:
				kit.hint(_line("cry", "thinned"))


## How many shoppers stand at stall `id` now.
func crowd_at(id: String) -> int:
	return int((_crowds.get(id, {}) as Dictionary).get("n", 0))


func crowd_nodes(id: String) -> Array:
	return (_crowds.get(id, {}) as Dictionary).get("nodes", [])


## A crowd at a stall near the middle of the entry lane (a screenshot): returns the stall's keeper's spot.
func debug_cry() -> Vector2:
	var i := _cry_stall_near(Vector2(716, 331))
	if i < 0:
		i = 0
	_on_cried({ "stall": String(_stalls[i]["id"]), "by": "someone", "name": "Juniper Comet", "criers": 2, "left_ms": 120000 })
	return _stalls[i]["holder_at"]


# ---------------------------------------------------------------------------------------- the travellers' pitches
func _build_pitches() -> void:
	var pcfg: Dictionary = _cfg.get("pitches", {})
	for s in pcfg.get("stalls", []):
		var id := String(s.get("id", ""))
		var at := WorldData.to_vec2(s.get("at", [0, 0]))
		var e := { "pos": at + Vector2(0, 8), "label": "an empty pitch", "id": "bz_pitch_" + id, "tags": ["market", "made"],
			"kind": "prop", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
			"reach": float(pcfg.get("reach", 52.0)), "prompt": "Set out", "bz_pitch": id }
		kit.interactables.append(e)
		_pitches[id] = { "at": at, "by": "", "name": "", "items": [], "until": 0, "entry": e }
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
		if kit.companion != null and kit.companion.is_met():
			kit.companion.issue_command("visit", (pt["at"] as Vector2) + Vector2(14, 34))
	elif not mine and was == Net.local_id() and String(pt["by"]) == "":
		kit.hint(_line("pitches", "packed"))
	_show_pitches()


func _show_pitches() -> void:
	var shown: Array = []
	for id in _pitches:
		var pt: Dictionary = _pitches[id]
		var held := String(pt["by"]) != ""
		var mine := held and String(pt["by"]) == Net.local_id()
		var e: Dictionary = pt["entry"]
		e["label"] = ("%s's pitch" % String(pt["name"])) if held else "an empty pitch"
		e["prompt"] = "Pack up" if mine else ("Examine" if held else "Set out")
		if held:
			shown.append({ "at": pt["at"], "items": pt["items"], "cloth": CLOTHS[BzAlmanac.cloth_of(String(pt["by"]), CLOTHS.size())] })
	if _goods_view != null:
		_goods_view.pitches = shown
		_goods_view.queue_redraw()
	kit.invalidate_nearest()


func _tick_pitches() -> void:
	var now := now_ms()
	var changed := false
	for id in _pitches:
		var pt: Dictionary = _pitches[id]
		if String(pt["by"]) != "" and now >= int(pt["until"]):
			pt["by"] = ""
			pt["items"] = []
			changed = true
	if changed:
		_show_pitches()


func _pitch_near(at: Vector2) -> String:
	var reach := float((_cfg.get("pitches", {}) as Dictionary).get("reach", 52.0))
	for id in _pitches:
		if (_pitches[id]["at"] as Vector2).distance_to(at) < reach:
			return id
	return ""


func pitch_of(id: String) -> Dictionary:
	return _pitches.get(id, {})


func pitch_ids() -> Array:
	return _pitches.keys()


func _use_pitch(id: String) -> void:
	var pt: Dictionary = _pitches[id]
	if (pt["at"] as Vector2).distance_to(kit.player.position) > float((_cfg.get("pitches", {}) as Dictionary).get("reach", 52.0)) + 10.0:
		kit.hint(_line("pitches", "far"))
		return
	var by := String(pt["by"])
	if by != "" and by == Net.local_id():
		send_world.call("pitch_pack", { "stall": id })
	elif by != "":
		kit.hint(_line("pitches", "theirs") % [String(pt["name"]), BzAlmanac.describe_wares(pt["items"], _cfg.get("pitches", {}))])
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


# --------------------------------------------------------------------------------------------- the keepers' rounds
## Everyone who minds a stall has a name ("Hessa the spice-seller", in the examine bubble); twelve of them have a round
## of their own on the shared clock (BzKeepers.state_at). The trade keepers' stalls serve whether they're there or not
## (the stall is where the trade happens); if one of them is off on their round when you walk up to their stall, they
## come back (on your screen: a courtesy, not shared state).
func _build_keepers() -> void:
	_kcfg = _cfg.get("keepers", {}) if _cfg.get("keepers", {}) is Dictionary else {}
	_names = _kcfg.get("names", {}) if _kcfg.get("names", {}) is Dictionary else {}
	for e in kit.interactables:
		var id := String(e.get("id", ""))
		if _names.has(id):
			e["label"] = keeper_label(id)
	for k in _kcfg.get("keepers", []):
		if not (k is Dictionary):
			continue
		var id := String(k.get("id", ""))
		var entry: Dictionary = {}
		for e in kit.interactables:
			if String(e.get("id", "")) == id:
				entry = e
				break
		_keeper_i[id] = _keepers.size()
		_keepers.append({ "id": id, "data": k, "node": null, "entry": entry, "state": {}, "recall": {}, "said_leg": "",
			"home_entry": (entry.get("pos", Vector2.ZERO) as Vector2) if not entry.is_empty() else Vector2.ZERO })


## "Hessa the spice-seller" (or "" for somebody without a name).
func keeper_label(id: String) -> String:
	var n: Dictionary = _names.get(id, {})
	if n.is_empty():
		return ""
	return "%s the %s" % [String(n.get("name", "")), String(n.get("role", "stallholder"))]


func keeper_name(id: String) -> String:
	return String((_names.get(id, {}) as Dictionary).get("name", ""))


func _keeper_t_s() -> float:
	return float(now_ms()) / 1000.0


## Where keeper `i` is now (its round, or walking home when called back).
func _keeper_state(i: int) -> Dictionary:
	var k: Dictionary = _keepers[i]
	var st := BzKeepers.state_at(k["data"], _keeper_t_s(), float(_kcfg.get("cycle_s", 1200.0)), float(_kcfg.get("speed", 34.0)), _market)
	var rc: Dictionary = k["recall"]
	if not rc.is_empty():
		if String(st["do"]) == "mind":
			k["recall"] = {}   # the round's caught up: back to it
			return st
		var home := BzKeepers.walk_home(rc["path"], float(rc["from"]), float(now_ms() - int(rc["at_ms"])) / 1000.0, float(_kcfg.get("speed", 34.0)))
		var data: Dictionary = k["data"]
		return { "do": "back_to_stall", "beat": -1, "leg": "home" if home[2] else "back", "pos": home[0],
			"face": (home[1] as Vector2) if not home[2] else BzKeepers._v(data.get("face", [0, 1])), "moving": not home[2], "progress": 0.0 }
	return st


## Whether keeper `id` is off their stall now (on a round, or walking back to it).
func keeper_away(id: String) -> bool:
	if not _keeper_i.has(id):
		return false
	var st: Dictionary = _keepers[int(_keeper_i[id])]["state"]
	return not st.is_empty() and String(st.get("leg", "home")) != "home"


func keeper_state(id: String) -> Dictionary:
	return _keepers[int(_keeper_i[id])]["state"] if _keeper_i.has(id) else {}


func keeper_ids() -> Array:
	return _keeper_i.keys()


func keeper_node(id: String) -> Node2D:
	return _keepers[int(_keeper_i[id])]["node"] if _keeper_i.has(id) else null


## Every tick: everyone's place on their round; what changed (leaving, arriving, home again) is said and shown once.
func _tick_keepers() -> void:
	if _keepers.is_empty():
		return
	var me := kit.player.position if kit.player != null else Vector2.INF
	var near := float(_kcfg.get("recall_near", 90.0))
	_moving.clear()
	for i in _keepers.size():
		var k: Dictionary = _keepers[i]
		var data: Dictionary = k["data"]
		# a trade keeper off on their round comes back when you walk up to their stall
		if bool(data.get("trade", false)) and (k["recall"] as Dictionary).is_empty() and me != Vector2.INF \
				and me.distance_to(BzKeepers._v(data.get("stall_at", data.get("home", [0, 0])))) < near:
			var pure := BzKeepers.state_at(data, _keeper_t_s(), float(_kcfg.get("cycle_s", 1200.0)), float(_kcfg.get("speed", 34.0)), _market)
			if String(pure["leg"]) != "home":
				var beat: Dictionary = (data.get("beats", []) as Array)[int(pure["beat"])]
				k["recall"] = { "path": beat.get("path", []), "from": float(pure["progress"]), "at_ms": now_ms() }
				var who := k["node"] as Node2D
				var back := String((data.get("lines", {}) as Dictionary).get("back", ""))
				if who != null and back != "":
					_bubbles.say(who, Vector2.ZERO, back, 4.0)
		var st := _keeper_state(i)
		var was: Dictionary = k["state"]
		k["state"] = st
		if bool(st["moving"]):
			_moving.append(i)
		var leg := String(st["leg"])
		if was.is_empty() or String(was.get("leg", "")) != leg or int(was.get("beat", -1)) != int(st["beat"]):
			_keeper_changed(i, was, st)
	if not _moving.is_empty():
		_move_keepers(_moving)


## Put the keepers who are walking where their round has them now (every frame, only for those).
func _move_keepers(which: Array) -> void:
	for i in which:
		var k: Dictionary = _keepers[int(i)]
		var n := k["node"] as PlayerView
		if n == null or not is_instance_valid(n):
			continue
		var st := _keeper_state(int(i))
		n.set_remote_state(st["pos"], st["face"])


## A keeper set off, arrived, or got home: face the right way, move what you'd tap to where they are, say something.
func _keeper_changed(i: int, was: Dictionary, st: Dictionary) -> void:
	var k: Dictionary = _keepers[i]
	var data: Dictionary = k["data"]
	var id := String(k["id"])
	var n := k["node"] as PlayerView
	if n != null and is_instance_valid(n):
		n.set_remote_state(st["pos"], st["face"])
	_turned.erase(id)
	var leg := String(st["leg"])
	# what you'd tap follows an ordinary keeper about; a trade keeper's stays at the stall, which always serves
	var e: Dictionary = k["entry"]
	if not e.is_empty() and not bool(data.get("trade", false)):
		e["pos"] = (st["pos"] as Vector2) if leg == "there" else (k["home_entry"] as Vector2)
		kit.invalidate_nearest()
	# a visit over: the neighbour turns back to the lane
	if String(was.get("leg", "")) == "there" and int(was.get("beat", -1)) >= 0:
		var left: Dictionary = (data.get("beats", []) as Array)[int(was["beat"])]
		var w0 := String(left.get("with", ""))
		var h0: Node2D = _holders.get(w0, keeper_node(w0)) if w0 != "" else null
		if h0 is PlayerView and is_instance_valid(h0) and not keeper_away(w0):
			var f0: Vector2 = BzKeepers._v(_stalls[int(_holder_i[w0])]["face"]) if _holder_i.has(w0) else Vector2.DOWN
			(h0 as PlayerView).set_remote_state(h0.position, f0)
	if leg != "there" or was.is_empty():
		return
	var beat: Dictionary = (data.get("beats", []) as Array)[int(st["beat"])]
	var with := String(beat.get("with", ""))
	# a neighbour visited at their stall turns to them, and they have a word
	if with != "" and not keeper_away(with):
		var host: Node2D = _holders.get(with, keeper_node(with))
		if host != null and is_instance_valid(host) and host is PlayerView:
			(host as PlayerView).set_remote_state(host.position, (st["pos"] as Vector2) - host.position)
	if kit.player != null and n != null and n.position.distance_to(kit.player.position) < 180.0:
		var line := _beat_line(data, String(st["do"]))
		if line != "":
			_bubbles.say(n, Vector2.ZERO, line, 4.5)
		if with != "" and _keeper_i.has(with):
			var reply := _beat_line(_keepers[int(_keeper_i[with])]["data"], "visited")
			var host2: Node2D = _holders.get(with, keeper_node(with))
			if reply != "" and host2 != null:
				get_tree().create_timer(2.4).timeout.connect(func() -> void:
					if is_instance_valid(host2) and _bubbles != null:
						_bubbles.say(host2, Vector2.ZERO, reply, 4.0))


func _beat_line(data: Dictionary, what: String) -> String:
	var lines: Variant = (data.get("lines", {}) as Dictionary).get(what, [])
	if lines is Array and not (lines as Array).is_empty():
		return String(lines[_rng.randi() % (lines as Array).size()])
	return ""


## What a keeper says in passing: from where they are on their round, or "" (anyone else's talk).
func _keeper_line_of(who: Node2D) -> String:
	for k in _keepers:
		if k["node"] != who:
			continue
		var st: Dictionary = k["state"]
		var do := String(st.get("do", "mind"))
		if do != "mind" and do != "back_to_stall" and _rng.randf() < 0.85:
			return _beat_line(k["data"], do)
		if _rng.randf() < 0.45:
			return _beat_line(k["data"], "home")
		return ""
	if who == _pedlar_node and _pedlar_road >= 0:
		return _pedlar_greet()
	return ""


## Examining a keeper with a round: their name and a line from wherever they are.
func _examine_keeper(id: String, entry: Dictionary) -> bool:
	if not _keeper_i.has(id):
		return false
	var k: Dictionary = _keepers[int(_keeper_i[id])]
	var st: Dictionary = k["state"]
	var do := String(st.get("do", "mind"))
	var line := _beat_line(k["data"], do if do != "mind" and do != "back_to_stall" else "home")
	if line == "":
		return false
	kit.hint("%s: %s" % [keeper_name(id), line])
	var n := k["node"] as Node2D
	if n != null:
		_bubbles.say(n, Vector2.ZERO, line, 4.0)
	if kit.companion != null:
		kit.companion.notify_interaction(entry["pos"], id, entry.get("tags", []))
	return true


## Stand the keepers' clock at `t_s` into their round (a screenshot) and settle everyone there.
func debug_round_at(t_s: float) -> void:
	var cyc := float(_kcfg.get("cycle_s", 1200.0))
	var now_s := float(kit.now_ms()) / 1000.0
	_shift_ms = int((t_s - fposmod(now_s, cyc)) * 1000.0)
	_find_people()
	_acc = TICK
	update(0.01)


# ----------------------------------------------------------------------------------------------------- the pedlar
## One day in four Nim comes up the far road with a barrow and sets up in the square (BzAlmanac.pedlar_road, the same
## for everyone). Her curios are the world's own items; the server sells them (Server.Worlds.Bazaar, `pedlar_open`,
## `pedlar_buy`), one each.
func _build_pedlar() -> void:
	_pcfg = _cfg.get("pedlar", {}) if _cfg.get("pedlar", {}) is Dictionary else {}
	if _pcfg.is_empty():
		return
	var words: Dictionary = _pcfg.get("words", {})
	var tex := load("res://assets/sprites/bz_pedlar_barrow.png") as Texture2D
	_barrow = Sprite2D.new()
	_barrow.name = "BzPedlarBarrow"
	_barrow.texture = tex
	_barrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_barrow.centered = true
	if tex != null:
		_barrow.offset = Vector2(0, -(float(tex.get_height()) * 0.5 - 3.0))
	_barrow.position = WorldData.to_vec2(_pcfg.get("barrow", [0, 0]))
	_barrow.visible = false
	kit.scenery.add_child(_barrow)
	_pedlar_node = PLAYER_SCENE.instantiate() as PlayerView
	_pedlar_node.set_remote()
	_pedlar_node.name = "BzPedlar"
	_pedlar_node.set_style(kit.style)
	kit.scenery.add_child(_pedlar_node)
	_pedlar_node.apply_look(_pcfg.get("look", {}), "soft")
	var at := WorldData.to_vec2(_pcfg.get("at", [0, 0]))
	_pedlar_node.position = at
	_pedlar_node.set_remote_state(at, WorldData.to_vec2(_pcfg.get("face", [0, 1])))
	_pedlar_node.visible = false
	_pedlar_entry = { "pos": at, "label": String(words.get("label", "the pedlar")), "id": "bz_pedlar", "tags": ["person", "market"],
		"kind": "prop", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
		"reach": float(_pcfg.get("reach", 56.0)), "prompt": "Browse", "bz_pedlar": true, "_taken": true }
	kit.interactables.append(_pedlar_entry)


func _set_pedlar_day(day: int) -> void:
	if _pcfg.is_empty():
		return
	_pedlar_road = BzAlmanac.pedlar_road(day, _pcfg)
	var here := _pedlar_road >= 0
	if _barrow != null:
		_barrow.visible = here
		_pedlar_node.visible = here
	_pedlar_entry["_taken"] = not here
	_pedlar_said.clear()
	var words: Dictionary = _pcfg.get("words", {})
	# the lane talks about her: she's here, or due tomorrow
	var extra: Array = words.get("here", []) if here else (words.get("due", []) if BzAlmanac.pedlar_due(day, _pcfg) else [])
	if not extra.is_empty():
		_rumours.append(String(extra[posmod(DayClock.mix(day, 31), extra.size())]))
	if not here and _pedlar_sheet != null and is_instance_valid(_pedlar_sheet):
		_pedlar_sheet.close()
	kit.invalidate_nearest()


func pedlar_here() -> bool:
	return _pedlar_road >= 0


func pedlar_road_index() -> int:
	return _pedlar_road


func pedlar_node() -> Node2D:
	return _pedlar_node


func barrow() -> Node2D:
	return _barrow


func _road() -> Dictionary:
	var roads: Array = _pcfg.get("roads", [])
	return roads[_pedlar_road] if _pedlar_road >= 0 and _pedlar_road < roads.size() else {}


func _pedlar_greet() -> String:
	var r := _road()
	var pool: Array = (r.get("tales", []) as Array) + ((_pcfg.get("words", {}) as Dictionary).get("greet", []) as Array)
	return String(pool[_rng.randi() % pool.size()]) if not pool.is_empty() else ""


## Noticing her: a word as you come into the square, a greeting up close, your companion's nose.
func _tick_pedlar() -> void:
	if _pedlar_road < 0 or kit.player == null:
		return
	var words: Dictionary = _pcfg.get("words", {})
	var at: Vector2 = _pedlar_entry["pos"]
	var d := kit.player.position.distance_to(at)
	if d < float(_pcfg.get("notice", 220.0)) and not _pedlar_said.has("arrive"):
		_pedlar_said["arrive"] = true
		kit.hint(String(words.get("arrive", "")) % String(_road().get("tag", "up the far road")))
	if d < 80.0 and not _pedlar_said.has("greet"):
		_pedlar_said["greet"] = true
		_bubbles.say(_pedlar_node, Vector2.ZERO, _pedlar_greet(), 5.0)
	if d < 120.0 and not _pedlar_said.has("smell") and kit.companion != null and kit.companion.is_met():
		_pedlar_said["smell"] = true
		var barrow_at: Vector2 = _barrow.position if _barrow != null else at
		kit.companion.glance_toward(barrow_at)
		kit.companion.issue_command("visit", barrow_at + Vector2(-30, 14))
		get_tree().create_timer(2.5).timeout.connect(func() -> void:
			if is_instance_valid(self) and _pedlar_road >= 0:
				kit.hint(String(words.get("smell", ""))))


## Look at what's on the barrow: the server says what's there today and what it costs.
func open_pedlar() -> void:
	if _pedlar_road < 0:
		return
	if kit.player != null and kit.player.position.distance_to(_pedlar_entry["pos"]) > float(_pcfg.get("reach", 56.0)) + 16.0:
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
	if _pedlar_sheet != null and is_instance_valid(_pedlar_sheet):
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
	if kit.companion != null and kit.companion.is_met():
		kit.companion.delight_at(_pedlar_entry["pos"])
	if _pedlar_sheet != null and is_instance_valid(_pedlar_sheet):
		_pedlar_sheet.mark_owned(String(p.get("key", "")), bal)


func _on_pedlar_refused(p: Dictionary) -> void:
	var words: Dictionary = _pcfg.get("words", {})
	var line := String(words.get({ "have": "have", "coins": "coins", "gone": "gone", "away": "far" }.get(String(p.get("reason", "")), ""), ""))
	if line != "":
		kit.hint(line)
	if _pedlar_sheet != null and is_instance_valid(_pedlar_sheet):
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


# ------------------------------------------------------------------------------------- the stallholders turn to look
func _tick_turn() -> void:
	if kit.player == null or _holders.is_empty():
		return
	var me := kit.player.position
	if _last_pos != Vector2.INF and me.distance_to(_last_pos) < 4.0:
		return
	_last_pos = me
	var turn: Dictionary = _cfg.get("turn", {})
	var near := float(turn.get("near", 46.0))
	var far := float(turn.get("far", 64.0))
	for id in _holders:
		var n: PlayerView = _holders[id]
		if not is_instance_valid(n) or keeper_away(id):
			continue
		var d := n.position.distance_to(me)
		if d < near:
			if not _turned.has(id):
				_turned[id] = _stalls[int(_holder_i[id])]["face"]
			n.set_remote_state(n.position, me - n.position)
		elif d > far and _turned.has(id):
			n.set_remote_state(n.position, _turned[id])
			_turned.erase(id)


func turned() -> Dictionary:
	return _turned


# --------------------------------------------------------------------------------------------------- the fountain
## Sit on the fountain's rim (a screenshot).
func debug_rim() -> void:
	if kit.seats != null and kit.seats.has_method("sit_on"):
		kit.seats.sit_on(0)
	_talk_wait = 0.0


# ------------------------------------------------------------------------------------------------ examine and Use
func on_entry(entry: Dictionary) -> bool:
	if _cfg.is_empty():
		return false
	if entry.has("bz_pitch"):
		_use_pitch(String(entry["bz_pitch"]))
		return true
	if entry.has("bz_pedlar"):
		open_pedlar()
		return true
	# a stallholder whose stall has something fresh in today says so (unless they're off on their round)
	var id := String(entry.get("id", ""))
	# (the trade keepers are never claimed here: a tap on them is their stall's, wherever they are)
	if _keeper_i.has(id) and bool((_keepers[int(_keeper_i[id])]["data"] as Dictionary).get("trade", false)):
		return false
	if keeper_away(id):
		return _examine_keeper(id, entry)
	if _holder_i.has(id) and int(_holder_i[id]) in _fresh:
		var st: Dictionary = _stalls[int(_holder_i[id])]
		var g: Dictionary = _goods.get(String(st["goods"]), {})
		var what := String(g.get("fresh", ""))
		var line := _line("fresh", "fresh_holder") % (what.substr(0, 1).to_upper() + what.substr(1))
		kit.hint(line)
		if kit.world_art != null and int(entry.get("render_index", -1)) >= 0:
			kit.world_art.pulse_interactable(int(entry["render_index"]))
		if kit.companion != null:
			kit.companion.notify_interaction(entry["pos"], id, entry.get("tags", []))
		return true
	# a keeper with a round of their own has their own words
	if _keeper_i.has(id):
		return _examine_keeper(id, entry)
	return false


func _refresh_action() -> void:
	_action = {}
	_action_kind = ""
	_action_id = ""
	if kit.player == null or kit.player.is_sitting():
		return
	var me := kit.player.position
	if _pedlar_road >= 0 and me.distance_to(_pedlar_entry["pos"]) < float(_pcfg.get("reach", 56.0)):
		_action = { "verb": "Browse", "icon": "coin", "rank": 4 }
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
	if i >= 0:
		_action = { "verb": "Call out", "icon": "coin", "rank": 3 }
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


# -------------------------------------------------------------------------------------------------- the server
func _on_world_event(event: String, p: Dictionary) -> void:
	if _cfg.is_empty():
		return
	match event:
		"cried":
			_on_cried(p)
		"cry_paid":
			kit.hint(_line("cry", "paid") % int(p.get("coins", 0)))
			kit.wallet(int(p.get("balance", 0)))
		"cry_refused":
			if String(p.get("reason", "")) == "away":
				kit.hint(_line("cry", "far"))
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
			if kit.player != null and _pedlar_road >= 0 and kit.player.position.distance_to(_pedlar_entry["pos"]) < 200.0:
				kit.hint(String((_pcfg.get("words", {}) as Dictionary).get("bought_friend", "")) % [String(p.get("name", "Somebody")),
					String(p.get("item", "curio")).to_lower()])
