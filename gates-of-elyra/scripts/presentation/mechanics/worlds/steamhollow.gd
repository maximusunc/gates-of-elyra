extends WorldKitDirector
## STEAMHOLLOW's own director (docs/worlds/steamhollow.md; the world kit's "Your own world director"). The kit already
## lays out the foot bath (its brazier, stools, gestures, glass chimes and kettle), the stone lanterns, the pickups and
## the two daily finds from the spec. This adds what only a world in fog needs, all from the spec's `sh_life` block:
##
##   * THE MIST REMEMBERS LIGHT: a lit stone lantern holds a room of clear air round it (the nearest few, growing and
##     shrinking with the lamp's own warmth, so a friend's lighting shows on your screen too), and today's finds glint
##     through the mist as you come near;
##   * THE LOST BELL: once you have found the bronze bell, your companion hears more small sounds. Each day one little
##     glass wind-bell lies lost somewhere in the village (the kit's daily find `lost_bell`), and your companion listens
##     for it exactly as it listened for the bronze one (ListenGuide: settled beside you, its gaze turns, its ears prick);
##   * STEAM-WATCHING: sat on a bench by the Grand Soak a while, the mist thins over the water, and the steam makes a
##     shape now and then (SteamShapes); the first is your companion's own animal, and it watches each one go. Only on
##     your screen;
##   * THE MIST's ODD DAYS, never announced (SteamAlmanac): about one day in six the mist draws back (THIN), or little
##     paper lanterns drift on the Grand Soak (FLOAT), the same for everyone (a pure function of the shared clock).
##
## Nothing here is sent; the finds' rewards are the server's (Server.DailyFinds).
##
## Cost: a 0.5 s timer to pick what's near (lamps, finds, today's day); per frame only a handful of pockets for the mist,
## the lost bell's guide while you're within its hearing, the steam shapes' counter while you sit by the Soak, and the
## floating lanterns' positions (at 12 fps, only while the Soak is near and it's a float day).

const STEP := 0.5
const DAY_CHECK := 30.0
const FLOAT_STEP := 1.0 / 12.0
const NOTICE_GAP := 25.0

var _cfg: Dictionary = {}
var _veil: MistVeil = null
var _veil_wait := 0.0
var _orig_extra: Callable
var _pockets: Array = []          # this frame's own mist pockets [{ pos, radius, warm }]

# lit lanterns
var _lamp_idx: Array = []         # WorldArt index of every stone lantern
var _lamp_pos: Array = []         # their flame positions
var _lamp_near: Array = []        # positions in _lamp_idx of the nearest few (refreshed every STEP)
# today's finds
var _find_near: Array = []        # [Vector2] shown finds within reach of a glint
var _daily: Node = null           # the kit's DailyFindDirector

# the lost bell
var _secret_id := "faint_bell"
var _lost_cfg: Dictionary = {}
var _lost_spots: Array = []
var _lost_rule: Dictionary = {}
var _lost_spot := -1
var _lost_guide: ListenGuide = null
var _lost_on := false             # listening for it now (you've heard the bronze bell, and today's is still out)
var _lost_vis := 0.0
var _lost_said := {}
var _lost_tell := false           # we last told the companion to listen (so we tell it to stop, once)

# steam-watching
var _watch_cfg: Dictionary = {}
var _shapes: SteamShapes = null
var _watch_seats: Dictionary = {} # seat index -> true
var _watching := false
var _watch_pocket := 0.0          # 0..1, eased
var _watch_said := {}
var _atlas: Texture2D = null
var _live_shapes: Array = []      # the SteamShapeFx rising now (each holds a little clear air round it)

# odd days
var _odd := SteamAlmanac.NONE
var _thin_applied := false
var _floats: Array = []           # FloatLantern nodes
var _float_cfg: Dictionary = {}
var _float_acc := 0.0
var _since_notice := 0.0

## An odd day forced for a playtest or a test (SteamAlmanac.NONE / THIN / FLOAT), or -2 for the clock's own. From the
## command line: `-- --steam-odd=thin|float|none`.
var force_odd := -2

var _day := -2147483648
var _acc := 0.0
var _day_acc := 0.0
var _rng := RandomNumberGenerator.new()


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--steam-odd="):
			force_odd = { "thin": SteamAlmanac.THIN, "float": SteamAlmanac.FLOAT, "none": SteamAlmanac.NONE }.get(String(a).get_slice("=", 1), -2)
	Net.daily_find_ok.connect(_on_find_ok)
	Net.daily_find_refused.connect(_on_find_refused)
	Net.secret_found.connect(_on_secret_found)


func configure(data: Dictionary) -> void:
	_cfg = data.get("sh_life", {})
	if _cfg.is_empty():
		return
	# the stone lanterns (the kit's lamps): their WorldArt index is their place in the props
	var types: Array = LampRound.types_of(data.get("hangout", {}).get("lamps", {}))
	var props: Array = data.get("props", [])
	for i in props.size():
		var p: Dictionary = props[i]
		if types.has(String(p.get("type", ""))):
			_lamp_idx.append(i)
			_lamp_pos.append(WorldData.to_vec2(p["position"]) + Vector2(0, -12))
	# the lost bell: a kit daily find, which this listens for
	_lost_cfg = _cfg.get("lost_bell", {})
	_secret_id = String(_lost_cfg.get("secret", "faint_bell"))
	for f in data.get("hangout", {}).get("daily_finds", []):
		if f is Dictionary and String(f.get("key", "")) == String(_lost_cfg.get("find", "lost_bell")):
			for s in f.get("spots", []):
				_lost_spots.append(WorldData.to_vec2(s))
			_lost_rule = f.get("rule", {})
	# steam-watching from the Soak's benches
	_watch_cfg = _cfg.get("steam_watch", {})
	if not _watch_cfg.is_empty():
		_shapes = SteamShapes.new(_watch_cfg, _rng.randi())
		var seats: SeatLogic = kit.seats.ensure_seats() if kit.seats != null else null
		var prefix := String(_watch_cfg.get("seat_prefix", "sh_soak_bench_"))
		if seats != null:
			for i in seats.size():
				if String(seats.seat(i).get("id", "")).begins_with(prefix):
					_watch_seats[i] = true
					kit.seats.quiet_seats[i] = true   # sitting here says the Soak's own line instead
		var path := String(_watch_cfg.get("atlas", ""))
		if path != "" and ResourceLoader.exists(path):
			_atlas = load(path)
	_float_cfg = _cfg.get("odd_days", {}).get("float", {})
	_refresh_day()


## Today's odd kind (tests).
func odd_kind() -> int:
	return _odd


## Force an odd day (tests, screenshots): SteamAlmanac.NONE / THIN / FLOAT.
func set_odd(kind: int) -> void:
	force_odd = kind
	_day = -2147483648
	_refresh_day()


## The lost bell's spot today, or -1 (tests).
func lost_spot() -> int:
	return _lost_spot


## Whether the companion is listening for the lost bell now (tests).
func lost_listening() -> bool:
	return _lost_on


## The pockets this director adds to the mist this frame (tests).
func pockets() -> Array:
	return _pockets


func floats() -> Array:
	return _floats


func shapes() -> SteamShapes:
	return _shapes


func update(delta: float) -> void:
	if _cfg.is_empty():
		return
	_find_veil(delta)
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_refresh_day()
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_look_round()
	_update_lost(delta)
	_update_watch(delta)
	_update_floats(delta)
	_build_pockets()


# ── the mist ─────────────────────────────────────────────────────────────────────────────────────────────────────

## The veil is laid after the kit is configured, so find it on the first frames, then hand it our pockets beside the
## world's own (the bell's glint, friends' lanterns).
func _find_veil(delta: float) -> void:
	if _veil != null or _veil_wait > 3.0:
		return
	_veil_wait += delta
	var v := kit.host.get_node_or_null("MistVeil") if kit.host != null else null
	if not (v is MistVeil):
		return
	_veil = v
	_orig_extra = _veil._extra
	_veil._extra = _extra_pockets
	_apply_odd_mist()


func _extra_pockets() -> Array:
	var out: Array = _orig_extra.call() if _orig_extra.is_valid() else []
	out.append_array(_pockets)
	return out


## A THIN day: the mist draws back (its clear circle and fade grow, and it isn't as thick).
func _apply_odd_mist() -> void:
	if _veil == null or _thin_applied or _odd != SteamAlmanac.THIN or not _veil._enabled or _veil._mat == null:
		return
	var thin: Dictionary = _cfg.get("odd_days", {}).get("thin", {})
	_thin_applied = true
	_veil._clear = float(thin.get("clear_radius", 72.0))
	_veil._fade = float(thin.get("fade_radius", 280.0))
	_veil._mat.set_shader_parameter("clear_r", _veil._clear)
	_veil._mat.set_shader_parameter("fade_r", _veil._fade)
	_veil._mat.set_shader_parameter("density", float(thin.get("density", 0.72)))


func _look_round() -> void:
	var p := kit.player.position
	var lf: Dictionary = _cfg.get("lamp_fog", {})
	_lamp_near = SteamAlmanac.nearest(_lamp_pos, p, float(lf.get("within", 480.0)), int(lf.get("max", 3)))
	_find_near = []
	if _daily == null and kit.host != null:
		for d in kit.host.get("_kit_dirs"):
			if d != self and d.has_method("live"):
				_daily = d
	if _daily != null:
		var within := float(_cfg.get("find_fog", {}).get("within", 190.0))
		for l in _daily.live():
			if bool(l["shown"]) and (l["pos"] as Vector2).distance_to(p) <= within:
				_find_near.append(l["pos"])
	_lost_on = _lost_wanted()
	_since_notice += STEP
	_maybe_notice_floats(p)


func _build_pockets() -> void:
	_pockets = []
	var lf: Dictionary = _cfg.get("lamp_fog", {})
	for k in _lamp_near:
		var w := kit.world_art.prop_warmth(int(_lamp_idx[k]))
		if w > 0.02:
			_pockets.append({ "pos": _lamp_pos[k], "radius": float(lf.get("radius", 92.0)) * w, "warm": float(lf.get("warm", 0.9)) * w })
	var ff: Dictionary = _cfg.get("find_fog", {})
	for at in _find_near:
		_pockets.append({ "pos": (at as Vector2) + Vector2(0, -6), "radius": float(ff.get("radius", 30.0)), "warm": float(ff.get("warm", 0.7)) })
	if _lost_vis > 0.01 and _lost_spot >= 0:
		_pockets.append({ "pos": _lost_spots[_lost_spot] + Vector2(0, -6), "radius": 40.0 * _lost_vis, "warm": 0.5 * _lost_vis })
	if _watch_pocket > 0.01:
		var pk: Dictionary = _watch_cfg.get("pocket", {})
		_pockets.append({ "pos": WorldData.to_vec2(pk.get("pos", [0, -160])), "radius": float(pk.get("radius", 130.0)) * _watch_pocket,
			"warm": float(pk.get("warm", 0.15)) })
	if not _live_shapes.is_empty():
		_live_shapes = _live_shapes.filter(func(n: Variant) -> bool: return is_instance_valid(n))
		for fx in _live_shapes:
			_pockets.append({ "pos": (fx as Node2D).position, "radius": 64.0 * (fx as CanvasItem).modulate.a, "warm": 0.0 })
	if not _floats.is_empty():
		var near := 0
		for f in _floats:
			if near >= 2:
				break
			if (f as Node2D).position.distance_to(kit.player.position) < 260.0:
				_pockets.append({ "pos": (f as Node2D).position + Vector2(0, -6), "radius": float(_float_cfg.get("pocket", 30.0)), "warm": 1.0 })
				near += 1


# ── the day: odd days, today's lost bell ─────────────────────────────────────────────────────────────────────────

func _refresh_day() -> void:
	var day := kit.today()
	if day == _day:
		return
	_day = day
	var od: Dictionary = _cfg.get("odd_days", {})
	_odd = SteamAlmanac.odd_kind(day, int(od.get("every", 6)), int(od.get("salt", 0))) if not od.is_empty() else SteamAlmanac.NONE
	if force_odd >= SteamAlmanac.NONE:
		_odd = force_odd
	_apply_odd_mist()
	_set_floats(_odd == SteamAlmanac.FLOAT)
	_lost_spot = SteamAlmanac.today_spot(day, _lost_spots.size(), _lost_rule) if not _lost_spots.is_empty() else -1
	_lost_guide = ListenGuide.new(_lost_spots[_lost_spot], _lost_cfg.get("listen", {})) if _lost_spot >= 0 else null
	_lost_said = {}
	_lost_on = _lost_wanted()


func _lost_wanted() -> bool:
	return Net.has_discovery(_secret_id) and _lost_out_today()


## Today's lost bell is still out there for us (we have a spot, and haven't picked it up today).
func _lost_out_today() -> bool:
	return _lost_guide != null and not DailyFindDirector._had.has("%s:%s:%d" % ["steamhollow", String(_lost_cfg.get("find", "lost_bell")), _day])


# ── the lost bell ────────────────────────────────────────────────────────────────────────────────────────────────

func _update_lost(delta: float) -> void:
	if not _lost_on or _lost_guide == null or delta <= 0.0 or kit.player.is_sitting() or not kit.companion.is_met():
		_quiet_lost()
		return
	var spot: Vector2 = _lost_guide.bell()
	if kit.player.position.distance_to(spot) > float((_lost_cfg.get("listen", {}) as Dictionary).get("hear_range_high", 560.0)) + 60.0:
		_quiet_lost()
		return
	var r := _lost_guide.update(delta, kit.player.position, kit.player.velocity.length(), kit.companion.position,
		kit.companion.velocity.length(), kit.companion.bond_value())
	_lost_vis = float(r["visible"])
	if bool(r["calm"]):
		kit.companion.issue_command("guide", kit.companion.position, { "hold": true })
	kit.companion.listen_toward(r["target"], float(r["tell"]))
	_lost_tell = true
	for e in r["events"]:
		var key := String(e)
		if (key == "hear" or key == "near") and not _lost_said.has(key):
			_lost_said[key] = true
			kit.hint(String((_lost_cfg.get("lines", {}) as Dictionary).get(key, "")))


func _quiet_lost() -> void:
	_lost_vis = 0.0
	if _lost_tell:
		_lost_tell = false
		kit.companion.listen_toward(Vector2.ZERO, 0.0)


func _on_find_ok(key: String, _spot: int, _coins: int, _item: String, _count: int, _balance: int) -> void:
	if key == String(_lost_cfg.get("find", "lost_bell")):
		_lost_on = false
		_quiet_lost()
		if _lost_spot >= 0:
			kit.companion.delight_at(_lost_spots[_lost_spot])


func _on_find_refused(key: String, _spot: int, reason: String) -> void:
	if key == String(_lost_cfg.get("find", "lost_bell")) and (reason == "given" or reason == "not_today"):
		_lost_on = false
		_quiet_lost()


func _on_secret_found(secret_id: String, _is_new: bool, _with: Array) -> void:
	if secret_id == _secret_id:
		_lost_on = _lost_out_today()   # (the discovery list may catch up a moment later)


# ── steam-watching ───────────────────────────────────────────────────────────────────────────────────────────────

func _update_watch(delta: float) -> void:
	if _shapes == null:
		return
	var watching := kit.player.is_sitting() and _watch_seats.has(kit.player.seat_index())
	if watching and not _watching:
		_say_watch("sit")
	_watching = watching
	_watch_pocket = move_toward(_watch_pocket, 1.0 if watching else 0.0, delta / 3.0)
	var prefer := kit.companion.current_form_species() if kit.companion != null else ""
	for ev in _shapes.update(delta, watching, prefer):
		var at := WorldData.to_vec2(_watch_cfg.get("center", [0, -180])) + (ev["offset"] as Vector2)
		_rise(String(ev["shape"]), at)
		kit.companion.glance_toward(at + Vector2(0, -20))
		if bool(ev["first"]):
			_say_watch("first" if bool(ev["own"]) else "first_other")


func _say_watch(key: String) -> void:
	if _watch_said.has(key) or (key.begins_with("first") and _watch_said.has("first_any")):
		return
	_watch_said[key] = true
	if key.begins_with("first"):
		_watch_said["first_any"] = true
	kit.hint(String((_watch_cfg.get("lines", {}) as Dictionary).get(key, "")))


func _rise(shape: String, at: Vector2) -> void:
	if _atlas == null:
		return
	var names: Array = _watch_cfg.get("shapes", [])
	var i := names.find(shape)
	if i < 0:
		return
	var frame := WorldData.to_vec2(_watch_cfg.get("frame", [32, 28]))
	var fx := SteamShapeFx.new()
	fx.name = "SteamShape"
	var tex := AtlasTexture.new()
	tex.atlas = _atlas
	tex.region = Rect2(Vector2(frame.x * i, 0), frame)
	fx.setup(tex, at, float(_watch_cfg.get("rise", 36.0)), float(_watch_cfg.get("life", 6.0)),
		float(_watch_cfg.get("scale", 1.6)), float(_watch_cfg.get("alpha", 0.55)), _rng.randf() < 0.5)
	kit.scenery.add_child(fx)
	_live_shapes.append(fx)


# ── floating lanterns (a FLOAT day) ──────────────────────────────────────────────────────────────────────────────

func _set_floats(on: bool) -> void:
	for f in _floats:
		if is_instance_valid(f):
			(f as Node).queue_free()
	_floats = []
	if not on or _float_cfg.is_empty():
		return
	var path := String(_float_cfg.get("sprite", ""))
	var tex: Texture2D = load(path) if path != "" and ResourceLoader.exists(path) else null
	for i in int(_float_cfg.get("count", 9)):
		var f := FloatLantern.new()
		f.name = "FloatLantern_%d" % i
		f.setup(tex)
		kit.scenery.add_child(f)
		_floats.append(f)
	_float_acc = FLOAT_STEP
	_place_floats()


func _update_floats(delta: float) -> void:
	if _floats.is_empty():
		return
	_float_acc += delta
	if _float_acc < FLOAT_STEP:
		return
	_float_acc = 0.0
	var c := WorldData.to_vec2(_float_cfg.get("center", [0, 0]))
	var near := kit.player.position.distance_to(c) < 700.0
	for f in _floats:
		(f as Node2D).visible = near
	if near:
		_place_floats()


func _place_floats() -> void:
	var c := WorldData.to_vec2(_float_cfg.get("center", [0, 0]))
	var now := kit.now_ms()
	var n := _floats.size()
	for i in n:
		(_floats[i] as Node2D).position = SteamAlmanac.float_at(i, n, now, c, float(_float_cfg.get("inner", 34.0)),
			float(_float_cfg.get("outer", 92.0)), float(_float_cfg.get("period", 260.0)))


func _maybe_notice_floats(p: Vector2) -> void:
	if _floats.is_empty() or _since_notice < NOTICE_GAP or kit.player.is_sitting():
		return
	var c := WorldData.to_vec2(_float_cfg.get("center", [0, 0]))
	if p.distance_to(c) > float(_float_cfg.get("notice", 220.0)):
		return
	_since_notice = 0.0
	if _rng.randf() < 0.6:
		var f: Node2D = _floats[_rng.randi_range(0, _floats.size() - 1)]
		kit.companion.glance_toward(f.position)


## One shape in the steam: it gathers, rises a little, swells and comes apart. Freed when done.
class SteamShapeFx extends Sprite2D:
	func setup(tex: Texture2D, at: Vector2, rise: float, life: float, size: float, alpha: float, flip: bool) -> void:
		texture = tex
		position = at
		flip_h = flip
		scale = Vector2.ONE * size * 0.9
		modulate = Color(1, 1, 1, 0)
		var tw := create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(self, "modulate:a", alpha, life * 0.3)
		tw.parallel().tween_property(self, "position:y", at.y - rise, life).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "scale", Vector2.ONE * size * 1.15, life)
		tw.parallel().tween_property(self, "modulate:a", 0.0, life * 0.45).set_delay(life * 0.55)
		tw.tween_callback(queue_free)


## A little paper lantern afloat on the Grand Soak: its sprite over a soft warm glow (drawn once; only moved after).
class FloatLantern extends Node2D:
	func setup(tex: Texture2D) -> void:
		if tex != null:
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.position = Vector2(-tex.get_width() * 0.5, -tex.get_height() + 2)
			add_child(s)
		queue_redraw()

	func _draw() -> void:
		SoftGlow.draw(self, Vector2(0, -5), 16.0, Color(1.0, 0.78, 0.45, 0.35), 0.8)
