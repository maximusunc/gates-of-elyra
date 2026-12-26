extends WorldKitDirector
## FARMEADOW's own director: LIVING IN THE MEADOW (docs/worlds/farmeadow.md). Farmeadow is the world seen from
## inside, so everything here grows out of where you are looking: what's far off, what stands between you and
## something, what turns to face the way the wind blows. The rules are the pure HzMeadow (scripts/world, tested); the
## shared parts go through the world's own server hook (Server.Worlds.Farmeadow, `w:` events). From the spec's
## `farmeadow` block:
##
##   * THE WIND (`wind`) and THE MILLS (`mills`): a shared wind, a pure function of the clock. The four windmills turn
##     their caps into it (you watch one come round through its eight views) and their sails go round with it; in a
##     lull they stop, except that a mill nobody's looking at still shifts its sails a little.
##   * KITE HILL (`kites`): fly a kite from a post on the rise and it's up for everyone in the world for ten minutes,
##     streaming down the wind, drawn even from far down the road.
##   * HIDE AND SEEK (`hay`): in the haystack paddock your companion hides behind a stack, on the far side from you;
##     go round and find it. The first find each day it has turned something up in the hay (server-paid).
##   * THE LONG WALK (`walk`): walk the whole road from where you arrive to the keep's door, and your name is scratched
##     into the door frame with everyone else's who walked it today (server-checked, a few coins once a day). Sit on
##     the keep's steps and the view turns to look back down the road you came.
##
## Cost: the mills on a 1/12 s tick (four of them); everything else on a 0.25 s tick; kites redraw at ~12 fps only
## while one is up.

const Views := preload("res://scripts/presentation/mechanics/worlds/farmeadow_views.gd")
const TICK := 0.25
const MILL_TICK := 1.0 / 12.0

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

var _cfg: Dictionary = {}
var _wind_cfg: Dictionary = {}
var _mill_cfg: Dictionary = {}
var _kite_cfg: Dictionary = {}
var _hay_cfg: Dictionary = {}
var _walk_cfg: Dictionary = {}
var _shift_ms := 0

var _wind := Vector2(225.0, 0.5)
var _was_lull := false
var _was_gusty := false
var _mills: Array = []            # [{ tree, phase, frame }]
var _mill_sets: Array = []        # [Array of 8 textures] per sail phase

var _posts: Array = []            # [{ pos, view, entry, until (ticks ms), name, mine }]
var _kite_glance := 0.0
var _kites_seen := false

var _stacks: Array = []
var _rect := Rect2()
var _hiding := false
var _hide := {}                   # { index, spot }
var _hide_t := 0.0
var _peeked := false
var _last_stack := -1
var _hay_given := false
var _round := 0

var _set_out := false
var _arrived := false
var _ahead_done := false
var _walk_given := false
var _names: Array = []
var _door_entry: Dictionary = {}
var _keep_seats := {}
var _looking_back := false
var _in_start := false

var _acc := 0.0
var _mill_acc := 0.0
var _said := {}
var _action: Dictionary = {}


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	_cfg = data.get("farmeadow", {})
	_wind_cfg = _cfg.get("wind", {})
	_mill_cfg = _cfg.get("mills", {})
	_kite_cfg = _cfg.get("kites", {})
	_hay_cfg = _cfg.get("hay", {})
	_walk_cfg = _cfg.get("walk", {})
	_wind = HzMeadow.wind_at(now_ms(), _wind_cfg)
	_was_lull = HzMeadow.is_lull(_wind.y, _wind_cfg)
	_build_mills(data)
	_build_kites()
	_build_hay()
	_build_walk()
	_acc = TICK


## The shared clock plus a test/debug shift.
func now_ms() -> int:
	return kit.now_ms() + _shift_ms


## Tests and screenshots: read the meadow as though it were `ms` now (the clock keeps running from there).
func debug_set_time_ms(ms: int) -> void:
	_shift_ms = ms - kit.now_ms()
	_acc = TICK
	_mill_acc = MILL_TICK


func wind() -> Vector2:
	return _wind


func mills() -> Array:
	return _mills


func posts() -> Array:
	return _posts


func is_hiding() -> bool:
	return _hiding


func hide_target() -> Dictionary:
	return _hide


func names() -> Array:
	return _names


func is_looking_back() -> bool:
	return _looking_back


# --------------------------------------------------------------------------------------------------------- setup

func _build_mills(data: Dictionary) -> void:
	for frame_set in _mill_cfg.get("frames", []):
		var texs: Array = []
		for path in frame_set:
			if ResourceLoader.exists(String(path)):
				texs.append(load(String(path)))
		if texs.size() == 8:
			_mill_sets.append(texs)
	var kind := String(_mill_cfg.get("kind", "windmill"))
	var trees: Array = data.get("trees", [])
	for i in trees.size():
		var t: Array = trees[i]
		if t.size() > 2 and String(t[2]) == kind and kit.scenery != null and kit.scenery.has_method("spec_tree"):
			var tv: TreeView = kit.scenery.spec_tree(i)
			if tv == null:
				continue
			tv.facing = deg_to_rad(_wind.x)   # they're facing the wind when you arrive
			_mills.append({ "tree": tv, "phase": HzMeadow.hash01(i, 3), "frame": -1 })
	_step_mills(0.0)


func _build_kites() -> void:
	var tex: Texture2D = load("res://assets/sprites/hz_kite_post.png") if ResourceLoader.exists("res://assets/sprites/hz_kite_post.png") else null
	var colors: Array = _kite_cfg.get("colors", [])
	var posts: Array = _kite_cfg.get("posts", [])
	for i in posts.size():
		var pos := WorldData.to_vec2(posts[i].get("at", [0, 0]))
		var view := Views.KiteView.new()
		view.name = "HzKite%d" % i
		view.position = pos
		view.is_great = true      # drawn far past the usual distance: you see kites over the hill from down the road
		view.tex = tex
		view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not colors.is_empty():
			var pair: Array = colors[i % colors.size()]
			view.colors = [WorldData.to_color(pair[0]), WorldData.to_color(pair[1])]
		if kit.scenery != null:
			kit.scenery.add_child(view)
		var entry := {
			"pos": pos, "label": String(_kite_cfg.get("label", "a kite post")), "id": "hz_kite_post_%d" % i,
			"tags": ["made", "airy"], "kind": "prop", "render_index": -1, "lore": "", "affordances": {},
			"form_effects": {}, "flare": false, "hz_kite": i, "prompt": String(_kite_cfg.get("verb", "Fly a kite")),
		}
		kit.interactables.append(entry)
		_posts.append({ "pos": pos, "view": view, "entry": entry, "until": 0, "name": "", "mine": false })


func _build_hay() -> void:
	for s in _hay_cfg.get("stacks", []):
		_stacks.append(WorldData.to_vec2(s))
	var r: Array = _hay_cfg.get("rect", [[0, 0], [0, 0]])
	var a := WorldData.to_vec2(r[0])
	var b := WorldData.to_vec2(r[1])
	_rect = Rect2(a, b - a)


func _build_walk() -> void:
	var door: Dictionary = _walk_cfg.get("door", {})
	if not door.is_empty():
		_door_entry = {
			"pos": WorldData.to_vec2(door.get("pos", [0, 0])), "label": String(door.get("label", "the keep's door frame")),
			"id": "hz_keep_door", "tags": ["old", "made"], "kind": "prop", "render_index": -1, "lore": "",
			"affordances": {}, "form_effects": {}, "flare": false, "hz_door": true,
		}
		kit.interactables.append(_door_entry)
	if PlayerView.seats != null:
		for id in _walk_cfg.get("seats", []):
			var i := PlayerView.seats.index_of(String(id))
			if i >= 0:
				_keep_seats[i] = true


# -------------------------------------------------------------------------------------------------- per frame

func update(delta: float) -> void:
	_mill_acc += delta
	if _mill_acc >= MILL_TICK:
		_step_mills(_mill_acc)
		_step_kites(_mill_acc)
		_mill_acc = 0.0
	_acc += delta
	if _acc < TICK:
		return
	var dt := _acc
	_acc = 0.0
	_wind = HzMeadow.wind_at(now_ms(), _wind_cfg)
	_wind_moments()
	_kite_tick(dt)
	_hay_tick(dt)
	_walk_tick()
	_refresh_action()


func _step_mills(dt: float) -> void:
	if _mill_sets.is_empty():
		return
	var turn := float(_mill_cfg.get("turn_deg_per_s", 5.0))
	var cfg := _wind_cfg.duplicate()
	cfg["sail_rate"] = _mill_cfg.get("sail_rate", 1.5)
	cfg["unseen_rate"] = _mill_cfg.get("unseen_rate", 0.35)
	for m in _mills:
		var tv: TreeView = m["tree"]
		if not is_instance_valid(tv):
			continue
		var before := tv.facing
		tv.facing = HzMeadow.turn_cap(tv.facing, _wind.x, turn, dt)
		m["phase"] = HzMeadow.sail_step(float(m["phase"]), _wind.y, dt, tv.visible, cfg)
		var f := HzMeadow.sail_frame(float(m["phase"]), _mill_sets.size())
		if f != int(m["frame"]) or not is_equal_approx(before, tv.facing):
			m["frame"] = f
			tv.angle_frames = _mill_sets[f]
			tv.queue_redraw()


func _wind_moments() -> void:
	var lull := HzMeadow.is_lull(_wind.y, _wind_cfg)
	var lines: Dictionary = _wind_cfg.get("lines", {})
	if lull and not _was_lull and _near_a_mill():
		_say_once("lull", String(lines.get("lull", "")))
	_was_lull = lull
	var gusty := _wind.y > 0.86
	if gusty and not _was_gusty and kit.companion != null and kit.companion.is_met():
		var up := -HzMeadow.downwind(_wind.x)
		kit.companion.glance_toward(kit.companion.position + up * 120.0)
		_say_once("gust", String(lines.get("gust", "")))
	_was_gusty = gusty


func _near_a_mill() -> bool:
	for m in _mills:
		if is_instance_valid(m["tree"]) and (m["tree"] as Node2D).position.distance_to(kit.player.position) < 700.0:
			return true
	return false


# ------------------------------------------------------------------------------------------------------- kites

func _kites_up() -> int:
	var n := 0
	var t := Time.get_ticks_msec()
	for p in _posts:
		if int(p["until"]) > t:
			n += 1
	return n


func _step_kites(dt: float) -> void:
	var t := Time.get_ticks_msec()
	var together := _kites_up() >= 2
	for i in _posts.size():
		var p: Dictionary = _posts[i]
		var v: Views.KiteView = p["view"]
		var up := int(p["until"]) > t
		if up != v.up:
			v.up = up
			v.queue_redraw()
			if not up:
				p["name"] = ""
				p["mine"] = false
				p["entry"]["label"] = String(_kite_cfg.get("label", "a kite post"))
				p["entry"]["prompt"] = String(_kite_cfg.get("verb", "Fly a kite"))
		if up:
			var pose := HzMeadow.kite_pose(p["pos"], now_ms(), _wind, i, together, _kite_cfg)
			v.set_pose(pose["ground"], pose["height"], pose["tilt"], v.flutter + dt * (3.0 + 5.0 * _wind.y))


func _kite_tick(dt: float) -> void:
	if not _kites_seen and _kites_up() > 0:
		var any_theirs := false
		for p in _posts:
			if int(p["until"]) > Time.get_ticks_msec() and not bool(p["mine"]):
				any_theirs = true
		if any_theirs and kit.player.position.distance_to(_posts[0]["pos"]) > 600.0:
			_kites_seen = true
			_say_once("kites_seen", String(_kite_cfg.get("lines", {}).get("first_seen", "")))
	# your own kite up and you nearby: your companion keeps looking up at it now and then
	_kite_glance -= dt
	if _kite_glance <= 0.0:
		_kite_glance = 6.0
		for p in _posts:
			if bool(p["mine"]) and int(p["until"]) > Time.get_ticks_msec() and kit.player.position.distance_to(p["pos"]) < 220.0:
				kit.companion.glance_toward((p["view"] as Views.KiteView).ground)


func _post_near(reach: float) -> int:
	var best := -1
	var bd := reach
	for i in _posts.size():
		var d := kit.player.position.distance_to(_posts[i]["pos"])
		if d <= bd:
			bd = d
			best = i
	return best


func _fly(i: int) -> void:
	send_world.call("kite", { "post": i })


# ---------------------------------------------------------------------------------------------- hide and seek

func _in_paddock(p: Vector2, margin := 0.0) -> bool:
	return _rect.grow(margin).has_point(p)


func start_hide() -> void:
	var seed := int(Time.get_ticks_usec()) + _round * 7919
	_hide = HzMeadow.hide_spot(_stacks, kit.player.position, _last_stack, seed, float(_hay_cfg.get("off", 24.0)),
		float(_hay_cfg.get("near", 80.0)), float(_hay_cfg.get("far", 420.0)),
		PerspectiveView.active.eye() if PerspectiveView.active != null else Vector2.INF)
	var lines: Dictionary = _hay_cfg.get("lines", {})
	if int(_hide["index"]) < 0:
		kit.hint(String(lines.get("none", "")))
		return
	_round += 1
	_last_stack = int(_hide["index"])
	_hiding = true
	_hide_t = 0.0
	_peeked = false
	kit.hint(String(lines.get("start", "")))
	# a "visit" first: it retargets any visit still running (to a kite, say), which would otherwise outrank the
	# guide; the guide then takes over from the next tick and holds it still behind the stack
	kit.companion.issue_command("visit", _hide["spot"])


func _hay_tick(dt: float) -> void:
	if not _hiding:
		return
	_hide_t += dt
	var lines: Dictionary = _hay_cfg.get("lines", {})
	var c := kit.companion
	if c.pending_command() == "come":
		_hiding = false
		kit.hint(String(lines.get("called", "")))
		return
	var spot: Vector2 = _hide["spot"]
	if not _peeked and _hide_t > float(_hay_cfg.get("peek_after_s", 50.0)):
		# it can't keep still any longer: it shuffles out round the side of its stack, and the hay rustles
		_peeked = true
		var st: Vector2 = _stacks[int(_hide["index"])]
		var away := (spot - st).normalized()
		spot = st + away.rotated(PI / 2.0) * 30.0
		_hide["spot"] = spot
		kit.hint(String(lines.get("peek", "")))
	var there := c.position.distance_to(spot) < 12.0
	c.issue_command("guide", c.position if there else spot, { "hold": there, "speed": 130.0 })
	if there and _hide_t > 2.0 and HzMeadow.found(kit.player.position, c.position, float(_hay_cfg.get("found_reach", 46.0))):
		_found()


func _found() -> void:
	_hiding = false
	var lines: Dictionary = _hay_cfg.get("lines", {})
	kit.companion.delight_at(kit.player.position)
	if _hay_given:
		kit.hint(String(lines.get("found", "")))
		return
	send_world.call("hay_find", {})


func _today_find() -> Dictionary:
	var finds: Array = _hay_cfg.get("finds", [])
	var i := HzMeadow.hay_find(kit.today(), finds.size(), int(_hay_cfg.get("salt", 0)))
	return finds[i] if i >= 0 else {}


# ------------------------------------------------------------------------------------------------ the long walk

func _walk_tick() -> void:
	var lines: Dictionary = _walk_cfg.get("lines", {})
	var p := kit.player.position
	var start := WorldData.to_vec2(_walk_cfg.get("start", [0, 0]))
	var keep := WorldData.to_vec2(_walk_cfg.get("keep", [0, 0]))
	var in_start := p.distance_to(start) <= float(_walk_cfg.get("start_reach", 200.0)) - 10.0
	if in_start and not _in_start:
		_set_out = true
		_arrived = false
		_ahead_done = false
		send_world.call("set_out", {})
	_in_start = in_start
	if _set_out and not _arrived:
		var d := p.distance_to(keep)
		if not _ahead_done and d < float(_walk_cfg.get("ahead", 420.0)) and kit.companion.is_met():
			_ahead_done = true
			kit.companion.issue_command("visit", keep + Vector2(14, 10))
			kit.hint(String(lines.get("ahead", "")))
		if d <= float(_walk_cfg.get("keep_reach", 120.0)) - 10.0:
			_arrived = true
			send_world.call("arrived", {})
	# the keep's steps: sit, and the view turns to look back down the road
	var seated := kit.player.is_sitting() and _keep_seats.has(kit.player.seat_index())
	var pv := PerspectiveView.active
	if seated != _looking_back and pv != null:
		_looking_back = seated
		if seated:
			# through your own eyes: the view's eye a step in front of you (so neither you nor the keep behind you is
			# drawn), looking south down the whole road
			var lb: Dictionary = _walk_cfg.get("look_back", {})
			var back := float(lb.get("back", 220.0))
			pv.set_magnet(true, p + Vector2(0, back + float(lb.get("ahead", 30.0))), PI, back)
			_say_once("look_back", String(lines.get("look_back", "")))
		else:
			pv.set_magnet(false)


func _door_line() -> String:
	var lines: Dictionary = _walk_cfg.get("lines", {})
	if _names.is_empty():
		return String(lines.get("door_none", ""))
	var shown: Array = _names.slice(0, 12)
	var text := ""
	for i in shown.size():
		if i > 0:
			text += " and " if i == shown.size() - 1 else ", "
		text += String(shown[i])
	if _names.size() > 12:
		text += ", and more besides"
	return String(lines.get("door_some", "%s")) % text


# ------------------------------------------------------------------------------------------- taps, Use, events

func on_entry(entry: Dictionary) -> bool:
	if entry.has("hz_kite"):
		var i := int(entry["hz_kite"])
		var lines: Dictionary = _kite_cfg.get("lines", {})
		var p: Dictionary = _posts[i]
		if int(p["until"]) > Time.get_ticks_msec() and not bool(p["mine"]):
			kit.hint(String(lines.get("theirs", "%s")) % String(p["name"]))
		elif kit.player.position.distance_to(p["pos"]) > float(_kite_cfg.get("reach", 52.0)) + 8.0:
			kit.hint(String(lines.get("far", "")))
		else:
			_fly(i)
		return true
	if entry.has("hz_door"):
		kit.hint(_door_line())
		return true
	return false


func _refresh_action() -> void:
	_action = {}
	if kit.player.is_sitting():
		return
	var i := _post_near(float(_kite_cfg.get("reach", 52.0)))
	if i >= 0:
		var p: Dictionary = _posts[i]
		if int(p["until"]) <= Time.get_ticks_msec() or bool(p["mine"]):
			_action = { "verb": String(_kite_cfg.get("verb", "Fly a kite")), "icon": "hz_kite", "rank": 1, "kind": "kite", "post": i }
			return
	if not _hiding and _in_paddock(kit.player.position, 10.0) and kit.companion.is_met() and not _stacks.is_empty():
		_action = { "verb": String(_hay_cfg.get("verb", "Hide and seek")), "icon": "hz_corn_dolly", "rank": 1, "kind": "hay" }


func place_action() -> Dictionary:
	if _action.is_empty():
		return {}
	return { "verb": _action["verb"], "icon": _action["icon"], "rank": _action["rank"] }


func place_look() -> void:
	_refresh_action()


func place_use() -> void:
	match String(_action.get("kind", "")):
		"kite":
			_fly(int(_action["post"]))
		"hay":
			start_hide()
	_action = {}


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"meadow":
			_names = payload.get("names", [])
			_walk_given = bool(payload.get("walked", false))
			_hay_given = bool(payload.get("hay", false))
			for k in payload.get("kites", []):
				_kite_up(k)
		"kite":
			_kite_up(payload)
			if String(payload.get("by", "")) == Net.local_id():
				var lines: Dictionary = _kite_cfg.get("lines", {})
				var i := int(payload.get("post", -1))
				if i >= 0 and i < _posts.size():
					var fresh := bool(payload.get("fresh", true))
					if not fresh:
						kit.hint(String(lines.get("mine", "")))
					else:
						kit.hint(String(lines.get("lull" if HzMeadow.is_lull(_wind.y, _wind_cfg) else "up", "")))
						var pose := HzMeadow.kite_pose(_posts[i]["pos"], now_ms(), _wind, i, false, _kite_cfg)
						kit.companion.issue_command("visit", pose["ground"])
		"kite_refused":
			var reason := String(payload.get("reason", ""))
			var lines: Dictionary = _kite_cfg.get("lines", {})
			if reason == "away":
				kit.hint(String(lines.get("far", "")))
		"hay_ok":
			_hay_given = true
			var line := String(_today_find().get("line", ""))
			kit.hint("%s %d coins." % [line, int(payload.get("coins", 0))] if line != "" else String(_hay_cfg.get("lines", {}).get("found", "")))
			if payload.has("balance"):
				kit.wallet(int(payload["balance"]))
		"hay_refused":
			var lines: Dictionary = _hay_cfg.get("lines", {})
			if String(payload.get("reason", "")) == "given":
				_hay_given = true
				kit.hint(String(lines.get("given", "")))
			else:
				kit.hint(String(lines.get("found", "")))
		"walk_ok":
			_walk_given = true
			_names = payload.get("names", _names)
			kit.hint(String(_walk_cfg.get("lines", {}).get("arrived", "%d")) % int(payload.get("coins", 0)))
			if payload.has("balance"):
				kit.wallet(int(payload["balance"]))
			kit.companion.delight_at(kit.player.position)
		"walk_refused":
			if String(payload.get("reason", "")) == "given":
				_walk_given = true
				_say_once("walk_given", String(_walk_cfg.get("lines", {}).get("given", "")))
		"walked":
			_names = payload.get("names", _names)
			if String(payload.get("by", "")) != Net.local_id():
				kit.hint(String(_walk_cfg.get("lines", {}).get("walked", "%s")) % String(payload.get("name", "Somebody")))


func _kite_up(k: Dictionary) -> void:
	var i := int(k.get("post", -1))
	if i < 0 or i >= _posts.size():
		return
	var p: Dictionary = _posts[i]
	p["until"] = Time.get_ticks_msec() + int(k.get("left_ms", 0))
	p["name"] = String(k.get("name", "Somebody"))
	p["mine"] = String(k.get("by", "")) == Net.local_id() or (String(k.get("name", "")) != "" and String(k.get("name", "")) == Net.my_name())
	p["entry"]["label"] = "%s's kite" % p["name"]
	p["entry"]["prompt"] = String(_kite_cfg.get("verb", "Fly a kite")) if bool(p["mine"]) else ""
	_step_kites(0.0)


func _say_once(key: String, line: String) -> void:
	if line == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(line)


func _exit_tree() -> void:
	if _looking_back and PerspectiveView.active != null:
		PerspectiveView.active.set_magnet(false)
