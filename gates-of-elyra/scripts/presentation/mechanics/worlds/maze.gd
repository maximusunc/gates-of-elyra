extends WorldKitDirector
## THE HEDGE MAZE's own director: LIVING IN THE MAZE (docs/worlds/maze.md). The maze is somewhere to lose each other on
## purpose and find each other again, and its walls are alive and kept by whoever walks them. Nothing here is the world
## kit's furniture: the shared parts go through the world's own hook (Server.Worlds.Maze, `w:` events) and the rules
## are the pure MzMaze (scripts/world, tested). From the spec's `mz_life` block:
##
##   * THE TWINE (`twine`): Ariadne's thread. Take the end at the reel by the gate and it pays out behind you, laid by
##     the server where it saw you, in your own colour, for everyone; it lies twenty minutes and is gathered up. Follow
##     anyone's twine and it leads to them. Reach the heart holding it and you tie it off there, a way in for whoever
##     comes after. Your companion sniffs a friend's twine and looks the way it goes.
##   * THE TOPIARY (`topiary`): twelve dead ends each end in a block of hedge. Clip one (Use: "Clip") and it's clipped
##     into the animal your companion is wearing, for everyone, with your name; over most of a day it goes soft, then
##     shaggy, then back to a block. The first clip of a UTC day: a few coins and the clippings. Your companion sits
##     by its likeness, pleased, and stops to look up at any topiary of the shape it's wearing.
##   * THE MOUNT (`mount`): a grassy mound at the heart. Stand on its top and the view rises over the hedges. From up
##     there Use says "Fetch <name>" when somebody is still lost: your companion runs down into the maze by its own
##     route, finds them, and leads them back to the heart, waiting when they fall behind. Their screen says so.
##   * THE HEDGE'S WEEK (`week`): the walls grow through the UTC week, the same for everyone and never announced:
##     clipped neat, then shoots, honeysuckle in bud and in flower, dog-roses. Your companion noses into the flowers.
##
## Cost: a 0.25 s tick (Use, the twine's marks, the topiary's looks, the Mount); per frame only while the view is
## rising or held, or while your companion is fetching. The views redraw only when what they show changes.

const Views := preload("res://scripts/presentation/mechanics/worlds/maze_views.gd")
const TICK := 0.25
const TOPIARY_TEX := "res://assets/sprites/thread/topiary@3x.png"
const SPRIGS_TEX := "res://assets/sprites/thread/sprigs@3x.png"
const ROPE_TEX := "res://assets/sprites/thread/rope@3x.png"
const PATCH := 320.0
const HEDGE_HEIGHT := 14.0   # WorldArt's hedge lift: the sprigs grow out of the raised top

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

var _life: Dictionary = {}
var _heart := Vector2.ZERO
var _heart_r := 150.0
var _rng := RandomNumberGenerator.new()
var _acc := 0.0
var _said: Dictionary = {}
var _action: Dictionary = {}
var _shift_ms := 0

# the twine
var _twine_cfg: Dictionary = {}
var _twine_view: Views.TwineView
var _reel := Vector2.ZERO
var _reel_entry: Dictionary = {}
var holding := false
var _taken_once := false
var _last_mark := Vector2(INF, INF)
var _mark_acc := 0.0
var _prune_acc := 0.0
var _sniff_left := 0.0
var _sniffed: Dictionary = {}

# the topiary
var _top_cfg: Dictionary = {}
var _tops: Array = []     # [{ n, at, view, entry, shape, by, name, until, life }]
var _top_acc := 0.0
var _looked: Dictionary = {}

# the Mount
var _mount_cfg: Dictionary = {}
var _top_pos := Vector2.ZERO
var _mount_r := 26.0
var _view := 0.0          # 0 on the ground .. 1 risen
var _held := false
var _fetch: Dictionary = {}   # { phase: "going"|"leading", id, name, guide, replan }

# the week
var _week_cfg: Dictionary = {}
var _patches: Array = []
var _bloom_points: Array = []   # sparse: where flowers are today, for the companion's nose
var _stage := -1
var _week_acc := 0.0
var _sniff_week := 0.0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	_life = data.get("mz_life", {}) if data.get("mz_life", {}) is Dictionary else {}
	if _life.is_empty():
		return
	_rng.seed = 0x4D5A
	var heart: Dictionary = _life.get("heart", {})
	_heart = WorldData.to_vec2(heart.get("center", [0, 0]))
	_heart_r = float(heart.get("radius", 150))
	_build_twine()
	_build_topiary()
	_build_mount()
	_build_week(data.get("hedges", []))
	_acc = TICK


## The shared clock plus a test shift; and our own clock for lifetimes (ms).
func now_ms() -> int:
	return kit.now_ms() + _shift_ms


func local_ms() -> int:
	return Time.get_ticks_msec() + _shift_ms


func debug_shift_ms(ms: int) -> void:
	_shift_ms += ms
	_acc = TICK
	_week_acc = 999.0
	_top_acc = 999.0


func _line(cfg: Dictionary, key: String) -> String:
	return String((cfg.get("lines", {}) as Dictionary).get(key, ""))


func _say(key: String, text: String) -> void:
	if text == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(text)


func _entry(id: String, pos: Vector2, label: String, prompt: String, key: String, reach: float) -> Dictionary:
	var e := { "pos": pos, "label": label, "id": id, "tags": ["hedge", "maze"], "kind": "prop", "render_index": -1,
		"lore": "", "affordances": {}, "form_effects": {}, "flare": false, "reach": reach, "prompt": prompt }
	e[key] = true
	kit.interactables.append(e)
	return e


func _me() -> String:
	return Net.local_id()


# ── THE TWINE ────────────────────────────────────────────────────────────────────────────────────────────

func _build_twine() -> void:
	_twine_cfg = _life.get("twine", {})
	if _twine_cfg.is_empty():
		return
	_reel = WorldData.to_vec2(_twine_cfg.get("reel", [0, 0]))
	_twine_view = Views.TwineView.new()
	_twine_view.name = "MzTwine"
	_twine_view.colors = _twine_cfg.get("colors", [])
	_twine_view.rope = load(ROPE_TEX)
	_twine_view.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_twine_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	kit.world_art.add_child(_twine_view)   # on the ground, over the hedges' feet, under everyone
	_reel_entry = _entry("mz_twine_reel", _reel, "a reel of garden twine", "Take the twine", "mz_reel",
		float(_twine_cfg.get("reach", 46)))


func twine_view() -> Views.TwineView:
	return _twine_view


func _take_twine() -> void:
	if kit.player.position.distance_to(_reel) > float(_twine_cfg.get("reach", 46)):
		kit.hint(_line(_twine_cfg, "away"))
		return
	send_world.call("twine_take", {})
	_last_mark = kit.player.position


func _drop_twine(line_key: String) -> void:
	if not holding:
		return
	holding = false
	send_world.call("twine_drop", {})
	_reel_entry["prompt"] = "Take the twine"
	kit.hint(_line(_twine_cfg, line_key))


func _update_twine(dt: float) -> void:
	if _twine_view == null:
		return
	if holding:
		var p := kit.player.position
		if p.distance_to(_last_mark) >= float(_twine_cfg.get("step", 24)) * 0.8:
			_mark_acc += dt
			if _mark_acc >= float(_twine_cfg.get("send_every", 0.3)):
				_mark_acc = 0.0
				_last_mark = p
				send_world.call("twine_mark", {})
		# reached the heart with it: tie it off there, the way in for whoever comes after
		if p.distance_to(_heart) <= _heart_r * 0.8:
			send_world.call("twine_mark", {})
			_drop_twine("tied")
	_prune_acc += dt
	if _prune_acc >= 5.0:
		_prune_acc = 0.0
		if _twine_view.prune(local_ms()):
			_twine_view.rebuild(local_ms())
	_sniff_twine(dt)


## Your companion's nose: crossing somebody's twine, now and then it sniffs and looks the way it goes (toward its
## newest end, where they are).
func _sniff_twine(dt: float) -> void:
	_sniff_left -= dt
	if _sniff_left > 0.0 or kit.companion == null or _twine_view.point_count() == 0 or not _fetch.is_empty():
		return
	_sniff_left = 0.5
	var cp := kit.companion.position
	var reach := float(_twine_cfg.get("sniff_reach", 26))
	var who := ""
	for p in _twine_view.points():
		if absf(float(p["x"]) - cp.x) <= reach and absf(float(p["y"]) - cp.y) <= reach:
			who = String(p["by"])
			break
	if who == "":
		return
	_sniff_left = float(_twine_cfg.get("sniff_every", 40))
	var ends := _twine_view.newest()
	if not ends.has(who):
		return
	kit.companion.glance_toward(ends[who])
	if who == _me():
		_say("own_sniff", _line(_twine_cfg, "own_sniff"))
	elif not _sniffed.has(who):
		_sniffed[who] = true
		kit.hint(_line(_twine_cfg, "sniff") % _name_of(who))


func _name_of(id: String) -> String:
	if kit.presence != null and kit.presence.has_peer(id):
		return kit.presence.peer_name(id)
	return String(_twine_names.get(id, "someone"))


var _twine_names: Dictionary = {}


func _add_twine(p: Dictionary) -> void:
	if _twine_view == null:
		return
	_twine_view.add_point(p, local_ms())
	if String(p.get("name", "")) != "":
		_twine_names[String(p.get("by", ""))] = String(p["name"])
	_twine_view.rebuild(local_ms())


# ── THE TOPIARY ──────────────────────────────────────────────────────────────────────────────────────────

func _build_topiary() -> void:
	_top_cfg = _life.get("topiary", {})
	if _top_cfg.is_empty() or not ResourceLoader.exists(TOPIARY_TEX):
		return
	var tex: Texture2D = load(TOPIARY_TEX)
	var reach := float(_top_cfg.get("reach", 50))
	var n := 0
	for s in _top_cfg.get("spots", []):
		var at := WorldData.to_vec2(s.get("at", [0, 0]))
		var v := Views.TopiaryView.new()
		v.name = "MzTopiary%d" % n
		v.position = at
		v.setup(tex)
		v.flip_h = WorldData.to_vec2(s.get("open", [0, 0])).x < 0.0   # it looks out at whoever comes, not into the hedge
		kit.scenery.add_child(v)
		var e := _entry(String(s.get("id", "mz_top_%d" % n)), at, "a block of hedge", "Clip", "mz_topiary", reach)
		e["mz_n"] = n
		_tops.append({ "n": n, "at": at, "view": v, "entry": e, "shape": "", "by": "", "name": "", "until": 0, "life": 1 })
		n += 1
	_refresh_topiary()


func topiary() -> Array:
	return _tops


func _life_ms() -> int:
	return int(float(_top_cfg.get("life_s", 72000)) * 1000.0)


func _fresh_ms() -> int:
	return int(float(_top_cfg.get("fresh_s", 14400)) * 1000.0)


func _left(t: Dictionary) -> int:
	return maxi(0, int(t["until"]) - local_ms()) if String(t["shape"]) != "" else 0


func _stage_of(t: Dictionary) -> int:
	return MzMaze.topiary_stage(_left(t), int(t["life"]), _fresh_ms())


## Every topiary's look and words, from how long its clipping has left (on a slow timer: it changes over hours).
func _refresh_topiary() -> void:
	var names: Dictionary = _top_cfg.get("names", {})
	for t in _tops:
		var st := _stage_of(t)
		(t["view"] as Views.TopiaryView).show_as(st, String(t["shape"]))
		var e: Dictionary = t["entry"]
		var nice := String(names.get(String(t["shape"]), "something"))
		var who := String(t["name"]) if String(t["name"]) != "" else "someone"
		match st:
			MzMaze.Stage.CRISP:
				e["label"] = "a hedge " + String(t["shape"])
				e["lore"] = _line(_top_cfg, "crisp") % [nice.capitalize(), who]
			MzMaze.Stage.SOFT:
				e["label"] = "a hedge " + String(t["shape"])
				e["lore"] = _line(_top_cfg, "soft") % [nice.capitalize(), who]
			MzMaze.Stage.SHAGGY:
				e["label"] = "a shaggy topiary"
				e["lore"] = _line(_top_cfg, "shaggy") % [who, nice]
			_:
				e["label"] = "a block of hedge"
				e["lore"] = _line(_top_cfg, "block")
		e["prompt"] = "Clip" if MzMaze.can_clip(_left(t), int(t["life"]), _fresh_ms()) else ""
	kit.invalidate_nearest()


func _set_topiary(m: Dictionary) -> void:
	var n := int(m.get("n", -1))
	if n < 0 or n >= _tops.size():
		return
	var t: Dictionary = _tops[n]
	t["shape"] = String(m.get("shape", ""))
	t["by"] = String(m.get("by", ""))
	t["name"] = String(m.get("name", ""))
	t["life"] = maxi(1, int(m.get("life_ms", _life_ms())))
	t["until"] = local_ms() + int(m.get("left_ms", 0))
	_refresh_topiary()


func _nearest_top(reach: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := reach
	for t in _tops:
		var d := kit.player.position.distance_to(t["at"])
		if d <= bd:
			bd = d
			best = t
	return best


func _clip(t: Dictionary) -> void:
	if kit.player.position.distance_to(t["at"]) > float(_top_cfg.get("reach", 50)):
		kit.hint(_line(_top_cfg, "away"))
		return
	if not MzMaze.can_clip(_left(t), int(t["life"]), _fresh_ms()):
		kit.hint(_line(_top_cfg, "fresh"))
		return
	var shape := MzMaze.shape_for(kit.companion.current_form_species() if kit.companion != null else "",
		_top_cfg.get("shapes", []), String(_top_cfg.get("fallback", "cat")))
	send_world.call("clip", { "n": int(t["n"]), "shape": shape })


## Walking past a topiary of the very shape your companion wears: it stops and looks up at it (once each, a visit).
func _look_at_likeness() -> void:
	if kit.companion == null or _tops.is_empty():
		return
	var sp := kit.companion.current_form_species()
	for t in _tops:
		if String(t["shape"]) != sp or _stage_of(t) < 0 or _looked.has(t["n"]):
			continue
		if kit.companion.position.distance_to(t["at"]) <= 90.0:
			_looked[t["n"]] = true
			kit.companion.glance_toward(t["at"] + Vector2(0, -24))
			_say("itself", _line(_top_cfg, "itself") % sp)
			return


# ── THE MOUNT ────────────────────────────────────────────────────────────────────────────────────────────

func _build_mount() -> void:
	_mount_cfg = _life.get("mount", {})
	if _mount_cfg.is_empty():
		return
	_top_pos = WorldData.to_vec2(_mount_cfg.get("top", [0, 0]))
	_mount_r = float(_mount_cfg.get("radius", 26))


func on_mount() -> bool:
	return not _mount_cfg.is_empty() and MzMaze.on_mount(kit.player.position, _top_pos, _mount_r)


func view_level() -> float:
	return _view


func _camera() -> CameraRig:
	var vp := kit.player.get_viewport() if kit.player != null else null
	return vp.get_camera_2d() as CameraRig if vp != null else null


## The view rising over the hedges while you stand on the Mount's top, and settling back when you step down. Runs
## every frame only while it's up or moving.
func _update_view(delta: float) -> void:
	if _mount_cfg.is_empty():
		return
	var want := 1.0 if on_mount() else 0.0
	if want == 0.0 and _view == 0.0:
		return
	var ease_s := maxf(0.2, float(_mount_cfg.get("ease", 1.6)))
	_view = move_toward(_view, want, delta / ease_s)
	var cam := _camera()
	if cam == null:
		return
	if _view <= 0.0:
		if _held:
			cam.end_hold()
			_held = false
			if _twine_view != null:
				_twine_view.set_thickness(1.0)
		return
	if not _held:
		_held = true
		_say("up", _line(_mount_cfg, "up" if _fetch_target() != "" else "nobody"))
	var k := _view * _view * (3.0 - 2.0 * _view)
	var z := lerpf(1.0, float(_mount_cfg.get("zoom", 0.46)), k)
	cam.hold_view(kit.player.position.lerp(_heart, 0.3 * k), z)
	# from up here the twine is what you're looking for: keep it as thick on screen as it was on the ground
	if _twine_view != null:
		_twine_view.set_thickness(1.0 / z)


func _peers() -> Array:
	var out: Array = []
	if kit.presence == null:
		return out
	for pos in kit.presence.remote_player_positions():
		var id: String = kit.presence.peer_at(pos + Vector2(0, -14), 2.0)
		if id != "":
			out.append({ "id": id, "pos": pos })
	return out


func _fetch_target() -> String:
	return MzMaze.fetch_target(kit.player.position, _heart, _heart_r, _peers())


func fetching() -> Dictionary:
	return _fetch


func _start_fetch(id: String) -> void:
	if kit.companion == null or id == "":
		return
	var pos: Variant = kit.presence.peer_position(id)
	if pos == null:
		return
	if not _plan_going(pos):
		kit.hint(_line(_mount_cfg, "no_way"))
		_fetch = {}
		return
	_fetch["id"] = id
	_fetch["name"] = kit.presence.peer_name(id)
	send_world.call("fetch", { "to": id })
	kit.hint(_line(_mount_cfg, "fetch") % String(_fetch["name"]))


func _guide_cfg(going: bool) -> Dictionary:
	var f: Dictionary = _mount_cfg.get("fetch", {})
	if going:
		var pace := float(f.get("pace", 128))
		return { "pace_low": pace, "pace_high": pace, "reach_low": 40000.0, "reach_high": 40000.0,
			"give_up_distance": 1.0e9, "wait_low": 1.0e9, "wait_high": 1.0e9, "arrive_player": 70.0, "arrive_companion": 70.0 }
	return { "pace_low": float(f.get("lead_pace_low", 74)), "pace_high": float(f.get("lead_pace_high", 96)),
		"reach_low": 40000.0, "reach_high": 40000.0, "give_up_distance": 1400.0,
		"arrive_player": float(f.get("arrive", 140)), "arrive_companion": float(f.get("arrive", 140)) + 40.0 }


func _plan_going(target: Vector2) -> bool:
	var route := kit.companion.plan_route(target)
	if route.is_empty() or (route.back() as Vector2).distance_to(target) > 120.0:
		return false
	var g := FollowGuide.new(target, _guide_cfg(true))
	if not g.begin(route, kit.companion.bond_value()):
		return false
	_fetch["phase"] = "going"
	_fetch["guide"] = g
	_fetch["replan"] = 1.0
	return true


func _plan_leading() -> bool:
	var route := kit.companion.plan_route(_heart)
	if route.is_empty():
		return false
	var g := FollowGuide.new(_heart, _guide_cfg(false))
	if not g.begin(route, kit.companion.bond_value()):
		return false
	_fetch["phase"] = "leading"
	_fetch["guide"] = g
	return true


func _end_fetch(line_key: String) -> void:
	var nm := String(_fetch.get("name", ""))
	_fetch = {}
	var text := _line(_mount_cfg, line_key)
	kit.hint(text % nm if text.contains("%s") else text)


func _update_fetch(delta: float) -> void:
	if _fetch.is_empty() or kit.companion == null:
		return
	var pc := kit.companion.pending_command()
	if pc == "come":
		_end_fetch("called")
		return
	var fpos: Variant = kit.presence.peer_position(String(_fetch["id"])) if kit.presence != null else null
	if fpos == null:
		_end_fetch("lost")
		return
	var friend: Vector2 = fpos
	var g: FollowGuide = _fetch["guide"]
	var cp := kit.companion.position
	var bond := kit.companion.bond_value()
	var r: Dictionary
	if String(_fetch["phase"]) == "going":
		_fetch["replan"] = float(_fetch["replan"]) - delta
		if cp.distance_to(friend) <= 70.0:
			if not _plan_leading():
				_end_fetch("lost")
				return
			kit.companion.delight_at(friend)
			kit.hint(_line(_mount_cfg, "found") % String(_fetch["name"]))
			return
		if float(_fetch["replan"]) <= 0.0 and g.heart().distance_to(friend) > 90.0:
			if not _plan_going(friend):
				_end_fetch("lost")
			return
		if g.is_done() or not g.is_leading():
			if not _plan_going(friend):
				_end_fetch("lost")
			return
		r = g.update(delta, cp, cp, bond)
	else:
		r = g.update(delta, cp, friend, bond)
		var ev: Array = r["events"]
		if ev.has("arrived"):
			kit.companion.delight_at(friend)
			_end_fetch("brought")
			return
		if ev.has("lost") or ev.has("let_go") or ev.has("scent_lost"):
			_end_fetch("lost")
			return
	kit.companion.postpone_form_drift(20.0)
	if String(r["command"]) == "guide" and pc != "pet":
		kit.companion.issue_command("guide", r["target"], { "hold": bool(r["hold"]), "speed": float(r["speed"]) })


# ── THE HEDGE'S WEEK ─────────────────────────────────────────────────────────────────────────────────────

## Lay out where shoots and flowers can grow along the hedge tops, in patches the renderer can cull.
func _build_week(hedges: Array) -> void:
	_week_cfg = _life.get("week", {})
	if _week_cfg.is_empty() or hedges.is_empty() or not ResourceLoader.exists(SPRIGS_TEX):
		return
	var tex: Texture2D = load(SPRIGS_TEX)
	var spacing := maxf(8.0, float(_week_cfg.get("spacing", 22)))
	var by_patch: Dictionary = {}
	for h in hedges:
		var a := WorldData.to_vec2(h["from"])
		var b := WorldData.to_vec2(h["to"])
		var t := float(h.get("thickness", 28.0))
		var horiz := absf(a.y - b.y) < 0.5
		var lo := minf(a.x, b.x) if horiz else minf(a.y, b.y)
		var hi := maxf(a.x, b.x) if horiz else maxf(a.y, b.y)
		lo -= t * 0.5
		hi += t * 0.5
		var d := lo + spacing * 0.5
		while d < hi:
			var seed := MzMaze.mix(int(d) * 7919 + int(a.x + a.y) * 104729 + (1 if horiz else 0))
			var j := float(seed % 9) - 4.0
			var across := float((seed / 9) % int(maxf(1.0, t - 6.0))) - (t - 6.0) * 0.5
			var p: Vector2
			if horiz:
				# mostly along the top's back edge, so they poke up over the hedge's line
				var edge := (seed / 97) % 10 < 6
				p = Vector2(d + j, a.y - HEDGE_HEIGHT + (-t * 0.5 + 3.0 if edge else across))
			else:
				p = Vector2(a.x + across, d + j - HEDGE_HEIGHT)
			var key := Vector2i(floori(p.x / PATCH), floori(p.y / PATCH))
			if not by_patch.has(key):
				by_patch[key] = []
			by_patch[key].append({ "pos": p, "seed": seed })
			d += spacing
	for key in by_patch:
		var patch := Views.BloomPatch.new()
		patch.name = "MzBloom_%d_%d" % [key.x, key.y]
		patch.tex = tex
		patch.spots = by_patch[key]
		kit.world_art.add_child(patch)
		_patches.append(patch)
	_week_acc = 999.0


func week_stage() -> int:
	return _stage


var _forced_week := -1


## A look at another day of the week (screenshots and tests; -1 back to the clock's).
func force_week(st: int) -> void:
	_forced_week = st
	_week_acc = 999.0
	_update_week(0.0)


func _set_week(st: int) -> void:
	_stage = st
	_bloom_points.clear()
	for patch in _patches:
		(patch as Views.BloomPatch).set_stage(st)
		if MzMaze.flowering(st):
			for s in (patch as Views.BloomPatch).spots:
				if MzMaze.sprig_frame(int(s["seed"]), st) >= MzMaze.HONEY_BUD:
					_bloom_points.append(s["pos"])


func patches() -> Array:
	return _patches


func _update_week(dt: float) -> void:
	if _patches.is_empty():
		return
	_week_acc += dt
	if _week_acc >= 60.0:
		_week_acc = 0.0
		var st := MzMaze.week_stage(DayClock.day_of(now_ms()), int(_week_cfg.get("salt", 3)))
		if _forced_week >= 0:
			st = _forced_week
		if st != _stage:
			_set_week(st)
	# the companion's nose: on a flowering day, now and then it noses into a flower by the way
	if _bloom_points.is_empty() or kit.companion == null or not _fetch.is_empty():
		return
	_sniff_week -= dt
	if _sniff_week > 0.0:
		return
	_sniff_week = 2.0
	var cp := kit.companion.position
	for p in _bloom_points:
		if absf((p as Vector2).x - cp.x) < 40.0 and absf((p as Vector2).y - cp.y) < 40.0:
			kit.companion.glance_toward(p)
			_say("week_sniff", _line(_week_cfg, "sniff"))
			_sniff_week = float(_week_cfg.get("sniff_every", 70)) * _rng.randf_range(0.7, 1.3)
			return


# ── the director's seam ──────────────────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	if _life.is_empty():
		return
	_update_view(delta)
	_update_fetch(delta)
	_acc += delta
	if _acc < TICK:
		return
	var dt := _acc
	_acc = 0.0
	_update_twine(dt)
	_update_week(dt)
	_top_acc += dt
	if _top_acc >= 30.0:
		_top_acc = 0.0
		_refresh_topiary()
	_look_at_likeness()
	_action = _work_out_action()


func _work_out_action() -> Dictionary:
	if kit.player == null:
		return {}
	if not _twine_cfg.is_empty() and kit.player.position.distance_to(_reel) <= float(_twine_cfg.get("reach", 46)) \
			and not kit.player.is_sitting():
		return { "verb": "Let go" if holding else "Take the twine", "icon": "mz_twine", "rank": 1, "do": "reel" }
	if on_mount() and _fetch.is_empty():
		var id := _fetch_target()
		if id != "":
			return { "verb": "Fetch " + kit.presence.peer_name(id), "icon": "mz_paw", "rank": 1, "do": "fetch", "id": id }
	var t := _nearest_top(float(_top_cfg.get("reach", 50)))
	if not t.is_empty() and not kit.player.is_sitting() and MzMaze.can_clip(_left(t), int(t["life"]), _fresh_ms()):
		return { "verb": "Clip", "icon": "mz_clippings", "rank": 1, "do": "clip", "n": int(t["n"]) }
	return {}


func place_action() -> Dictionary:
	return _action


func place_look() -> void:
	_action = _work_out_action()


func place_use() -> void:
	match String(_action.get("do", "")):
		"reel":
			if holding:
				_drop_twine("drop")
			else:
				_take_twine()
		"fetch":
			_start_fetch(String(_action.get("id", "")))
		"clip":
			var n := int(_action.get("n", -1))
			if n >= 0 and n < _tops.size():
				_clip(_tops[n])
	_action = _work_out_action()


func on_entry(entry: Dictionary) -> bool:
	if entry.has("mz_reel"):
		if holding:
			_drop_twine("drop")
		else:
			_take_twine()
		return true
	if entry.has("mz_topiary"):
		var t: Dictionary = _tops[int(entry["mz_n"])]
		if String(entry.get("prompt", "")) != "" and kit.player.position.distance_to(t["at"]) <= float(_top_cfg.get("reach", 50)):
			_clip(t)
		else:
			kit.hint(String(entry.get("lore", "")))
		return true
	return false


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"maze":
			if _twine_view != null:
				_twine_view.clear_points()
				for p in payload.get("twine", []):
					if p is Dictionary:
						_twine_view.add_point(p, local_ms())
						if String(p.get("name", "")) != "":
							_twine_names[String(p.get("by", ""))] = String(p["name"])
				_twine_view.rebuild(local_ms())
			for m in payload.get("topiary", []):
				if m is Dictionary:
					_set_topiary(m)
		"twine":
			_add_twine(payload)
		"twine_taken":
			holding = true
			_reel_entry["prompt"] = "Let go"
			kit.hint(_line(_twine_cfg, "again" if _taken_once else "take"))
			_taken_once = true
		"twine_dropped":
			holding = false
		"twine_refused":
			match String(payload.get("reason", "")):
				"away":
					kit.hint(_line(_twine_cfg, "away"))
				"empty":
					holding = false
					_reel_entry["prompt"] = "Take the twine"
					kit.hint(_line(_twine_cfg, "empty"))
		"topiary":
			_set_topiary(payload)
			if String(payload.get("by", "")) == _me():
				var n := int(payload.get("n", -1))
				var nice := String((_top_cfg.get("names", {}) as Dictionary).get(String(payload.get("shape", "")), "a shape"))
				kit.hint(_line(_top_cfg, "clip") % nice)
				_last_clip = nice
				if kit.companion != null and n >= 0 and n < _tops.size():
					# it sits by its likeness, very pleased with itself
					kit.companion.delight_at(_tops[n]["at"] + Vector2(0, -20))
		"clip_paid":
			kit.wallet(int(payload.get("balance", 0)))
			kit.hint(_line(_top_cfg, "paid") % [_last_clip, int(payload.get("coins", 0))])
		"clip_refused":
			match String(payload.get("reason", "")):
				"away":
					kit.hint(_line(_top_cfg, "away"))
				"fresh":
					kit.hint(_line(_top_cfg, "fresh"))
		"fetching":
			if String(payload.get("to", "")) == _me() and String(payload.get("by", "")) != _me():
				kit.hint(_line(_mount_cfg, "coming") % String(payload.get("name", "Someone")))
		"fetch_refused":
			pass


var _last_clip := "a shape"
