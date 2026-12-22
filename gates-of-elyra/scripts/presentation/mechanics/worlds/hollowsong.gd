extends WorldKitDirector
## HOLLOWSONG's own director: LIVING IN THE CANYON (docs/worlds/hollowsong.md). One idea runs through it: in Hollowsong
## every sound comes back. Some of the pieces are the world kit, switched on from the spec (seats and the hum, the
## wind-harps as the kit's lamps, the things to gather, what the canyon kept as a daily find, the sunset slabs' dusk as
## Deep Night). This adds what makes them Hollowsong's, from the spec's `hs` block and the pure HsCanyon (scripts/world,
## tested). Nothing here is sent: every screen works the same things out from what everyone already shares (the harps'
## state, the relayed hums and howls, the clock).
##
##   * EVERY SOUND COMES BACK (`echo`): a hum (yours or a friend's) and a harp waking come back off the canyon's walls as
##     soft gold ripples, the howl's own EchoField with a shorter reach (EchoRipples draws them);
##   * THE ANSWERING WALL (`wall`): ledges facing the Choir's tallest cliff. Hum there and the wall hums back; two or
##     more people humming within a few seconds of each other are given back together, as one chord;
##   * THE WIND-HARPS (`harps`): each plays its note where it stands when it wakes (the server's `lamp_lit`, so everyone
##     hears it), and its strings shimmer while it sings; when all seven sing at once the canyon sings, a chord on
##     every screen at the same moment, and your companion lifts its head and sings along;
##   * THE LONG ECHO (`long_echo`): about one UTC day in five, never announced, everything comes back twice;
##   * WHAT THE CANYON KEPT (`kept`): call out near today's kept pebble (a howl, a hum, a harp) and a small bright
##     answer comes back from the ground where it lies; your companion turns to look;
##   * THE SUNSET SLABS (`recall`): lying on one (Deep Night's dusk), the canyon gives you back the voices it heard
##     while you were here, one at a time, then the old voices it has always kept; your companion's ears follow each;
##   * SWIFTS (`swifts`): small flocks wheeling over the tall cliffs, a pure function of the shared clock.
##
## Everything it draws is chalk on the world's sandpaper (GritGround.chalk).
##
## Cost: a timer per frame. Every STEP s, a look at the howl count, the harps running out, and the swifts' visibility.
## Each sound is one EchoField pass over the walls, on the event. The harp strings and the swifts redraw at ~15 fps only
## while something of theirs is on screen.

const STEP := 0.25
const DAY_CHECK := 30.0
const RECALL_STRENGTH := 0.55

var _world := ""
var _cfg: Dictionary = {}
var _walls: Array = []
var _echo_cfg: Dictionary = {}
var _ripples: EchoRipples = null
var _acc := 0.0
var _day_acc := 0.0
var _day := -2147483648
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _pending: Array = []          # [{ left, fn: Callable }]: things that happen a moment later
var _said := {}

# harps
var _harp_ids: Array = []
var _harp_pos: Dictionary = {}    # id -> Vector2
var _harp_note: Dictionary = {}   # id -> AudioStream
var _harp_db := -12.0
var _harp_dist := 1100.0
var _until: Dictionary = {}       # id -> server-clock ms it falls quiet
var _singing := false             # all seven at once (the chord has played)
var _chords := 0
var _sing_t := 0.0                # s left of the companion singing along
const SING_POSE := 2.2
var _strings: HarpStrings = null

# the long echo, the kept pebble
var _long_echo := false
var _kept_spots: Array = []
var _kept_rule: Dictionary = {}
var _kept_key := ""
var _answers := 0
var _kept_quiet := false   # tests: hush the kept pebble, wherever today's lies

# voices: what the canyon heard this visit, given back on the slabs
var _log: Array = []
var _recall_wait := -1.0
var _recalled := 0
var _was_low := true

# the answering wall
var _wall: Dictionary = {}
var _wall_face := Vector2.ZERO
var _hums: Array = []             # [{ by, t }] heard at the wall, within its window
var _hum_notes: Array = []        # the hum's AudioStreams (the spec's hangout.hum)
var _togethers := 0
var _last_together := -100.0

# own howls (HowlDirector's guide counts them)
var _howls_seen := 0

# swifts
var _swifts: Swifts = null


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()
	Net.lamp_lit.connect(_on_lamp_lit)
	Net.lamps_received.connect(_on_lamps)
	Net.gestured.connect(_on_gestured)
	Net.howl_heard.connect(_on_howl_heard)
	# our own hum: the gesture bar's button (HangoutDirector sends it; the server relays it only to the others)
	var bar: Variant = k.host.get("_gesture_bar") if k.host != null else null
	if bar is GestureBar:
		(bar as GestureBar).gestured.connect(_on_own_gesture)


func configure(data: Dictionary) -> void:
	_world = String(data.get("world_id", ""))
	_cfg = data.get("hs", {})
	var reveal: Dictionary = (data.get("secret", {}) as Dictionary).get("reveal", {})
	_walls = EchoField.walls_from(reveal.get("walls", []))
	var echo: Dictionary = _cfg.get("echo", {})
	_echo_cfg = reveal.duplicate()
	_echo_cfg["path_low"] = float(echo.get("path", 1100.0))
	_echo_cfg["path_high"] = float(echo.get("path", 1100.0))
	if is_instance_valid(_ripples):
		_ripples.queue_free()
	_ripples = EchoRipples.new()
	_ripples.name = "HsEchoes"
	kit.host.add_child(_ripples)
	_ripples.configure(reveal)
	_ripples.chalk()
	_setup_harps(data)
	# the answering wall
	_wall = _cfg.get("wall", {})
	_wall_face = WorldData.to_vec2(_wall.get("face", [0, 0]))
	_hums = []
	_togethers = 0
	_last_together = -100.0
	_hum_notes = []
	for s in ((data.get("hangout", {}) as Dictionary).get("hum", {}) as Dictionary).get("sounds", []):
		if ResourceLoader.exists(String(s)):
			_hum_notes.append(load(String(s)))
	# what the canyon kept: the kit's daily find of that key
	var kept: Dictionary = _cfg.get("kept", {})
	_kept_key = String(kept.get("find", ""))
	_kept_spots = []
	_kept_rule = {}
	for f in (data.get("hangout", {}) as Dictionary).get("daily_finds", []):
		if f is Dictionary and String((f as Dictionary).get("key", "")) == _kept_key:
			for p in (f as Dictionary).get("spots", []):
				_kept_spots.append(WorldData.to_vec2(p))
			_kept_rule = (f as Dictionary).get("rule", {})
	# swifts
	if is_instance_valid(_swifts):
		_swifts.queue_free()
	_swifts = null
	var flocks: Array = _cfg.get("swifts", [])
	if not flocks.is_empty():
		_swifts = Swifts.new()
		_swifts.name = "HsSwifts"
		_swifts.flocks = flocks
		_swifts.clock = func() -> float: return float(kit.now_ms() % 86400000) / 1000.0
		_swifts.material = GritGround.chalk()
		kit.scenery.add_child(_swifts)
	_day = -2147483648
	_refresh_day()


func _setup_harps(data: Dictionary) -> void:
	var h: Dictionary = _cfg.get("harps", {})
	var type := String(h.get("type", ""))
	_harp_ids = []
	_harp_pos = {}
	_harp_note = {}
	_harp_db = float(h.get("volume_db", -12.0))
	_harp_dist = float(h.get("max_distance", 1100.0))
	var sounds: Array = h.get("sounds", [])
	for p in data.get("props", []):
		if p is Dictionary and type != "" and String((p as Dictionary).get("type", "")) == type:
			var id := String(p.get("id", ""))
			_harp_ids.append(id)
			_harp_pos[id] = WorldData.to_vec2(p["position"])
	_harp_ids.sort()   # hs_harp_0 .. hs_harp_6: west to east, low to high
	for i in _harp_ids.size():
		if i < sounds.size() and ResourceLoader.exists(String(sounds[i])):
			_harp_note[_harp_ids[i]] = load(String(sounds[i]))
	if is_instance_valid(_strings):
		_strings.queue_free()
	_strings = null
	if _harp_ids.is_empty():
		return
	_strings = HarpStrings.new()
	_strings.name = "HsHarpStrings"
	for id in _harp_ids:
		_strings.harps.append(_harp_pos[id])
	_strings.warm.resize(_harp_ids.size())
	_strings.warm.fill(false)
	_strings.material = GritGround.chalk()
	kit.world_art.add_child(_strings)   # over the props, under everyone walking
	_until = {}
	if Net.has_method("lamps_lit"):
		_on_lamps(Net.lamps_lit())


# ------------------------------------------------------------------------------------------------- tests' windows
func harp_ids() -> Array:
	return _harp_ids


func singing() -> bool:
	return _singing


func chords() -> int:
	return _chords


func long_echo() -> bool:
	return _long_echo


func answers() -> int:
	return _answers


func togethers() -> int:
	return _togethers


func voices() -> Array:
	return _log


func recalled() -> int:
	return _recalled


func ripples() -> EchoRipples:
	return _ripples


func strings_view() -> Node2D:
	return _strings


func swifts_view() -> Node2D:
	return _swifts


## Where today's kept pebble lies, or null (tests).
func kept_today() -> Variant:
	if _kept_spots.is_empty():
		return null
	var live: Array = DayClock.pick(kit.today(), _kept_spots.size(), _kept_rule)
	return _kept_spots[int(live[0])] if not live.is_empty() else null


## Force the Long Echo on or off (tests; the day's rule sets it otherwise).
## Tests only: the kept pebble doesn't answer while this is on (today's spot moves with the date).
func set_kept_quiet(on: bool) -> void:
	_kept_quiet = on


func set_long_echo(on: bool) -> void:
	_long_echo = on


# ------------------------------------------------------------------------------------------------------- the clock
func update(delta: float) -> void:
	if delta <= 0.0:
		return
	_clock += delta
	if not _pending.is_empty():
		var keep: Array = []
		for p in _pending:
			p["left"] = float(p["left"]) - delta
			if float(p["left"]) <= 0.0:
				(p["fn"] as Callable).call()
			else:
				keep.append(p)
		_pending = keep
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_refresh_day()
	_update_recall(delta)
	if _sing_t > 0.0:
		# singing along: still, head up (the howl's own pose, held while it lasts)
		_sing_t -= delta
		var c := kit.companion
		c.issue_command("guide", c.position, { "hold": true })
		c.listen_toward(c.position + Vector2(0.0, -180.0), 1.0)
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	_look_for_own_howl()
	_refresh_harps()
	if not _said.has("wall:sit") and kit.player.is_sitting() and _on_wall_ledge():
		_say_once("wall", "sit")


func _on_wall_ledge() -> bool:
	var prefix := String(_wall.get("seat_prefix", ""))
	var i := kit.player.seat_index()
	if prefix == "" or i < 0 or i >= PlayerView.seats.size():
		return false
	return String(PlayerView.seats.seat(i).get("id", "")).begins_with(prefix)


func _later(seconds: float, fn: Callable) -> void:
	_pending.append({ "left": seconds, "fn": fn })


func _refresh_day() -> void:
	_day_acc = 0.0
	var day := kit.today()
	if day == _day:
		return
	_day = day
	_long_echo = HsCanyon.long_echo(day, (_cfg.get("long_echo", {}) as Dictionary).get("rule", {}))


func _line(block: String, key: String) -> String:
	return String(((_cfg.get(block, {}) as Dictionary).get("lines", {}) as Dictionary).get(key, ""))


func _say_once(block: String, key: String) -> void:
	var k := block + ":" + key
	if _said.has(k):
		return
	_said[k] = true
	kit.hint(_line(block, key))


# -------------------------------------------------------------------------------------------- every sound comes back
## A sound was made at `at` (kind: "hum", "howl", "harp:<i>"). The walls answer it (unless the howl already drew its own
## answer), twice on a Long Echo day; what the canyon kept answers from the ground; and the canyon remembers it.
func hear(at: Vector2, kind: String, draw_walls: bool = true) -> void:
	var me := kit.player.position
	var near := float((_cfg.get("echo", {}) as Dictionary).get("near", 900.0))
	HsCanyon.remember(_log, at, kind, int((_cfg.get("recall", {}) as Dictionary).get("keep", 12)))
	if at.distance_to(me) > near:
		return
	if draw_walls:
		_echo(at, me, false)
	if _long_echo:
		var d := float((_cfg.get("long_echo", {}) as Dictionary).get("delay", 1.6))
		_later(d, func() -> void:
			_echo(at, kit.player.position, true)
			_say_once("long_echo", "first"))
	_kept_answers(at)


func _echo(at: Vector2, listener: Vector2, faint: bool) -> void:
	if _walls.is_empty() or _ripples == null:
		return
	var bond := float((_cfg.get("echo", {}) as Dictionary).get("bond", 0.5))
	var e := EchoField.echoes(at, listener, _walls, _echo_cfg, bond)
	if e.is_empty():
		return
	_ripples.add_howl(at, listener, { "echoes": e, "wrong": {} }, faint)


func _kept_answers(at: Vector2) -> void:
	var spot: Variant = kept_today()
	if spot == null or _kept_quiet:
		return
	if DailyFindDirector._had.has("%s:%s:%d" % [_world, _kept_key, kit.today()]):
		return   # already found today
	var kept: Dictionary = _cfg.get("kept", {})
	var a := HsCanyon.kept_answer(at, spot, float(kept.get("hear", 750.0)), float(kept.get("speed", 600.0)))
	if a.is_empty():
		return
	var pos: Vector2 = spot
	_later(float(a["delay"]), func() -> void:
		_answers += 1
		var g := Glint.new()
		g.name = "HsKeptAnswer"
		g.position = pos
		g.strength = float(a["strength"])
		g.material = GritGround.chalk()
		kit.scenery.add_child(g)
		if kit.companion.is_met():
			kit.companion.glance_toward(pos)
		var way := HsCanyon.compass(kit.player.position, pos)
		var line := _line("kept", "answer")
		if way != "" and line.contains("%s") and _answers <= 2:
			kit.hint(line % way))


## Our own hum (the gesture bar): HangoutDirector plays the note; the walls hum it back.
func _on_own_gesture(kind: String) -> void:
	if kind == "hum" and kit.player.is_sitting():
		hear(kit.player.position, "hum")
		wall_hum(Net.local_id(), kit.player.position)


func _on_gestured(by: String, kind: String) -> void:
	if kind != "hum" or by == Net.local_id() or kit.presence == null:
		return
	var a := kit.presence.peer_avatar(by)
	if a != null:
		hear(a.position, "hum")
		wall_hum(by, a.position)


## A hum by `by` at `at`. Near the Answering Wall, it joins the wall's window; when two or more different voices are in
## it, the wall gives them back together a moment later: their notes as one chord, the wall's face rippling, and your
## companion looking up at it. Once per window, so a round of humming makes one answer, not several.
func wall_hum(by: String, at: Vector2) -> void:
	if _wall.is_empty() or at.distance_to(_wall_face) > float(_wall.get("reach", 260.0)):
		return
	var window := float(_wall.get("window", 3.0))
	_hums.append({ "by": by, "t": _clock })
	var n := HsCanyon.together(_hums, _clock, window)
	if n < 2 or _clock - _last_together < window:
		return
	_last_together = _clock
	_later(float(_wall.get("delay", 0.9)), func() -> void:
		_togethers += 1
		for i in mini(n, _hum_notes.size()):
			_play_flat(_hum_notes[i], -17.0)
		if kit.player.position.distance_to(_wall_face) < 1000.0:
			_echo(_wall_face + Vector2(0, 60), kit.player.position, false)   # just in front of the face
		if kit.companion.is_met():
			kit.companion.glance_toward(_wall_face)
		_say_once("wall", "together"))


## A friend's howl: HowlDirector draws its answer; we add the rest.
func _on_howl_heard(x: float, y: float) -> void:
	hear(Vector2(x, y), "howl", false)


func _look_for_own_howl() -> void:
	var sd: Variant = kit.host.get("_secret_dir") if kit.host != null else null
	if sd == null:
		return
	var hd: Variant = (sd as Object).get("_howl")
	if not (hd is HowlDirector) or (hd as HowlDirector).guide() == null:
		return
	var n := (hd as HowlDirector).guide().howl_count()
	if n > _howls_seen:
		_howls_seen = n
		hear(kit.companion.position, "howl", false)


# ------------------------------------------------------------------------------------------------------ the harps
func _on_lamps(lit: Array) -> void:
	var now := kit.now_ms()
	_until = {}
	for d in lit:
		if d is Dictionary and _harp_pos.has(String(d.get("id", ""))):
			_until[String(d["id"])] = now + int(d.get("left_ms", 0))
	_singing = HsCanyon.all_singing(_until, _harp_ids, now)   # joined mid-chord: no chord, just the harps
	_refresh_harps()


func _on_lamp_lit(id: String, left_ms: int, _by: String) -> void:
	if not _harp_pos.has(id) or left_ms <= 0:
		return
	_until[id] = kit.now_ms() + left_ms
	var at: Vector2 = _harp_pos[id]
	_play(at, _harp_note.get(id), _harp_db)
	hear(at, "harp:%d" % _harp_ids.find(id))
	_refresh_harps()


## Which harps are singing now (their strings shimmer), and whether all seven are: the canyon's chord.
func _refresh_harps() -> void:
	if _strings == null:
		return
	var now := kit.now_ms()
	for i in _harp_ids.size():
		_strings.warm[i] = int(_until.get(_harp_ids[i], 0)) > now
	_strings.wake()
	var all := HsCanyon.all_singing(_until, _harp_ids, now)
	if all and not _singing:
		canyon_sings()
	_singing = all


## Every harp is singing at once: the chord, the walls taking it up from every harp near you, and your companion
## singing along. On every screen in the world at the same moment (it follows the shared harp state).
func canyon_sings() -> void:
	_singing = true
	_chords += 1
	kit.hint(_line("harps", "sing"))
	for i in _harp_ids.size():
		var id: String = _harp_ids[i]
		var note: Variant = _harp_note.get(id)
		var at: Vector2 = _harp_pos[id]
		_later(0.35 * float(i), func() -> void:
			_play_flat(note, _harp_db - 6.0)
			if at.distance_to(kit.player.position) < 1000.0:
				_echo(at, kit.player.position, true))
	if kit.companion.is_met():
		_later(1.2, func() -> void:
			_sing_t = SING_POSE
			kit.hint(_line("harps", "companion")))


func _play(at: Vector2, stream: Variant, db: float) -> void:
	if not stream is AudioStream:
		return
	var level := db + Music.sound_offset_db()
	if level <= -60.0 or at.distance_to(kit.player.position) > _harp_dist:
		return
	var p := AudioStreamPlayer2D.new()
	p.name = "HsHarpNote"
	p.stream = stream
	p.volume_db = level
	p.max_distance = _harp_dist
	p.position = at + Vector2(0, -16)
	kit.world_art.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _play_flat(stream: Variant, db: float) -> void:
	if not stream is AudioStream:
		return
	var level := db + Music.sound_offset_db()
	if level <= -60.0:
		return
	var p := AudioStreamPlayer.new()
	p.name = "HsChordNote"
	p.stream = stream
	p.volume_db = level
	kit.host.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# ------------------------------------------------------------------------------------- the sunset slabs: your day back
func _sky_level() -> float:
	return float(kit.host.deep_night_level()) if kit.host != null and kit.host.has_method("deep_night_level") else 0.0


func _update_recall(delta: float) -> void:
	var r: Dictionary = _cfg.get("recall", {})
	if r.is_empty():
		return
	if _sky_level() < float(r.get("at_level", 0.85)):
		_was_low = true
		return
	if _was_low:
		_was_low = false
		_recall_wait = float(r.get("first_after", 3.0))
		_recalled = 0
	_recall_wait -= delta
	if _recall_wait > 0.0:
		return
	var span: Array = r.get("every", [6.0, 10.0])
	_recall_wait = _rng.randf_range(float(span[0]), float(span[1]))
	give_back()


## The canyon gives back one voice: the next one it heard this visit, then the old ones. Faint ripples from where it
## was, coming home to you; a soft note if it was a hum or a harp; your companion's ears follow it.
func give_back() -> void:
	var olds: Array = []
	for p in (_cfg.get("recall", {}) as Dictionary).get("old_voices", []):
		olds.append(WorldData.to_vec2(p))
	var v := HsCanyon.recall(_log, olds, _recalled)
	if v.is_empty():
		return
	if _recalled == 0:
		kit.hint(_line("recall", "first"))
	elif bool(v["old"]) and (_recalled == _log.size()):
		kit.hint(_line("recall", "old"))
	_recalled += 1
	var at: Vector2 = v["pos"]
	var me := kit.player.position
	var e := EchoField.echoes(at, me, _walls, _echo_cfg, 1.0)
	if _ripples != null:
		_ripples.add_howl(at, me, { "echoes": e, "wrong": {} }, true)
	var kind := String(v["kind"])
	if kind.begins_with("harp:"):
		var i := int(kind.substr(5))
		if i >= 0 and i < _harp_ids.size():
			_play_flat(_harp_note.get(_harp_ids[i]), _harp_db - 14.0)
	if kit.companion.is_met():
		kit.companion.glance_toward(at)


# ---------------------------------------------------------------------------------------------------- small views
## The strings of the harps that are singing, shimmering: five bright lines bowed by the wind, over the prop's own.
class HarpStrings extends Node2D:
	var harps: Array = []        # Vector2 feet
	var warm: Array = []         # bool per harp
	var _t := 0.0
	var _acc := 0.0

	func _ready() -> void:
		set_process(false)

	func wake() -> void:
		set_process(warm.has(true))
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		_acc += delta
		if _acc < 1.0 / 15.0:
			return
		_acc = 0.0
		queue_redraw()

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 40.0)
		for i in harps.size():
			if not bool(warm[i]):
				continue
			var p: Vector2 = harps[i]
			if vis.has_area() and not vis.has_point(p):
				continue
			# the ground round it, dusted with light
			var glow := 0.62 + 0.06 * sin(_t * 2.1 + float(i))
			draw_set_transform(p + Vector2(0, 12), 0.0, Vector2(1.0, 0.30))
			SoftGlow.draw(self, Vector2.ZERO, 50.0, Color(1.0, 0.92, 0.66, glow))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for s in 5:   # over the painted strings (prop_hs_harp: 2.05 px apart, from under the bar to the crosspiece)
				var x := p.x - 3.6 + float(s) * 2.05
				var top := Vector2(x, p.y - 23.8 + float(s) * 0.75)
				var bot := Vector2(x, p.y)
				var amp := 0.9 * sin(_t * (9.0 + float(s) * 1.7) + float(i) * 1.3 + float(s))
				var mid := (top + bot) * 0.5 + Vector2(amp, 0.0)
				var col := Color(1.0, 0.95, 0.74, 1.0)
				draw_line(top, mid, col, 1.1)
				draw_line(mid, bot, col, 1.1)
			# a soft note leaving the harp now and then: a stroke of chalk, wearing away
			var ph := fposmod(_t * 0.45 + float(i) * 0.37, 1.0)
			if ph < 0.6:
				var r := 24.0 + ph * 44.0
				draw_arc(p + Vector2(0, -14), r, -PI * 0.9, -PI * 0.1, 22, Color(1.0, 0.93, 0.70, 0.80 * (1.0 - ph / 0.6)), 3.4)
				draw_arc(p + Vector2(0, -14), r - 6.5, -PI * 0.85, -PI * 0.15, 20, Color(1.0, 0.78, 0.46, 0.45 * (1.0 - ph / 0.6)), 2.4)


## What the canyon kept, answering: a small bright ring that rises out of the ground and fades, with a glow.
class Glint extends Node2D:
	var strength := 1.0
	var _t := 0.0
	const LIFE := 1.6

	func _ready() -> void:
		z_index = 30
		z_as_relative = false

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := _t / LIFE
		var a := (1.0 - u) * clampf(strength, 0.3, 1.0)
		SoftGlow.draw(self, Vector2(0, -4), 30.0, Color(1.0, 0.95, 0.80, 0.9 * a), 0.8)
		draw_arc(Vector2(0, -4), 6.0 + u * 40.0, 0.0, TAU, 40, Color(1.0, 0.94, 0.80, minf(1.0, 1.2 * a)), 5.0)
		draw_arc(Vector2(0, -4), 3.0 + u * 24.0, 0.0, TAU, 28, Color(1.0, 0.80, 0.48, 0.9 * a), 3.5)
		draw_circle(Vector2(0, -4), 2.6, Color(1, 1, 1, minf(1.0, 1.4 * a)))


## Swifts wheeling over the tall cliffs at sunset: small dark birds, each a pure function of the shared clock
## (HsCanyon.swift_at), so every screen sees the same flock in the same place. Only flocks near the view are drawn.
class Swifts extends Node2D:
	var flocks: Array = []
	var clock: Callable
	var _acc := 0.0
	var _on := false

	func _ready() -> void:
		z_index = 50
		z_as_relative = false

	func _process(delta: float) -> void:
		_acc += delta
		if _acc < 1.0 / 15.0:
			return
		_acc = 0.0
		var vis := ViewCull.visible_world_rect(self, 260.0)
		var on := false
		for f in flocks:
			if not vis.has_area() or vis.has_point(WorldData.to_vec2((f as Dictionary).get("center", [0, 0]))):
				on = true
				break
		if on or _on:
			queue_redraw()
		_on = on

	func visible_flocks() -> int:
		return 1 if _on else 0

	func _draw() -> void:
		if not _on or not clock.is_valid():
			return
		var t := float(clock.call())
		var vis := ViewCull.visible_world_rect(self, 260.0)
		for f in flocks:
			var fl: Dictionary = f
			if vis.has_area() and not vis.has_point(WorldData.to_vec2(fl.get("center", [0, 0]))):
				continue
			for i in int(fl.get("count", 5)):
				var p := HsCanyon.swift_at(fl, i, t)
				var q := HsCanyon.swift_at(fl, i, t + 0.08)
				var d := (q - p).normalized()
				var side := d.orthogonal()
				var flap := 0.5 + 0.5 * sin(t * 14.0 + float(i) * 2.0)
				var w := 4.0 + 2.0 * flap
				var col := Color(0.20, 0.09, 0.16, 1.0)
				draw_line(p - d * 1.5 + side * w, p, col, 2.0)
				draw_line(p - d * 1.5 - side * w, p, col, 2.0)
				draw_line(p - d * 1.5, p + d * 2.6, col, 2.0)
