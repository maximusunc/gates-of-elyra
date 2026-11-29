class_name DeepNightDirector
extends Node
## DEEP NIGHT and the MOON-FLOWERS (Dozewood, docs/dozewood-replay-design.md, layer 3; issue #189): the reason to stay
## a while.
##
##   * THE NIGHT: lie in a hammock for a few seconds and YOUR sky slides to a deep-blue night: the wash and the
##     vignette deepen, lamps glow stronger, more motes come out, and the moon-flowers open. Get up and the night holds
##     a while (time to walk to a flower), then eases back to dusk. Only on your own screen: nothing is sent, and
##     friends just see you lying in the hammock. Your companion curls up beside it (SeatDirector does that). The
##     timing is pure (DeepNight); the drawing is the world controller's (`set_deep_night`).
##   * THE MOON-FLOWERS: twelve kinds, each at its own spot round the wood; four are open on any UTC day (MoonAlmanac,
##     the same for everyone). They show only at deep night. Examine (or tap) an open one, standing by it, and it's
##     pressed into your DREAM-BOOK, a page of the journal: we send `press_flower`, and the server, which checks it's
##     one of today's and you're by it, writes the page and answers `flower_pressed`. Pressing takes nothing from the
##     wood. At night your companion, out walking with you, now and then looks toward an open one nearby.
##   * THE NIGHT GARDEN's open flowers press into the same book (GardenDirector.on_press -> `press_garden`).
##
## Cost: per frame, one DeepNight step (a few float ops) and, only while the night is easing in or out, a push of its
## level to the drawing. Every STEP s: has the UTC day turned (which flowers are open), and the companion's look.

const STEP := 1.0              # s between the slow looks
const ANSWER_WAIT := 4.0       # s before we stop waiting on the server
const TAP_SLACK := 14.0        # a tap or Examine reaches a little further than the server's reach asks
const SHOW_AT := 0.5           # flower alpha above which an open flower can be examined
const NOTICE_GAP := 20.0       # s at least between two of the companion's looks
const NOTICE_CHANCE := 0.5
const NOTICE_FORGET := 300.0   # s before it looks at the same flower again
const DEFAULT_GLOW := Color(0.9, 0.92, 1.0)

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _scenery: Node2D
var _seats: SeatDirector
## The examine list (the world controller's): each moon-flower is on it, skipped (`_taken`) while it isn't showing.
var interactables: Array = []
## How a press is sent (Net.send_press_flower; a test swaps in its own).
var send_press: Callable = func(kind: String, from: String) -> void: Net.send_press_flower(kind, from)
## The clock the day is read from (unix ms, the server's; a test swaps in its own).
var now_ms: Callable = func() -> int: return Net.server_unix_ms()
## Whether we're lying in a hammock (SeatDirector.is_lying; a test may swap in its own).
var lying: Callable

var _night: DeepNight = null
var _view: MoonFlowerView = null
var _cfg: Dictionary = {}
var _kinds: Array = []          # [{ key, name, at: Vector2, line }]
var _entries: Array = []        # our examine entries, by kind index
var _open: Array = []           # kind indices open today
var _day := -2147483648
var _reach := 60.0
var _per_day := 4
var _notice_r := 220.0
var _lines: Dictionary = {}
var _night_lines: Dictionary = {}
var _level := 0.0
var _sky_floor := 0.0           # a level the sky is held at, at least (watching the night from your nook)
var _shown := false             # the flowers can be examined
var _was_full := false
var _nights := 0                # nights this visit
var _pressed_any := false
var _wait := 0.0
var _acc := 0.0
var _clock := 0.0
var _since_notice := INF
var _noticed: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func setup(host: Node, player: PlayerView, companion: CompanionView, scenery: Node2D, seats: SeatDirector) -> void:
	_host = host
	_player = player
	_companion = companion
	_scenery = scenery
	_seats = seats
	lying = func() -> bool: return _seats.is_lying()
	_rng.randomize()
	Net.flower_pressed.connect(_on_pressed)
	Net.flower_refused.connect(_on_refused)


## Read this world's `hangout.deep_night` and `hangout.moon_flowers`: lay the flowers out (hidden), each on the
## examine list, and open today's.
func configure(data: Dictionary) -> void:
	_night = null
	_kinds = []
	_entries = []
	_open = []
	_day = -2147483648
	_level = 0.0
	_shown = false
	_was_full = false
	_nights = 0
	_noticed = {}
	if _view != null:
		_view.free_all()
		_view = null
	var hang: Dictionary = data.get("hangout", {})
	_cfg = hang.get("deep_night", {})
	if _cfg.is_empty():
		return
	_night = DeepNight.from_spec(_cfg)
	_night_lines = _cfg.get("lines", {})
	var mf: Dictionary = hang.get("moon_flowers", {})
	_reach = float(mf.get("reach", 60.0))
	_per_day = maxi(1, int(mf.get("per_day", 4)))
	_notice_r = float(mf.get("notice", 220.0))
	_lines = mf.get("lines", {})
	var spots: Array = []
	var glows: Array = []
	for k in mf.get("kinds", []):
		if not (k is Dictionary) or not (k as Dictionary).has("at"):
			continue
		var at := WorldData.to_vec2(k["at"])
		_kinds.append({ "key": String(k.get("key", "")), "name": String(k.get("name", "")), "at": at, "line": String(k.get("line", "")) })
		spots.append(at)
	var atlas_path := String(mf.get("atlas", ""))
	var atlas: Texture2D = load(atlas_path) if atlas_path != "" and ResourceLoader.exists(atlas_path) else null
	if atlas != null and not spots.is_empty():
		var fr: Array = mf.get("frame", [18, 26])
		var ft: Array = mf.get("foot", [9, 23])
		var gl: Dictionary = mf.get("glows", {})
		for k in _kinds:
			glows.append(WorldData.to_color(gl[k["key"]]) if gl.has(k["key"]) else DEFAULT_GLOW)
		_view = MoonFlowerView.new()
		_view.setup(_scenery, atlas, Vector2i(int(fr[0]), int(fr[1])), Vector2(float(ft[0]), float(ft[1])), spots, glows)
	for i in _kinds.size():
		var e := {
			"pos": _kinds[i]["at"], "label": "a moon-flower", "id": "moon_flower_%d" % i, "tags": ["soft", "small"],
			"kind": "moon_flower", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
			"moon_flower": i, "_taken": true,   # (skipped by the examine bubble and taps until it shows)
		}
		_entries.append(e)
		interactables.append(e)
	_check_day()


func active() -> bool:
	return _night != null


## The pure night (tests).
func night() -> DeepNight:
	return _night


func view() -> MoonFlowerView:
	return _view


## The kind indices open today.
func open_today() -> Array:
	return _open


## How deep the night is on our screen (0 dusk .. 1 night).
func level() -> float:
	return _level


## Whether the moon-flowers are out (can be examined).
func flowers_shown() -> bool:
	return _shown


func update(delta: float) -> void:
	if _night == null:
		return
	_clock += delta
	_since_notice += delta
	_wait = maxf(0.0, _wait - delta)
	var lv := _night.step(bool(lying.call()), delta)
	if not is_equal_approx(lv, _level) or (lv == 0.0 and _level != 0.0):
		_set_level(lv)
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	_check_day()
	_maybe_notice()


func _set_level(lv: float) -> void:
	var was := _level
	_level = lv
	if was == 0.0 and lv > 0.0:
		_nights += 1
		_was_full = false
		_say_night("night" if _nights == 1 else "night_again")
	if lv >= 0.999:
		_was_full = true
	elif _was_full and lv < was and lv < 0.97:
		_was_full = false
		_say_night("dawn")
	if _host.has_method("set_deep_night"):
		_host.set_deep_night(maxf(lv, _sky_floor), _cfg)
	var fa := _night.flower_alpha()
	if _view != null:
		_view.set_alpha(fa)
	var shown := fa >= SHOW_AT
	if shown != _shown:
		_shown = shown
		_refresh_entries()


## Hold the sky at least this far toward night (0..1): watching the night from your nook deepens the dusk a little.
## Only the wash, the lamps and the motes (set_deep_night): no moon-flowers open and nothing is said.
func set_sky_floor(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if is_equal_approx(v, _sky_floor):
		return
	_sky_floor = v
	if _night != null and _host.has_method("set_deep_night"):
		_host.set_deep_night(maxf(_level, _sky_floor), _cfg)


func _say_night(key: String) -> void:
	var line := String(_night_lines.get(key, ""))
	if line != "":
		_host.show_hint(line)


## Which kinds are open today (and again whenever the UTC day turns).
func _check_day() -> void:
	var d := DreamAlmanac.day_of(int(now_ms.call()))
	if d == _day:
		return
	_day = d
	_open = MoonAlmanac.open_today(d, _kinds.size(), _per_day)
	if _view != null:
		_view.set_open(_open)
	_refresh_entries()


func _refresh_entries() -> void:
	for i in _entries.size():
		(_entries[i] as Dictionary)["_taken"] = not (_shown and _open.has(i))
	if _host.has_method("_invalidate_nearest"):
		_host._invalidate_nearest()


# ── pressing ──

## A tap or Examine on a moon-flower (true: handled).
func on_entry(entry: Dictionary) -> bool:
	if _night == null or not entry.has("moon_flower"):
		return false
	press(int(entry["moon_flower"]))
	return true


## Press moon-flower `i` into the Dream-book: standing by it, while it's out, ask the server.
func press(i: int) -> void:
	if i < 0 or i >= _kinds.size() or not _shown or not _open.has(i):
		return
	var k: Dictionary = _kinds[i]
	var line := String(k["line"])
	if _player.position.distance_to(k["at"]) > _reach + TAP_SLACK:
		_host.show_hint((line + " " if line != "" else "") + _line("away"))
		return
	_companion.notify_interaction(k["at"], "moon_flower_%d" % i, ["soft", "small"])
	if _wait > 0.0:
		return
	_wait = ANSWER_WAIT
	if line != "":
		_host.show_hint(line)
	send_press.call(String(k["key"]), "moon")


## THE NIGHT GARDEN's hook (GardenDirector.on_press): an open bloom examined there presses into the same book.
func press_garden(bloom: Dictionary) -> void:
	var kind := String(bloom.get("kind", ""))
	if kind == "" or _wait > 0.0:
		return
	_wait = ANSWER_WAIT
	send_press.call(kind, "garden")


func _on_pressed(kind: String, from: String, is_new: bool, count: int, of: int, complete: bool) -> void:
	_wait = 0.0
	if from == "garden":
		if is_new:
			_host.show_hint(_line("garden_pressed") % _garden_name(kind))
		return
	var i := _index_of(kind)
	var name := String(_kinds[i]["name"]) if i >= 0 else kind
	if not is_new:
		_host.show_hint(_line("already") % name)
		return
	var line := _line("pressed" if _pressed_any else "first_pressed") % name
	_pressed_any = true
	if complete:
		line += " " + _line("complete")
	elif of > 0 and _line("count") != "":
		line += " " + _line("count") % count
	_host.show_hint(line)
	if i >= 0:
		_companion.delight_at(_kinds[i]["at"])


func _on_refused(_kind: String, _from: String, reason: String) -> void:
	_wait = 0.0
	match reason:
		"away":
			_host.show_hint(_line("away"))
		"closed":
			_host.show_hint(_line("closed"))


# ── the companion ──

## At night, out walking with you, it now and then looks toward an open moon-flower nearby (and often goes to sniff).
func _maybe_notice() -> void:
	if not _shown or _since_notice < NOTICE_GAP or _player.is_sitting() or not _companion.is_met():
		return
	for i in _open:
		if _noticed.has(i) and _clock - float(_noticed[i]) < NOTICE_FORGET:
			continue
		var at: Vector2 = _kinds[i]["at"]
		if _player.position.distance_to(at) > _notice_r:
			continue
		if _rng.randf() > NOTICE_CHANCE:
			return
		_since_notice = 0.0
		_noticed[i] = _clock
		_companion.glance_toward(at + Vector2(0, -10))
		_companion.notify_interaction(at, "moon_flower_%d" % i, ["soft", "small"])
		return


# ── helpers ──

func _index_of(key: String) -> int:
	for i in _kinds.size():
		if String(_kinds[i]["key"]) == key:
			return i
	return -1


func _garden_name(kind: String) -> String:
	var book: Dictionary = DreamBookPage.data()
	for g in book.get("garden", []):
		if String(g.get("key", "")) == kind:
			return String(g.get("name", kind))
	return kind


func _line(key: String) -> String:
	return String(_lines.get(key, ""))
