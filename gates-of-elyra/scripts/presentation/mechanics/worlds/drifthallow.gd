extends WorldKitDirector
## DRIFTHALLOW's own director (docs/worlds/drifthallow.md; the world kit's "Your own world director"). The snow keeps
## a record of who passed, for a little while, then fills it back in. Everything here is read from the spec's
## `dh_life` block (rules in the pure DhSnow):
##
##   * LAST NIGHT'S TRACKS: five creatures crossed the snow; one line is fresh each UTC day (DhSnow.today_trail). Where
##     it starts there are a few prints; your companion notices them from afar. Only a FOX can read the rest: it puts
##     its nose down and leads you along the line (a second TrailGuide, the secret's own lead, laying prints in that
##     creature's colour), to what the creature left. Take it: the server's hook pays 3 coins and the thing itself, once
##     a UTC day (Server.Worlds.Drifthallow, `track_find`);
##   * THE LYING FIELD: lie back on one of the five places and sweep an angel into the snow. It stays pressed there,
##     filling slowly back in, and a friend's lying there presses theirs on your screen too (from who is drawn lying,
##     so nothing is sent). Your companion, curled beside you, leaves its own small shape;
##   * SHAPES IN THE SNOW: now and then your companion plays in the deep snow its own shape's way (a fox's listening
##     dive, a bird's wing-print, a rabbit's zigzag, a wolf's roll, a cat shaking its paws), leaving marks that fill in;
##     and two companions near each other tumble about together;
##   * GLASSWATER SINGS: at times the shared clock decides (DhSnow.ice_song), the ice sings its long falling whistle for
##     everyone, a pale crack runs across it, and your companion's ears go up. On clear-ice days (one in five, never
##     announced) the lake is black and clear, with bubbles frozen in it and slow fish under it (one shader quad);
##   * LOOKING BACK: stop after a long walk and the view drifts out to show your line of prints behind you, and your
##     companion's, wandering off and back (on your screen only).
##
## And the owner's three yeses (2026-12-06), kept in their own file beside this one (drifthallow_winter.gd): A SNOWMAN
## TO BUILD at four patches of good snow, together; SKATING on the swept round of Glasswater (all of it on a clear
## day); and ICE FISHING from a stool by one of four holes. This director makes it, feeds it and hands it what's its.
##
## Cost: per frame, the fresh trail's guide while you're near it, the crack while the ice sings, the view while you
## look back; everything else on a 0.25 s timer. The marks redraw at 4 fps (every frame only while one is being made).

const STEP := 0.25
const Winter := preload("res://scripts/presentation/mechanics/worlds/drifthallow_winter.gd")
const DAY_CHECK := 30.0
const TRACK_NEAR := 900.0          # the fresh trail's guide only runs when you're this near its line

var _cfg: Dictionary = {}
var _time := 0.0
var _acc := 0.0
var _day_acc := 0.0
var _day := -2147483648
var _rng := RandomNumberGenerator.new()
var _said: Dictionary = {}
var _marks: SnowMarks = null
var _fp_color := Color(0.30, 0.38, 0.58)
var _fp_rim := Color(0.97, 0.99, 1.0)

# last night's tracks
var _tracks: Dictionary = {}
var _trails: Array = []            # [{ key, start, pts, tint, ... }]
var _today := -1
var _guide: TrailGuide = null
var _printer: GlowTrail = null
var _sign: Sprite2D = null
var _end: Sprite2D = null
var _sign_entry: Dictionary = {}
var _end_entry: Dictionary = {}
var _arrived := false
var _had_day := -1                 # the UTC day we were paid on (this session)
var _pointing := false
var _play_cd := 0.0
## Forced trail for a test or a look: `-- --dh-trail=<0..4>`; -1 the clock's own.
var force_trail := -1

# the Lying Field
var _angels: Dictionary = {}
var _angel_seats: Dictionary = {}  # seat index -> true
var _lie_t := 0.0
var _pressed := false
var _was_lying := false
var _my_seat := -1
var _peers_lying: Dictionary = {}  # peer id -> { seat, t, pressed }
var _angel_log: Array = []         # [{ pos, at }] for the row

# shapes in the snow
var _play: Dictionary = {}
var _play_in := 30.0
var _act: Dictionary = {}          # the play in progress { kind, phase, t, spot }
var _together_cd := 0.0

# Glasswater
var _ice: Dictionary = {}
var _lake_center := Vector2.ZERO
var _lake_r := 0.0
var _circles: Array = []           # [Vector3(x, y, r)]
var _clear := false
var _clear_view: ClearIce = null
var _crack: IceCrack = null
var _song_slot := -1
var _sounds: Array = []
var _clear_peered := false
## Forced clear ice: 1 on, 0 off, -1 the clock's own. `-- --dh-clear-ice=on|off`.
var force_clear := -1

# looking back
var _lb: Dictionary = {}
var _line_me: Array = []
var _line_comp: Array = []
var _still := 0.0
var _last_pos := Vector2.INF
var _looking := false
var _look_v := 0.0                 # 0..1 how far out the view is
var _look_view: Dictionary = {}
var _look_cd := 0.0
var _looks := 0
var _trail_view: LookBackTrail = null

# the owner's three yeses: snowmen, skating, ice fishing
var _winter: Winter = null
var _place_from: Object = null
var _prints_bound := false


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--dh-trail="):
			force_trail = int(s.get_slice("=", 1))
		elif s.begins_with("--dh-clear-ice="):
			force_clear = { "on": 1, "off": 0 }.get(s.get_slice("=", 1), -1)
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	_cfg = data.get("dh_life", {})
	if _cfg.is_empty():
		return
	var fp: Dictionary = data.get("atmosphere", {}).get("footprints", {})
	_fp_color = WorldData.to_color(fp.get("color", [0.30, 0.38, 0.58]))
	_fp_rim = WorldData.to_color(fp.get("rim", [0.97, 0.99, 1.0]))
	_marks = SnowMarks.new()
	_marks.name = "DhSnowMarks"
	_marks.setup(_fp_color, _fp_rim)
	kit.world_art.add_child(_marks)
	_configure_tracks()
	_configure_angels()
	_play = _cfg.get("play", {})
	_play_in = _gap()
	_configure_ice(data)
	_lb = _cfg.get("look_back", {})
	_winter = Winter.new()
	_winter.name = "DhWinter"
	add_child(_winter)
	_winter.setup(kit, self, data, _cfg, _circles)
	_refresh_day()


# ── for tests and looks ──────────────────────────────────────────────────────────────────────────────────────────

func today_trail() -> int:
	return _today


func set_trail(i: int) -> void:
	force_trail = i
	_day = -2147483648
	_refresh_day()


func trail_guide() -> TrailGuide:
	return _guide


func end_entry() -> Dictionary:
	return _end_entry


func sign_entry() -> Dictionary:
	return _sign_entry


func marks() -> SnowMarks:
	return _marks


func clear_ice() -> bool:
	return _clear


func set_clear_ice(on: int) -> void:
	force_clear = on
	_day = -2147483648
	_refresh_day()


func clear_view() -> ClearIce:
	return _clear_view


func crack() -> IceCrack:
	return _crack


func is_looking_back() -> bool:
	return _looking


func look_level() -> float:
	return _look_v


func line_points() -> Array:
	return _line_me


func reset_look() -> void:
	_look_cd = 0.0
	_line_me.clear()
	_line_comp.clear()


func play_now(kind: String) -> void:
	_start_play(kind)


func play_state() -> Dictionary:
	return _act


func step(delta: float) -> void:
	_acc = STEP
	update(delta)


func winter() -> Winter:
	return _winter


## The swept round of Glasswater: the clear-ice quad over just that circle, a little paler (Winter asks for it).
func make_rink(center: Vector2, r: float, alpha: float) -> Node2D:
	var v := ClearIce.new()
	v.name = "DhRink"
	var cfg: Dictionary = (_ice.get("clear", {}) as Dictionary).duplicate()
	cfg["alpha"] = alpha
	v.setup(Rect2(center - Vector2(r, r), Vector2(r, r) * 2.0), kit.world_art.wood_ground(), center, cfg, Vector3(center.x, center.y, r))
	kit.world_art.add_child(v)
	return v


# ── per frame ────────────────────────────────────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	if _cfg.is_empty() or kit.player == null or kit.companion == null:
		return
	_time += delta
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_refresh_day()
	_update_trail(delta)
	_update_song(delta)
	_update_play(delta)
	_update_look(delta)
	if _winter != null:
		_winter.update(delta)
		if not _prints_bound:
			_bind_prints()
	_acc += delta
	if _acc >= STEP:
		var dt := _acc
		_acc = 0.0
		_update_angels(dt)
		_update_clear(dt)
		_record(dt)


## Footprints aren't left on the lake (it's ice): the world's GlowTrail is made after this director, so it's found
## here, once, on the first frame.
func _bind_prints() -> void:
	_prints_bound = true
	var gt := kit.world_art.get_node_or_null("GlowTrail") as GlowTrail if kit.world_art != null else null
	if gt != null:
		gt.skip = _winter.on_lake


func _refresh_day() -> void:
	var day := kit.today()
	if day == _day:
		return
	_day = day
	var n := _trails.size()
	_today = DhSnow.today_trail(day, n, _tracks.get("rule", {}))
	if force_trail >= 0 and force_trail < n:
		_today = force_trail
	_lay_trail()
	_clear = DhSnow.clear_ice(day, _ice.get("clear", {}))
	if force_clear >= 0:
		_clear = force_clear == 1
	if _clear_view != null:
		_clear_view.visible = false
	if _winter != null:
		_winter.set_clear(_clear)


# ── last night's tracks ──────────────────────────────────────────────────────────────────────────────────────────

func _configure_tracks() -> void:
	_tracks = _cfg.get("tracks", {})
	for t in _tracks.get("trails", []):
		var pts: Array = []
		for p in t.get("trail", []):
			pts.append(WorldData.to_vec2(p))
		_trails.append({ "key": String(t.get("key", "")), "start": WorldData.to_vec2(t.get("start", [0, 0])), "pts": pts,
			"tint": WorldData.to_color(t.get("tint", [1, 1, 1])), "sprite": String(t.get("sprite", "")),
			"foot": WorldData.to_vec2(t.get("foot", [0, 0])), "sign": String(t.get("sign", "")),
			"label": String(t.get("label", "")), "lore": String(t.get("lore", "")), "took": String(t.get("took", "")),
			"item_name": String(t.get("item_name", "")), "who": String(t.get("who", "")) })
	if _trails.is_empty():
		return
	var tex_path := String(_tracks.get("sign_sprite", ""))
	_sign = Sprite2D.new()
	_sign.name = "DhTrackSign"
	_sign.texture = load(tex_path) if ResourceLoader.exists(tex_path) else null
	HiArt.fit(_sign)
	_sign.visible = false
	kit.world_art.add_child(_sign)
	_end = Sprite2D.new()
	_end.name = "DhTrackEnd"
	_end.centered = false
	_end.visible = false
	kit.world_art.add_child(_end)
	_sign_entry = { "pos": Vector2.ZERO, "label": "fresh prints", "id": "dh_track_sign", "tags": ["small", "odd"],
		"kind": "prop", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
		"dh_track": "sign", "_taken": true }
	_end_entry = { "pos": Vector2.ZERO, "label": "", "id": "dh_track_end", "tags": ["small", "odd", "old"],
		"kind": "prop", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
		"dh_track": "end", "prompt": "Take", "reach": 60.0, "_taken": true }
	kit.interactables.append(_sign_entry)
	kit.interactables.append(_end_entry)


## Lay out today's line: its sign at the start, its guide, a printer in its creature's colour, what it left (hidden
## until the fox has led you there, or you and your companion come right up to it).
func _lay_trail() -> void:
	_guide = null
	_arrived = false
	_release_point()
	if _sign == null:
		return
	if _today < 0 or _today >= _trails.size():
		_sign.visible = false
		_sign_entry["_taken"] = true
		_end_entry["_taken"] = true
		_end.visible = false
		return
	var t: Dictionary = _trails[_today]
	_sign.position = (t["start"] as Vector2)
	_sign.visible = true
	_sign_entry["pos"] = t["start"]
	_sign_entry["lore"] = t["sign"]
	_sign_entry["_taken"] = false
	var gcfg: Dictionary = (_tracks.get("guide", {}) as Dictionary).duplicate()
	_guide = TrailGuide.new(t["start"], t["pts"], gcfg)
	if _printer == null:
		_printer = GlowTrail.new()
		_printer.name = "DhNightPrints"
		kit.world_art.add_child(_printer)
	var tint: Color = t["tint"]
	_printer.setup({ "scent": { "color": [tint.r, tint.g, tint.b], "life": float(_tracks.get("print_life", 120.0)),
		"size": float(_tracks.get("print_size", 1.8)), "flat": true } }, Callable(self, "_no_walkers"))
	var end: Vector2 = (t["pts"] as Array).back()
	var path := String(t["sprite"])
	_end.texture = load(path) if ResourceLoader.exists(path) else null
	HiArt.fit(_end)
	_end.position = end - (t["foot"] as Vector2)
	_end.modulate.a = 0.0
	_end.visible = false
	_end_entry["pos"] = end
	_end_entry["label"] = t["label"]
	_end_entry["lore"] = t["lore"]
	_end_entry["_taken"] = true
	kit.invalidate_nearest()


func _no_walkers() -> Array:
	return []


func _update_trail(delta: float) -> void:
	if _guide == null or not kit.companion.is_met() or _had_day == _day:
		_release_point()
		return
	var t: Dictionary = _trails[_today]
	var near := kit.player.position.distance_to(_guide.resume_point()) < TRACK_NEAR \
		or kit.player.position.distance_to((t["pts"] as Array).back()) < TRACK_NEAR
	if not near:
		_release_point()
		return
	# stay out of the hare's way: the secret's own lead has the fox while it runs
	if _secret_leading():
		return
	if not _guide.is_done():
		var form := kit.companion.current_form_species()
		var was := _guide.phase
		var pc := kit.companion.pending_command()
		var r := _guide.update(delta, kit.companion.position, kit.player.position, form)
		if String(r["command"]) == "guide" and pc != "come" and pc != "pet":
			kit.companion.issue_command("guide", r["target"], { "hold": bool(r["hold"]) })
		if _guide.phase != TrailGuide.Phase.IDLE:
			kit.companion.postpone_form_drift(30.0)
		for pos in r["prints"]:
			var i := mini(_guide.next_index, (t["pts"] as Array).size() - 1)
			_printer.add_scent(pos + Vector2(0, 6), ((t["pts"] as Array)[i] as Vector2) - pos)
		for e in r["events"]:
			match String(e):
				"sniff", "set_off", "wait":
					_say("track_" + String(e), _tline(String(e)))
				"lost":
					if was == TrailGuide.Phase.LEAD or was == TrailGuide.Phase.WAIT:
						_say("track_lost", _tline("lost"))
				"done":
					_reach_end(true)
		_update_notice(delta)
		if _guide.phase == TrailGuide.Phase.IDLE:
			_update_trail_play(delta, form)
	# you (and your companion) came right up to the end some other way: it shows anyway
	if not _arrived:
		var end: Vector2 = _end_entry["pos"]
		var w := float(_tracks.get("show_within", 60.0))
		if kit.player.position.distance_to(end) < w and kit.companion.position.distance_to(end) < w * 2.0:
			_reach_end(false)


func _update_notice(delta: float) -> void:
	if _arrived:
		_release_point()
		return
	var n := _guide.notice(delta, kit.player.position, kit.companion.bond_value())
	if n["point"]:
		kit.companion.point_at(n["target"], 1.0)
		_pointing = true
		if n["started"]:
			_say("track_notice", _tline("notice"))
	else:
		_release_point()


func _release_point() -> void:
	if _pointing:
		_pointing = false
		kit.companion.point_at(Vector2.ZERO, 0.0)


## In any other shape, near the prints your companion snuffles about in them (a cue that a different nose might know).
func _update_trail_play(delta: float, form: String) -> void:
	_play_cd = maxf(0.0, _play_cd - delta)
	if _play_cd > 0.0 or form == _guide.species() or form == "":
		return
	var at := _guide.resume_point()
	if kit.player.position.distance_to(at) > 160.0 or kit.companion.position.distance_to(at) > 120.0:
		return
	_play_cd = float(_tracks.get("play_interval", 14.0))
	var ang := _rng.randf_range(0.0, TAU)
	kit.companion.issue_command("visit", at + Vector2(cos(ang), sin(ang)) * _rng.randf_range(16.0, 50.0))
	_say("track_play", _tline("play"))


func _reach_end(led: bool) -> void:
	if _arrived:
		return
	_arrived = true
	_end.visible = true
	_end.create_tween().tween_property(_end, "modulate:a", 1.0, 0.8)
	_end_entry["_taken"] = false
	kit.invalidate_nearest()
	if led:
		kit.hint(_tline("arrived"))
	kit.companion.delight_at(_end_entry["pos"])


func _tline(key: String) -> String:
	return String((_tracks.get("lines", {}) as Dictionary).get(key, ""))


func _secret_leading() -> bool:
	var sd: Variant = kit.host.get("_secret_dir") if kit.host != null else null
	if sd == null:
		return false
	var tr: Variant = sd.get("_tracks")
	if tr == null or not is_instance_valid(tr) or tr.guide() == null:
		return false
	return (tr.guide() as TrailGuide).phase != TrailGuide.Phase.IDLE and not (tr.guide() as TrailGuide).is_done()


func on_entry(entry: Dictionary) -> bool:
	if _winter != null and _winter.on_entry(entry):
		return true
	match String(entry.get("dh_track", "")):
		"sign":
			kit.hint(String(entry.get("lore", "")))
			kit.companion.notify_interaction(entry["pos"], "dh_track_sign", ["small", "odd"])
			return true
		"end":
			take_find()
			return true
	return false


## Take what last night's creature left (the server decides and pays).
func take_find() -> void:
	if _today < 0 or _end_entry.get("_taken", true):
		return
	if kit.player.position.distance_to(_end_entry["pos"]) > float(_tracks.get("reach", 70)) + 10.0:
		kit.hint(_tline("away"))
		return
	send_find.call(_today)


var send_find: Callable = func(i: int) -> void: Net.send_world("track_find", { "trail": i })


func place_action() -> Dictionary:
	_place_from = null
	if not _end_entry.is_empty() and not _end_entry.get("_taken", true) \
			and kit.player.position.distance_to(_end_entry["pos"]) <= float(_end_entry.get("reach", 60.0)):
		_place_from = self
		return { "verb": "Take", "icon": "coin", "rank": 3 }
	var w: Dictionary = _winter.place_action() if _winter != null else {}
	if not w.is_empty():
		_place_from = _winter
	return w


func place_use() -> void:
	if _place_from == _winter and _winter != null:
		_winter.place_use()
	elif _place_from == self:
		take_find()


func _on_world_event(event: String, payload: Dictionary) -> void:
	if _winter != null and _winter.on_world_event(event, payload):
		return
	match event:
		"track_find_ok":
			var i := int(payload.get("trail", -1))
			if i == _today:
				_took(i, int(payload.get("coins", 0)))
			if payload.has("balance"):
				kit.wallet(int(payload["balance"]))
		"track_find_refused":
			match String(payload.get("reason", "")):
				"given":
					_had_day = _day
					_hide_end()
					kit.hint(_tline("already"))
				"away":
					kit.hint(_tline("away"))
				"not_today":
					kit.hint(_tline("not_today"))


func _took(i: int, coins: int) -> void:
	_had_day = _day
	var t: Dictionary = _trails[i]
	var line := _tline("given")
	kit.hint(line % [String(t["took"]), coins] if line.contains("%s") else String(t["took"]))
	_hide_end()


func _hide_end() -> void:
	_end_entry["_taken"] = true
	_sign_entry["_taken"] = true
	if _end != null:
		_end.create_tween().tween_property(_end, "modulate:a", 0.35, 1.2)   # the shape stays a while; what it left is gone
	kit.invalidate_nearest()


# ── the Lying Field ──────────────────────────────────────────────────────────────────────────────────────────────

func _configure_angels() -> void:
	_angels = _cfg.get("angels", {})
	var seats: SeatLogic = kit.seats.ensure_seats() if kit.seats != null else null
	if seats == null:
		return
	var prefix := String(_angels.get("seat_prefix", "dh_angel_"))
	for i in seats.size():
		if String(seats.seat(i).get("id", "")).begins_with(prefix):
			_angel_seats[i] = true


func _seat_at(i: int) -> Vector2:
	return (PlayerView.seats.seat(i)["at"] as Vector2) if PlayerView.seats != null else Vector2.ZERO


func _update_angels(dt: float) -> void:
	if _angel_seats.is_empty():
		return
	var lines: Dictionary = _angels.get("lines", {})
	var press_after := float(_angels.get("press_after", 2.0))
	var lying := kit.player.is_sitting() and _angel_seats.has(kit.player.seat_index())
	if lying:
		if not _was_lying:
			_lie_t = 0.0
			_pressed = false
			_my_seat = kit.player.seat_index()
		_lie_t += dt
		if not _pressed and _lie_t >= press_after:
			_pressed = true
			_say("angel_lie", String(lines.get("lie", "")))
			_press_angel(_seat_at(_my_seat))
	elif _was_lying and _pressed:
		# you get up: your angel stays, and your companion's own small shape beside it
		var form := kit.companion.current_form_species()
		var kind := "wings" if form == "bird" else "curl"
		_marks.add(kit.companion.position, kind, float(_angels.get("companion_life", 300.0)), 0.6)
		_say("angel_pressed", String(lines.get("pressed", "")))
	_was_lying = lying
	# friends lying in the field press theirs too (from who is drawn lying: nothing is sent)
	if kit.presence == null:
		return
	var now_peers := {}
	for s in kit.presence.remote_seated():
		var i := int(s["seat"])
		if not _angel_seats.has(i):
			continue
		var id := String(s["id"])
		now_peers[id] = true
		var rec: Dictionary = _peers_lying.get(id, {})
		if rec.is_empty() or int(rec["seat"]) != i:
			rec = { "seat": i, "t": 0.0, "pressed": false }
		rec["t"] = float(rec["t"]) + dt
		if not bool(rec["pressed"]) and float(rec["t"]) >= press_after:
			rec["pressed"] = true
			_press_angel(_seat_at(i))
			if kit.player.position.distance_to(_seat_at(i)) < 420.0:
				_say("angel_friend", String(lines.get("friend", "")))
		_peers_lying[id] = rec
	for id in _peers_lying.keys():
		if not now_peers.has(id):
			_peers_lying.erase(id)


func _press_angel(at: Vector2) -> void:
	_marks.add(at + WorldData.to_vec2(_angels.get("offset", [0, -4])), "angel", float(_angels.get("life", 420.0)),
		float(_angels.get("sweep", 1.4)))
	_angel_log.append({ "pos": at, "at": _time })
	while _angel_log.size() > 12:
		_angel_log.remove_at(0)
	if DhSnow.row(_angel_log, _time, float(_angels.get("row_gap", 60.0)), float(_angels.get("row_window", 120.0))) >= 2:
		if _say("angel_row", String((_angels.get("lines", {}) as Dictionary).get("row", ""))):
			kit.companion.delight_at(at)


# ── shapes in the snow ───────────────────────────────────────────────────────────────────────────────────────────

func _gap() -> float:
	var g: Array = _play.get("gap", [22.0, 46.0])
	return _rng.randf_range(float(g[0]), float(g[1]))


func _update_play(delta: float) -> void:
	if _play.is_empty():
		return
	if not _act.is_empty():
		_run_play(delta)
		return
	_together_cd = maxf(0.0, _together_cd - delta)
	_play_in -= delta
	if _play_in > 0.0:
		return
	_play_in = _gap()
	if not _free_to_play():
		return
	var friend := _friend_companion()
	if friend != null and _together_cd <= 0.0:
		_together_cd = float(_play.get("together", 90.0))
		_start_together(friend)
		return
	_start_play(DhSnow.play_kind(kit.companion.current_form_species()))


func _free_to_play() -> bool:
	if not kit.companion.is_met() or kit.companion.is_resting() or kit.player.is_sitting() or _looking:
		return false
	if _guide != null and _guide.phase != TrailGuide.Phase.IDLE and not _guide.is_done():
		return false
	if _secret_leading() or kit.companion.pending_command() != "":
		return false
	var b := kit.companion.behavior()
	if b != "follow" and b != "idle" and b != "wander" and b != "investigate":
		return false
	return kit.companion.position.distance_to(kit.player.position) < float(_play.get("near_player", 160.0))


func _friend_companion() -> Node2D:
	if kit.presence == null:
		return null
	for a in kit.presence.remote_actors():
		if a is CompanionView and is_instance_valid(a) and (a as Node2D).position.distance_to(kit.companion.position) < 110.0:
			return a
	return null


func _start_play(kind: String) -> void:
	if kind == "":
		return
	var c := kit.companion.position
	var away := (c - kit.player.position)
	if away.length() < 4.0:
		away = Vector2.RIGHT
	var dir := away.normalized().rotated(_rng.randf_range(-0.9, 0.9))
	var dist := 70.0 if kind == "hops" else 36.0
	var spot := _clamp_open(c + dir * dist)
	_act = { "kind": kind, "phase": "listen" if kind == "dive" else "go", "t": 0.0, "spot": spot, "from": c, "hops": 0 }
	if kind == "shake":
		_act["phase"] = "shake"
		kit.companion.show_act("shake")
	_say("play_" + kind, String((_play.get("lines", {}) as Dictionary).get(kind, "")))


func _start_together(friend: Node2D) -> void:
	var f := friend.position
	var spot := f + (f - kit.companion.position).normalized() * 30.0
	_act = { "kind": "together", "phase": "go", "t": 0.0, "spot": _clamp_open(spot), "from": kit.companion.position, "hops": 0 }
	_say("play_together", String((_play.get("lines", {}) as Dictionary).get("together", "")))


## A spot to play at: not out on the ice (the companion can't go there anyway).
func _clamp_open(p: Vector2) -> Vector2:
	for c in _circles:
		var cc := Vector2(c.x, c.y)
		if p.distance_to(cc) < c.z + 8.0:
			return cc + (p - cc).normalized() * (c.z + 12.0)
	return p


func _run_play(delta: float) -> void:
	_act["t"] = float(_act["t"]) + delta
	var t := float(_act["t"])
	var spot: Vector2 = _act["spot"]
	var life := float(_play.get("mark_life", 90.0))
	var pc := kit.companion.pending_command()
	if pc == "come" or pc == "pet" or kit.player.is_sitting():
		_act = {}
		return
	match String(_act["phase"]):
		"listen":
			kit.companion.listen_toward(spot, 1.0)
			if t >= 1.3:
				_act["phase"] = "go"
				_act["t"] = 0.0
		"go":
			kit.companion.issue_command("visit", spot)
			var arrived := kit.companion.position.distance_to(spot) < 10.0
			if String(_act["kind"]) == "hops" and int(_act["hops"]) < 3:
				var from: Vector2 = _act["from"]
				var k := int(_act["hops"])
				var d := from.distance_to(spot)
				if kit.companion.position.distance_to(from) > d * (k + 1) / 4.0:
					_act["hops"] = k + 1
					_marks.add(kit.companion.position, "hop", life, 0.2,
						(spot - from).angle())
					_puff(kit.companion.position, 3)
			if arrived or t > 3.0:
				_land()
		"shake":
			if t > 0.2 and int(_act["hops"]) < 3 and t > float(_act["hops"]) * 0.45:
				_act["hops"] = int(_act["hops"]) + 1
				_puff(kit.companion.position + Vector2(_rng.randf_range(-4, 4), 2), 2)
				kit.companion.glance_toward(kit.companion.position + Vector2(0, 20))
			if t > 1.6:
				_act = {}


func _land() -> void:
	var at := kit.companion.position
	var life := float(_play.get("mark_life", 90.0))
	match String(_act["kind"]):
		"dive":
			_marks.add(at + Vector2(0, 4), "dive", life, 0.2)
			_puff(at, 9)
		"wings":
			_marks.add(at + Vector2(0, 4), "wings", life, 0.5)
			_puff(at, 5)
		"roll":
			_marks.add(at + Vector2(0, 4), "roll", life, 0.6)
			_puff(at, 8)
		"together":
			_puff(at, 7)
			_marks.add(at + Vector2(0, 4), "roll", life, 0.4)
		_:
			_puff(at, 4)
	_act = {}


func _puff(at: Vector2, n: int) -> void:
	var p := SnowPuff.new()
	p.name = "DhSnowPuff"
	p.position = at + Vector2(0, 6)
	p.setup(n, _rng.randi())
	kit.scenery.add_child(p)


# ── Glasswater ───────────────────────────────────────────────────────────────────────────────────────────────────

func _configure_ice(data: Dictionary) -> void:
	_ice = _cfg.get("ice", {})
	var ponds: Array = data.get("ponds", [])
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for k in _ice.get("ponds", []):
		if int(k) < 0 or int(k) >= ponds.size():
			continue
		var pd: Dictionary = ponds[int(k)]
		var c := WorldData.to_vec2(pd["center"])
		var r := float(pd["radius"])
		_circles.append(Vector3(c.x, c.y, r))
		lo = Vector2(minf(lo.x, c.x - r), minf(lo.y, c.y - r))
		hi = Vector2(maxf(hi.x, c.x + r), maxf(hi.y, c.y + r))
	if _circles.is_empty():
		return
	_lake_center = (lo + hi) * 0.5
	_lake_r = (hi - lo).length() * 0.5
	var sing: Dictionary = _ice.get("sing", {})
	for path in sing.get("sounds", []):
		if ResourceLoader.exists(String(path)):
			_sounds.append(load(String(path)))
	_crack = IceCrack.new()
	_crack.name = "DhIceCrack"
	_crack.visible = false
	kit.world_art.add_child(_crack)
	_clear_view = ClearIce.new()
	_clear_view.name = "DhClearIce"
	_clear_view.setup(Rect2(lo, hi - lo).grow(24.0), kit.world_art.wood_ground(), _lake_center, _ice.get("clear", {}))
	_clear_view.visible = false
	kit.world_art.add_child(_clear_view)


## For tests and looks: run the ice's song as if the clock read `unix_ms`.
func sing_at(unix_ms: int, delta := 0.1) -> void:
	_update_song(delta, unix_ms)


func _update_song(delta: float, at_ms := -1) -> void:
	if _crack == null:
		return
	var sing: Dictionary = _ice.get("sing", {})
	var s := DhSnow.ice_song(kit.now_ms() if at_ms < 0 else at_ms, sing)
	if not bool(s["on"]):
		if _crack.visible:
			_crack.fade(delta)
		return
	var cracks: Array = sing.get("cracks", [])
	if int(s["slot"]) != _song_slot:
		_song_slot = int(s["slot"])
		var pts: Array = []
		for p in cracks[int(s["crack"]) % cracks.size()]:
			pts.append(WorldData.to_vec2(p))
		_crack.move_to_front()   # over the swept round and the clear ice
		_crack.start(pts)
		_sing_heard(pts, float(s["t"]))
	_crack.set_t(float(s["t"]))
	var mid: Vector2 = _crack.mid()
	if kit.player.position.distance_to(mid) < float(sing.get("hear", 1300.0)) and kit.companion.is_met():
		kit.companion.listen_toward(mid, 1.0)


func _sing_heard(pts: Array, t: float) -> void:
	var sing: Dictionary = _ice.get("sing", {})
	var mid: Vector2 = pts[pts.size() / 2]
	var hear := float(sing.get("hear", 1300.0))
	if kit.player.position.distance_to(mid) > hear or t > 0.4:
		return
	var lines: Dictionary = sing.get("lines", {})
	_say("ice_first", String(lines.get("first", "")))
	if _said.has("ice_first") and not _said.has("ice_companion") and kit.companion.is_met():
		_later(2.0, func() -> void: _say("ice_companion", String(lines.get("companion", ""))))
	if _sounds.is_empty():
		return
	var level := float(sing.get("volume_db", -10.0)) + Music.sound_offset_db()
	if level <= -60.0:
		return
	var p := AudioStreamPlayer2D.new()
	p.name = "DhIceSong"
	p.stream = _sounds[_song_slot % _sounds.size()]
	p.volume_db = level
	p.max_distance = hear
	p.position = mid
	kit.world_art.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _update_clear(_dt: float) -> void:
	if _clear_view == null:
		return
	var c: Dictionary = _ice.get("clear", {})
	var near := kit.player.position.distance_to(_lake_center) < _lake_r + float(c.get("near", 520.0))
	var rink: Variant = _winter.rink_view() if _winter != null else null
	if rink != null:
		(rink as ClearIce).visible = near and not _clear
		if near and not _clear:
			(rink as ClearIce).set_time(float(kit.now_ms() % 3_600_000) / 1000.0)
	_clear_view.visible = _clear and near
	if not _clear_view.visible:
		return
	_clear_view.set_time(float(kit.now_ms() % 3_600_000) / 1000.0)
	var edge := _nearest_shore(kit.player.position)
	if kit.player.position.distance_to(edge) < 180.0:
		var lines: Dictionary = c.get("lines", {})
		_say("clear_first", String(lines.get("first", "")))
		if not _clear_peered and kit.companion.is_met() and _free_to_play():
			_clear_peered = true
			kit.companion.issue_command("visit", edge + (edge - _lake_center).normalized() * 6.0)
			_later(3.0, func() -> void:
				kit.companion.glance_toward(_lake_center)
				_say("clear_companion", String(lines.get("companion", ""))))


## The point on the lake's shore nearest `p` (the nearest pond's rim, pushed out of the others).
func _nearest_shore(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for c in _circles:
		var cc := Vector2(c.x, c.y)
		var q: Vector2 = cc + (p - cc).normalized() * (c.z + 6.0)
		var inside_other := false
		for o in _circles:
			if o != c and q.distance_to(Vector2(o.x, o.y)) < o.z:
				inside_other = true
		if not inside_other and q.distance_to(p) < best.distance_to(p):
			best = q
	return best if best != Vector2.INF else _lake_center


# ── looking back ─────────────────────────────────────────────────────────────────────────────────────────────────

func _record(dt: float) -> void:
	if _lb.is_empty():
		return
	var p := kit.player.position
	var window := float(_lb.get("window", 150.0))
	var maxp := int(_lb.get("max_points", 400))
	DhSnow.record(_line_me, p, _time, 12.0, window, maxp)
	DhSnow.record(_line_comp, kit.companion.position, _time, 12.0, window, maxp)
	if _last_pos != Vector2.INF and p.distance_to(_last_pos) < 2.0 and not kit.player.is_sitting():
		_still += dt
	else:
		_still = 0.0
		if _looking:
			_end_look()
	_last_pos = p
	_look_cd = maxf(0.0, _look_cd - dt)
	if _looking or _look_cd > 0.0 or not kit.companion.is_met():
		return
	var cam: Variant = kit.host.get("_camera") if kit.host != null else null
	if not cam is CameraRig or (cam as CameraRig)._cinematic:
		return
	var view := (cam as CameraRig).get_viewport_rect().size
	var v := DhSnow.look_back(_line_me, _still, view, _lb)
	if bool(v["ok"]):
		_begin_look(v)


func _begin_look(v: Dictionary) -> void:
	_looking = true
	_look_view = v
	_looks += 1
	_look_cd = float(_lb.get("cooldown", 150.0))
	var lines: Array = _lb.get("lines", [])
	if not lines.is_empty():
		kit.hint(String(lines[mini(_looks - 1, lines.size() - 1)]))
	if _trail_view == null:
		_trail_view = LookBackTrail.new()
		_trail_view.name = "DhLookBack"
		_trail_view.setup(_fp_color, _fp_rim)
		kit.world_art.add_child(_trail_view)
	_trail_view.show_lines(_line_me.duplicate(), _line_comp.duplicate(), _time)
	kit.companion.glance_toward((_line_me[0]["pos"] as Vector2))


func _end_look() -> void:
	_looking = false
	if _trail_view != null:
		_trail_view.fade_out()


func _update_look(delta: float) -> void:
	var cam: Variant = kit.host.get("_camera") if kit.host != null else null
	var want := 1.0 if _looking else 0.0
	if _look_v == want and not _looking:
		return
	_look_v = move_toward(_look_v, want, delta / maxf(0.1, float(_lb.get("ease", 1.4))))
	if not cam is CameraRig:
		return
	var rig := cam as CameraRig
	if _look_v <= 0.0:
		rig.end_hold()
		return
	var e := _look_v * _look_v * (3.0 - 2.0 * _look_v)
	var center: Vector2 = kit.player.position.lerp(_look_view.get("center", kit.player.position), e)
	var zoom := lerpf(1.0, float(_look_view.get("zoom", 1.0)), e)
	rig.hold_view(center, zoom)
	if _looking and _look_v >= 1.0 and kit.companion.position.distance_to(kit.player.position) < 60.0:
		kit.companion.glance_toward((_line_comp[0]["pos"] as Vector2) if not _line_comp.is_empty() else kit.player.position)


# ── small things ─────────────────────────────────────────────────────────────────────────────────────────────────

func _say(key: String, line: String) -> bool:
	if _said.has(key) or line == "":
		return false
	_said[key] = true
	kit.hint(line)
	return true


func _later(secs: float, fn: Callable) -> void:
	var t := get_tree().create_timer(secs) if is_inside_tree() else null
	if t != null:
		t.timeout.connect(fn)


## Shapes pressed into the snow that fill back in: angels, a companion's curl, wing-prints, a fox's dive hole, a roll,
## hop prints. Each is cut into the snow in the footprints' own colours (SnowCut). It lies on the
## ground (a child of WorldArt), redraws at 4 fps while anything is on it, and every frame only while one is being made.
class SnowMarks extends Node2D:
	var _marks: Array = []          # [{ pos, kind, at, life, sweep, ang }]
	var _t := 0.0
	var _acc := 0.0
	var _shade := Color(0.30, 0.38, 0.58)
	var _rim := Color(0.97, 0.99, 1.0)

	func setup(shade: Color, rim: Color) -> void:
		_shade = shade
		_rim = rim

	func add(pos: Vector2, kind: String, life: float, sweep: float, ang := 0.0) -> void:
		for i in range(_marks.size() - 1, -1, -1):
			if String(_marks[i]["kind"]) == kind and (_marks[i]["pos"] as Vector2).distance_to(pos) < 8.0:
				_marks.remove_at(i)
		_marks.append({ "pos": pos, "kind": kind, "at": _t, "life": life, "sweep": maxf(0.05, sweep), "ang": ang })
		if _marks.size() > 80:
			_marks.remove_at(0)
		queue_redraw()

	func count(kind := "") -> int:
		var n := 0
		for m in _marks:
			if kind == "" or String(m["kind"]) == kind:
				n += 1
		return n

	func depth_of(i: int) -> float:
		var m: Dictionary = _marks[i]
		return DhSnow.depth(_t - float(m["at"]), float(m["life"]))

	func age_all(secs: float) -> void:
		_t += secs
		_process(0.0)

	func _process(delta: float) -> void:
		_t += delta
		if _marks.is_empty():
			return
		var making := false
		for i in range(_marks.size() - 1, -1, -1):
			var m: Dictionary = _marks[i]
			var age := _t - float(m["at"])
			if age >= float(m["life"]):
				_marks.remove_at(i)
			elif age < float(m["sweep"]) + 0.5:
				making = true
		_acc += delta
		if making or _acc >= 0.25 or delta == 0.0:
			_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 60.0)
		for m in _marks:
			var p: Vector2 = m["pos"]
			if vis.has_area() and not vis.has_point(p):
				continue
			var age := _t - float(m["at"])
			var a := DhSnow.mark_alpha(age, float(m["life"]))
			if a <= 0.01:
				continue
			var sw := clampf(age / float(m["sweep"]), 0.0, 1.0)
			match String(m["kind"]):
				"angel":
					_angel(p, a, sw)
				"curl":
					_dent(p, Vector2(7, 4), a)
				"wings":
					_wings(p, a, sw, 0.55)
				"dive":
					_dent(p, Vector2(5, 3.2), a)
					draw_colored_polygon(SnowCut.oval(p + Vector2(0.4, 0.2), Vector2(2.9, 1.7)), Color(_rim.r, _rim.g, _rim.b, 0.9 * a))
					for k in 5:   # snow thrown out round the hole
						var ang := -2.6 + k * 0.55
						_dent(p + Vector2(cos(ang) * 8.0, sin(ang) * 4.6), Vector2(1.1, 0.7), a)
				"roll":
					_dent(p, Vector2(11, 5), a)
					for k in 3:
						draw_line(p + Vector2(-7 + k * 6, -2.4), p + Vector2(-5 + k * 6, 2.4), Color(_rim.r, _rim.g, _rim.b, 0.55 * a), 0.5, true)
				"hop":
					var d := Vector2.from_angle(float(m["ang"]))
					var side := d.orthogonal()
					for s in [-1.0, 1.0]:
						_dent(p + side * 2.2 * s + d * 2.0, Vector2(1.6, 1.0), a)
					_dent(p - d * 2.5, Vector2(1.2, 0.9), a)

	func _dent(p: Vector2, r: Vector2, a: float) -> void:
		SnowCut.dent(self, p, r, a, _shade, _rim)

	## A snow angel, head up the screen: a head, the fanned wings the arms swept (wider as `sw` goes 0..1), and the
	## skirt the legs swept, all cut as one shape.
	func _angel(p: Vector2, a: float, sw: float) -> void:
		var chest := p + Vector2(0, -8)
		var hip := p + Vector2(0, 2)
		var parts: Array = [SnowCut.oval(p + Vector2(0, -4), Vector2(5.4, 9.5))]
		var reach := 19.0
		var a1 := deg_to_rad(lerpf(70.0, -30.0, sw))
		for s in [-1.0, 1.0]:
			var pts := PackedVector2Array([chest + Vector2(-s * 2.0, 1.0)])
			for k in 9:
				var ang := lerpf(deg_to_rad(80.0), a1, k / 8.0)
				pts.append(chest + Vector2(cos(ang) * s * reach, sin(ang) * reach * 0.8) * (1.0 if k % 2 == 0 else 0.93))
			parts.append(pts)
		var spread := lerpf(4.0, 13.0, sw)
		parts.append(PackedVector2Array([hip + Vector2(-4, -3), hip + Vector2(4, -3), hip + Vector2(spread, 10),
			hip + Vector2(spread * 0.4, 12), hip + Vector2(-spread * 0.4, 12), hip + Vector2(-spread, 10)]))
		SnowCut.shape(self, SnowCut.joined(parts), a, _shade, _rim, 0.8)
		SnowCut.dent(self, p + Vector2(0, -15.5), Vector2(4.7, 4.4), a, _shade, _rim, 0.8)

	## A bird's wings, printed once: feathers fanned from the shoulder.
	func _wings(p: Vector2, a: float, sw: float, scale: float) -> void:
		for s in [-1.0, 1.0]:
			for k in 5:
				var ang := deg_to_rad(lerpf(20.0, -40.0 * sw - 10.0, k / 4.0))
				var d := Vector2(cos(ang) * s, sin(ang) * 0.7)
				_dent_along(p + d * 9.0 * scale + Vector2(s * 1.5, 0), d, Vector2(8.0 * scale, 1.15), a)
		_dent(p, Vector2(2.6, 1.6), a)

	func _dent_along(p: Vector2, d: Vector2, r: Vector2, a: float) -> void:
		SnowCut.shape(self, SnowCut.oval(p, r, d.angle()), a, _shade, _rim, 0.45)


## A burst of snow thrown up: a few pale flecks that fly out and fall, then the node frees itself.
class SnowPuff extends Node2D:
	var _bits: Array = []
	var _t := 0.0

	func setup(n: int, seed: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for i in n:
			var ang := rng.randf_range(PI * 1.05, PI * 1.95)
			_bits.append({ "v": Vector2(cos(ang), sin(ang)) * rng.randf_range(18.0, 40.0), "r": rng.randf_range(0.8, 1.8) })

	func _process(delta: float) -> void:
		_t += delta
		if _t > 0.7:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a := 1.0 - _t / 0.7
		for b in _bits:
			var v: Vector2 = b["v"]
			var p := v * _t + Vector2(0, 60.0 * _t * _t)
			draw_circle(p + Vector2(0, -4), float(b["r"]) + 0.45, Color(0.30, 0.44, 0.62, a), true, -1.0, true)   # (white on white: a cut edge)
			draw_circle(p + Vector2(0, -4), b["r"], Color(0.98, 0.97, 0.94, a), true, -1.0, true)


## The crack the ice's song runs along: a pale line that races across the lake from one end and fades. Hidden (and
## free) between songs.
class IceCrack extends Node2D:
	var _pts: Array = []
	var _cut := PackedVector2Array()   # the crack itself: the same way across, wandering as ice breaks
	var _twigs: Array = []             # [where along _cut it leaves, its points]
	var _t := 0.0
	var _fade := 1.0

	func start(pts: Array) -> void:
		_pts = pts
		_carve()
		_t = 0.0
		_fade = 1.0
		visible = true
		queue_redraw()

	## Break the straight way across into short crooked pieces, with side cracks leaving at a slant. Worked out from the
	## points alone, so everyone sees the same crack.
	func _carve() -> void:
		_cut = PackedVector2Array()
		_twigs.clear()
		if _pts.size() < 2:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(_pts[0].x) * 7.0 + absf(_pts[-1].y) * 13.0)
		for i in _pts.size() - 1:
			var p0: Vector2 = _pts[i]
			var p1: Vector2 = _pts[i + 1]
			var steps := maxi(2, int(p0.distance_to(p1) / 9.0))
			var side := (p1 - p0).orthogonal().normalized()
			var bow := rng.randf_range(-9.0, 9.0)
			for k in steps:
				var u := float(k) / steps
				var off := bow * sin(u * PI) + (rng.randf_range(-1.7, 1.7) if k > 0 else 0.0)
				_cut.append(p0.lerp(p1, u) + side * off)
				if k > 0 and rng.randf() < 0.2:
					var dir := (p1 - p0).normalized().rotated(rng.randf_range(0.45, 0.95) * (1.0 if rng.randf() < 0.5 else -1.0))
					var at := _cut[-1]
					var twig := PackedVector2Array([at])
					for j in rng.randi_range(2, 4):
						at += dir.rotated(rng.randf_range(-0.35, 0.35)) * rng.randf_range(5.0, 9.0)
						twig.append(at)
					_twigs.append([_cut.size() - 1, twig])
		_cut.append(_pts[-1])

	func mid() -> Vector2:
		return _pts[_pts.size() / 2] if not _pts.is_empty() else position

	func set_t(t: float) -> void:
		_t = t
		_fade = 1.0
		visible = true
		queue_redraw()

	func fade(delta: float) -> void:
		_fade = maxf(0.0, _fade - delta)
		if _fade <= 0.0:
			visible = false
		queue_redraw()

	func _draw() -> void:
		if _cut.size() < 2:
			return
		var run := clampf(_t / 0.3, 0.0, 1.0)            # the crack races across in the first third
		var a := (1.0 - smoothstep(0.35, 1.0, _t)) * _fade
		var upto := maxi(2, int(run * _cut.size()))
		var line := _cut.slice(0, upto)
		var paper := Color(0.96, 0.95, 0.92, a)
		var under := Transform2D(0.0, Vector2(0.9, 1.3))
		draw_polyline(under * line, Color(0.12, 0.22, 0.38, 0.75 * a), 1.4, true)
		for t in _twigs:
			if int(t[0]) < upto:
				draw_polyline(t[1], Color(paper, 0.9 * a), 0.8, true)
		# widest where it broke first, a hair at the far end
		var third := maxi(2, upto / 3)
		draw_polyline(line, paper, 0.9, true)
		draw_polyline(line.slice(0, mini(upto, third * 2)), paper, 1.4, true)
		draw_polyline(line.slice(0, third), paper, 1.9, true)


## Glasswater on a clear-ice day: one quad over the lake, drawn by assets/dh_clear_ice.gdshader. It reads the ground's own
## maps (WoodGround), so it stops exactly at the shore you see. The skating round is the same quad, kept to a circle.
class ClearIce extends Node2D:
	var _mat: ShaderMaterial
	var _size := Vector2.ONE

	func setup(rect: Rect2, ground: WoodGround, center: Vector2, cfg: Dictionary, round := Vector3.ZERO) -> void:
		position = rect.position
		_size = rect.size
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/dh_clear_ice.gdshader")
		if ground != null:
			ground.lend_maps(_mat)
		_mat.set_shader_parameter("origin", rect.position)
		_mat.set_shader_parameter("lake_center", center)
		_mat.set_shader_parameter("swept", round)
		var col := WorldData.to_color(cfg.get("color", [0.11, 0.20, 0.36]))
		_mat.set_shader_parameter("ice_color", Vector3(col.r, col.g, col.b))
		_mat.set_shader_parameter("alpha", float(cfg.get("alpha", 0.92)))
		material = _mat
		queue_redraw()

	func set_time(t: float) -> void:
		_mat.set_shader_parameter("time", t)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, _size), Color.WHITE)


## Looking back: your line and your companion's, as rows of prints all the way back, the far end filled in most.
class LookBackTrail extends Node2D:
	var _me: Array = []
	var _comp: Array = []
	var _now := 0.0
	var _a := 0.0
	var _want := 0.0
	var _shade := Color(0.30, 0.38, 0.58)
	var _rim := Color(0.97, 0.99, 1.0)

	func setup(shade: Color, rim: Color) -> void:
		_shade = shade
		_rim = rim

	func show_lines(me: Array, comp: Array, now: float) -> void:
		_me = me
		_comp = comp
		_now = now
		_want = 1.0
		visible = true
		queue_redraw()

	func fade_out() -> void:
		_want = 0.0

	func shown() -> float:
		return _a

	func _process(delta: float) -> void:
		if not visible:
			return
		var a := move_toward(_a, _want, delta / 1.5)
		if a == _a:
			return
		_a = a
		if _a <= 0.0:
			visible = false
		queue_redraw()

	func _draw() -> void:
		_line(_me, 3.6, 4.0)
		_line(_comp, 2.6, 3.0)

	func _line(pts: Array, size: float, side: float) -> void:
		if pts.size() < 2:
			return
		var t0 := float(pts[0]["t"])
		var span := maxf(1.0, _now - t0)
		# The walked line is sampled every quarter second; prints are laid along it a stride apart, big enough to read
		# from the drawn-out view (seen at about half zoom).
		var stride := 13.0
		var k := 0
		var carry := 0.0
		for i in range(1, pts.size()):
			var p0: Vector2 = pts[i - 1]["pos"]
			var p1: Vector2 = pts[i]["pos"]
			var seg := p0.distance_to(p1)
			if seg < 0.01:
				continue
			var d := (p1 - p0) / seg
			var f0 := clampf((float(pts[i - 1]["t"]) - t0) / span, 0.0, 1.0)
			var f1 := clampf((float(pts[i]["t"]) - t0) / span, 0.0, 1.0)
			var s := carry
			while s < seg:
				var u := s / seg
				var a := _a * (0.3 + 0.7 * lerpf(f0, f1, u))
				var q := p0 + d * s + Vector2(0, 6) + d.orthogonal() * (side if k % 2 == 0 else -side)
				SnowCut.dent(self, q, Vector2(size, size * 0.62), a, _shade, _rim, 0.8)
				k += 1
				s += stride
			carry = s - seg
