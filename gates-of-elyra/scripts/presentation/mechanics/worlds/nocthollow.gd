extends WorldKitDirector
## NOCTHOLLOW's own director (docs/worlds/nocthollow.md): living on the night planet. The idea that holds it together:
## LIGHT IS HOW EVERYTHING HERE TALKS. The blooms answer a touch, the creatures blink back, a friend's light shows at
## the edge of your view, stars fall for everyone at once, and the ground remembers where you walked. Nothing here is a
## world-kit piece but the plain benches; it is all composed from what the planet already did (the touch-flare the
## server relays, the creatures' glow, the footprints of light, the lily-lights) over small pure rules.
##
##   * THE ANSWERING BLOOMS (`nh.answer`, pure NhRipples): a touched lumen-bloom is answered by the blooms round it, a
##     ring at a time, worked out on every screen from the flare the server already relays, so nothing new is sent.
##     Where two answers from different places meet, those blooms turn gold a few seconds (WorldArt.set_prop_warm over
##     the bloom's `warm` light). The planet's creatures caught in an answer blink back (PalView.pulse).
##   * BRUSHING (`nh.brush`, pure NhBrush): your companion, and every friend's near you, lights the blooms it trots past
##     and they answer a little way, so you and your companion can turn blooms gold together.
##   * FAR LIGHTS (`nh.far`): someone touches a glow-plant out of your sight, and a glint shows at the edge of your view
##     the way it lies (NhSky.edge_point); your companion turns to look. Touch one back and they see yours.
##   * STARFALL (`nh.starfall`, pure NhSky.star_at, the server's twin in Server.Worlds.Nocthollow): every few minutes a
##     star falls, on everyone's screen at the same moment, toward where it lands, and lies glowing there a while (by
##     the Mere's shore on a bright night). Take one a UTC day for a few coins and a pinch of stardust (`star_gift`).
##   * YOUR WAY, REMEMBERED (`nh.remember`, pure NhTrail): stand still a while and the prints you and your companion
##     left this visit light up again, running back from your feet. On your screen only.
##   * BRIGHT NIGHTS (`nh.bright`): about one UTC day in six, never announced, every lily-light on the Mere blazes.
##   * LANTERNSNAILS (`nh.snails`): each leaves a slow ribbon of shimmer on the moss behind it.
##
## Cost: a timer per frame and a peek at the answers' queue. Every STEP s, a few grid reads per companion near you;
## every STAR_STEP s, the star's pure rule. Nodes redraw only while something of theirs is lit and on screen.

const STEP := 0.3
const STAR_STEP := 0.25
const SNAIL_STEP := 0.25
const CREATURE_REFRESH := 4.0
const DAY_CHECK := 30.0
const BRUSH_NEAR := 420.0
const SEEN_STEP := 1.0
const MEET_DELIGHT_GAP := 20.0

var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

## The UTC day this player had a star (kept for the session, like the kit's daily finds).
static var _had_day := -1

var _clock := 0.0
var _acc := 0.0
var _star_acc := 0.0
var _snail_acc := 0.0
var _creature_acc := CREATURE_REFRESH
var _day_acc := 0.0
var _seen_acc := 0.0
var _said: Dictionary = {}

# the answering blooms
var _answer: Dictionary = {}
var _ripples: NhRipples = null
var _bloom_ri: Array = []          # ripple index -> render index
var _bloom_of_id: Dictionary = {}  # prop id -> ripple index
var _flare_ri: Dictionary = {}     # prop id -> render index, every flare prop (for far lights)
var _gold: Dictionary = {}         # render index -> clock it settles back
var _awaiting_first := -1          # the origin of your own first touch this visit, until its first answer
var _meet_at := -1000.0
var _creatures: Array = []         # the kit's creature entries
var _blinked: Dictionary = {}      # creature id -> clock it last blinked

# brushing
var _brush: NhBrush = null
var _brush_ripple: Array = []      # brush index -> ripple index
var _brush_reach := 80.0
var _prop_pos: Array = []          # every prop's place and colour, by render index
var _prop_color: Array = []

# far lights
var _far: Dictionary = {}
var _air: NhAir = null
var _far_at := -1000.0

# starfall
var _star: Dictionary = {}
var _star_n := -1
var _star_now: Dictionary = {}
var _star_entry: Dictionary = {}
var _star_view: Node2D = null
var _star_glow: Node2D = null
var _near_star := false
var _noticed_n := -1

# your way, remembered
var _remember: Dictionary = {}
var _me_trail: NhTrail = null
var _co_trail: NhTrail = null
var _still_at := Vector2.INF
var _still_t := 0.0
var _armed := true
var _rearm_from := Vector2.ZERO
var _way: NhWay = null
var _record_acc := 0.0

# bright nights
var _bright_cfg: Dictionary = {}
var _lilies: Array = []
var _bright := false
var _day := -2147483648

# lanternsnails
var _snails_cfg: Dictionary = {}
var _snail_trails: NhSnailTrails = null

var _rng := RandomNumberGenerator.new()
var _glow: GlowWood = null         # what grows here, where the spec asks for the moss that's always aglow


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()
	Net.world_event.connect(_on_world_event)
	Net.prop_flared.connect(_on_prop_flared)


func configure(data: Dictionary) -> void:
	if kit.world_art != null and kit.world_art.glow_ground() != null:
		_glow = GlowWood.new()
		kit.scenery.get_parent().add_child(_glow)
		_glow.setup(kit, kit.world_art.glow_ground(), data)
	var nh: Dictionary = data.get("nh", {})
	var props: Array = data.get("props", [])
	_answer = nh.get("answer", {})
	_far = nh.get("far", {})
	_star = nh.get("starfall", {})
	_remember = nh.get("remember", {})
	_bright_cfg = nh.get("bright", {})
	_snails_cfg = nh.get("snails", {})
	var brush_cfg: Dictionary = nh.get("brush", {})
	_brush_reach = float(brush_cfg.get("reach", 80.0))
	var answer_types: Array = _answer.get("types", [])
	var brush_types: Array = brush_cfg.get("types", [])
	var lily_type := String(_bright_cfg.get("lilies", ""))
	var bloom_pts: Array = []
	var brush_pts: Array = []
	var brush_of: Array = []         # brush index -> ripple index
	for i in props.size():
		var p: Dictionary = props[i]
		var t := String(p.get("type", ""))
		if lily_type != "" and t == lily_type:
			_lilies.append(i)
		if not bool(p.get("flare", false)):
			continue
		_flare_ri[String(p.get("id", ""))] = i
		if answer_types.has(t):
			_bloom_of_id[String(p.get("id", ""))] = bloom_pts.size()
			_bloom_ri.append(i)
			bloom_pts.append(WorldData.to_vec2(p["position"]))
		if brush_types.has(t):
			brush_pts.append(WorldData.to_vec2(p["position"]))
			brush_of.append(_bloom_of_id.get(String(p.get("id", "")), -1))
	if not bloom_pts.is_empty():
		_ripples = NhRipples.from_points(bloom_pts, float(_answer.get("reach", 190.0)), float(_answer.get("speed", 120.0)),
			float(_answer.get("window", 0.9)), float(_answer.get("apart", 80.0)))
	if not brush_pts.is_empty():
		_brush = NhBrush.from_points(brush_pts, float(brush_cfg.get("radius", 12.0)), float(brush_cfg.get("cooldown", 25.0)))
		_brush_ripple = brush_of
	for p in props:
		_prop_pos.append(WorldData.to_vec2((p as Dictionary)["position"]))
		_prop_color.append(WorldData.to_color((p as Dictionary).get("color", [1, 1, 1])))
	if kit.scenery != null:
		_air = NhAir.new()
		_air.name = "NhAir"
		kit.scenery.add_child(_air)
	if kit.world_art != null:
		if not _remember.is_empty():
			_me_trail = NhTrail.new(float(_remember.get("spacing", 22.0)), int(_remember.get("cap", 520)))
			_co_trail = NhTrail.new(float(_remember.get("spacing", 22.0)), int(_remember.get("cap", 520)))
			_way = NhWay.new()
			_way.name = "NhWay"
			_way.setup(_me_trail, _co_trail, WorldData.to_color(_remember.get("color", [0.55, 1.0, 0.9])),
				WorldData.to_color(_remember.get("companion", [1.0, 0.84, 0.56])), float(_remember.get("speed", 260.0)),
				float(_remember.get("life", 5.5)))
			kit.world_art.add_child(_way)
		if not _snails_cfg.is_empty():
			_snail_trails = NhSnailTrails.new()
			_snail_trails.name = "NhSnailTrails"
			_snail_trails.setup(WorldData.to_color(_snails_cfg.get("color", [0.62, 1.0, 0.92])), float(_snails_cfg.get("life", 16.0)),
				float(_snails_cfg.get("spacing", 6.0)))
			kit.world_art.add_child(_snail_trails)
	_build_star()
	_day = -2147483648
	_refresh_day()


func glow() -> GlowWood:
	return _glow


# ------------------------------------------------------------------------------------------------ per frame
func update(delta: float) -> void:
	if _glow != null:
		_glow.update(delta)
	_clock += delta
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_refresh_day()
	_update_answers()
	_update_remember(delta)
	_creature_acc += delta
	if _creature_acc >= CREATURE_REFRESH:
		_creature_acc = 0.0
		_refresh_creatures()
	_star_acc += delta
	if _star_acc >= STAR_STEP:
		_star_acc = 0.0
		_update_star()
	_snail_acc += delta
	if _snail_acc >= SNAIL_STEP:
		_snail_acc = 0.0
		_update_snails()
	if _bright and not _said.has("bright"):
		_seen_acc += delta
		if _seen_acc >= SEEN_STEP:
			_seen_acc = 0.0
			_maybe_see_bright()
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_brush_blooms()


# --------------------------------------------------------------------------------------- the answering blooms
## A bloom at ripple index `b` flared just now (touched, relayed, or brushed): the blooms round it answer.
func answer_from(b: int, reach := -1.0) -> void:
	if _ripples == null or b < 0:
		return
	var s := _ripples.start(b, _clock, reach)
	if bool(s["gold"]):
		_turn_gold(b)


func _update_answers() -> void:
	if _ripples != null and _ripples.pending() > 0:
		var me := kit.player.position
		var near := float(_answer.get("near", 1100.0))
		for a in _ripples.due(_clock):
			var b := int(a["i"])
			kit.world_art.flare_interactable(int(_bloom_ri[b]))
			var at := _ripples.point(b)
			if bool(a["gold"]):
				_turn_gold(b)
			if at.distance_to(me) <= near:
				_blink_creatures(at)
			if _awaiting_first >= 0 and int(a["o"]) == _awaiting_first:
				_awaiting_first = -1
				_say_once("answer", String((_answer.get("lines", {}) as Dictionary).get("first", "")))
	if not _gold.is_empty():
		for ri in _gold.keys():
			if _clock >= float(_gold[ri]):
				_gold.erase(ri)
				kit.world_art.set_prop_warm(int(ri), 0.0)


func _turn_gold(b: int) -> void:
	var ri := int(_bloom_ri[b])
	if not _gold.has(ri):
		kit.world_art.set_prop_warm(ri, 1.0)
	_gold[ri] = _clock + float(_answer.get("gold_seconds", 5.0))
	var at := _ripples.point(b)
	if at.distance_to(kit.player.position) < 380.0:
		_say_once("meet", String((_answer.get("lines", {}) as Dictionary).get("meet", "")))
		if kit.companion.is_met() and _clock - _meet_at > MEET_DELIGHT_GAP:
			_meet_at = _clock
			kit.companion.delight_at(at)


func _refresh_creatures() -> void:
	_creatures = []
	for e in kit.interactables:
		if e is Dictionary and String((e as Dictionary).get("kind", "")) == "creature":
			_creatures.append(e)


func _blink_creatures(at: Vector2) -> void:
	var reach := float(_answer.get("creature_reach", 90.0))
	var rest := float(_answer.get("creature_rest", 8.0))
	for e in _creatures:
		var view: Variant = e.get("view")
		if not is_instance_valid(view):
			continue
		var v := view as PalView
		if v.position.distance_to(at) > reach:
			continue
		var id := String(e.get("id", ""))
		if _clock - float(_blinked.get(id, -1000.0)) < rest:
			continue
		_blinked[id] = _clock
		v.pulse()


## Gold blooms right now (render indices), for tests.
func gold_blooms() -> Array:
	return _gold.keys()


func ripples() -> NhRipples:
	return _ripples


func bloom_render_index(b: int) -> int:
	return int(_bloom_ri[b]) if b >= 0 and b < _bloom_ri.size() else -1


func bloom_of(prop_id: String) -> int:
	return int(_bloom_of_id.get(prop_id, -1))


# ------------------------------------------------------------------------------------------------- brushing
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
		var b := int(_brush_ripple[int(i)]) if int(i) < _brush_ripple.size() else -1
		if b >= 0:
			kit.world_art.flare_interactable(int(_bloom_ri[b]))
			answer_from(b, _brush_reach)


# --------------------------------------------------------------------------------------------- far lights
## Someone else touched a glow-plant (the server's relay): a bloom's answer runs here too, and if it's out of sight,
## a glint shows at the edge of the view the way it lies.
func _on_prop_flared(prop_id: String) -> void:
	var b := bloom_of(prop_id)
	if b >= 0:
		answer_from(b)
	if _flare_ri.has(prop_id):
		far_light(int(_flare_ri[prop_id]))


func far_light(ri: int) -> void:
	if _air == null or _far.is_empty() or ri < 0:
		return
	if ri >= _prop_pos.size():
		return
	var at: Vector2 = _prop_pos[ri]
	var me := kit.player.position
	var view := ViewCull.visible_world_rect(kit.player, float(_far.get("margin", 30.0)))
	if view.has_area() and view.has_point(at):
		return
	if at.distance_to(me) > float(_far.get("max", 3000.0)) or _clock - _far_at < float(_far.get("gap", 1.2)):
		return
	_far_at = _clock
	_air.add_glint(at, _prop_color[ri],float(_far.get("seconds", 3.2)), float(_far.get("inset", 20.0)))
	var line := String((_far.get("lines", {}) as Dictionary).get("first", ""))
	if line.contains("%s"):
		line = line % NhSky.compass(me, at)
	_say_once("far", line)
	if kit.companion.is_met():
		kit.companion.glance_toward(at)


## Far glints showing now (tests).
func glints() -> int:
	return _air.glint_count() if _air != null else 0


# ------------------------------------------------------------------------------------------------- starfall
func _build_star() -> void:
	if _star.is_empty() or kit.scenery == null:
		return
	var path := String(_star.get("sprite", ""))
	var tex: Texture2D = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	_star_view = Node2D.new()
	_star_view.name = "NhFallenStar"
	_star_view.visible = false
	_star_glow = NhStarGlow.new()
	_star_view.add_child(_star_glow)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.position = -WorldData.to_vec2(_star.get("foot", [7, 12]))
	_star_view.add_child(spr)
	kit.scenery.add_child(_star_view)
	_star_entry = {
		"pos": Vector2.ZERO, "label": String(_star.get("label", "a fallen star")), "id": "nh_fallen_star",
		"tags": ["glow", "star", "warm"], "kind": "prop", "render_index": -1, "lore": String(_star.get("lore", "")),
		"affordances": {}, "form_effects": {}, "flare": false, "prompt": "Take", "nh_star": true, "_taken": true,
		"reach": float(_star.get("reach", 56.0)),
	}
	kit.interactables.append(_star_entry)


## The star as it stands now ({ n, lying, pos, mere, ... }), for tests.
func star_now() -> Dictionary:
	return _star_now


func _update_star() -> void:
	if _star.is_empty() or _star_view == null:
		return
	var s := NhSky.star_at(kit.now_ms(), _star)
	_star_now = s
	if int(s["n"]) != _star_n:
		_star_n = int(s["n"])
		var pos: Vector2 = s["pos"]
		_star_view.position = pos
		_star_entry["pos"] = pos
		if bool(s["lying"]) and int(s["since_ms"]) < 4000:
			fall_star(s)
	var lying := bool(s["lying"])
	if bool(_star_entry["_taken"]) == lying:
		_star_entry["_taken"] = not lying
		_star_view.visible = lying
		kit.invalidate_nearest()
	if not lying:
		_near_star = false
		return
	var pos2: Vector2 = s["pos"]
	var me := kit.player.position
	_near_star = me.distance_to(pos2) <= float(_star.get("reach", 56.0))
	var on_screen := ViewCull.visible_world_rect(kit.player, 60.0).has_point(pos2)
	if on_screen and _star_glow != null:
		_star_glow.beat(_clock)
	if _noticed_n != _star_n and _had_day != kit.today() and kit.companion.is_met() \
			and kit.companion.position.distance_to(pos2) < float(_star.get("notice", 260.0)) and me.distance_to(pos2) < 320.0:
		_noticed_n = _star_n
		kit.companion.delight_at(pos2)


## A star falls across your view, toward where it lands; props round where it lands flare as it comes down.
func fall_star(s: Dictionary) -> void:
	var at: Vector2 = s["pos"]
	var me := kit.player.position
	var lines: Dictionary = _star.get("lines", {})
	var view := ViewCull.visible_world_rect(kit.player, 0.0)
	var half := view.size * 0.5 if view.has_area() else Vector2(320, 180)
	var line := ""
	if view.has_area() and view.grow(-20.0).has_point(at):
		line = String(lines.get("fall_near", ""))
	elif bool(s.get("mere", false)):
		line = String(lines.get("fall_mere", ""))
	else:
		line = String(lines.get("fall", "")) % NhSky.compass(me, at)
	var path := NhSky.streak(me, at, half)
	if _air != null:
		_air.add_streak(path[0], path[1], float(_star.get("fall_seconds", 1.4)))
	kit.hint(line)
	if kit.companion.is_met():
		kit.companion.glance_toward(at)
	stars_seen += 1
	# where it lands, the light round it answers
	if at.distance_to(me) < 1000.0:
		var burst := float(_star.get("burst", 140.0))
		for i in _prop_pos.size():
			if (_prop_pos[i] as Vector2).distance_to(at) <= burst:
				kit.world_art.flare_interactable(i)


## Stars that have fallen while you were here (tests).
var stars_seen := 0


func take_star() -> void:
	var lines: Dictionary = _star.get("lines", {})
	if bool(_star_entry.get("_taken", true)):
		return
	if _had_day == kit.today():
		kit.hint(String(lines.get("already", "")))
		return
	if kit.player.position.distance_to(_star_entry["pos"]) > float(_star.get("reach", 56.0)):
		kit.hint(String(lines.get("far", "")))
		return
	send_world.call("star_gift", {})


# ------------------------------------------------------------------------------------- your way, remembered
func _update_remember(delta: float) -> void:
	if _me_trail == null:
		return
	var me := kit.player.position
	_record_acc += delta
	if _record_acc >= 0.1:
		_record_acc = 0.0
		_me_trail.add(me)
		if kit.companion.is_met():
			_co_trail.add(kit.companion.position)
	if me.distance_to(_still_at) > 4.0:
		_still_at = me
		_still_t = 0.0
	else:
		_still_t += delta
	if not _armed and me.distance_to(_rearm_from) > float(_remember.get("rearm", 160.0)):
		_armed = true
	if _armed and not _way.is_running() and _still_t >= float(_remember.get("still_seconds", 9.0)) and _me_trail.size() >= 8:
		remember_way()
	_way.step(delta)


## Light up the way you came (and your companion's), from your feet back.
func remember_way() -> void:
	_armed = false
	_rearm_from = kit.player.position
	_way.start()
	_say_once("remember", String((_remember.get("lines", {}) as Dictionary).get("first", "")))
	if kit.companion.is_met() and _co_trail.size() > 6:
		kit.companion.glance_toward(_co_trail.points[_co_trail.size() - 6])


func way() -> NhWay:
	return _way


# ------------------------------------------------------------------------------------------- bright nights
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
		return
	for i in _lilies:
		kit.world_art.set_prop_warm(int(i), 1.0 if on else 0.0)


func is_bright() -> bool:
	return _bright


func lilies() -> Array:
	return _lilies


func _maybe_see_bright() -> void:
	var mere := WorldData.to_vec2(_bright_cfg.get("mere", [0, 0]))
	if kit.player.position.distance_to(mere) > float(_bright_cfg.get("near", 500.0)):
		return
	_say_once("bright", String((_bright_cfg.get("lines", {}) as Dictionary).get("seen", "")))
	if kit.companion.is_met():
		kit.companion.glance_toward(mere)


# -------------------------------------------------------------------------------------------- lanternsnails
func _update_snails() -> void:
	if _snail_trails == null:
		return
	var species := String(_snails_cfg.get("species", "lanternsnail"))
	var near := float(_snails_cfg.get("near", 760.0))
	var me := kit.player.position
	for e in _creatures:
		var view: Variant = e.get("view")
		if not is_instance_valid(view) or (view as PalView).species_name() != species:
			continue
		var p := (view as PalView).shown_position()
		if p.distance_to(me) <= near:
			_snail_trails.note(String(e.get("id", "")), p + Vector2(0, 2), _clock)
	_snail_trails.tick(_clock, ViewCull.visible_world_rect(kit.player, 40.0))


func snail_marks() -> int:
	return _snail_trails.count() if _snail_trails != null else 0


# --------------------------------------------------------------------------------------------- the kit seam
func on_entry(entry: Dictionary) -> bool:
	if entry.has("nh_star"):
		take_star()
		return true
	# your own touch on a bloom: the controller flares it and tells everyone; the blooms round it answer here
	var b := bloom_of(String(entry.get("id", "")))
	if b >= 0 and bool(entry.get("flare", false)):
		if not _said.has("answer"):
			_awaiting_first = b
		answer_from(b)
	return false


func place_action() -> Dictionary:
	if _near_star and _had_day != kit.today() and not kit.player.is_sitting():
		return { "verb": "Take", "icon": "nh_stardust", "rank": 2 }
	return {}


func place_look() -> void:
	if _near_star and kit.player.position.distance_to(_star_entry["pos"]) > float(_star.get("reach", 56.0)):
		_near_star = false


func place_use() -> void:
	take_star()


func _on_world_event(event: String, payload: Dictionary) -> void:
	var lines: Dictionary = _star.get("lines", {})
	match event:
		"star_gift_ok":
			_had_day = kit.today()
			kit.wallet(int(payload.get("balance", 0)))
			var t := String(lines.get("given", ""))
			kit.hint(t % int(payload.get("coins", 0)) if t.contains("%d") else t)
			if kit.companion.is_met():
				kit.companion.delight_at(kit.player.position + Vector2(0, -10))
		"star_gift_refused":
			match String(payload.get("reason", "")):
				"given":
					_had_day = kit.today()
					kit.hint(String(lines.get("already", "")))
				"gone":
					kit.hint(String(lines.get("gone", "")))
				"away":
					kit.hint(String(lines.get("far", "")))


func _say_once(key: String, text: String) -> void:
	if _said.has(key) or text == "":
		return
	_said[key] = true
	kit.hint(text)


# ================================================================================================= drawing
## Things in the air over the planet: falling stars, and far lights' glints at the edge of the view. Drawn above
## everything in the scenery; it redraws only while one of them is showing.
class NhAir extends Node2D:
	var _streaks: Array = []    # { from, to, t, dur }
	var _glints: Array = []     # { at, color, t, dur, inset }

	func _init() -> void:
		z_index = 60
		z_as_relative = false

	func _ready() -> void:
		set_process(not (_streaks.is_empty() and _glints.is_empty()))

	func add_streak(from: Vector2, to: Vector2, seconds: float) -> void:
		_streaks.append({ "from": from, "to": to, "t": 0.0, "dur": maxf(0.2, seconds) })
		set_process(true)

	func add_glint(at: Vector2, color: Color, seconds: float, inset: float) -> void:
		_glints.append({ "at": at, "color": color, "t": 0.0, "dur": maxf(0.5, seconds), "inset": inset })
		set_process(true)

	func glint_count() -> int:
		return _glints.size()

	func _process(delta: float) -> void:
		for s in _streaks:
			s["t"] = float(s["t"]) + delta
		for g in _glints:
			g["t"] = float(g["t"]) + delta
		_streaks = _streaks.filter(func(s: Dictionary) -> bool: return float(s["t"]) < float(s["dur"]) + 0.4)
		_glints = _glints.filter(func(g: Dictionary) -> bool: return float(g["t"]) < float(g["dur"]))
		if _streaks.is_empty() and _glints.is_empty():
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		for s in _streaks:
			_draw_streak(s)
		if _glints.is_empty():
			return
		var view := ViewCull.visible_world_rect(self, 0.0)
		for g in _glints:
			_draw_glint(g, view)

	func _draw_streak(s: Dictionary) -> void:
		var from: Vector2 = s["from"]
		var to: Vector2 = s["to"]
		var dur := float(s["dur"])
		var t := float(s["t"])
		var u := clampf(t / dur, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 2.0)
		var head := from.lerp(to, e)
		var fade := 1.0 - clampf((t - dur) / 0.4, 0.0, 1.0)
		var n := 12
		for k in n:
			var a := maxf(0.0, e - 0.4 * float(k + 1) / float(n))
			var b := maxf(0.0, e - 0.4 * float(k) / float(n))
			var alpha := (1.0 - float(k) / float(n)) * 0.85 * fade
			draw_line(from.lerp(to, a), from.lerp(to, b), Color(1.0, 0.94, 0.78, alpha), 2.6 - 1.8 * float(k) / float(n), true)
		if u < 1.0:
			SoftGlow.draw(self, head, 10.0, Color(1.0, 0.92, 0.7, 0.6 * fade), 1.0)
			draw_circle(head, 1.9, Color(1, 1, 1, fade))

	func _draw_glint(g: Dictionary, view: Rect2) -> void:
		if not view.has_area():
			return
		var p := NhSky.edge_point(view, g["at"], float(g["inset"]))
		var t := float(g["t"])
		var dur := float(g["dur"])
		var a := minf(1.0, t / 0.3) * (1.0 - smoothstep(0.35 * dur, dur, t))
		var c: Color = g["color"]
		var beat := 1.0 + 0.15 * sin(t * 6.0)
		SoftGlow.draw(self, p, 22.0 * beat, Color(c.r, c.g, c.b, 0.55 * a), 1.0)
		SoftGlow.draw(self, p, 8.0, Color(c.lightened(0.5).r, c.lightened(0.5).g, c.lightened(0.5).b, 0.8 * a), 1.0)
		draw_circle(p, 1.6, Color(1, 1, 1, 0.9 * a))


## The fallen star's own light: a soft pool and a slow beat, drawn round the star (its parent's origin).
class NhStarGlow extends Node2D:
	var _beat := 0.0

	func beat(clock: float) -> void:
		_beat = clock
		queue_redraw()

	func _draw() -> void:
		var b := 0.85 + 0.15 * sin(_beat * 2.4)
		SoftGlow.draw(self, Vector2(0, 2), 46.0 * b, Color(1.0, 0.86, 0.5, 0.22), 0.45)
		SoftGlow.draw(self, Vector2(0, -5), 18.0 * b, Color(1.0, 0.94, 0.72, 0.5), 1.0)


## YOUR WAY, REMEMBERED: the prints of your way here and your companion's, lit again from your feet back. On the
## ground (under WorldArt), redrawn only while the light runs.
class NhWay extends Node2D:
	var _me: NhTrail
	var _co: NhTrail
	var _me_color := Color(0.55, 1.0, 0.9)
	var _co_color := Color(1.0, 0.84, 0.56)
	var _speed := 260.0
	var _life := 5.5
	var _t := -1.0
	var _me_pts: Array = []
	var _co_pts: Array = []
	var _me_snap: NhTrail = null
	var _co_snap: NhTrail = null

	func setup(me: NhTrail, co: NhTrail, me_color: Color, co_color: Color, speed: float, life: float) -> void:
		_me = me
		_co = co
		_me_color = me_color
		_co_color = co_color
		_speed = maxf(1.0, speed)
		_life = maxf(0.5, life)

	func is_running() -> bool:
		return _t >= 0.0

	func start() -> void:
		# light a copy of the way as it is now; walking on doesn't move the light already running
		_me_snap = NhTrail.new(_me.spacing, _me.cap)
		_me_snap.points = _me.points.duplicate()
		_co_snap = NhTrail.new(_co.spacing, _co.cap)
		_co_snap.points = _co.points.duplicate()
		_t = 0.0
		queue_redraw()

	func step(delta: float) -> void:
		if _t < 0.0:
			return
		_t += delta
		var end := maxf(_me_snap.duration(_speed, _life), _co_snap.duration(_speed, _life))
		if _t > end:
			_t = -1.0
		queue_redraw()

	func lit_points() -> int:
		if _t < 0.0:
			return 0
		var n := 0
		for k in _me_snap.size():
			if _me_snap.glow(k, _t, _speed, _life) > 0.0:
				n += 1
		return n

	func _draw() -> void:
		if _t < 0.0:
			return
		var vis := ViewCull.visible_world_rect(self, 30.0)
		_draw_trail(_co_snap, _co_color, vis, Vector2(0, 6), 1.6)
		_draw_trail(_me_snap, _me_color, vis, Vector2(0, 6), 2.0)

	func _draw_trail(tr: NhTrail, c: Color, vis: Rect2, off: Vector2, size: float) -> void:
		var n := tr.size()
		for k in n:
			var p: Vector2 = tr.points[k] + off
			if vis.has_area() and not vis.has_point(p):
				continue
			var a := tr.glow(k, _t, _speed, _life)
			if a <= 0.01:
				continue
			# two prints, a stride apart, across the way the walker was heading
			var dir := ((tr.points[mini(k + 1, n - 1)] as Vector2) - (tr.points[maxi(k - 1, 0)] as Vector2)).normalized()
			var side := Vector2(-dir.y, dir.x) * 3.0
			SoftGlow.draw(self, p, size * 5.0, Color(c.r, c.g, c.b, 0.3 * a), 0.5)
			for f in [side, -side + dir * 8.0]:
				draw_set_transform(p + f, 0.0, Vector2(1.0, 0.6))
				draw_circle(Vector2.ZERO, size, Color(c.r, c.g, c.b, 0.85 * a))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## LANTERNSNAILS: a slow ribbon of shimmer left on the moss behind each one near you. Redrawn a few times a second,
## and only while there's some on screen.
class NhSnailTrails extends Node2D:
	var _color := Color(0.62, 1.0, 0.92)
	var _life := 16.0
	var _spacing := 6.0
	var _marks: Array = []          # { p, t }
	var _last: Dictionary = {}      # snail id -> last mark
	var _clock := 0.0
	var _shown := false

	func setup(c: Color, life: float, spacing: float) -> void:
		_color = c
		_life = maxf(1.0, life)
		_spacing = maxf(1.0, spacing)

	func count() -> int:
		return _marks.size()

	func note(id: String, p: Vector2, clock: float) -> void:
		var last: Variant = _last.get(id, null)
		if last != null and (last as Vector2).distance_to(p) < _spacing:
			return
		_last[id] = p
		_marks.append({ "p": p, "t": clock })

	func tick(clock: float, vis: Rect2) -> void:
		_clock = clock
		if _marks.is_empty():
			return
		var k := 0
		while k < _marks.size() and clock - float(_marks[k]["t"]) > _life:
			k += 1
		if k > 0:
			_marks = _marks.slice(k)
		var shown := false
		for m in _marks:
			if not vis.has_area() or vis.has_point(m["p"]):
				shown = true
				break
		if shown or _shown:   # and once more after the last went out of sight, to clear it
			queue_redraw()
		_shown = shown

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 20.0)
		for m in _marks:
			var p: Vector2 = m["p"]
			if vis.has_area() and not vis.has_point(p):
				continue
			var a := 1.0 - (_clock - float(m["t"])) / _life
			if a <= 0.0:
				continue
			SoftGlow.draw(self, p, 6.0, Color(_color.r, _color.g, _color.b, 0.22 * a), 0.5)
			draw_set_transform(p, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 1.6, Color(_color.r, _color.g, _color.b, 0.55 * a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
