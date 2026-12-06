extends SceneTree
## Headless smoke test for GLINTWOLD's "living in the turning light" (docs/worlds/glintwold.md). Loads the real World
## scene from the fixture and checks every piece through the world's own director (mechanics/worlds/glintwold.gd):
##   * the world's own things: its items in its own range, rough shards lying about, benches you can sit on;
##   * THE CUTTER'S STONE: its dial shows the light's quarter; with a rough shard Use says "Hold up", moving lets it go,
##     holding still asks the light to cut it, and the server's word names the glint;
##   * THE SETTINGS: with a glint by a free setting Use says "Set", the rim is asked, a set glint shows in its socket and
##     throws a ray, examining it names who set it, every setting full is the full rose, and a glint dulls away;
##   * THE STONE'S TWO PLACES: once the offcut is home the Unfinished answers to today's pair, and closing it there asks
##     for the sliver;
##   * THE SINGING SPIRES: a face the light glances off toward you rings (and only on the light coming round to it);
##   * and what the director costs a frame.
## The secret's own test is smoke_glintwold.gd (untouched).
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_glintwold_living.gd

const GLINTWOLD_ID := "17171717-1717-1717-1717-171717171717"
const FIXTURE := "res://tests/world_fixtures/glintwold.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []
var _finds: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(GLINTWOLD_ID, _spec)
		router.current_world = GLINTWOLD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", GLINTWOLD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_kit_checks()
		2:
			_cutter_checks()
		3:
			_settings_checks()
		4:
			_marks_checks()
		5:
			_spire_checks()
		6:
			_cost_checks()
			return _finish()
	return false


func _gw():
	for d in _world._kit_dirs:
		if d.has_method("light_quarter"):
			return d
	return null


func _kit_checks() -> void:
	var gw = _gw()
	_check(gw != null, "Glintwold's own director is there")
	gw.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	gw.send_find = func(k: String, s: int) -> void: _finds.append([k, s])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1120 and int(i["id"]) <= 1139
	_check(ids_ok and (_spec["items"] as Array).size() == 5, "five things of its own, in its own item range")
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == (_spec["pickups"] as Array).size() and picks.size() >= 20, "rough shards lie about (%d)" % picks.size())
	var seats: SeatLogic = _world._seat_dir._seats if _world._seat_dir != null else null
	_check(seats != null and seats.size() == (_spec["seats"] as Array).size() and seats.index_of("tines_bench_a") >= 0,
		"the benches can be sat on, the one among the spires too")
	_check(_world._scenery.get_node_or_null("GwDial") != null, "the cutter's stone has its dial")
	_check(_world._world_art.get_node_or_null("GwBeams") != null, "the rim's rays are laid on the ground")


func _cutter_checks() -> void:
	var gw = _gw()
	_tick(gw, 0.3)
	var fg: FacetGround = _world._world_art.facet_ground()
	_check(gw.light_quarter() == GwAlmanac.quarter(fg.light_angle()), "the dial shows the quarter the ground is lit from (%d)" % gw.light_quarter())
	var cutter := _entry("gw_cutter")
	var at: Vector2 = cutter["pos"]
	_world._player.position = at + Vector2(0, 26)
	_tick(gw, 0.3)
	_check(gw.place_action().is_empty(), "by the cutter's stone with nothing to cut, Use says nothing")
	_net._dispatch("inventory", { "items": [{ "key": "gw_rough", "quantity": 2, "item_def_id": 1120 }] })
	_tick(gw, 0.3)
	_check(String(gw.place_action().get("verb", "")) == "Hold up", "with a rough shard: Use says Hold up")
	_check(String(cutter.get("prompt", "")) != "", "and the stone's bubble offers it too")
	gw.place_use()
	_check(gw.holding(), "you hold the shard up")
	_world._player.velocity = Vector2(60, 0)
	gw.update(0.05)
	_check(not gw.holding() and _sent.is_empty(), "walking off lets it go, no harm done")
	_world._player.velocity = Vector2.ZERO
	gw.place_use()
	_tick(gw, 2.0)
	_check(_sent.size() == 1 and _sent[0][0] == "cut", "held still, the light is asked to cut it")
	_net._dispatch("w:cut_ok", { "item": "gw_glint_rose", "quarter": 2 })
	_check(_world._hint.text.contains("rose glint"), "a rose glint: %s" % _world._hint.text)
	_sent.clear()


func _settings_checks() -> void:
	var gw = _gw()
	var spots: Array = _spec["glintwold"]["settings"]["spots"]
	var spot := WorldData.to_vec2(spots[2])
	_world._player.position = spot + Vector2(0, 20)
	_net._dispatch("inventory", { "items": [{ "key": "gw_glint_gold", "quantity": 1, "item_def_id": 1121 }] })
	_tick(gw, 0.3)
	var pa: Dictionary = gw.place_action()
	_check(String(pa.get("verb", "")) == "Set" and String(pa.get("icon", "")) == "gw_glint_gold", "by a free setting with a glint: Use says Set")
	gw.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "set" and int(_sent[0][1]["setting"]) == 2 and _sent[0][1]["item"] == "gw_glint_gold",
		"the rim is asked to hold it: %s" % [_sent])
	_net._dispatch("w:glint_set", { "setting": 2, "color": "gold", "by": "me", "name": "Mossy Kettle", "left_ms": 1200000, "life_ms": 1200000 })
	_check(gw.set_count() == 1 and _world._scenery.get_node("GwSetGlint2").visible, "it sits in its socket")
	_check(_world._hint.text.contains("gold glint"), "a word: %s" % _world._hint.text)
	var beams = _world._world_art.get_node("GwBeams")
	_check(beams.rays().size() == 1, "and throws a ray at the stone")
	var e := _entry("gw_setting_2")
	_check(String(e.get("lore", "")).contains("Mossy Kettle"), "examining it names who set it")
	_check(gw.place_action().is_empty(), "a full setting takes no more")
	# the glow follows the light round
	var hs := WorldData.to_vec2(_spec["heartstone"]["position"])
	var behind := (spot - hs).angle()
	gw._angle = behind
	gw._update_settings(0.0)
	var a_behind := float(beams.rays()[0]["a"])
	gw._angle = behind + PI
	gw._update_settings(0.0)
	var a_front := float(beams.rays()[0]["a"])
	_check(a_behind > 0.95 and a_front < 0.3, "it blazes when the light is behind it (%.2f), not opposite (%.2f)" % [a_behind, a_front])
	# a newcomer hears what the rim holds; every setting full is the full rose
	var all: Array = []
	for i in spots.size():
		all.append({ "setting": i, "color": ["gold", "teal", "rose", "violet"][i % 4], "by": "f%d" % i, "name": "", "left_ms": 900000, "life_ms": 1200000 })
	_net._dispatch("w:settings", { "set": all })
	_tick(gw, 0.3)
	var full := true
	for r in beams.rays():
		full = full and float(r["a"]) > 0.95
	_check(gw.set_count() == spots.size() and full, "every setting full: every ray burns at once")
	_check(_world._hint.text.contains("Every setting"), "the full rose: %s" % _world._hint.text)
	# a glint near the end of its life dulls away
	_net._dispatch("w:settings", { "set": [] })
	gw._set.erase(5)
	_net._dispatch("w:glint_set", { "setting": 5, "color": "teal", "by": "f", "name": "", "left_ms": 120, "life_ms": 1200000 })
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 250:
		OS.delay_msec(20)
	_tick(gw, 0.3)
	_check(gw.set_at(5).is_empty() and not _world._scenery.get_node("GwSetGlint5").visible, "and a glint dulls away at the end of its life")
	_sent.clear()


func _marks_checks() -> void:
	var gw = _gw()
	var fd: FacetsDirector = _world._secret_dir.get_node_or_null("FacetsDirector")
	_check(fd != null, "the stone is there")
	if fd == null:
		return
	var pairs: Array = _spec["glintwold"]["marks"]["pairs"]
	var orig: Dictionary = fd.join().marks.duplicate()
	_tick(gw, 0.3)
	_check(fd.join().marks == orig, "while the offcut is still to find, the stone keeps its own two places")
	fd.set_found()
	_tick(gw, 0.3)
	var day := DayClock.day_of(_net.server_unix_ms())
	var pr: Dictionary = pairs[GwAlmanac.day_pair(day, pairs.size(), int(_spec["glintwold"]["marks"]["salt"]))]
	var marks: Dictionary = gw.marks_today()
	_check(marks["you"] == WorldData.to_vec2(pr["you"]) and marks["companion"] == WorldData.to_vec2(pr["companion"]),
		"once it's home, the stone answers to today's two places")
	_world._player.position = marks["you"]
	_world._companion.position = marks["companion"]
	var t := 0.0
	while t < float(_spec["heartstone"]["hold_s"]) + 0.4:
		fd.update(0.05)
		gw.update(0.05)
		t += 0.05
	_tick(gw, 0.3)
	_check(fd.join().done, "stood on them both and held: it closes")
	_check(_finds.size() == 1 and _finds[0][0] == "gw_sliver", "and the sliver is asked for: %s" % [_finds])
	_net._dispatch("daily_find_ok", { "key": "gw_sliver", "spot": 0, "coins": 4, "item": "gw_rough", "count": 1, "balance": 20 })
	_check(_world._hint.text.contains("sliver"), "a sliver falls: %s" % _world._hint.text)


func _spire_checks() -> void:
	var gw = _gw()
	var bench := _entry("tines_bench")
	_world._player.position = (bench["pos"] as Vector2) + Vector2(0, 14)
	_world._player.velocity = Vector2.ZERO
	gw._spire_at = Vector2.INF
	gw._update_spires(0.1)
	_check(gw.near_spires() >= 8, "among the spires (%d in reach)" % gw.near_spires())
	# pick a spire and a face the light can glance off, and stand where it would, just off the mirror angle
	var s: Dictionary = {}
	var face := -1
	for c in gw._near_spires:
		for f in (c["faces"] as Array).size():
			if (c["faces"][f] as Vector2).dot(FacetLight.direction(gw._angle)) > 0.3:
				s = c
				face = f
				break
		if face >= 0:
			break
	_check(face >= 0, "a face toward the light")
	var n: Vector2 = s["faces"][face]
	var l := FacetLight.direction(gw._angle)
	var v := (2.0 * l.dot(n) * n - l).normalized()   # the mirror of the light about the face
	var rang := [0]
	# only this spire's rings count: with the real clock's light, another spire may happen to catch your eye too
	var spire_pos: Vector2 = s["pos"]
	gw.rang.connect(func(at: Vector2) -> void:
		if at.distance_to(spire_pos) < 1.0:
			rang[0] += 1)
	for c in gw._near_spires:
		c["cd"] = 0.0
	gw._since_ring = 99.0
	# the light a little short of the mirror angle: nothing yet
	var a0: float = gw._angle
	gw._angle = a0 - 0.12
	_world._player.position = (s["pos"] as Vector2) + v * 120.0
	gw._spire_at = _world._player.position
	gw._update_spires(0.1)
	_check(rang[0] == 0, "off the mirror angle the face stays dark")
	# the light comes round to it (another face, or another spire, may have rung meanwhile: clear the rests)
	gw._near_spires = [s]
	s["cd"] = 0.0
	gw._since_ring = 99.0
	gw._angle = a0
	gw._update_spires(0.1)
	_check(rang[0] == 1, "the light comes round, the face flashes and rings")
	gw._update_spires(0.1)
	_check(rang[0] == 1, "once, not on and on")


func _cost_checks() -> void:
	var gw = _gw()
	_world._player.position = (_entry("tines_bench")["pos"] as Vector2) + Vector2(0, 14)
	var t0 := Time.get_ticks_usec()
	for _k in 600:
		gw.update(0.016)
	var tines := float(Time.get_ticks_usec() - t0) / 600.0
	var hs := WorldData.to_vec2(_spec["heartstone"]["position"])
	for i in 8:
		gw.add_set({ "setting": i, "color": "rose", "by": "f", "name": "", "left_ms": 900000, "life_ms": 1200000 })
	_world._player.position = hs + Vector2(0, 200)
	t0 = Time.get_ticks_usec()
	for _k in 600:
		gw.update(0.016)
	var heart := float(Time.get_ticks_usec() - t0) / 600.0
	print("  (the director costs %.1f us a frame among the spires, %.1f us by the full rim)" % [tines, heart])
	_check(tines < 300.0 and heart < 300.0, "cheap a frame (%.1f, %.1f us)" % [tines, heart])


func _entry(id: String) -> Dictionary:
	for e in _world._interactables:
		if String((e as Dictionary).get("id", "")) == id:
			return e
	return {}


func _tick(gw, secs: float) -> void:
	var n := int(ceil(secs / 0.05))
	for _k in n:
		gw.update(0.05)


func _finish() -> bool:
	if _fails == 0:
		print("ALL GLINTWOLD LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("GLINTWOLD LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
