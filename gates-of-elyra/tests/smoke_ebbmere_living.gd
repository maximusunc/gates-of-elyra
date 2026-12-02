extends SceneTree
## Headless smoke test for EBBMERE's "living on the flats" (docs/worlds/ebbmere.md). Loads the real World scene from
## the fixture and checks every piece is up:
##   * the world kit's pieces, from the spec: the driftwood fire and its logs, the shell chime, the waymark lanterns
##     of the Lamplighters' Way, the dune bed taking things from the flats as seed, the things lying about (cockles,
##     sea pinks, samphire), the strand bottle and the sea-glass;
##   * Ebbmere's own director (mechanics/worlds/ebbmere.gd): sit on the lamplighters' bench and your evening comes
##     down and the view drifts out, get up and it eases home; a sea-sparkle day lays a trail that only walkers on
##     wet sand feed; the bottle's daily note is read out a moment after the find is paid.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_ebbmere_living.gd

const EBBMERE_ID := "14141414-1414-1414-1414-141414141414"
const FIXTURE := "res://tests/world_fixtures/ebbmere.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(EBBMERE_ID, _spec)
		router.current_world = EBBMERE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", EBBMERE_ID)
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
			_bench_checks()
		3:
			_sparkle_checks()
		4:
			_note_checks()
			return _finish()
	return false


func _ebb():
	for d in _world._kit_dirs:
		if d.has_method("on_bench"):
			return d
	return null


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


func _kit_checks() -> void:
	_check(_ebb() != null and _daily() != null, "Ebbmere's own director and the kit's daily finds are both there")
	var keys: Array = (_spec["items"] as Array).map(func(i: Dictionary) -> String: return String(i["key"]))
	_check(keys == ["eb_cockle", "eb_sea_pink", "eb_samphire", "eb_sea_glass"], "the flats' own things: %s" % [keys])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1080 and int(i["id"]) <= 1099
	_check(ids_ok, "in Ebbmere's own item range")
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == (_spec["pickups"] as Array).size() and picks.size() >= 25, "cockles, sea pinks and samphire lie about (%d)" % picks.size())
	var fv: FireView = _world._hangout_dir.fire_view()
	_check(fv != null, "the driftwood fire burns near the landing")
	var logs := 0
	for s in _spec["seats"]:
		if String(s["id"]).begins_with("eb_fire_log_"):
			logs += 1
	_check(logs == 6, "three logs round it, two places on each")
	_check(_world._hangout_dir.chimes_view() != null, "the shell chime hangs beside it")
	var ld = _world._lamp_dir
	_check(ld.active() and ld.lamp_round().size() >= 10, "the Lamplighters' Way: a waymark lantern every so often (%d)" % ld.lamp_round().size())
	var lamps: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("lamp"))
	_check(lamps.size() > 0 and String(lamps[0]["label"]) == "a waymark lantern", "each one is a waymark lantern to touch")
	_check(_world._garden_dir._seed_keys == ["eb_sea_pink", "eb_samphire", "eb_cockle"], "the dune bed takes things from the flats as seed")
	var bed: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("garden_spot"))
	_check(bed.size() == 9, "nine spots in the dune bed (%d)" % bed.size())
	var finds: Array = _spec["hangout"]["daily_finds"]
	var fk: Array = finds.map(func(f: Dictionary) -> String: return String(f["key"]))
	_check(fk.has("eb_bottle") and fk.has("eb_glass"), "the strand bottle and the sea-glass are today's finds")
	for f in finds:
		var c := int(f.get("coins", 0))
		_check(c >= 2 and c <= 5, "%s pays a few coins (%d)" % [f["key"], c])


func _bench_checks() -> void:
	var eb = _ebb()
	_check(not eb.on_bench() and eb.evening() == 0.0, "away from the bench it is an ordinary afternoon")
	eb._night.lie_for = 0.2
	eb._night.fade_in = 0.5
	eb._night.linger = 0.3
	eb._night.fade_out = 0.4
	var i: int = PlayerView.seats.index_of("eb_watch_a")
	_check(i >= 0, "the lamplighters' bench is a seat")
	_world._seat_dir.sit_on(i)
	_check(eb.on_bench(), "sat on it")
	for _k in 40:
		eb.update(0.05)
	_check(eb.evening() > 0.99, "the evening comes down (%.2f)" % eb.evening())
	_check(eb.view() > 0.5, "and the view drifts out over the water (%.2f)" % eb.view())
	var cam = _world._camera
	_check(cam is CameraRig, "the camera is the rig")
	_world._player.stand_up()
	_check(not eb.on_bench(), "up again")
	for _k in 200:
		eb.update(0.05)
	_check(eb.evening() == 0.0 and eb.view() == 0.0, "the evening lifts and the view comes home (%.2f, %.2f)" % [eb.evening(), eb.view()])


func _sparkle_checks() -> void:
	var eb = _ebb()
	eb.set_sparkle(true)
	_check(eb.sparkle_trail() != null and eb.sparkle_trail().get_parent() == _world._world_art, "a sea-sparkle day lays a glowing trail on the flats")
	var td = _world._secret_dir.tide_director()
	var period := 360000
	var now: int = _net.server_unix_ms()
	td.debug_set_time_ms(now - (now % period) + period / 2)
	td.update(0.05)
	# find somewhere wet and somewhere dry
	var wet := Vector2.INF
	var dry := WorldData.to_vec2(_spec["player_spawn"])
	for x in range(-1200, 1600, 40):
		for y in range(-900, 900, 24):
			var p := Vector2(x, y)
			if wet == Vector2.INF and not td.field().is_deep(p) and td.field().elev_at(p + Vector2(0, 8)) <= td.level():
				wet = p
	_check(wet != Vector2.INF, "at low water there is wet sand to walk on")
	_world._player.position = dry
	_world._companion.position = dry + Vector2(20, 0)
	var walkers: Array = eb._wet_walkers()
	_check(not walkers.has(_world._player), "on the dry dunes you leave no glowing prints")
	if wet != Vector2.INF:
		_world._player.position = wet
		walkers = eb._wet_walkers()
		_check(walkers.has(_world._player) and not walkers.has(_world._companion), "on the wet sand you do, and your companion up on the dry doesn't")
	eb.set_sparkle(false)
	_check(eb.sparkle_trail() == null, "an ordinary day has none")


func _note_checks() -> void:
	var eb = _ebb()
	var note: String = eb.todays_note()
	_check(note != "" and (_spec["ebbmere"]["notes"]["lines"] as Array).has(note), "there is a note in today's bottle")
	_net._dispatch("daily_find_ok", { "key": "eb_glass", "spot": 0, "coins": 2, "item": "eb_sea_glass", "count": 1, "balance": 10 })
	_check(eb._note_in < 0.0, "the sea-glass has no note")
	_net._dispatch("daily_find_ok", { "key": "eb_bottle", "spot": 0, "coins": 3, "item": "", "count": 0, "balance": 13 })
	_check(eb._note_in > 0.0 and eb._note.contains(note), "the bottle's find is paid, and its note is read a moment later")
	for _k in 100:
		eb.update(0.05)
	_check(eb._note_in < 0.0, "...and it has been")


func _finish() -> bool:
	if _fails == 0:
		print("ALL EBBMERE LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("EBBMERE LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
