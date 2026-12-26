extends WorldKitDirector
## OHMSTEAD's own director: LIVING IN THE MACHINE (docs/worlds/ohmstead.md). Ohmstead is the machine behind the Gateway,
## where the light on the grid's lines is the only material there is, so everything here is something you do with that
## light. The rules are the pure OhMachine (scripts/world, tested); the shared parts go through the world's own server
## hook (Server.Worlds.Ohmstead, `w:` events). From the spec's `ohmstead` block:
##
##   * IN CIRCUIT (`current`): everyone standing on the same bright line is in circuit with whoever is next along it,
##     and the current runs between them; four on the corners of one square of lines close a loop. Stand still on a
##     line and your companion comes and stands on it with you. Worked out from where everyone is drawn: nothing sent.
##   * THE LINES OUT (`lines_out`): a patch panel at the east end of the Bus with a line for every world in the catalog
##     (the live directory), a packet running out along each for every person there now. Send a spark down one (the
##     server takes it) and it burns bright for everyone here a while, with your name on it.
##   * THE DRAFT (`draft`): walk with the pen down and the floor's cells keep your light, for everyone, a while. When
##     the floor holds today's picture the machine takes it, and thanks everyone who drew it (server-checked).
##   * THE CLOCK BREATHES (`breath`): every few minutes, on the shared clock, a pulse climbs the clock's beam and a ring
##     of light runs out over every line; runners hop as it passes and your companion turns to watch it come.
##   * RUNNING WITH THE RUNNERS (`runners`): now and then your companion falls in beside a passing runner a while.
##
## Cost: the views redraw only while something on them moves and they are on screen; the current, the Lines Out and
## Use are looked at every 0.15 s; the pen reads one cell a frame while it's down; the breath is a few uniform writes
## a frame while its ring is out (about 13 s in every 150).

const Views := preload("res://scripts/presentation/mechanics/worlds/ohmstead_views.gd")
const TICK := 0.15
const WORLD_LIST_REQ := 77017
const SPARK_ID := 260

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)
## How the catalog is asked for (a smoke test swaps in its own).
var ask_worlds: Callable = func(limit: int) -> void: Net.list_worlds("", WORLD_LIST_REQ, 0, limit)

var _cfg: Dictionary = {}
var _cur_cfg: Dictionary = {}
var _out_cfg: Dictionary = {}
var _draft_cfg: Dictionary = {}
var _breath_cfg: Dictionary = {}
var _run_cfg: Dictionary = {}
var _shift_ms := 0

var _current: Views.CurrentView = null
var _lines: Views.LinesView = null
var _draft: Views.DraftView = null
var _pulse: Views.ClockPulse = null
var _grid: GridGround = null
var _runners: Node = null

# in circuit
var _links: Array = []
var _loops: Array = []
var _still_t := 0.0
var _last_pos := Vector2.INF
var _joined := false               # the companion was sent to the line for this standing
var _join_spot := Vector2.INF      # where it stands on your line while you stand (INF: not now)
var _join_t := 0.0
var _run_until := 0                # ticks ms: a run with a runner is underway till then
var _friends_said := {}

# the Lines Out
var _slots: Array = []             # [{ slug, name, accent, players }]
var _line_state := {}              # slug -> { sparks, names, until }   (until: ticks ms)
var _line_entries: Array = []
var _ask_t := 0.0
var _near_slot := -1

# the Draft
var _pen := ""
var _cell := Vector2i(-1, -1)
var _lit := {}                     # Vector2i -> { until (ticks ms), companion }
var _picture: Dictionary = {}
var _in_draft := false
var _claim_sent := false
var _fade_acc := 0.0

# the breath
var _breath_n := -1
var _breath_out := false
var _breath_seen := false
var _co_glanced := -1

# the runners
var _run_next := 0.0
var _rng := RandomNumberGenerator.new()

var _acc := 0.0
var _said := {}
var _action: Dictionary = {}


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	Net.world_list_received.connect(_on_world_list)


func configure(data: Dictionary) -> void:
	_cfg = data.get("ohmstead", {})
	_cur_cfg = _cfg.get("current", {})
	_out_cfg = _cfg.get("lines_out", {})
	_draft_cfg = _cfg.get("draft", {})
	_breath_cfg = _cfg.get("breath", {})
	_run_cfg = _cfg.get("runners", {})
	_rng.randomize()
	_grid = kit.world_art.grid_ground()
	_runners = kit.world_art.get_node_or_null("GridRunners")
	_current = Views.CurrentView.new()
	_current.name = "OhCurrent"
	kit.world_art.add_child(_current)
	_build_lines()
	_build_draft()
	_pulse = Views.ClockPulse.new()
	_pulse.name = "OhClockPulse"
	_pulse.base = _vec(_breath_cfg.get("origin", [0, -96])) + Vector2(0, -12)
	_pulse.rise = float(_breath_cfg.get("rise_s", 1.6))
	kit.scenery.add_child(_pulse)
	_pulse.z_index = 2
	_run_next = _rng.randf_range(15.0, 35.0)
	_acc = TICK


## The shared clock plus a test/debug shift.
func now_ms() -> int:
	return kit.now_ms() + _shift_ms


## Tests and screenshots: read the machine as though it were `ms` now (the clock keeps running from there).
func debug_set_time_ms(ms: int) -> void:
	_shift_ms = ms - kit.now_ms()


func links() -> Array:
	return _links


func loops() -> Array:
	return _loops


func slots() -> Array:
	return _slots


func line_state() -> Dictionary:
	return _line_state


func pen() -> String:
	return _pen


func lit() -> Dictionary:
	return _lit


func picture() -> Dictionary:
	return _picture


func breath_out() -> bool:
	return _breath_out


func current_view() -> Node2D:
	return _current


func lines_view() -> Node2D:
	return _lines


func draft_view() -> Node2D:
	return _draft


static func _vec(v: Variant) -> Vector2:
	return WorldData.to_vec2(v) if v is Array and (v as Array).size() >= 2 else Vector2.ZERO


func _line(block: Dictionary, key: String) -> String:
	return String(block.get("lines", {}).get(key, ""))


func _say_once(key: String, text: String) -> void:
	if text == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(text)


# --------------------------------------------------------------------------------------------------------- setup

func _build_lines() -> void:
	if _out_cfg.is_empty():
		return
	_lines = Views.LinesView.new()
	_lines.name = "OhLinesOut"
	kit.world_art.add_child(_lines)
	_lines.setup(_vec(_out_cfg.get("panel", [0, 0])), float(_out_cfg.get("spacing", 24.0)), int(_out_cfg.get("slots", 22)),
		float(_out_cfg.get("edge", 1600.0)), float(_out_cfg.get("packet_speed", 70.0)), int(_out_cfg.get("packet_max", 6)))
	ask_worlds.call(int(_out_cfg.get("slots", 22)))


func _build_draft() -> void:
	if _draft_cfg.is_empty():
		return
	var o := _vec(_draft_cfg.get("origin", [0, 0]))
	var cell := float(_draft_cfg.get("cell", 32.0))
	var cols := int(_draft_cfg.get("cols", 12))
	var rows := int(_draft_cfg.get("rows", 8))
	_draft = Views.DraftView.new()
	_draft.name = "OhDraft"
	kit.world_art.add_child(_draft)
	_draft.setup(o, cell, cols, rows, _vec(_draft_cfg.get("terminal", [0, 0])) + Vector2(0, -30))
	if _grid != null:
		_grid.set_draft(Rect2(o, Vector2(cols, rows) * cell), cols, rows)
	_refresh_picture()


func _refresh_picture() -> void:
	var pics: Array = _draft_cfg.get("pictures", [])
	var i := OhMachine.picture_index(DayClock.day_of(now_ms()), pics.size(), int(_draft_cfg.get("salt", 0)))
	_picture = pics[i] if i >= 0 else {}
	if _draft != null:
		_draft.set_picture(_picture.get("rows", []))


# --------------------------------------------------------------------------------------------------------- update

func update(delta: float) -> void:
	_update_breath()
	_update_pen()
	_acc += delta
	if _acc < TICK:
		return
	var dt := _acc
	_acc = 0.0
	_update_current(dt)
	_update_lines(dt)
	_update_draft(dt)
	_update_runners(dt)
	_refresh_action()


func _feet(n: Node2D) -> Vector2:
	return n.position   # a character's feet stand on its origin (CharacterAnchors)


## Everyone drawn here: [{ node, pos (feet), companion, peer }].
func _actors() -> Array:
	var out: Array = [{ "node": kit.player, "pos": _feet(kit.player), "companion": false, "peer": "" }]
	if kit.companion != null and kit.companion.is_met() and kit.companion.is_visible_in_tree():
		out.append({ "node": kit.companion, "pos": _feet(kit.companion), "companion": true, "peer": "" })
	if kit.presence != null:
		for n in kit.presence.remote_actors():
			if not is_instance_valid(n) or not (n as Node2D).is_visible_in_tree():
				continue
			var node := n as Node2D
			var is_co := node is CompanionView
			out.append({ "node": node, "pos": _feet(node), "companion": is_co,
				"peer": "" if is_co else kit.presence.peer_at(node.position + Vector2(0, -14), 2.0) })
	return out


func _update_current(dt: float) -> void:
	if _cur_cfg.is_empty():
		return
	var major := float(_cur_cfg.get("major", 128.0))
	var tol := float(_cur_cfg.get("tol", 9.0))
	var actors := _actors()
	var pts: Array = []
	for a in actors:
		pts.append(a["pos"])
	var raw := OhMachine.links(pts, major, tol, float(_cur_cfg.get("max_len", 768.0)))
	_links = []
	for l in raw:
		var a: Dictionary = actors[int(l["a"])]
		var b: Dictionary = actors[int(l["b"])]
		var at := float(l["at"])
		var h := bool(l["horizontal"])
		_links.append({
			"a": int(l["a"]), "b": int(l["b"]),
			"from_pos": Vector2(float(l["from"]), at) if h else Vector2(at, float(l["from"])),
			"to_pos": Vector2(float(l["to"]), at) if h else Vector2(at, float(l["to"])),
			"from_col": Views.COMPANION if bool(a["companion"]) else Views.PERSON,
			"to_col": Views.COMPANION if bool(b["companion"]) else Views.PERSON,
		})
	_loops = OhMachine.loops(pts, major, tol, float(_cur_cfg.get("loop_span", 768.0)))
	if _current != null:
		_current.set_state(_links, _loops)
	# what it says, once: on a line, a friend on yours, a loop closed
	var mine := OhMachine.line_of(pts[0], major, tol)
	var on_line := mine.x != OhMachine.NONE or mine.y != OhMachine.NONE
	var moved := _last_pos == Vector2.INF or kit.player.position.distance_to(_last_pos) > 1.5
	_last_pos = kit.player.position
	if moved or kit.player.is_sitting():
		_still_t = 0.0
		_joined = false
		_join_spot = Vector2.INF
	else:
		_still_t += dt
	if on_line and _still_t > 1.2:
		_say_once("cur_first", _line(_cur_cfg, "first"))
	for l in _links:
		if int(l["a"]) != 0 and int(l["b"]) != 0:
			continue
		var other: Dictionary = actors[int(l["b"]) if int(l["a"]) == 0 else int(l["a"])]
		var peer := String(other["peer"])
		if peer != "" and not _friends_said.has(peer):
			_friends_said[peer] = true
			kit.hint(_line(_cur_cfg, "friend").replace("{name}", kit.presence.peer_name(peer)))
	if not _loops.is_empty():
		_say_once("cur_loop", _line(_cur_cfg, "loop"))
	# stand still on a line and your companion comes to stand on it with you, and stays while you do (a guide order,
	# refreshed while it lasts: a visit's stop is too loose to land it on a line)
	if on_line and not _joined and _still_t >= float(_cur_cfg.get("join_after", 2.6)) and _companion_free() \
			and Time.get_ticks_msec() > _run_until:
		_joined = true
		if not _linked_to_companion():
			var gaps: Array = _cur_cfg.get("join_gap", [44.0, 76.0])
			var gap := _rng.randf_range(float(gaps[0]), float(gaps[1]))
			var at := OhMachine.join_point(pts[0], _feet(kit.companion), major, tol, gap)
			if at != Vector2.INF:
				_join_spot = at - Vector2(0, float(_cur_cfg.get("foot", 6.0)))
				_join_t = 0.0
	if _join_spot != Vector2.INF:
		_join_t += dt
		if _join_t > float(_cur_cfg.get("join_hold", 40.0)) or not _companion_unengaged():
			_join_spot = Vector2.INF
		else:
			var there := kit.companion.position.distance_to(_join_spot) < 3.0
			kit.companion.issue_command("guide", kit.companion.position if there else _join_spot, { "hold": there, "speed": 90.0 })
			if there:
				_say_once("cur_join", _line(_cur_cfg, "join"))


func _linked_to_companion() -> bool:
	for l in _links:
		if (int(l["a"]) == 0 and int(l["b"]) == 1) or (int(l["a"]) == 1 and int(l["b"]) == 0):
			return true
	return false


## Whether the companion is free for one of our little errands: met, no order waiting, not laying a ribbon.
func _companion_free() -> bool:
	if kit.companion == null or not kit.companion.is_met() or kit.companion.pending_command() != "":
		return false
	return _companion_unengaged()


## Whether the companion is not laying a ribbon on one of the boards (the CircuitDirector's; read by name, since the
## world controller keeps it as its own member).
func _companion_unengaged() -> bool:
	if kit.companion == null or not kit.companion.is_met():
		return false
	var cd: Variant = kit.host.get("_circuit_dir") if kit.host != null else null
	if cd != null and cd is Object and (cd as Object).has_method("engaged_board"):
		return String((cd as Object).call("engaged_board")) == ""
	return true


# --------------------------------------------------------------------------------------------------------- the Lines Out

func _on_world_list(req: int, _offset: int, worlds: Array, _more: bool) -> void:
	if req != WORLD_LIST_REQ:
		return
	set_slots(worlds)


## The catalog's first page arrived (or a test hands one in): a line for each.
func set_slots(worlds: Array) -> void:
	var n := int(_out_cfg.get("slots", 22))
	_slots = []
	for w in worlds:
		if _slots.size() >= n or not (w is Dictionary):
			continue
		var acc: Variant = w.get("accent")
		var col := Views.CYAN
		if acc is Array and (acc as Array).size() >= 3:
			col = Color(float(acc[0]), float(acc[1]), float(acc[2]))
		_slots.append({ "slug": String(w.get("slug", "")), "name": String(w.get("name", "")), "accent": col,
			"players": int(w.get("players", 0)) })
	for e in _line_entries:
		kit.interactables.erase(e)
	_line_entries = []
	var label := String(_out_cfg.get("label", "the line to {name}"))
	for i in _slots.size():
		var e := {
			"pos": _lines.plug(i) if _lines != null else Vector2.ZERO, "label": label.replace("{name}", String(_slots[i]["name"])),
			"id": "oh_line_%d" % i, "tags": ["machine", "light"], "kind": "prop", "render_index": -1, "lore": "",
			"affordances": {}, "form_effects": {}, "flare": false, "oh_line": i, "reach": float(_out_cfg.get("reach", 20.0)) + 4.0,
		}
		_line_entries.append(e)
		kit.interactables.append(e)
	_push_lines()
	kit.invalidate_nearest()


func _push_lines() -> void:
	if _lines == null:
		return
	_lines.slots = _slots
	var b := {}
	var now := Time.get_ticks_msec()
	for slug in _line_state:
		var s: Dictionary = _line_state[slug]
		if int(s["until"]) > now:
			b[slug] = OhMachine.brightness(int(s["sparks"]), int(_out_cfg.get("max_stacks", 5)))
	_lines.bright = b
	_lines.queue_redraw()


func _set_line_state(lines: Array) -> void:
	_line_state = {}
	var now := Time.get_ticks_msec()
	for l in lines:
		if l is Dictionary:
			_line_state[String(l.get("slug", ""))] = { "sparks": int(l.get("sparks", 0)), "names": l.get("names", []),
				"until": now + int(l.get("left_ms", 0)) }
	_push_lines()


func _slot_of(slug: String) -> int:
	for i in _slots.size():
		if String(_slots[i]["slug"]) == slug:
			return i
	return -1


func _update_lines(dt: float) -> void:
	if _lines == null:
		return
	var panel := _vec(_out_cfg.get("panel", [0, 0]))
	var near := kit.player.position.distance_to(panel + Vector2(0, float(_out_cfg.get("spacing", 24.0)) * 10.0)) \
		< float(_out_cfg.get("notice", 520.0))
	if near:
		_say_once("out_near", _line(_out_cfg, "near"))
		_ask_t += dt
		if _ask_t >= float(_out_cfg.get("refresh_s", 40.0)):
			_ask_t = 0.0
			ask_worlds.call(int(_out_cfg.get("slots", 22)))
	# a line's sparks burn out
	var now := Time.get_ticks_msec()
	for slug in _line_state.keys():
		if int(_line_state[slug]["until"]) <= now:
			_line_state.erase(slug)
			_push_lines()
	_look_slot()


func _look_slot() -> void:
	_near_slot = OhMachine.nearest_slot(_feet(kit.player), _vec(_out_cfg.get("panel", [0, 0])), float(_out_cfg.get("spacing", 24.0)),
		_slots.size(), float(_out_cfg.get("reach", 20.0)))


func _line_lore(i: int) -> String:
	var s: Dictionary = _slots[i]
	var n := int(s["players"])
	var key := "lore_none" if n == 0 else ("lore_one" if n == 1 else "lore_some")
	var text := _line(_out_cfg, key).replace("{name}", String(s["name"])).replace("{n}", str(n))
	var st: Dictionary = _line_state.get(String(s["slug"]), {})
	if not st.is_empty() and int(st["until"]) > Time.get_ticks_msec():
		var names: Array = st["names"]
		text += _line(_out_cfg, "kept").replace("{names}", _join_names(names))
	return text


static func _join_names(names: Array) -> String:
	var ns: Array = []
	for n in names:
		ns.append(String(n))
	if ns.size() <= 1:
		return "".join(ns)
	return ", ".join(ns.slice(0, ns.size() - 1)) + " and " + String(ns[-1])


func _sparks_held() -> int:
	for it in Net.inventory():
		if it is Dictionary and int(it.get("item_def_id", -1)) == SPARK_ID:
			return int(it.get("quantity", 0))
	return 0


func _send_spark(i: int) -> void:
	if Net.has_inventory() and _sparks_held() <= 0:
		kit.hint(_line(_out_cfg, "no_spark"))
		return
	send_world.call("send_spark", { "slug": String(_slots[i]["slug"]) })


# --------------------------------------------------------------------------------------------------------- the Draft

func _draft_rect() -> Rect2:
	var cell := float(_draft_cfg.get("cell", 32.0))
	return Rect2(_vec(_draft_cfg.get("origin", [0, 0])), Vector2(int(_draft_cfg.get("cols", 12)), int(_draft_cfg.get("rows", 8))) * cell)


func _cell_under(p: Vector2) -> Vector2i:
	return OhMachine.cell_of(p, _vec(_draft_cfg.get("origin", [0, 0])), float(_draft_cfg.get("cell", 32.0)),
		int(_draft_cfg.get("cols", 12)), int(_draft_cfg.get("rows", 8)))


## Every frame, only while the pen is down: the cell underfoot, sent when it changes.
func _update_pen() -> void:
	if _pen == "":
		return
	var c := _cell_under(_feet(kit.player))
	if c == _cell:
		return
	_cell = c
	if c.x < 0:
		return
	var want := _pen == "draw"
	if _lit.has(c) == want:
		return
	send_world.call("px", { "c": c.x, "r": c.y, "on": want })
	_set_cell(c, want, false, float(_draft_cfg.get("fade_seconds", 1200)) * 1000.0)
	_commit()


func _set_cell(c: Vector2i, on: bool, companion: bool, left_ms: float) -> void:
	if on:
		_lit[c] = { "until": Time.get_ticks_msec() + int(left_ms), "companion": companion }
	else:
		_lit.erase(c)
	if _grid != null:
		_grid.set_draft_cell(c.x, c.y, on, companion, 1.0)


func _commit() -> void:
	if _grid != null:
		_grid.draft_commit()


func _update_draft(dt: float) -> void:
	if _draft == null:
		return
	var inside := _draft_rect().grow(4.0).has_point(_feet(kit.player))
	if inside and not _in_draft:
		_say_once("draft_near", _line(_draft_cfg, "near") + " " + _line(_draft_cfg, "today").replace("{name}", String(_picture.get("name", ""))))
	if not inside and _pen != "":
		_pen = ""
		_cell = Vector2i(-1, -1)
		kit.hint(_line(_draft_cfg, "lift"))
	_in_draft = inside
	# cells dim as their time runs out, and go out; a new day brings a new picture (a slow look)
	_fade_acc += dt
	if _fade_acc < 2.0:
		return
	_fade_acc = 0.0
	if _picture.get("rows", []) != _todays_rows():
		_refresh_picture()
	var now := Time.get_ticks_msec()
	var fade := float(_draft_cfg.get("fade_seconds", 1200)) * 1000.0
	var changed := false
	for c in _lit.keys():
		var left := float(int(_lit[c]["until"]) - now)
		if left <= 0.0:
			_lit.erase(c)
			if _grid != null:
				_grid.set_draft_cell(c.x, c.y, false)
		elif _grid != null:
			_grid.set_draft_cell(c.x, c.y, true, bool(_lit[c]["companion"]), left / fade)
		changed = true
	if changed:
		_commit()


func _todays_rows() -> Array:
	var pics: Array = _draft_cfg.get("pictures", [])
	var i := OhMachine.picture_index(DayClock.day_of(now_ms()), pics.size(), int(_draft_cfg.get("salt", 0)))
	return (pics[i] as Dictionary).get("rows", []) if i >= 0 else []


func _set_draft(cells: Array) -> void:
	for c in _lit.keys():
		if _grid != null:
			_grid.set_draft_cell(c.x, c.y, false)
	_lit = {}
	for d in cells:
		if d is Dictionary:
			_set_cell(Vector2i(int(d.get("c", -1)), int(d.get("r", -1))), true, false, float(d.get("left_ms", 0)))
	_commit()


func _on_kept(payload: Dictionary) -> void:
	var cells: Array = []
	for c in payload.get("cells", []):
		if c is Array and (c as Array).size() >= 2:
			var ci := Vector2i(int(c[0]), int(c[1]))
			cells.append(ci)
			_set_cell(ci, false, false, 0.0)
	_commit()
	if _draft != null:
		_draft.lift(cells)
	if _grid != null and not cells.is_empty():
		var cell := float(_draft_cfg.get("cell", 32.0))
		var mid := Vector2.ZERO
		for c in cells:
			mid += Vector2(c)
		mid = _vec(_draft_cfg.get("origin", [0, 0])) + (mid / float(cells.size()) + Vector2(0.5, 0.5)) * cell
		_grid.add_pulse(mid, false)
		_grid.add_pulse(mid, true)
	var by: Array = payload.get("by", [])
	var mine := by.has(Net.local_id())
	var near := _draft_rect().grow(320.0).has_point(kit.player.position)
	if mine or near:
		kit.hint(_line(_draft_cfg, "kept").replace("{name}", String(payload.get("name", ""))).replace("{names}", _join_names(payload.get("names", []))))
	if mine:
		if kit.companion != null and kit.companion.is_met():
			kit.companion.delight_at(_draft_rect().get_center())
		_claim()


func _claim() -> void:
	if _claim_sent:
		return
	_claim_sent = true
	send_world.call("draft_claim", {})


# --------------------------------------------------------------------------------------------------------- the breath

## Every frame: where the breath's ring is (pure, from the shared clock). Writes uniforms only while it's out.
func _update_breath() -> void:
	if _breath_cfg.is_empty():
		return
	var period := float(_breath_cfg.get("period_s", 150.0))
	var now := now_ms()
	var age := OhMachine.breath_age(now, period)
	var n := OhMachine.breath_number(now, period)
	var rise := float(_breath_cfg.get("rise_s", 1.6))
	var radius := OhMachine.breath_radius(age, rise, float(_breath_cfg.get("speed", 300.0)))
	var origin := _vec(_breath_cfg.get("origin", [0, -96]))
	if _pulse != null:
		_pulse.set_age(age)
	var out := radius >= 0.0 and radius < 4200.0
	if out or _breath_out:
		var r := radius if out else -1.0
		if _grid != null:
			_grid.set_breath(origin, r, float(_breath_cfg.get("width", 60.0)))
		if _runners != null and _runners.has_method("set_breath"):
			_runners.set_breath(origin, r)
		if _current != null:
			_current.breath = Vector3(origin.x, origin.y, r)
	_breath_out = out
	if not out:
		return
	if n != _breath_n:
		_breath_n = n
		if not _breath_seen:
			_breath_seen = true
			kit.hint(_line(_breath_cfg, "first"))
	# your companion turns to watch it come, as it reaches it
	if kit.companion != null and kit.companion.is_met() and _co_glanced != n:
		var d := kit.companion.position.distance_to(origin)
		if radius > d - 160.0 and radius < d:
			_co_glanced = n
			kit.companion.glance_toward(origin)


# --------------------------------------------------------------------------------------------------------- the runners

func _update_runners(dt: float) -> void:
	if _run_cfg.is_empty() or _runners == null or not _runners.has_method("positions"):
		return
	_run_next -= dt
	if _run_next > 0.0:
		return
	var gaps: Array = _run_cfg.get("gap", [40.0, 90.0])
	if not _companion_free() or kit.player.is_sitting() or _pen != "" or _join_spot != Vector2.INF:
		_run_next = 4.0
		return
	var rs: Array = _runners.positions()
	var i := OhMachine.runner_to_join(rs, kit.companion.position, float(_run_cfg.get("near", 96.0)))
	if i < 0:
		_run_next = 2.0
		return
	_run_next = _rng.randf_range(float(gaps[0]), float(gaps[1]))
	var r: Dictionary = rs[i]
	var to: Vector2 = (r["pos"] as Vector2) + (r["dir"] as Vector2) * float(_run_cfg.get("ahead", 150.0))
	kit.companion.issue_command("visit", to)
	_run_until = Time.get_ticks_msec() + 8000
	_say_once("run_first", _line(_run_cfg, "first"))


# --------------------------------------------------------------------------------------------------------- Use, Examine

func _refresh_action() -> void:
	_action = {}
	if kit.player.is_sitting():
		return
	if _near_slot >= 0 and _near_slot < _slots.size():
		_action = { "verb": _line(_out_cfg, "verb"), "icon": "spark", "rank": 2, "oh": "line", "slot": _near_slot }
		return
	if _in_draft:
		var verbs: Dictionary = _draft_cfg.get("lines", {}).get("verbs", {})
		var next := OhMachine.pen_next(_pen)
		var verb := String(verbs.get(next, "Draw")) if next != "" else String(verbs.get("lift", "Lift pen"))
		_action = { "verb": verb, "icon": "spark", "rank": 2, "oh": "pen" }


func place_action() -> Dictionary:
	return _action


func place_look() -> void:
	if _lines != null:
		_look_slot()
	if _in_draft and _pen == "":   # (with the pen down, _update_draft lifts it first)
		_in_draft = _draft_rect().grow(4.0).has_point(_feet(kit.player))
	_refresh_action()


func place_use() -> void:
	match String(_action.get("oh", "")):
		"line":
			_send_spark(int(_action["slot"]))
		"pen":
			use_pen()


## Use on the Draft: the pen goes round (draw, rub out, up).
func use_pen() -> void:
	_pen = OhMachine.pen_next(_pen)
	_cell = Vector2i(-1, -1)
	kit.hint(_line(_draft_cfg, _pen if _pen != "" else "lift"))
	_refresh_action()
	_update_pen()


func on_entry(entry: Dictionary) -> bool:
	if entry.has("oh_line"):
		var i := int(entry["oh_line"])
		if i >= 0 and i < _slots.size():
			kit.hint(_line_lore(i))
		return true
	if String(entry.get("id", "")) == "draft_terminal":
		kit.hint(String(entry.get("lore", "")) + " " + _line(_draft_cfg, "today").replace("{name}", String(_picture.get("name", ""))))
		return true
	return false


# --------------------------------------------------------------------------------------------------------- the hook

func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"machine":
			_set_line_state(payload.get("lines", []))
			_set_draft(payload.get("draft", []))
			if bool(payload.get("claim", false)):
				_claim()
		"spark_sent":
			_set_line_state(payload.get("lines", []))
			var slug := String(payload.get("slug", ""))
			var i := _slot_of(slug)
			if i >= 0 and _lines != null:
				_lines.fly(i)
			var name := String(_slots[i]["name"]) if i >= 0 else slug
			if String(payload.get("by", "")) == Net.local_id():
				kit.hint(_line(_out_cfg, "sent").replace("{name}", name))
				if kit.companion != null and kit.companion.is_met() and _lines != null and i >= 0:
					kit.companion.glance_toward(Vector2(float(_out_cfg.get("edge", 1600.0)), _lines.plug(i).y))
			elif _lines != null and kit.player.position.distance_to(_lines.rect().get_center()) < float(_out_cfg.get("notice", 520.0)):
				kit.hint(_line(_out_cfg, "sent_other").replace("{who}", String(payload.get("name", ""))).replace("{name}", name))
		"spark_refused":
			match String(payload.get("reason", "")):
				"no_spark":
					kit.hint(_line(_out_cfg, "no_spark"))
				"away":
					kit.hint(_line(_out_cfg, "away"))
		"px":
			if String(payload.get("by", "")) == Net.local_id():
				return
			_set_cell(Vector2i(int(payload.get("c", -1)), int(payload.get("r", -1))), bool(payload.get("on", false)), false,
				float(_draft_cfg.get("fade_seconds", 1200)) * 1000.0)
			_commit()
		"kept":
			_on_kept(payload)
		"draft_paid":
			kit.wallet(int(payload.get("balance", 0)))
			kit.hint(_line(_draft_cfg, "paid").replace("{coins}", str(int(payload.get("coins", 0)))))
		"draft_refused":
			if String(payload.get("reason", "")) == "given":
				kit.hint(_line(_draft_cfg, "given"))
