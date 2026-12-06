extends SceneTree
## Headless smoke test for OHMSTEAD's "living in the machine" (docs/worlds/ohmstead.md). Loads the real World scene from
## the fixture and checks every piece through the world's own director (mechanics/worlds/ohmstead.gd), with its server
## hook's events fed in through Net._dispatch as the channel would:
##   * none of the world kit's furniture (no fire, chimes, lamps, garden, pickups or daily finds);
##   * in circuit: you and your companion on one bright line are linked; stand still on a line and it comes to join
##     you; four on the corners of a square close a loop;
##   * the Lines Out: a line per world in the catalog, an examine line each, Use by a plug sends a spark, a sent spark
##     brightens its line, and with no sparks it says where they come from;
##   * the Draft: Use goes round the pen; walking with it down lights cells (sent and drawn); a friend's cell shows; a
##     kept picture's cells go out and the thanks is asked for; stepping off lifts the pen;
##   * the clock breathes: on the shared clock, a ring runs out over the grid;
##   * the secret's board is still there and the runners still run.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_ohmstead_living.gd

const OHMSTEAD_ID := "16161616-1616-1616-1616-161616161616"
const FIXTURE := "res://tests/world_fixtures/ohmstead.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _wait := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []
var _asked := 0
var _join_by := -1


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(OHMSTEAD_ID, _spec)
		router.current_world = OHMSTEAD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", OHMSTEAD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			var oh = _oh()
			_check(oh != null, "Ohmstead's own director is there")
			if oh == null:
				return _finish()
			oh.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
			oh.ask_worlds = func(_n: int) -> void: _asked += 1
			_kit_checks()
			_current_a()
			_wait = 4
		2:
			_current_b()
			_join_start()
		3:
			# wait (up to ~15 s) for your companion to come and stand on your line
			if not _companion_linked() and _frames < _join_deadline():
				_tick(1)
				_step -= 1
				return false
			_check(_companion_linked(), "stand still on a line: your companion comes and stands on it with you")
		4:
			_lines_checks()
		5:
			_draft_checks()
			_wait = 3
		6:
			_draft_checks_b()
			_breath_checks()
			return _finish()
	return false


func _oh():
	for d in _world._kit_dirs:
		if d.has_method("lit") and d.has_method("slots"):
			return d
	return null


func _join_deadline() -> int:
	if _join_by < 0:
		_join_by = _frames + 900
	return _join_by


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		print("  FAIL  ", label)
		_fails += 1


func _finish() -> bool:
	print("smoke_ohmstead_living: %d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)
	return true


func _sent_of(event: String) -> Array:
	var out: Array = []
	for s in _sent:
		if s[0] == event:
			out.append(s[1])
	return out


func _tick(n := 2) -> void:
	for i in n:
		_oh().update(0.16)


func _place(p: Vector2) -> void:
	var pl: Node2D = _world._player
	pl.position = p
	pl.velocity = Vector2.ZERO


func _kit_checks() -> void:
	for k in ["hangout", "pickups"]:
		_check(not _spec.has(k), "no %s in the spec" % k)
	_check(_world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup") or x.has("lamp") or x.has("garden_spot")).is_empty(),
		"nothing of the world kit's furniture to examine")
	var oh = _oh()
	_check(oh.current_view() != null and oh.lines_view() != null and oh.draft_view() != null, "the current, the Lines Out and the Draft are drawn")
	_check(_world._circuit_dir.board("sector").size() > 0, "the dark sector's board is still there")
	_check(_world._world_art.get_node_or_null("GridRunners") != null, "the runners still run")


func _current_a() -> void:
	var oh = _oh()
	# you and your companion on one horizontal bright line (y = 640), a little apart
	_place(Vector2(-1000, 640 - 6))
	_world._companion.position = Vector2(-900, 640 - 6)
	_tick()
	var linked := false
	for l in oh.links():
		if (int(l["a"]) == 0 and int(l["b"]) == 1) or (int(l["a"]) == 1 and int(l["b"]) == 0):
			linked = true
	_check(linked, "you and your companion on one bright line are in circuit")
	_check(oh.current_view().links.size() >= 1, "...and the current is drawn between you")


func _current_b() -> void:
	var oh = _oh()
	_world._companion.position = Vector2(-950, 700)
	_tick()
	_check(oh.links().is_empty(), "off the line: no current")
	# four corners: the loop, worked out by the pure rule from drawn positions
	var pts := [Vector2(-1024, 512), Vector2(-768, 512), Vector2(-1024, 768), Vector2(-768, 768)]
	_check(OhMachine.loops(pts, 128.0, 9.0, 768.0).size() == 1, "four on the corners of a square close a loop")


func _join_start() -> void:
	_world._companion.position = Vector2(-1050, 760)
	_place(Vector2(-1000, 640 - 6))
	for i in 20:
		_tick(1)


func _companion_linked() -> bool:
	for l in _oh().links():
		if (int(l["a"]) == 0 and int(l["b"]) == 1) or (int(l["a"]) == 1 and int(l["b"]) == 0):
			return true
	return false


func _lines_checks() -> void:
	var oh = _oh()
	var worlds := [
		{ "slug": "dozewood", "name": "Dozewood", "accent": [0.78, 0.74, 1.0], "players": 3 },
		{ "slug": "ebbmere", "name": "Ebbmere", "accent": [0.86, 0.9, 0.88], "players": 0 },
		{ "slug": "glintwold", "name": "Glintwold", "accent": [0.84, 0.86, 0.46], "players": 1 },
	]
	oh.set_slots(worlds)
	_check(oh.slots().size() == 3, "a line for every world in the catalog")
	var entries: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("oh_line"))
	_check(entries.size() == 3 and String(entries[0]["label"]) == "the line to Dozewood", "each line's plug can be examined")
	var lv = oh.lines_view()
	_place(lv.plug(0) + Vector2(-4, -6))
	_tick()
	_check(oh.place_action().get("verb", "") == "Send a spark", "at a plug, Use says Send a spark")
	_sent.clear()
	oh.place_use()
	var sent := _sent_of("send_spark")
	_check(sent.size() == 1 and String(sent[0]["slug"]) == "dozewood", "...and sends one down that line")
	_net._dispatch("w:spark_sent", { "slug": "dozewood", "name": "Me", "by": "me",
		"lines": [{ "slug": "dozewood", "sparks": 2, "names": ["Me", "Mossy Wren"], "left_ms": 1800000 }] })
	_check(float(lv.bright.get("dozewood", 0.0)) > 0.4, "a line with sparks in it burns bright")
	_check(oh.on_entry(entries[0]), "examining a plug reads its line")
	_check(oh._line_lore(0).contains("3 there now") and oh._line_lore(0).contains("Me and Mossy Wren"), "its lore: who is there now, and who kept it bright")
	_check(oh._line_lore(1).contains("Nobody there"), "an empty world's line")
	_place(lv.plug(2) + Vector2(60, 0))
	_tick()
	_check(oh.place_action().get("verb", "") != "Send a spark", "away from the plugs, no spark to send")


func _draft_checks() -> void:
	var oh = _oh()
	var d: Dictionary = _spec["ohmstead"]["draft"]
	var o := WorldData.to_vec2(d["origin"])
	var cell := float(d["cell"])
	var at := func(c: int, r: int) -> Vector2: return o + Vector2(c + 0.5, r + 0.5) * cell - Vector2(0, 6)
	_place(at.call(2, 3))
	_tick()
	_check(oh.place_action().get("verb", "") == "Draw", "on the Draft, Use says Draw")
	_sent.clear()
	oh.place_use()
	_check(oh.pen() == "draw", "...and the pen goes down")
	var px := _sent_of("px")
	_check(px.size() == 1 and int(px[0]["c"]) == 2 and int(px[0]["r"]) == 3 and bool(px[0]["on"]), "the cell underfoot takes your light (sent)")
	_place(at.call(3, 3))
	oh.update(0.01)
	_place(at.call(4, 3))
	oh.update(0.01)
	_check(_sent_of("px").size() == 3, "walking on: each new cell is lit")
	var grid: GridGround = _world._world_art.grid_ground()
	_check(grid.draft_lit(2, 3) and grid.draft_lit(4, 3), "...and drawn on the floor")
	_net._dispatch("w:px", { "c": 9, "r": 6, "on": true, "by": "friend" })
	_check(grid.draft_lit(9, 6), "a friend's cell shows too")
	_tick()
	_check(oh.place_action().get("verb", "") == "Rub out", "Use again: Rub out")
	oh.place_use()
	_place(at.call(3, 3))
	oh.update(0.01)
	_check(not grid.draft_lit(3, 3) and bool(_sent_of("px")[-1]["on"]) == false, "rubbing out puts a cell out")
	_sent.clear()
	_net._dispatch("w:kept", { "pic": "heart", "name": "a heart", "at": [1, 1], "cells": [[2, 3], [4, 3]], "by": ["me", "friend"],
		"names": ["Me", "Mossy Wren"] })
	_check(not grid.draft_lit(2, 3) and not grid.draft_lit(4, 3) and grid.draft_lit(9, 6), "a kept picture's cells go out, the rest stay")
	_check(_sent_of("draft_claim").size() == 1, "...and you drew it: the thanks is asked for")
	_check(oh.draft_view().lifting(), "the picture lifts off the floor")


func _draft_checks_b() -> void:
	var oh = _oh()
	_place(Vector2(0, 600))
	_tick()
	_check(oh.pen() == "", "step off the Draft and the pen lifts")
	_net._dispatch("w:draft_paid", { "coins": 3, "balance": 40 })


func _breath_checks() -> void:
	var oh = _oh()
	var b: Dictionary = _spec["ohmstead"]["breath"]
	var period := int(float(b["period_s"]) * 1000.0)
	var t: int = _net.server_unix_ms()
	var start := t - posmod(t, period) + period
	oh.debug_set_time_ms(start + int((float(b["rise_s"]) + 2.0) * 1000.0))
	oh.update(0.016)
	_check(oh.breath_out(), "the clock breathes: its ring is out over the grid")
	oh.debug_set_time_ms(start + period / 2)
	oh.update(0.016)
	_check(not oh.breath_out(), "...and between breaths it isn't")
