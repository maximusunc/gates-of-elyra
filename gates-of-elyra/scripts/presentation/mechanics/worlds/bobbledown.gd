extends WorldKitDirector
## BOBBLEDOWN's own director (docs/worlds/bobbledown.md; docs/world-kit.md, "Your own world director"): the parts of
## living in the round world that the kit's shared pieces don't already do. Everything else (the Warmbreath and its
## cushions, the bubble-lamps, the Breathing Bed, the pickups, the stray breath and the rock sugar) is the kit's, from
## the spec. This composes, from the spec's `bobbledown` block:
##
##   * THE LULLABY, OUT LOUD: every chime-bubble (the secret's seven, out in the world) and every note-bubble on the
##     Lullaby Stand plays its note of the Burbler's lullaby when it flares, for everyone (a flare is already relayed to
##     the whole world by the server, so nothing new is sent). A tap or an examine on a note-bubble rings it. Played
##     through, top to bottom (LullabyListener: anyone's notes count), the Warmbreath lets go one big slow bubble, off
##     toward the Fizzwell, and your companion is delighted.
##   * SUGAR RAIN: on an odd UTC day, never announced (the rock-sugar find's DayClock rule, so the server agrees), sugar
##     falls over the whole world, the gumdrops stand a touch taller, and your companion looks up now and then.
##   * BUBBLE-GAZING: lie on a dreaming pillow in the Pillow Dunes, and after a few seconds the Fizzwell's bubbles drift
##     over you, each with a faint picture of what it will become, now and then your own companion (BubbleGaze). Only on
##     your screen.
##
## Cost: per frame, a handful of float reads (the notes' flare values, to hear a flare from anyone) and a timer. The
## drawing (BobbleFx) runs only while it has something to draw (sugar on screen, a bubble drifting), at 20 fps.

const STEP := 0.25
const DAY_CHECK := 30.0
const HEAR := 0.05                 # a flare value jumping up by this much is a new ring
const STAND_NEAR := 340.0          # within this of the stand, you see the lullaby's bubble and read its line
const SUGAR_LOOK := 26.0           # s between the companion's glances up at the sugar

## Said once a session each (a sugar day's first line, the first gaze).
static var _said: Dictionary = {}

var _cfg: Dictionary = {}
var _streams: Array = []           # AudioStream per note
var _note_db := -12.0
var _rings: Array = []             # [{ id, note, stand: bool, pos: Vector2, ri: int, last: float, player }]
var _listener: LullabyListener = null
var _stand_line := ""
var _warm_at := Vector2.ZERO
var _clock := 0.0
var _acc := 0.0
var _day_acc := 0.0

var _sugar_rule: Dictionary = {}
var _sugar_n := 0
var _sugar := false
var _sugar_look := 0.0
var _gumdrops: Array = []
var _grow := 1.08

var _gaze: BubbleGaze = null
var _gaze_seats: Dictionary = {}
var _lying := false
var _gaze_look := 0.0
var _pictures: Array = []          # [{ tex, rect }]

var _fx: BobbleFx = null
var _rng := RandomNumberGenerator.new()


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()


func configure(data: Dictionary) -> void:
	_cfg = data.get("bobbledown", {}) if data.get("bobbledown", {}) is Dictionary else {}
	if _cfg.is_empty():
		return
	_fx = BobbleFx.new()
	_fx.name = "BobbleFx"
	kit.host.add_child(_fx)
	kit.host.move_child(_fx, kit.scenery.get_index() + 1)
	_setup_notes(data)
	_setup_sugar(data)
	_setup_gaze()
	_day_acc = DAY_CHECK


# ── the lullaby ─────────────────────────────────────────────────────────────────────────────────────

func _setup_notes(data: Dictionary) -> void:
	_note_db = float(_cfg.get("note_db", -12.0))
	for path in _cfg.get("notes", []):
		_streams.append(load(String(path)) if ResourceLoader.exists(String(path)) else null)
	var stand: Dictionary = _cfg.get("stand", {})
	var stand_ids: Array = stand.get("notes", [])
	var chimes: Dictionary = _cfg.get("chimes", {})
	for e in kit.interactables:
		var id := String(e.get("id", ""))
		var note := -1
		var on_stand := stand_ids.has(id)
		if on_stand:
			note = stand_ids.find(id)
		elif chimes.has(id):
			note = int(chimes[id])
		if note < 0 or note >= _streams.size():
			continue
		var p := AudioStreamPlayer2D.new()
		p.name = "Note_%s" % id
		p.stream = _streams[note]
		p.position = e["pos"]
		p.max_distance = 720.0
		p.bus = &"Master"
		_fx.add_child(p)
		if on_stand:
			e["bd_note"] = note
		_rings.append({ "id": id, "note": note, "stand": on_stand, "pos": e["pos"], "ri": int(e.get("render_index", -1)),
			"last": 0.0, "player": p })
	_listener = LullabyListener.new(stand.get("lullaby", []), float(stand.get("gap", 12.0)))
	_stand_line = String(stand.get("line", ""))
	var fire: Dictionary = (data.get("hangout", {}) as Dictionary).get("fire", {})
	_warm_at = WorldData.to_vec2(fire.get("center", [0, 0]))


## A tap or an examine on a note-bubble rings it: the flare (relayed to everyone, so they hear it too) does the rest.
func on_entry(entry: Dictionary) -> bool:
	if not entry.has("bd_note"):
		return false
	var ri := int(entry.get("render_index", -1))
	kit.world_art.flare_interactable(ri)
	send_flare.call(String(entry["id"]))
	kit.companion.notify_interaction(entry["pos"], String(entry["id"]), entry.get("tags", []))
	return true


## How a flare is sent (a smoke test swaps in its own).
var send_flare: Callable = func(id: String) -> void: Net.send_flare(id)


## Any of the notes' lights flaring just now (anyone's ring, here or relayed): play it, and listen for the lullaby.
func _hear_rings() -> void:
	var arts: Array = kit.world_art._interactables
	for r in _rings:
		var ri := int(r["ri"])
		if ri < 0 or ri >= arts.size():
			continue
		var f := float((arts[ri] as Dictionary).get("flare", 0.0))
		if f > float(r["last"]) + HEAR:
			_rang(r)
		r["last"] = f


func _rang(r: Dictionary) -> void:
	var p: AudioStreamPlayer2D = r["player"]
	if p.stream != null:
		p.volume_db = _note_db + Music.sound_offset_db()
		p.stop()
		p.play()
	if kit.companion.is_met() and kit.companion.position.distance_to(r["pos"]) < 220.0:
		kit.companion.glance_toward(r["pos"] + Vector2(0, -16))
	if bool(r["stand"]) and _listener != null and _listener.hear(int(r["note"]), _clock):
		_sung()


## The lullaby has just been played through: every note-bubble flares together, and the Warmbreath lets go one big
## slow bubble toward the Fizzwell. Seen by whoever is near the stand (everyone there heard the same notes).
func _sung() -> void:
	sung_count += 1
	if kit.player.position.distance_to(_warm_at) > STAND_NEAR:
		return
	for r in _rings:
		if bool(r["stand"]):
			kit.world_art.flare_interactable(int(r["ri"]))
			r["last"] = 1.0   # that flare is ours: not a ring
	_fx.big_bubble(_warm_at + Vector2(0, -22))
	kit.hint(_stand_line)
	if kit.companion.is_met():
		kit.companion.delight_at(_warm_at + Vector2(0, -40))


## Times the lullaby was played through this visit (tests).
var sung_count := 0


# ── sugar rain ──────────────────────────────────────────────────────────────────────────────────────

func _setup_sugar(data: Dictionary) -> void:
	var sr: Dictionary = _cfg.get("sugar_rain", {})
	var key := String(sr.get("find", ""))
	_grow = float(sr.get("gumdrop_grow", 1.08))
	for f in (data.get("hangout", {}) as Dictionary).get("daily_finds", []):
		if f is Dictionary and String(f.get("key", "")) == key:
			_sugar_rule = f.get("rule", {})
			_sugar_n = (f.get("spots", []) as Array).size()
	for c in kit.scenery.get_children():
		if c is TreeView and (c as TreeView).tex != null and (c as TreeView).tex.resource_path.contains("bd_gumdrop"):
			_gumdrops.append(c)


## Whether today is a sugar-rain day: the same rule as the rock-sugar find, so the server and every screen agree.
func sugar_today(day: int) -> bool:
	return _sugar_n > 0 and not DayClock.pick(day, _sugar_n, _sugar_rule).is_empty()


func _check_day() -> void:
	_day_acc = 0.0
	set_sugar(sugar_today(kit.today()))


## Sugar rain on or off (on a day's turn, or a test).
func set_sugar(on: bool) -> void:
	if on == _sugar and (_fx == null or _fx.sugar == on):
		return
	_sugar = on
	for g in _gumdrops:
		if is_instance_valid(g):
			(g as Node2D).scale = Vector2(1.0 + (_grow - 1.0) * 0.5, _grow) if on else Vector2.ONE
	if _fx != null:
		_fx.sugar = on
		_fx.queue_redraw()
	_sugar_look = SUGAR_LOOK * 0.4
	if on and not _said.has("sugar:%d" % kit.today()):
		_said["sugar:%d" % kit.today()] = true
		kit.hint(String((_cfg.get("sugar_rain", {}) as Dictionary).get("line", "")))


func is_sugar() -> bool:
	return _sugar


# ── bubble-gazing ───────────────────────────────────────────────────────────────────────────────────

func _setup_gaze() -> void:
	var g: Dictionary = _cfg.get("gaze", {})
	for s in g.get("seats", []):
		_gaze_seats[String(s)] = true
	if _gaze_seats.is_empty():
		return
	_gaze = BubbleGaze.new(g)
	# What the bubbles dream of: Bobbledown's own growths and creatures (their front, resting frame).
	for path in ["bd_gumdrop_cherry@2x", "bd_lolli_rose@2x", "bd_puff_mint_canopy@2x", "bd_bubble_stalk_sky@2x", "bd_gumdrop_grape@2x"]:
		var tex := _tex("res://assets/sprites/%s.png" % path)
		if tex != null:
			_pictures.append({ "tex": tex, "rect": Rect2(Vector2.ZERO, tex.get_size()) })
	for sp in ["bobbling_0", "puffkin_1", "wobbler_1", "rollypoll_0", "bubblefin_2"]:
		var tex := _tex("res://assets/pals/%s@2x.png" % sp)
		if tex != null:
			_pictures.append({ "tex": tex, "rect": Rect2(0, 0, 64, 64) })


func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _on_pillow() -> bool:
	if not kit.player.is_sitting() or kit.seats == null or not kit.seats.active():
		return false
	var i: int = kit.player.seat_index()
	var logic: SeatLogic = kit.seats.ensure_seats()
	return i >= 0 and i < logic.size() and _gaze_seats.has(String(logic.seat(i)["id"]))


## The companion's own animal, as a picture (its front, resting frame), or {}.
func _companion_picture() -> Dictionary:
	var info := PalView.sheet_info(kit.companion.current_form_species(), 0)
	if info.is_empty():
		return {}
	var fr: Array = (info["sheet"] as Dictionary).get("frame", [32, 32])
	return { "tex": info["tex"], "rect": Rect2(0, 0, float(fr[0]), float(fr[1])) }


func _step_gaze(delta: float) -> void:
	if _gaze == null:
		return
	if not _lying and _gaze.level <= 0.0:
		return
	var level := _gaze.step(_lying, delta)
	_fx.gaze_level = level
	if _gaze.spawn_due(delta, _fx.gaze_count()):
		var n := _gaze.count()
		var k := BubbleGaze.picture(n, _pictures.size())
		var pic: Dictionary = _companion_picture() if k == BubbleGaze.COMPANION else _pictures[k]
		_fx.gaze_bubble(_view_center(), pic)
		if n == 1 and not _said.has("gaze"):
			_said["gaze"] = true
			kit.hint(String((_cfg.get("gaze", {}) as Dictionary).get("line", "")))
	_gaze_look -= delta
	if _gaze_look <= 0.0 and level > 0.5 and kit.companion.is_met():
		_gaze_look = 7.0
		var b := _fx.a_bubble()
		if b != Vector2.INF:
			kit.companion.glance_toward(b)


## Bubble-gazing's strength right now, 0..1 (tests).
func gaze_level() -> float:
	return _gaze.level if _gaze != null else 0.0


# ── every frame ─────────────────────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	if _cfg.is_empty():
		return
	_clock += delta
	if not _rings.is_empty():
		_hear_rings()
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_check_day()
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_lying = _gaze != null and _on_pillow()
	_step_gaze(delta)
	if _sugar:
		_sugar_look -= delta
		if _sugar_look <= 0.0:
			_sugar_look = SUGAR_LOOK
			if kit.companion.is_met() and not kit.player.is_sitting():
				kit.companion.glance_toward(kit.companion.position + Vector2(_rng.randf_range(-20.0, 20.0), -90.0))
	if _fx.busy():
		_fx.tick(delta, _view_center())


## Where the camera looks (the player, in a headless run).
func _view_center() -> Vector2:
	var cam := kit.host.get_viewport().get_camera_2d() if kit.host.is_inside_tree() else null
	return cam.get_screen_center_position() if cam != null else kit.player.position


## BOBBLEDOWN's small moving things, drawn in the world just above the scenery: sugar falling, the gazing bubbles, the
## lullaby's big bubble. Only ticks and redraws while one of them is there.
class BobbleFx extends Node2D:
	const FPS := 20.0
	const BOX := Vector2(760, 460)    # sugar falls in a box this size round the view, wrapping, anchored to the world
	const FLAKES := 70
	const SUGAR := [Color(1, 1, 1), Color(1.0, 0.8, 0.9), Color(0.78, 0.9, 1.0), Color(1.0, 0.95, 0.7), Color(0.86, 0.8, 1.0)]

	var sugar := false
	var gaze_level := 0.0
	var _flakes: Array = []           # [{ p: Vector2 (box space), v, c, ph }]
	var _bubbles: Array = []          # gazing: [{ p, v, r, pic, age, ph }]
	var _big: Dictionary = {}         # the lullaby's bubble: { p, age }
	var _pops: Array = []             # [{ p, age }] little bubbles after the big one pops
	var _center := Vector2.ZERO
	var _time := 0.0
	var _since := 0.0
	var _bubble_tex: Texture2D = null
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		_rng.randomize()
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var path := "res://assets/sprites/bd_gaze_bubble.png"
		_bubble_tex = load(path) if ResourceLoader.exists(path) else null
		for i in FLAKES:
			_flakes.append({ "p": Vector2(_rng.randf() * BOX.x, _rng.randf() * BOX.y), "v": _rng.randf_range(12.0, 24.0),
				"c": SUGAR[i % SUGAR.size()], "ph": _rng.randf() * TAU, "s": _rng.randf_range(0.7, 1.3) })

	func busy() -> bool:
		return sugar or not _bubbles.is_empty() or not _big.is_empty() or not _pops.is_empty()

	func gaze_count() -> int:
		return _bubbles.size()

	## A gazing bubble starts just below the view, holding `pic` ({ tex, rect }, or {} for an empty one).
	func gaze_bubble(center: Vector2, pic: Dictionary) -> void:
		_bubbles.append({ "p": center + Vector2(_rng.randf_range(-230.0, 230.0), 200.0), "v": _rng.randf_range(15.0, 22.0),
			"r": _rng.randf_range(15.0, 24.0), "pic": pic, "age": 0.0, "ph": _rng.randf() * TAU })

	## Where one of the gazing bubbles is (for the companion to look at), or INF.
	func a_bubble() -> Vector2:
		return _bubbles[_bubbles.size() - 1]["p"] if not _bubbles.is_empty() else Vector2.INF

	func big_bubble(at: Vector2) -> void:
		_big = { "p": at, "o": at, "age": 0.0 }

	func has_big_bubble() -> bool:
		return not _big.is_empty()

	func tick(delta: float, center: Vector2) -> void:
		_center = center
		_time += delta
		if sugar:
			for f in _flakes:
				var p: Vector2 = f["p"]
				p.y = fposmod(p.y + float(f["v"]) * delta, BOX.y)
				p.x = fposmod(p.x + sin(_time * 0.9 + float(f["ph"])) * 6.0 * delta, BOX.x)
				f["p"] = p
		var top := center.y - 220.0
		for b in _bubbles:
			b["age"] = float(b["age"]) + delta
			b["p"] = (b["p"] as Vector2) + Vector2(sin(_time * 0.7 + float(b["ph"])) * 5.0, -float(b["v"])) * delta
		_bubbles = _bubbles.filter(func(b: Dictionary) -> bool: return (b["p"] as Vector2).y + float(b["r"]) > top)
		if not _big.is_empty():
			_big["age"] = float(_big["age"]) + delta
			var a := float(_big["age"])
			_big["p"] = (_big["o"] as Vector2) + Vector2(sin(a * 0.6) * 10.0, -a * 13.0)
			if a > 13.0:
				for k in 10:
					_pops.append({ "p": (_big["p"] as Vector2), "d": Vector2.from_angle(TAU * k / 10.0) * _rng.randf_range(18.0, 34.0), "age": 0.0 })
				_big = {}
		for q in _pops:
			q["age"] = float(q["age"]) + delta
		_pops = _pops.filter(func(q: Dictionary) -> bool: return float(q["age"]) < 1.6)
		_since += delta
		if _since >= 1.0 / FPS:
			_since = 0.0
			queue_redraw()
		if not busy():
			queue_redraw()   # one last time, to clear

	func _draw() -> void:
		if sugar:
			var tl := _center - BOX * 0.5
			for f in _flakes:
				var p: Vector2 = tl + (f["p"] as Vector2)
				var tw := 0.55 + 0.45 * sin(_time * 3.0 + float(f["ph"]))
				var c: Color = f["c"]
				draw_circle(p, 0.9 * float(f["s"]), Color(c.r, c.g, c.b, 0.75 * tw + 0.2))
		for b in _bubbles:
			var a := clampf(float(b["age"]) / 1.5, 0.0, 1.0) * gaze_level
			_draw_bubble(b["p"], float(b["r"]), a, b["pic"])
		if not _big.is_empty():
			var age := float(_big["age"])
			var a := clampf(age / 1.2, 0.0, 1.0) * (1.0 - smoothstep(11.5, 13.0, age))
			_draw_bubble(_big["p"], 22.0 + age * 0.8, a, {})
		for q in _pops:
			var t := float(q["age"]) / 1.6
			_draw_bubble((q["p"] as Vector2) + (q["d"] as Vector2) * sqrt(t), 3.0 + 2.0 * t, 1.0 - t, {})

	func _draw_bubble(p: Vector2, r: float, a: float, pic: Dictionary) -> void:
		if a <= 0.01:
			return
		if not pic.is_empty() and pic.get("tex") != null:
			var rect: Rect2 = pic["rect"]
			var s := (r * 1.35) / maxf(rect.size.x, rect.size.y)
			var size := rect.size * s
			draw_texture_rect_region(pic["tex"], Rect2(p - size * 0.5 + Vector2(0, r * 0.08), size), rect, Color(1, 1, 1, 0.5 * a))
		if _bubble_tex != null:
			draw_texture_rect(_bubble_tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, 0.9 * a))
		else:
			draw_arc(p, r, 0.0, TAU, 32, Color(1, 1, 1, 0.6 * a), 1.0, true)
