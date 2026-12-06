extends RefCounted
## LOFTREACH's YOUR OWN KITE and PAPER BIRDS (docs/worlds/loftreach.md, the owner's yes of 2026-12-06), run by the
## world's director (mechanics/worlds/loftreach.gd), which hands it its tick, its taps and Use, and the hook's events.
##
##   * THE KITE-MAKER'S TABLE on Kite Green: tap it (or Use beside it) for its sheet. Make a kite there for a few coins
##     in the tin, once, choosing its shape, colour and tail from the spec's short lists; re-dress it there any time,
##     free. The server keeps the look on the kite itself (Server.Worlds.LrKite), so it is yours across visits.
##   * YOUR KITE IN HAND (selected on the item bar): Use says Fly, and it climbs on a line from your hand, downwind (the
##     world's shared wind, so on a turned day it streams toward the lost kite with everything else), higher out over
##     the drop (a longer line when the ground runs out downwind). Use again reels it in; so does putting it away or
##     sitting down. Everyone in the world sees it, in its own look, from your hand (`kite_flying`).
##   * A PAPER BIRD: fold one at the same table (free, three in hand at most, in today's paper for everyone). In hand,
##     Use lets it go: the wind carries it off for everyone to watch (LrKite.bird_at, the same on every screen from the
##     server's seed), out over the edge and down into the cloud sea, or up into the high clouds. Gone.
##   * THE COMPANION: as a bird it flies up beside your kite and wheels round it a while (longer with the bond), and
##     flies alongside a paper bird you let go; in any other shape it races about under your kite after the shadow of
##     its tail, and bounds after a paper bird as it lifts. A Call always brings it home.
## Cost: the place's state is looked at on the director's quarter-second tick. Per frame, only while a kite or a paper
## bird is up: each one's position (a sine or two) and one redraw of one node.

const Views := preload("res://scripts/presentation/mechanics/worlds/loftreach_kite_views.gd")
const TICK := 0.25
const OPEN_CHECK := 0.5

var dir                       # the director (loftreach.gd)
var kit: WorldKit
var cfg: Dictionary = {}      # loftreach.own_kite
var bird_cfg: Dictionary = {} # loftreach.paper_bird
var sky: Views.KiteSky = null

var _table := Vector2.INF
var _table_entry: Dictionary = {}
var _bridges: Array = []      # [{ a, b, hw }]
var _ground: Callable = Callable()
var _clock := 0.0
var _acc := 0.0
var _said := {}
var _sheet: Node = null

# kites: flier id -> { look (Array), view (Dictionary), flying, up, line, open_t, phase }
var _fliers: Dictionary = {}
var _mine: Array = []         # my kite's look ([] for none yet)
var _want_fly := false        # I've let mine out (and haven't reeled it in)
var _action: Dictionary = {}  # Use, cached on the tick
var _wait := 0.0
var _kite_id := -1
var _bar_check := 0.0

# paper birds: [{ at, wind, seed, paper (Color), t0, edge, end, mine, by }]
var _birds: Array = []

# the companion
var _comp := ""               # "" | "aloft" | "down" | "chase"
var _comp_t := 0.0
var _up_t := 0.0
var _stay := 0.0
var _chase_wait := 2.0
var _calm := 0.0              # after a Call, leave the kite alone a while
var _bird: SkyBird = null
var _aloft_target := Callable()
var _down_from := Vector2.ZERO
var _watch := -1              # which paper bird the companion watches


func _init(director, k: WorldKit) -> void:
	dir = director
	kit = k


func configure(data: Dictionary, kite_block: Dictionary, bird_block: Dictionary) -> void:
	cfg = kite_block
	bird_cfg = bird_block
	if cfg.is_empty() and bird_cfg.is_empty():
		return
	for it in data.get("items", []):
		if it is Dictionary and String((it as Dictionary).get("key", "")) == "lr_kite":
			_kite_id = int(it["id"])
	var table_id := String(cfg.get("table", bird_cfg.get("table", "")))
	for it in data.get("props", []):
		if it is Dictionary and String((it as Dictionary).get("id", "")) == table_id:
			_table = WorldData.to_vec2(it["position"])
	for e in kit.interactables:
		if e is Dictionary and String((e as Dictionary).get("id", "")) == table_id:
			_table_entry = e
			e["lr_kite_table"] = true
			e["prompt"] = "Make a kite"
	var skyd: Dictionary = data.get("sky", {})
	_ground = SkyRealm.ground_test(skyd)
	_bridges = []
	for b in skyd.get("bridges", []):
		if b is Dictionary:
			_bridges.append({ "a": WorldData.to_vec2(b["a"]), "b": WorldData.to_vec2(b["b"]), "hw": SkyRealm.bridge_width(b) * 0.5 + 2.0 })
	sky = Views.KiteSky.new()
	sky.name = "LrKiteSky"
	var air: Node = dir._air if dir._air != null else kit.world_art
	if air != null:
		air.add_child(sky)
	sky.visible = false


func _line(key: String, block := "kite") -> String:
	return String(((cfg if block == "kite" else bird_cfg).get("lines", {}) as Dictionary).get(key, ""))


func _say_once(key: String, text: String) -> void:
	if _said.has(key) or text == "":
		return
	_said[key] = true
	kit.hint(text)


# ------------------------------------------------------------------------------------------------- tests' handles
func fliers() -> Dictionary:
	return _fliers


func birds() -> Array:
	return _birds


func mine() -> Array:
	return _mine


func sheet() -> Node:
	return _sheet


func companion_state() -> String:
	return _comp


func table_pos() -> Vector2:
	return _table


func action() -> Dictionary:
	return _action


# ------------------------------------------------------------------------------------------------- what is in hand
func _held_key() -> String:
	var fd: Variant = kit.host.get("_fishing_dir") if kit.host != null else null
	if fd is Object and (fd as Object).has_method("_selected_item"):
		return String(((fd as Object).call("_selected_item") as Dictionary).get("key", ""))
	return ""


func _on_bridge(p: Vector2) -> bool:
	for b in _bridges:
		if LrSky.along(p, b["a"], b["b"], float(b["hw"])) >= 0.0:
			return true
	return false


# ------------------------------------------------------------------------------------------------- per frame
func update(delta: float) -> void:
	if sky == null:
		return
	_clock += delta
	_wait = maxf(0.0, _wait - delta)
	if _bar_check > 0.0:
		_bar_check -= delta
		if _bar_check <= 0.0 and _kite_id >= 0 and not Net.hotbar_slots().has(_kite_id) and not Net.hotbar_slots().has(float(_kite_id)):
			kit.hint(_line("in_bag"))
	_calm = maxf(0.0, _calm - delta)
	_acc += delta
	if _acc >= TICK:
		_acc = 0.0
		_tick()
	_update_fliers(delta)
	_update_birds()
	_update_companion(delta)
	var busy := not _fliers.is_empty() or not _birds.is_empty()
	sky.visible = busy
	if busy:
		sky.queue_redraw()


## The quarter-second look round: what Use would do here, and whether a kite in the air should come down.
func _tick() -> void:
	var held := _held_key()
	var p := kit.player.position
	if _want_fly and (held != "lr_kite" or kit.player.is_sitting()):
		reel_in(false)
	var a := {}
	if held == "lr_kite" and not _mine.is_empty():
		a = { "verb": "Reel in" if _want_fly else "Fly", "icon": "lr_kite", "rank": 3, "kind": "kite" }
	elif held == "lr_paper_bird":
		a = { "verb": "Let it go", "icon": "lr_paper_bird", "rank": 3, "kind": "bird" }
	elif _table.is_finite() and p.distance_to(_table) <= float(cfg.get("reach", 52)) and not kit.player.is_sitting():
		a = { "verb": "Your kite" if not _mine.is_empty() else "Make a kite", "icon": "lr_kite", "rank": 1, "kind": "table" }
	_action = a
	if not _table_entry.is_empty():
		_table_entry["prompt"] = "Your kite" if not _mine.is_empty() else "Make a kite"


func place_use() -> void:
	match String(_action.get("kind", "")):
		"kite":
			if _want_fly:
				reel_in(true)
			else:
				fly()
		"bird":
			release()
		"table":
			open_table()


func on_entry(entry: Dictionary) -> bool:
	if not entry.has("lr_kite_table"):
		return false
	if kit.player.position.distance_to(_table) > float(cfg.get("reach", 52)) + 20.0:
		kit.hint(_line("away"))
		return true
	open_table()
	return true


# ------------------------------------------------------------------------------------------------- the table
func open_table() -> void:
	if _sheet != null and is_instance_valid(_sheet):
		return
	var s := Views.KiteSheet.new()
	s.cfg = cfg
	s.bird_cfg = bird_cfg
	s.have = not _mine.is_empty()
	s.choice = _mine.duplicate() if not _mine.is_empty() else [randi() % 4, randi() % 6, randi() % 4]
	s.paper = LrKite.paper_today(kit.today(), (bird_cfg.get("papers", []) as Array).size(), int(bird_cfg.get("salt", 0)))
	s.make = func(look: Array) -> void: dir.send_world.call("kite_make", { "look": look })
	s.fold = func() -> void: dir.send_world.call("bird_fold", {})
	_sheet = s
	s.closed.connect(func() -> void: _sheet = null)
	kit.hint(_line("table"))
	if kit.host != null and kit.host.has_method("open_sheet"):
		kit.host.open_sheet(s)


func _close_sheet() -> void:
	if _sheet != null and is_instance_valid(_sheet):
		_sheet.close()
	_sheet = null


# ------------------------------------------------------------------------------------------------- flying
func fly() -> void:
	if _wait > 0.0:
		return
	if _mine.is_empty():
		kit.hint(_line("no_kite"))
		return
	if _on_bridge(kit.player.position):
		kit.hint(_line("bridge"))
		return
	_wait = 0.7
	_want_fly = true
	_up_t = 0.0
	dir.send_world.call("kite_fly", { "on": true })
	_tick()


func reel_in(say: bool) -> void:
	if not _want_fly:
		return
	_want_fly = false
	var me := Net.local_id()
	if _fliers.has(me):
		_fliers[me]["flying"] = false
	dir.send_world.call("kite_fly", { "on": false })
	if say:
		kit.hint(_line("reel"))
	_tick()


func _update_fliers(delta: float) -> void:
	if _fliers.is_empty():
		return
	var line: Dictionary = cfg.get("line", {})
	var size := float(line.get("size", 13.0))
	var me := Net.local_id()
	var views: Array = []
	for id in _fliers.keys():
		var f: Dictionary = _fliers[id]
		var anchor: Variant = kit.player.position if id == me else (kit.presence.peer_position(id) if kit.presence != null else null)
		f["up"] = LrKite.let_out(float(f["up"]), bool(f["flying"]) and anchor != null, delta, float(line.get("climb", 3.0)), float(line.get("fall", 1.6)))
		if float(f["up"]) <= 0.0 and not bool(f["flying"]):
			_fliers.erase(id)
			continue
		if anchor == null:
			continue
		var hand := LrKite.hand(anchor)
		var wind: Vector2 = dir.wind_at(hand)
		f["open_t"] = float(f["open_t"]) - delta
		if float(f["open_t"]) <= 0.0:
			f["open_t"] = OPEN_CHECK
			var probe := hand + Vector2(wind.x, wind.y * 0.5) * float(line.get("probe", 130.0))
			var open := _ground.is_valid() and not bool(_ground.call(probe))
			if open and not bool(f.get("open", false)) and id == me and bool(f["flying"]):
				_say_once("over_drop", _line("over_drop"))
			f["open"] = open
		var want := LrKite.line_length(bool(f.get("open", false)), line)
		f["line"] = move_toward(float(f.get("line", want)), want, delta * 30.0)
		var tip := LrKite.tip(hand, float(f["line"]), wind, float(f["up"]), _clock, float(f["phase"]))
		f["tip"] = tip
		f["hand"] = hand
		f["wind"] = wind
		views.append({ "hand": hand, "tip": tip, "size": size, "look": f["view"], "t": _clock * 0.9 + float(f["phase"]), "alpha": 1.0 })
	sky.kites = views


## Where a flier's kite is right now (tests, the companion): { hand, tip, up } or {}.
func kite_of(id: String) -> Dictionary:
	var f: Dictionary = _fliers.get(id, {})
	if f.is_empty() or not f.has("tip"):
		return {}
	return { "hand": f["hand"], "tip": f["tip"], "up": f["up"], "open": f.get("open", false), "look": f["look"] }


func _set_flier(by: String, enc: String) -> void:
	var look := LrKite.decode(enc, LrKite.sizes_of(cfg))
	if look.is_empty():
		return
	var f: Dictionary = _fliers.get(by, { "up": 0.0, "open_t": 0.0, "phase": LrKite.phase_of(by) })
	f["look"] = look
	f["view"] = Views.KiteLooks.resolve(cfg, look)
	f["flying"] = true
	_fliers[by] = f


# ------------------------------------------------------------------------------------------------- paper birds
func release() -> void:
	if _wait > 0.0:
		return
	_wait = 1.3
	dir.send_world.call("bird_release", {})


func _update_birds() -> void:
	if _birds.is_empty():
		return
	var flight: Dictionary = bird_cfg.get("flight", {})
	var views: Array = []
	var keep: Array = []
	for b in _birds:
		var t := _clock - float(b["t0"])
		if t >= float(b["end"]):
			if bool(b["mine"]):
				_say_once("bird_gone_%d" % int(b["seed"]), _line("over_drop" if float(b["edge"]) >= 0.0 else "high", "bird"))
			continue
		var s := LrKite.bird_at(b["at"], b["wind"], int(b["seed"]), t, float(b["edge"]), flight)
		b["now"] = s
		keep.append(b)
		views.append({ "pos": s["pos"], "lift": s["lift"], "look": s["look"], "flap": s["flap"], "paper": b["paper"],
			"scale": s["scale"], "alpha": s["alpha"], "shadow": float(b["edge"]) < 0.0 or t < float(b["edge"]) })
	_birds = keep
	sky.birds = views


## Where a paper bird is drawn right now (in the air), or INF.
func bird_point(i: int) -> Vector2:
	if i < 0 or i >= _birds.size() or not (_birds[i] as Dictionary).has("now"):
		return Vector2.INF
	var s: Dictionary = _birds[i]["now"]
	return (s["pos"] as Vector2) - Vector2(0.0, float(s["lift"]))


func _flown(p: Dictionary) -> void:
	var at_list: Variant = p.get("at", [])
	if not (at_list is Array) or (at_list as Array).size() != 2:
		return
	var at := WorldData.to_vec2(at_list)
	var flight: Dictionary = bird_cfg.get("flight", {})
	var wind: Vector2 = dir.wind_at(at)
	var seed := int(p.get("seed", 0))
	var papers: Array = bird_cfg.get("papers", [])
	var pi := int(p.get("paper", 0))
	var col := WorldData.to_color((papers[pi] as Dictionary).get("color", [1, 1, 1])) if pi >= 0 and pi < papers.size() else Color(0.97, 0.95, 0.9)
	var age := 0.0
	var t := int(p.get("t", 0))
	if t > 0:
		age = clampf(float(Net.server_unix_ms() - t) / 1000.0, 0.0, 60.0)
	var edge := LrKite.bird_edge_time(at, wind, seed, flight, _ground)
	var end := LrKite.bird_end(edge, flight)
	if age >= end:
		return
	var by := String(p.get("by", ""))
	var mine := by != "" and by == Net.local_id()
	_birds.append({ "at": at, "wind": wind, "seed": seed, "paper": col, "t0": _clock - age, "edge": edge, "end": end, "mine": mine, "by": by })
	if mine:
		kit.hint(_line("release", "bird"))
		_companion_bird(_birds.size() - 1)
	elif String(p.get("name", "")) != "" and kit.player.position.distance_to(at) < 600.0:
		kit.hint(_line("friend", "bird") % String(p.get("name", "")))


# ------------------------------------------------------------------------------------------------- the companion
func _companion_ok() -> bool:
	var c := kit.companion
	return c != null and c.is_met() and not c.is_resting() and not (dir._sky != null and dir._sky.is_flying())


func _update_companion(delta: float) -> void:
	var c := kit.companion
	if c == null:
		return
	if c.pending_command() == "call" or c.pending_command() == "come":
		_calm = 8.0
		if _comp == "aloft":
			_end_aloft()
		elif _comp == "chase":
			_comp = ""
	# the paper bird it watches: its head follows it all the way
	if _watch >= 0:
		var bp := bird_point(_watch)
		if bp.is_finite():
			c.listen_toward(bp, 1.0)
		else:
			_watch = -1
	match _comp:
		"aloft":
			_fly_aloft(delta)
			return
		"down":
			_fly_down(delta)
			return
	var me: Dictionary = kite_of(Net.local_id())
	if me.is_empty() or not _want_fly or float(me["up"]) < 0.95 or _calm > 0.0 or not _companion_ok():
		_up_t = 0.0
		_comp = ""
		return
	_up_t += delta
	var co: Dictionary = cfg.get("companion", {})
	if c.current_form_species() == "bird":
		if _up_t >= float(co.get("bird_after", 3.0)):
			_stay = LrKite.bird_stay(c.bond_value(), float(co.get("bird_low", 10.0)), float(co.get("bird_high", 22.0)))
			_start_aloft(func() -> Dictionary: return kite_of(Net.local_id()))
			_say_once("bird_up", _line("bird_up"))
		return
	_chase(delta, me, co)


## In any shape but a bird: runs to and fro under the kite after the shadow of its tail, then stops to look up at it.
func _chase(delta: float, me: Dictionary, co: Dictionary) -> void:
	var c := kit.companion
	var f: Dictionary = _fliers.get(Net.local_id(), {})
	var ground := LrKite.ground_under(me["hand"], float(f.get("line", 150.0)), f.get("wind", Vector2.RIGHT), float(me["up"]), _clock + 0.4, float(f.get("phase", 0.0)))
	_comp_t -= delta
	if _comp == "chase":
		if _comp_t <= 0.0 or c.position.distance_to(kit.player.position) > float(co.get("chase_reach", 220.0)) * 1.4:
			_comp = ""
			_chase_wait = float(co.get("chase_every", 2.6))
			c.delight_at(me["tip"])
			return
		if _ground.is_valid() and bool(_ground.call(ground)) and not _on_bridge(ground):
			c.issue_command("guide", ground, { "speed": float(co.get("chase_speed", 118.0)) })
		else:
			c.listen_toward(me["tip"], 1.0)
		return
	_chase_wait -= delta
	c.listen_toward(me["tip"], 0.6)
	if _chase_wait <= 0.0 and c.position.distance_to(kit.player.position) < float(co.get("chase_reach", 220.0)):
		_comp = "chase"
		_comp_t = float(co.get("chase_secs", 1.8))
		_say_once("chase", _line("chase"))


## As a bird: the companion's body waits (held, hidden) while a puppet of it flies up to `target` (a Callable answering
## { tip, ... }) and wheels round it.
func _start_aloft(target: Callable) -> void:
	var c := kit.companion
	_aloft_target = target
	_comp = "aloft"
	_comp_t = 0.0
	if not is_instance_valid(_bird):
		_bird = SkyBird.new()
		_bird.name = "LrKiteBird"
		sky.get_parent().add_child(_bird)
	_bird.set_sheet(c.form_sheet_info())
	_bird.position = c.position
	_bird.lift = 0.0
	_bird.visible = true
	c.visible = false


func _fly_aloft(delta: float) -> void:
	var c := kit.companion
	_comp_t += delta
	c.postpone_form_drift(6.0)
	c.issue_command("guide", c.position, { "hold": true })
	var tgt: Dictionary = _aloft_target.call() if _aloft_target.is_valid() else {}
	if tgt.is_empty() or _comp_t >= _stay or c.current_form_species() != "bird" or not _companion_ok():
		_end_aloft()
		return
	var tip: Vector2 = tgt["tip"]
	var a := _clock * 1.6
	var circle := float((cfg.get("companion", {}) as Dictionary).get("circle", 26.0))
	var want := tip + Vector2(cos(a) * circle, sin(a) * circle * 0.5 - 6.0)
	var k := minf(1.0, _comp_t / 1.2)   # the climb up to it
	var start := c.position
	var p := start.lerp(want, k * k * (3.0 - 2.0 * k))
	var step := p - _bird.position
	if step.length() > 0.3:
		_bird.look = step.normalized()
	_bird.position = p
	_bird.lift = maxf(0.0, start.y - p.y)
	_bird.scale = Vector2.ONE * (1.0 + 0.3 * k)


func _end_aloft() -> void:
	if _comp != "aloft":
		return
	_comp = "down"
	_comp_t = 0.0
	_down_from = _bird.position if is_instance_valid(_bird) else kit.companion.position
	_say_once("bird_down_%d" % int(_clock / 60.0), _line("bird_down"))


func _fly_down(delta: float) -> void:
	var c := kit.companion
	_comp_t += delta
	c.issue_command("guide", c.position, { "hold": true })
	var k := minf(1.0, _comp_t / 1.0)
	if is_instance_valid(_bird):
		var p := _down_from.lerp(c.position, k * k)
		var step := p - _bird.position
		if step.length() > 0.3:
			_bird.look = step.normalized()
		_bird.position = p
		_bird.lift = maxf(0.0, c.position.y - p.y)
		_bird.scale = Vector2.ONE * lerpf(1.3, 1.0, k)
	if k >= 1.0:
		land_companion()


## Put the companion's body back (the flight is over, or the world is going).
func land_companion() -> void:
	if is_instance_valid(_bird):
		_bird.visible = false
	if kit != null and is_instance_valid(kit.companion):
		kit.companion.visible = true
	_comp = ""
	_up_t = 0.0
	_chase_wait = 3.0


## The companion and a paper bird you let go: as a bird it flies alongside a little way; otherwise it bounds after it as
## it lifts, then watches it all the way.
func _companion_bird(i: int) -> void:
	if not _companion_ok() or _calm > 0.0:
		return
	var c := kit.companion
	_watch = i
	if _comp == "aloft" or _comp == "down":
		return
	if c.current_form_species() == "bird":
		_stay = 6.0
		var seed := int(_birds[i]["seed"])
		_start_aloft(func() -> Dictionary:
			for b in _birds:
				if int(b["seed"]) == seed and (b as Dictionary).has("now"):
					var s: Dictionary = b["now"]
					return { "tip": (s["pos"] as Vector2) - Vector2(0.0, float(s["lift"])) + Vector2(-18.0, 6.0) }
			return {})
		dir.say_later(_line("bird", "bird"), 2.5)
	else:
		_comp = ""
		var b: Dictionary = _birds[i]
		var ahead := LrKite.bird_ground(b["at"], b["wind"], int(b["seed"]), 1.6, bird_cfg.get("flight", {}))
		if _ground.is_valid() and bool(_ground.call(ahead)):
			c.issue_command("visit", ahead)
		c.delight_at(ahead - Vector2(0.0, 40.0))
		dir.say_later(_line("chase" if not _said.has("bird_chase") else "companion", "bird"), 2.0)
		_said["bird_chase"] = true


# ------------------------------------------------------------------------------------------------- the hook
## The hook's events (`w:` stripped). True when it was one of ours.
func on_event(event: String, p: Dictionary) -> bool:
	var me := Net.local_id()
	match event:
		"kites_up":
			var m: Variant = p.get("mine", null)
			_mine = LrKite.decode(String(m), LrKite.sizes_of(cfg)) if m is String else []
			for k in p.get("kites", []):
				if k is Dictionary and String(k.get("by", "")) != me:
					_set_flier(String(k["by"]), String(k.get("look", "")))
		"kite_made":
			_mine = LrKite.decode(String(p.get("look", "")), LrKite.sizes_of(cfg))
			_close_sheet()
			if bool(p.get("made", false)):
				kit.wallet(int(p.get("balance", 0)))
				kit.hint(_line("made") % int(p.get("coins", 0)))
				if kit.companion != null and kit.companion.is_met():
					kit.companion.delight_at(_table)
				_bar_check = 1.5   # the bar comes just after: if the kite isn't on it, it's in the bag
			else:
				kit.hint(_line("restyled"))
			_tick()
		"kite_refused":
			if _sheet != null and is_instance_valid(_sheet):
				_sheet.unbusy()
			match String(p.get("reason", "")):
				"coins":
					kit.hint(_line("coins") % int(cfg.get("cost", 5)))
				"away":
					kit.hint(_line("away"))
				"no_kite":
					_want_fly = false
					kit.hint(_line("no_kite"))
		"kite_flying":
			var by := String(p.get("by", ""))
			var was := _fliers.has(by) and bool(_fliers[by]["flying"])
			if by == me and not _want_fly:
				# we reeled it in before the server's word came back: bring it down again
				dir.send_world.call("kite_fly", { "on": false })
				return true
			_set_flier(by, String(p.get("look", "")))
			if by == me:
				if not was:
					kit.hint(_line("fly"))
					if kit.companion != null and kit.companion.is_met():
						kit.companion.glance_toward(kit.player.position + Vector2(60.0, -160.0))
			elif not was and kit.presence != null:
				var at: Variant = kit.presence.peer_position(by)
				if at != null and kit.player.position.distance_to(at) < 600.0 and not _said.has("friend_" + by):
					_said["friend_" + by] = true
					kit.hint(_line("friend") % kit.presence.peer_name(by))
		"kite_landed":
			var by := String(p.get("by", ""))
			if _fliers.has(by):
				_fliers[by]["flying"] = false
		"bird_folded":
			var papers: Array = bird_cfg.get("papers", [])
			var pi := int(p.get("paper", 0))
			var nm := String((papers[pi] as Dictionary).get("name", "")) if pi >= 0 and pi < papers.size() else ""
			kit.hint(_line("folded", "bird") % [nm, int(p.get("held", 1))])
			_close_sheet()
			_tick()
		"bird_refused":
			match String(p.get("reason", "")):
				"full":
					kit.hint(_line("full", "bird"))
				"away":
					kit.hint(_line("away", "bird"))
		"bird_flown":
			_flown(p)
		_:
			return false
	return true


func finish() -> void:
	land_companion()
