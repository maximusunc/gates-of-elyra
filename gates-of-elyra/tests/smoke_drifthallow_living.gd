extends SceneTree
## Headless smoke test for LIVING IN DRIFTHALLOW (docs/worlds/drifthallow.md). Loads the real World scene from the
## fixture and checks each piece:
##   * the world's own director, found by its name; the five items and their pictures; no kit fire, chimes or bed;
##   * last night's tracks: today's line has its prints at the start; a cat only snuffles; a fox leads you along it,
##     laying prints in the creature's colour; what it left shows at the end, Use says "Take", the find is sent, and
##     the server's yes hides it;
##   * the Lying Field: five places to lie; lying presses an angel, getting up leaves your companion's shape too;
##   * shapes in the snow: a fox listens and dives, leaving a dive hole;
##   * Glasswater: the ice sings at the clock's moment (a crack runs across, your companion listens); a clear-ice day
##     shows the black ice near the lake;
##   * looking back: after a long walk and a stop the view drifts out over your line, and comes home when you move;
##   * the hare's secret (smoke_drifthallow covers it) is untouched.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_drifthallow_living.gd

const ID := "99999999-9999-9999-9999-999999999999"
const FIXTURE := "res://tests/world_fixtures/drifthallow.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(ID, _spec)
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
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
			_director_checks()
			_track_checks()
		2:
			_angel_start()
		30:
			_angel_checks()
		31:
			_play_checks()
			_ice_checks()
		32:
			_look_checks()
			return _finish()
	return false


func _own():
	for d in _world._kit_dirs:
		if d.has_method("today_trail"):
			return d
	return null


func _seat(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	return -1


func _director_checks() -> void:
	var own = _own()
	_check(own != null and (own.get_script() as Script).resource_path.ends_with("mechanics/worlds/drifthallow.gd"), "the world's own director is found by its name")
	var ok := true
	for k in ["dh_owl_feather", "dh_pinecone", "dh_hare_tuft", "dh_birch_curl", "dh_rosehips"]:
		ok = ok and ItemIcon.item_texture(k) != null
	_check(ok, "the five items have their pictures")
	_check(not _spec.has("hangout"), "no fire, chimes, lamps, bed or daily find here")
	var n := 0
	for k in 5:
		var i := _seat("dh_angel_%d" % k)
		if i >= 0 and String(PlayerView.seats.seat(i)["pose"]) == "lie":
			n += 1
	_check(n == 5, "five places to lie back in the Lying Field (%d)" % n)


func _track_checks() -> void:
	var own = _own()
	own.set_trail(2)   # the owl's
	own.send_find = func(i: int) -> void: _sent.append(i)
	var trails: Array = _spec["dh_life"]["tracks"]["trails"]
	var t: Dictionary = trails[2]
	var start := WorldData.to_vec2(t["start"])
	var pts: Array = []
	for p in t["trail"]:
		pts.append(WorldData.to_vec2(p))
	_check(own.today_trail() == 2 and not own.sign_entry()["_taken"] and (own.sign_entry()["pos"] as Vector2) == start, "today's line has fresh prints where it starts")
	_check(own.end_entry()["_taken"], "what it left isn't there to find yet")
	var comp: CompanionView = _world._companion
	var player = _world._player
	comp.instruct_form("cat")
	comp.position = start + Vector2(20, 0)
	player.position = start + Vector2(0, 40)
	for _i in 40:
		own.update(0.1)
	_check(own.trail_guide().phase == TrailGuide.Phase.IDLE and own.trail_guide().next_index == 0, "a cat by the prints only snuffles about")
	comp.instruct_form("fox")
	comp.position = start + Vector2(20, 0)
	player.position = start + Vector2(0, 40)
	var guard := 0
	while not own.trail_guide().is_done() and guard < 600:
		guard += 1
		own.update(0.1)
		var g: TrailGuide = own.trail_guide()
		if g.phase == TrailGuide.Phase.LEAD and g.next_index < pts.size():
			comp.position = pts[g.next_index]
			player.position = comp.position - Vector2(30, 0)
		comp.postpone_form_drift(30.0)
	_check(own.trail_guide().is_done(), "a fox led us along the owl's line (%d steps)" % guard)
	var printer: GlowTrail = _world._world_art.get_node_or_null("DhNightPrints")
	_check(printer != null and printer._prints.size() >= 3, "laying prints as it went (%d)" % (printer._prints.size() if printer != null else 0))
	_check(not own.end_entry()["_taken"], "at the end, what the owl left shows")
	player.position = pts.back()
	_check(String(own.place_action().get("verb", "")) == "Take", "Use says Take")
	own.place_use()
	_check(_sent == [2], "the find is asked of the server (%s)" % [_sent])
	_net.emit_signal("world_event", "track_find_ok", { "trail": 2, "coins": 3, "item": "dh_owl_feather", "count": 1, "balance": 10 })
	_check(own.end_entry()["_taken"], "the server's yes: it's yours, and gone from the snow")
	comp.instruct_form("cat")


func _angel_start() -> void:
	var i := _seat("dh_angel_1")
	var s: Dictionary = PlayerView.seats.seat(i)
	_world._player.position = s["at"]
	_world._companion.position = (s["at"] as Vector2) + Vector2(18, 6)
	_world._seat_dir.sit_on(i)


func _angel_checks() -> void:
	var own = _own()
	_check(_world._player.is_sitting(), "lying back in the Lying Field")
	for _k in 12:
		own.step(0.25)
	_check(own.marks().count("angel") == 1, "an angel is pressed into the snow (%d)" % own.marks().count("angel"))
	_world._player.stand_up()
	own.step(0.25)
	_check(own.marks().count("angel") == 1 and own.marks().count("curl") + own.marks().count("wings") == 1, "getting up: the angel stays, and your companion's shape beside it")
	own.marks().age_all(1000.0)
	_check(own.marks().count() == 0, "and in time the snow fills them all back in")


func _play_checks() -> void:
	var own = _own()
	var comp: CompanionView = _world._companion
	comp.instruct_form("fox")
	_world._player.position = Vector2(-300, 800)
	comp.position = Vector2(-280, 800)
	own.play_now("dive")
	_check(String(own.play_state().get("phase", "")) == "listen", "a fox stops and listens to the snow")
	for _k in 20:
		own.update(0.1)
		var spot: Vector2 = own.play_state().get("spot", comp.position)
		if String(own.play_state().get("phase", "")) == "go":
			comp.position = spot
	_check(own.play_state().is_empty() and own.marks().count("dive") == 1, "then dives in nose first, leaving a hole")


func _ice_checks() -> void:
	var own = _own()
	var sing: Dictionary = _spec["dh_life"]["ice"]["sing"]
	var now: int = 1_800_000_000_000
	var s := DhSnow.ice_song(now, sing)
	_world._player.position = Vector2(-100, 520)
	own.sing_at(int(s["start_ms"]) + 1500)
	var c = own.crack()
	_check(c != null and c.visible, "the ice sings at the clock's moment, and a crack runs across")
	_check(_world._companion._listen_t > 0.0, "your companion's ears go up")
	own.set_clear_ice(1)
	own.step(0.25)
	_check(own.clear_ice() and own.clear_view() != null and own.clear_view().visible, "a clear-ice day: Glasswater is black and clear near it")
	_world._player.position = Vector2(1200, -1000)
	own.step(0.25)
	_check(not own.clear_view().visible, "and costs nothing far from the lake")
	own.set_clear_ice(0)


func _look_checks() -> void:
	var own = _own()
	var p = _world._player
	var comp: CompanionView = _world._companion
	own.reset_look()
	for k in 80:
		p.position = Vector2(-1000 + k * 14.0, 600 + sin(k * 0.2) * 30.0)
		comp.position = p.position + Vector2(-20, 10)
		own.step(0.25)
	_check(not own.is_looking_back(), "not while walking")
	for k in 20:
		own.step(0.25)
	_check(own.is_looking_back(), "a long walk and a stop: you look back")
	for k in 30:
		own.update(0.1)
	_check(own.look_level() > 0.9, "the view drifts out over your line (%.2f)" % own.look_level())
	p.position += Vector2(10, 0)
	own.step(0.25)
	_check(not own.is_looking_back(), "a step and it's over")
	for k in 40:
		own.update(0.1)
	_check(own.look_level() == 0.0, "the view comes home")


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		print("  FAIL  ", label)
		_fails += 1


func _finish() -> bool:
	if _fails == 0:
		print("ALL DRIFTHALLOW LIVING CHECKS PASSED")
	else:
		print("DRIFTHALLOW LIVING: %d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
