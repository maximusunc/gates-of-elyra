extends RefCounted
## EBBMERE's MESSAGE BOTTLES (docs/worlds/ebbmere.md, the owner's yes of 2026-12-06), run by the world's director
## (mechanics/worlds/ebbmere.gd), which hands it its tick, its taps and Use, and the hook's events.
##
## Bottles wash in on the tide carrying a message from another player, and you can send your own out. Nothing is typed:
## a message is one line from each of the spec's authored lists and a little drawing, signed with your generated name,
## and the server checks every choice. The TIDE does the rest:
##   * WHERE ONE WASHES UP: each tide's ebb leaves a bottle at a few of the strandline spots (EbbAlmanac.bottle_spots
##     over the tide's cycle, the same for everyone), lying in the wrack once the water is off it, until the next flood
##     takes it back. One a tide is yours: the server hands you the oldest message at sea that isn't yours or across a
##     block (or nothing, an empty bottle), and you keep the bottle.
##   * WHEN AND WHERE YOU SEND ONE: only on the ebb, standing at the water's edge (EbbAlmanac.ebbing, at_waters_edge on
##     the seabed under your feet), with an empty bottle in your bag. It bobs away seaward for everyone, and is out at
##     sea at least one high water before it can wash in for someone else.
##   * THE COMPANION spots a bottle glinting at the tide line and goes still toward it; sniffs the cork while you read;
##     watches yours all the way out.
## Cost: the spots' state is worked out on the director's quarter-second tick (ten spots, a hash per tide); whether
## you could send is re-checked there too (one seabed read). The view redraws only while a bottle is on screen.

const Views := preload("res://scripts/presentation/mechanics/worlds/ebbmere_views.gd")

var dir                      # the director (ebbmere.gd)
var kit: WorldKit
var cfg: Dictionary = {}
var view: Views.Bottles

var _spots: Array = []       # [{ pos, elev }]
var _entries: Array = []
var _cycle := -1000000
var _live: Array = []
var _shown := {}             # spot -> true: lying on the sand now
var _took_cycle := -1000000  # the tide we had our bottle on
var _took_spot := -1
var _noticed_cycle := -1000000
var _can_send := false
var _sheet: Node = null
var _note_sheet: Node = null
var _said := {}


func _init(director, k: WorldKit) -> void:
	dir = director
	kit = k


func configure(block: Dictionary) -> void:
	cfg = block
	_spots = []
	_entries = []
	var lines: Dictionary = cfg.get("lines", {})
	for i in (cfg.get("spots", []) as Array).size():
		var s: Dictionary = cfg["spots"][i]
		var pos := WorldData.to_vec2(s["at"])
		_spots.append({ "pos": pos, "elev": float(s.get("elev", 0.75)) })
		var e := { "pos": pos, "label": String(lines.get("label", "a bottle")), "id": "eb_bottle_%d" % i, "tags": ["salt", "glass"],
			"kind": "prop", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "eb_bottle": i,
			"reach": float(cfg.get("reach", 40)) + 10.0, "prompt": "Pick up", "_taken": true }
		_entries.append(e)
		kit.interactables.append(e)
	if _spots.is_empty() or kit.world_art == null:
		return
	view = Views.Bottles.new()
	view.name = "EbbBottles"
	kit.world_art.add_child(view)


func _line(key: String) -> String:
	return String((cfg.get("lines", {}) as Dictionary).get(key, ""))


func _say_once(key: String) -> void:
	if _said.has(key):
		return
	_said[key] = true
	kit.hint(_line(key))


## The spots lying on the sand right now (tests).
func shown() -> Array:
	return _shown.keys()


func spots() -> Array:
	return _spots


func can_send() -> bool:
	return _can_send


func sheet() -> Node:
	return _sheet


func note_sheet() -> Node:
	return _note_sheet


## The director's quarter-second tick: which bottles lie where on this tide, and whether you could send one.
func tick(now: int, level: float, tide: Dictionary, field: TideField) -> void:
	if _spots.is_empty():
		return
	var cycle := TideClock.cycle(tide, now)
	if cycle != _cycle:
		_cycle = cycle
		_live = EbbAlmanac.bottle_spots(cycle, _spots.size(), int(cfg.get("per_tide", 3)))
	var margin := float(cfg.get("margin", 0.004))
	var shown := {}
	for i in _live:
		if i == _took_spot and _took_cycle == cycle:
			continue
		if EbbAlmanac.bottle_ashore(float(_spots[i]["elev"]), level, margin):
			shown[i] = true
	if shown.hash() != _shown.hash():
		_shown = shown
		for i in _entries.size():
			_entries[i]["_taken"] = not _shown.has(i)
		if view != null:
			var lying: Array = []
			for i in _shown:
				lying.append(_spots[i]["pos"])
			view.lying = lying
			view.queue_redraw()
		kit.invalidate_nearest()
	_notice(cycle)
	_can_send = _check_send(now, level, tide, field)


## The companion spots a bottle glinting at the tide line: once a tide it goes still and looks, and the first time says so.
func _notice(cycle: int) -> void:
	if _noticed_cycle == cycle or _took_cycle == cycle or kit.companion == null or not kit.companion.is_met():
		return
	var pp := kit.player.position
	var reach := float(cfg.get("notice", 220))
	for i in _shown:
		var p: Vector2 = _spots[i]["pos"]
		if pp.distance_to(p) < reach and pp.distance_to(p) > float(cfg.get("reach", 40)) + 20.0:
			_noticed_cycle = cycle
			kit.companion.point_at(p, 1.0)
			dir.point_for(2.6)
			_say_once("notice")
			return


func _holding() -> int:
	var key := String(cfg.get("item", "eb_bottle"))
	for it in Net.inventory():
		if it is Dictionary and String((it as Dictionary).get("key", "")) == key:
			return int((it as Dictionary).get("quantity", 0))
	return 0


## Still at the water's edge? (Ebbmere's place_look.)
func look(now: int, level: float, tide: Dictionary, field: TideField) -> void:
	if _can_send:
		_can_send = _check_send(now, level, tide, field)


func _check_send(now: int, level: float, tide: Dictionary, field: TideField) -> bool:
	if field == null or field.is_empty() or _holding() <= 0:
		return false
	var ebb: Array = cfg.get("ebb", [0.04, 0.46])
	if not EbbAlmanac.ebbing(TideClock.phase(tide, now), float(ebb[0]), float(ebb[1])):
		return false
	var edge: Dictionary = cfg.get("edge", {})
	var e := field.elev_at(kit.player.position)
	return EbbAlmanac.at_waters_edge(e, level, float(edge.get("below", 0.012)), float(edge.get("above", 0.04)))


## What Use would do here: pick up a bottle you're beside, or send one from the water's edge.
func action() -> Dictionary:
	var pp := kit.player.position
	var best := float(cfg.get("reach", 40))
	var out := {}
	for i in _shown:
		var d := pp.distance_to(_spots[i]["pos"])
		if d <= best:
			best = d
			out = { "verb": "Pick up", "icon": String(cfg.get("item", "eb_bottle")), "rank": 1, "kind": "bottle_take", "spot": i }
	if out.is_empty() and _can_send:
		out = { "verb": "Send a bottle", "icon": String(cfg.get("item", "eb_bottle")), "rank": 1, "kind": "bottle_send" }
	return out


func use(action: Dictionary) -> void:
	match String(action.get("kind", "")):
		"bottle_take":
			take(int(action["spot"]))
		"bottle_send":
			open_compose()


func on_entry(entry: Dictionary) -> bool:
	if not entry.has("eb_bottle"):
		return false
	var i := int(entry["eb_bottle"])
	if not _shown.has(i):
		return true
	if kit.player.position.distance_to(_spots[i]["pos"]) > float(cfg.get("reach", 40)) + 20.0:
		kit.hint(_line("away"))
		return true
	take(i)
	return true


func take(i: int) -> void:
	if _took_cycle == _cycle:
		kit.hint(_line("had"))
		return
	dir.send_world.call("bottle_take", { "spot": i })


## The writing sheet: the authored lists, a drawing, your own name, and "Send it out".
func open_compose() -> void:
	if _sheet != null and is_instance_valid(_sheet):
		return
	var s := Views.ComposeSheet.new()
	s.slots = cfg.get("slots", [])
	s.doodles = (cfg.get("doodles", []) as Array).size()
	s.doodle_names = cfg.get("doodle_names", [])
	s.sign = Net.my_name()
	var parts: Array = []
	for slot in s.slots:   # a fresh start each time, so not every message begins the same
		parts.append(randi() % maxi(1, (slot.get("phrases", []) as Array).size()))
	s.parts = parts
	s.send = func(p: Array, d: int) -> void: dir.send_world.call("bottle_send", { "parts": p, "doodle": d })
	_sheet = s
	s.closed.connect(func() -> void: _sheet = null)
	if kit.host != null and kit.host.has_method("open_sheet"):
		kit.host.open_sheet(s)


func _close_sheet() -> void:
	if _sheet != null and is_instance_valid(_sheet):
		_sheet.close()
	_sheet = null


## The hook's events (`w:` stripped). True when it was one of ours.
func on_event(event: String, p: Dictionary) -> bool:
	match event:
		"bottle_found":
			_found(p)
		"bottle_refused":
			_refused(p)
		"bottle_sent":
			_sent(p)
		"bottle_news":
			var names: Array = p.get("names", [])
			if not names.is_empty():
				var who := ", ".join(names.slice(0, mini(3, names.size())))
				dir.say_later(_line("news_one" if names.size() == 1 else "news_many") % who, 2.0)
		_:
			return false
	return true


func _found(p: Dictionary) -> void:
	var i := int(p.get("spot", -1))
	_took_cycle = _cycle
	_took_spot = i
	_shown.erase(i)
	if i >= 0 and i < _entries.size():
		_entries[i]["_taken"] = true
		kit.invalidate_nearest()
	if view != null:
		var lying: Array = []
		for k in _shown:
			lying.append(_spots[k]["pos"])
		view.lying = lying
		view.queue_redraw()
	var at: Vector2 = _spots[i]["pos"] if i >= 0 and i < _spots.size() else kit.player.position
	var kept := bool(p.get("kept", false))
	var msg: Variant = p.get("message", null)
	if msg is Dictionary:
		var m: Dictionary = msg
		var lists: Array = []
		for s in cfg.get("slots", []):
			lists.append(s.get("phrases", []))
		var after := ""
		if int(p.get("coins", 0)) > 0:
			kit.wallet(int(p.get("balance", 0)))
			after = _line("coins") % int(p.get("coins", 0))
		elif not kept:
			after = _line("full")
		kit.hint(_line("message"))
		var s := Views.NoteSheet.new()
		s.words = EbbAlmanac.bottle_words(m.get("parts", []), lists)
		s.doodle = int(m.get("doodle", 0))
		s.sign = String(m.get("name", ""))
		s.after = after
		_note_sheet = s
		s.closed.connect(func() -> void: _note_sheet = null)
		if kit.host != null and kit.host.has_method("open_sheet"):
			kit.host.open_sheet(s)
		if kit.companion != null and kit.companion.is_met():
			kit.companion.issue_command("visit", kit.player.position + Vector2(12, 4))
			dir.say_later(_line("companion"), 3.5)
	else:
		kit.hint(_line("empty"))
		if kit.companion != null:
			kit.companion.notify_interaction(at, "eb_bottle", ["salt", "glass"])
		if kept and not _said.has("first_empty"):
			_said["first_empty"] = true
			dir.say_later(_line("first_empty"), 3.5)


func _refused(p: Dictionary) -> void:
	var r := String(p.get("reason", ""))
	if p.has("spot"):   # a pick-up
		if r == "had":
			_took_cycle = _cycle
		if r in ["away", "covered", "had", "full"]:
			kit.hint(_line(r))
		return
	if _sheet != null and is_instance_valid(_sheet):
		_sheet.unbusy()
	if r in ["flood", "edge", "none", "today", "at_sea"]:
		kit.hint(_line(r))


func _sent(p: Dictionary) -> void:
	var at_list: Array = p.get("at", []) if p.get("at", null) is Array else []
	var at: Vector2 = WorldData.to_vec2(at_list) if at_list.size() == 2 else kit.player.position
	var mine := String(p.get("by", "")) != "" and String(p.get("by", "")) == Net.local_id()
	if mine:
		at = kit.player.position
	var path := _drift_path(at + Vector2(0, -10))
	if view != null:
		view.launch(path)
	if mine:
		_close_sheet()
		kit.hint(_line("sent"))
		if kit.companion != null and kit.companion.is_met():
			var away := path[mini(path.size() - 1, 10)] - at
			kit.companion.point_at(at + (away.normalized() if away.length() > 1.0 else _seaward(at)) * 80.0, 1.0)
			dir.point_for(4.0)
			dir.say_later(_line("sent_companion"), 3.0)
	elif String(p.get("name", "")) != "" and kit.player.position.distance_to(at) < 500.0:
		kit.hint(_line("friend") % String(p.get("name", "")))


## The way the ebb carries a bottle set down at `at`: down the seabed, step by step, so it follows the creeks and
## channels out instead of crossing dry sand (worked out once, when it is sent). It stops where the bed stops falling.
func _drift_path(at: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array([at])
	var f: TideField = dir.field()
	if f == null or f.is_empty():
		path.append(at + Vector2.UP * 300.0)
		return path
	var p := at
	var heading := _seaward(at)
	for _i in 40:
		var gx := f.elev_at(p + Vector2(12, 0)) - f.elev_at(p - Vector2(12, 0))
		var gy := f.elev_at(p + Vector2(0, 12)) - f.elev_at(p - Vector2(0, 12))
		var g := -Vector2(gx, gy)
		if g.length() < 0.00002:
			break
		heading = (heading * 0.5 + g.normalized()).normalized()   # a little momentum, so it doesn't zig-zag
		var nxt := p + heading * 8.0
		if f.elev_at(nxt) >= f.elev_at(p):
			break
		p = nxt
		path.append(p)
	return path


## Which way the ebb carries a bottle from `at`: down the seabed's slope, toward the open sea.
func _seaward(at: Vector2) -> Vector2:
	var f: TideField = dir.field()
	if f == null or f.is_empty():
		return Vector2.UP
	var gx := f.elev_at(at + Vector2(24, 0)) - f.elev_at(at - Vector2(24, 0))
	var gy := f.elev_at(at + Vector2(0, 24)) - f.elev_at(at - Vector2(0, 24))
	var g := -Vector2(gx, gy)
	return g.normalized() if g.length() > 0.0001 else Vector2.UP
