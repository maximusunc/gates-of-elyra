extends WorldKitDirector
## LINGERLONG's own director: LIVING THERE (docs/worlds/lingerlong.md), the place that waited for everyone who ran
## late. The one world-kit piece here is the daily finds (the saved seat, the birthday cake), switched on from the
## spec. The rest is Lingerlong's own, from the spec's `lingerlong` block and the pure LingerAlmanac (scripts/world,
## tested):
##
##   * THE FOUNTAIN RISES FOR COMPANY (`fountain`): who is drawn seated on the bench ring round the fountain (you,
##     and friends by where they sit, so nothing is sent) makes company; the jets stand taller with it, so friends
##     sitting round the fountain together make it rise, and it settles slowly after they go.
##   * WAVING BACK (`wave`): a wave from anyone in the plaza within a few seconds of yours (either way round) is
##     waving back. A line says so, and your companion looks toward whoever it was.
##   * SOMEBODY'S BIRTHDAY (`birthday`): on the birthday cake's day (its daily-find rule, so the server agrees, about
##     one day in eight, never announced) the plaza is decorated: a cake on a little table by the plaque, balloons tied
##     at the fountain benches, bunting across the promenade. Your companion decides it's its party.
##   * THE BAR (`bar`, lingerlong_bar.gd): the bartender pours the lounge's own drinks; sit anywhere and sip.
##   * LETTING THE AFTERNOON GO (`sunset`): sit at the pool's edge a while and, on your screen only, the plaza lets
##     the evening come (PlazaGround.hold_evening: the sky goes rose and violet, stars come out, the sun reddens) and
##     the view drifts out toward the edge of the world. Get up and it holds a little, then the afternoon comes back.
##     Timing is the shared DeepNight's, fed "sat at the pool's edge" instead of "in a hammock".
##
## Cost: a timer per frame, real work every STEP s (the friends drawn seated, a few float ops for the fountain). The sunset steps a
## DeepNight (a few float ops) and touches the ground and the camera only while they're changing. The decorations
## exist only on a birthday; the balloons sway in a shader and the bunting is drawn once.

const STEP := 0.25
const DAY_CHECK := 30.0
const LOOK_GAP := 24.0             # s between the companion's glances at the balloons, on a birthday
const COMPANION_LINE_DELAY := 4.0
const BALLOON := "res://assets/sprites/ll_balloon@2x.png"
const CAKE_TABLE := "res://assets/sprites/ll_cake_table@2x.png"
const BALLOON_SHADER := "res://assets/ll_balloon.gdshader"

## Said once a session each (the birthday's first line, the first evening at the pool).
static var _said: Dictionary = {}

var _cfg: Dictionary = {}
var _clock := 0.0
var _acc := 0.0
var _day_acc := 0.0
var _later_in := -1.0
var _later := ""

# the fountain
var _fountain: Dictionary = {}
var _swell_k := 1.3
var _ring: Dictionary = {}         # seat index -> true, the benches round the fountain
var _company := 0.0
var _was_at_ring := false
var _sitters := 0

# waving
var _window := 8.0
var _gap := 20.0
var _mine := -INF
var _theirs := -INF
var _their_by := ""
var _last_line := -INF

# the birthday
var _bday: Dictionary = {}
var _bday_rule: Dictionary = {}
var _bday_n := 0
var _birthday := false
var _party: Array = []             # the nodes put up for it
var _balloon_at: Array = []        # Vector2 where each balloon is tied
var _look_acc := 0.0

# the sunset
var _sunset: Dictionary = {}
var _sunset_seats: Dictionary = {}  # seat index -> true
var _night: DeepNight
var _level := 0.0
var _view := 0.0
var _holding := false
var _evenings := 0
var _companion_in := -1.0

# the bar (lingerlong_bar.gd): the bartender's drinks
var bar: LingerlongBar = null


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	bar = LingerlongBar.new()
	bar.name = "LingerlongBar"
	add_child(bar)
	Net.gestured.connect(_on_gestured)
	# our own gestures come from the gesture bar the hangout listens to (only the hangout holds it)
	var bar: Variant = k.hangout.get("_bar") if k.hangout != null else null
	if bar is Object and (bar as Object).has_signal("gestured"):
		(bar as Object).connect("gestured", _on_my_gesture)


func configure(data: Dictionary) -> void:
	_cfg = data.get("lingerlong", {}) if data.get("lingerlong", {}) is Dictionary else {}
	if _cfg.is_empty():
		return
	_fountain = _cfg.get("fountain", {})
	_swell_k = float(_fountain.get("swell", 1.3))
	var wave: Dictionary = _cfg.get("wave", {})
	_window = float(wave.get("window", 8.0))
	_gap = float(wave.get("gap", 20.0))
	_ring = {}
	var prefix := String(_fountain.get("seat_prefix", "fountain_bench_"))
	if PlayerView.seats != null:
		for i in PlayerView.seats.size():
			if String(PlayerView.seats.seat(i).get("id", "")).begins_with(prefix):
				_ring[i] = true
	_setup_light()
	bar.setup(kit, _cfg.get("bar", {}))
	_setup_birthday(data)
	_setup_sunset()
	_day_acc = DAY_CHECK


func update(delta: float) -> void:
	if delta <= 0.0 or _cfg.is_empty():
		return
	bar.update(delta)
	_clock += delta
	if _later_in >= 0.0:
		_later_in -= delta
		if _later_in < 0.0:
			kit.hint(_later)
	_acc += delta
	if _acc >= STEP:
		_step_fountain(_acc)
		_step_birthday(_acc)
		_acc = 0.0
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		set_birthday(LingerAlmanac.is_birthday(kit.today(), _bday_rule, _bday_n))
	_update_sunset(delta)


func on_entry(entry: Dictionary) -> bool:
	return bar != null and bar.on_entry(entry)


func place_action() -> Dictionary:
	return bar.place_action() if bar != null and bar.kit != null else {}


func place_use() -> void:
	if bar != null:
		bar.place_use()


## A line said once a session (by key).
func _say_once(key: String, text: String) -> void:
	if text == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(text)


func _say_later(text: String, delay: float) -> void:
	if text == "":
		return
	_later = text
	_later_in = delay


# ------------------------------------------------------------------------------------ the fountain's company
## How many are sitting round the fountain (us and friends drawn seated on the ring), and the company they make (tests).
func sitters() -> int:
	return _sitters


func company() -> float:
	return _company


func _step_fountain(dt: float) -> void:
	if _ring.is_empty() or kit.player == null:
		return
	var me := kit.player.is_sitting() and _ring.has(kit.player.seat_index())
	var n := 1 if me else 0
	if kit.presence != null and kit.presence.has_method("remote_seated"):
		for s in kit.presence.remote_seated():
			if _ring.has(int(s["seat"])):
				n += 1
	var lines: Dictionary = _fountain.get("lines", {})
	if me and not _was_at_ring:
		_say_once("fountain_sit", String(lines.get("sit", "")))
	elif me and n > 1 and _sitters <= 1:
		_say_once("fountain_company", String(lines.get("company", "")))
	_was_at_ring = me
	_sitters = n
	var target := LingerAlmanac.company_for(n, float(_fountain.get("per_sitter", 0.25)))
	_company = LingerAlmanac.ease_company(_company, target, dt, float(_fountain.get("rise", 5.0)), float(_fountain.get("fall", 50.0)))
	var fountain: Variant = kit.host.fountain_view() if kit.host != null and kit.host.has_method("fountain_view") else null
	if not fountain is FountainView or _company <= 0.0:
		return
	var want := LingerAlmanac.swell_for(_company, _swell_k)
	var now := (fountain as FountainView).swelling()
	if want > now + 0.01:
		(fountain as FountainView).swell(want - now)


# ------------------------------------------------------------------------------------------------- waving back
func _on_my_gesture(kind: String) -> void:
	if kind != "wave":
		return
	_mine = _clock
	if LingerAlmanac.waved_back(_theirs, _mine, _window):
		_answered(String((_cfg.get("wave", {}) as Dictionary).get("lines", {}).get("you_back", "")))


func _on_gestured(by: String, kind: String) -> void:
	if kind != "wave" or _cfg.is_empty():
		return
	_theirs = _clock
	_their_by = by
	if LingerAlmanac.waved_back(_mine, _theirs, _window):
		_answered(String((_cfg.get("wave", {}) as Dictionary).get("lines", {}).get("back", "")))


## How many times a wave has been answered this visit (tests).
var answered := 0


func _answered(line: String) -> void:
	if _clock - _last_line < _gap:
		return
	_last_line = _clock
	answered += 1
	kit.hint(line)
	var who: Variant = kit.presence.peer_avatar(_their_by) if kit.presence != null and _their_by != "" else null
	if who is Node2D and kit.companion.is_met():
		kit.companion.glance_toward((who as Node2D).position + Vector2(0, -14))


# ---------------------------------------------------------------------------------------- somebody's birthday
## THE LOUNGE'S LIGHT: a soft halo over every candle, lamp and sconce (the floor's pools are baked into the ground's
## light map), and the string lights over the night terrace. Each is one node drawn once; the halos breathe through
## the node's modulate, so nothing is redrawn.
var _light: Node2D = null


func _setup_light() -> void:
	var glows: Array = _cfg.get("glows", [])
	var strings: Dictionary = _cfg.get("strings", {})
	if glows.is_empty() and strings.is_empty():
		return
	var wires := LLStrings.new()
	wires.name = "LLStrings"
	var bulbs: Array = wires.setup(strings)
	var light := LLGlows.new()
	light.name = "LLGlows"
	light.setup(glows + bulbs)
	for n in [wires, light]:
		kit.host.add_child(n)
		kit.host.move_child(n, kit.scenery.get_index() + 1)
	_light = light


func _setup_birthday(data: Dictionary) -> void:
	_bday = _cfg.get("birthday", {})
	var key := String(_bday.get("find", ""))
	for f in (data.get("hangout", {}) as Dictionary).get("daily_finds", []):
		if f is Dictionary and String(f.get("key", "")) == key:
			_bday_rule = f.get("rule", {})
			_bday_n = (f.get("spots", []) as Array).size()


## Whether today is somebody's birthday here (tests).
func birthday() -> bool:
	return _birthday


func party_nodes() -> Array:
	return _party


## Put the decorations up (or take them down): the day's rule decides; a test may force it.
func set_birthday(on: bool) -> void:
	if on == _birthday:
		return
	_birthday = on
	for n in _party:
		if is_instance_valid(n):
			if (n as Node).get_parent() != null:
				(n as Node).get_parent().remove_child(n)   # out of the tree now, so a new decoration can take its name
			(n as Node).queue_free()
	_party.clear()
	_balloon_at.clear()
	if on:
		_decorate()


func _decorate() -> void:
	var tints: Array = _bday.get("tints", [[1, 1, 1]])
	var tex: Texture2D = load(BALLOON) if ResourceLoader.exists(BALLOON) else null
	var mat: ShaderMaterial = null
	if ResourceLoader.exists(BALLOON_SHADER):
		mat = ShaderMaterial.new()
		mat.shader = load(BALLOON_SHADER)
	if tex != null:
		for b in _bday.get("balloons", []):
			if not b is Array or (b as Array).size() < 2:
				continue
			var sp := Sprite2D.new()
			sp.name = "LLBalloon%d" % _party.size()
			sp.texture = tex
			sp.centered = false
			sp.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())
			sp.scale = Vector2(0.5, 0.5)
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			sp.position = Vector2(float(b[0]), float(b[1]))
			var tint: Variant = tints[int(b[2]) % tints.size()] if (b as Array).size() > 2 and not tints.is_empty() else [1, 1, 1]
			sp.modulate = WorldData.to_color(tint)
			sp.material = mat
			kit.scenery.add_child(sp)
			_party.append(sp)
			_balloon_at.append(sp.position)
	var table_tex: Texture2D = load(CAKE_TABLE) if ResourceLoader.exists(CAKE_TABLE) else null
	if table_tex != null and _bday.has("table"):
		var t := Sprite2D.new()
		t.name = "LLCakeTable"
		t.texture = table_tex
		t.centered = false
		t.offset = Vector2(-table_tex.get_width() * 0.5, -table_tex.get_height() + 16.0)   # its foot, 8 world px up
		t.scale = Vector2(0.5, 0.5)
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		t.position = WorldData.to_vec2(_bday["table"])
		kit.scenery.add_child(t)
		_party.append(t)
	if not (_bday.get("bunting", []) as Array).is_empty():
		var bunting := LLBunting.new()
		bunting.name = "LLBunting"
		bunting.setup(_bday)
		kit.host.add_child(bunting)
		kit.host.move_child(bunting, kit.scenery.get_index() + 1)
		_party.append(bunting)


func _step_birthday(dt: float) -> void:
	if not _birthday or kit.player == null:
		return
	var near := WorldData.to_vec2(_bday.get("near", [0, 0]))
	var inside := kit.player.position.distance_to(near) < float(_bday.get("near_radius", 600.0))
	if not inside:
		return
	var lines: Dictionary = _bday.get("lines", {})
	var said_key := "birthday:%d" % kit.today()
	if not _said.has(said_key):
		_said[said_key] = true
		kit.hint(String(lines.get("first", "")))
		if kit.companion.is_met():
			kit.companion.delight_at(kit.companion.position + Vector2(8, -4))
		_say_later(String(lines.get("companion", "")), COMPANION_LINE_DELAY)
	_look_acc += dt
	if _look_acc >= LOOK_GAP and not _balloon_at.is_empty() and kit.companion.is_met():
		_look_acc = 0.0
		var best: Vector2 = _balloon_at[0]
		for p in _balloon_at:
			if (p as Vector2).distance_squared_to(kit.companion.position) < best.distance_squared_to(kit.companion.position):
				best = p
		if best.distance_to(kit.companion.position) < 260.0:
			kit.companion.glance_toward(best + Vector2(0, -40))


# --------------------------------------------------------------------------------- letting the afternoon go
func _setup_sunset() -> void:
	_sunset = _cfg.get("sunset", {})
	_night = DeepNight.from_spec({ "lie_seconds": _sunset.get("sit_seconds", 5.0), "fade_in": _sunset.get("fade_in", 9.0),
		"linger": _sunset.get("linger", 25.0), "fade_out": _sunset.get("fade_out", 14.0) })
	_sunset_seats = {}
	if PlayerView.seats != null:
		for id in _sunset.get("seats", []):
			var i := PlayerView.seats.index_of(String(id))
			if i >= 0:
				_sunset_seats[i] = true


## Whether we're sitting at the pool's edge (sat there with Use, or drawn sitting because we stopped on its anchor).
func at_pool_edge() -> bool:
	return not _sunset_seats.is_empty() and kit.player != null and _sunset_seats.has(kit.player.seat_index())


## How far our own evening has come (0 afternoon .. 1 evening), and how far the view has drifted out (tests).
func evening() -> float:
	return _level


func view() -> float:
	return _view


func _update_sunset(delta: float) -> void:
	if _night == null or _sunset_seats.is_empty():
		return
	var sat := at_pool_edge()
	var lv := _night.step(sat, delta)
	if not is_equal_approx(lv, _level) or (lv == 0.0 and _level != 0.0):
		var was := _level
		_level = lv
		var lines: Dictionary = _sunset.get("lines", {})
		if was == 0.0 and lv > 0.0:
			_evenings += 1
			kit.hint(String(lines.get("evening" if _evenings == 1 else "again", "")))
			_companion_in = COMPANION_LINE_DELAY if _evenings == 1 else -1.0
		elif lv == 0.0 and was > 0.0 and not sat:
			kit.hint(String(lines.get("back", "")))
		var ground: Variant = kit.world_art.plaza_ground() if kit.world_art != null else null
		if ground is PlazaGround:
			(ground as PlazaGround).hold_evening(lv)
	if _companion_in >= 0.0:
		_companion_in -= delta
		if _companion_in < 0.0 and sat:
			kit.hint(String((_sunset.get("lines", {}) as Dictionary).get("companion", "")))
			if kit.companion.is_met():
				kit.companion.glance_toward(kit.player.position + Vector2(0, -400))
	# the view drifts out over the pool toward the edge while you sit there in the evening, and home when you get up
	var nv := LingerAlmanac.ease_view(_view, sat and _level > 0.0, delta, float(_sunset.get("ease", 1.4)))
	if nv == _view and not (_holding and nv > 0.0):
		return
	_view = nv
	var cam: Variant = kit.host.get("_camera") if kit.host != null else null
	if not cam is CameraRig:
		return
	if _view > 0.0:
		var v := LingerAlmanac.view_at(kit.player.position, WorldData.to_vec2(_sunset.get("look", [260, -250])),
			float(_sunset.get("zoom", 0.86)), _view)
		(cam as CameraRig).hold_view(v["center"], float(v["zoom"]))
		_holding = true
	elif _holding:
		(cam as CameraRig).end_hold()
		_holding = false


## Soft additive halos (candles, lamps, sconces, the string lights' bulbs), unshaded so the room's dim tint doesn't
## swallow them: [x, y, radius, alpha, colour] each. One draw call's worth, drawn once; a slow breath in its alpha.
class LLGlows extends Node2D:
	var _items: Array = []
	var _t := 0.0
	static var _tex: Texture2D = null

	func setup(items: Array) -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = m
		z_as_relative = false
		z_index = 4
		_items = items
		if _tex == null:
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 1))
			g.set_color(1, Color(1, 1, 1, 0))
			g.add_point(0.35, Color(1, 1, 1, 0.45))
			var gt := GradientTexture2D.new()
			gt.gradient = g
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			gt.width = 64
			gt.height = 64
			_tex = gt
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		modulate.a = 0.9 + 0.06 * sin(_t * 2.3) + 0.04 * sin(_t * 5.1)

	func _draw() -> void:
		for it in _items:
			if not it is Array or (it as Array).size() < 5:
				continue
			var r := float(it[2])
			var c := WorldData.to_color(it[4])
			c.a = float(it[3])
			draw_texture_rect(_tex, Rect2(float(it[0]) - r, float(it[1]) - r, r * 2.0, r * 2.0), false, c)


## The night terrace's string lights: wires sagging from the lounge's wall out to posts by the water, a bulb every
## so often. Drawn once. Returns the bulbs as glows ([x, y, r, alpha, colour]) for LLGlows.
class LLStrings extends Node2D:
	var _wires: Array = []
	var _bulbs: Array = []

	func setup(cfg: Dictionary) -> Array:
		z_as_relative = false
		z_index = 4
		var sag := float(cfg.get("sag", 18.0))
		var spacing := float(cfg.get("spacing", 22.0))
		var colors: Array = cfg.get("colors", [[1.0, 0.85, 0.6]])
		var glows: Array = []
		var k := 0
		for ln in cfg.get("lines", []):
			if not ln is Array or (ln as Array).size() < 2:
				continue
			var a := Vector2(float(ln[0][0]), float(ln[0][1]) - float(ln[0][2]))
			var b := Vector2(float(ln[1][0]), float(ln[1][1]) - float(ln[1][2]))
			var pts := LingerAlmanac.bunting(a, b, sag, spacing)
			_wires.append(PackedVector2Array(pts))
			for i in range(1, pts.size() - 1):
				var c: Array = colors[k % colors.size()]
				k += 1
				_bulbs.append([pts[i], WorldData.to_color(c)])
				glows.append([pts[i].x, pts[i].y + 2.0, 9.0, 0.55, c])
		queue_redraw()
		return glows

	func _draw() -> void:
		for w in _wires:
			draw_polyline(w, Color(0.10, 0.08, 0.12, 0.8), 1.0, true)
		for b in _bulbs:
			var p: Vector2 = b[0]
			draw_circle(p + Vector2(0, 2), 1.8, b[1], true, -1.0, true)


## The birthday's bunting, strung across the promenade: drawn once (strings and little pastel flags), over everyone
## walking under it.
class LLBunting extends Node2D:
	var _strings: Array = []       # [[Vector2 ...]]
	var _flags: Array = []

	func setup(cfg: Dictionary) -> void:
		var h := float(cfg.get("bunting_height", 64.0))
		var sag := float(cfg.get("sag", 16.0))
		var spacing := float(cfg.get("flag_spacing", 14.0))
		for s in cfg.get("bunting", []):
			if not s is Array or (s as Array).size() < 2:
				continue
			var a := WorldData.to_vec2(s[0]) - Vector2(0, h)
			var b := WorldData.to_vec2(s[1]) - Vector2(0, h)
			_strings.append(LingerAlmanac.bunting(a, b, sag, spacing))
		for c in cfg.get("flags", [[1, 0.7, 0.8]]):
			_flags.append(WorldData.to_color(c))
		queue_redraw()

	func _draw() -> void:
		var line := Color(0.62, 0.50, 0.66, 0.85)
		for pts in _strings:
			var arr := PackedVector2Array(pts)
			draw_polyline(arr, line, 1.0, true)
			for i in range(1, arr.size() - 1):
				var p := arr[i]
				var c: Color = _flags[i % _flags.size()] if not _flags.is_empty() else Color.WHITE
				draw_colored_polygon(PackedVector2Array([p + Vector2(-3.5, 0), p + Vector2(3.5, 0), p + Vector2(0, 8)]), c)
				draw_line(p + Vector2(-3.5, 0), p + Vector2(0, 8), c.darkened(0.12), 1.0, true)
