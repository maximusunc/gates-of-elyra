extends WorldKitDirector
## EBBMERE's own director: LIVING ON THE FLATS (docs/worlds/ebbmere.md). Every piece grows out of the shared tide (a pure
## function of the clock, TideClock) and the baked seabed (TideField): what it covers and uncovers, brings and takes.
## Nothing here is the world kit's furniture; the shared parts go through the world's own server hook
## (Server.Worlds.Ebbmere, `w:` events), and the rules are the pure EbbAlmanac (scripts/world, tested). From the spec's
## `ebbmere` block:
##
##   * FOOTPRINTS THE TIDE TAKES (`prints`): on the tide's sand your prints, your companion's and friends' stay until the
##     water reaches them; on the dry dunes the wind fills them in.
##   * SEA-SPARKLE (`sparkle`): about one UTC day in five, never announced, a print on wet sand blooms blue-green first.
##   * THE BUILDING SANDS (`castles`): build a castle anyone here can see; the rising water takes it when it reaches its
##     sand (high sand lasts, low sand you can watch go). A companion that can dig digs a moat.
##   * THE TIDE POOLS (`pools`): every high water leaves something new in every pool, the same for everyone; while the
##     sea is under a pool's rim you can look in. Something rare pays a few coins once a day (server-checked).
##   * THE OLD SLIPWAY (`boats`): at high water, set a little boat afloat; it rides at the steps till the tide turns,
##     then the ebb carries it down the creek and out, on every screen.
##   * THE LAMPLIGHTERS' BENCH (`watch`): sit a while and your own evening comes down, the view drifts out over the
##     water and the lighthouse beam turns across the flats (only your screen).
##   * MESSAGE BOTTLES (`bottles`, the owner's yes of 2026-12-06): each tide's ebb leaves a few bottles along the
##     strandline carrying other players' messages (made only of authored choices); send your own out on the ebb from the
##     water's edge. Run by ebbmere_bottles.gd; kept by the server (Server.Worlds.EbBottles).
##
## Cost: the tide's level once a frame (a cosine); the prints node checks four or so walkers a frame; everything else
## (Use, entries, castles' slump, pools, the companion's noticing) runs on a 0.25 s tick. Views redraw only on change or
## while something on screen moves.

const Views := preload("res://scripts/presentation/mechanics/worlds/ebbmere_views.gd")
const BottlesRun := preload("res://scripts/presentation/mechanics/worlds/ebbmere_bottles.gd")
const TICK := 0.25
const DAY_CHECK := 30.0
## The forms that can dig a moat (the same as dig at a buried spot: TideDirector).
const DIGGERS := {"fox": "dig", "rabbit": "dig", "wolf": "dig"}
const COMPANION_LINE_DELAY := 4.0

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

var _tide: Dictionary = {}
var _field: TideField
var _shift_ms := 0
var _level := 0.5
var _cycle := -1000000

var _watch: Dictionary = {}
var _sparkle: Dictionary = {}
var _prints_cfg: Dictionary = {}
var _castle_cfg: Dictionary = {}
var _pool_cfg: Dictionary = {}
var _boat_cfg: Dictionary = {}

var _prints: Views.Prints
var _castle_view: Views.Castles
var _pool_view: Views.PoolLife
var _boat_view: Views.Boats
var _beam: Views.Beam
var _bottles: BottlesRun

var _castle_spots: Array = []      # [{ pos, elev }]
var _castles: Dictionary = {}      # spot -> { wash_ms, moat, design, features, name, built_s, mound }
var _castle_entries: Array = []
var _pools: Array = []             # [{ pos, r, rim, rare, commons, open, noticed }]
var _pool_entries: Array = []
var _boats: Dictionary = {}        # id -> { at, sail, jitter, side, mine, name, going }
var _boat_path := PackedVector2Array()

var _watch_seats: Dictionary = {}
var _night: DeepNight
var _evening := 0.0
var _view := 0.0
var _holding := false
var _evenings := 0
var _companion_in := -1.0
var _beam_t := 0.0

var _acc := 0.0
var _day := -2147483648
var _day_acc := 0.0
var _sparkle_day := false
var _sparkle_said := false
var _said := {}
var _action: Dictionary = {}       # Use, cached: { verb, icon, rank, kind, spot }
var _note_in := -1.0
var _note := ""
var _point_left := 0.0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	var cfg: Dictionary = data.get("ebbmere", {})
	_tide = data.get("tide", {})
	_watch = cfg.get("watch", {})
	_sparkle = cfg.get("sparkle", {})
	_prints_cfg = cfg.get("prints", {})
	_castle_cfg = cfg.get("castles", {})
	_pool_cfg = cfg.get("pools", {})
	_boat_cfg = cfg.get("boats", {})
	_field = TideField.from_spec(_tide.get("field", {}), float(_tide.get("deep_elev", 0.26)))
	_night = DeepNight.from_spec({ "lie_seconds": _watch.get("sit_seconds", 4.0), "fade_in": _watch.get("fade_in", 7.0),
		"linger": _watch.get("linger", 20.0), "fade_out": _watch.get("fade_out", 12.0) })
	_watch_seats = {}
	if PlayerView.seats != null:
		for id in _watch.get("seats", []):
			var i := PlayerView.seats.index_of(String(id))
			if i >= 0:
				_watch_seats[i] = true
	_level = TideClock.level(_tide, now_ms())
	_build_views()
	_bottles = BottlesRun.new(self, kit)
	_bottles.configure(cfg.get("bottles", {}))
	_build_castles()
	_build_pools()
	for p in _boat_cfg.get("path", []):
		_boat_path.append(WorldData.to_vec2(p))
	_day_acc = DAY_CHECK
	_acc = TICK


## The shared clock (the server's unix ms) plus a test/debug shift, like the TideDirector's.
func now_ms() -> int:
	return kit.now_ms() + _shift_ms


## Tests and screenshots: read the tide as though it were `ms` now (it keeps running from there).
func debug_set_time_ms(ms: int) -> void:
	_shift_ms = ms - kit.now_ms()
	_level = TideClock.level(_tide, now_ms())
	_acc = TICK


func level() -> float:
	return _level


func field() -> TideField:
	return _field


## The message bottles' runner (tests).
func bottles() -> BottlesRun:
	return _bottles


## Hold the companion's pointing for `secs` (then it looks away again).
func point_for(secs: float) -> void:
	_point_left = maxf(_point_left, secs)


## A line in the hint pill `delay` s from now.
func say_later(text: String, delay: float) -> void:
	if text == "":
		return
	_note = text
	_note_in = delay


func _build_views() -> void:
	if _field.is_empty() or kit.world_art == null:
		return
	var tide_layer := kit.world_art.get_node_or_null("TideLayer")
	_pool_view = Views.PoolLife.new()
	_pool_view.name = "EbbPoolLife"
	kit.world_art.add_child(_pool_view)
	if tide_layer != null:   # just over the paint: a pool is so clear you look straight in
		kit.world_art.move_child(_pool_view, tide_layer.get_index() + 1)
	_prints = Views.Prints.new()
	_prints.name = "EbbPrints"
	_prints.field = _field
	_prints.walkers = _walkers
	_prints.setup(_prints_cfg, _sparkle)
	kit.world_art.add_child(_prints)
	_castle_view = Views.Castles.new()
	_castle_view.name = "EbbCastles"
	kit.world_art.add_child(_castle_view)
	_boat_view = Views.Boats.new()
	_boat_view.name = "EbbBoats"
	kit.world_art.add_child(_boat_view)
	_beam = Views.Beam.new()
	_beam.name = "EbbBeam"
	var bc: Dictionary = _watch.get("beam", {})
	_beam.from = WorldData.to_vec2(bc.get("from", [0, 0]))
	_beam.length = float(bc.get("length", 1100.0))
	_beam.spread = float(bc.get("spread", 0.13))
	_beam.color = WorldData.to_color(bc.get("color", [1.0, 0.94, 0.74]))
	_beam.alpha = float(bc.get("alpha", 0.26))
	_beam.visible = false
	kit.world_art.add_child(_beam)


## You, your companion, and every friend's pair: everyone whose feet leave prints.
func _walkers() -> Array:
	var out: Array = [kit.player, kit.companion]
	if kit.presence != null:
		out.append_array(kit.presence.remote_actors())
	return out


func update(delta: float) -> void:
	if delta <= 0.0:
		return
	var now := now_ms()
	_level = TideClock.level(_tide, now)
	if _prints != null:
		_prints.level = _level
		if not _said.has("prints") and _prints.made_on_tide_sand >= 12:
			_say("prints", String((_prints_cfg.get("lines", {}) as Dictionary).get("first", "")))
	if _note_in >= 0.0:
		_note_in -= delta
		if _note_in < 0.0:
			kit.hint(_note)
	if _point_left > 0.0:
		_point_left -= delta
		if _point_left <= 0.0:
			kit.companion.point_at(Vector2.ZERO, 0.0)
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_check_day()
	_update_watch(delta)
	_update_boats(now)
	_update_castle_anim(delta)
	if _sparkle_day and not _sparkle_said:
		_look_for_sparkle()
	_acc += delta
	if _acc < TICK:
		return
	_acc = 0.0
	var cycle := TideClock.cycle(_tide, now)
	if cycle != _cycle:
		_cycle = cycle
		_refill_pools()
	_tick_castles(now)
	_tick_pools()
	_bottles.tick(now, _level, _tide, _field)
	_refresh_action()


func _say(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	kit.hint(line)


func _line(cfg: Dictionary, key: String) -> String:
	return String((cfg.get("lines", {}) as Dictionary).get(key, ""))


## Words for a while from now: the tide's time, never a countdown.
static func about(secs: float) -> String:
	if secs < 45.0:
		return "less than a minute"
	if secs < 90.0:
		return "a minute"
	return "%d minutes" % int(round(secs / 60.0))


# ------------------------------------------------------------------------------------------- the building sands
func _build_castles() -> void:
	_castle_spots = []
	_castle_entries = []
	var spots: Array = _castle_cfg.get("spots", [])
	for i in spots.size():
		var s: Dictionary = spots[i]
		var pos := WorldData.to_vec2(s["at"])
		_castle_spots.append({ "pos": pos, "elev": float(s.get("elev", 0.6)) })
		var e := { "pos": pos, "label": "the building sand", "id": "eb_castle_%d" % i, "tags": ["sand", "together"], "kind": "prop",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "eb_castle": i,
			"reach": float(_castle_cfg.get("reach", 40)) + 10.0, "prompt": "Build" }
		_castle_entries.append(e)
		kit.interactables.append(e)
	if _castle_view != null:
		_castle_view.spots = _castle_spots


func castles() -> Dictionary:
	return _castles


func castle_spots() -> Array:
	return _castle_spots


func _spot_dry(i: int) -> bool:
	return _level < float(_castle_spots[i]["elev"]) - float(_castle_cfg.get("margin", 0.004))


func _try_build(i: int) -> void:
	if _castles.has(i) and float(_castles[i].get("mound", -1.0)) < 0.0:
		kit.hint(_line(_castle_cfg, "standing_refused"))
		return
	if not _spot_dry(i):
		kit.hint(_line(_castle_cfg, "wet"))
		return
	if kit.player.position.distance_to(_castle_spots[i]["pos"]) > float(_castle_cfg.get("reach", 40)) + 10.0:
		kit.hint(_line(_castle_cfg, "away"))
		return
	var dig := DigPlan.verb_for(kit.companion.current_form_species(), DIGGERS) != ""
	var moat := dig and kit.companion.position.distance_to(_castle_spots[i]["pos"]) <= float(_castle_cfg.get("moat_reach", 150))
	send_world.call("castle_build", { "spot": i, "moat": moat })


## A castle stands (built just now by someone, or already standing when we arrived).
func add_castle(i: int, left_ms: int, moat: bool, by: String, name: String, fresh: bool) -> void:
	if i < 0 or i >= _castle_spots.size():
		return
	var wash := now_ms() + left_ms
	var wc := TideClock.cycle(_tide, wash)
	var designs := 4
	_castles[i] = { "wash_ms": wash, "moat": moat, "design": EbbAlmanac.castle_design(i, wc, designs),
		"features": EbbAlmanac.castle_features(i, wc, (_castle_cfg.get("features", []) as Array).size()),
		"name": name, "rise": 0.0 if fresh else 1.0, "dig": 0.0 if fresh else 1.0, "mound": -1.0, "near_wash": false }
	var mine := by != "" and by == Net.local_id()
	if fresh and mine:
		var line := _line(_castle_cfg, "built")
		if moat:
			line += " " + _line(_castle_cfg, "moat")
			kit.companion.issue_command("visit", _castle_spots[i]["pos"] + Vector2(14, 6))
		else:
			kit.companion.notify_interaction(_castle_spots[i]["pos"], "eb_castle", ["sand", "together"])
		kit.hint(line)
		if not _said.has("castle"):
			_said["castle"] = true
			_note = _line(_castle_cfg, "first") % about(left_ms / 1000.0)
			_note_in = 3.5
	elif fresh and name != "" and kit.player.position.distance_to(_castle_spots[i]["pos"]) < 500.0:
		kit.hint(_line(_castle_cfg, "friend") % name)
	_sync_castles(true)


func _tick_castles(now: int) -> void:
	var changed := false
	for i in _castles.keys():
		var c: Dictionary = _castles[i]
		if float(c["mound"]) >= 0.0:
			if float(c["mound"]) > float(_castle_cfg.get("mound_s", 24.0)):
				_castles.erase(i)
				changed = true
			continue
		if now >= int(c["wash_ms"]) or _level >= float(_castle_spots[i]["elev"]):
			c["mound"] = 0.0
			changed = true
			if kit.player.position.distance_to(_castle_spots[i]["pos"]) < 320.0:
				_say("washed", _line(_castle_cfg, "washed"))
				kit.companion.point_at(_castle_spots[i]["pos"], 1.0)
				_point_left = 3.0
			continue
		var s := EbbAlmanac.slump(float(_castle_spots[i]["elev"]), _level, float(_castle_cfg.get("slump", 0.035)))
		if absf(s - float(c.get("slump", 0.0))) > 0.04:
			c["slump"] = s
			changed = true
	if changed:
		_sync_castles(false)
	_castle_prompts()


## A free spot says Build while its sand is dry; under the water it's only something to look at.
func _castle_prompts() -> void:
	for i in _castle_entries.size():
		var standing := _castles.has(i) and float(_castles[i]["mound"]) < 0.0
		_castle_entries[i]["label"] = "a sandcastle" if standing else "the building sand"
		_castle_entries[i]["prompt"] = "Build" if not standing and _spot_dry(i) else "Examine"


func _update_castle_anim(delta: float) -> void:
	var anim := false
	for c in _castles.values():
		if float(c["rise"]) < 1.0:
			c["rise"] = minf(1.0, float(c["rise"]) + delta / 1.2)
			anim = true
		if float(c["dig"]) < 1.0 and bool(c["moat"]):
			c["dig"] = minf(1.0, float(c["dig"]) + delta / 2.2)
			anim = true
		if float(c["mound"]) >= 0.0:
			c["mound"] = float(c["mound"]) + delta
			anim = true
	if anim:
		_sync_castles(true)
	elif _castle_view != null and _castle_view._anim:
		_sync_castles(false)


func _sync_castles(animating: bool) -> void:
	if _castle_view == null:
		return
	var st := {}
	for i in _castles:
		var c: Dictionary = _castles[i]
		st[i] = { "design": c["design"], "moat": c["moat"], "rise": c["rise"], "dig": c["dig"], "slump": c.get("slump", 0.0),
			"mound": c["mound"] }
	_castle_view.state = st
	_castle_view.level = _level
	_castle_view.changed(animating)
	_castle_prompts()


func _castle_line(i: int) -> String:
	var c: Dictionary = _castles[i]
	if float(c["mound"]) >= 0.0:
		return _line(_castle_cfg, "mound")
	var feats: Array = _castle_cfg.get("features", [])
	var words: Array = []
	for f in c["features"]:
		words.append(String(feats[int(f)]))
	var with := " and ".join(words)
	var left := maxf(0.0, (int(c["wash_ms"]) - now_ms()) / 1000.0)
	if String(c["name"]) != "":
		return _line(_castle_cfg, "standing") % ["%s's sandcastle" % c["name"], with, about(left)]
	return _line(_castle_cfg, "standing_anon") % [with, about(left)]


# ------------------------------------------------------------------------------------------------- tide pools
func _build_pools() -> void:
	_pools = []
	_pool_entries = []
	var list: Array = _pool_cfg.get("list", [])
	for i in list.size():
		var p: Dictionary = list[i]
		var pos := WorldData.to_vec2(p["at"])
		_pools.append({ "pos": pos, "r": float(p.get("r", 40)), "rim": float(p.get("rim", 0.4)), "rare": -1, "commons": [],
			"open": false, "noticed": false })
		var e := { "pos": pos, "label": "a tide pool", "id": "eb_pool_%d" % i, "tags": ["salt", "water"], "kind": "prop",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "eb_pool": i,
			"reach": float(p.get("r", 40)) + float(_pool_cfg.get("reach", 40)), "prompt": "Look in" }
		_pool_entries.append(e)
		kit.interactables.append(e)


func pools() -> Array:
	return _pools


## A new tide: the high water has left something new in every pool (the same for everyone).
func _refill_pools() -> void:
	var commons: Array = _pool_cfg.get("common", [])
	var rares: Array = _pool_cfg.get("rare", [])
	for i in _pools.size():
		var p: Dictionary = _pools[i]
		p["rare"] = EbbAlmanac.pool_rare(_cycle, i, float(_pool_cfg.get("rare_chance", 0.2)), rares.size())
		p["commons"] = EbbAlmanac.pool_commons(_cycle, i, commons.size())
		p["noticed"] = false
	_sync_pools()


func _sync_pools() -> void:
	if _pool_view == null:
		return
	var n_common := (_pool_cfg.get("common", []) as Array).size()
	var out: Array = []
	for i in _pools.size():
		var p: Dictionary = _pools[i]
		var things: Array = []
		var k := 0
		for c in p["commons"]:
			things.append({ "cell": int(c), "off": EbbAlmanac.pool_offset(_cycle, i, k, float(p["r"])),
				"phase": EbbAlmanac.hash01(_cycle, i, 80 + k) * TAU, "still": int(c) in [2, 5] })
			k += 1
		if int(p["rare"]) >= 0:
			things.append({ "cell": n_common + int(p["rare"]), "off": EbbAlmanac.pool_offset(_cycle, i, 9, float(p["r"])),
				"phase": 1.0, "rare": true })
		out.append({ "pos": p["pos"], "r": p["r"], "things": things, "open": p["open"] })
	_pool_view.pools = out
	_pool_view.queue_redraw()


func _tick_pools() -> void:
	var changed := false
	var margin := float(_pool_cfg.get("margin", 0.006))
	var see := float(_pool_cfg.get("see", 70))
	for i in _pools.size():
		var p: Dictionary = _pools[i]
		var open := EbbAlmanac.pool_cut_off(_level, float(p["rim"]), margin)
		if open != bool(p["open"]):
			p["open"] = open
			changed = true
		if not open:
			continue
		var d := kit.player.position.distance_to(p["pos"])
		if d < float(p["r"]) + see:
			_say("pools", _line(_pool_cfg, "first"))
			if int(p["rare"]) >= 0 and not bool(p["noticed"]) and _point_left <= 0.0:
				p["noticed"] = true   # it goes still and looks: there's something here
				kit.companion.point_at(p["pos"] + Vector2(0, -2), 1.0)
				_point_left = 2.6
	if changed:
		_sync_pools()


func _pool_line(i: int) -> String:
	var p: Dictionary = _pools[i]
	if not bool(p["open"]):
		return _line(_pool_cfg, "covered")
	var commons: Array = _pool_cfg.get("common", [])
	var names: Array = []
	for c in p["commons"]:
		names.append(String(commons[int(c)]))
	if names.is_empty():
		return _line(_pool_cfg, "empty")
	var text := ", ".join(names.slice(0, names.size() - 1)) + (" and " if names.size() > 1 else "") + String(names[-1])
	return _line(_pool_cfg, "look") % text


func _look_in(i: int) -> void:
	var p: Dictionary = _pools[i]
	kit.companion.point_at(p["pos"], 1.0)
	_point_left = 2.4
	kit.companion.notify_interaction(p["pos"], "eb_pool", ["salt", "water"])
	if bool(p["open"]) and int(p["rare"]) >= 0:
		send_world.call("pool_look", { "pool": i })
		var commons_line := _pool_line(i) if not (p["commons"] as Array).is_empty() else ""
		if commons_line != "":
			kit.hint(commons_line)
		return
	kit.hint(_pool_line(i))


# ---------------------------------------------------------------------------------------------- little boats
func boats() -> Dictionary:
	return _boats


func _slip_pos() -> Vector2:
	return WorldData.to_vec2((_boat_cfg.get("slip", {}) as Dictionary).get("at", [0, 0]))


func _water_at_slip() -> bool:
	var slip: Dictionary = _boat_cfg.get("slip", {})
	return _level >= float(slip.get("elev", 0.7)) - float(_boat_cfg.get("grace", 0.02))


func add_boat(id: String, at_ms: int, by: String, name: String, fresh: bool) -> void:
	var sails: Array = _boat_cfg.get("sails", [[1, 1, 1]])
	var h := id.hash()
	var mine := by != "" and by == Net.local_id()
	# each boat its own sail, its own pace and its own line down the creek (the same on every screen: from its id)
	_boats[id] = { "at": at_ms, "sail": WorldData.to_color(sails[int(EbbAlmanac.hash01(h, 0, 50) * sails.size()) % sails.size()]),
		"jitter": 0.82 + 0.36 * EbbAlmanac.hash01(h, 0, 51), "side": (EbbAlmanac.hash01(h, 0, 52) - 0.5) * 16.0,
		"mine": mine, "name": name, "going": false }
	if fresh and mine:
		var ebbing := EbbAlmanac.boat_progress(_tide, at_ms, at_ms + 4000) > 0.0
		kit.hint(_line(_boat_cfg, "launched_ebb" if ebbing else "launched"))
		kit.companion.notify_interaction(_slip_pos(), "eb_boat", ["salt", "together"])
	elif fresh and name != "" and kit.player.position.distance_to(_slip_pos()) < 500.0:
		kit.hint(_line(_boat_cfg, "friend") % name)


func _update_boats(now: int) -> void:
	if _boats.is_empty() or _boat_path.size() < 2:
		if _boat_view != null and not _boat_view.boats.is_empty():
			_boat_view.boats = []
			_boat_view.queue_redraw()
		return
	var drawn: Array = []
	for id in _boats.keys():
		var b: Dictionary = _boats[id]
		var prog := EbbAlmanac.boat_progress(_tide, int(b["at"]), now) * float(b["jitter"])
		if prog >= 1.0:
			_boats.erase(id)
			continue
		var m := EbbAlmanac.along(_boat_path, prog)
		var dir: Vector2 = m["dir"]
		var pos: Vector2 = m["pos"] + dir.orthogonal() * float(b["side"]) * minf(1.0, prog * 20.0)
		drawn.append({ "pos": pos, "dir": dir, "alpha": 1.0 - smoothstep(0.85, 1.0, prog), "sail": b["sail"] })
		if bool(b["mine"]) and not bool(b["going"]) and prog > 0.004:
			b["going"] = true
			if kit.player.position.distance_to(pos) < 600.0:
				kit.hint(_line(_boat_cfg, "going"))
				kit.companion.point_at(pos, 1.0)
				_point_left = 3.0
	if _boat_view != null:
		_boat_view.boats = drawn


# ---------------------------------------------------------------------------------------------- Use and taps
func _refresh_action() -> void:
	_action = {}
	if kit.player.is_sitting():
		return
	var pp := kit.player.position
	var reach := float(_castle_cfg.get("reach", 40))
	var best := reach
	for i in _castle_spots.size():
		var d := pp.distance_to(_castle_spots[i]["pos"])
		if d <= best and _spot_dry(i) and not _castles.has(i):
			best = d
			_action = { "verb": "Build", "icon": "stone", "rank": 1, "kind": "castle", "spot": i }
	if _action.is_empty() and pp.distance_to(_slip_pos()) <= float(_boat_cfg.get("reach", 46)) and _water_at_slip():
		_action = { "verb": "Launch", "icon": "driftwood", "rank": 1, "kind": "boat" }
	if _action.is_empty():
		_action = _bottles.action()


func place_action() -> Dictionary:
	if _action.is_empty():
		return {}
	return { "verb": _action["verb"], "icon": _action["icon"], "rank": _action["rank"] }


func place_look() -> void:
	_bottles.look(now_ms(), _level, _tide, _field)
	_refresh_action()


func place_use() -> void:
	match String(_action.get("kind", "")):
		"castle":
			_try_build(int(_action["spot"]))
		"boat":
			send_world.call("boat_launch", {})
		_:
			_bottles.use(_action)


func on_entry(entry: Dictionary) -> bool:
	if entry.has("eb_castle"):
		var i := int(entry["eb_castle"])
		if _castles.has(i):
			kit.hint(_castle_line(i))
		elif not _spot_dry(i):
			kit.hint(_line(_castle_cfg, "free_wet"))
		else:
			_try_build(i)
		return true
	if entry.has("eb_pool"):
		_look_in(int(entry["eb_pool"]))
		return true
	if _bottles.on_entry(entry):
		return true
	if String(entry.get("id", "")) == "eb_slipway" and _water_at_slip() \
			and kit.player.position.distance_to(_slip_pos()) <= float(_boat_cfg.get("reach", 46)) + 20.0:
		send_world.call("boat_launch", {})
		return true
	return false


func _on_world_event(event: String, payload: Dictionary) -> void:
	if _bottles != null and _bottles.on_event(event, payload):
		return
	match event:
		"castle":
			add_castle(int(payload.get("spot", -1)), int(payload.get("left_ms", 0)), bool(payload.get("moat", false)),
				String(payload.get("by", "")), String(payload.get("name", "")), true)
		"castle_refused":
			var r := String(payload.get("reason", ""))
			var key := String({ "wet": "wet", "away": "away", "standing": "standing_refused" }.get(r, ""))
			if key != "":
				kit.hint(_line(_castle_cfg, key))
		"boat":
			add_boat(String(payload.get("id", "")), int(payload.get("at", now_ms())), String(payload.get("by", "")),
				String(payload.get("name", "")), true)
		"boat_refused":
			var r2 := String(payload.get("reason", ""))
			if r2 in ["low", "already", "away"]:
				kit.hint(_line(_boat_cfg, r2))
		"flats":
			for c in payload.get("castles", []):
				add_castle(int(c.get("spot", -1)), int(c.get("left_ms", 0)), bool(c.get("moat", false)), "", "", false)
			for b in payload.get("boats", []):
				add_boat(String(b.get("id", "")), int(b.get("at", 0)), "", "", false)
		"pool_ok":
			kit.wallet(int(payload.get("balance", 0)))
			_note = _line(_pool_cfg, "rare_first") % [String(payload.get("rare", "")), int(payload.get("coins", 0))]
			_note_in = 1.6
			kit.companion.delight_at(_pools[clampi(int(payload.get("pool", 0)), 0, _pools.size() - 1)]["pos"])
		"pool_refused":
			var i := int(payload.get("pool", -1))
			if String(payload.get("reason", "")) == "given" and i >= 0 and i < _pools.size() and int(_pools[i]["rare"]) >= 0:
				var rares: Array = _pool_cfg.get("rare", [])
				_note = _line(_pool_cfg, "rare_again") % String(rares[int(_pools[i]["rare"])])
				_note_in = 1.6


# --------------------------------------------------------------------------------------------- sea-sparkle
func _check_day() -> void:
	var day := DayClock.day_of(now_ms())
	if day == _day:
		return
	_day = day
	set_sparkle(EbbAlmanac.is_sparkle_day(day, _sparkle))


func sparkle_day() -> bool:
	return _sparkle_day


func prints_view() -> Node2D:
	return _prints


## Turn the sparkle on or off (the day's rule; a test may force it).
func set_sparkle(on: bool) -> void:
	_sparkle_day = on
	if _prints != null:
		_prints.sparkle = on


func _look_for_sparkle() -> void:
	if _field == null or _field.is_empty() or kit.player.velocity.length() < 10.0:
		return
	if not EbbAlmanac.on_wet_sand(_field.elev_at(kit.player.position), _level, float(_sparkle.get("band", 0.1))):
		return
	if not EbbAlmanac.print_kept(_field.elev_at(kit.player.position), _level):
		return
	_sparkle_said = true
	kit.hint(_line(_sparkle, "first"))
	kit.companion.delight_at(kit.companion.position + Vector2(10, 4))
	_note = _line(_sparkle, "companion")
	_note_in = 4.0 if _note != "" else -1.0


# ------------------------------------------------------------------------------------- the lamplighters' bench
## Whether we're sitting on the bench.
func on_bench() -> bool:
	return not _watch_seats.is_empty() and _watch_seats.has(kit.player.seat_index())


## How far our own evening has come down, and how far the view has drifted out (tests).
func evening() -> float:
	return _evening


func view() -> float:
	return _view


func beam() -> Node2D:
	return _beam


func _update_watch(delta: float) -> void:
	if _night == null or _watch_seats.is_empty():
		return
	var sat := on_bench()
	var lv := _night.step(sat, delta)
	if not is_equal_approx(lv, _evening) or (lv == 0.0 and _evening != 0.0):
		var was := _evening
		_evening = lv
		if was == 0.0 and lv > 0.0:
			_evenings += 1
			kit.hint(_line(_watch, "evening" if _evenings == 1 else "again"))
			_companion_in = COMPANION_LINE_DELAY if _evenings == 1 else -1.0
		if kit.host != null and kit.host.has_method("set_deep_night"):
			kit.host.set_deep_night(lv, _watch)
	if _beam != null:
		_beam.visible = _evening > 0.0
		if _beam.visible:
			_beam_t += delta
			_beam.strength = _evening
			_beam.angle = EbbAlmanac.beam_angle(_beam_t, float((_watch.get("beam", {}) as Dictionary).get("period", 16.0)))
			_beam.queue_redraw()
	if _companion_in >= 0.0:
		_companion_in -= delta
		if _companion_in < 0.0 and sat:
			kit.hint(_line(_watch, "companion"))
	var nv := EbbAlmanac.ease_view(_view, sat and _evening > 0.0, delta, float(_watch.get("ease", 1.2)))
	if nv == _view and not (_holding and nv > 0.0):
		return
	_view = nv
	var cam := _camera()
	if cam == null:
		return
	if _view > 0.0:
		var v := EbbAlmanac.view_at(kit.player.position, WorldData.to_vec2(_watch.get("look", [0, -150])),
			float(_watch.get("zoom", 0.82)), _view)
		cam.hold_view(v["center"], float(v["zoom"]))
		_holding = true
	elif _holding:
		cam.end_hold()
		_holding = false


func _camera() -> CameraRig:
	if kit.host == null or not kit.host.is_inside_tree():
		return null
	return kit.host.get_viewport().get_camera_2d() as CameraRig
