extends WorldKitDirector
## GLINTWOLD's own director (docs/worlds/glintwold.md, "Living in the turning light"): what makes the faceted world
## somewhere to come back to once the offcut is home. The wold was cut, not grown, by a light that is still turning
## (FacetLight: one angle on a 10-minute turn, the same on every screen), and every piece here is that light:
##
##   * THE CUTTER'S STONE: rough shards lie about (kit pickups). At the cutter's stone, Use says "Hold up": hold still a
##     moment and the light cuts a face on the shard as it passes, in the colour of the quarter of the sky it stands in
##     (gold north-west, teal north-east, rose south-east, violet south-west). The server decides by its own clock
##     (`cut`, Server.Worlds.Glintwold, the twin of GwAlmanac.quarter_at). A little four-faced dial on the stone shows
##     where the light is now, so you can wait for the colour you want.
##   * THE SETTINGS: eight sockets on the Turning Floor's rim. Set a glint in one (`set` -> `glint_set`) and it throws a
##     ray of its colour at the Unfinished whenever the light comes round behind it, for everyone, for twenty minutes,
##     then dulls. So the rays come round in turn like the light itself; with every setting full, all of them burn at
##     once (the full rose). Examining a lit one names who set it.
##   * THE STONE'S TWO PLACES: once the offcut is home, the Unfinished answers each UTC day to a different pair of places
##     (GwAlmanac.day_pair over the spec's pairs), so closing it again, with your companion or a friend, is a fresh
##     small puzzle every day; it lets a sliver fall (the kit's daily find `gw_sliver`, hidden plumbing: 4 coins and a
##     rough shard). The secret's own FacetsDirector does the rest (the companion glances at today's mark, Go look finds
##     it, taps stand it there).
##   * THE SINGING SPIRES: a crystal spire's flat face flashes and rings one glassy note when the turning light glances
##     off it toward you (the mirror angle, GwAlmanac.glint), so standing still among the spires, they play a slow tune
##     that is yours alone and different wherever you stand. A bench up in the Tines is for exactly that.
##
## The companion is in all of it: it watches the light come round while you hold a shard up, looks along a new ray to
## the stone, stands on its mark of the day, and turns its head toward each spire that rings. Presentation only: the
## rules are GwAlmanac's (pure, tested) and the server's.

## A spire rang (for the checks).
signal rang(at: Vector2)

const STEP := 0.25
const SPIRE_STEP := 0.1
const SPIRE_MOVE := 24.0

## How things are sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)
var send_find: Callable = func(key: String, spot: int) -> void: Net.send_daily_find(key, spot)

var _world := "glintwold"
var _cut: Dictionary = {}
var _sets: Dictionary = {}
var _marks: Dictionary = {}
var _spire_cfg: Dictionary = {}
var _ground: Dictionary = {}
var _colors: Array = []          # Color per quarter
var _names: Array = []           # "gold", ...
var _glint_keys: Array = []

var _acc := 0.0
var _said := {}
var _angle := FacetLight.DEFAULT_START
var _quarter := -1
var _base_tint := Color(1, 1, 1)  # the world's own wash (atmosphere.day_tint), coloured by the light
var _wash := 0.0                  # how far the light's colour reaches the whole scene (ground `light_wash`)
var _light := Color(1, 1, 1)      # the light's colour now (FacetLight.tint)

# the bag
var _rough := 0
var _carried: Dictionary = {}    # glint key -> count

# the cutter's stone
var _cutter_entry: Dictionary = {}
var _cutter := Vector2.INF
var _near_cutter := false
var _holding := false
var _hold_t := 0.0
var _dial: Dial = null
var _hold_fx: HoldFx = null

# the settings
var _center := Vector2.ZERO
var _spots: Array = []           # Vector2 per setting
var _set_entries: Array = []     # the examine entries, per setting
var _set: Dictionary = {}        # setting -> { color: int, by, name, t0, left_ms, life_ms }
var _gems: Array = []            # Sprite2D per setting (hidden while empty)
var _beams: Beams = null
var _near_setting := -1
var _full := false

# the stone's two places
var _facets: Node = null
var _mark_day := -2147483648
var _marks_ours := false
var _was_done := false
var _claim_pending := false

# the singing spires
var _spires: Array = []          # Vector2 of every spire in the world
var _near_spires: Array = []     # [{ pos, faces, prev: Array[float], cd }]
var _spire_acc := 0.0
var _spire_at := Vector2.INF
var _since_ring := 99.0
var _players: Array = []
var _next_player := 0
var _sparkles: Array = []
var _sounds: Array = []
var _still_t := 0.0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	Net.inventory_received.connect(_on_inventory)
	if Net.has_inventory():
		_on_inventory(Net.inventory())


func configure(data: Dictionary) -> void:
	_world = String(data.get("world_id", "glintwold"))
	var gw: Dictionary = data.get("glintwold", {})
	_cut = gw.get("cutter", {})
	_sets = gw.get("settings", {})
	_marks = gw.get("marks", {})
	_spire_cfg = gw.get("spires", {})
	_ground = ((data.get("art", {}) as Dictionary).get("entities", {}) as Dictionary).get("ground", {})
	_base_tint = WorldData.to_color((data.get("atmosphere", {}) as Dictionary).get("day_tint", [1.0, 1.0, 1.0]))
	_wash = float(_ground.get("light_wash", 0.0))
	_names = _cut.get("names", ["gold", "teal", "rose", "violet"])
	_glint_keys = _cut.get("glints", ["gw_glint_gold", "gw_glint_teal", "gw_glint_rose", "gw_glint_violet"])
	_colors = []
	for c in _cut.get("colors", [[0.95, 0.76, 0.31], [0.29, 0.72, 0.69], [0.93, 0.56, 0.63], [0.72, 0.65, 0.94]]):
		_colors.append(WorldData.to_color(c))
	_center = WorldData.to_vec2(_sets.get("center", (data.get("heartstone", {}) as Dictionary).get("position", [0, 0])))
	_set_up_cutter()
	_set_up_settings()
	_set_up_spires(data)
	_turn()


# ═══════════════════════════════════════════════════════════════════════════════════════════════ the frame
func update(delta: float) -> void:
	if kit == null or kit.player == null or delta <= 0.0:
		return
	_acc += delta
	if _acc >= STEP:
		var step := _acc
		_acc = 0.0
		_turn()
		_look_round()
		_update_settings(step)
		_update_marks()
	_update_hold(delta)
	_spire_acc += delta
	_since_ring += delta
	if _spire_acc >= SPIRE_STEP:
		_update_spires(_spire_acc)
		_spire_acc = 0.0


## Where the light stands now (the ground's own angle, so the dial and the rays agree with every shaded face), and
## its colour, which washes the whole scene gently (trees, spires, creatures, props: the CanvasModulate) while the
## ground and the visitors take it on their lit faces (their shaders, fed by FacetGround).
func _turn() -> void:
	var fg: FacetGround = kit.world_art.facet_ground() if kit != null and kit.world_art != null else null
	_angle = fg.light_angle() if fg != null else FacetLight.from_config(_ground, kit.now_ms() if kit != null else 0)
	_light = fg.light_tint() if fg != null else FacetLight.tint(_angle, FacetLight.tints_from_config(_ground),
		float(_ground.get("light_tint_hold", FacetLight.DEFAULT_HOLD)))
	if _wash > 0.0 and kit != null and kit.host != null and kit.host.has_method("set_light_wash"):
		kit.host.set_light_wash(FacetLight.wash(_base_tint, _light, _wash))
	var q := GwAlmanac.quarter(_angle)
	if q != _quarter:
		_quarter = q
		if _dial != null:
			_dial.quarter = q
			_dial.queue_redraw()


func light_quarter() -> int:
	return _quarter


## The turning light's colour now (for the checks).
func light_color() -> Color:
	return _light


func _look_round() -> void:
	var p := kit.player.position
	_near_cutter = _cutter != Vector2.INF and p.distance_to(_cutter) <= float(_cut.get("reach", 48.0))
	var best := -1
	var best_d := float(_sets.get("reach", 44.0))
	for i in _spots.size():
		var d := p.distance_to(_spots[i])
		if d <= best_d:
			best_d = d
			best = i
	_near_setting = best


func _say_once(key: String, line: String) -> void:
	if line == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(line)


func _line(cfg: Dictionary, key: String) -> String:
	return String((cfg.get("lines", {}) as Dictionary).get(key, ""))


func _entry_by_id(id: String) -> Dictionary:
	for e in kit.interactables:
		if e is Dictionary and String((e as Dictionary).get("id", "")) == id:
			return e
	return {}


# ═══════════════════════════════════════════════════════════════════════════════════════════ the bag
func _on_inventory(items: Array) -> void:
	var rough := 0
	var carried := {}
	for it in items:
		var key := String((it as Dictionary).get("key", ""))
		var q := int((it as Dictionary).get("quantity", 0))
		if q <= 0:
			continue
		if key == String(_cut.get("rough", "gw_rough")):
			rough += q
		elif _glint_keys.has(key):
			carried[key] = int(carried.get(key, 0)) + q
	if rough > _rough and _rough == 0 and kit != null and kit.player != null and not _cutter_entry.is_empty():
		_say_once("first_rough", _line(_cut, "first_rough"))
	_rough = rough
	_carried = carried
	_refresh_prompts()


func rough_count() -> int:
	return _rough


func carried() -> Dictionary:
	return _carried


# ═════════════════════════════════════════════════════════════════════════════════════ the cutter's stone
func _set_up_cutter() -> void:
	_cutter_entry = _entry_by_id(String(_cut.get("id", "gw_cutter")))
	if _cutter_entry.is_empty():
		return
	_cutter = _cutter_entry["pos"]
	_dial = Dial.new()
	_dial.name = "GwDial"
	_dial.position = _cutter + Vector2(0, 1)
	_dial.lift = float(_cut.get("dial_y", -15.0))
	_dial.colors = _colors
	kit.scenery.add_child(_dial)
	_hold_fx = HoldFx.new()
	_hold_fx.name = "GwHoldFx"
	_hold_fx.visible = false
	kit.scenery.add_child(_hold_fx)


func start_hold() -> void:
	if _holding or _rough <= 0:
		return
	_holding = true
	_hold_t = 0.0
	_hold_fx.visible = true
	_hold_fx.color = _colors[_quarter] if _quarter >= 0 and _quarter < _colors.size() else Color.WHITE
	kit.hint(_line(_cut, "start"))
	if kit.companion != null and kit.companion.is_met():
		# it sits and watches the light come round (it looks the way the light is)
		kit.companion.glance_toward(kit.companion.position + FacetLight.direction(_angle) * 120.0)


func holding() -> bool:
	return _holding


func _update_hold(delta: float) -> void:
	if not _holding:
		return
	var need := float(_cut.get("hold_s", 1.6))
	var r := GwAlmanac.hold_step(_hold_t, kit.player.velocity.length(), delta, need)
	_hold_t = float(r["t"])
	if bool(r["broken"]) or kit.player.position.distance_to(_cutter) > float(_cut.get("reach", 48.0)) + 10.0:
		_stop_hold()
		kit.hint(_line(_cut, "broken"))
		return
	_hold_fx.position = kit.player.position
	_hold_fx.amount = clampf(_hold_t / need, 0.0, 1.0)
	_hold_fx.color = _colors[_quarter] if _quarter >= 0 else Color.WHITE
	_hold_fx.queue_redraw()
	if bool(r["done"]):
		_stop_hold()
		send_world.call("cut", {})


func _stop_hold() -> void:
	_holding = false
	if _hold_fx != null:
		_hold_fx.visible = false


func _on_cut(item: String, q: int) -> void:
	var i := _glint_keys.find(item)
	var name := String(_names[i]) if i >= 0 and i < _names.size() else "cut"
	kit.hint(_line(_cut, "cut") % name)
	if _dial != null:
		_dial.flash(i if i >= 0 else q)
	if kit.companion != null and kit.companion.is_met():
		kit.companion.notify_interaction(_cutter, "gw_cut", ["bright", "small"])


# ══════════════════════════════════════════════════════════════════════════════════════════ the settings
func _set_up_settings() -> void:
	_spots = []
	_set_entries = []
	for c in _gems:
		if is_instance_valid(c):
			(c as Node).queue_free()
	_gems = []
	var ids: Array = _sets.get("ids", [])
	var tex: Texture2D = load("res://assets/sprites/gw_set_glint@2x.png") if ResourceLoader.exists("res://assets/sprites/gw_set_glint@2x.png") else null
	for i in (_sets.get("spots", []) as Array).size():
		var at := WorldData.to_vec2(_sets["spots"][i])
		_spots.append(at)
		_set_entries.append(_entry_by_id(String(ids[i]) if i < ids.size() else ""))
		var gem := Sprite2D.new()
		gem.name = "GwSetGlint%d" % i
		gem.texture = tex
		gem.scale = Vector2(0.5, 0.5)
		gem.centered = false
		if tex != null:
			# the crystal's point (14, 34 in the @2x image) sits in the cup, `glint_y` above the setting's foot
			gem.offset = Vector2(-14.0, -34.0 + float(_sets.get("glint_y", -10.0)) * 2.0)
		gem.position = at + Vector2(0, 1)
		gem.visible = false
		kit.scenery.add_child(gem)
		_gems.append(gem)
	if _beams == null:
		_beams = Beams.new()
		_beams.name = "GwBeams"
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_beams.material = add
		kit.world_art.add_child(_beams)
	_beams.center = _center
	_beams.lift = float(_sets.get("glint_y", -10.0))
	_beams.end = float(_sets.get("beam_end", 40.0))
	_refresh_prompts()


## A glint on the rim (from the server, or the join): { setting, color ("gold", ...), by, name, left_ms, life_ms }.
func add_set(rec: Dictionary) -> void:
	var i := int(rec.get("setting", -1))
	var c := _names.find(String(rec.get("color", "")))
	if i < 0 or i >= _spots.size() or c < 0:
		return
	var fresh := not _set.has(i)
	_set[i] = { "color": c, "by": String(rec.get("by", "")), "name": String(rec.get("name", "")),
		"t0": Time.get_ticks_msec(), "left_ms": int(rec.get("left_ms", 0)), "life_ms": maxi(1, int(rec.get("life_ms", 1))) }
	(_gems[i] as Sprite2D).visible = true
	_update_settings(0.0)
	_refresh_prompts()
	if fresh and kit.player.position.distance_to(_center) < 700.0:
		if String(rec.get("by", "")) == Net.local_id():
			kit.hint(_line(_sets, "set") % _names[c])
		else:
			_say_once("first_ray", _line(_sets, "first_ray"))
		if kit.companion != null and kit.companion.is_met():
			kit.companion.glance_toward(_center)


func set_count() -> int:
	return _set.size()


func set_at(i: int) -> Dictionary:
	return _set.get(i, {})


## Every STEP: each set glint's strength (dulling at the end of its life), its glow from where the light stands, the
## rays; and the examine words.
func _update_settings(_dt: float) -> void:
	if _spots.is_empty():
		return
	var now := Time.get_ticks_msec()
	var fade := int(float(_sets.get("fade_s", 240.0)) * 1000.0)
	var gone: Array = []
	var rays: Array = []
	var full := GwAlmanac.full_rose(_set.size(), _spots.size())
	for i in _set.keys():
		var s: Dictionary = _set[i]
		var left := int(s["left_ms"]) - (now - int(s["t0"]))
		var strength := GwAlmanac.set_strength(left, fade)
		if strength <= 0.0:
			gone.append(i)
			continue
		var glow := 1.0 if full else GwAlmanac.setting_glow(_spots[i], _center, _angle,
			float(_sets.get("floor", 0.16)), float(_sets.get("power", 4.0)))
		var col: Color = _colors[int(s["color"])]
		var gem: Sprite2D = _gems[i]
		gem.modulate = Color(col.r * (0.75 + 0.45 * glow), col.g * (0.75 + 0.45 * glow), col.b * (0.75 + 0.45 * glow), 0.35 + 0.65 * strength)
		rays.append({ "from": _spots[i], "color": col, "a": glow * strength })
	for i in gone:
		_set.erase(i)
		(_gems[i] as Sprite2D).visible = false
	if not gone.is_empty():
		_refresh_prompts()
	if _beams != null and _beams.update_rays(rays):
		_beams.queue_redraw()
	if full and not _full and kit.player.position.distance_to(_center) < 700.0:
		_say_once("full", _line(_sets, "full"))
		if kit.companion != null and kit.companion.is_met():
			kit.companion.glance_toward(_center)
	_full = full


## Which glint Use would set: a colour the rim lacks if you carry one, else the first you carry.
func _pick_glint() -> String:
	var on_rim := {}
	for s in _set.values():
		on_rim[int((s as Dictionary)["color"])] = true
	var first := ""
	for k in _glint_keys:
		if int(_carried.get(k, 0)) <= 0:
			continue
		if first == "":
			first = k
		if not on_rim.has(_glint_keys.find(k)):
			return k
	return first


func set_glint(i: int) -> void:
	var item := _pick_glint()
	if item == "" or i < 0:
		return
	send_world.call("set", { "setting": i, "item": item })


## The examine words and prompts, after anything changes (the bag, a glint set or dulled).
func _refresh_prompts() -> void:
	if kit == null:
		return
	var has_glint := _pick_glint() != ""
	for i in _set_entries.size():
		var e: Dictionary = _set_entries[i]
		if e.is_empty():
			continue
		if not e.has("_gw_lore"):
			e["_gw_lore"] = String(e.get("lore", ""))
		if _set.has(i):
			var s: Dictionary = _set[i]
			var who := String(s["name"]) if String(s["name"]) != "" else "someone"
			e["lore"] = _line(_sets, "lit") % [_names[int(s["color"])], who]
			e.erase("prompt")
		else:
			e["lore"] = String(e["_gw_lore"]) + (" " + _line(_sets, "need") if not has_glint else "")
			if has_glint:
				e["prompt"] = "Set a glint"
			else:
				e.erase("prompt")
	if not _cutter_entry.is_empty():
		if _rough > 0:
			_cutter_entry["prompt"] = "Hold up a shard"
		else:
			_cutter_entry.erase("prompt")
	kit.invalidate_nearest()


# ═════════════════════════════════════════════════════════════════════════════════ the stone's two places
func _update_marks() -> void:
	if _facets == null or not is_instance_valid(_facets):
		_facets = kit.host.find_child("FacetsDirector", true, false) if kit.host != null else null
		_was_done = false
		_marks_ours = false
		if _facets == null:
			return
	if not _facets.has_method("is_found") or not bool(_facets.is_found()):
		return
	var join: FacetJoin = _facets.join()
	if join == null:
		return
	var pairs: Array = _marks.get("pairs", [])
	var day := kit.today()
	if day != _mark_day and not pairs.is_empty() and not join.done:
		_mark_day = day
		var pr: Dictionary = pairs[GwAlmanac.day_pair(day, pairs.size(), int(_marks.get("salt", 0)))]
		join.marks = { "you": WorldData.to_vec2(pr["you"]), "companion": WorldData.to_vec2(pr["companion"]) }
		_marks_ours = true
	if not _marks_ours:
		return
	var p := kit.player.position
	var had := DailyFindDirector.had_today(_world, String(_marks.get("find", "gw_sliver")), day)
	if not had and not join.done and p.distance_to(join.center) <= join.cfg("reach"):
		_say_once("turned", _line(_marks, "turned"))
	if join.done and not _was_done and not had:
		_claim_pending = true
	_was_done = join.done
	if _claim_pending and p.distance_to(join.center) <= 190.0:
		_claim_pending = false
		send_find.call(String(_marks.get("find", "gw_sliver")), 0)


func marks_today() -> Dictionary:
	if _facets == null or not is_instance_valid(_facets) or _facets.join() == null:
		return {}
	return (_facets.join() as FacetJoin).marks


# ═══════════════════════════════════════════════════════════════════════════════════ the singing spires
func _set_up_spires(data: Dictionary) -> void:
	_spires = []
	var kinds: Array = _spire_cfg.get("kinds", ["gw_spire"])
	for t in data.get("trees", []):
		if t is Array and (t as Array).size() >= 3 and kinds.has(String(t[2])):
			_spires.append(Vector2(float(t[0]), float(t[1])))
	_sounds = []
	for path in _spire_cfg.get("sounds", []):
		if ResourceLoader.exists(String(path)):
			_sounds.append(load(String(path)))
	for i in 3:
		var pl := AudioStreamPlayer2D.new()
		pl.name = "GwSpireNote%d" % i
		pl.max_distance = 600.0
		kit.scenery.add_child(pl)
		_players.append(pl)
	for i in 4:
		var sp := Sparkle.new()
		sp.name = "GwSparkle%d" % i
		sp.visible = false
		sp.set_process(false)
		kit.scenery.add_child(sp)
		_sparkles.append(sp)


func _update_spires(dt: float) -> void:
	var p := kit.player.position
	var moving := kit.player.velocity.length() > 8.0
	_still_t = 0.0 if moving else _still_t + dt
	if p.distance_to(_spire_at) > SPIRE_MOVE:
		_spire_at = p
		_gather_spires(p)
	if _near_spires.is_empty():
		return
	var window := float(_spire_cfg.get("window", 0.9985))
	var gap := float(_spire_cfg.get("gap_s", 1.1)) * (2.5 if moving else 1.0)
	var cd := float(_spire_cfg.get("cooldown_s", 16.0))
	for s in _near_spires:
		s["cd"] = maxf(0.0, float(s["cd"]) - dt)
		var faces: Array = s["faces"]
		var prev: Array = s["prev"]
		for f in faces.size():
			var g := GwAlmanac.glint(faces[f], s["pos"], p, _angle)
			var was := float(prev[f])
			prev[f] = g
			if g >= window and was < window and float(s["cd"]) <= 0.0 and _since_ring >= gap:
				s["cd"] = cd
				_ring(s, f)


## The spires within reach, each with its faces and how squarely each faced you a moment ago (so arriving rings
## nothing: only the light coming round, or you moving, does).
func _gather_spires(p: Vector2) -> void:
	var r := float(_spire_cfg.get("range", 230.0))
	var keep := {}
	for s in _near_spires:
		keep[s["pos"]] = s
	_near_spires = []
	for at: Vector2 in _spires:
		if absf(at.x - p.x) > r or absf(at.y - p.y) > r or at.distance_to(p) > r:
			continue
		if keep.has(at):
			_near_spires.append(keep[at])
			continue
		var faces := GwAlmanac.spire_faces(at)
		var prev: Array = []
		for f in faces:
			prev.append(GwAlmanac.glint(f, at, p, _angle))
		_near_spires.append({ "pos": at, "faces": faces, "prev": prev, "cd": 0.0 })


func near_spires() -> int:
	return _near_spires.size()


func _ring(s: Dictionary, f: int) -> void:
	_since_ring = 0.0
	var at: Vector2 = s["pos"]
	var face: Vector2 = (s["faces"] as Array)[f]
	var h := 26.0 + float(DayClock.mix(int(at.x) * 31 + int(at.y), f) % 18)
	var sp: Sparkle = _sparkles[_next_player % _sparkles.size()]
	sp.position = at + Vector2(0, 1)
	sp.at = Vector2(face.x * 3.0, -h)
	sp.color = Color(1.0, 0.97, 0.9)
	sp.start()
	if not _sounds.is_empty():
		var pl: AudioStreamPlayer2D = _players[_next_player % _players.size()]
		var db := float(_spire_cfg.get("volume_db", -21.0)) + Music.sound_offset_db()
		if db > -60.0:
			pl.stream = _sounds[DayClock.mix(int(at.x * 3.0 + at.y), f) % _sounds.size()]
			pl.position = at + Vector2(0, -h)
			pl.volume_db = db
			pl.play()
	_next_player += 1
	_say_once("first_spire", _line(_spire_cfg, "first"))
	if kit.player.is_sitting() and _still_t > 2.0:
		_say_once("still_spire", _line(_spire_cfg, "still"))
	if kit.companion != null and kit.companion.is_met() and kit.companion.position.distance_to(at) < 300.0:
		kit.companion.glance_toward(at + Vector2(0, -h))
	rang.emit(at)


# ═════════════════════════════════════════════════════════════════════════════════ taps, Use, the server
func on_entry(entry: Dictionary) -> bool:
	var id := String(entry.get("id", ""))
	if id == String(_cut.get("id", "gw_cutter")) and _rough > 0:
		if kit.player.position.distance_to(_cutter) > float(_cut.get("reach", 48.0)) + 8.0:
			return false
		start_hold()
		return true
	var i := _set_entries.find(entry)
	if i >= 0 and not _set.has(i) and _pick_glint() != "":
		if kit.player.position.distance_to(_spots[i]) > float(_sets.get("reach", 44.0)) + 8.0:
			return false
		set_glint(i)
		return true
	return false


func place_action() -> Dictionary:
	if kit.player.is_sitting() or _holding:
		return {}
	if _near_setting >= 0 and not _set.has(_near_setting):
		var item := _pick_glint()
		if item != "":
			return { "verb": "Set", "icon": item, "rank": 2 }
	if _near_cutter and _rough > 0:
		return { "verb": "Hold up", "icon": String(_cut.get("rough", "gw_rough")), "rank": 2 }
	return {}


func place_look() -> void:
	_look_round()


func place_use() -> void:
	if _near_setting >= 0 and not _set.has(_near_setting) and _pick_glint() != "":
		set_glint(_near_setting)
	elif _near_cutter and _rough > 0:
		start_hold()


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"cut_ok":
			_on_cut(String(payload.get("item", "")), int(payload.get("quarter", -1)))
		"cut_refused":
			match String(payload.get("reason", "")):
				"need":
					kit.hint(_line(_cut, "need"))
				"away":
					kit.hint(_line(_cut, "broken"))
		"glint_set":
			add_set(payload)
		"set_refused":
			match String(payload.get("reason", "")):
				"taken":
					kit.hint(_line(_sets, "taken"))
				"away":
					kit.hint(_line(_sets, "away"))
				"none":
					kit.hint(_line(_sets, "need"))
		"settings":
			for rec in payload.get("set", []):
				if rec is Dictionary:
					add_set(rec)


# ═══════════════════════════════════════════════════════════════════════════════════════ the drawings
## The cutter's little dial: four faces round a point on its top, one per quarter of the sky, the one the light
## stands in lit. Redrawn only when the quarter changes (every 2.5 minutes) or after a cut.
class Dial extends Node2D:
	var quarter := -1
	var lift := -15.0
	var colors: Array = []
	var _flash := 0.0
	var _flash_q := -1

	func _ready() -> void:
		set_process(false)

	func flash(q: int) -> void:
		_flash = 1.0
		_flash_q = q
		set_process(true)

	func _process(delta: float) -> void:
		_flash = maxf(0.0, _flash - delta * 1.2)
		queue_redraw()
		if _flash <= 0.0:
			set_process(false)

	func _draw() -> void:
		var c := Vector2(0, lift - 1.0)
		# the quarters, in screen space: NW, NE, SE, SW (the ground squashed, as the camera sees it)
		var dirs := [Vector2(-1, -0.62), Vector2(1, -0.62), Vector2(1, 0.62), Vector2(-1, 0.62)]
		for q in 4:
			var d: Vector2 = dirs[q]
			var tip := c + d * 5.5
			var a := c + Vector2(d.x * 2.2, 0)
			var b := c + Vector2(0, d.y * 2.2)
			var col: Color = colors[q] if q < colors.size() else Color.WHITE
			var on := q == quarter
			var k := 1.0 if on else 0.45
			if q == _flash_q:
				k = maxf(k, 0.45 + 0.55 * _flash)
			draw_colored_polygon(PackedVector2Array([a, tip, b, c]), Color(col.r * k + (0.25 if on else 0.0),
				col.g * k + (0.25 if on else 0.0), col.b * k + (0.25 if on else 0.0), 0.95))
			if on:
				draw_line(c, tip, Color(1, 1, 1, 0.8), 1.0)
		if _flash > 0.0:
			var r := 3.0 + 10.0 * (1.0 - _flash)
			draw_arc(c, r, 0.0, TAU, 16, Color(1, 1, 1, 0.7 * _flash), 1.0)


## A shard held up to the light: a small faceted glint over your head, brightening as the light cuts it.
class HoldFx extends Node2D:
	var amount := 0.0
	var color := Color.WHITE

	func _draw() -> void:
		var c := Vector2(0, -34.0)
		var r := 2.5 + 1.5 * amount
		var pts := PackedVector2Array([c + Vector2(0, -r * 1.4), c + Vector2(r, 0), c + Vector2(0, r * 1.4), c + Vector2(-r, 0)])
		draw_colored_polygon(pts, color.lerp(Color.WHITE, 0.3 * amount))
		draw_line(pts[0], pts[2], Color(1, 1, 1, 0.5), 1.0)
		var g := 5.0 + 9.0 * amount
		draw_circle(c, g, Color(color.r, color.g, color.b, 0.12 + 0.18 * amount))
		var s := 4.0 + 8.0 * amount
		draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), Color(1, 1, 1, 0.5 * amount), 1.0)
		draw_line(c + Vector2(0, -s), c + Vector2(0, s), Color(1, 1, 1, 0.5 * amount), 1.0)


## The rays from the set glints to the stone: one tapered polygon each, additive, redrawn only when a ray's strength
## has moved enough to see (the light turns 36 degrees a minute, so a few times a second at most).
class Beams extends Node2D:
	var center := Vector2.ZERO
	var lift := -10.0
	var end := 40.0
	var _rays: Array = []

	## Returns whether anything changed enough to redraw.
	func update_rays(rays: Array) -> bool:
		var changed := rays.size() != _rays.size()
		if not changed:
			for i in rays.size():
				if absf(float(rays[i]["a"]) - float(_rays[i]["a"])) > 0.015 or rays[i]["from"] != _rays[i]["from"]:
					changed = true
					break
		if changed:
			_rays = rays
		return changed

	func rays() -> Array:
		return _rays

	func _draw() -> void:
		var pool := Color(0, 0, 0, 0)
		var target := center + Vector2(0, -8.0)
		for r in _rays:
			var a := float(r["a"])
			if a <= 0.01:
				continue
			var col: Color = r["color"]
			var s: Vector2 = (r["from"] as Vector2) + Vector2(0, lift)
			var d := target - s
			var length := d.length() - end
			if length <= 4.0:
				continue
			d = d.normalized()
			var n := Vector2(-d.y, d.x)
			var e := s + d * length
			var near := Color(col.r, col.g, col.b, 0.55 * a)
			var far := Color(col.r, col.g, col.b, 0.16 * a)
			draw_polygon(PackedVector2Array([s + n * 1.5, e + n * 8.0, e - n * 8.0, s - n * 1.5]),
				PackedColorArray([near, far, far, near]))
			draw_line(s, s + d * length * 0.7, Color(1, 1, 1, 0.22 * a), 1.0)
			draw_circle(s, 3.0 + 2.0 * a, Color(col.r, col.g, col.b, 0.35 * a))
			pool += Color(col.r * a, col.g * a, col.b * a, a)
		if pool.a > 0.01:
			var k := minf(1.0, pool.a)
			var pc := Color(pool.r / pool.a, pool.g / pool.a, pool.b / pool.a, 1.0)
			draw_circle(center + Vector2(0, -2), 46.0, Color(pc.r, pc.g, pc.b, 0.05 * k))
			draw_circle(center + Vector2(0, -2), 28.0, Color(pc.r, pc.g, pc.b, 0.08 * k))


## A spire's face flashing: a small four-pointed star that blooms and fades in under a second. Processes only while
## it shows.
class Sparkle extends Node2D:
	var at := Vector2.ZERO
	var color := Color.WHITE
	var _t := 1.0

	func start() -> void:
		_t = 0.0
		visible = true
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta / 0.9
		if _t >= 1.0:
			visible = false
			set_process(false)
			return
		queue_redraw()

	func _draw() -> void:
		var k := sin(_t * PI)
		var s := 2.0 + 7.0 * k
		var c := Color(color.r, color.g, color.b, 0.9 * k)
		draw_circle(at, 1.2 + 2.5 * k, Color(color.r, color.g, color.b, 0.35 * k))
		draw_line(at + Vector2(-s, 0), at + Vector2(s, 0), c, 1.0)
		draw_line(at + Vector2(0, -s * 1.3), at + Vector2(0, s * 1.3), c, 1.0)
		var t := s * 0.4
		draw_line(at + Vector2(-t, -t), at + Vector2(t, t), Color(c.r, c.g, c.b, c.a * 0.6), 1.0)
		draw_line(at + Vector2(-t, t), at + Vector2(t, -t), Color(c.r, c.g, c.b, c.a * 0.6), 1.0)
