extends WorldKitDirector
## THE RIVERBANK's own director: LIVING BY THE RIVER (docs/worlds/riverbank.md). A river is water that goes
## somewhere: everything here grows out of the current, which runs west, past the landing, and doesn't stop for anyone.
## All from the spec's `riverbank` block and the pure RbRiver (scripts/world, tested), with a server hook
## (Server.Worlds.Riverbank) for what it must decide:
##
##   * THE CURRENT (`current`): every forty seconds the river brings something down from upstream: a raft of foam, a
##     yellow leaf, a duck and her ducklings, a dragonfly riding a twig, a frog on a lily pad, a branch, a windfall
##     apple, a heron's feather, an angler's lost red float. What, where and how fast are pure functions of the shared
##     clock, so everyone sees the same things go by. Some can be caught: wade out to meet one and Use says "Catch"
##     (the server checks it's passing you now, by the same rule). The first catch of a UTC day also pays a few coins.
##     Your companion sees things coming before you do, and watches them come; bonded, it trots down the bank ahead.
##   * THE WASH (`current.wash`): what nobody catches comes ashore on the gravel below the landing and lies there a
##     while, for anyone, then the river takes it back. Caught or picked up, it's gone for everyone.
##   * STICK RACES at the Brook Bridge (`brook`): a brook comes down out of the woods, under a plank bridge, into the
##     river. Stand on the bridge and Use says "Drop a stick". Everyone sees every stick go down the brook, catch on a
##     stone now and then, and come out under the bridge into the river; drop yours with a friend's and every screen
##     agrees whose came out first. Your companion runs round to the downstream side to watch for yours.
##   * THE WARM STONE (`sun`): the sun walks down the river from one long flat stone to the next, and the salamanders
##     that aren't hiding today come up to bask on whichever is warm. Walk up on them and they slip into the water;
##     sit on the stone, keep still, and one by one they come back. Your companion settles beside you and watches.
##
## Drawing: one node for the brook, the sticks and the bridge deck (a baked brook, a few flecks running down it), the
## bridge's downstream rail as a sprite in the scenery (so you stand behind it), one node for what the current carries
## and what lies at the Wash, one for the warm stone's light and its salamanders. Each redraws a few times a second and
## only while something it draws is near the view. Per frame: a timer; the real work runs on a quarter-second look.

const LOOK_STEP := 0.25
const DRAW_STEP := 1.0 / 15.0
const NEAR_VIEW := Vector2(420, 260)          # half the view (and a margin) round the player
const FLOATER_ENTRIES := 6
const BANK_SEED := 4.313185307179586           # WorldArt._phase_for([-200, 30]), the river's top bank

## How a message reaches the river's hook (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)
## Shifts this director's clock (tests and screenshots look at a chosen moment).
var time_offset_ms := 0


## The brook, the sticks on it, and the bridge deck over them (sticks go under the bridge).
class Brook extends Node2D:
	var brook_tex: Texture2D
	var brook_at := Vector2.ZERO
	var bridge_tex: Texture2D
	var bridge_at := Vector2.ZERO
	var path: Array = []
	var flecks: Array = []       # [Vector2]
	var sticks: Array = []       # [{ pos, a (angle), mine, splash (0..1) }]
	var tail: Array = []         # sticks out in the river: [{ pos, a, alpha }]

	func _ready() -> void:
		texture_filter = TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if brook_tex != null:
			draw_texture(brook_tex, brook_at)
		for f in flecks:
			draw_rect(Rect2((f as Vector2).floor(), Vector2(1, 2)), Color(0.82, 0.92, 0.95, 0.85))
		for s in sticks + tail:
			_stick(s)
		if bridge_tex != null:
			draw_texture(bridge_tex, bridge_at)

	func _stick(s: Dictionary) -> void:
		var p: Vector2 = (s["pos"] as Vector2).floor()
		var al := float(s.get("alpha", 1.0))
		var d := Vector2.from_angle(float(s["a"]))
		var wood := Color(0.50, 0.36, 0.22, al) if bool(s.get("mine", false)) else Color(0.42, 0.32, 0.22, al)
		var lit := Color(0.70, 0.54, 0.34, al)
		draw_line(p - d * 3.5, p + d * 3.5, Color(0.16, 0.12, 0.10, al * 0.9), 2.0)
		draw_line(p - d * 3.0, p + d * 3.0, wood, 1.0)
		draw_rect(Rect2(p - d * 2.0, Vector2.ONE), lit)
		var sp := float(s.get("splash", 0.0))
		if sp > 0.0:
			draw_arc(p, 2.0 + 5.0 * (1.0 - sp), 0.0, TAU, 12, Color(0.9, 0.96, 1.0, 0.8 * sp), 1.0)


## What the current carries, and what lies at the Wash.
class Drift extends Node2D:
	var tex: Texture2D
	var items: Array = []        # [{ pos, frame (Rect2), alpha, lit }]

	func _ready() -> void:
		texture_filter = TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		for it in items:
			var p: Vector2 = (it["pos"] as Vector2).floor()
			var fr: Rect2 = it["frame"]
			var al := float(it.get("alpha", 1.0))
			if bool(it.get("water", true)):
				# a soft ring in the water round it, pushed out ahead by the current
				draw_arc(p + Vector2(-2, 2), fr.size.x * 0.28 + 2.0, PI * 0.15, PI * 0.85, 10, Color(0.85, 0.93, 0.96, 0.55 * al), 1.0)
				draw_arc(p + Vector2(-5, 2), fr.size.x * 0.20 + 1.0, PI * 0.55, PI * 1.05, 8, Color(0.85, 0.93, 0.96, 0.35 * al), 1.0)
			if bool(it.get("lit", false)):
				draw_circle(p, 9.0, Color(1.0, 0.97, 0.85, 0.18 * al))
			draw_texture_rect_region(tex, Rect2(p - fr.size * 0.5, fr.size), fr, Color(1, 1, 1, al))


## The warm stone's light and its salamanders.
class Sun extends Node2D:
	var glow := Color(1.0, 0.86, 0.52)
	var warm_at := Vector2.INF
	var warmth := 0.0
	var lizards: Array = []      # [{ pos, face (+1 east / -1 west), phase }]
	var t := 0.0

	func _draw() -> void:
		if warm_at != Vector2.INF and warmth > 0.01:
			SoftGlow.draw(self, warm_at + Vector2(0, 2), 30.0, Color(glow.r, glow.g, glow.b, 0.30 * warmth), 0.45)
			SoftGlow.draw(self, warm_at + Vector2(0, 2), 16.0, Color(1.0, 0.95, 0.78, 0.22 * warmth), 0.45)
		for lz in lizards:
			_lizard(lz["pos"], float(lz["face"]), float(lz["phase"]))

	# The same little russet salamander the hunt turns up (WorldArt._draw_salamander), drawn smaller and splayed flat
	# in the sun, the tail lazily curling.
	func _lizard(p: Vector2, face: float, ph: float) -> void:
		var warm := Color(0.86, 0.42, 0.30)
		var dark := Color(0.58, 0.24, 0.18)
		var belly := Color(0.96, 0.76, 0.42)
		var wig := sin(t * 1.3 + ph) * 1.2
		var f := Vector2(face, 1.0)
		draw_line(p + Vector2(-1.5, 0.5) * f, p + Vector2(-6.5, 1.0 + wig) * f, dark, 1.4)
		draw_line(p + Vector2(-1.5, 0.0) * f, p + Vector2(-6.0, 0.6 + wig) * f, warm, 1.0)
		for leg in [Vector2(-1.0, 1.0), Vector2(1.5, 1.0), Vector2(-1.0, -1.0), Vector2(1.5, -1.0)]:
			draw_line(p + leg * f, p + (leg + Vector2(sign(leg.x) * 1.0, sign(leg.y) * 1.6)) * f, dark, 1.0)
		draw_rect(Rect2(p + Vector2(-2, -1), Vector2(4, 2)), warm)
		draw_rect(Rect2(p + Vector2(-1, 0), Vector2(2, 1)), belly)
		var h := p + Vector2(2.5 * face, -0.5)
		draw_rect(Rect2(h + Vector2(-1, -1), Vector2(2, 2)), warm)
		draw_rect(Rect2(h + Vector2(0.5 * face - 0.25, -1), Vector2(1, 1)), Color(0.10, 0.10, 0.12))


# the spec
var _current: Dictionary = {}
var _brook_cfg: Dictionary = {}
var _sun_cfg: Dictionary = {}
var _kinds: Array = []
var _wash_spots: Array = []
var _race: Array = []                # the race path (drop point to the mouth)
var _tail: Array = []
var _bridge := Vector2.INF
var _stones: Array = []              # [Vector2]
var _sun_seats := {}                 # seat index -> stone index

# the scene
var _brook: Brook
var _front: Sprite2D
var _drift: Drift
var _sun: Sun
var _floater_entries: Array = []
var _wash_entries: Array = []
var _bridge_entry: Dictionary = {}
var _stone_entries: Array = []

# state
var _acc := LOOK_STEP
var _draw_acc := 0.0
var _floaters := {}                  # slot -> floater (RbRiver.floater), a cache
var _taken := {}                     # slot -> true (caught or picked up, by anyone)
var _live: Array = []                # [{ slot, f, pos }] on the river now
var _washed: Array = []              # [{ slot, f, spot }]
var _near_catch := -1                # slot in reach of a catch, or -1
var _near_wash := -1                 # wash spot index in reach, or -1
var _on_bridge := false
var _sticks: Array = []              # [{ by, name, at, seed, run, exit, mine, said }]
var _announced := {}                 # race key -> true
var _noticed := {}                   # slot -> true (the companion has seen it)
var _gaze_slot := -1
var _gaze_t := 0.0
var _gaze_pos := Vector2.INF
var _said := {}
var _warm := -1
var _warm_count := 0
var _since := 999.0                  # seconds since somebody walked up on the warm stone
var _out := 0
var _last_pos := {}                  # "p" / "c" / remote index -> Vector2, for "who moved"
var _remote_last: Array = []
var _sat_watch := false
var _fleck_t := 0.0
var _catches := 0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	var cfg: Dictionary = data.get("riverbank", {})
	if cfg.is_empty() or kit.world_art == null:
		return
	_current = cfg.get("current", {})
	_brook_cfg = cfg.get("brook", {})
	_sun_cfg = cfg.get("sun", {})
	_kinds = _current.get("kinds", [])
	_wash_spots = []
	for p in (_current.get("wash", {}) as Dictionary).get("spots", []):
		_wash_spots.append(WorldData.to_vec2(p))
	_race = []
	for p in _brook_cfg.get("race", []):
		_race.append(WorldData.to_vec2(p))
	_tail = []
	for p in _brook_cfg.get("tail", []):
		_tail.append(WorldData.to_vec2(p))
	_bridge = WorldData.to_vec2(_brook_cfg.get("bridge", [0, 0])) if _brook_cfg.has("bridge") else Vector2.INF
	_stones = []
	for p in _sun_cfg.get("stones", []):
		_stones.append(WorldData.to_vec2(p))
	_sun_seats = {}
	if PlayerView.seats != null:
		var ids: Array = _sun_cfg.get("seats", [])
		for i in ids.size():
			var si := PlayerView.seats.index_of(String(ids[i]))
			if si >= 0:
				_sun_seats[si] = i
	_build_brook()
	_build_drift()
	_build_sun()


func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


func _build_brook() -> void:
	if _brook_cfg.is_empty():
		return
	_brook = Brook.new()
	_brook.name = "RbBrook"
	_brook.brook_tex = _tex(String(_brook_cfg.get("sprite", "")))
	_brook.brook_at = WorldData.to_vec2(_brook_cfg.get("sprite_at", [0, 0]))
	_brook.bridge_tex = _tex(String(_brook_cfg.get("bridge_sprite", "")))
	_brook.bridge_at = WorldData.to_vec2(_brook_cfg.get("bridge_at", [0, 0]))
	for p in _brook_cfg.get("path", []):
		_brook.path.append(WorldData.to_vec2(p))
	kit.world_art.add_child(_brook)
	var front := _tex(String(_brook_cfg.get("bridge_front", "")))
	if front != null and kit.scenery != null:
		_front = Sprite2D.new()
		_front.name = "RbBridgeFront"
		_front.texture = front
		_front.centered = false
		_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var deck_h := float(_brook.bridge_tex.get_height()) if _brook.bridge_tex != null else 26.0
		_front.position = _brook.bridge_at + Vector2(0, deck_h - 1.0)
		_front.offset = Vector2(0, -front.get_height())
		kit.scenery.add_child(_front)
	var lines: Dictionary = _brook_cfg.get("lines", {})
	_bridge_entry = {
		"pos": _bridge, "label": String(_brook_cfg.get("label", "the Brook Bridge")), "id": "rb_bridge",
		"tags": ["water", "play", "made"], "kind": "prop", "render_index": -1, "lore": String(_brook_cfg.get("lore", "")),
		"affordances": {}, "form_effects": {}, "flare": false, "prompt": String(lines.get("verb", "Drop a stick")),
		"reach": float(_brook_cfg.get("reach", 22.0)) + 6.0, "rb_bridge": true,
	}
	kit.interactables.append(_bridge_entry)


func _build_drift() -> void:
	if _current.is_empty():
		return
	_drift = Drift.new()
	_drift.name = "RbDrift"
	_drift.tex = _tex(String(_current.get("sprite", "")))
	kit.world_art.add_child(_drift)
	# a small pool of entries for the things going by near you (moved on the look), and one per place at the Wash
	for i in FLOATER_ENTRIES:
		var e := {
			"pos": Vector2(-99999, -99999), "label": "", "id": "rb_floater_%d" % i, "tags": ["water"], "kind": "prop",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "rb_slot": -1,
			"reach": float(_current.get("reach", 28.0)) + 8.0, "_taken": true,
		}
		kit.interactables.append(e)
		_floater_entries.append(e)
	for i in _wash_spots.size():
		var e := {
			"pos": _wash_spots[i], "label": "", "id": "rb_wash_%d" % i, "tags": ["water", "found"], "kind": "prop",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "rb_wash": i,
			"prompt": "Take", "reach": float((_current.get("wash", {}) as Dictionary).get("reach", 30.0)), "_taken": true,
		}
		kit.interactables.append(e)
		_wash_entries.append(e)


func _build_sun() -> void:
	if _stones.is_empty():
		return
	_sun = Sun.new()
	_sun.name = "RbSun"
	var g: Array = _sun_cfg.get("glow", [1.0, 0.86, 0.52])
	_sun.glow = Color(float(g[0]), float(g[1]), float(g[2]))
	kit.world_art.add_child(_sun)
	for i in _stones.size():
		var found: Dictionary = {}
		for e in kit.interactables:
			if String((e as Dictionary).get("id", "")) == "rb_sun_stone_%d" % i:
				found = e
				break
		_stone_entries.append(found)


# ------------------------------------------------------------------------------------------- per frame
func now_ms() -> int:
	return kit.now_ms() + time_offset_ms


func update(delta: float) -> void:
	if delta <= 0.0 or (_current.is_empty() and _brook_cfg.is_empty() and _sun_cfg.is_empty()):
		return
	_acc += delta
	if _acc >= LOOK_STEP:
		_look(_acc)
		_acc = 0.0
	if _gaze_t > 0.0:
		_gaze_t -= delta
		var at := _gaze_pos
		if _gaze_slot >= 0:
			var f: Dictionary = _floaters.get(_gaze_slot, {})
			at = RbRiver.floater_pos(f, now_ms(), _current) if not f.is_empty() else Vector2.INF
		if at != Vector2.INF and kit.companion != null:
			kit.companion.listen_toward(at, 0.85)
	_draw_acc += delta
	if _draw_acc >= DRAW_STEP:
		_fleck_t += _draw_acc
		_redraw(_draw_acc)
		_draw_acc = 0.0


## The quarter-second look: what's on the river and at the Wash, what's in reach, the races, the warm stone.
func _look(dt: float) -> void:
	var now := now_ms()
	_look_current(now)
	_look_bridge()
	_look_races(now)
	_look_sun(now, dt)


func _near_view(p: Vector2) -> bool:
	var d := p - kit.player.position
	return absf(d.x) < NEAR_VIEW.x and absf(d.y) < NEAR_VIEW.y


# ------------------------------------------------------------------------------------------- the current
func _floater(slot: int) -> Dictionary:
	if not _floaters.has(slot):
		_floaters[slot] = RbRiver.floater(slot, _current)
	return _floaters[slot]


func _kind(f: Dictionary) -> Dictionary:
	var k := int(f.get("kind", -1))
	return _kinds[k] if k >= 0 and k < _kinds.size() else {}


func _look_current(now: int) -> void:
	if _current.is_empty():
		return
	_live = []
	for s in RbRiver.live_slots(now, _current):
		if _taken.has(s):
			continue
		var f := _floater(s)
		_live.append({ "slot": s, "f": f, "pos": RbRiver.floater_pos(f, now, _current) })
	_washed = []
	for s in RbRiver.washed_slots(now, _current):
		if not _taken.has(s):
			_washed.append({ "slot": s, "f": _floater(s), "spot": int(_floater(s)["spot"]) })
	# forget floaters long gone
	if _floaters.size() > 40:
		var keep := {}
		for e in _live:
			keep[e["slot"]] = _floaters[e["slot"]]
		for e in _washed:
			keep[e["slot"]] = _floaters[e["slot"]]
		_floaters = keep
	var p := kit.player.position
	var reach := float(_current.get("reach", 28.0))
	_near_catch = -1
	var best := reach
	var changed := false
	var used := 0
	for e in _live:
		var pos: Vector2 = e["pos"]
		var d := p.distance_to(pos)
		var kind := _kind(e["f"])
		if d <= best and String(kind.get("item", "")) != "":
			best = d
			_near_catch = int(e["slot"])
		if used < _floater_entries.size() and d < 300.0:
			var en: Dictionary = _floater_entries[used]
			used += 1
			if int(en["rb_slot"]) != int(e["slot"]) or bool(en["_taken"]):
				changed = true
				en["rb_slot"] = int(e["slot"])
				en["label"] = String(kind.get("label", ""))
				en["lore"] = String(kind.get("lore", ""))
				var catchable := String(kind.get("item", "")) != ""
				if catchable:
					en["prompt"] = "Catch"
				else:
					en.erase("prompt")
				en["_taken"] = false
			en["pos"] = pos
	for i in range(used, _floater_entries.size()):
		if not bool(_floater_entries[i]["_taken"]):
			_floater_entries[i]["_taken"] = true
			_floater_entries[i]["rb_slot"] = -1
			changed = true
	# the Wash
	var by_spot := {}
	for e in _washed:
		by_spot[int(e["spot"])] = e
	_near_wash = -1
	var wreach := float((_current.get("wash", {}) as Dictionary).get("reach", 30.0))
	for i in _wash_entries.size():
		var en: Dictionary = _wash_entries[i]
		var show := by_spot.has(i)
		if show:
			var kind := _kind(by_spot[i]["f"])
			var label := String((_current.get("lines", {}) as Dictionary).get("washed_label", "%s"))
			en["label"] = label % String(kind.get("label", "")) if label.contains("%s") else label
			en["lore"] = String(kind.get("lore", ""))
			en["rb_slot"] = int(by_spot[i]["slot"])
			if p.distance_to(en["pos"]) <= wreach:
				_near_wash = i
		if bool(en["_taken"]) == show:
			en["_taken"] = not show
			changed = true
	if changed or used > 0:
		kit.invalidate_nearest()
	if _near_wash >= 0:
		_say_once("first_wash", String((_current.get("lines", {}) as Dictionary).get("first_wash", "")))
	_notice_windfall(now)
	_companion_current()


## On a windfall day (never announced), the first time you see the river full of apples, you're told, quietly, and
## your companion can hardly believe it.
func _notice_windfall(now: int) -> void:
	if _said.has("windfall") or not RbRiver.is_windfall(DayClock.day_of(now), _current):
		return
	var seen: Array = []
	for e in _live:
		if String(_kind(e["f"]).get("key", "")) == "apple" and _near_view(e["pos"]):
			seen.append(e["pos"])
	if seen.size() < 2:
		return
	_say_once("windfall", String((_current.get("lines", {}) as Dictionary).get("windfall", "")))
	if kit.companion != null and kit.companion.is_met():
		kit.companion.delight_at(seen[0])


## Your companion sees what's coming down before you do: something you could catch, upstream of it and within its
## (bond-scaled) noticing, it watches come; bonded, it trots down the bank to meet it. Ducks delight it.
func _companion_current() -> void:
	var c := kit.companion
	if c == null or not c.is_met() or kit.player.position.distance_to(c.position) > 280.0:
		return
	var bond := c.bond_value()
	var nt: Array = _current.get("notice", [170, 380])
	var reach := lerpf(float(nt[0]), float(nt[1]), bond)
	var lines: Dictionary = _current.get("lines", {})
	for e in _live:
		var s := int(e["slot"])
		if _noticed.has(s):
			continue
		var pos: Vector2 = e["pos"]
		var kind := _kind(e["f"])
		var d := c.position.distance_to(pos)
		if bool(kind.get("watch", false)) and String(kind.get("key", "")) == "ducks" and d < 170.0:
			_noticed[s] = true
			c.delight_at(pos)
			_watch(s, 4.0)
			_say_once("ducks", String(lines.get("ducks", "")))
			return
		if String(kind.get("item", "")) == "" or pos.x < c.position.x - 30.0 or d > reach:
			continue
		_noticed[s] = true
		_watch(s, 3.5)
		_say_once("notice", String(lines.get("notice", "")))
		if bond >= float(_current.get("visit_bond", 0.45)) and not kit.player.is_sitting():
			var meet := pos.x - 70.0
			c.issue_command("visit", Vector2(meet, waterline(meet) - 6.0))
		return


func _watch(slot: int, secs: float) -> void:
	_gaze_slot = slot
	_gaze_pos = Vector2.INF
	_gaze_t = maxf(_gaze_t, secs)


func _gaze(pos: Vector2, secs: float) -> void:
	_gaze_slot = -1
	_gaze_pos = pos
	_gaze_t = maxf(_gaze_t, secs)


## The river's top bank at world-x `x` (where the water starts), as WorldArt draws it.
static func waterline(x: float) -> float:
	return 30.0 + WorldArt.river_bank_offset(x, BANK_SEED)


## Catch what's passing (Use, a tap, or a test).
func catch_slot(slot: int) -> void:
	var lines: Dictionary = _current.get("lines", {})
	var f: Dictionary = _floaters.get(slot, {})
	if f.is_empty() or _taken.has(slot):
		kit.hint(String(lines.get("gone", "")))
		return
	var pos := RbRiver.floater_pos(f, now_ms(), _current)
	if pos == Vector2.INF:
		kit.hint(String(lines.get("gone", "")))
		return
	if kit.player.position.distance_to(pos) > float(_current.get("reach", 28.0)) + 8.0:
		kit.hint(String(lines.get("far", "")))
		return
	send_world.call("catch", { "slot": slot })


## Pick up what lies at the Wash at spot `i`.
func take_wash(i: int) -> void:
	if i < 0 or i >= _wash_entries.size() or bool(_wash_entries[i]["_taken"]):
		return
	if kit.player.position.distance_to(_wash_entries[i]["pos"]) > float((_current.get("wash", {}) as Dictionary).get("reach", 30.0)) + 4.0:
		kit.hint(String((_current.get("lines", {}) as Dictionary).get("far", "")))
		return
	send_world.call("catch", { "slot": int(_wash_entries[i]["rb_slot"]) })


func mark_taken(slot: int) -> void:
	_taken[slot] = true
	_look_current(now_ms())
	_redraw(0.0)


# ------------------------------------------------------------------------------------------- the brook
func _look_bridge() -> void:
	_on_bridge = _bridge != Vector2.INF and kit.player.position.distance_to(_bridge) <= float(_brook_cfg.get("reach", 22.0))


## Drop a stick off the bridge (Use, a tap, or a test).
func drop_stick() -> void:
	if _bridge == Vector2.INF:
		return
	if kit.player.position.distance_to(_bridge) > float(_brook_cfg.get("reach", 22.0)) + 6.0:
		kit.hint(String((_brook_cfg.get("lines", {}) as Dictionary).get("far", "")))
		return
	send_world.call("stick", {})


## A stick in the brook (everyone's), from the server's word.
func add_stick(by: String, name: String, at: int, seed: int) -> void:
	var run := RbRiver.stick_run(seed, _brook_cfg)
	var mine := by == Net.local_id()
	_sticks.append({ "by": by, "name": name, "at": at, "seed": seed, "run": run, "exit": RbRiver.exit_s(run), "mine": mine })
	if mine:
		var lines: Dictionary = _brook_cfg.get("lines", {})
		_say_once("stick_first", String(lines.get("first", "")))
		var c := kit.companion
		if c != null and c.is_met():
			c.issue_command("visit", WorldData.to_vec2(_brook_cfg.get("watch", [800, 14])))
			_gaze(_race[_race.size() - 1] if not _race.is_empty() else _bridge, 6.0)
			if _sticks.size() == 1 or not _said.has("stick_companion"):
				_say_later("stick_companion", String(lines.get("companion", "")))


func sticks() -> Array:
	return _sticks


func _look_races(now: int) -> void:
	if _sticks.is_empty():
		return
	var lines: Dictionary = _brook_cfg.get("lines", {})
	var tail_len := RbRiver.length(_tail)
	var tail_speed := float(_brook_cfg.get("tail_speed", 12.0))
	var keep: Array = []
	for s in _sticks:
		var t := float(now - int(s["at"])) / 1000.0
		if t < float(s["exit"]) + tail_len / tail_speed + 1.0:
			keep.append(s)
	_sticks = keep
	for grp in RbRiver.races(_sticks, float(_brook_cfg.get("window_s", 6.0))):
		var members: Array = []
		for i in grp:
			members.append(_sticks[i])
		var key := "%d" % int(members[0]["at"])
		if _announced.has(key):
			continue
		var w := RbRiver.race_winner(members, _brook_cfg)
		var win: Dictionary = members[w]
		if float(now - int(win["at"])) / 1000.0 < float(win["exit"]):
			continue
		_announced[key] = true
		var mine_in := false
		for m in members:
			mine_in = mine_in or bool(m["mine"])
		var near := kit.player.position.distance_to(_bridge) < 260.0
		if members.size() >= 2 and (mine_in or near):
			if bool(win["mine"]):
				kit.hint(String(lines.get("won_me", "")))
				if kit.companion != null and kit.companion.is_met():
					kit.companion.delight_at(_race[_race.size() - 1])
			else:
				var t2 := String(lines.get("won_other", "%s"))
				kit.hint(t2 % String(win["name"]) if t2.contains("%s") else t2)
		elif members.size() == 1 and mine_in:
			_say_once("solo_out", String(lines.get("solo_out", "")))


## Where every stick is now: [{ pos, a, mine, splash }] in the brook and [{ pos, a, alpha }] out on the river.
func _stick_draw(now: int) -> Array:
	var in_brook: Array = []
	var out: Array = []
	var tail_speed := float(_brook_cfg.get("tail_speed", 12.0))
	var tail_len := RbRiver.length(_tail)
	for s in _sticks:
		var t := float(now - int(s["at"])) / 1000.0
		var run: Dictionary = s["run"]
		var ph := float(int(s["seed"]) % 628) / 100.0
		if t < float(s["exit"]):
			var d := RbRiver.stick_dist(run, t)
			var p := RbRiver.along(_race, d)
			var ahead := RbRiver.along(_race, d + 3.0)
			var dir := (ahead - p).normalized() if ahead != p else Vector2.DOWN
			p += dir.orthogonal() * sin(t * 2.2 + ph) * 1.4
			in_brook.append({ "pos": p, "a": dir.angle() + PI * 0.5 + sin(t * 1.3 + ph) * 0.5, "mine": bool(s["mine"]),
				"splash": clampf(1.0 - t / 0.5, 0.0, 1.0) })
		else:
			var d2 := (t - float(s["exit"])) * tail_speed
			var p2 := RbRiver.along(_tail, d2)
			out.append({ "pos": p2, "a": ph + t * 0.25, "mine": bool(s["mine"]), "alpha": clampf((tail_len - d2) / (tail_len * 0.3), 0.0, 1.0) })
	return [in_brook, out]


# ------------------------------------------------------------------------------------------- the warm stone
func _look_sun(now: int, dt: float) -> void:
	if _stones.is_empty():
		return
	var w := RbRiver.warm_stone(now, _sun_cfg)
	if w != _warm:
		if _warm >= 0 and _warm < _stone_entries.size() and not _stone_entries[_warm].is_empty():
			_stone_entries[_warm]["lore"] = String((_sun_cfg.get("lines", {}) as Dictionary).get("cold_lore", ""))
		_warm = w
		_since = 999.0
		if _warm < _stone_entries.size() and not _stone_entries[_warm].is_empty():
			_stone_entries[_warm]["lore"] = String((_sun_cfg.get("lines", {}) as Dictionary).get("warm_lore", ""))
	_warm_count = RbRiver.basking_count(now, _sun_cfg)
	var stone: Vector2 = _stones[_warm]
	var shy := float(_sun_cfg.get("shy", 44.0))
	var near := kit.player.position.distance_to(stone) < 420.0
	if not near:
		_since = 999.0          # left alone, they're out (nobody is looking, nothing to disturb)
		_out = _warm_count
		_last_pos.clear()
		return
	var moved := false
	moved = moved or _moved_near("p", kit.player.position, stone, shy, 1.5)
	if kit.companion != null:
		moved = moved or _moved_near("c", kit.companion.position, stone, shy, 2.5)
	if kit.presence != null:
		var rp: Array = kit.presence.remote_player_positions()
		for i in rp.size():
			moved = _moved_near("r%d" % i, rp[i], stone, shy, 1.5) or moved
	var before := _out
	if moved:
		_since = 0.0
	else:
		_since += dt
	_out = RbRiver.basking_out(_since, _warm_count, _sun_cfg)
	var lines: Dictionary = _sun_cfg.get("lines", {})
	if _out > 0 and kit.player.position.distance_to(stone) < 160.0:
		_say_once("sun_first", String(lines.get("first", "")))
	if before > 0 and _out == 0 and _said.has("sun_first"):
		_say_once("sun_flee", String(lines.get("flee", "")))
	var seat := kit.player.seat_index()
	var sat_here := _sun_seats.has(seat) and int(_sun_seats[seat]) == _warm
	if sat_here and _out > before and before == 0:
		_say_once("sun_back", String(lines.get("back", "")))
	if sat_here and not _sat_watch:
		_sat_watch = true
		var c := kit.companion
		if c != null and c.is_met():
			c.issue_command("visit", stone + Vector2(-34, 12))
			_say_later("sun_companion", String(lines.get("companion", "")))
	elif not sat_here:
		_sat_watch = false
	if sat_here and _out > 0:
		_gaze(stone + Vector2(8, 0), 1.0)


func _moved_near(key: String, pos: Vector2, stone: Vector2, r: float, eps: float) -> bool:
	var last: Variant = _last_pos.get(key)
	_last_pos[key] = pos
	if last == null:
		return false
	return pos.distance_to(stone) < r and pos.distance_to(last as Vector2) > eps


## Which stone the sun is on, how many salamanders it brings, and how many are out now (tests).
func sun_state() -> Dictionary:
	return { "warm": _warm, "count": _warm_count, "out": _out, "since": _since }


# ------------------------------------------------------------------------------------------- drawing
func _redraw(_dt: float) -> void:
	var now := now_ms()
	if _brook != null:
		var sd := _stick_draw(now)
		var near := _near_view(_bridge) or not (sd[1] as Array).is_empty()
		if near or not _brook.sticks.is_empty() or not _brook.tail.is_empty():
			_brook.sticks = sd[0]
			_brook.tail = sd[1]
			_brook.flecks = _flecks() if _near_view(_bridge) else []
			_brook.queue_redraw()
	if _drift != null and _drift.tex != null:
		var items: Array = []
		var sway := float(_current.get("sway", 3.0))
		for e in _live:
			var f: Dictionary = e["f"]
			var pos := RbRiver.floater_pos(f, now, _current)
			if pos == Vector2.INF or not _near_view(pos):
				continue
			pos.y += RbRiver.sway(f, now, sway)
			var kind := _kind(f)
			var fr: Array = kind.get("frame", [0, 0, 32, 16])
			var bob := sin(float(now) / 1000.0 * 2.1 + float(int(f["slot"]) % 7)) * 0.6
			items.append({ "pos": pos + Vector2(0, bob), "frame": Rect2(float(fr[0]), float(fr[1]), float(fr[2]), float(fr[3])),
				"lit": int(f["slot"]) == _near_catch })
		for e in _washed:
			var f2: Dictionary = e["f"]
			var spot: Vector2 = _wash_spots[int(e["spot"])] if int(e["spot"]) < _wash_spots.size() else Vector2.ZERO
			var k := clampf(float(now - int(f2["t_arr"])) / 4000.0, 0.0, 1.0)
			var from := Vector2(float(_current.get("to_x", -60)), float(f2["lane"]))
			var at := from.lerp(spot, k * k * (3.0 - 2.0 * k))
			if not _near_view(at):
				continue
			var fr2: Array = _kind(f2).get("frame", [0, 0, 32, 16])
			items.append({ "pos": at, "frame": Rect2(float(fr2[0]), float(fr2[1]), float(fr2[2]), float(fr2[3])),
				"water": k < 1.0, "lit": int(e["spot"]) == _near_wash })
		if not items.is_empty() or not _drift.items.is_empty():
			_drift.items = items
			_drift.queue_redraw()
	if _sun != null and _warm >= 0:
		var stone: Vector2 = _stones[_warm]
		if _near_view(stone):
			_sun.t += DRAW_STEP
			_sun.warm_at = stone
			_sun.warmth = 1.0
			var lz: Array = []
			var places := [Vector2(3, 0), Vector2(13, -1), Vector2(8, 3), Vector2(18, 2)]
			for i in mini(_out, places.size()):
				lz.append({ "pos": (stone + places[i]).floor(), "face": -1.0 if i % 2 == 0 else 1.0, "phase": float(i) * 1.7 })
			_sun.lizards = lz
			_sun.queue_redraw()
		elif _sun.warm_at != Vector2.INF:
			_sun.warm_at = Vector2.INF
			_sun.lizards = []
			_sun.queue_redraw()


## A few flecks of light running down the brook.
func _flecks() -> Array:
	var out: Array = []
	if _brook == null or _brook.path.size() < 2:
		return out
	var L := RbRiver.length(_brook.path)
	for i in 7:
		var d := fposmod(_fleck_t * 16.0 + float(i) * L / 7.0, L)
		var p := RbRiver.along(_brook.path, d)
		out.append(p + Vector2(sin(float(i) * 2.3) * 2.0, 0))
	return out


# ------------------------------------------------------------------------------------------- the kit seam
func on_entry(entry: Dictionary) -> bool:
	if entry.has("rb_bridge"):
		if kit.player.position.distance_to(_bridge) <= float(_brook_cfg.get("reach", 22.0)) + 6.0:
			drop_stick()
			return true
		return false
	if entry.has("rb_wash"):
		take_wash(int(entry["rb_wash"]))
		return true
	if entry.has("rb_slot") and int(entry["rb_slot"]) >= 0:
		var f: Dictionary = _floaters.get(int(entry["rb_slot"]), {})
		if String(_kind(f).get("item", "")) != "":
			catch_slot(int(entry["rb_slot"]))
			return true
	return false


func place_action() -> Dictionary:
	if kit.player.is_sitting():
		return {}
	if _near_catch >= 0:
		var kind := _kind(_floaters.get(_near_catch, {}))
		return { "verb": "Catch", "icon": String(kind.get("item", "driftwood")), "rank": 3 }
	if _near_wash >= 0:
		var f: Dictionary = _floaters.get(int(_wash_entries[_near_wash]["rb_slot"]), {})
		return { "verb": "Take", "icon": String(_kind(f).get("item", "driftwood")), "rank": 2 }
	if _on_bridge:
		return { "verb": String((_brook_cfg.get("lines", {}) as Dictionary).get("verb", "Drop a stick")), "icon": "driftwood", "rank": 1 }
	return {}


func place_look() -> void:
	var p := kit.player.position
	_look_bridge()
	if _near_wash >= 0 and p.distance_to(_wash_entries[_near_wash]["pos"]) > float((_current.get("wash", {}) as Dictionary).get("reach", 30.0)):
		_near_wash = -1
	if _near_catch >= 0:
		var f: Dictionary = _floaters.get(_near_catch, {})
		if f.is_empty() or p.distance_to(RbRiver.floater_pos(f, now_ms(), _current)) > float(_current.get("reach", 28.0)):
			_near_catch = -1


func place_use() -> void:
	if _near_catch >= 0:
		catch_slot(_near_catch)
	elif _near_wash >= 0:
		take_wash(_near_wash)
	elif _on_bridge:
		drop_stick()


func _on_world_event(event: String, payload: Dictionary) -> void:
	var lines: Dictionary = _current.get("lines", {})
	match event:
		"taken_list":
			for s in payload.get("slots", []):
				_taken[int(s)] = true
		"taken":
			mark_taken(int(payload.get("slot", -1)))
		"take_ok":
			_catches += 1
			kit.wallet(int(payload.get("balance", 0)))
			var slot := int(payload.get("slot", -1))
			var kind := _kind(_floater(slot))
			var name := String(kind.get("item_name", kind.get("label", "it")))
			var coins := int(payload.get("coins", 0))
			var text: String
			if String(payload.get("where", "river")) == "wash":
				text = String(lines.get("washed", "%s"))
				text = text % name if text.contains("%s") else text
			elif coins > 0:
				text = String(lines.get("caught_coins", "%s %d")) % [name, coins]
			else:
				text = String(lines.get("caught", "%s"))
				text = text % name if text.contains("%s") else text
			kit.hint(text)
			mark_taken(slot)
			if kit.companion != null:
				kit.companion.notify_interaction(kit.player.position, "rb_" + String(kind.get("key", "")), ["water", "found"])
		"take_refused":
			match String(payload.get("reason", "")):
				"away":
					kit.hint(String(lines.get("far", "")))
				"taken":
					kit.hint(String(lines.get("taken", "")))
					mark_taken(int(payload.get("slot", -1)))
				"gone":
					kit.hint(String(lines.get("gone", "")))
		"stick":
			add_stick(String(payload.get("by", "")), String(payload.get("name", "")), int(payload.get("at", now_ms())), int(payload.get("seed", 0)))
		"stick_refused":
			if String(payload.get("reason", "")) == "away":
				kit.hint(String((_brook_cfg.get("lines", {}) as Dictionary).get("far", "")))


# ------------------------------------------------------------------------------------------------- small bits
func _say_once(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	kit.hint(line)


## A line a moment later (after the companion has had time to do what it says).
func _say_later(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	var t := get_tree().create_timer(2.5) if is_inside_tree() else null
	if t != null:
		t.timeout.connect(func() -> void: kit.hint(line))
	else:
		kit.hint(line)


## What's on the river near you now, and what lies at the Wash (tests).
func live() -> Array:
	return _live


func washed_now() -> Array:
	return _washed


func near_catch() -> int:
	return _near_catch


func near_wash() -> int:
	return _near_wash
