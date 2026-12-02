extends WorldKitDirector
## EBBMERE's own director: LIVING ON THE FLATS (docs/worlds/ebbmere.md). Most of what makes the flats a place to live
## in is the world kit, switched on from the spec (the driftwood fire and its shell chime, the waymark lanterns, the
## dune bed, the things lying about, the strand bottle and the sea-glass). This adds the three that are Ebbmere's own,
## all from the spec's `ebbmere` block and the pure EbbAlmanac (scripts/world, tested):
##
##   * THE LAMPLIGHTERS' BENCH (`watch`): sit on the bench on Lantern Point a few seconds and YOUR evening comes down
##     (the host's set_deep_night: only your screen, nothing is sent), the view drifts out over the water
##     (CameraRig.hold_view), and every waymark somebody lit shines brighter across the sand. Get up and it holds a
##     little, then eases back. Timing is DeepNight's (pure), fed "sat on the bench" instead of "in a hammock".
##   * SEA-SPARKLE (`sparkle`): about one UTC day in five, never announced, the wet sand lights where anyone steps on it
##     (a GlowTrail fed only the walkers on wet sand, from the tide's own field and level). You notice it by walking
##     out onto the flats; your companion pounces on its own glowing prints.
##   * THE NOTE IN TODAY'S BOTTLE (`notes`): the kit's daily find pays for the bottle; when it does, the day's note is
##     read out a moment later (one a day, in turn: EbbAlmanac.note_index), the same note for everyone that day.
##
## Cost: a DeepNight step a frame (a few float ops); the host's night and the camera are touched only while the
## evening or the view is changing. The sparkle trail exists only on a sparkle day and asks the field about four
## walkers a frame. The UTC day is looked at every 30 s.

const DAY_CHECK := 30.0
const COMPANION_LINE_DELAY := 4.0

var _watch: Dictionary = {}
var _sparkle: Dictionary = {}
var _notes: Dictionary = {}
var _watch_seats: Dictionary = {}    # seat index -> true
var _night: DeepNight
var _level := 0.0
var _view := 0.0
var _holding := false
var _evenings := 0
var _companion_in := -1.0           # s until the companion's line (after an evening's first line), or < 0
var _day := -2147483648
var _day_acc := 0.0
var _sparkle_day := false
var _trail: GlowTrail
var _sparkle_said := false
var _note_in := -1.0
var _note := ""


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.daily_find_ok.connect(_on_find_ok)


func configure(data: Dictionary) -> void:
	var cfg: Dictionary = data.get("ebbmere", {})
	_watch = cfg.get("watch", {})
	_sparkle = cfg.get("sparkle", {})
	_notes = cfg.get("notes", {})
	_night = DeepNight.from_spec({ "lie_seconds": _watch.get("sit_seconds", 4.0), "fade_in": _watch.get("fade_in", 7.0),
		"linger": _watch.get("linger", 20.0), "fade_out": _watch.get("fade_out", 12.0) })
	_watch_seats = {}
	if PlayerView.seats != null:
		for id in _watch.get("seats", []):
			var i := PlayerView.seats.index_of(String(id))
			if i >= 0:
				_watch_seats[i] = true
	_day_acc = DAY_CHECK


func update(delta: float) -> void:
	if delta <= 0.0:
		return
	if _note_in >= 0.0:
		_note_in -= delta
		if _note_in < 0.0:
			kit.hint(_note)
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_check_day()
	_update_watch(delta)
	if _trail != null and not _sparkle_said:
		_look_for_sparkle()


# --------------------------------------------------------------------------------------- the lamplighters' bench
## Whether we're sitting on the bench (sat there with Use, or drawn sitting because we stopped on its anchor).
func on_bench() -> bool:
	return not _watch_seats.is_empty() and _watch_seats.has(kit.player.seat_index())


## How far our own evening has come down (0 day .. 1 evening), and how far the view has drifted out (tests).
func evening() -> float:
	return _level


func view() -> float:
	return _view


func _update_watch(delta: float) -> void:
	if _night == null or _watch_seats.is_empty():
		return
	var sat := on_bench()
	var lv := _night.step(sat, delta)
	if not is_equal_approx(lv, _level) or (lv == 0.0 and _level != 0.0):
		var was := _level
		_level = lv
		if was == 0.0 and lv > 0.0:
			_evenings += 1
			var lines: Dictionary = _watch.get("lines", {})
			kit.hint(String(lines.get("evening" if _evenings == 1 else "again", "")))
			_companion_in = COMPANION_LINE_DELAY if _evenings == 1 else -1.0
		if kit.host != null and kit.host.has_method("set_deep_night"):
			kit.host.set_deep_night(lv, _watch)
	if _companion_in >= 0.0:
		_companion_in -= delta
		if _companion_in < 0.0 and sat:
			kit.hint(String((_watch.get("lines", {}) as Dictionary).get("companion", "")))
	# the view drifts out over the water while you sit there in the evening, and home again when you get up
	var nv := EbbAlmanac.ease_view(_view, sat and _level > 0.0, delta, float(_watch.get("ease", 1.2)))
	if nv == _view and not (_holding and nv > 0.0):
		return
	_view = nv
	var cam: Variant = kit.host.get("_camera") if kit.host != null else null
	if not cam is CameraRig:
		return
	if _view > 0.0:
		var v := EbbAlmanac.view_at(kit.player.position, WorldData.to_vec2(_watch.get("look", [0, -150])),
			float(_watch.get("zoom", 0.82)), _view)
		(cam as CameraRig).hold_view(v["center"], float(v["zoom"]))
		_holding = true
	elif _holding:
		(cam as CameraRig).end_hold()
		_holding = false


# --------------------------------------------------------------------------------------------- sea-sparkle
func _check_day() -> void:
	var day := kit.today()
	if day == _day:
		return
	_day = day
	_sparkle_day = EbbAlmanac.is_sparkle_day(day, _sparkle)
	set_sparkle(_sparkle_day)


## Whether today is a sea-sparkle day (tests).
func sparkle_day() -> bool:
	return _sparkle_day


func sparkle_trail() -> GlowTrail:
	return _trail


## Turn the sparkle on or off (the day's rule; a test may force it).
func set_sparkle(on: bool) -> void:
	_sparkle_day = on
	if on and _trail == null:
		_trail = GlowTrail.new()
		_trail.name = "EbbSparkle"
		# a child of WorldArt AFTER the tide layer, so the prints lie on the water too (and under every character)
		kit.world_art.add_child(_trail)
		_trail.setup(_sparkle.get("footprints", {}), _wet_walkers)
	elif not on and _trail != null:
		_trail.queue_free()
		_trail = null


func _tide() -> TideDirector:
	var sd: Variant = kit.host.get("_secret_dir") if kit.host != null else null
	if sd == null or not (sd as Object).has_method("tide_director"):
		return null
	return sd.tide_director()


## The walkers (you, your companion, friends and theirs) standing on wet sand right now: only they leave prints.
func _wet_walkers() -> Array:
	var out: Array = []
	var td := _tide()
	if td == null or td.field() == null or kit.host == null:
		return out
	var band := float(_sparkle.get("band", 0.05))
	for w in kit.host.call("_walkers"):
		if is_instance_valid(w) and EbbAlmanac.on_wet_sand(td.field().elev_at((w as Node2D).position + Vector2(0, 8)), td.level(), band):
			out.append(w)
	return out


func _look_for_sparkle() -> void:
	var td := _tide()
	if td == null or td.field() == null:
		return
	if not EbbAlmanac.on_wet_sand(td.field().elev_at(kit.player.position + Vector2(0, 8)), td.level(), float(_sparkle.get("band", 0.05))):
		return
	if kit.player.velocity.length() < 10.0:
		return
	_sparkle_said = true
	var lines: Dictionary = _sparkle.get("lines", {})
	kit.hint(String(lines.get("first", "")))
	kit.companion.delight_at(kit.companion.position + Vector2(10, 4))
	_note = String(lines.get("companion", ""))
	_note_in = 4.0 if _note != "" else -1.0


# ------------------------------------------------------------------------------------------ today's bottle
## The note in today's bottle (tests).
func todays_note() -> String:
	var lines: Array = _notes.get("lines", [])
	var i := EbbAlmanac.note_index(kit.today(), lines.size(), int(_notes.get("salt", 0)))
	return "" if i < 0 else String(lines[i])


func _on_find_ok(key: String, _spot: int, _coins: int, _item: String, _count: int, _balance: int) -> void:
	if key != String(_notes.get("find", "")):
		return
	var text := todays_note()
	if text == "":
		return
	_note = "The note says: “%s”" % text
	_note_in = float(_notes.get("delay", 3.5))
	kit.companion.notify_interaction(kit.player.position, "eb_bottle", ["salt", "glass"])
