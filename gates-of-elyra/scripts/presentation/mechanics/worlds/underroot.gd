extends WorldKitDirector
## UNDERROOT's own director (docs/worlds/underroot.md; the world kit's "Your own world director"). People who come down
## here leave light and company for whoever comes after. The kit already lays out the seats and gestures, the cairns on
## Cairn Row (its shared bed), the pebbles and the two daily finds from the spec. This adds what only a world in the dark
## needs, all from the spec's `ur_life` block (rules in the pure UrAlmanac):
##
##   * THE LANTERN ROOM: sit on a blanket round the cold lantern and you put your light down: your companion's own light
##     dims, and the glow-worms come out on the roots overhead (a shader quad over the dark), slowly, and sooner and more
##     of them the more people sit there. Worked out from who is drawn seated, so friends see them too, with nothing
##     sent. A hum in the room makes them swell (local or relayed). Your companion watches them;
##   * THE SMALL FOLK: one of the ten little doors at the dead ends is home today (UrAlmanac.today_door, the daily find's
##     rule): its round window is lit, a warm pocket in the dark you can see from a long way off, and your companion senses
##     it through the roots and turns to point (FollowGuide.notice, the same sense it has for the root-heart). The
##     seed-cake on the step is the kit's daily find;
##   * LAMPLIGHT NIGHTS, never announced: about one day in seven every window is lit (and each door has a thimble lantern
##     hung out, the kit's other daily find, on the same rule);
##   * CAIRNS: an open cairn (a glow-worm living on top) thins the dark round it, for everyone (the bed's stage is a pure
##     function of the clock); Use by a free flat stone says "Stack";
##   * WAY-MARKS: tap a mark scratched at a turning and your companion follows it for you, leading you to Cairn Row, the
##     Lantern Room or home to the Rootfall (FollowGuide again, the secret's own lead: waits for you, holds back if you
##     push ahead, a Call ends it, a Pet is enjoyed).
##
## Nothing here is sent; the rewards are the server's (Server.DailyFinds, Server.GardenBed).
##
## Cost: a 0.5 s timer for what is near (windows, cairns, the day); per frame a handful of pockets for the dark, the
## glow-worms' two uniforms while they show, the door sense's timer, and the lead while one runs.

const STEP := 0.5
const WINDOW_LIT := "res://assets/sprites/ur_window_lit@3x.png"
const DAY_CHECK := 30.0
const WORMS_NEAR := 700.0
const SENSE_CLOSE := 120.0
const MAX_POCKETS := 5

var _cfg: Dictionary = {}
var _veil: MistVeil = null
var _veil_wait := 0.0
var _orig_extra: Callable
var _pockets: Array = []
var _comp_r := -1.0               # the veil's own companion pocket, before we dimmed it

# the Lantern Room
var _room: Dictionary = {}
var _room_rect := Rect2()
var _room_seats: Dictionary = {}  # seat index -> true
var _sitters := 0
var _level := 0.0
var _swell := 0.0
var _worms: GlowWorms = null
var _time := 0.0
var _glance_in := 8.0
var _said: Dictionary = {}

# the small folk
var _doors: Array = []            # [{ pos, window, who }]
var _windows: Array = []          # WindowLight per door
var _folk_rule: Dictionary = {}
var _today := -1
var _lamplight := false
var _sense: FollowGuide = null
var _pointing := false
var _near_windows: Array = []
var _lamp_glance := 0.0
## Forced Lamplight for a playtest or a test: 1 on, 0 off, -1 the clock's own. `-- --ur-lamplight=on|off`.
var force_lamplight := -1

# cairns
var _garden: Node = null
var _cairns_near: Array = []

# way-marks and leads
var _marks: Dictionary = {}       # prop id -> destination key
var _dests: Dictionary = {}
var _lead: FollowGuide = null
var _lead_dest := ""
var _lead_light := 0.0
var _lead_target := 0.0
var _pet_pause := 0.0

var _day := -2147483648
var _acc := 0.0
var _day_acc := 0.0
var _rng := RandomNumberGenerator.new()


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--ur-lamplight="):
			force_lamplight = { "on": 1, "off": 0 }.get(String(a).get_slice("=", 1), -1)
	Net.gestured.connect(_on_gestured)


func configure(data: Dictionary) -> void:
	_cfg = data.get("ur_life", {})
	if _cfg.is_empty():
		return
	# the Lantern Room
	_room = _cfg.get("lantern_room", {})
	var r: Array = _room.get("rect", [0, 0, 0, 0])
	_room_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var seats: SeatLogic = kit.seats.ensure_seats() if kit.seats != null else null
	var prefix := String(_room.get("seat_prefix", "ur_lantern_seat_"))
	if seats != null:
		for i in seats.size():
			if String(seats.seat(i).get("id", "")).begins_with(prefix):
				_room_seats[i] = true
				kit.seats.quiet_seats[i] = true   # sitting here says the room's own line instead
	if kit.hangout != null and kit.hangout.get("_bar") != null:
		kit.hangout.get("_bar").gestured.connect(_on_local_gesture)
	# the small folk: each door, its window, the find's rule
	var win := WorldData.to_vec2(_cfg.get("window", [4, -11]))
	var tex: Texture2D = load(WINDOW_LIT) if ResourceLoader.exists(WINDOW_LIT) else null
	for d in _cfg.get("doors", []):
		var at := WorldData.to_vec2(d["pos"])
		_doors.append({ "pos": at, "window": at + win, "who": String(d.get("who", "")) })
		var w := WindowLight.new()
		w.name = "UrWindow_%d" % (_doors.size() - 1)
		w.position = at + win
		w.setup(tex)
		w.visible = false
		kit.scenery.add_child(w)
		_windows.append(w)
	for f in data.get("hangout", {}).get("daily_finds", []):
		if f is Dictionary and String(f.get("key", "")) == "small_folk":
			_folk_rule = f.get("rule", {})
	# way-marks: the bubble names what a tap does
	_marks = _cfg.get("marks", {})
	_dests = _cfg.get("dests", {})
	for e in kit.interactables:
		if _marks.has(String(e.get("id", ""))):
			e["prompt"] = "Follow"
	# cairns: the kit's bed (an open one isn't pressed anywhere here; its line is enough)
	_garden = kit.host.get("_garden_dir") if kit.host != null else null
	if _garden != null and _garden.has_method("active") and _garden.active():
		_garden.on_press = func(_bloom: Dictionary) -> void: pass
	else:
		_garden = null
	_refresh_day()


# ── for tests ────────────────────────────────────────────────────────────────────────────────────────────────────

func today_door() -> int:
	return _today


func lamplight() -> bool:
	return _lamplight


func set_lamplight(on: int) -> void:
	force_lamplight = on
	_day = -2147483648
	_refresh_day()


func window_lit(i: int) -> bool:
	return i >= 0 and i < _windows.size() and (_windows[i] as Node2D).visible


func pockets() -> Array:
	return _pockets


func sitters() -> int:
	return _sitters


func glow_level() -> float:
	return _level


func worms() -> GlowWorms:
	return _worms


func lead() -> FollowGuide:
	return _lead


func lead_dest() -> String:
	return _lead_dest


func look_round() -> void:
	_look_round()
	_build_pockets()


# ── per frame ────────────────────────────────────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	if _cfg.is_empty():
		return
	_time += delta
	_find_veil(delta)
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_refresh_day()
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_look_round()
	_update_room(delta)
	_update_sense(delta)
	_update_lead(delta)
	_build_pockets()


func _find_veil(delta: float) -> void:
	if _veil != null or _veil_wait > 3.0 or kit.host == null:
		return
	_veil_wait += delta
	var v := kit.host.get_node_or_null("MistVeil")
	if not (v is MistVeil):
		return
	_veil = v
	_orig_extra = _veil._extra
	_veil._extra = _extra_pockets
	_comp_r = _veil._companion_radius


func _extra_pockets() -> Array:
	var out: Array = _orig_extra.call() if _orig_extra.is_valid() else []
	out.append_array(_pockets)
	return out


func _look_round() -> void:
	var p := kit.player.position
	# who is sitting in the Lantern Room (us, and anyone drawn seated there)
	var n := 0
	if kit.player.is_sitting() and _room_seats.has(kit.player.seat_index()):
		n += 1
	if kit.presence != null:
		for s in kit.presence.remote_seated():
			if _room_seats.has(int(s["seat"])):
				n += 1
	_sitters = n
	# lit windows near enough to thin the dark round
	var wp: Dictionary = _cfg.get("window_pocket", {})
	var lit: Array = []
	for i in _doors.size():
		if window_lit(i):
			lit.append(_doors[i]["window"])
	var idx: Array = []
	for i in _doors.size():
		if window_lit(i):
			idx.append(i)
	_near_windows = []
	for k in UrAlmanac.nearest(lit, p, float(wp.get("within", 700.0)), 3):
		_near_windows.append(idx[k])
	if _lamplight and not _near_windows.is_empty():
		var w: Vector2 = _doors[_near_windows[0]]["window"]
		if w.distance_to(p) < 320.0:
			_say("lamplight", String((_cfg.get("door_lines", {}) as Dictionary).get("lamplight", "")))
			_lamp_glance -= STEP
			if _lamp_glance <= 0.0 and w.distance_to(p) < 220.0 and not kit.player.is_sitting():
				_lamp_glance = _rng.randf_range(14.0, 26.0)
				kit.companion.glance_toward(w)
	# open cairns near you
	_cairns_near = []
	if _garden != null:
		var g: NightGarden = _garden.garden()
		var cp: Dictionary = _cfg.get("cairn_pocket", {})
		var now := kit.now_ms()
		var open: Array = []
		for i in g.size():
			if g.stage(i, now) == NightGarden.OPEN:
				open.append(g.position_of(i))
		for k in UrAlmanac.nearest(open, p, float(cp.get("within", 520.0)), int(cp.get("max", 4))):
			_cairns_near.append(open[k])


func _build_pockets() -> void:
	_pockets = []
	if _lead_light > 0.02 and kit.companion != null:
		_pockets.append({ "pos": kit.companion.position + Vector2(0, -6),
			"radius": float((_cfg.get("lead", {}) as Dictionary).get("lead_light_radius", 120.0)) * _lead_light, "warm": 0.9 })
	var wp: Dictionary = _cfg.get("window_pocket", {})
	for i in _near_windows:
		_pockets.append({ "pos": _doors[i]["window"], "radius": float(wp.get("radius", 46.0)), "warm": float(wp.get("warm", 1.0)) })
	var cp: Dictionary = _cfg.get("cairn_pocket", {})
	for at in _cairns_near:
		_pockets.append({ "pos": (at as Vector2) + Vector2(0, -16), "radius": float(cp.get("radius", 44.0)), "warm": float(cp.get("warm", 0.35)),
			"color": WorldData.to_color(cp.get("color", [0.67, 1.0, 0.84])) })
	if _pockets.size() > MAX_POCKETS:
		_pockets.resize(MAX_POCKETS)


# ── the day: today's door, Lamplight ─────────────────────────────────────────────────────────────────────────────

func _refresh_day() -> void:
	var day := kit.today()
	if day == _day:
		return
	_day = day
	_lamplight = UrAlmanac.lamplight(day, _cfg.get("lamplight", {}))
	if force_lamplight >= 0:
		_lamplight = force_lamplight == 1
	_today = UrAlmanac.today_door(day, _doors.size(), _folk_rule)
	for i in _windows.size():
		(_windows[i] as Node2D).visible = _lamplight or i == _today
	_sense = FollowGuide.new(_doors[_today]["window"], _cfg.get("sense", {})) if _today >= 0 else null
	_said.erase("lamplight")


## Today's seed-cake still out there for us (not taken this session).
func _cake_out() -> bool:
	return _today >= 0 and not DailyFindDirector._had.has("%s:%s:%d" % ["underroot", "small_folk", _day])


# ── the Lantern Room ─────────────────────────────────────────────────────────────────────────────────────────────

func _update_room(delta: float) -> void:
	if _room.is_empty():
		return
	_level = UrAlmanac.glow_step(_level, _sitters, delta, _room)
	_swell = UrAlmanac.swell_step(_swell, delta, _room)
	var shown := UrAlmanac.shown(_level, _swell)
	var near := kit.player.position.distance_to(_room_rect.get_center()) < WORMS_NEAR
	var me := kit.player.is_sitting() and _room_seats.has(kit.player.seat_index())
	if shown > 0.005 and near:
		_ensure_worms()
		if _worms != null:
			_worms.visible = true
			_worms.set_level(shown, _time)
	elif _worms != null and _worms.visible:
		_worms.visible = false
	# you put your light down: your companion's dims while you sit here
	if _veil != null and _comp_r > 0.0:
		var want := _comp_r * (1.0 - float(_room.get("dim_companion", 0.65)) * (clampf(_level, 0.0, 1.0) if me else 0.0))
		_veil._companion_radius = move_toward(_veil._companion_radius, want, delta * 30.0)
	var lines: Dictionary = _room.get("lines", {})
	if me:
		_say("room_sit", String(lines.get("sit", "")))
		if _level > 0.3:
			_say("room_worms", String(lines.get("worms", "")))
			_glance_in -= delta
			if _glance_in <= 0.0:
				var gap: Array = _room.get("glance_gap", [6.0, 14.0])
				_glance_in = _rng.randf_range(float(gap[0]), float(gap[1]))
				kit.companion.glance_toward(Vector2(_rng.randf_range(_room_rect.position.x + 60.0, _room_rect.end.x - 60.0),
					_room_rect.position.y + _rng.randf_range(10.0, 60.0)))
	elif _sitters > 0 and _level > 0.3 and _room_rect.grow(40.0).has_point(kit.player.position):
		_say("room_friend", String(lines.get("friend", "")))


func _ensure_worms() -> void:
	if _worms != null:
		return
	_worms = GlowWorms.new()
	_worms.name = "UrGlowWorms"
	_worms.setup(_room_rect)
	# over the dark (a child of the veil's layer, drawn after it), or over the world if there is no veil
	if _veil != null:
		_veil.add_child(_worms)
	else:
		_worms.z_index = 50
		kit.scenery.add_child(_worms)


func _on_local_gesture(kind: String) -> void:
	if kind == "hum" and kit.player.is_sitting() and _room_seats.has(kit.player.seat_index()):
		_swell = UrAlmanac.swell_hum(_swell, _room)


func _on_gestured(by: String, kind: String) -> void:
	if kind != "hum" or _room.is_empty() or kit.presence == null:
		return
	for s in kit.presence.remote_seated():
		if String(s["id"]) == by and _room_seats.has(int(s["seat"])):
			_swell = UrAlmanac.swell_hum(_swell, _room)
			return


# ── the small folk: your companion senses today's lit window ─────────────────────────────────────────────────────

func _update_sense(delta: float) -> void:
	if _sense == null or kit.companion == null or not kit.companion.is_met() or delta <= 0.0:
		return
	var at: Vector2 = _sense.heart()
	var quiet := not _cake_out() or kit.player.is_sitting() or _lead != null or _secret_leading() \
		or kit.player.position.distance_to(at) < SENSE_CLOSE
	if quiet:
		_release_point()
		return
	var n := _sense.notice(delta, kit.player.position, kit.companion.bond_value())
	if n["point"]:
		kit.companion.point_at(at, 1.0)
		_pointing = true
		if n["started"]:
			_say("sense", String((_cfg.get("door_lines", {}) as Dictionary).get("sense", "")))
	else:
		_release_point()


func _release_point() -> void:
	if _pointing:
		_pointing = false
		kit.companion.point_at(Vector2.ZERO, 0.0)


# ── way-marks: your companion follows them for you ───────────────────────────────────────────────────────────────

func on_entry(entry: Dictionary) -> bool:
	var id := String(entry.get("id", ""))
	if _marks.has(id):
		follow_mark(id)
		return true
	if id.begins_with("ur_folk_door_") and int(id.get_slice("_", 3)) == _today and _today >= 0:
		var line := String((_cfg.get("door_lines", {}) as Dictionary).get("home", ""))
		kit.hint(line % String(_doors[_today]["who"]) if line.contains("%s") else line)
		kit.companion.notify_interaction(entry["pos"], id, ["small", "made"])
		return true
	return false


## Tap a way-mark: your companion leads you where it points.
func follow_mark(id: String) -> void:
	var dest := String(_marks.get(id, ""))
	var d: Dictionary = _dests.get(dest, {})
	var lines: Dictionary = _cfg.get("lead_lines", {})
	if d.is_empty() or kit.companion == null or not kit.companion.is_met():
		return
	if _secret_leading():
		kit.hint(String(lines.get("busy", "")))
		return
	var target := WorldData.to_vec2(d["target"])
	var cfg: Dictionary = _cfg.get("lead", {})
	if kit.player.position.distance_to(target) <= float(cfg.get("arrive_player", 110.0)):
		kit.hint(String(lines.get("here", "")))
		return
	var route := kit.companion.plan_route(target)
	if route.is_empty() or (route.back() as Vector2).distance_to(target) > 140.0:
		kit.hint(String(lines.get("no_way", "")))
		return
	_lead = FollowGuide.new(target, cfg)
	_lead_dest = dest
	_release_point()
	if _lead.begin(route, kit.companion.bond_value()):
		kit.companion.point_at(Vector2.ZERO, 0.0)
		kit.hint(String(lines.get("ask", "")) % String(d.get("name", "")))
	else:
		_lead = null


func _update_lead(delta: float) -> void:
	_lead_light = move_toward(_lead_light, _lead_target, delta / 0.6)
	if _lead == null or delta <= 0.0:
		_lead_target = 0.0
		return
	var lines: Dictionary = _cfg.get("lead_lines", {})
	if _secret_leading():
		_end_lead()
		return
	var pc := kit.companion.pending_command()
	if pc == "come":
		kit.hint(String(lines.get("called", "")))
		_end_lead()
		return
	if pc == "pet":
		_pet_pause = 3.0
	_pet_pause = maxf(0.0, _pet_pause - delta)
	var r := _lead.update(delta, kit.companion.position, kit.player.position, kit.companion.bond_value())
	if String(r["command"]) == "guide" and _pet_pause <= 0.0 and pc != "pet":
		kit.companion.issue_command("guide", r["target"], { "hold": bool(r["hold"]), "speed": float(r["speed"]) })
	if _lead.is_leading():
		kit.companion.postpone_form_drift(30.0)
	_lead_target = float(r["light"])
	for e in r["events"]:
		match String(e):
			"arrived":
				var name := String((_dests.get(_lead_dest, {}) as Dictionary).get("name", ""))
				kit.hint(String(lines.get("arrived", "")) % name)
				kit.companion.delight_at(kit.player.position)
				_end_lead()
				return
			"let_go", "lost", "scent_lost":
				kit.hint(String(lines.get("let_go", "")))
				_end_lead()
				return


func _end_lead() -> void:
	if _lead != null:
		_lead.stop()
	_lead = null
	_lead_dest = ""
	_lead_target = 0.0


## The secret's own lead (Go look, toward the root-heart) is running: ours keeps out of its way.
func _secret_leading() -> bool:
	var sd: Variant = kit.host.get("_secret_dir") if kit.host != null else null
	if sd == null:
		return false
	var f: Variant = sd.get("_follow")
	return f != null and is_instance_valid(f) and f.guide() != null and f.guide().is_leading()


# ── Use ──────────────────────────────────────────────────────────────────────────────────────────────────────────

## By a free flat stone on Cairn Row with two pebbles, the kit's bed would say "Plant": here you stack a cairn.
func place_action() -> Dictionary:
	if _garden == null:
		return {}
	var a: Dictionary = _garden.place_action()
	if a.is_empty():
		return {}
	return { "verb": "Stack", "icon": "ur_pebble", "rank": 3 }


func place_look() -> void:
	if _garden != null:
		_garden.place_look()


func place_use() -> void:
	if _garden != null:
		_garden.place_use()


func _say(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	kit.hint(line)


## The glow-worms: one quad over the Lantern Room, its shader drawing them (assets/ur_glowworms.gdshader).
class GlowWorms extends Node2D:
	var _mat: ShaderMaterial
	var _size := Vector2.ONE

	func setup(rect: Rect2) -> void:
		position = rect.position
		_size = rect.size
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/ur_glowworms.gdshader")
		_mat.set_shader_parameter("size", _size)
		material = _mat
		queue_redraw()

	func set_level(level: float, t: float) -> void:
		_mat.set_shader_parameter("level", level)
		_mat.set_shader_parameter("time", t)

	func level() -> float:
		return float(_mat.get_shader_parameter("level"))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, _size), Color.WHITE)


## A small folk's round window, lit from inside, its light scratched round it.
class WindowLight extends Node2D:
	func setup(tex: Texture2D) -> void:
		if tex != null:
			var s := Sprite2D.new()
			s.texture = tex
			var k := HiArt.scale_of(tex.resource_path)
			s.scale = Vector2(k, k)
			s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			add_child(s)
