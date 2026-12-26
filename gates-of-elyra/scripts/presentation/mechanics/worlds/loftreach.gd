extends WorldKitDirector
## LOFTREACH's own director: LIVING UP THERE (docs/worlds/loftreach.md). Up here everything belongs to the wind and the
## sky, and every piece grows out of the world's own things (the kites, the vanes that all point one way, the high
## clouds that make pictures only a bird can read, the rope bridges, the long drop). From the spec's `loftreach` block,
## over the pure LrSky (scripts/world, tested), with a server hook (Server.Worlds.Loftreach) for the one reward the
## server must judge itself:
##
##   * KITES ON KITE GREEN: each stake is one of the kit's lamps (hangout.lamps, "Let out"), so a touch flies its kite
##     for everyone for a while and it comes gently down after. Here the warmth becomes how far the kite is let out
##     (SkyAir.set_kite_up); folded, it lies on the grass by its stake. Your companion watches yours climb.
##   * WHAT THE CLOUDS DREW: each UTC day the high clouds draw one picture over one island (LrSky.cloud_today, the same
##     for everyone). Once the hidden bridge is down, Go up flies the bird to it (SkyView.set_vantage); when it has held
##     the picture in view a moment, the bird has read it, and after landing your companion keeps looking toward that
##     island, where a tuft of cloud has come down into the grass (shown on your screen only from then). The server
##     pays it once a day (`cloud_gift`, judged like a daily find).
##   * THE WIND TURNS: about one day in six (the kit's lost-kite find's rule), never announced, every vane swings round
##     to point at a lost kite come down at one island's edge, the kites stream that way and the cloud sea drifts with
##     it. The vanes' arrows are drawn here (one small node), turning, with a little swing every day.
##   * OVER THE DROP: lie in a hammock a while and, on your screen only, the view drifts out over the edge, the cloud sea
##     parts and far, far down there are fields, a river and a little town (SkyLayer.set_below). DeepNight's timing.
##   * BRIDGES THAT GIVE: every rope bridge dips under each foot on it, yours, your companion's, a friend's across the
##     gap (SkyLayer.set_feet, LrSky.bridge_dip).
##   * YOUR OWN KITE and A PAPER BIRD (the owner's yes of 2026-12-06): a kite-maker's table on Kite Green; a kite of
##     your own, in a look you choose from short lists, flown on a line from your hand for everyone to see; paper birds
##     folded there and let go on the wind. Run by loftreach_kites.gd (pure rules LrKite; server Server.Worlds.LrKite).
##
## Cost: per frame, six warmth reads for the kites and the feet of whoever is here handed to the sky (a handful of
## positions); the sky layer redraws every frame anyway. The vanes redraw at ~12 fps and only while one is on screen.
## The picture check runs only while the bird is up; the drop only while you lie there or it is fading. The UTC day is
## looked at every 30 s.

const DAY_CHECK := 30.0
const STEP := 0.25
const VANE_FPS := 12.0
const VANE_PIVOT := Vector2(-2.0, -30.0)   # from a vane prop's position to its arrow's pivot (prop_lr_vane: px (11, 8))
const PUFF := "res://assets/sprites/lr_hicloud_puff.png"
const LAND_LOOK := 3.5
const KitesRun := preload("res://scripts/presentation/mechanics/worlds/loftreach_kites.gd")

## How a message reaches the world's hook (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

## Pictures read and tufts taken, kept across world hops this session: day -> true.
static var _read_days: Dictionary = {}
static var _had_days: Dictionary = {}


## The vanes' arrows: one node over the flat layer (props are drawn flat, so an arrow over its post sits right).
class Vanes extends Node2D:
	const GOLD := Color(0.98, 0.78, 0.26)
	const GOLD_HI := Color(1.0, 0.94, 0.58)
	const DARK := Color(0.42, 0.28, 0.10)
	var vanes: Array = []   # [{ pos (pivot), angle }]

	func _draw() -> void:
		for v in vanes:
			var p: Vector2 = v["pos"]
			var a: float = v["angle"]
			# a horizontal arrow seen from above and in front: its depth foreshortened like the ground
			var d := Vector2(cos(a), sin(a) * 0.5)
			var side := Vector2(-d.y, d.x).normalized() if d.length() > 0.01 else Vector2.UP
			var tip := p + d * 10.0
			var tail := p - d * 8.0
			draw_line(tail, tip, DARK, 3.0)
			draw_line(tail, tip, GOLD, 1.4)
			var head := PackedVector2Array([tip + d * 3.0, tip - d * 1.5 + side * 3.0, tip - d * 1.5 - side * 3.0])
			draw_colored_polygon(head, GOLD_HI)
			draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[0]]), DARK, 1.0)
			var fin := PackedVector2Array([tail, tail - d * 3.0 + side * 3.5, tail + d * 2.0, tail - d * 3.0 - side * 3.5])
			draw_colored_polygon(fin, GOLD.darkened(0.2))
			draw_circle(p, 1.4, GOLD_HI)


var _cfg: Dictionary = {}
var _air: SkyAir = null
var _layer: SkyLayer = null
var _sky: SkyDirector = null
var _sky_acc := 0.0
var _day := -2147483648
var _day_acc := 0.0
var _acc := 0.0
var _said: Dictionary = {}
var _clock := 0.0
var _forced_wind := ""

# kites
var _stakes: Dictionary = {}       # stake id -> render index
var _kite_was: Dictionary = {}     # stake id -> last warmth

# clouds
var _clouds: Dictionary = {}
var _today := { "island": -1, "shape": -1 }
var _see_t := 0.0
var _read_this_flight := false
var _was_flying := false
var _vantage_set := false
var _waiting_t := 6.0
var _tuft: Dictionary = {}          # the interactable
var _tuft_view: Node2D = null
var _tuft_noticed := false
var _wait := 0.0
var _look_t := 0.0
var _look_at := Vector2.ZERO

# wind
var _wind: Dictionary = {}
var _lost_spots: Array = []
var _lost_rule: Dictionary = {}
var _turned := -1
var _turned_at := Vector2.INF
var _normal := Vector2(0.934, -0.356)
var _base_drift := Vector2(9.0, -3.0)
var _vanes: Vanes = null
var _vane_phase: Array = []
var _vane_acc := 0.0
var _stake_pos: Array = []
var _companion_line_in := -1.0

# the drop
var _drop: Dictionary = {}
var _drop_seats: Dictionary = {}
var _night: DeepNight = null
var _level := 0.0
var _drop_at := Vector2.ZERO
var _holding := false
var _opened := false
var _lies := 0
var _below_tex: Texture2D = null
var _drop_companion_in := -1.0

# bridges
var _give: Dictionary = {}

# your own kite, paper birds
var _kites: KitesRun = null
var _use_kites := false
var _note := ""
var _note_in := -1.0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--lr-wind="):
			_forced_wind = String(a).substr(10)


func configure(data: Dictionary) -> void:
	_cfg = data.get("loftreach", {})
	_layer = kit.world_art.sky_layer() if kit.world_art != null else null
	_air = _layer.air() if _layer != null else null
	_clouds = _cfg.get("clouds", {})
	_wind = _cfg.get("wind", {})
	_drop = _cfg.get("drop", {})
	_give = _cfg.get("bridges", {})
	var sky: Dictionary = data.get("sky", {})
	var dr: Array = (sky.get("clouds", {}) as Dictionary).get("drift", [9.0, -3.0])
	_base_drift = Vector2(float(dr[0]), float(dr[1]))
	var nv: Array = _wind.get("normal", [0.934, -0.356])
	_normal = Vector2(float(nv[0]), float(nv[1]))
	var props: Array = data.get("props", [])
	# kites: which stakes, and their props' places (the lamps' warmth is WorldArt's, by render index)
	_stakes = {}
	_stake_pos = []
	var stake_ids: Array = (_cfg.get("kites", {}) as Dictionary).get("stakes", [])
	var vane_list: Array = []
	for i in props.size():
		var it: Dictionary = props[i]
		if stake_ids.has(String(it.get("id", ""))):
			_stakes[String(it["id"])] = i
			_stake_pos.append(WorldData.to_vec2(it["position"]))
		elif String(it.get("type", "")) == "lr_vane":
			vane_list.append({ "pos": WorldData.to_vec2(it["position"]) + VANE_PIVOT, "angle": _normal.angle() })
	# the wind: the lost kite's spots and rule are the kit find's own (so the vanes and the find always agree)
	for f in (data.get("hangout", {}) as Dictionary).get("daily_finds", []):
		if f is Dictionary and String((f as Dictionary).get("key", "")) == String(_wind.get("find", "")):
			_lost_rule = (f as Dictionary).get("rule", {})
			_lost_spots = []
			for p in (f as Dictionary).get("spots", []):
				_lost_spots.append(WorldData.to_vec2(p))
	if not vane_list.is_empty():
		_vanes = Vanes.new()
		_vanes.name = "LrVanes"
		_vanes.vanes = vane_list
		kit.world_art.add_child(_vanes)
		_vane_phase = []
		for i in vane_list.size():
			_vane_phase.append(float(i) * 1.9)
	# the drop
	_drop_seats = {}
	if PlayerView.seats != null:
		for id in _drop.get("seats", []):
			var si := PlayerView.seats.index_of(String(id))
			if si >= 0:
				_drop_seats[si] = true
	_night = DeepNight.from_spec({ "lie_seconds": _drop.get("sit_seconds", 3.5), "fade_in": _drop.get("fade_in", 6.0),
		"linger": _drop.get("linger", 8.0), "fade_out": _drop.get("fade_out", 6.0) })
	var below: Dictionary = _drop.get("below", {})
	var bp := String(below.get("texture", ""))
	_below_tex = load(bp) if bp != "" and ResourceLoader.exists(bp) else null
	# the tuft (hidden until the bird has read today's picture)
	_tuft = { "pos": Vector2.ZERO, "label": String(_clouds.get("label", "a tuft of cloudwool")), "id": "lr_cloud_tuft",
		"tags": ["soft", "high", "odd"], "kind": "prop", "render_index": -1, "lore": "", "affordances": {},
		"form_effects": {}, "flare": false, "prompt": "Take", "lr_tuft": true, "_taken": true }
	kit.interactables.append(_tuft)
	_tuft_view = DailyFindDirector.DailyFindView.new()
	_tuft_view.name = "LrCloudTuft"
	_tuft_view.setup(_clouds.get("look", {}), "lr_cloudwool")
	_tuft_view.visible = false
	kit.scenery.add_child(_tuft_view)
	_day_acc = DAY_CHECK
	_check_day()
	_kites = KitesRun.new(self, kit)
	_kites.configure(data, _cfg.get("own_kite", {}), _cfg.get("paper_bird", {}))


## Your own kite and paper birds' runner (tests).
func kites() -> KitesRun:
	return _kites


## Which way the wind blows at `p` (the usual way, or toward the lost kite on a turned day).
func wind_at(p: Vector2) -> Vector2:
	return LrSky.wind_dir(_normal, _turned_at, p)


## A quiet line a little later (after the one just said has been read).
func say_later(text: String, delay: float) -> void:
	if text == "":
		return
	_note = text
	_note_in = delay


# ------------------------------------------------------------------------------------------------- per frame
func update(delta: float) -> void:
	if delta <= 0.0:
		return
	_clock += delta
	_wait = maxf(0.0, _wait - delta)
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_check_day()
	if _sky == null:
		_sky_acc -= delta
		if _sky_acc <= 0.0:
			_sky_acc = 1.0
			_find_sky()
	_update_kites()
	_update_feet()
	_update_vanes(delta)
	_update_clouds(delta)
	_update_drop(delta)
	if _kites != null:
		_kites.update(delta)
	if _note_in >= 0.0:
		_note_in -= delta
		if _note_in < 0.0:
			kit.hint(_note)
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_look_round()
	if _companion_line_in >= 0.0:
		_companion_line_in -= delta
		if _companion_line_in < 0.0:
			kit.hint(String((_wind.get("lines", {}) as Dictionary).get("companion", "")))
			if _turned_at.is_finite():
				_gaze(_turned_at, 3.0)
	if _look_t > 0.0:
		_look_t -= delta
		kit.companion.listen_toward(_look_at, 1.0)


func _find_sky() -> void:
	var sd: Variant = kit.host.get("_secret_dir") if kit.host != null else null
	if sd is Node:
		_sky = (sd as Node).get_node_or_null("SkyDirector") as SkyDirector


func _check_day() -> void:
	_day_acc = 0.0
	var day := kit.today()
	if day == _day:
		return
	_day = day
	# what the clouds drew
	var pics: Array = _clouds.get("pictures", [])
	var islands: Array = _clouds.get("islands", [])
	_today = LrSky.cloud_today(day, islands.size(), (_clouds.get("find", {}) as Dictionary).get("rule", {}), pics.size(),
		int(_clouds.get("shape_salt", 0)))
	_vantage_set = false
	_see_t = 0.0
	var isl := int(_today["island"])
	if _air != null and isl >= 0 and int(_today["shape"]) >= 0:
		var tex: Texture2D = load(PUFF) if ResourceLoader.exists(PUFF) else null
		_air.set_day_picture((pics[int(_today["shape"])] as Dictionary).get("puffs", []), picture_center(), tex)
	_tuft["_taken"] = true
	_place_tuft()
	if _read_days.has(day) and not _had_days.has(day):
		show_tuft(false)
	# the wind
	set_turned(_wind_today(day))


func _wind_today(day: int) -> int:
	if _forced_wind == "still":
		return -1
	if _forced_wind == "turned":
		return maxi(0, LrSky.turned_spot(day, _lost_spots.size(), {"mode": "shuffle", "per_day": 1, "salt": 1222}))
	return LrSky.turned_spot(day, _lost_spots.size(), _lost_rule)


# ------------------------------------------------------------------------------------------------- kites
func _update_kites() -> void:
	if _air == null:
		return
	for id in _stakes:
		var up := kit.world_art.prop_warmth(int(_stakes[id]))
		_air.set_kite_up(String(id), up)
		var was := float(_kite_was.get(id, 0.0))
		_kite_was[id] = up
		if was <= 0.01 and up > 0.01 and kit.companion.is_met():
			var i := _stakes.keys().find(id)
			var at: Vector2 = _stake_pos[i] if i >= 0 and i < _stake_pos.size() else kit.player.position
			if at.distance_to(kit.player.position) < 260.0:
				_gaze(at + Vector2(80.0, -150.0), 3.0)
				kit.companion.delight_at(at)
				_say_once("kite_up", String(((_cfg.get("kites", {}) as Dictionary).get("lines", {}) as Dictionary).get("up", "")))


# ------------------------------------------------------------------------------------------------- bridges
func _update_feet() -> void:
	if _layer == null or float(_give.get("depth", 0.0)) <= 0.0:
		return
	var walkers: Array = kit.host.call("_walkers") if kit.host != null and kit.host.has_method("_walkers") else [kit.player, kit.companion]
	var feet: Array = []
	for w in walkers:
		if is_instance_valid(w) and (w as CanvasItem).visible:
			feet.append((w as Node2D).position)
	_layer.set_feet(feet, _give)


# ------------------------------------------------------------------------------------------------- the wind
## Turn the wind toward lost-kite spot `spot` (-1: the usual wind). The day's rule, or a test.
func set_turned(spot: int) -> void:
	_turned = spot
	_turned_at = _lost_spots[spot] if spot >= 0 and spot < _lost_spots.size() else Vector2.INF
	var kite_green: Vector2 = _stake_pos[0] if not _stake_pos.is_empty() else Vector2.ZERO
	var w := LrSky.wind_dir(_normal, _turned_at, kite_green)
	if _air != null:
		_air.set_wind(w)
	if _layer != null:
		_layer.set_drift(_base_drift if spot < 0 else w * _base_drift.length())


func turned() -> int:
	return _turned


func turned_at() -> Vector2:
	return _turned_at


## Where vane `i`'s arrow is pointing right now (tests).
func vane_angle(i: int) -> float:
	return float(_vanes.vanes[i]["angle"]) if _vanes != null and i < _vanes.vanes.size() else 0.0


func vane_count() -> int:
	return _vanes.vanes.size() if _vanes != null else 0


func _update_vanes(delta: float) -> void:
	if _vanes == null:
		return
	_vane_acc += delta
	if _vane_acc < 1.0 / VANE_FPS:
		return
	var step := _vane_acc
	_vane_acc = 0.0
	var vis := ViewCull.visible_world_rect(_vanes, 40.0)
	var any := not vis.has_area()
	var swing := float(_wind.get("swing", 0.1))
	var rate := float(_wind.get("settle", 0.6))
	for i in _vanes.vanes.size():
		var v: Dictionary = _vanes.vanes[i]
		var p: Vector2 = v["pos"]
		var to := LrSky.vane_angle(LrSky.wind_dir(_normal, _turned_at, p), _clock, float(_vane_phase[i]), swing)
		v["angle"] = LrSky.ease_angle(float(v["angle"]), to, step, rate)
		if vis.has_area() and vis.has_point(p):
			any = true
	if any:
		_vanes.queue_redraw()


# ------------------------------------------------------------------------------------------------- the clouds
## Over which island, and where, today's picture hangs.
func picture_center() -> Vector2:
	var cs: Array = _clouds.get("centers", [])
	var i := int(_today["island"])
	return WorldData.to_vec2(cs[i]) if i >= 0 and i < cs.size() else Vector2.INF


func today_picture() -> Dictionary:
	return _today


func picture_read() -> bool:
	return _read_days.has(_day)


func tuft_shown() -> bool:
	return not bool(_tuft.get("_taken", true))


func tuft_pos() -> Vector2:
	return _tuft["pos"]


func _place_tuft() -> void:
	var spots: Array = (_clouds.get("find", {}) as Dictionary).get("spots", [])
	var i := int(_today["island"])
	if i < 0 or i >= spots.size():
		return
	_tuft["pos"] = WorldData.to_vec2(spots[i])
	_tuft["daily_spot"] = i
	_tuft["lore"] = String(_clouds.get("lore", ""))
	if is_instance_valid(_tuft_view):
		_tuft_view.position = _tuft["pos"]
		_tuft_view.visible = false


## The tuft shows (the bird has read today's picture). `say`: with the "found" line when you get near.
func show_tuft(say: bool) -> void:
	if _had_days.has(_day) or int(_today["island"]) < 0:
		return
	_tuft["_taken"] = false
	_tuft_noticed = not say
	if is_instance_valid(_tuft_view):
		_tuft_view.visible = true
		_tuft_view.modulate.a = 1.0
	kit.invalidate_nearest()


func _hide_tuft() -> void:
	_tuft["_taken"] = true
	if is_instance_valid(_tuft_view):
		_tuft_view.visible = false
	kit.invalidate_nearest()


## The bird has read today's picture (from the flight, or a test).
func read_picture() -> void:
	if _read_days.has(_day):
		return
	_read_days[_day] = true
	_read_this_flight = true
	var lines: Dictionary = _clouds.get("lines", {})
	var islands: Array = _clouds.get("islands", [])
	var pics: Array = _clouds.get("pictures", [])
	var isl := int(_today["island"])
	var shp := int(_today["shape"])
	if isl >= 0 and shp >= 0:
		kit.hint(String(lines.get("seen", "%s %s")) % [islands[isl], (pics[shp] as Dictionary).get("name", "something")])
	show_tuft(true)


func _update_clouds(delta: float) -> void:
	if _sky == null or _sky.view() == null:
		return
	var view := _sky.view()
	var flying := view.is_flying()
	var center := picture_center()
	if not flying:
		if _was_flying:
			_was_flying = false
			_landed()
		# once the arrow has done its work, the bird goes to read the day's picture instead
		if not _vantage_set and _sky.bridge_open() and center.is_finite():
			view.set_vantage(center)
			_vantage_set = true
		if _sky.bridge_open() and not _read_days.has(_day) and center.is_finite():
			_waiting_t -= delta
			if _waiting_t <= 0.0 and not _said.has("waiting"):
				kit.companion.glance_toward(kit.companion.position + Vector2(0.0, -220.0))
				_say_once("waiting", String((_clouds.get("lines", {}) as Dictionary).get("waiting", "")))
		return
	_was_flying = true
	if _read_days.has(_day) or not center.is_finite():
		return
	var zoom := view.zoom_at(view.alt, kit.companion.bond_value())
	var looking := view.alt >= float(_clouds.get("see_alt", 0.72)) \
		and LrSky.in_view(center, view.pos, kit.player.get_viewport_rect().size, zoom, float(_clouds.get("margin", 40.0)))
	_see_t = LrSky.see_step(_see_t, looking, delta)
	if _see_t >= float(_clouds.get("see_secs", 1.2)):
		read_picture()


func _landed() -> void:
	if not _read_this_flight:
		return
	_read_this_flight = false
	var islands: Array = _clouds.get("islands", [])
	var isl := int(_today["island"])
	if isl >= 0 and isl < islands.size():
		_gaze(_tuft["pos"], LAND_LOOK)
		kit.hint(String((_clouds.get("lines", {}) as Dictionary).get("landed", "%s")) % islands[isl])


# ------------------------------------------------------------------------------------------------- the drop
func on_drop() -> bool:
	return not _drop_seats.is_empty() and _drop_seats.has(kit.player.seat_index())


func drop_level() -> float:
	return _level


func _update_drop(delta: float) -> void:
	if _night == null or _drop_seats.is_empty():
		return
	var lying := on_drop()
	if lying:
		_drop_at = kit.player.position
	var lv := _night.step(lying, delta)
	var lines: Dictionary = _drop.get("lines", {})
	if lv == _level and lv == 0.0:
		return
	var was := _level
	_level = lv
	if was == 0.0 and lv > 0.0:
		_lies += 1
		_opened = false
		kit.hint(String(lines.get("lie" if _lies == 1 else "again", "")))
	if lv >= 0.6 and not _opened:
		_opened = true
		if _lies == 1:
			kit.hint(String(lines.get("open", "")))
			_drop_companion_in = 5.0
	if _drop_companion_in >= 0.0:
		_drop_companion_in -= delta
		if _drop_companion_in < 0.0 and lying:
			kit.hint(String(lines.get("companion", "")))
	if not lying and was > 0.0 and _opened and not _said.has("close_%d" % _lies):
		_said["close_%d" % _lies] = true
		kit.hint(String(lines.get("close", "")))
	var look: Array = _drop.get("look", [0, 230])
	var v := LrSky.drop_view(_drop_at, Vector2(float(look[0]), float(look[1])), float(_drop.get("zoom", 0.82)), lv)
	var below: Dictionary = _drop.get("below", {})
	if _layer != null:
		var anchor := _drop_at + Vector2(float(look[0]), float(look[1]))
		_layer.set_below(_below_tex, anchor, float(below.get("parallax", 0.3)), lv, float(below.get("part_radius", 330.0)),
			float(below.get("alpha", 0.92)))
	var cam: Variant = kit.host.get("_camera") if kit.host != null else null
	if not cam is CameraRig or (_sky != null and _sky.is_flying()):
		return
	if lv > 0.0:
		(cam as CameraRig).hold_view(v["center"], float(v["zoom"]))
		_holding = true
	elif _holding:
		(cam as CameraRig).end_hold()
		_holding = false


func _exit_tree() -> void:
	if _kites != null:
		_kites.finish()
	if _holding and kit != null and kit.host != null:
		var cam: Variant = kit.host.get("_camera")
		if cam is CameraRig:
			(cam as CameraRig).end_hold()


# ------------------------------------------------------------------------------------------------- looking round
func _look_round() -> void:
	var p := kit.player.position
	# the wind has turned: the first time you're near a vane or a kite stake, a quiet line, then the companion
	if _turned >= 0 and not _said.has("wind"):
		var near := false
		var r := float(_wind.get("notice", 160.0))
		if _vanes != null:
			for v in _vanes.vanes:
				if p.distance_to(v["pos"]) < r:
					near = true
					break
		for sp in _stake_pos:
			if p.distance_to(sp) < r:
				near = true
		if near:
			_say_once("wind", String((_wind.get("lines", {}) as Dictionary).get("first", "")))
			_companion_line_in = 4.0
	# the tuft: a line the first time you come near it, and the companion goes to sniff it
	if tuft_shown() and not _tuft_noticed and p.distance_to(_tuft["pos"]) < float(_clouds.get("notice", 170.0)):
		_tuft_noticed = true
		kit.hint(String((_clouds.get("lines", {}) as Dictionary).get("found", "")))
		kit.companion.notify_interaction(_tuft["pos"], "lr_cloud_tuft", ["soft", "odd"])


func _gaze(pos: Vector2, secs: float) -> void:
	if kit.companion == null or not kit.companion.is_met():
		return
	_look_at = pos
	_look_t = maxf(_look_t, secs)


func _say_once(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	kit.hint(line)


# ------------------------------------------------------------------------------------------------- taking the tuft
func on_entry(entry: Dictionary) -> bool:
	if _kites != null and _kites.on_entry(entry):
		return true
	if not entry.has("lr_tuft"):
		return false
	if not tuft_shown():
		return true
	if kit.player.position.distance_to(_tuft["pos"]) > float((_clouds.get("find", {}) as Dictionary).get("reach", 60)) + 12.0:
		kit.hint(String((_clouds.get("lines", {}) as Dictionary).get("away", "")))
		return true
	_claim()
	return true


func place_action() -> Dictionary:
	var k: Dictionary = _kites.action() if _kites != null else {}
	var t := _tuft_action()
	_use_kites = not k.is_empty() and (t.is_empty() or int(k.get("rank", 0)) > int(t.get("rank", 0)))
	return k if _use_kites else t


func _tuft_action() -> Dictionary:
	if not tuft_shown() or _wait > 0.0 or kit.player.is_sitting():
		return {}
	if kit.player.position.distance_to(_tuft["pos"]) > float((_clouds.get("find", {}) as Dictionary).get("reach", 60)) - 6.0:
		return {}
	return { "verb": "Take", "icon": "lr_cloudwool", "rank": 1 }


func place_look() -> void:
	if _kites != null:
		_kites._tick()


func place_use() -> void:
	if _use_kites and _kites != null:
		_kites.place_use()
		return
	if tuft_shown():
		_claim()


func _claim() -> void:
	if _wait > 0.0:
		return
	_wait = 3.0
	send_world.call("cloud_gift", { "spot": int(_tuft.get("daily_spot", -1)) })


func _on_world_event(event: String, payload: Dictionary) -> void:
	if _kites != null and _kites.on_event(event, payload):
		return
	var lines: Dictionary = _clouds.get("lines", {})
	match event:
		"cloud_gift_ok":
			_wait = 0.0
			_had_days[_day] = true
			kit.wallet(int(payload.get("balance", 0)))
			var t := String(lines.get("given", ""))
			kit.hint(t % int(payload.get("coins", 0)) if t.contains("%d") else t)
			kit.companion.notify_interaction(_tuft["pos"], "lr_cloud_tuft", ["soft", "odd"])
			_hide_tuft()
		"cloud_gift_refused":
			_wait = 0.0
			match String(payload.get("reason", "")):
				"given":
					_had_days[_day] = true
					kit.hint(String(lines.get("already", "")))
					_hide_tuft()
				"not_today":
					_hide_tuft()
				"away":
					kit.hint(String(lines.get("away", "")))
