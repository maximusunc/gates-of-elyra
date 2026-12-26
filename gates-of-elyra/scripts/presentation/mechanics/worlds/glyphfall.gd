extends WorldKitDirector
## GLYPHFALL's own director: LIVING IN THE PAGE (docs/worlds/glyphfall.md). The valley is a description that is still
## being written, and everything here is that writing going on round you. It is all drawn on the page itself, through
## GlyphPage's overlay (named layers of character cells; nothing read back from the screen), from the spec's
## `glyphfall` block and the pure GfWriter (scripts/world, tested), with a server hook (Server.Worlds.Glyphfall) for
## what everyone shares:
##
##   * THE WRITER AT WORK (`revise`): a cursor wanders the valley on the shared clock (everyone sees it in the same
##     cell). Every few minutes it stops beside one thing and draws a line through it, with a query in the margin in
##     red pencil ("a pine?"). Any reader standing by may say STET (Use, or tap it): the line turns to stet's dots and
##     it stands, for everyone, and the first stet of a UTC day leaves a few coins in the margin. If nobody does, the
##     writer's second thought takes its place for half an hour, then the first comes back. Your companion chases the
##     cursor when it passes close (a cat after a light), and looks at a crossed-out thing as you come by.
##   * TODAY'S LINE (`today`): the second line of the Long Sentence carries a new sentence each UTC day.
##   * WRITTEN IN (`linger`): stand still a few seconds (or sit) and the page writes a sentence about you just below
##     your feet, typed in behind a cursor: your name, where you are and your companion's animal. Stand with friends and
##     it writes one sentence about all of you. It is made only of what every screen knows, so friends read the same
##     words. Walk on and it turns to the past tense, and fades. Your companion lies down beside you once it's written.
##   * WORDS INTO THINGS (`write`): loose words that slipped off the sentences lie by the paths, written in the grass
##     (the kit's pickups, drawn as words instead of sprites). Out in the Unwritten, Use writes one where you stand:
##     the word is typed in for everyone, then becomes the thing it names (a tree, a bench, a lamp), stands there most
##     of an hour with your name on it, then goes back to being a word, and fades. Your companion goes to sniff it.
##
## Per frame: nothing but a timer. Every 0.1 s: the revisions and the cursor (a few integer ops; layers rewritten only
## when a cell changes); every 0.25 s: who is lingering (a few people); every 0.5 s: the loose words. The overlay is
## uploaded by GlyphPage only in a frame where a layer changed.

const TICK := 0.1
const LINGER_TICK := 0.25
const SLOW_TICK := 0.5
const DAY_CHECK := 30.0
const STRIKE_FADE := 0.6       # s for a line to be drawn through a thing
const NOTE_RATE := 14.0        # characters a second the margin note is pencilled in
const CHASE_COOLDOWN := Vector2(45.0, 18.0)   # s between chases of the cursor: fresh, deeply bonded
const PAGE := Color(0.035, 0.04, 0.06)

## How a message reaches the world's hook (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)
## The shared clock (unix ms; a test swaps in its own).
var clock_ms: Callable = func() -> int: return kit.now_ms()

var _page: GlyphPage
var _gm: GlyphMap
var _stamps: Dictionary = {}
var _regions: Array = []
var _rev: Dictionary = {}
var _things: Array = []          # [{ pos, cell, kind, alt }]
var _linger: Dictionary = {}
var _write: Dictionary = {}
var _today: Dictionary = {}
var _rect := Rect2()
var _keep: Array = []

# the writer at work
var _stets := {}                 # cycle -> name of whoever said stet
var _rev_keys := {}              # cycle -> the state its layer was last written in
var _rev_entries := {}           # cycle -> its examine entry
var _caret_key := ""
var _caret_pos := Vector2.INF
var _near_struck := -1           # the cycle of a crossed-out thing within reach, or -1
var _pointed := {}               # cycle -> true: the companion has looked at it
var _chase_wait := 20.0
var _sent_stet := {}

# written in
var _still := {}                 # person id -> { pos, t }
var _lines := {}                 # group key -> { ids, present, past, cell, typed, past_t (-1 while present), prio, mine }
var _line_prio := 0
var _resting := false

# words into things
var _owned := {}                 # item key -> how many
var _word_order: Array = []      # item keys, in the spec's order
var _next_word := 0
var _loose: Array = []           # [{ entry, word }]
var _loose_key := ""
var _loose_built := false
var _writs := {}                 # "cx:cy" -> { cell, key, by, name, born, life, entry, look_key }
var _in_room := false
var _room_reason := ""

var _acc := 0.0
var _linger_acc := 0.0
var _slow_acc := 0.0
var _day_acc := DAY_CHECK
var _day := -2147483648
var _said := {}
var _word_line_due := -1.0
var _time := 0.0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	Net.inventory_received.connect(_on_inventory)
	Net.harvest_got.connect(_on_harvest_got)
	if Net.has_inventory():
		_on_inventory(Net.inventory())


func configure(data: Dictionary) -> void:
	var cfg: Dictionary = data.get("glyphfall", {})
	_rev = cfg.get("revise", {})
	_linger = cfg.get("linger", {})
	_write = cfg.get("write", {})
	_today = cfg.get("today", {})
	_stamps = (((data.get("atmosphere", {}) as Dictionary).get("glyphs", {}) as Dictionary).get("stamps", {}) as Dictionary)
	_regions = data.get("regions", [])
	_things = []
	for t in _rev.get("things", []):
		var pos := Vector2(float(t[0]), float(t[1]))
		_things.append({ "pos": pos, "kind": String(t[2]), "alt": String(t[3]) })
	var r: Array = _write.get("rect", [[0, 0], [0, 0]])
	_rect = Rect2(WorldData.to_vec2(r[0]), WorldData.to_vec2(r[1]) - WorldData.to_vec2(r[0]))
	_keep = []
	for k in _write.get("keep", []):
		_keep.append([Vector2(float(k[0]), float(k[1])), float(k[2])])
	_word_order = (_write.get("words", {}) as Dictionary).keys()
	_loose = []
	_loose_built = false
	_on_inventory(Net.inventory() if Net.has_inventory() else [])


## The page (built by the world after the directors are configured), found once it's there.
func _page_ready() -> bool:
	if _page != null:
		return true
	if kit.host == null or not kit.host.has_method("glyph_page"):
		return false
	_page = kit.host.glyph_page()
	if _page == null or _page.map() == null:
		_page = null
		return false
	_gm = _page.map()
	for t in _things:
		t["cell"] = _gm.cell_of(t["pos"])
	return true


func update(delta: float) -> void:
	_time += delta
	if not _page_ready():
		return
	var now: int = clock_ms.call()
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_check_day(now)
	_acc += delta
	if _acc >= TICK:
		var dt := _acc
		_acc = 0.0
		_update_revisions(now, dt)
		_update_writs(now)
	_linger_acc += delta
	if _linger_acc >= LINGER_TICK:
		var dt2 := _linger_acc
		_linger_acc = 0.0
		_update_linger(dt2)
	_slow_acc += delta
	if _slow_acc >= SLOW_TICK:
		_slow_acc = 0.0
		_update_loose()
		_update_room()
	if _word_line_due > 0.0 and _time >= _word_line_due:
		_word_line_due = -1.0
		kit.hint(String((_write.get("lines", {}) as Dictionary).get("first_word", "")))


# ── TODAY'S LINE ────────────────────────────────────────────────────────────────────────────────────────

func _check_day(now: int) -> void:
	var day := DayClock.day_of(now)
	if day == _day or _today.is_empty():
		return
	_day = day
	var line := GfWriter.todays_line(day, _today.get("lines", []))
	if line != "":
		_page.set_sentence(int(_today.get("row", 1)), line + String(_today.get("after", "")))


# ── THE WRITER AT WORK ──────────────────────────────────────────────────────────────────────────────────

func _thing_of(cycle: int) -> Dictionary:
	var i := GfWriter.target(cycle, _things.size(), int(_rev.get("salt", 0)))
	return _things[i] if i >= 0 else {}


func _update_revisions(now: int, _dt: float) -> void:
	if _things.is_empty():
		return
	var lines: Dictionary = _rev.get("lines", {})
	var live := {}
	_near_struck = -1
	var reach := float(_rev.get("reach", 56))
	for c in GfWriter.active_cycles(now, _rev):
		live[c] = true
		var th := _thing_of(c)
		var ph := GfWriter.phase(now, c, _rev, _stets.has(c))
		var p := int(ph["phase"])
		var key := _rev_layer(c, th, p, now)
		if key != String(_rev_keys.get(c, "")):
			_rev_keys[c] = key
		_rev_entry(c, th, p)
		if p == GfWriter.PHASE_STRUCK:
			var d := kit.player.position.distance_to(th["pos"])
			if d <= reach:
				_near_struck = c
			# your companion looks at a crossed-out thing as you come by, once
			if d <= float(_rev.get("notice", 170)) and not _pointed.has(c) and kit.companion != null:
				_pointed[c] = _time
				kit.companion.notify_interaction(th["pos"], "gf_struck_%d" % c, ["odd", "made"])
	# what has settled is cleared away
	for c in _rev_keys.keys():
		if not live.has(c):
			_page.clear_layer("rev:%d" % c)
			_rev_keys.erase(c)
			_drop_entry(c)
	for c in _stets.keys():
		if not live.has(c):
			_stets.erase(c)
	_update_caret(now)


## Write `cycle`'s revision onto the page as it stands now; returns the state it was written in (unchanged: nothing
## rewritten).
func _rev_layer(cycle: int, th: Dictionary, p: int, now: int) -> String:
	var layer := "rev:%d" % cycle
	var period := int(float(_rev.get("period_s", 360)) * 1000.0)
	var since := float(now - cycle * period - int(float(_rev.get("travel_s", 70)) * 1000.0)) / 1000.0
	var key := "%d" % p
	var level := 1.0
	var typed := 0
	var note := "^ " + String((_rev.get("notes", {}) as Dictionary).get(String(th["alt"]), "?"))
	if p == GfWriter.PHASE_STRUCK:
		level = clampf(since / STRIKE_FADE, 0.0, 1.0)
		typed = clampi(int((since - STRIKE_FADE) * NOTE_RATE), 0, note.length())
		key = "%d:%d:%d" % [p, int(level * 10.0), typed]
	if key == String(_rev_keys.get(cycle, "")):
		return key
	var ink := WorldData.to_color(_rev.get("ink", [1.0, 0.48, 0.42]))
	var cells := {}
	var look: Dictionary = _stamps.get(String(th["kind"]), {})
	var foot := GlyphMap.stamp_cells(th["cell"], look)
	match p:
		GfWriter.PHASE_STRUCK, GfWriter.PHASE_KEPT:
			var row := _strike_row(foot)
			var x0 := 999999
			var x1 := -999999
			var top := 999999
			for c in foot:
				var cc: Vector2i = c["cell"]
				top = mini(top, cc.y)
				if cc.y == row:
					x0 = mini(x0, cc.x)
					x1 = maxi(x1, cc.x)
			for x in range(x0 - 1, x1 + 2):
				cells[Vector2i(x, row)] = { "ch": "", "ink": ink, "strike": true, "dotted": p == GfWriter.PHASE_KEPT, "level": level }
			if p == GfWriter.PHASE_STRUCK:
				for i in typed:
					var ch := note[i]
					if ch != " ":
						cells[Vector2i(x0 + i, top - 1)] = { "ch": ch, "ink": ink, "level": 1.0 }
			else:
				# "stet" in the margin, beside the dotted line
				var word := "stet"
				for i in word.length():
					cells[Vector2i(x1 + 3 + i, row)] = { "ch": word[i], "ink": ink, "level": 1.0 }
		GfWriter.PHASE_REVISED:
			for c in foot:
				cells[c["cell"]] = { "ch": "", "blank": true, "level": 1.0 }
			for c in GlyphMap.stamp_cells(th["cell"], _stamps.get(String(th["alt"]), {})):
				cells[c["cell"]] = { "ch": c["ch"], "ink": c["ink"], "fill": c["fill"], "blank": true, "level": 1.0 }
	_page.write_layer("rev:%d" % cycle, cells, 10)
	return key


## The row a line is drawn through: the stamp's widest (its middle, for a tree's crown).
static func _strike_row(foot: Array) -> int:
	var counts := {}
	for c in foot:
		var y := (c["cell"] as Vector2i).y
		counts[y] = int(counts.get(y, 0)) + 1
	var best := 0
	var row := 0
	var rows := counts.keys()
	rows.sort()
	for y in rows:
		if int(counts[y]) > best:
			best = int(counts[y])
			row = int(y)
	return row


func _rev_entry(cycle: int, th: Dictionary, p: int) -> void:
	if p == GfWriter.PHASE_NONE or p == GfWriter.PHASE_COMING:
		_drop_entry(cycle)
		return
	var lines: Dictionary = _rev.get("lines", {})
	var names: Dictionary = _rev.get("names", {})
	var e: Dictionary = _rev_entries.get(cycle, {})
	if e.is_empty():
		e = { "pos": th["pos"], "label": "", "id": "gf_rev_%d" % cycle, "tags": ["made", "odd"], "kind": "prop",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "gf_rev": cycle,
			"reach": float(_rev.get("reach", 56)) }
		_rev_entries[cycle] = e
		kit.interactables.append(e)
	var name := String(names.get(String(th["kind"]), "a thing"))
	var was := String(e.get("_phase", ""))
	match p:
		GfWriter.PHASE_STRUCK:
			e["label"] = String(lines.get("label", "%s, crossed out")) % name
			e["lore"] = String(lines.get("lore", "")) % String((_rev.get("notes", {}) as Dictionary).get(String(th["alt"]), "?"))
			e["prompt"] = "Stet"
		GfWriter.PHASE_KEPT:
			e["label"] = "%s (stet)" % name
			e["lore"] = String(lines.get("kept_lore", ""))
			e.erase("prompt")
		GfWriter.PHASE_REVISED:
			e["label"] = String(lines.get("revised_label", "%s")) % String(names.get(String(th["alt"]), "a thing"))
			e["lore"] = String(lines.get("revised_lore", ""))
			e.erase("prompt")
	if was != str(p):
		e["_phase"] = str(p)
		kit.invalidate_nearest()


func _drop_entry(cycle: int) -> void:
	if not _rev_entries.has(cycle):
		return
	kit.interactables.erase(_rev_entries[cycle])
	_rev_entries.erase(cycle)
	kit.invalidate_nearest()


## The cursor: where the clock says, solid while it travels, blinking while it waits beside its thing.
func _update_caret(now: int) -> void:
	var period := int(float(_rev.get("period_s", 360)) * 1000.0)
	var cur := GfWriter.cycle_of(now, period)
	var a := _thing_of(cur - 1)
	var b := _thing_of(cur)
	if a.is_empty() or b.is_empty():
		return
	var pos := GfWriter.caret_at(now, _rev, a["pos"], b["pos"], WorldData.to_vec2(_rev.get("beside", [28, -30])))
	var cell := _gm.cell_of(pos)
	var moving := posmod(now, period) < int(float(_rev.get("travel_s", 70)) * 1000.0)
	var on := moving or posmod(now, 1000) < 560
	var key := "%d:%d:%s" % [cell.x, cell.y, on]
	_caret_pos = _gm.centre_of(cell)
	if key != _caret_key:
		_caret_key = key
		var cells := {}
		if on:
			cells[cell] = { "ch": "▌", "ink": WorldData.to_color(_rev.get("caret", [1.0, 0.96, 0.85])),
				"fill": WorldData.to_color(_rev.get("caret_glow", [0.23, 0.2, 0.13])), "level": 1.0 }
		_page.write_layer("caret", cells, 30)
	_maybe_chase()


## The companion chases the cursor when it passes close (a cat after a light), now and then.
func _maybe_chase() -> void:
	var comp := kit.companion
	if comp == null or _caret_pos == Vector2.INF:
		return
	_chase_wait -= TICK
	var d := comp.position.distance_to(_caret_pos)
	var near_you := kit.player.position.distance_to(_caret_pos) < 220.0
	if not _said.has("caret") and near_you and kit.player.position.distance_to(_caret_pos) < 160.0:
		_said["caret"] = true
		kit.hint(String((_rev.get("lines", {}) as Dictionary).get("first", "")))
	if _chase_wait > 0.0 or d > 110.0 or not near_you or comp.pending_command() != "" or _resting:
		return
	var bond := clampf(comp.bond_value(), 0.0, 1.0)
	_chase_wait = lerpf(CHASE_COOLDOWN.x, CHASE_COOLDOWN.y, bond)
	comp.issue_command("visit", _caret_pos + Vector2(0, 8))
	comp.notify_interaction(_caret_pos, "gf_caret", ["odd", "bright", "small"])


func _say_stet(cycle: int) -> void:
	var th := _thing_of(cycle)
	var lines: Dictionary = _rev.get("lines", {})
	if th.is_empty():
		return
	if _stets.has(cycle):
		kit.hint(String(lines.get("kept", "")))
		return
	if not GfWriter.can_stet(clock_ms.call(), cycle, _rev):
		kit.hint(String(lines.get("late", "")))
		return
	if kit.player.position.distance_to(th["pos"]) > float(_rev.get("reach", 56)):
		kit.hint(String(lines.get("away", "")))
		return
	_sent_stet[cycle] = true
	send_world.call("stet", { "cycle": cycle })


## A stet (anyone's, ours included): the line turns to dots, for everyone.
func on_stetted(cycle: int, by: String, name: String) -> void:
	_stets[cycle] = name
	_rev_keys.erase(cycle)
	var lines: Dictionary = _rev.get("lines", {})
	var th := _thing_of(cycle)
	if th.is_empty():
		return
	if by == Net.local_id():
		kit.hint(String(lines.get("stet", "")))
		if kit.companion != null:
			kit.companion.notify_interaction(th["pos"], "gf_stet", ["made", "small"])
	elif _page != null and kit.player.position.distance_to(th["pos"]) < 420.0:
		kit.hint(String(lines.get("stet_friend", "%s")) % (name if name != "" else "Someone"))


# ── WRITTEN IN ──────────────────────────────────────────────────────────────────────────────────────────

## Everyone drawn here: [{ id, pos, node, comp, name }], sorted by id so every screen agrees.
func _people() -> Array:
	var out: Array = [{ "id": Net.local_id() if Net.local_id() != "" else "me", "node": kit.player, "comp": kit.companion,
		"name": Net.my_name() if Net.my_name() != "" else "someone" }]
	if kit.presence != null:
		for n in kit.presence.remote_actors():
			if n is PlayerView:
				var id := String((n as Node).name).trim_prefix("RemotePlayer_")
				out.append({ "id": id, "node": n, "comp": kit.presence.peer_companion(id), "name": kit.presence.peer_name(id) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	return out


func _update_linger(dt: float) -> void:
	if _linger.is_empty():
		return
	var still_s := float(_linger.get("still_s", 5.0))
	var people := _people()
	var lingering: Array = []
	var seen := {}
	for p in people:
		var id := String(p["id"])
		seen[id] = true
		var node: PlayerView = p["node"]
		var s: Dictionary = _still.get(id, { "pos": node.position, "t": 0.0 })
		if node.position.distance_to(s["pos"]) > 1.5:
			s = { "pos": node.position, "t": 0.0 }
		else:
			s["t"] = float(s["t"]) + dt
		_still[id] = s
		if float(s["t"]) >= still_s or node.is_sitting():
			lingering.append(p)
	for id in _still.keys():
		if not seen.has(id):
			_still.erase(id)
	# lingering people near one another are written in together
	var groups := _group(lingering, float(_linger.get("together", 80.0)))
	var want := {}
	for g in groups:
		var ids: Array = g.map(func(p: Dictionary) -> String: return String(p["id"]))
		var key := ",".join(ids)
		want[key] = g
		if not _lines.has(key):
			_start_line(key, g)
	var me := Net.local_id() if Net.local_id() != "" else "me"
	var my_line_done := false
	for key in _lines.keys():
		var ln: Dictionary = _lines[key]
		if want.has(key) and float(ln["past_t"]) < 0.0:
			ln["typed"] = minf(float(ln["typed"]) + dt * float(_linger.get("type_rate", 18.0)), float((ln["present"] as String).length()))
			if bool(ln["mine"]) and float(ln["typed"]) >= float((ln["present"] as String).length()):
				my_line_done = true
		else:
			if float(ln["past_t"]) < 0.0:
				ln["past_t"] = 0.0
			ln["past_t"] = float(ln["past_t"]) + dt
			if float(ln["past_t"]) >= float(_linger.get("fade_s", 28.0)):
				_page.clear_layer("line:" + String(key))
				_lines.erase(key)
				continue
		_draw_line(String(key), ln)
	_trim_lines()
	_settle_companion(my_line_done, me)


## A fading sentence about any of these people lying where a new one about them would go (their group broke up and
## some stayed) gives way to it, so two sentences never lie over each other.
func _clear_fading_near(ids: Array, at: Vector2i) -> void:
	var w := int(_linger.get("width", 30))
	for k in _lines.keys():
		# (a person is in one group at a time, so any other sentence about them is from a group that has broken up,
		# whether or not it has turned to the past tense yet this tick)
		var ln: Dictionary = _lines[k]
		var c: Vector2i = ln["cell"]
		if absi(c.x - at.x) > w or absi(c.y - at.y) > 8:
			continue
		for id in String(k).split(","):
			if ids.has(id):
				_page.clear_layer("line:" + String(k))
				_lines.erase(k)
				break


static func _group(people: Array, reach: float) -> Array:
	var groups: Array = []
	var used := {}
	for i in people.size():
		if used.has(i):
			continue
		var g: Array = [people[i]]
		used[i] = true
		var k := 0
		while k < g.size():
			for j in people.size():
				if not used.has(j) and (g[k]["node"] as Node2D).position.distance_to((people[j]["node"] as Node2D).position) <= reach:
					used[j] = true
					g.append(people[j])
			k += 1
		g.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
		groups.append(g)
	return groups


func _start_line(key: String, g: Array) -> void:
	var centre := Vector2.ZERO
	var who: Array = []
	var mine := false
	var me := Net.local_id() if Net.local_id() != "" else "me"
	for p in g:
		centre += (p["node"] as Node2D).position
		var comp: Variant = p["comp"]
		var form := ""
		if comp != null and is_instance_valid(comp) and (comp as Object).has_method("current_form_species"):
			form = String((comp as CompanionView).current_form_species())
		who.append({ "name": p["name"], "form": form, "seated": (p["node"] as PlayerView).is_sitting() })
		if String(p["id"]) == me:
			mine = true
	centre /= float(g.size())
	# a sentence about only some of these people (one who stood here first) gives way to the one about them all
	var ids := key.split(",")
	for k2 in _lines.keys():
		var all_in := true
		for id2 in String(k2).split(","):
			all_in = all_in and ids.has(id2)
		if all_in:
			_page.clear_layer("line:" + String(k2))
			_lines.erase(k2)
	_clear_fading_near(Array(ids), _gm.cell_of(centre))
	var place := _place_of(centre)
	var seed := GfWriter.seed_of(key)
	_line_prio += 1
	_lines[key] = {
		"present": GfWriter.describe(who, place, false, seed), "past": GfWriter.describe(who, place, true, seed),
		"cell": _gm.cell_of(centre), "typed": 0.0, "past_t": -1.0, "prio": 20 + (_line_prio % 1000), "mine": mine,
		"drawn": "",
	}
	if mine and not _said.has("linger"):
		_said["linger"] = true
		kit.hint(String((_linger.get("lines", {}) as Dictionary).get("first", "")))


## Where a lingering group stands, in the writer's words: on the path, by the water, or the region's own phrase.
func _place_of(at: Vector2) -> String:
	var places: Dictionary = _linger.get("places", {})
	if _gm.ground_at(at) == GlyphMap.PATH:
		return String(places.get("path", "on the path"))
	var r := float(_linger.get("water_near", 44.0))
	for k in 8:
		var a := TAU * float(k) / 8.0
		if _gm.ground_at(at + Vector2(cos(a), sin(a)) * r) == GlyphMap.WATER:
			return String(places.get("water", "by the water"))
	for reg in _regions:
		var lo := WorldData.to_vec2(reg["min"])
		var hi := WorldData.to_vec2(reg["max"])
		if at.x >= lo.x and at.x < hi.x and at.y >= lo.y and at.y < hi.y:
			return String(places.get(String(reg["id"]), "here"))
	return "here"


func _draw_line(key: String, ln: Dictionary) -> void:
	var past := float(ln["past_t"]) >= 0.0
	var text: String = ln["past"] if past else ln["present"]
	var typed := text.length() if past else int(ln["typed"])
	var level := 1.0
	if past:
		level = clampf(1.0 - float(ln["past_t"]) / float(_linger.get("fade_s", 28.0)), 0.0, 1.0)
	var state := "%s:%d:%d" % [past, typed, int(level * 31.0)]
	if state == String(ln["drawn"]):
		return
	ln["drawn"] = state
	var ink := WorldData.to_color(_linger.get("past_ink" if past else "ink", [0.9, 0.87, 0.78]))
	var fill := WorldData.to_color(_linger.get("fill", [0.07, 0.08, 0.11]))
	var rows := GfWriter.wrap(text, int(_linger.get("width", 30)))
	var cell: Vector2i = ln["cell"]
	var cells := {}
	var idx := 0
	var cursor := Vector2i(-99999, 0)
	for r in rows.size():
		var row := String(rows[r])
		var x0 := cell.x - row.length() / 2
		var y := cell.y + 2 + r
		if idx < typed:
			# a blank cell either side, so a sentence never runs on into a path's words
			cells[Vector2i(x0 - 1, y)] = { "ch": " ", "ink": ink, "fill": fill, "level": level }
			cells[Vector2i(x0 + row.length(), y)] = { "ch": " ", "ink": ink, "fill": fill, "level": level }
		for i in row.length():
			if idx < typed:
				cells[Vector2i(x0 + i, y)] = { "ch": row[i] if _page.has_char(row[i]) else "?", "ink": ink, "fill": fill, "level": level }
			elif cursor.x == -99999:
				cursor = Vector2i(x0 + i, y)
			idx += 1
		if idx == typed and cursor.x == -99999 and r == rows.size() - 1:
			cursor = Vector2i(x0 + row.length(), y)
		idx += 1   # the space the wrap took
	if not past and typed < text.length() and cursor.x != -99999:
		cells[cursor] = { "ch": "▌", "ink": ink, "fill": fill, "level": level }
	_page.write_layer("line:" + key, cells, int(ln["prio"]))


## Keep at most `max` sentences on the page: the oldest fading ones go first.
func _trim_lines() -> void:
	var cap := int(_linger.get("max", 6))
	if _lines.size() <= cap:
		return
	var keys := _lines.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var pa := float(_lines[a]["past_t"])
		var pb := float(_lines[b]["past_t"])
		return pa > pb)
	for i in keys.size() - cap:
		_page.clear_layer("line:" + String(keys[i]))
		_lines.erase(keys[i])


## Once the page has written you in, your companion lies down beside you; it gets up when you move or call.
func _settle_companion(done: bool, _me: String) -> void:
	var comp := kit.companion
	if comp == null:
		return
	if done and not _resting and comp.pending_command() == "" and comp.position.distance_to(kit.player.position) < 70.0:
		_resting = true
		comp.set_resting(true)
	elif _resting and (not done or comp.pending_command() != ""):
		_resting = false
		comp.set_resting(false)


# ── WORDS INTO THINGS ───────────────────────────────────────────────────────────────────────────────────

func _on_inventory(items: Array) -> void:
	_owned = {}
	for it in items:
		var key := String((it as Dictionary).get("key", ""))
		if key.begins_with("gf_word_"):
			_owned[key] = int(_owned.get(key, 0)) + int((it as Dictionary).get("quantity", 0))


func _on_harvest_got(info: Dictionary) -> void:
	if String(info.get("key", "")).begins_with("gf_word_") and not _said.has("word"):
		_said["word"] = true
		_word_line_due = _time + 2.6


## The loose words lying about: the kit's pickups (laid out by the world after this director is configured), drawn
## on the page as words instead of sprites.
func _find_loose() -> void:
	_loose_built = true
	_loose = []
	for e in kit.interactables:
		var tags: Array = (e as Dictionary).get("tags", [])
		if (e as Dictionary).has("pickup") and tags.size() > 1 and String(tags[1]).begins_with("gf_word_"):
			_loose.append({ "entry": e, "word": _word_of(String(tags[1])) })
	if kit.scenery != null:
		for c in kit.scenery.get_children():
			if c is HarvestDirector.PickupView and String((c as Node).name).begins_with("Pickup_gf_word_"):
				(c as CanvasItem).modulate.a = 0.0


## The loose words lying about, written in the grass (only re-laid when one is taken or comes back).
func _update_loose() -> void:
	if not _loose_built:
		_find_loose()
	var key := ""
	for l in _loose:
		key += "1" if bool((l["entry"] as Dictionary).get("_taken", false)) else "0"
	if key == _loose_key:
		return
	_loose_key = key
	var ink := WorldData.to_color(_write.get("ink", [1.0, 0.94, 0.76]))
	var fill := Color(0.16, 0.13, 0.08)
	var cells := {}
	for l in _loose:
		var e: Dictionary = l["entry"]
		if bool(e.get("_taken", false)):
			continue
		var word := String(l["word"])
		var c := _gm.cell_of(e["pos"])
		var x0 := c.x - word.length() / 2
		for i in word.length():
			cells[Vector2i(x0 + i, c.y)] = { "ch": word[i], "ink": ink, "fill": fill, "level": 1.0 }
	_page.write_layer("loose", cells, 5)


## The word Use would write: the next of the words you carry, in turn.
func next_word() -> String:
	if _word_order.is_empty():
		return ""
	for i in _word_order.size():
		var k := String(_word_order[(_next_word + i) % _word_order.size()])
		if int(_owned.get(k, 0)) > 0:
			return k
	return ""


func _update_room() -> void:
	var at := _gm.centre_of(_gm.cell_of(kit.player.position))
	var others: Array = []
	for w in _writs.values():
		others.append(_gm.centre_of(w["cell"]))
	_room_reason = GfWriter.may_write(at, _rect, _keep, others, float(_write.get("spacing", 26)))
	_in_room = _rect.has_point(kit.player.position)


func _word_of(key: String) -> String:
	return String(((_write.get("words", {}) as Dictionary).get(key, {}) as Dictionary).get("word", key))


func _write_here() -> void:
	var key := next_word()
	var lines: Dictionary = _write.get("lines", {})
	if key == "":
		kit.hint(String(lines.get("need", "")))
		return
	_update_room()
	if _room_reason != "":
		kit.hint(String(lines.get(_room_reason, "")))
		return
	send_world.call("write", { "word": key })


## A word written into the Unwritten (anyone's, ours included): typed in, then the thing it names.
func on_written(cx: int, cy: int, key: String, by: String, name: String, left_ms: int, life_ms: int) -> void:
	var id := "%d:%d" % [cx, cy]
	var cell := Vector2i(cx, cy)
	var w: Dictionary = (_write.get("words", {}) as Dictionary).get(key, {})
	if w.is_empty():
		return
	var now: int = clock_ms.call()
	if _writs.has(id):
		_drop_writ(id)
	var pos := _gm.centre_of(cell) if _gm != null else Vector2((cx + 0.5) * 8.0, (cy + 0.5) * 12.0)
	var lines: Dictionary = _write.get("lines", {})
	var e := { "pos": pos, "label": String(w.get("label", "")), "id": "gf_writ_%s" % id, "tags": ["made", "small"],
		"kind": "prop", "render_index": -1, "affordances": {}, "form_effects": {}, "flare": false, "gf_writ": id,
		"lore": "%s %s" % [String(w.get("lore", "")), String(lines.get("lore_by", "It was %s.")) % (name if name != "" else "Someone")] }
	kit.interactables.append(e)
	_writs[id] = { "cell": cell, "key": key, "by": by, "name": name, "born": now - (life_ms - left_ms), "life": life_ms,
		"entry": e, "look_key": "" }
	kit.invalidate_nearest()
	if by == Net.local_id():
		_next_word = (_word_order.find(key) + 1) % maxi(1, _word_order.size())
		kit.hint(String(lines.get("written", "%s")) % _word_of(key))
		if kit.companion != null:
			kit.companion.issue_command("visit", pos + Vector2(10, 6))
			kit.companion.notify_interaction(pos, "gf_writ", ["made", "small"])
	elif kit.player.position.distance_to(pos) < 360.0:
		kit.hint(String(lines.get("friend", "%s")) % (name if name != "" else "Someone"))
	_update_room()


func _drop_writ(id: String) -> void:
	var w: Dictionary = _writs.get(id, {})
	if w.is_empty():
		return
	kit.interactables.erase(w["entry"])
	if _page != null:
		_page.clear_layer("writ:" + id)
	_writs.erase(id)
	kit.invalidate_nearest()


func _update_writs(now: int) -> void:
	for id in _writs.keys():
		var w: Dictionary = _writs[id]
		var age := float(now - int(w["born"])) / 1000.0
		var life := float(w["life"]) / 1000.0
		if age >= life:
			_drop_writ(id)
			continue
		var look := GfWriter.writ_look(age, life, _write)
		var word := _word_of(String(w["key"]))
		var typed := int(ceil(float(look["typed"]) * word.length()))
		var lk := "%d:%d:%d" % [typed, int(float(look["word"]) * 31.0), int(float(look["thing"]) * 31.0)]
		if lk == String(w["look_key"]):
			continue
		w["look_key"] = lk
		var cell: Vector2i = w["cell"]
		var cells := {}
		var stamp: Dictionary = _stamps.get(String(((_write.get("words", {}) as Dictionary).get(w["key"], {}) as Dictionary).get("stamp", "")), {})
		var tl := float(look["thing"])
		if tl > 0.0:
			for c in GlyphMap.stamp_cells(cell, stamp):
				cells[c["cell"]] = { "ch": c["ch"], "ink": c["ink"], "fill": c["fill"], "level": tl }
		var wl := float(look["word"])
		if wl > 0.0 and wl >= tl:
			var ink := WorldData.to_color(_write.get("ink", [1.0, 0.94, 0.76]))
			var x0 := cell.x - word.length() / 2
			for i in typed:
				cells[Vector2i(x0 + i, cell.y)] = { "ch": word[i], "ink": ink, "level": wl }
		_page.write_layer("writ:" + String(id), cells, 8)
		(w["entry"] as Dictionary)["_taken"] = tl < 0.5


# ── taps, Use and the server ────────────────────────────────────────────────────────────────────────────

func on_entry(entry: Dictionary) -> bool:
	if entry.has("gf_rev"):
		var c := int(entry["gf_rev"])
		if GfWriter.phase(clock_ms.call(), c, _rev, _stets.has(c))["phase"] == GfWriter.PHASE_STRUCK:
			_say_stet(c)
			return true
		return false   # a kept or revised thing: its lore, as usual
	return false


func place_action() -> Dictionary:
	if kit.player.is_sitting():
		return {}
	if _near_struck >= 0 and not _stets.has(_near_struck) and not _sent_stet.has(_near_struck):
		return { "verb": "Stet", "icon": "gf_stet", "rank": 2 }
	if _in_room and _room_reason == "":
		var key := next_word()
		if key != "":
			return { "verb": "Write '%s'" % _word_of(key), "icon": key, "rank": 2 }
	return {}


func place_look() -> void:
	_update_room()


func place_use() -> void:
	if _near_struck >= 0 and not _stets.has(_near_struck) and not _sent_stet.has(_near_struck):
		_say_stet(_near_struck)
		return
	if _in_room:
		_write_here()


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"page":
			for s in payload.get("stets", []):
				_stets[int((s as Dictionary).get("cycle", 0))] = String((s as Dictionary).get("name", ""))
				_rev_keys.erase(int((s as Dictionary).get("cycle", 0)))
			var life := int(payload.get("life_ms", 2700000))
			for w in payload.get("writs", []):
				var d: Dictionary = w
				on_written(int(d.get("cx", 0)), int(d.get("cy", 0)), String(d.get("word", "")), String(d.get("by", "")),
					String(d.get("name", "")), int(d.get("left_ms", 0)), life)
		"stetted":
			on_stetted(int(payload.get("cycle", 0)), String(payload.get("by", "")), String(payload.get("name", "")))
		"stet_refused":
			var c := int(payload.get("cycle", -1))
			_sent_stet.erase(c)
			var reason := String(payload.get("reason", ""))
			if reason in ["late", "kept", "away"]:
				kit.hint(String((_rev.get("lines", {}) as Dictionary).get(reason, "")))
		"stet_paid":
			kit.wallet(int(payload.get("balance", 0)))
			kit.hint(String((_rev.get("lines", {}) as Dictionary).get("paid", "%d")) % int(payload.get("coins", 0)))
		"written":
			on_written(int(payload.get("cx", 0)), int(payload.get("cy", 0)), String(payload.get("word", "")),
				String(payload.get("by", "")), String(payload.get("name", "")), int(payload.get("left_ms", 0)),
				int(payload.get("life_ms", 0)))
		"write_refused":
			var reason := String(payload.get("reason", ""))
			kit.hint(String((_write.get("lines", {}) as Dictionary).get(reason, "")))
		"write_paid":
			kit.wallet(int(payload.get("balance", 0)))
			kit.hint(String((_write.get("lines", {}) as Dictionary).get("paid", "%s %d")) % [_word_of(_last_written_key()), int(payload.get("coins", 0))])


func _last_written_key() -> String:
	if _word_order.is_empty():
		return ""
	return String(_word_order[posmod(_next_word - 1, _word_order.size())])


# ── for tests and screenshots ───────────────────────────────────────────────────────────────────────────

func things() -> Array:
	return _things


func lines() -> Dictionary:
	return _lines


func writs() -> Dictionary:
	return _writs


func stets() -> Dictionary:
	return _stets


func caret_pos() -> Vector2:
	return _caret_pos


func is_resting() -> bool:
	return _resting
