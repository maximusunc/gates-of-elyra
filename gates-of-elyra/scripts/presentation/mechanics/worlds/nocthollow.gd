extends WorldKitDirector
## NOCTHOLLOW's own director (docs/worlds/nocthollow.md): the parts of living on the planet the world kit doesn't
## already do from the spec. Everything else (the Starfall circle, the singing crystals, the waylights, the star-bed,
## the pickups, the daily finds, lying back on the Rise) is the kit's, switched on by the spec's blocks. This file
## only composes existing pieces; nothing here is sent, so every bit of it is presentation.
##
##   * THE MERE'S BRIGHT NIGHTS (`nh.bright`): about one UTC day in six (NhSky.bright, the same DayClock rule as the
##     mere-drop's daily find, so the two always come together), every lily-light on the Mere opens wide and blazes
##     (WorldArt.set_prop_warm, with the lily's `warm` light). Never announced: the first time you come near the water
##     on such a night, one quiet line, and your companion turns to look.
##   * FALLING STARS (`nh.stars`): while your own sky has come down close (lying on the Rise's moss beds: the kit's
##     Deep Night, `hangout.deep_night`), a star falls now and then. The first each visit falls toward where today's
##     star-mote landed, and says which way; your companion's eyes follow every one.
##   * BRUSHING THE BLOOMS (`nh.brush`): your companion, and every friend's, lights the lumen-blooms it trots past
##     (WorldArt.flare_interactable, locally, on every screen alike: NhBrush says which, with a rest between).
##
## Cost: a timer per frame. Every STEP s, a few grid reads per companion near you (NhBrush); every DAY_CHECK s, the UTC
## day. While a star falls, one small node redraws for about a second.

const STEP := 0.3
const DAY_CHECK := 30.0
const BRUSH_NEAR := 420.0        # px: only companions this near you brush (what you could see)
const SEEN_STEP := 1.0
const FALL_SECONDS := 1.1

var _clock := 0.0
var _acc := 0.0
var _day_acc := 0.0
var _seen_acc := 0.0
var _world := ""

# bright nights
var _bright_cfg: Dictionary = {}
var _lilies: Array = []          # render indices of the Mere's lily-lights
var _bright := false
var _day := -2147483648
var _said_bright := false

# falling stars
var _stars_cfg: Dictionary = {}
var _star_wait := -1.0           # s until the next star falls (counting only while the sky is close)
var _stars_seen := 0
var _mote_spots: Array = []
var _mote_rule: Dictionary = {}
var _mote_key := ""
var _rng := RandomNumberGenerator.new()

# brushing blooms
var _brush: NhBrush = null
var _bloom_index: Array = []     # NhBrush index -> render index


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()


func configure(data: Dictionary) -> void:
	_world = String(data.get("world_id", ""))
	var nh: Dictionary = data.get("nh", {})
	var props: Array = data.get("props", [])
	# bright nights: the Mere's lily-lights, by their place in the props (WorldArt's render indices)
	_bright_cfg = nh.get("bright", {})
	_lilies = []
	var lily_type := String(_bright_cfg.get("lilies", ""))
	# brushing: the blooms a companion lights as it passes
	var brush_cfg: Dictionary = nh.get("brush", {})
	var brush_types: Array = brush_cfg.get("types", [])
	var pts: Array = []
	_bloom_index = []
	for i in props.size():
		var t := String((props[i] as Dictionary).get("type", ""))
		if lily_type != "" and t == lily_type:
			_lilies.append(i)
		if brush_types.has(t) and bool((props[i] as Dictionary).get("flare", false)):
			pts.append(WorldData.to_vec2(props[i]["position"]))
			_bloom_index.append(i)
	_brush = NhBrush.from_points(pts, float(brush_cfg.get("radius", 12.0)), float(brush_cfg.get("cooldown", 25.0))) if not pts.is_empty() else null
	# falling stars: today's star-mote, from the kit's daily find of that key
	_stars_cfg = nh.get("stars", {})
	_mote_key = String(_stars_cfg.get("find", ""))
	_mote_spots = []
	_mote_rule = {}
	for f in (data.get("hangout", {}) as Dictionary).get("daily_finds", []):
		if f is Dictionary and String((f as Dictionary).get("key", "")) == _mote_key:
			for p in (f as Dictionary).get("spots", []):
				_mote_spots.append(WorldData.to_vec2(p))
			_mote_rule = (f as Dictionary).get("rule", {})
	_star_wait = float(_stars_cfg.get("first_after", 4.0))
	_day = -2147483648
	_refresh_day()


## Whether tonight is a bright night (tests).
func is_bright() -> bool:
	return _bright


## The lily-lights' render indices (tests).
func lilies() -> Array:
	return _lilies


## Stars that have fallen for you this visit (tests).
func stars_seen() -> int:
	return _stars_seen


## Where today's star-mote lies, or null when there's none (tests, and the first star's aim).
func mote_today() -> Variant:
	if _mote_spots.is_empty():
		return null
	var live: Array = DayClock.pick(kit.today(), _mote_spots.size(), _mote_rule)
	return _mote_spots[int(live[0])] if not live.is_empty() else null


func update(delta: float) -> void:
	_clock += delta
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_refresh_day()
	_update_stars(delta)
	if _bright and not _said_bright:
		_seen_acc += delta
		if _seen_acc >= SEEN_STEP:
			_seen_acc = 0.0
			_maybe_see_bright()
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	_brush_blooms()


# ---- the Mere's bright nights ----

func _refresh_day() -> void:
	_day_acc = 0.0
	var day := kit.today()
	if day == _day:
		return
	_day = day
	set_bright(not _bright_cfg.is_empty() and NhSky.bright(day, _bright_cfg.get("rule", {})))


## Open the lily-lights wide (or let them settle back). Called on a new UTC day; tests call it directly.
func set_bright(on: bool) -> void:
	var was := _bright
	_bright = on
	if not on and not was:
		return   # an ordinary night, and the lilies are already resting
	for i in _lilies:
		kit.world_art.set_prop_warm(int(i), 1.0 if on else 0.0)


func _maybe_see_bright() -> void:
	var mere := WorldData.to_vec2(_bright_cfg.get("mere", [0, 0]))
	if kit.player.position.distance_to(mere) > float(_bright_cfg.get("near", 500.0)):
		return
	_said_bright = true
	kit.hint(String((_bright_cfg.get("lines", {}) as Dictionary).get("seen", "")))
	if kit.companion.is_met():
		kit.companion.glance_toward(mere)


# ---- falling stars, over the far night ----

func _sky_level() -> float:
	return float(kit.host.deep_night_level()) if kit.host != null and kit.host.has_method("deep_night_level") else 0.0


func _update_stars(delta: float) -> void:
	if _stars_cfg.is_empty() or _sky_level() < float(_stars_cfg.get("at_level", 0.85)):
		if _stars_seen == 0:
			_star_wait = float(_stars_cfg.get("first_after", 4.0))
		return
	_star_wait -= delta
	if _star_wait > 0.0:
		return
	var span: Array = _stars_cfg.get("every", [12.0, 28.0])
	_star_wait = _rng.randf_range(float(span[0]), float(span[1]))
	fall_star()


## A star falls across your view. The first each visit heads toward today's star-mote and says which way.
func fall_star() -> void:
	var view := ViewCull.visible_world_rect(kit.player, 0.0)
	var center := kit.player.position
	var half := view.size * 0.5 if view.has_area() else Vector2(320, 180)
	var lines: Dictionary = _stars_cfg.get("lines", {})
	var toward := center + Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.2, 1.0)) * 100.0
	var line := ""
	var mote: Variant = mote_today()
	if _stars_seen == 0 and mote != null:
		toward = mote
		var way := NhSky.compass(center, mote)
		var found := DailyFindDirector._had.has("%s:%s:%d" % [_world, _mote_key, kit.today()])
		line = String(lines.get("first_found" if found else "first", "")) % way if way != "" else ""
	elif _stars_seen > 0:
		var again: Array = lines.get("again", [])
		if not again.is_empty() and _stars_seen < 4:
			line = String(again[_rng.randi() % again.size()])
	_stars_seen += 1
	var path := NhSky.streak(center, toward, half)
	var streak := FallingStar.new()
	streak.name = "NhFallingStar"
	streak.setup(path[0], path[1], FALL_SECONDS)
	kit.scenery.add_child(streak)
	if line != "":
		kit.hint(line)
	if kit.companion.is_met():
		kit.companion.glance_toward(path[1])


# ---- companions brushing the blooms ----

func _brush_blooms() -> void:
	if _brush == null:
		return
	var me := kit.player.position
	if kit.companion.is_met():
		_brush_at(kit.companion.position)
	if kit.presence != null:
		for a in kit.presence.remote_actors():
			if is_instance_valid(a) and not (a is PlayerView) and (a as Node2D).position.distance_to(me) <= BRUSH_NEAR:
				_brush_at((a as Node2D).position)


func _brush_at(p: Vector2) -> void:
	for i in _brush.touch(p, _clock):
		kit.world_art.flare_interactable(int(_bloom_index[int(i)]))


## A falling star: a bright head and a fading tail drawn along its path, then gone. Above everything in the scenery;
## it redraws only for the second it falls.
class FallingStar extends Node2D:
	var _from := Vector2.ZERO
	var _to := Vector2.ZERO
	var _t := 0.0
	var _dur := 1.0

	func setup(from: Vector2, to: Vector2, seconds: float) -> void:
		_from = from
		_to = to
		_dur = maxf(0.2, seconds)
		z_index = 60
		z_as_relative = false

	func _process(delta: float) -> void:
		_t += delta
		if _t >= _dur + 0.35:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_t / _dur, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 2.0)               # quick, then easing out
		var head := _from.lerp(_to, e)
		var fade := 1.0 - clampf((_t - _dur) / 0.35, 0.0, 1.0)
		var tail := 0.4                                   # of the path behind the head
		var n := 12
		for k in n:
			var a := maxf(0.0, e - tail * float(k + 1) / float(n))
			var b := maxf(0.0, e - tail * float(k) / float(n))
			var alpha := (1.0 - float(k) / float(n)) * 0.85 * fade
			draw_line(_from.lerp(_to, a), _from.lerp(_to, b), Color(1.0, 0.94, 0.78, alpha), 2.6 - 1.8 * float(k) / float(n), true)
		if u < 1.0:
			SoftGlow.draw(self, head, 10.0, Color(1.0, 0.92, 0.7, 0.6 * fade), 1.0)
			draw_circle(head, 1.9, Color(1, 1, 1, fade))
