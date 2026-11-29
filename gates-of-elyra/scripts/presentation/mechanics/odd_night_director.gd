class_name OddNightDirector
extends Node
## DOZEWOOD's ODD NIGHTS (docs/dozewood-replay-design.md, "5. Odd Nights"; issue #190): surprise and mystery. About one
## UTC day in six is odd (the pure OddNights, the same date function as the server's), and it is never announced: you
## notice. The world's spec has a `hangout.odd_nights` block; in any world without one nothing here runs.
##
##   * A SLEEPWALKER night: a vast, gentle creature (SleepwalkerView) crosses the wood, fast asleep, along a route that
##     is a pure function of the shared clock (SleepwalkerPath over Net.server_unix_ms), so everyone sees it in the same
##     place with nothing sent. It rests a while at four places; when it moves on, something is left where it lay (on
##     the examine list until it leaves the next one). Examine it: a few coins, once a UTC day (`sleepwalker_gift`).
##     Your companion is curious: it watches it go by and now and then trots over alongside.
##   * An UPSIDE-DOWN night: presentation only. The lamps hang from the ground (WorldArt.set_upside_down), the sky pools
##     in the ponds (UpsideSky), and every dream picture is drawn the wrong way up (DreamBubble.upside_down, read by the
##     bubbles and the fire's smoke).
##   * THE QUIET THREAD: noticing an odd night (the Sleepwalker within `notice` of you, or standing by an upside-down
##     lamp) tells the server (`odd_night_seen`), which writes the next of twelve lines in your Dream-book, one an odd
##     night; the line is shown when it's new.
##   * A DREAM THAT STAYS: whenever a shared dream finishes (SharedDreamDirector tells the server, `dream_ended`), a whale
##     of paper lanterns swims over the wood for everyone for ten minutes (LanternWhaleView, from `dream_stays`). This
##     isn't tied to an odd night.
##
## Dev/test override: `force` (a kind), or the command-line user arg `--odd-night=<kind>` (the server has ODD_NIGHT).
##
## Cost: on a Sleepwalker night its place is a little arithmetic a frame (one transform); everything else runs every
## STEP s: a distance or two, and on an upside-down night a pass over the ~50 lamps until one is noticed. The day is
## looked at again every DAY_STEP s (midnight UTC can turn a night odd, or ordinary, while you're here).

const STEP := 0.25
const DAY_STEP := 5.0
const TAP_SLACK := 18.0
const CURIOUS_STEP := 1.0
const CURIOUS_GAP := 18.0
const CURIOUS_CHANCE := 0.5
const NOTE_DELAY := 4.5       # s the thread's new line waits, so the line about what you noticed is read first

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _scenery: Node2D
var _world_art: WorldArt
## The examine list (the world controller's): the Sleepwalker's gift is added to it.
var interactables: Array = []
## A dev/test override: every day is this kind ("sleepwalker" / "upside_down"); "" uses the calendar.
var force := ""
## The shared clock (unix ms); a test swaps in its own.
var clock: Callable = func() -> int: return Net.server_unix_ms()
## How we tell the server (the smoke test listens in).
var send_seen: Callable = func(kind: String) -> void: Net.send_odd_night_seen(kind)
var send_gift: Callable = func(rest: int) -> void: Net.send_sleepwalker_gift(rest)

var _cfg: Dictionary = {}
var _lines: Dictionary = {}
var _kind := ""
var _day := -999999
var _path: SleepwalkerPath = null
var _walker_cfg: Dictionary = {}
var _view: SleepwalkerView = null
var _sky: UpsideSky = null
var _whale: LanternWhaleView = null
var _upside_cfg: Dictionary = {}
var _lamps: Array = []          # Vector2: the lamps' places (an upside-down night's notice)
var _state: Dictionary = {}     # the Sleepwalker's latest SleepwalkerPath state
var _gift: Dictionary = {}      # its gift lying in the moss now (the examine entry), or {}
var _gift_rest := -1            # which resting place that gift is at
var _gift_day := -1             # the day we took (or had already had) the gift: none again today
var _noticed_day := -1          # the day we told the server we noticed (once a day, this visit)
var _said := {}
var _acc := 0.0
var _day_acc := 0.0
var _curious_acc := 0.0
var _since_curious := INF
var _was_resting := false
var _note := ""                 # the quiet thread's new line, waiting to be shown (after what we just noticed has been read)
var _note_wait := 0.0
var _rng := RandomNumberGenerator.new()


func setup(host: Node, player: PlayerView, companion: CompanionView, scenery: Node2D, world_art: WorldArt) -> void:
	_host = host
	_player = player
	_companion = companion
	_scenery = scenery
	_world_art = world_art
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--odd-night="):
			force = String(a).substr(12)
	Net.odd_night_noted.connect(_on_noted)
	Net.sleepwalker_gift_ok.connect(_on_gift_ok)
	Net.sleepwalker_gift_refused.connect(_on_gift_refused)
	Net.dream_stays_received.connect(_on_dream_stays)


## Read this world's `hangout.odd_nights` block.
func configure(data: Dictionary) -> void:
	_clear_kind()
	if is_instance_valid(_whale):
		_whale.queue_free()
	_whale = null
	if is_instance_valid(_view):
		_view.queue_free()
	_view = null
	if is_instance_valid(_sky):
		_sky.queue_free()
	_sky = null
	_path = null
	_kind = ""
	_day = -999999
	_said = {}
	_gift_day = -1
	_gift_rest = -1
	_noticed_day = -1
	_note = ""
	_cfg = (data.get("hangout", {}) as Dictionary).get("odd_nights", {})
	if _cfg.is_empty():
		return
	_lines = _cfg.get("lines", {})
	_walker_cfg = _cfg.get("sleepwalker", {})
	if not _walker_cfg.is_empty():
		_path = SleepwalkerPath.new(_walker_cfg.get("route", []), _walker_cfg.get("rests", []),
			float(_walker_cfg.get("speed", 15.0)), float(_walker_cfg.get("rest_seconds", 150.0)))
	_upside_cfg = _cfg.get("upside_down", {})
	var lamp_types: Array = _upside_cfg.get("lamps", [])
	_lamps = []
	for p in data.get("props", []):
		if String(p.get("type", "")) in lamp_types:
			_lamps.append(WorldData.to_vec2(p.get("position", [0, 0])))
	_whale = LanternWhaleView.new()
	_whale.name = "LanternWhale"
	_whale.cross = float((_cfg.get("whale", {}) as Dictionary).get("cross", 90.0))
	_whale.clock = func() -> int: return int(clock.call())
	_whale.fallback_center = func() -> Vector2: return _player.position if _player != null else Vector2.ZERO
	_host.add_child(_whale)
	var ds := Net.dream_stays()
	if not ds.is_empty():
		_whale.swim(int(ds["start"]), int(ds["until"]))
	_apply_day(true)


func active() -> bool:
	return not _cfg.is_empty()


## Tonight's kind of odd night here ("" an ordinary one, or a world without them).
func kind() -> String:
	return _kind


func sleepwalker_view() -> SleepwalkerView:
	return _view


func sleepwalker_state() -> Dictionary:
	return _state


func path() -> SleepwalkerPath:
	return _path


func sky() -> UpsideSky:
	return _sky


func whale() -> LanternWhaleView:
	return _whale


## The Sleepwalker's gift lying in the moss now (its examine entry), or {} (tests).
func gift() -> Dictionary:
	return _gift


## The day changed, or the world was just made: work out tonight's kind and dress the wood for it.
func _apply_day(first := false) -> void:
	var day := DreamAlmanac.day_of(int(clock.call()))
	var k := OddNights.kind(day, force)
	if not first and day == _day and k == _kind:
		return
	_day = day
	if k == _kind and not first:
		return
	_clear_kind()
	_kind = k
	match _kind:
		OddNights.SLEEPWALKER:
			if _path != null and _path.period() > 0.0:
				_view = SleepwalkerView.new()
				_view.name = "Sleepwalker"
				_view.setup(_walker_cfg)
				_scenery.add_child(_view)
				_tick_walker()
		OddNights.UPSIDE_DOWN:
			_world_art.set_upside_down(_upside_cfg.get("lamps", []))
			DreamBubble.upside_down = true
			_sky = UpsideSky.new()
			_sky.name = "UpsideSky"
			_world_art.add_child(_sky)
			_sky.setup(_world_art.pond_rings(), _upside_cfg.get("sky", {}))


## Put the wood right again (an ordinary night, or leaving).
func _clear_kind() -> void:
	DreamBubble.upside_down = false
	if _world_art != null:
		_world_art.set_upside_down([])
	if is_instance_valid(_sky):
		_sky.queue_free()
	_sky = null
	if is_instance_valid(_view):
		_view.queue_free()
	_view = null
	_remove_gift()
	_gift_rest = -1
	_state = {}


func update(delta: float) -> void:
	if _cfg.is_empty():
		return
	_day_acc += delta
	if _day_acc >= DAY_STEP:
		_day_acc = 0.0
		_apply_day()
	if _view != null:
		_tick_walker()
	if _note != "":
		_note_wait -= delta
		if _note_wait <= 0.0:
			_say(_note)
			_note = ""
	_acc += delta
	if _acc < STEP:
		return
	var step := _acc
	_acc = 0.0
	match _kind:
		OddNights.SLEEPWALKER:
			_walker_step(step)
		OddNights.UPSIDE_DOWN:
			_upside_step()


func _tick_walker() -> void:
	var t := float(int(clock.call())) / 1000.0
	_state = _path.state(t)
	_view.show_state(_state, t)


func _walker_step(step: float) -> void:
	if _state.is_empty() or _player == null:
		return
	var at: Vector2 = _state["pos"]
	var near := _player.position.distance_to(at) <= float(_walker_cfg.get("notice", 360.0))
	if near:
		if not _said.has("seen"):
			_said["seen"] = true
			_say(String((_walker_cfg.get("lines", {}) as Dictionary).get("seen", "")))
		_notice(OddNights.SLEEPWALKER)
		if bool(_state["resting"]) and not _was_resting:
			_say_walker_once("resting")
	_was_resting = bool(_state["resting"])
	# its gift: lying at the resting place it last left, until it leaves the next one
	var g := int(_state["gift"])
	if g != _gift_rest:
		var left_here := not _gift.is_empty() or _gift_rest >= 0
		_remove_gift()
		_gift_rest = g
		if g >= 0 and _gift_day != _day:
			_lay_gift(g)
			# you watched it go: it has just left, and you're near where it lay
			if left_here and float(_state["left"]) < 5.0 and \
					_player.position.distance_to(_path.rest_at(g)) <= float(_walker_cfg.get("notice", 360.0)):
				_say_walker_once("left")
	_curious(step)


## Your companion is curious about it: now and then it looks up at it going by, and often trots over alongside.
func _curious(step: float) -> void:
	_since_curious += step
	_curious_acc += step
	if _curious_acc < CURIOUS_STEP or _companion == null or not _companion.is_met():
		return
	_curious_acc = 0.0
	var at: Vector2 = _state["pos"]
	var reach := float(_walker_cfg.get("companion_notice", 320.0))
	if _companion.position.distance_to(at) > reach or _player.position.distance_to(at) > reach * 1.3:
		return
	if _since_curious < CURIOUS_GAP or _rng.randf() > CURIOUS_CHANCE:
		return
	_since_curious = 0.0
	_companion.glance_toward(at + Vector2(0, -60))
	if _rng.randf() < 0.6:
		# alongside, a little ahead of it, on the side nearer you
		var dir: Vector2 = _state["dir"]
		var side := dir.orthogonal()
		if side.dot(_player.position - at) < 0.0:
			side = -side
		_companion.notify_interaction(at + side * 70.0 + dir * 40.0, "sleepwalker", ["big", "soft", "odd"])
		_say_walker_once("companion")


func _upside_step() -> void:
	if _noticed_day == _day or _player == null:
		return
	var r := float(_upside_cfg.get("notice", 70.0))
	for p in _lamps:
		if _player.position.distance_to(p) <= r:
			if not _said.has("upside"):
				_said["upside"] = true
				_say(String((_upside_cfg.get("lines", {}) as Dictionary).get("seen", "")))
			_notice(OddNights.UPSIDE_DOWN)
			return


## Tell the server we noticed tonight (once a day, this visit): the quiet thread grows by a line.
func _notice(k: String) -> void:
	if _noticed_day == _day:
		return
	_noticed_day = _day
	send_seen.call(k)


func _lay_gift(rest: int) -> void:
	var g: Dictionary = _walker_cfg.get("gift", {})
	var pos := _path.rest_at(rest)
	var render_index := _world_art.add_interactable(pos, WorldData.to_color(g.get("color", [1, 1, 1])), String(g.get("type", "dz_sleeper_gift")))
	_gift = {
		"pos": pos, "label": String(g.get("label", "something left in the moss")), "id": "sleeper_gift_%d" % rest,
		"tags": ["soft", "small", "odd"], "kind": "prop", "render_index": render_index, "lore": String(g.get("lore", "")),
		"affordances": {}, "form_effects": {}, "flare": false, "sleeper_gift": rest,
	}
	interactables.append(_gift)
	if _host != null and _host.has_method("secret_taken"):
		_host.secret_taken()   # the examine scan's cached nearest is stale


func _remove_gift() -> void:
	if _gift.is_empty():
		return
	_gift["_taken"] = true
	interactables.erase(_gift)
	if _world_art != null:
		_world_art.take_interactable(int(_gift["render_index"]))
	_gift = {}
	if _host != null and _host.has_method("secret_taken"):
		_host.secret_taken()


## A tap or Examine on the Sleepwalker's gift (true: handled).
func on_entry(entry: Dictionary) -> bool:
	if _cfg.is_empty() or not entry.has("sleeper_gift"):
		return false
	var reach := float((_walker_cfg.get("gift", {}) as Dictionary).get("reach", 90.0))
	if _player.position.distance_to(entry["pos"]) > reach + TAP_SLACK:
		_say_walker("away")
		return true
	_companion.notify_interaction(entry["pos"], String(entry["id"]), entry["tags"])
	send_gift.call(int(entry["sleeper_gift"]))
	return true


func _on_gift_ok(amount: int, balance: int, line: String) -> void:
	if _gift.is_empty():
		return
	var l := String((_walker_cfg.get("lines", {}) as Dictionary).get("given", ""))
	_gift_day = _day
	_remove_gift()
	l = l % amount if l.contains("%d") else l
	if line != "":   # the night's line in the Dream-book came with it
		l += " " + _note_text(line)
		_note = ""
	_say(l)
	if _host != null and _host.has_method("set_wallet_balance"):
		_host.set_wallet_balance(balance)


func _on_gift_refused(reason: String) -> void:
	if _gift.is_empty() or reason == "too_soon":
		return
	if reason == "away":
		_say_walker("away")
		return
	_gift_day = _day
	_remove_gift()
	_say_walker("already" if reason == "given" else "faded")


## The server wrote the quiet thread's next line in our Dream-book: shown in a moment.
func _on_noted(line: String, _n: int) -> void:
	if _cfg.is_empty() or line == "":
		return
	_note = _note_text(line)
	_note_wait = NOTE_DELAY


func _note_text(line: String) -> String:
	var fmt := String(_lines.get("noted", "%s"))
	return fmt % line if fmt.contains("%s") else line


## The quiet thread's line waiting to be shown ("" none; tests).
func pending_note() -> String:
	return _note


## Look at the day again now (a test that changed `force` or the clock).
func refresh() -> void:
	_apply_day(true)


## A shared dream finished somewhere in this world: the lantern-whale swims over the wood.
func _on_dream_stays(start_ms: int, until_ms: int) -> void:
	if _whale == null:
		return
	var was := _whale.is_swimming()
	_whale.swim(start_ms, until_ms)
	if not was and not _said.has("whale"):
		_said["whale"] = true
		_say(String(((_cfg.get("whale", {}) as Dictionary).get("lines", {}) as Dictionary).get("appear", "")))


func _say_walker_once(key: String) -> void:
	if _said.has("w_" + key):
		return
	_said["w_" + key] = true
	_say_walker(key)


func _say_walker(key: String) -> void:
	_say(String((_walker_cfg.get("lines", {}) as Dictionary).get(key, "")))


func _say(line: String) -> void:
	if line != "" and _host != null:
		_host.show_hint(line)


func _exit_tree() -> void:
	DreamBubble.upside_down = false
	if Net.odd_night_noted.is_connected(_on_noted):
		Net.odd_night_noted.disconnect(_on_noted)
		Net.sleepwalker_gift_ok.disconnect(_on_gift_ok)
		Net.sleepwalker_gift_refused.disconnect(_on_gift_refused)
		Net.dream_stays_received.disconnect(_on_dream_stays)
