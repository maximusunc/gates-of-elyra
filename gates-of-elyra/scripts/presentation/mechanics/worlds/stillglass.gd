extends WorldKitDirector
## STILLGLASS's own director: LIVING BY THE LAKE (docs/worlds/stillglass.md). The lake keeps a second copy of
## everything, and does not always copy faithfully; everything here grows out of that. The world kit gives the
## lake's own items, the skipping stones lying about, somewhere to sit (the listening steps, the looking stone) and
## the hum. This adds what is the lake's own, all from the spec's `stillglass` block and
## the pure StillLake (scripts/world, tested), with a server hook (Server.Worlds.Stillglass) for what it must decide:
##
##   * SKIPPING STONES (`skip`): from a ledge, Use ("Skip") throws a stone across the water; the server takes one,
##     decides the hops and tells the whole world, so everyone sees it cross their lake. Each touch rings the water and
##     the stone's reflection skips under it, upside down. Now and then the stone sinks and its REFLECTION skips on
##     alone, a few more, evenly, "a little too neat"; the first of those each UTC day sends a mirror pebble back to
##     your feet (the server pays). Your companion watches every stone, and is delighted by the odd one.
##   * THE LAKE HUMS BACK (`steps`): sat on the listening steps, a hum sends rings out from your reflection; when two or
##     more people hum there within a few seconds, the lake answers with one low glass note and slow rings from the
##     middle. Worked out on every screen from the hums the server already relays, so nothing new is sent.
##   * THE REFLECTED BOAT (`boat`): a little rowing boat that is only ever in the water, never on it, rowing itself
##     between the two old posts on a loop that is a pure function of the shared clock (StillLake.boat_state), so
##     everyone sees it in the same place. While it lies in at a post, a dry water-lily waits on the bank there: a few
##     coins once a day (the server checks the boat is in, by the same rule). Your companion watches it pass.
##   * A KEPT NIGHT (`kept_night`): about one UTC day in five, never announced, the lake keeps last night's stars all
##     day: the water (only the water) is a deep blue full of stars, with a moon in it, for everyone.
##   * THE LOOKING STONE (`looking`): sit on it a few seconds and, on your screen only, the lake forgets it is day: the
##     view drifts out over the water and the stars come out round your reflection and your companion's. Get up and it
##     lingers a little, then the day comes back. The timing is DeepNight's (pure).
##
## Drawing: one quad of the lake's own night shader (assets/sg_lake_night.gdshader, hidden at level 0), one small node
## drawing the boat's image and the stones' reflections through the reflections' own shader (assets/reflect.gdshader,
## clipped to the water by the same bitmap), and one drawing the flying stones. Each redraws only while something it
## draws is moving and on screen. Per frame: the boat's place (a few integer ops), and the flights in the air.

const DAY_CHECK := 30.0
const LOOK_STEP := 0.25              # s between "what am I near?" looks
const REFLECT := preload("res://assets/reflect.gdshader")
const NIGHT := preload("res://assets/sg_lake_night.gdshader")
const RING := Color(0.92, 0.97, 1.0, 0.75)
const GHOST_RING := Color(0.78, 0.88, 1.0, 0.8)

## How a message reaches the lake's hook (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)


## The boat's image and the stones' reflections, drawn through the reflections' own shader (clipped to the water,
## silvered, rippling).
class Mirror extends Node2D:
	var boat_tex: Texture2D
	var boat_foot := Vector2(18, 19)
	var boat_pos := Vector2.INF
	var boat_face := 1.0
	var lantern := 0.0
	var stones: Array = []       # [{ pos (the ground point), h }]

	func _ready() -> void:
		texture_filter = TEXTURE_FILTER_LINEAR

	func _draw() -> void:
		if boat_tex != null and boat_pos != Vector2.INF:
			# flipped about its waterline: the hull hangs down into the lake, the lantern lowest of all
			draw_set_transform(boat_pos, 0.0, Vector2(-boat_face, -1.0))
			draw_texture_rect(boat_tex, Rect2(-boat_foot, boat_tex.get_size() * HiArt.scale_of(boat_tex.resource_path)), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if lantern > 0.01:
				var lp := boat_pos + Vector2(-boat_face * 11.0, 15.0)
				SoftGlow.draw(self, lp, 15.0, Color(1.0, 0.84, 0.52, lantern * 0.75), 1.0)
				draw_circle(lp, 1.3, Color(1.0, 0.97, 0.80, lantern), true, -1.0, true)
		for s in stones:
			Air.draw_stone(self, (s["pos"] as Vector2) + Vector2(0.0, float(s["h"])), true)


## The stones in the air (above the water: not clipped, not silvered).
class Air extends Node2D:
	const STONE := Color(0.47, 0.59, 0.66)
	const LIT := Color(0.93, 0.97, 0.96)
	const EDGE := Color(0.055, 0.135, 0.175)
	const SHADOW := Color(0.10, 0.27, 0.36, 0.35)
	var stones: Array = []       # [{ pos, h }]

	func _draw() -> void:
		for s in stones:
			draw_set_transform(s["pos"], 0.0, Vector2(1.0, 0.36))
			draw_circle(Vector2.ZERO, 2.4, SHADOW, true, -1.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_stone(self, (s["pos"] as Vector2) - Vector2(0.0, float(s["h"])), false)

	## A flat stone, painted: a dark line round it so it reads against the pale water, and its lit top (`down`: its image's,
	## which is underneath).
	static func draw_stone(ci: CanvasItem, at: Vector2, down: bool) -> void:
		var k := -1.0 if down else 1.0
		ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.58 * k))
		ci.draw_circle(Vector2.ZERO, 3.2, EDGE, true, -1.0, true)
		ci.draw_circle(Vector2.ZERO, 2.6, STONE, true, -1.0, true)
		ci.draw_circle(Vector2(-0.4, -0.8), 1.7, LIT, true, -1.0, true)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# the spec
var _skip: Dictionary = {}
var _steps: Dictionary = {}
var _boat: Dictionary = {}
var _kept: Dictionary = {}
var _looking: Dictionary = {}
var _night_cfg: Dictionary = {}
var _mirror_cfg: Dictionary = {}     # (atmosphere.reflections)
var _ledges: Array = []              # [{ id, at, dir }]
var _route: Array = []               # [Vector2]
var _posts: Array = []               # [{ post, moor, gift }] (Vector2s)
var _step_seats := {}                # seat index -> true
var _look_seats := {}

# the scene
var _layer: ReflectionLayer
var _night: Node2D
var _night_mat: ShaderMaterial
var _mirror: Mirror
var _air: Air
var _lily_sprites: Array = []
var _lily_entries: Array = []
var _ready_draw := false

# state
var _time := 0.0
var _acc := LOOK_STEP
var _day := -2147483648
var _day_acc := DAY_CHECK
var _stones := 0
var _near_ledge := -1
var _near_lily := -1
var _flights: Array = []             # [{ path, t, seg, by, odd, mine, ledge }]
var _gift_line := ""
var _skips_seen := 0
var _hums: Array = []
var _last_answer := -1000.0
var _answers := 0
var _rings: Array = []               # [{ in, pos, life, r, color }] rings still to lay
var _gaze_pos := Vector2.ZERO
var _gaze_t := 0.0
var _said := {}
var _kept_on := false
var _kept_level := 0.0
var _look_dn: DeepNight
var _look_level := 0.0
var _view := 0.0
var _holding := false
var _evenings := 0
var _companion_in := -1.0
var _night_applied := -1.0
var _boat_state: Dictionary = {}
var _boat_info: Dictionary = {}
var _moored := -2
var _boat_watch := 0.0
var _wake_acc := 0.0
var _lily_day := -1


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	Net.inventory_received.connect(_on_inventory)
	Net.gestured.connect(_on_gestured)
	# Our OWN hum: the server relays gestures only to everyone else, so listen to the gesture bar itself.
	var bar: Variant = k.hangout.get("_bar") if k.hangout != null else null
	if bar != null and (bar as Object).has_signal("gestured"):
		(bar as Object).connect("gestured", func(kind: String) -> void:
			if kind == "hum":
				on_hum(Net.local_id(), kit.player))
	if Net.has_inventory():
		_on_inventory(Net.inventory())


func configure(data: Dictionary) -> void:
	var cfg: Dictionary = data.get("stillglass", {})
	_skip = cfg.get("skip", {})
	_steps = cfg.get("steps", {})
	_boat = cfg.get("boat", {})
	_kept = cfg.get("kept_night", {})
	_looking = cfg.get("looking", {})
	_night_cfg = cfg.get("night", {})
	_mirror_cfg = (data.get("atmosphere", {}) as Dictionary).get("reflections", {})
	_ledges = []
	for lg in _skip.get("ledges", []):
		_ledges.append({ "id": String(lg.get("id", "")), "at": WorldData.to_vec2(lg["at"]), "dir": WorldData.to_vec2(lg["dir"]).normalized() })
	_route = []
	for p in _boat.get("route", []):
		_route.append(WorldData.to_vec2(p))
	_posts = []
	for p in _boat.get("posts", []):
		_posts.append({ "post": WorldData.to_vec2(p["post"]), "moor": WorldData.to_vec2(p["moor"]), "gift": WorldData.to_vec2(p["gift"]) })
	_step_seats = _seat_set(_steps.get("seats", []))
	_look_seats = _seat_set(_looking.get("seats", []))
	_look_dn = DeepNight.from_spec({ "lie_seconds": _looking.get("sit_seconds", 4.0), "fade_in": _looking.get("fade_in", 9.0),
		"linger": _looking.get("linger", 15.0), "fade_out": _looking.get("fade_out", 10.0) })
	if cfg.is_empty() or kit.world_art == null:
		return
	# the lake's night, under every reflection (the reflection layer is added after us, so it draws on top)
	_night = Node2D.new()
	_night.name = "SgLakeNight"
	_night.visible = false
	_night.draw.connect(_draw_night)
	kit.world_art.add_child(_night)
	_mirror = Mirror.new()
	_mirror.name = "SgMirror"
	_mirror.visible = false
	var tex_path := String(_boat.get("sprite", ""))
	_mirror.boat_tex = load(tex_path) as Texture2D if tex_path != "" and ResourceLoader.exists(tex_path) else null
	_mirror.boat_foot = WorldData.to_vec2(_boat.get("foot", [18, 19]))
	kit.world_art.add_child(_mirror)
	_air = Air.new()
	_air.name = "SgAir"
	kit.world_art.add_child(_air)
	# the boat's lily, one place per post, shown only while the boat lies in there
	var gift: Dictionary = _boat.get("gift", {})
	var lines: Dictionary = _boat.get("lines", {})
	var lily_path := String(gift.get("sprite", ""))
	var lily_tex: Texture2D = load(lily_path) as Texture2D if lily_path != "" and ResourceLoader.exists(lily_path) else null
	for k in _posts.size():
		var at: Vector2 = _posts[k]["gift"]
		var spr := Sprite2D.new()
		spr.name = "SgLily_%d" % k
		spr.texture = lily_tex
		spr.centered = false
		if lily_tex != null:
			HiArt.fit(spr)
		spr.position = at - Vector2(7, 7)
		spr.visible = false
		kit.world_art.add_child(spr)
		_lily_sprites.append(spr)
		var e := {
			"pos": at, "label": String(lines.get("gift_label", "a dry water-lily")), "id": "sg_lily_%d" % k,
			"tags": ["water", "odd", "flower"], "kind": "prop", "render_index": -1, "lore": String(lines.get("gift_lore", "")),
			"affordances": {}, "form_effects": {}, "flare": false, "prompt": "Take", "sg_lily": k, "_taken": true,
		}
		kit.interactables.append(e)
		_lily_entries.append(e)


func _seat_set(ids: Array) -> Dictionary:
	var out := {}
	if PlayerView.seats != null:
		for id in ids:
			var i := PlayerView.seats.index_of(String(id))
			if i >= 0:
				out[i] = true
	return out


# ------------------------------------------------------------------------------------------- per frame
func update(delta: float) -> void:
	if delta <= 0.0:
		return
	_time += delta
	if _layer == null:
		_find_layer()
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_check_day()
	_acc += delta
	var look := _acc >= LOOK_STEP
	if look:
		_acc = 0.0
		_look_around()
	_update_flights(delta)
	_update_rings(delta)
	_update_boat(delta, look)
	_update_looking(delta)
	_update_night(delta)
	if _gaze_t > 0.0:
		_gaze_t -= delta
		kit.companion.listen_toward(_gaze_pos, 0.8)


func _find_layer() -> void:
	if kit.world_art == null:
		return
	_layer = kit.world_art.get_node_or_null("ReflectionLayer") as ReflectionLayer
	if _layer == null or not _layer.has_water() or _night == null:
		return
	# the reflections' own water bitmap, made into a texture once for our own mirror
	var mask := _layer.mask()
	var tex := ImageTexture.create_from_image(mask.to_image())
	var r := mask.rect()
	_night_mat = ShaderMaterial.new()
	_night_mat.shader = NIGHT
	var ground := kit.world_art.get_node_or_null("GlassGround") as GlassGround
	if ground != null:
		_night_mat.set_shader_parameter("shore", ground.shore_tex)
		_night_mat.set_shader_parameter("shore_rect", ground.map_rect)
	_night_mat.set_shader_parameter("mask_origin", r.position)
	_night_mat.set_shader_parameter("mask_size", r.size)
	for key in ["deep", "high", "star"]:
		if _night_cfg.has(key):
			var c: Array = _night_cfg[key]
			_night_mat.set_shader_parameter(key, Color(float(c[0]), float(c[1]), float(c[2])))
	_night_mat.set_shader_parameter("density", float(_night_cfg.get("density", 0.022)))
	_night_mat.set_shader_parameter("moon_pos", WorldData.to_vec2(_night_cfg.get("moon", [0, 0])))
	_night_mat.set_shader_parameter("moon_r", float(_night_cfg.get("moon_radius", 13.0)))
	_night.material = _night_mat
	_night.set_meta("rect", r)
	var m := ShaderMaterial.new()
	m.shader = REFLECT
	m.set_shader_parameter("water_mask", tex)
	m.set_shader_parameter("mask_origin", r.position)
	m.set_shader_parameter("mask_size", r.size)
	var sv: Array = _mirror_cfg.get("silver", [0.50, 0.60, 0.72])      # the same glass as every other reflection
	m.set_shader_parameter("silver", Color(float(sv[0]), float(sv[1]), float(sv[2])))
	m.set_shader_parameter("silver_mix", float(_mirror_cfg.get("silver_mix", 0.22)))
	m.set_shader_parameter("grey", float(_mirror_cfg.get("grey", 0.3)))
	m.set_shader_parameter("strength", 0.85)
	m.set_shader_parameter("wobble", 1.0)
	m.set_shader_parameter("fade_len", 0.0)
	_mirror.material = m
	_mirror.visible = true
	# the stones in the air fly over every reflection
	kit.world_art.move_child(_air, -1)
	_ready_draw = true
	_night_applied = -1.0


func _draw_night() -> void:
	if _night.has_meta("rect"):
		_night.draw_rect(_night.get_meta("rect"), Color.WHITE)


## The slow looks (four times a second): which ledge or lily we're beside, and noticing a kept night.
func _look_around() -> void:
	_look_near()
	var p := kit.player.position
	if _kept_on and not _said.has("kept") and _layer != null:
		var wl := _layer.waterline_below(p)
		if not is_nan(wl):
			var lines: Dictionary = _kept.get("lines", {})
			_say_once("kept", String(lines.get("first", "")))
			_gaze(Vector2(p.x, wl + 40.0), 5.0)
			_companion_in = 3.5
			_said["kept_companion"] = true


func _look_near() -> void:
	var p := kit.player.position
	_near_ledge = -1
	var reach := float(_skip.get("reach", 56.0))
	for i in _ledges.size():
		if p.distance_to(_ledges[i]["at"]) <= reach:
			_near_ledge = i
			break
	_near_lily = -1
	var lreach := float((_boat.get("gift", {}) as Dictionary).get("reach", 62.0)) - 6.0
	for k in _lily_entries.size():
		if not bool(_lily_entries[k].get("_taken", true)) and p.distance_to(_lily_entries[k]["pos"]) <= lreach:
			_near_lily = k


func _check_day() -> void:
	var day := kit.today()
	if day == _day:
		return
	_day = day
	set_kept(StillLake.kept_night(day, _kept))
	_refresh_lilies()


## Turn a kept night on or off (the day's rule; a test may force it).
func set_kept(on: bool) -> void:
	_kept_on = on


func kept() -> bool:
	return _kept_on


# ------------------------------------------------------------------------------------- the lake's night
func _update_night(delta: float) -> void:
	var target := float(_kept.get("level", 0.62)) if _kept_on else 0.0
	_kept_level = move_toward(_kept_level, target, delta * 0.25)
	var lv := maxf(_kept_level, _look_level)
	if _mirror != null:
		var was := _mirror.lantern
		_mirror.lantern = lv
		if absf(was - lv) > 0.02 or (lv == 0.0 and was != 0.0):
			_mirror.queue_redraw()
	if _night == null or _night_mat == null or is_equal_approx(lv, _night_applied):
		return
	_night_applied = lv
	_night.visible = lv > 0.001
	_night_mat.set_shader_parameter("level", lv)
	if _night.visible:
		_night.queue_redraw()


## How dark the lake is right now (0 day .. 1 the looking stone's full night), for tests.
func night_level() -> float:
	return maxf(_kept_level, _look_level)


# -------------------------------------------------------------------------------------- the looking stone
func on_looking_stone() -> bool:
	return not _look_seats.is_empty() and _look_seats.has(kit.player.seat_index())


func looking_level() -> float:
	return _look_level


func _update_looking(delta: float) -> void:
	if _look_dn == null or _look_seats.is_empty():
		return
	var sat := on_looking_stone()
	var lv := _look_dn.step(sat, delta)
	if lv > 0.0 and _look_level == 0.0:
		_evenings += 1
		var lines: Dictionary = _looking.get("lines", {})
		kit.hint(String(lines.get("evening" if _evenings == 1 else "again", "")))
		_companion_in = 4.0 if _evenings == 1 else -1.0
	_look_level = lv
	if _companion_in >= 0.0:
		_companion_in -= delta
		if _companion_in < 0.0:
			if sat:
				kit.hint(String((_looking.get("lines", {}) as Dictionary).get("companion", "")))
			elif _said.has("kept_companion"):
				_said.erase("kept_companion")
				kit.hint(String((_kept.get("lines", {}) as Dictionary).get("companion", "")))
	# the view drifts out over the water while the lake's night is down, and home again after
	var nv := StillLake.ease_toward(_view, sat and _look_level > 0.0, delta, float(_looking.get("ease", 0.9)) * 0.5)
	if nv == _view and not (_holding and nv > 0.0):
		return
	_view = nv
	var cam: Variant = kit.host.get("_camera") if kit.host != null else null
	if not cam is CameraRig:
		return
	if _view > 0.0:
		var v := StillLake.look_view(kit.player.position, WorldData.to_vec2(_looking.get("look", [0, 150])),
			float(_looking.get("zoom", 0.86)), _view)
		(cam as CameraRig).hold_view(v["center"], float(v["zoom"]))
		_holding = true
	elif _holding:
		(cam as CameraRig).end_hold()
		_holding = false


# ------------------------------------------------------------------------------------------ skipping stones
func _on_inventory(items: Array) -> void:
	var key := String(_skip.get("item", "sg_skip_stone"))
	var n := 0
	for it in items:
		if String((it as Dictionary).get("key", "")) == key:
			n += int(it.get("quantity", 0))
	_stones = n


## How many skipping stones we carry (tests).
func stones() -> int:
	return _stones


## Skip a stone from ledge `i` (Use, a tap on the ledge, or a test).
func skip_from(i: int) -> void:
	var lines: Dictionary = _skip.get("lines", {})
	if i < 0 or i >= _ledges.size():
		return
	if kit.player.position.distance_to(_ledges[i]["at"]) > float(_skip.get("reach", 56.0)):
		kit.hint(String(lines.get("far", "")))
		return
	if _stones <= 0:
		kit.hint(String(lines.get("need", "")))
		return
	send_world.call("skip", { "ledge": i })


## A stone in flight (everyone's), from the server's word: `hops` and whether it is `odd`.
func start_flight(by: String, ledge: int, hops: int, odd: bool) -> void:
	if ledge < 0 or ledge >= _ledges.size():
		return
	var lg: Dictionary = _ledges[ledge]
	var path := StillLake.skip_path((lg["at"] as Vector2) + (lg["dir"] as Vector2) * 10.0, lg["dir"], hops, odd, _skip.get("flight", {}))
	_flights.append({ "path": path, "t": 0.0, "seg": 0, "by": by, "odd": odd, "mine": by == Net.local_id(), "ledge": ledge })
	if by == Net.local_id():
		_skips_seen += 1
		if _skips_seen == 1:
			kit.hint(String((_skip.get("lines", {}) as Dictionary).get("first", "")))


func flights() -> Array:
	return _flights


func _update_flights(delta: float) -> void:
	if _flights.is_empty():
		if _air != null and not _air.stones.is_empty():
			_air.stones = []
			_mirror.stones = []
			_air.queue_redraw()
			_mirror.queue_redraw()
		return
	var air: Array = []
	var mirror: Array = []
	var alive: Array = []
	for f in _flights:
		f["t"] = float(f["t"]) + delta
		var s := StillLake.skip_at(f["path"], float(f["t"]))
		var seg := int(s["seg"])
		while int(f["seg"]) < seg:            # it touched the water at the end of each arc it finished
			var done: Dictionary = (f["path"] as Array)[int(f["seg"])]
			var last_real := not bool(done["ghost"]) and (int(f["seg"]) + 1 >= (f["path"] as Array).size() or bool(((f["path"] as Array)[int(f["seg"]) + 1] as Dictionary)["ghost"]))
			_ring(done["b"], 1.6 if last_real else 1.2, 22.0 if last_real else 13.0, GHOST_RING if bool(done["ghost"]) else RING)
			f["seg"] = int(f["seg"]) + 1
		if bool(s["on"]):
			alive.append(f)
			var at := { "pos": s["pos"], "h": float(s["height"]) }
			mirror.append(at)
			if not bool(s["ghost"]):
				air.append(at)
			if bool(f["mine"]) or kit.player.position.distance_to(s["pos"]) < 320.0:
				_gaze(s["pos"], 0.4)
		else:
			_flight_done(f, s["pos"])
	_flights = alive
	if _air != null:
		_air.stones = air
		_mirror.stones = mirror
		_air.queue_redraw()
		_mirror.queue_redraw()


func _flight_done(f: Dictionary, last: Vector2) -> void:
	if not bool(f["mine"]):
		return
	var lines: Dictionary = _skip.get("lines", {})
	if bool(f["odd"]):
		kit.companion.delight_at(last)
		if _gift_line != "":
			kit.hint(_gift_line)
			_gift_line = ""
			kit.companion.notify_interaction(kit.player.position, "sg_mirror_pebble", ["odd", "water"])
		else:
			_say_once("odd", String(lines.get("odd", "")))
	elif _skips_seen == 2:
		_say_once("skip_companion", String(lines.get("companion", "")))


# ------------------------------------------------------------------------------------ the lake hums back
## Someone hummed (`by`, drawn as `avatar`): if they're sat on the steps, rings spread from their reflection, and when
## two or more hum together the lake answers.
func on_hum(by: String, avatar: Node2D) -> void:
	if avatar == null or not is_instance_valid(avatar) or _step_seats.is_empty():
		return
	var pv := avatar as PlayerView
	if pv == null or not _step_seats.has(pv.seat_index()):
		return
	var foot := avatar.position   # a character's feet stand on its origin (CharacterAnchors)
	if _layer != null:
		var wl := _layer.waterline_below(foot)
		if not is_nan(wl):
			var under := Vector2(foot.x, 2.0 * wl - foot.y + 6.0)
			_ring(under, 2.0, 20.0, RING)
			_rings.append({ "in": 0.5, "pos": under, "life": 2.2, "r": 30.0, "color": RING })
	if by == Net.local_id():
		_say_once("hum", String((_steps.get("lines", {}) as Dictionary).get("hum", "")))
	_hums = StillLake.prune_hums(_hums, _time, float(_steps.get("window", 5.0)))
	_hums.append({ "by": by, "t": _time })
	if StillLake.chorus(_hums, _time, float(_steps.get("window", 5.0)), _last_answer, float(_steps.get("cooldown", 14.0))):
		_answer()


func answers() -> int:
	return _answers


func _answer() -> void:
	_last_answer = _time
	_answers += 1
	var c := WorldData.to_vec2(_steps.get("center", [0, 0]))
	for k in 3:
		_rings.append({ "in": 0.2 + k * 0.9, "pos": c, "life": 4.0, "r": 46.0 + k * 10.0, "color": Color(0.94, 0.98, 1.0, 0.8) })
	var sounds: Array = _steps.get("sounds", [])
	if not sounds.is_empty() and kit.host != null:
		var db := float(_steps.get("volume_db", -10.0)) + Music.sound_offset_db()
		var path := String(sounds[_answers % sounds.size()])
		if db > -60.0 and ResourceLoader.exists(path):
			var p := AudioStreamPlayer2D.new()
			p.name = "SgLakeHum"
			p.stream = load(path)
			p.volume_db = db
			p.max_distance = 900.0
			p.position = c
			kit.world_art.add_child(p)
			p.finished.connect(p.queue_free)
			p.play()
	if kit.player.position.distance_to(c) < float(_steps.get("reach", 140.0)) * 2.5:
		var lines: Dictionary = _steps.get("lines", {})
		kit.hint(String(lines.get("answer" if _answers == 1 else "again", "")))
		_gaze(c, 3.0)


func _on_gestured(by: String, kind: String) -> void:
	if kind != "hum" or by == Net.local_id() or kit.presence == null:
		return
	on_hum(by, kit.presence.peer_avatar(by))


# ---------------------------------------------------------------------------------------- the reflected boat
func _update_boat(delta: float, look: bool) -> void:
	if _route.is_empty() or _mirror == null:
		return
	_boat_state = StillLake.boat_state(kit.now_ms(), _boat)
	var info := StillLake.boat_pos(_route, _boat_state)
	# (against where it was last DRAWN: against the last frame, a slow boat never moves enough to be redrawn)
	var moved := _boat_info.is_empty() or (info["pos"] as Vector2).distance_squared_to(_mirror.boat_pos) > 0.04 \
		or float(info["face"]) != _mirror.boat_face
	_boat_info = info
	if moved:
		_mirror.boat_pos = info["pos"]
		_mirror.boat_face = float(info["face"])
		_mirror.queue_redraw()
	var m := int(_boat_state["moored"])
	if m != _moored:
		_moored = m
		_refresh_lilies()
		if m >= 0 and m < _posts.size() and kit.player.position.distance_to(_posts[m]["post"]) < 420.0:
			_say_once("moored", String((_boat.get("lines", {}) as Dictionary).get("moored", "")))
	var pos: Vector2 = info["pos"]
	if bool(info["moving"]) and _layer != null:
		_wake_acc += delta
		if _wake_acc >= 1.1:
			_wake_acc = 0.0
			if kit.player.position.distance_to(pos) < 700.0:
				_layer.add_ripple(pos + Vector2(-float(info["face"]) * 14.0, 3.0), 2.0, 14.0, Color(0.92, 0.97, 1.0, 0.45))
	_boat_watch = maxf(0.0, _boat_watch - delta)
	if look and _boat_watch <= 0.0 and kit.companion.is_met():
		var reach := float(_boat.get("notice", 300.0))
		if kit.companion.position.distance_to(pos) < reach and kit.player.position.distance_to(kit.companion.position) < 260.0:
			_boat_watch = 28.0
			_gaze(pos, 3.5)
			_say_once("boat", String((_boat.get("lines", {}) as Dictionary).get("notice", "")))


## Where the boat is now ({ pos, face, moving }) and its state ({ moored, ... }), for tests.
func boat_info() -> Dictionary:
	return _boat_info


func boat_state() -> Dictionary:
	return _boat_state


func _refresh_lilies() -> void:
	var today := kit.today()
	var changed := false
	for k in _lily_entries.size():
		var show := _moored == k and _lily_day != today
		if bool(_lily_entries[k]["_taken"]) == show:
			_lily_entries[k]["_taken"] = not show
			changed = true
		if k < _lily_sprites.size():
			(_lily_sprites[k] as Sprite2D).visible = show
	if changed:
		kit.invalidate_nearest()


func lily_entry(k: int) -> Dictionary:
	return _lily_entries[k] if k >= 0 and k < _lily_entries.size() else {}


func take_lily(k: int) -> void:
	var lines: Dictionary = _boat.get("lines", {})
	if k < 0 or k >= _lily_entries.size() or bool(_lily_entries[k]["_taken"]):
		return
	if kit.player.position.distance_to(_lily_entries[k]["pos"]) > float((_boat.get("gift", {}) as Dictionary).get("reach", 62.0)):
		kit.hint(String(lines.get("far", "")))
		return
	send_world.call("boat_gift", { "post": k })


# --------------------------------------------------------------------------------------------- the kit seam
func on_entry(entry: Dictionary) -> bool:
	if entry.has("sg_lily"):
		take_lily(int(entry["sg_lily"]))
		return true
	var id := String(entry.get("id", ""))
	for i in _ledges.size():
		if String(_ledges[i]["id"]) == id:
			# a tap on a ledge with a stone in hand skips it; otherwise its words say what it is
			if _stones > 0 and kit.player.position.distance_to(_ledges[i]["at"]) <= float(_skip.get("reach", 56.0)):
				skip_from(i)
				return true
			return false
	return false


func place_action() -> Dictionary:
	if kit.player.is_sitting():
		return {}
	if _near_lily >= 0:
		return { "verb": "Take", "icon": "sg_lily", "rank": 2 }
	if _near_ledge >= 0:
		return { "verb": "Skip", "icon": "sg_skip_stone", "rank": 1 }
	return {}


func place_look() -> void:
	_look_near()


func place_use() -> void:
	if _near_lily >= 0:
		take_lily(_near_lily)
	elif _near_ledge >= 0:
		skip_from(_near_ledge)


func _on_world_event(event: String, payload: Dictionary) -> void:
	var lines: Dictionary
	match event:
		"skipped":
			start_flight(String(payload.get("by", "")), int(payload.get("ledge", -1)), int(payload.get("hops", 3)), bool(payload.get("odd", false)))
		"skip_gift":
			lines = _skip.get("lines", {})
			kit.wallet(int(payload.get("balance", 0)))
			var text := String(lines.get("gift", ""))
			_gift_line = text % int(payload.get("coins", 0)) if text.contains("%d") else text
		"skip_refused":
			lines = _skip.get("lines", {})
			match String(payload.get("reason", "")):
				"no_stone":
					_stones = 0
					kit.hint(String(lines.get("need", "")))
				"away":
					kit.hint(String(lines.get("far", "")))
		"boat_gift_ok":
			lines = _boat.get("lines", {})
			kit.wallet(int(payload.get("balance", 0)))
			_lily_day = kit.today()
			_refresh_lilies()
			var t := String(lines.get("given", ""))
			kit.hint(t % int(payload.get("coins", 0)) if t.contains("%d") else t)
			kit.companion.notify_interaction(kit.player.position, "sg_lily", ["flower", "odd"])
		"boat_gift_refused":
			lines = _boat.get("lines", {})
			match String(payload.get("reason", "")):
				"given":
					_lily_day = kit.today()
					_refresh_lilies()
					kit.hint(String(lines.get("already", "")))
				"gone":
					kit.hint(String(lines.get("gone", "")))
				"away":
					kit.hint(String(lines.get("far", "")))


# ------------------------------------------------------------------------------------------------- small bits
func _ring(pos: Vector2, life: float, r: float, color: Color) -> void:
	if _layer != null and kit.player.position.distance_to(pos) < 900.0:
		_layer.add_ripple(pos, life, r, color)


func _update_rings(delta: float) -> void:
	if _rings.is_empty():
		return
	var keep: Array = []
	for r in _rings:
		r["in"] = float(r["in"]) - delta
		if float(r["in"]) <= 0.0:
			_ring(r["pos"], float(r["life"]), float(r["r"]), r["color"])
		else:
			keep.append(r)
	_rings = keep


func _gaze(pos: Vector2, secs: float) -> void:
	if kit.companion == null or not kit.companion.is_met():
		return
	_gaze_pos = pos
	_gaze_t = maxf(_gaze_t, secs)


func _say_once(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	kit.hint(line)
