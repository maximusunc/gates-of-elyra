class_name GardenDirector
extends Node
## THE NIGHT GARDEN (Dozewood, docs/dozewood-replay-design.md, "Third pass", D; issue #184): grow something together.
## A small shared bed beside the Hollow Fire, with a fixed row of planting spots.
##
##   * PLANT: standing by an empty spot with the herbs a seed takes (two, the spec's `hangout.garden.herbs`), Use says
##     "Plant"; a tap or Examine on the spot plants it too. We send `plant_seed`; the server takes the herbs (the seed,
##     a ledgered sink), writes the planting and tells everyone (`garden`), us included, and that is when the sprout
##     shows here: one source of truth. One seed each a UTC day (the server's rule; we only don't offer it).
##   * GROW: a planting's stage (sprout, leafy, bud, open, wilted, gone) is a pure function of when it was planted and
##     the server's clock (NightGarden, Net.server_unix_ms), so every screen agrees and nothing is sent as it grows. It
##     opens after about an hour into a night-flower (one of a handful of kinds, the server's pick), stays open most of
##     a day, wilts, and the spot is free again.
##   * WHO HAS BEEN: each planting has a little mossy tag with the planter's generated name; examine it to read it.
##   * PRESSING: examining an open flower presses it into the Dream-book (Deep Night, issue #189), which hooks
##     in through `on_press` (a Callable taking the bloom's { kind, name, by, at }), called by `press`.
##   * YOUR COMPANION, near a flower that opened lately, sniffs it now and then (glance + an ordinary curiosity).
##
## Cost: nothing per frame. Every STEP s: what has wilted away is cleared, each sprite's stage is checked (it changes a
## few times an hour), and (only if you've moved) the free spot in reach is looked for again. Nine spots.

const STEP := 1.0              # s between looks
const MOVE := 4.0              # px moved before "a free spot in reach?" is asked again
const ANSWER_WAIT := 4.0       # s before we stop waiting on the server
const TAP_SLACK := 14.0        # a tap or Examine reaches a little further than Use offers
const NOTICE_GAP := 25.0       # s at least between two of the companion's sniffs
const NOTICE_CHANCE := 0.4
const NOTICE_FORGET := 600.0   # s before it sniffs the same flower again
const NEW_BLOOM_MS := 1800000  # a flower that opened within this long is "new" (30 min)
const OPENED_NEAR := 320.0     # a flower opening this near you is told
const FRIEND_NEAR := 420.0     # a friend's planting this near you is told
const HERB_KEYS := ["drowsy_blossom", "moss_mint", "sleepbud"]
var _seed_keys: Array = HERB_KEYS.duplicate()   # what a seed is made of (spec `seed_items`; Dozewood's herbs by default)
var _label := "the Night Garden"
var _verb := "Plant"     # Use's word by a free spot (spec `verb`; a cairn is stacked, not planted)
var _icon := "sprout"    # ...and its ItemIcon key (spec `icon`)
const DEFAULT_GLOW := Color(0.92, 0.94, 1.0)

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _scenery: Node2D
## The examine list (the world controller's): each spot is on it.
var interactables: Array = []
## How a planting is sent (Net.send_plant_seed; a test swaps in its own).
var send_plant: Callable = func(spot: int) -> void: Net.send_plant_seed(spot)
## The clock plantings are timed by (unix ms, the server's; a test swaps in its own).
var now_ms: Callable = func() -> int: return Net.server_unix_ms()
## THE DREAM-BOOK HOOK: when set, `press` hands it the bloom ({ kind, name, by, at, spot }). DeepNightDirector.press_garden.
var on_press: Callable

var _garden: NightGarden = null
var _view: GardenView = null
var _reach := 30.0
var _notice_r := 160.0
var _per_seed := 2
var _names: Dictionary = {}
var _lore: Dictionary = {}
var _lines: Dictionary = {}
var _herbs := 0
var _wait := 0.0
var _planted_any := false
var _near := -1                 # the free spot in reach, last time we asked
var _asked_at := Vector2.INF
var _acc := 0.0
var _clock := 0.0
var _since_notice := INF
var _noticed: Dictionary = {}   # spot -> clock (s) when the companion last sniffed it
var _stages: Array = []         # the stage each spot was last drawn at
var _rng := RandomNumberGenerator.new()


func setup(host: Node, player: PlayerView, companion: CompanionView, scenery: Node2D) -> void:
	_host = host
	_player = player
	_companion = companion
	_scenery = scenery
	_rng.randomize()
	Net.garden_received.connect(_on_garden)
	Net.garden_refused.connect(_on_refused)
	Net.inventory_received.connect(_on_inventory)
	if Net.has_inventory():
		_on_inventory(Net.inventory())


## Read this world's `hangout.garden` block: lay the bed's spots out (each on the examine list) and draw what grows in
## them, as far as we know (the join's `garden`, cached in Net).
func configure(data: Dictionary) -> void:
	_garden = null
	_near = -1
	_asked_at = Vector2.INF
	_planted_any = false
	_noticed = {}
	if _view != null:
		_view.free_all()
		_view = null
	var cfg: Dictionary = (data.get("hangout", {}) as Dictionary).get("garden", {})
	var g := NightGarden.from_spec(cfg)
	if g.size() == 0:
		return
	_garden = g
	_reach = float(cfg.get("reach", 30.0))
	_notice_r = float(cfg.get("notice", 160.0))
	_per_seed = maxi(1, int(cfg.get("herbs", 2)))
	_names = cfg.get("names", {})
	_lore = cfg.get("lore", {})
	_lines = cfg.get("lines", {})
	# THE WORLD KIT: what a seed is made of (item keys; the server's Server.Garden reads the same) and the bed's name.
	_seed_keys = (cfg.get("seed_items", []) as Array).duplicate() if cfg.get("seed_items", []) is Array else []
	if _seed_keys.is_empty():
		_seed_keys = HERB_KEYS.duplicate()
	_label = String(cfg.get("label", "the Night Garden"))
	_verb = String(cfg.get("verb", "Plant"))
	_icon = String(cfg.get("icon", "sprout"))
	if Net.has_inventory():
		_on_inventory(Net.inventory())
	var kinds: Array = cfg.get("kinds", [])
	var atlas_path := String(cfg.get("atlas", ""))
	var atlas: Texture2D = load(atlas_path) if atlas_path != "" and ResourceLoader.exists(atlas_path) else null
	if atlas != null:
		var fr: Array = cfg.get("frame", [16, 24])
		var ft: Array = cfg.get("foot", [9, 21])
		var spots: Array = []
		for i in g.size():
			spots.append(g.position_of(i))
		var glows := {}
		var gl: Dictionary = cfg.get("glows", {})
		for k in kinds:
			glows[k] = WorldData.to_color(gl[k]) if gl.has(k) else DEFAULT_GLOW
		_view = GardenView.new()
		_view.setup(_scenery, atlas, Vector2i(int(fr[0]), int(fr[1])), Vector2(float(ft[0]), float(ft[1])), spots, kinds, glows)
	for i in g.size():
		interactables.append({
			"pos": g.position_of(i), "label": _label, "id": "garden_spot_%d" % i, "tags": ["soft", "small"],
			"kind": "garden", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
			"garden_spot": i,
		})
	_stages = []
	_stages.resize(g.size())
	_stages.fill(NightGarden.EMPTY)
	var st := Net.garden_state()
	if not st.is_empty():
		_garden.set_timing(int(st.get("grow_ms", 0)), int(st.get("open_ms", 0)), int(st.get("wilt_ms", 0)))
		_garden.restore(st.get("plots", []))
	_refresh(false)


func active() -> bool:
	return _garden != null


## The pure state (tests).
func garden() -> NightGarden:
	return _garden


## The drawing (tests).
func view() -> GardenView:
	return _view


func herbs() -> int:
	return _herbs


func update(delta: float) -> void:
	if _garden == null:
		return
	_clock += delta
	_since_notice += delta
	_wait = maxf(0.0, _wait - delta)
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	_refresh(true)
	_ask(false)
	_maybe_notice()


# ── planting ──

## PLACE ACTION (FishingDirector.places): "Plant" by a free spot, with the herbs a seed takes, if we haven't planted
## here today. Level with Sit (2); never while you sit.
func place_action() -> Dictionary:
	if _garden == null or _near < 0 or _wait > 0.0 or _player.is_sitting() or _herbs < _per_seed:
		return {}
	if _garden.planted_today(Net.local_id(), _now()):
		return {}
	return { "verb": _verb, "icon": _icon, "rank": 2 }


func place_use() -> void:
	if _garden == null:
		return
	_ask(true)
	if _near >= 0:
		plant(_near)


## A tap or Examine on a spot (true: handled): an empty one plants (or says why not); a planting is read.
func on_entry(entry: Dictionary) -> bool:
	if _garden == null or not entry.has("garden_spot"):
		return false
	examine_spot(int(entry["garden_spot"]))
	return true


func examine_spot(i: int) -> void:
	var now := _now()
	var stage := _garden.stage(i, now)
	if stage == NightGarden.EMPTY:
		if _herbs < _per_seed:
			_host.show_hint(_line("empty"))
		elif _garden.planted_today(Net.local_id(), now):
			_host.show_hint(_line("today"))
		else:
			plant(i)
		return
	var p := _garden.plot(i)
	var who := String(p.get("name", ""))
	if who == "":
		who = "someone"
	var kind := String(p.get("kind", ""))
	var name := String(_names.get(kind, kind))
	match stage:
		NightGarden.SPROUT, NightGarden.LEAFY:
			_host.show_hint(_line("sprout") % [who, _when(_garden.until_open(i, now))])
		NightGarden.BUD:
			_host.show_hint(_line("bud") % [who, _when(_garden.until_open(i, now))])
		NightGarden.OPEN:
			press(i)
		NightGarden.WILTED:
			_host.show_hint(_line("wilted") % [name, who])
	_companion.notify_interaction(_garden.position_of(i), "garden_spot_%d" % i, ["soft", "small"])


## Plant spot `i`: standing by it, ask the server (the sprout shows when it answers, for everyone at once); from afar,
## a word on how.
func plant(i: int) -> void:
	if _garden == null or _wait > 0.0:
		return
	var at := _garden.position_of(i)
	if _player.position.distance_to(at) > _reach + TAP_SLACK:
		_host.show_hint(_line("away"))
		return
	_wait = ANSWER_WAIT
	send_plant.call(i)
	_companion.notify_interaction(at, "garden_spot_%d" % i, ["soft", "small"])


## PRESSING an open flower: it says its line, and `on_press` (the Dream-book, DeepNightDirector.press_garden) records the
## bloom; with no hook set it wishes for a dream-book instead.
func press(i: int) -> void:
	var p := _garden.plot(i)
	var kind := String(p.get("kind", ""))
	var who := String(p.get("name", "")) if String(p.get("name", "")) != "" else "someone"
	var line := _line("open") % [String(_names.get(kind, kind)), who]
	var lore := String(_lore.get(kind, ""))
	if lore != "":
		line += " " + lore
	if on_press.is_valid():
		on_press.call({ "kind": kind, "name": who, "by": String(p.get("by", "")), "at": int(p.get("at", 0)), "spot": i })
	else:
		line += " " + _line("press")
	_host.show_hint(line)


# ── the server ──

## The bed changed: on joining, all of it; otherwise a new planting (ours, or someone else's).
func _on_garden(full: bool, plots: Array, timing: Dictionary) -> void:
	if _garden == null:
		return
	_garden.set_timing(int(timing.get("grow_ms", 0)), int(timing.get("open_ms", 0)), int(timing.get("wilt_ms", 0)))
	if full:
		_garden.restore(plots)
		_refresh(false)
		_asked_at = Vector2.INF
		return
	var me := Net.local_id()
	for p in plots:
		if not _garden.add(p):
			continue
		var i := int(p["spot"])
		_show(i, true)
		var by := String(p.get("by", ""))
		if by != "" and by == me:
			_wait = 0.0
			_host.show_hint(_line("planted" if _planted_any else "first_planted"))
			_planted_any = true
			_companion.delight_at(_garden.position_of(i))
		elif _player.position.distance_to(_garden.position_of(i)) <= FRIEND_NEAR:
			var who := String(p.get("name", ""))
			var line := _line("friend_planted")
			if who != "" and line.contains("%s"):
				_host.show_hint(line % who)
	_asked_at = Vector2.INF


func _on_refused(_spot: int, reason: String) -> void:
	_wait = 0.0
	match reason:
		"away":
			_host.show_hint(_line("away"))
		"taken":
			_host.show_hint(_line("taken"))
		"today":
			_host.show_hint(_line("today"))
		"not_enough":
			_host.show_hint(_line("need"))


func _on_inventory(items: Array) -> void:
	_herbs = 0
	for it in items:
		if it is Dictionary and String((it as Dictionary).get("key", "")) in _seed_keys:
			_herbs += int((it as Dictionary).get("quantity", 0))


# ── helpers ──

## Bring every sprite up to its stage now (`tell`: say so if a flower near you has just opened).
func _refresh(tell: bool) -> void:
	var now := _now()
	_garden.forget_gone(now)
	for i in _garden.size():
		var st := _garden.stage(i, now)
		if st == _stages[i]:
			continue
		if tell and st == NightGarden.OPEN and int(_stages[i]) == NightGarden.BUD \
				and _player.position.distance_to(_garden.position_of(i)) <= OPENED_NEAR:
			_host.show_hint(_line("opened"))
		if st == NightGarden.EMPTY:
			_asked_at = Vector2.INF   # a spot came free
		_show(i, false)


func _show(i: int, pop: bool) -> void:
	var st := _garden.stage(i, _now())
	_stages[i] = st
	if _view != null:
		_view.show_spot(i, String(_garden.plot(i).get("kind", "")), st, pop)


## Look again for a free spot in reach, unless we asked from about here a moment ago.
func _ask(force: bool) -> void:
	var p := _player.position
	if not force and p.distance_squared_to(_asked_at) < MOVE * MOVE:
		return
	_asked_at = p
	_near = _garden.nearest_free(p, _reach, _now())


## Now and then your companion sniffs a flower that opened lately, if you're near it.
func _maybe_notice() -> void:
	if _since_notice < NOTICE_GAP or _player.is_sitting() or not _companion.is_met():
		return
	for i in _garden.newly_open(_now(), NEW_BLOOM_MS):
		if _noticed.has(i) and _clock - float(_noticed[i]) < NOTICE_FORGET:
			continue
		var at := _garden.position_of(i)
		if _player.position.distance_to(at) > _notice_r:
			continue
		if _rng.randf() > NOTICE_CHANCE:
			return
		_since_notice = 0.0
		_noticed[i] = _clock
		_companion.glance_toward(at + Vector2(0, -10))
		_companion.notify_interaction(at, "garden_spot_%d" % i, ["soft", "small"])
		return


## "about an hour", "about 25 minutes", "a minute or two".
static func _when(ms: int) -> String:
	var mins := ms / 60000.0
	if mins >= 50.0:
		return "an hour"
	if mins >= 3.0:
		return "%d minutes" % maxi(5, int(round(mins / 5.0)) * 5)
	return "a minute or two"


func _line(key: String) -> String:
	return String(_lines.get(key, ""))


func _now() -> int:
	return int(now_ms.call())
