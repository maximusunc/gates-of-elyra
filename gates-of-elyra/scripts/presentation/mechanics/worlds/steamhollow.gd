extends WorldKitDirector
## STEAMHOLLOW's own director (docs/worlds/steamhollow.md; the world kit's "Your own world director"). Living in a
## bathhouse village lost in fog is finding each other by warmth and by sound. From the spec's `sh_life` block:
##
##   * THE GRAND SOAK: ten places IN the water round the pool's rim (seats, sunk to the chest). While anyone soaks, the
##     mist lifts over the water, wider for every soaker (you and friends, from who is drawn seated, so nothing is sent:
##     SteamVillage.company_radius); everyone in the water leaves a pair of sandals on the edge, so you can tell from the
##     path that somebody's in; and climb out after a real soak and you steam a while as you walk (friends too, on your
##     screen). While you soak, the steam over the water makes SHAPES now and then (SteamShapes), the first your
##     companion's own animal, which lies on the warm stones and watches them go;
##   * HEARING EACH OTHER: someone in the world you can't see. Stand still with your companion settled beside you and it
##     turns its head toward them, ears pricked, the way it listened for the bronze bell (the same ListenGuide, pointed at
##     a person, worked relative to them so it follows them as they move). Walk where it looks and you find each other;
##   * THE FOG BELL: anyone may ring it (Use, or tap it); the server tells everyone in the world (the hook's `ring` ->
##     `rang`). Everyone hears it, carried across the village, every companion turns toward it a while, and the mist
##     shivers back from it (SteamVillage.ripple);
##   * THE WAY-LIGHTS: a lit stone lantern (the kit's lamps, lit for everyone) holds a room of clear air round it, its
##     size following the lamp's own warmth, so a friend's lighting opens the room on your screen too;
##   * THE LOST BELL: once you have found the bronze bell, your companion hears more small sounds. Each day one little
##     glass wind-bell lies lost somewhere in the village (the kit's daily find `lost_bell`, which pays), and your
##     companion listens for it exactly as it listened for the bronze one; close to it you hear it too;
##   * THE MIST's ODD DAYS, never announced (SteamAlmanac): about one day in six the mist draws back (THIN), or little
##     paper lanterns drift on the Grand Soak (FLOAT), the same for everyone.
##
## Cost: a 0.5 s look round (who soaks, whom to listen for, lamps and the lost bell near); per frame only a handful of
## mist pockets, one ListenGuide while it has someone to hear, the steam-shapes counter while you soak, and the floating
## lanterns' positions (at 12 fps, only near the Soak on a float day). Bathers' steam redraws at 12 fps while it lasts.

const STEP := 0.5
const DAY_CHECK := 30.0
const FLOAT_STEP := 1.0 / 12.0
const NOTICE_GAP := 25.0
const HEARD_GAP := 45.0           # s between "the fog bell, off in the mist" lines

var _cfg: Dictionary = {}
var _veil: MistVeil = null
var _veil_wait := 0.0
var _pockets: Array = []          # this frame's own mist pockets [{ pos, radius, warm }]
var _secret_id := "faint_bell"
var _secret_at := Vector2.INF     # the bronze bell, and how far its own listening reaches (left to the secret's director)
var _secret_reach := 0.0

# the Grand Soak
var _soak_cfg: Dictionary = {}
var _soak_seats: Dictionary = {}  # seat index -> true
var _soak_center := Vector2.ZERO
var _soak_r := 0.0                # the clear air over the pool, eased
var _soakers := 0
var _soaking := false             # we're in the water
var _soaked := 0.0                # seconds we've been in, this time
var _remote_soak: Dictionary = {} # peer id -> seconds they've been in
var _sandals: Dictionary = {}     # seat index -> Sprite2D on the edge
var _rings: Dictionary = {}       # seat index -> SoakRing at the waterline
var _soak_said := {}

# steam-watching (while you soak)
var _watch_cfg: Dictionary = {}
var _shapes: SteamShapes = null
var _atlas: Texture2D = null
var _live_shapes: Array = []      # the SteamShapeFx rising now (each holds a little clear air round it)

# hearing each other
var _hear_cfg: Dictionary = {}
var _hear: ListenGuide = null
var _hear_at: Variant = null      # where the person it's listening for is (refreshed each frame while there's one)
var _hear_index := -1
var _hear_tell := false
var _heard_someone := false
var _hear_said := {}

# the fog bell
var _bell_cfg: Dictionary = {}
var _bell_at := Vector2.ZERO
var _bell_node: Node2D = null
var _bell_sprite: Sprite2D = null
var _bell_sound: AudioStreamPlayer2D = null
var _bell_near := false
var _ring_t := -1.0               # seconds since it was rung (the ripple, the companion turning), -1 when quiet
var _since_heard := INF
## How a ring is sent (a smoke test swaps in its own).
var send_ring: Callable = func() -> void: Net.send_world("ring")

# the way-lights
var _lamp_idx: Array = []         # WorldArt index of every stone lantern
var _lamp_pos: Array = []         # their flame positions
var _lamp_near: Array = []        # positions in _lamp_idx of the nearest few (refreshed every STEP)

# the lost bell
var _lost_cfg: Dictionary = {}
var _lost_spots: Array = []
var _lost_rule: Dictionary = {}
var _lost_spot := -1
var _lost_guide: ListenGuide = null
var _lost_on := false             # listening for it now (you've heard the bronze bell, and today's is still out)
var _lost_out := false            # today's is still out there for us
var _lost_vis := 0.0
var _lost_said := {}
var _lost_tell := false           # we last told the companion to listen (so we tell it to stop, once)
var _lost_sounds: Array = []
var _lost_player: AudioStreamPlayer2D = null
var _tinkle_in := 0.0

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
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	_cfg = data.get("sh_life", {})
	if _cfg.is_empty():
		return
	var secret: Dictionary = data.get("secret", {})
	_secret_id = String(secret.get("id", "faint_bell"))
	if secret.has("position"):
		_secret_at = WorldData.to_vec2(secret["position"])
		_secret_reach = float((secret.get("reveal", {}) as Dictionary).get("hear_range_high", 900.0)) + 80.0
	_configure_soak()
	_configure_hearing()
	_configure_bell()
	_configure_lamps(data)
	_configure_lost(data)
	_float_cfg = _cfg.get("odd_days", {}).get("float", {})
	_refresh_day()


# ── tests ────────────────────────────────────────────────────────────────────────────────────────────────────────

## Today's odd kind.
func odd_kind() -> int:
	return _odd


## Force an odd day (tests, screenshots): SteamAlmanac.NONE / THIN / FLOAT.
func set_odd(kind: int) -> void:
	force_odd = kind
	_day = -2147483648
	_refresh_day()


func lost_spot() -> int:
	return _lost_spot


func lost_listening() -> bool:
	return _lost_on


func pockets() -> Array:
	return _pockets


func floats() -> Array:
	return _floats


func shapes() -> SteamShapes:
	return _shapes


func soakers() -> int:
	return _soakers


func soak_radius() -> float:
	return _soak_r


## The seats in the Grand Soak whose sandals show on the edge now.
func sandals_out() -> Array:
	var out: Array = []
	for i in _sandals:
		if (_sandals[i] as CanvasItem).visible:
			out.append(i)
	return out


## Who the companion is listening for: the index into the drawn players' positions, or -1.
func hearing_index() -> int:
	return _hear_index


func hearing_tell() -> bool:
	return _hear_tell


func bell_ringing() -> bool:
	return _ring_t >= 0.0


func update(delta: float) -> void:
	if _cfg.is_empty():
		return
	_find_veil(delta)
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_refresh_day()
	_acc += delta
	_since_heard += delta
	if _acc >= STEP:
		_acc = 0.0
		look_round()
	_update_soak(delta)
	_update_watch(delta)
	_update_lost(delta)
	_update_hearing(delta)
	_update_bell(delta)   # last: a bell just rung has the companion's ears
	_update_floats(delta)
	_build_pockets()


## The half-second look round: who's in the Soak, whom to listen for, which lamps are near, whether the lost bell is.
func look_round() -> void:
	var p := kit.player.position
	_count_soakers()
	_pick_hearing(p)
	var lf: Dictionary = _cfg.get("lamp_fog", {})
	_lamp_near = SteamAlmanac.nearest(_lamp_pos, p, float(lf.get("within", 560.0)), int(lf.get("max", 4)))
	place_look()
	_lost_out = _lost_guide != null and not DailyFindDirector.had_today("steamhollow", String(_lost_cfg.get("find", "lost_bell")), _day)
	_lost_on = _lost_out and Net.has_discovery(_secret_id)
	_since_notice += STEP
	_maybe_notice_floats(p)


# ── the mist ─────────────────────────────────────────────────────────────────────────────────────────────────────

## The veil is laid after the kit is configured, so find it on the first frames, then add our pockets to the world's own.
func _find_veil(delta: float) -> void:
	if _veil != null or _veil_wait > 3.0:
		return
	_veil_wait += delta
	var v := kit.host.get_node_or_null("MistVeil") if kit.host != null else null
	if not (v is MistVeil):
		return
	_veil = v
	_veil.add_pockets(pockets)
	_apply_odd_mist()


## A THIN day: the mist draws back (its clear circle and fade grow, and it isn't as thick).
func _apply_odd_mist() -> void:
	if _veil == null or _thin_applied or _odd != SteamAlmanac.THIN:
		return
	var thin: Dictionary = _cfg.get("odd_days", {}).get("thin", {})
	_thin_applied = true
	_veil.set_reach(float(thin.get("clear_radius", 72.0)), float(thin.get("fade_radius", 280.0)), float(thin.get("density", 0.72)))


func _build_pockets() -> void:
	_pockets = []
	if _ring_t >= 0.0:
		var rp: Dictionary = _bell_cfg.get("ripple", {})
		var r := SteamVillage.ripple(_ring_t, float(rp.get("seconds", 7.0)), float(rp.get("radius", 240.0)))
		if r.y > 0.0:
			_pockets.append({ "pos": _bell_at + Vector2(0, -12), "radius": r.x * sqrt(r.y), "warm": float(rp.get("warm", 0.35)) * r.y })
	if _soak_r > 1.0:
		_pockets.append({ "pos": _soak_center, "radius": _soak_r, "warm": float((_soak_cfg.get("pocket", {}) as Dictionary).get("warm", 0.18)) })
	if _lost_vis > 0.01 and _lost_spot >= 0:
		_pockets.append({ "pos": _lost_spots[_lost_spot] + Vector2(0, -6), "radius": 40.0 * _lost_vis, "warm": 0.5 * _lost_vis })
	var lf: Dictionary = _cfg.get("lamp_fog", {})
	for k in _lamp_near:
		var w := kit.world_art.prop_warmth(int(_lamp_idx[k]))
		if w > 0.02:
			_pockets.append({ "pos": _lamp_pos[k], "radius": float(lf.get("radius", 118.0)) * w, "warm": float(lf.get("warm", 0.9)) * w })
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
	look_round()


# ── the Grand Soak ───────────────────────────────────────────────────────────────────────────────────────────────

func _configure_soak() -> void:
	_soak_cfg = _cfg.get("soak", {})
	_watch_cfg = _cfg.get("steam_watch", {})
	if _soak_cfg.is_empty() or kit.seats == null:
		return
	_soak_center = WorldData.to_vec2(_soak_cfg.get("center", [0, 0]))
	var seats: SeatLogic = kit.seats.ensure_seats()
	var prefix := String(_soak_cfg.get("seat_prefix", "sh_soak_"))
	var path := String(_soak_cfg.get("sandals", ""))
	var tex: Texture2D = load(path) if path != "" and ResourceLoader.exists(path) else null
	for i in seats.size():
		var s := seats.seat(i)
		if not String(s.get("id", "")).begins_with(prefix):
			continue
		_soak_seats[i] = true
		kit.seats.quiet_seats[i] = true   # getting in says the Soak's own line instead
		var at: Vector2 = s["at"]
		var off: Vector2 = s["off"]
		if tex != null:
			var sp := Sprite2D.new()
			sp.name = "SoakSandals_%d" % i
			sp.texture = tex
			sp.offset = Vector2(0, -tex.get_height() * 0.5)
			HiArt.fit(sp)
			sp.position = off + (at - off).normalized() * 6.0
			sp.visible = false
			kit.scenery.add_child(sp)
			_sandals[i] = sp
		var ring := SoakRing.new()
		ring.ink = tex != null and HiArt.scale_of(path) < 1.0
		ring.name = "SoakRing_%d" % i
		ring.position = at + Vector2(0, 1)
		ring.visible = false
		kit.scenery.add_child(ring)
		_rings[i] = ring
	if not _watch_cfg.is_empty():
		_shapes = SteamShapes.new(_watch_cfg, _rng.randi())
		var apath := String(_watch_cfg.get("atlas", ""))
		if apath != "" and ResourceLoader.exists(apath):
			_atlas = load(apath)


## Who's in the water now: us, and friends drawn sitting on a soak seat. Their sandals and waterline rings show; a
## friend who climbs out after a real soak steams a while; and the count sets how far the mist lifts.
func _count_soakers() -> void:
	if _soak_seats.is_empty():
		return
	var taken := {}
	if _soaking:
		taken[kit.player.seat_index()] = true
	var still := {}
	if kit.presence != null:
		for r in kit.presence.remote_seated():
			var i := int(r["seat"])
			if not _soak_seats.has(i):
				continue
			taken[i] = true
			var id := String(r["id"])
			still[id] = true
			_remote_soak[id] = float(_remote_soak.get(id, 0.0)) + STEP
	for id in _remote_soak.keys():
		if still.has(id):
			continue
		var steam := SteamVillage.steams(float(_remote_soak[id]), float(_soak_cfg.get("warm_after", 20.0)), float(_soak_cfg.get("steam_seconds", 120.0)))
		_remote_soak.erase(id)
		if steam > 0.0 and kit.presence != null:
			_steam_on(kit.presence.peer_avatar(id), steam)
	var before := _soakers
	_soakers = taken.size()
	for i in _sandals:
		(_sandals[i] as CanvasItem).visible = taken.has(i)
	for i in _rings:
		(_rings[i] as CanvasItem).visible = taken.has(i)
	if _soaking and _soakers >= 2 and before < 2:
		_say_soak("company")


func _update_soak(delta: float) -> void:
	if _soak_seats.is_empty():
		return
	var soaking := kit.player.is_sitting() and _soak_seats.has(kit.player.seat_index())
	if soaking and not _soaking:
		_soaking = true
		_soaked = 0.0
		_say_soak("in")
		_count_soakers()
	elif not soaking and _soaking:
		_soaking = false
		var steam := SteamVillage.steams(_soaked, float(_soak_cfg.get("warm_after", 20.0)), float(_soak_cfg.get("steam_seconds", 120.0)))
		if steam > 0.0:
			_steam_on(kit.player, steam)
			_say_soak("out")
		_count_soakers()
	if _soaking:
		_soaked += delta
	var pk: Dictionary = _soak_cfg.get("pocket", {})
	var most := float(pk.get("max", 250.0))
	var want := SteamVillage.company_radius(_soakers, float(pk.get("base", 96.0)), float(pk.get("per", 44.0)), most)
	if want != _soak_r:
		_soak_r = SteamVillage.ease_toward(_soak_r, want, delta, most, float(pk.get("rise", 4.0)), float(pk.get("fall", 40.0)))


func _say_soak(key: String) -> void:
	if _soak_said.has(key):
		return
	_soak_said[key] = true
	kit.hint(String((_soak_cfg.get("lines", {}) as Dictionary).get(key, "")))


## Steam rising off someone who's just climbed out of the Soak (us, or a friend on our screen), for `seconds`.
func _steam_on(who: Node2D, seconds: float) -> void:
	if who == null or not is_instance_valid(who):
		return
	var old := who.get_node_or_null("BatherSteam")
	if old != null:
		old.queue_free()
		old.name = "BatherSteamOld"
	var s := BatherSteam.new()
	s.name = "BatherSteam"
	s.setup(seconds)
	who.add_child(s)


# ── steam-watching (while you soak) ──────────────────────────────────────────────────────────────────────────────

func _update_watch(delta: float) -> void:
	if _shapes == null:
		return
	var prefer := kit.companion.current_form_species() if kit.companion != null else ""
	for ev in _shapes.update(delta, _soaking, prefer):
		# over the water in front of you, between where you sit and the middle of the pool
		var mid := WorldData.to_vec2(_watch_cfg.get("center", [0, -180]))
		var at := kit.player.position.lerp(mid, float(_watch_cfg.get("toward", 0.55))) + (ev["offset"] as Vector2)
		_rise(String(ev["shape"]), at)
		kit.companion.glance_toward(at + Vector2(0, -20))
		if bool(ev["first"]):
			_say_watch("first" if bool(ev["own"]) else "first_other")


func _say_watch(key: String) -> void:
	if _soak_said.has("first_shape"):
		return
	_soak_said["first_shape"] = true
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
	fx.setup(tex, at, float(_watch_cfg.get("rise", 34.0)), float(_watch_cfg.get("life", 7.0)),
		float(_watch_cfg.get("scale", 2.4)), float(_watch_cfg.get("alpha", 0.95)), _rng.randf() < 0.5)
	kit.scenery.add_child(fx)
	_live_shapes.append(fx)


# ── hearing each other ───────────────────────────────────────────────────────────────────────────────────────────

func _configure_hearing() -> void:
	_hear_cfg = _cfg.get("hearing", {})
	if not _hear_cfg.is_empty():
		_hear = ListenGuide.new(Vector2.ZERO, _hear_cfg.get("listen", {}))


## Whom to listen for: the nearest person you can't see but your companion can hear (its range grows with the bond).
func _pick_hearing(p: Vector2) -> void:
	if _hear == null or kit.presence == null:
		return
	var others: Array = kit.presence.remote_player_positions()
	var meet := float(_hear_cfg.get("meet", 80.0))
	if _heard_someone and not _hear_said.has("meet"):
		for o in others:
			if (o as Vector2).distance_to(p) <= meet:
				_hear_said["meet"] = true
				kit.hint(String((_hear_cfg.get("lines", {}) as Dictionary).get("meet", "")))
				kit.companion.delight_at(o)
				break
	var i := SteamVillage.unseen_nearest(p, others, float(_hear_cfg.get("sight", 170.0)), _hear.hear_range(kit.companion.bond_value()))
	if i != _hear_index:
		_hear.reset()
	_hear_index = i
	_hear_at = others[i] if i >= 0 else null


## The companion's ears belong to the loudest thing first: the bronze bell (the secret's own director), then the fog
## bell just rung, then today's lost bell; only then to people.
func _ears_free() -> bool:
	if _ring_t >= 0.0 or _lost_tell or not kit.companion.is_met():
		return false
	return Net.has_discovery(_secret_id) or kit.player.position.distance_to(_secret_at) > _secret_reach


func _update_hearing(delta: float) -> void:
	if _hear == null or _hear_index < 0 or delta <= 0.0 or not _ears_free():
		_quiet_hearing()
		return
	var others: Array = kit.presence.remote_player_positions()
	if _hear_index >= others.size():
		_quiet_hearing()
		return
	var at: Vector2 = others[_hear_index]
	_hear_at = at
	# Worked relative to the person, so the guide's "bell" stays at its origin while they walk about.
	var r := _hear.update(delta, kit.player.position - at, kit.player.velocity.length(), kit.companion.position - at,
		kit.companion.velocity.length(), kit.companion.bond_value())
	if bool(r["calm"]) and not kit.player.is_sitting():
		kit.companion.issue_command("guide", kit.companion.position, { "hold": true })
	var tell := float(r["tell"])
	kit.companion.listen_toward((r["target"] as Vector2) + at, tell)
	_hear_tell = tell > 0.0
	for e in r["events"]:
		if String(e) == "hear":
			_heard_someone = true
			if not _hear_said.has("hear"):
				_hear_said["hear"] = true
				kit.hint(String((_hear_cfg.get("lines", {}) as Dictionary).get("hear", "")))


func _quiet_hearing() -> void:
	if _hear_tell:
		_hear_tell = false
		if not _lost_tell and _ring_t < 0.0:
			kit.companion.listen_toward(Vector2.ZERO, 0.0)


# ── the fog bell ─────────────────────────────────────────────────────────────────────────────────────────────────

func _configure_bell() -> void:
	_bell_cfg = _cfg.get("fog_bell", {})
	if _bell_cfg.is_empty():
		return
	_bell_at = WorldData.to_vec2(_bell_cfg.get("at", [0, 0]))
	_bell_node = Node2D.new()
	_bell_node.name = "FogBell"
	_bell_node.position = _bell_at + Vector2(0, -1)
	kit.scenery.add_child(_bell_node)
	var path := String(_bell_cfg.get("bell", ""))
	if path != "" and ResourceLoader.exists(path):
		_bell_sprite = Sprite2D.new()
		_bell_sprite.texture = load(path)
		_bell_sprite.centered = false
		_bell_sprite.offset = Vector2(-_bell_sprite.texture.get_width() * 0.5, 0)   # hung from its crown
		HiArt.fit(_bell_sprite)
		_bell_sprite.position = WorldData.to_vec2(_bell_cfg.get("hang", [0, -26]))
		_bell_node.add_child(_bell_sprite)
	var spath := String(_bell_cfg.get("sound", ""))
	if spath != "" and ResourceLoader.exists(spath):
		_bell_sound = AudioStreamPlayer2D.new()
		_bell_sound.name = "Note"
		_bell_sound.stream = load(spath)
		_bell_sound.max_distance = float(_bell_cfg.get("max_distance", 3400.0))
		_bell_sound.attenuation = 0.6   # carries: soft far off, never quite gone
		_bell_sound.position = Vector2(0, -20)
		_bell_node.add_child(_bell_sound)
	kit.interactables.append({
		"pos": _bell_at, "label": String(_bell_cfg.get("label", "the fog bell")), "id": "sh_fog_bell", "tags": ["old", "metal"],
		"kind": "prop", "render_index": -1, "lore": String(_bell_cfg.get("lore", "")), "affordances": {}, "form_effects": {},
		"flare": false, "sh_fog_bell": true, "prompt": String(_bell_cfg.get("prompt", "Ring")),
		"reach": float(_bell_cfg.get("reach", 50.0)) + 10.0,
	})


func on_entry(entry: Dictionary) -> bool:
	if not entry.has("sh_fog_bell"):
		return false
	_ask_ring()
	return true


func place_action() -> Dictionary:
	if _bell_near and not _bell_cfg.is_empty() and not kit.player.is_sitting():
		return { "verb": String(_bell_cfg.get("prompt", "Ring")), "icon": "sh_glass_bell", "rank": 1 }
	return {}


func place_look() -> void:
	_bell_near = kit.player.position.distance_to(_bell_at) <= float(_bell_cfg.get("reach", 50.0))


func place_use() -> void:
	_ask_ring()


func _ask_ring() -> void:
	if kit.player.position.distance_to(_bell_at) > float(_bell_cfg.get("reach", 50.0)) + 10.0:
		kit.hint(String((_bell_cfg.get("lines", {}) as Dictionary).get("away", "")))
		return
	send_ring.call()


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"rang":
			ring(String(payload.get("by", "")) == Net.local_id())
		"ring_refused":
			var reason := String(payload.get("reason", ""))
			kit.hint(String((_bell_cfg.get("lines", {}) as Dictionary).get(reason, "")))


## The fog bell rings (anyone's ring, the server's word): it swings and sounds, the mist shivers back from it, and our
## companion turns toward it a while. `mine`: we rang it.
func ring(mine: bool) -> void:
	_ring_t = 0.0
	if _bell_sprite != null:
		var tw := _bell_sprite.create_tween().set_trans(Tween.TRANS_SINE)
		_bell_sprite.rotation = 0.0
		for k in [0.26, -0.2, 0.14, -0.08, 0.04, 0.0]:
			tw.tween_property(_bell_sprite, "rotation", float(k), 0.32)
	if _bell_sound != null and _bell_sound.stream != null:
		var db := float(_bell_cfg.get("volume_db", -4.0)) + Music.sound_offset_db()
		if db > -60.0:
			_bell_sound.volume_db = db
			_bell_sound.play()
	var lines: Dictionary = _bell_cfg.get("lines", {})
	if mine:
		kit.hint(String(lines.get("rang", "")))
	elif _since_heard >= HEARD_GAP:
		_since_heard = 0.0
		kit.hint(String(lines.get("heard", "")))


func _update_bell(delta: float) -> void:
	if _ring_t < 0.0:
		return
	_ring_t += delta
	var listen := float(_bell_cfg.get("listen_seconds", 6.0))
	var seconds := maxf(listen, float((_bell_cfg.get("ripple", {}) as Dictionary).get("seconds", 7.0)))
	if _ring_t >= seconds:
		_ring_t = -1.0
		kit.companion.listen_toward(Vector2.ZERO, 0.0)
		return
	if _ring_t < listen and kit.companion.is_met() and (Net.has_discovery(_secret_id) or kit.player.position.distance_to(_secret_at) > _secret_reach):
		kit.companion.listen_toward(_bell_at + Vector2(0, -16), 1.0 - smoothstep(listen * 0.7, listen, _ring_t))


# ── the way-lights ───────────────────────────────────────────────────────────────────────────────────────────────

func _configure_lamps(data: Dictionary) -> void:
	# the stone lanterns (the kit's lamps): their WorldArt index is their place in the props
	var types: Array = LampRound.types_of(data.get("hangout", {}).get("lamps", {}))
	var props: Array = data.get("props", [])
	for i in props.size():
		var p: Dictionary = props[i]
		if types.has(String(p.get("type", ""))):
			_lamp_idx.append(i)
			_lamp_pos.append(WorldData.to_vec2(p["position"]) + Vector2(0, -12))


# ── the lost bell ────────────────────────────────────────────────────────────────────────────────────────────────

func _configure_lost(data: Dictionary) -> void:
	_lost_cfg = _cfg.get("lost_bell", {})
	for f in data.get("hangout", {}).get("daily_finds", []):
		if f is Dictionary and String(f.get("key", "")) == String(_lost_cfg.get("find", "lost_bell")):
			for s in f.get("spots", []):
				_lost_spots.append(WorldData.to_vec2(s))
			_lost_rule = f.get("rule", {})
	for path in _lost_cfg.get("sounds", []):
		if ResourceLoader.exists(String(path)):
			_lost_sounds.append(load(String(path)))
	if not _lost_sounds.is_empty():
		_lost_player = AudioStreamPlayer2D.new()
		_lost_player.name = "LostBellTinkle"
		_lost_player.max_distance = float(_lost_cfg.get("ring_within", 120.0)) * 2.0
		kit.scenery.add_child(_lost_player)


func _update_lost(delta: float) -> void:
	_tinkle(delta)
	if not _lost_on or _lost_guide == null or delta <= 0.0 or kit.player.is_sitting() or not kit.companion.is_met() \
			or _ring_t >= 0.0:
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


## Close to today's lost bell you can hear it too: a faint glassy note now and then (whether or not you've found the
## bronze bell; your companion just hears it from much further off).
func _tinkle(delta: float) -> void:
	if _lost_player == null or not _lost_out or _lost_spot < 0:
		return
	var spot: Vector2 = _lost_spots[_lost_spot]
	if kit.player.position.distance_to(spot) > float(_lost_cfg.get("ring_within", 120.0)):
		return
	_tinkle_in -= delta
	if _tinkle_in > 0.0:
		return
	var every: Array = _lost_cfg.get("ring_every", [2.5, 5.0])
	_tinkle_in = _rng.randf_range(float(every[0]), float(every[1]))
	var db := float(_lost_cfg.get("volume_db", -14.0)) + Music.sound_offset_db()
	if db <= -60.0:
		return
	_lost_player.position = spot + Vector2(0, -6)
	_lost_player.stream = _lost_sounds[_rng.randi() % _lost_sounds.size()]
	_lost_player.volume_db = db
	_lost_player.play()


func _quiet_lost() -> void:
	_lost_vis = 0.0
	if _lost_tell:
		_lost_tell = false
		kit.companion.listen_toward(Vector2.ZERO, 0.0)


func _on_find_ok(key: String, _spot: int, _coins: int, _item: String, _count: int, _balance: int) -> void:
	if key == String(_lost_cfg.get("find", "lost_bell")):
		_lost_on = false
		_lost_out = false
		_quiet_lost()
		if _lost_spot >= 0:
			kit.companion.delight_at(_lost_spots[_lost_spot])


func _on_find_refused(key: String, _spot: int, reason: String) -> void:
	if key == String(_lost_cfg.get("find", "lost_bell")) and (reason == "given" or reason == "not_today"):
		_lost_on = false
		_lost_out = false
		_quiet_lost()


func _on_secret_found(secret_id: String, _is_new: bool, _with: Array) -> void:
	if secret_id == _secret_id:
		_lost_on = _lost_out   # (the discovery list may catch up a moment later)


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
		(_floats[i] as Node2D).position = SteamAlmanac.float_at(i, n, now, c, float(_float_cfg.get("inner", 30.0)),
			float(_float_cfg.get("outer", 84.0)), float(_float_cfg.get("period", 260.0)))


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
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		position = at
		flip_h = flip
		scale = Vector2.ONE * size * 0.9
		modulate = Color(1, 1, 1, 0)
		var tw := create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(self, "modulate:a", alpha, life * 0.3)
		tw.parallel().tween_property(self, "position:y", at.y - rise, life).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "scale", Vector2.ONE * size * 1.12, life)
		tw.parallel().tween_property(self, "modulate:a", 0.0, life * 0.4).set_delay(life * 0.6)
		tw.tween_callback(queue_free)


## A little paper lantern afloat on the Grand Soak: its sprite over a soft warm glow (drawn once; only moved after).
class FloatLantern extends Node2D:
	func setup(tex: Texture2D) -> void:
		if tex != null:
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			HiArt.fit(s)
			s.position = Vector2(-tex.get_width() * 0.5, -tex.get_height()) * s.scale + Vector2(0, 2)
			add_child(s)
		queue_redraw()

	func _draw() -> void:
		SoftGlow.draw(self, Vector2(0, -5), 16.0, Color(1.0, 0.78, 0.45, 0.35), 0.8)


## The waterline round someone sitting in the Soak: a pale ring of disturbed water just in front of them (y-sorted a
## pixel below the sitter, so it lies over their middle). Drawn once.
class SoakRing extends Node2D:
	var ink := false      # an ink wash world: two quick strokes of the brush

	func _ready() -> void:
		queue_redraw()

	func _draw() -> void:
		if ink:
			for r in [[8.0, 0.1, 0.62, 1.1, 0.75], [8.0, 0.75, 0.97, 0.7, 0.5], [11.5, 0.2, 0.5, 0.8, 0.45], [11.5, 0.62, 0.85, 0.6, 0.35]]:
				var pts := PackedVector2Array()
				for i in 10:
					var a := PI * lerpf(r[1], r[2], i / 9.0)
					pts.append(Vector2(cos(a) * r[0], sin(a) * r[0] * 0.42 - 1.0))
				draw_polyline(pts, Color(0.10, 0.27, 0.31, r[4]), r[3], true)
			return
		SoftGlow.draw(self, Vector2(0, -1), 12.0, Color(0.86, 0.98, 0.96, 0.32), 0.7)
		draw_arc(Vector2(0, -1), 7.5, 0.15, PI - 0.15, 14, Color(0.92, 1.0, 0.98, 0.75), 1.0)
		draw_arc(Vector2(0, 0), 10.5, 0.35, PI - 0.35, 14, Color(0.82, 0.96, 0.94, 0.4), 1.0)


## Steam rising off a bather who has just climbed out of the Soak: a few soft puffs from the shoulders, fading over
## `seconds` (the last third thins out). Redrawn at 12 fps while it lasts, then freed.
class BatherSteam extends Node2D:
	const FPS := 12.0
	var _left := 0.0
	var _total := 1.0
	var _t := 0.0
	var _acc := 0.0

	func setup(seconds: float) -> void:
		_left = seconds
		_total = maxf(1.0, seconds)
		z_index = 1

	func _process(delta: float) -> void:
		_left -= delta
		if _left <= 0.0:
			queue_free()
			return
		_t += delta
		_acc += delta
		if _acc >= 1.0 / FPS:
			_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		var fade := clampf(_left / (_total / 3.0), 0.0, 1.0)
		for k in 4:
			var ph := fposmod(_t / 2.4 + float(k) / 4.0, 1.0)
			var x := sin(ph * 5.0 + float(k) * 2.1) * 3.0 + (float(k) - 1.5) * 2.5
			var a := 0.8 * sin(ph * PI) * fade
			SoftGlow.draw(self, Vector2(x, -12.0 - ph * 24.0), 5.0 + ph * 9.0, Color(1.0, 0.99, 0.97, a), 0.9)
