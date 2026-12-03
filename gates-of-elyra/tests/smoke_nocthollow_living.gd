extends SceneTree
## Headless smoke test for LIVING IN NOCTHOLLOW (docs/worlds/nocthollow.md): the world's own director
## (mechanics/worlds/nocthollow.gd) on the real World scene, loaded from the fixture. Checks:
##   * none of Dozewood's furniture is switched on (no fire, chimes, lamps, garden, kettle, daily finds, pickups);
##     the benches are plain seats, and the secret (stillness by the Mere) is still there;
##   * the answering blooms: a touch is answered by the blooms round it, a ring at a time, said once; a friend's
##     relayed touch answers too, and where the two meet the blooms turn gold, then settle; a creature caught in an
##     answer blinks back;
##   * far lights: a friend's touch out of sight shows as a glint at the edge of the view, named by its way;
##   * starfall: at a fall, a star crosses the sky toward where it lands and lies there glowing; beside it Use says
##     Take, a claim is sent, the answer pays and says so; when its time is up it goes out;
##   * your way, remembered: stand still and the way you came lights up again;
##   * a companion brushing a bloom lights it and starts a small answer;
##   * bright nights: the lily-lights blaze, noticed once;
##   * a lanternsnail leaves a trail of shimmer.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_nocthollow_living.gd

const NOCTHOLLOW_ID := "66666666-6666-6666-6666-666666666666"
const FIXTURE := "res://tests/world_fixtures/nocthollow.json"
const PERIOD_MS := 360000

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _sent: Array = []
var _lily := -1
var _star_pos := Vector2.ZERO


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(NOCTHOLLOW_ID, WorldData.load_json(FIXTURE))
		router.current_world = NOCTHOLLOW_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", NOCTHOLLOW_ID)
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
			_own().send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
			_plain_checks()
			_answer_checks()
			_meet_checks()
			_creature_checks()
		3:
			_far_checks()
			_star_checks()
		5:
			_star_take_checks()
		7:
			_star_out_checks()
			_remember_checks()
			_brush_checks()
			_bright_checks()
		9:
			_bright_lit_checks()
			_snail_checks()
			return _finish()
	return false


func _own():
	for d in _world._kit_dirs:
		if (d.get_script() as Script).resource_path.ends_with("mechanics/worlds/nocthollow.gd"):
			return d
	return null


func _seat(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	return -1


## The ripple index of the meadow's first bloom with at least `n` blooms within `r` px, and one of them `d` px off.
func _bloom_with_neighbours(n: int, r: float) -> int:
	var rp: NhRipples = _own().ripples()
	for b in rp.size():
		var c := 0
		for j in rp.size():
			if j != b and rp.point(j).distance_to(rp.point(b)) <= r:
				c += 1
		if c >= n:
			return b
	return -1


func _quiet_blooms() -> void:
	var own = _own()
	for b in own.ripples().size():
		_world._world_art._interactables[own.bloom_render_index(b)]["flare"] = 0.0


func _plain_checks() -> void:
	var own = _own()
	_check(own != null, "the world's own director is found by its name")
	var hd = _world._hangout_dir
	_check(hd.fire() == null and hd.chimes_view() == null, "no gathering fire, no chimes")
	_check(not _world._lamp_dir.active(), "no lamps to light")
	var kit_entries: Array = _world._interactables.filter(func(x: Dictionary) -> bool:
		return x.has("garden_spot") or x.has("pickup") or x.has("kettle") or x.has("chime") or x.has("lamp") or x.has("daily_find"))
	_check(kit_entries.is_empty(), "no garden, pickups, kettle, chimes, lamps or daily finds (%d)" % kit_entries.size())
	_check(_seat("nh_landing_bench") >= 0 and _seat("nh_mere_bench") >= 0 and _seat("nh_rise_bench") >= 0 and PlayerView.seats.size() == 3,
		"three plain benches to sit on")
	var secret: Dictionary = _world._world_data.get("secret", {})
	_check(String((secret.get("reveal", {}) as Dictionary).get("type", "")) == "stillness", "the secret is still stillness by the Mere")
	_check(own.ripples() != null and own.ripples().size() == 113, "every lumen-bloom answers (%d)" % own.ripples().size())


func _answer_checks() -> void:
	var own = _own()
	var b := _bloom_with_neighbours(4, 160.0)
	_check(b >= 0, "a bloom with neighbours to answer it")
	var rp: NhRipples = own.ripples()
	_world._player.position = rp.point(b) + Vector2(0, 16)
	_quiet_blooms()
	var entry: Dictionary = {}
	for e in _world._interactables:
		if own.bloom_of(String(e.get("id", ""))) == b:
			entry = e
	_check(not entry.is_empty() and own.on_entry(entry) == false, "a touch on a bloom is answered here, and still flared and sent by the world")
	_check(rp.pending() >= 4, "the blooms round it are due to answer (%d)" % rp.pending())
	own.update(0.4)
	var lit := 0
	for j in rp.size():
		if j != b and float(_world._world_art._interactables[own.bloom_render_index(j)]["flare"]) > 0.9:
			lit += 1
	own.update(2.0)
	var lit2 := 0
	for j in rp.size():
		if j != b and float(_world._world_art._interactables[own.bloom_render_index(j)]["flare"]) > 0.5:
			lit2 += 1
	_check(lit2 >= 4 and lit2 > lit, "they answer one after another, out across the moss (%d, then %d)" % [lit, lit2])
	_check(_world._hint.text.contains("answer"), "said once: %s" % _world._hint.text)


func _meet_checks() -> void:
	var own = _own()
	var rp: NhRipples = own.ripples()
	own.update(5.0)
	# a pair of blooms 140..190 px apart, with one between them: you touch one, a friend the other
	var a := -1
	var c := -1
	for i in rp.size():
		for j in rp.size():
			var d := rp.point(i).distance_to(rp.point(j))
			if d > 140.0 and d < 190.0:
				for k in rp.size():
					if k != i and k != j and rp.point(k).distance_to(rp.point(i)) < d and rp.point(k).distance_to(rp.point(j)) < d:
						a = i
						c = j
						break
			if a >= 0:
				break
		if a >= 0:
			break
	_check(a >= 0, "two blooms with one between them")
	_world._player.position = rp.point(a) + Vector2(0, 16)
	own.answer_from(a)
	var cid := ""
	for e in _world._interactables:
		if own.bloom_of(String(e.get("id", ""))) == c:
			cid = String(e["id"])
	_net.prop_flared.emit(cid)
	for k in 10:
		own.update(0.2)
	_check(not own.gold_blooms().is_empty(), "where the two answers met, blooms turn gold (%d)" % own.gold_blooms().size())
	var ri := int(own.gold_blooms()[0]) if not own.gold_blooms().is_empty() else -1
	_check(ri >= 0 and float(_world._world_art._interactables[ri].get("warm_to", 0.0)) == 1.0, "with the bloom's gold light")
	_check(_world._hint.text.contains("gold"), "said once: %s" % _world._hint.text)
	for k in 8:
		own.update(1.0)
	_check(own.gold_blooms().is_empty() and ri >= 0 and float(_world._world_art._interactables[ri].get("warm_to", 1.0)) == 0.0,
		"then they settle back")


func _creature_checks() -> void:
	var own = _own()
	own._refresh_creatures()
	var e: Dictionary = {}
	for x in _world._interactables:
		if String(x.get("kind", "")) == "creature":
			e = x
			break
	_check(not e.is_empty(), "the planet's creatures are on the examine list")
	if e.is_empty():
		return
	var view: PalView = e["view"]
	var rp: NhRipples = own.ripples()
	var b := _bloom_with_neighbours(3, 150.0)
	var j := -1
	for k in rp.size():
		if k != b and rp.point(k).distance_to(rp.point(b)) <= 150.0:
			j = k
			break
	view.position = rp.point(j) + Vector2(10, 0)
	view._pulse = 0.0
	_world._player.position = rp.point(b)
	own.answer_from(b)
	for k in 8:
		own.update(0.25)
	_check(view._pulse > 0.0, "a creature caught in an answer blinks back (%.2f)" % view._pulse)


func _far_checks() -> void:
	var own = _own()
	_world._player.position = Vector2(0, 1150)
	var props: Array = _world._world_data["props"]
	var id := ""
	for p in props:
		if String(p["id"]) == "wood_ring":
			id = "wood_ring"
	own._far_at = -1000.0          # (the headless camera lags the teleports above, so the meeting may have glinted)
	own._said.erase("far")
	var before: int = own.glints()
	_net.prop_flared.emit(id)
	_check(own.glints() == before + 1, "a friend's touch far off shows as a glint at the edge of the view")
	_check(_world._hint.text.contains("away to the north-west"), "named by its way, once: %s" % _world._hint.text)
	_net.prop_flared.emit(id)
	_check(own.glints() == before + 1, "not a crowd of them at once")


func _star_checks() -> void:
	var own = _own()
	var now := int(_net.server_unix_ms())
	var target := (now / PERIOD_MS + 1) * PERIOD_MS + 1000
	_net._clock_offset_ms += float(target - now)
	own._star_acc = 1.0
	own.update(0.0)
	var s: Dictionary = own.star_now()
	_check(bool(s.get("lying", false)) and int(s.get("since_ms", 99999)) < 4000, "a star has just fallen")
	_check(own.stars_seen >= 1, "it falls across the sky")
	var air: Node = _world._scenery.get_node_or_null("NhAir")
	_check(air != null and not air._streaks.is_empty(), "drawn as a streak of light")
	_check(_world._hint.text.contains("star"), "and said: %s" % _world._hint.text)
	_star_pos = s.get("pos", Vector2.ZERO)
	var view: Node2D = _world._scenery.get_node_or_null("NhFallenStar")
	_check(view != null and view.visible and view.position == _star_pos, "it lies glowing where it landed")
	var want := NhSky.star_at(int(_net.server_unix_ms()), _world._world_data["nh"]["starfall"])
	_check(want["pos"] == _star_pos, "where the shared rule says, for everyone")
	_world._player.position = _star_pos + Vector2(0, 20)
	own._star_acc = 1.0
	own.update(0.0)
	_check(String(own.place_action().get("verb", "")) == "Take", "beside it, Use says Take")
	own.place_use()
	_check(_sent.size() == 1 and String(_sent[0][0]) == "star_gift", "Use sends the claim (%s)" % [_sent])


func _star_take_checks() -> void:
	var own = _own()
	_net.world_event.emit("star_gift_ok", { "coins": 3, "item": "nh_stardust", "balance": 12 })
	_check(_world._hint.text.contains("3 coins and a pinch of stardust"), "it pays a little: %s" % _world._hint.text)
	_check(own.place_action().is_empty(), "and isn't offered again today")
	var e: Dictionary = {}
	for x in _world._interactables:
		if x.has("nh_star"):
			e = x
	own.on_entry(e)
	_check(_world._hint.text.contains("had a star today") and _sent.size() == 1, "examined again: %s" % _world._hint.text)


func _star_out_checks() -> void:
	var own = _own()
	_net._clock_offset_ms += 302000.0
	own._star_acc = 1.0
	own.update(0.0)
	var view: Node2D = _world._scenery.get_node_or_null("NhFallenStar")
	_check(view != null and not view.visible, "its time up, it goes out")
	var e: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("nh_star"))
	_check(e.size() == 1 and bool(e[0]["_taken"]), "and is off the examine list")


func _remember_checks() -> void:
	var own = _own()
	var start := Vector2(300, 400)
	for k in 30:
		_world._player.position = start + Vector2(k * 12, sin(k * 0.4) * 30.0)
		_world._companion.position = _world._player.position + Vector2(-14, 10)
		own.update(0.11)
	_check(not own.way().is_running(), "walking, nothing yet")
	for k in 10:
		own.update(1.0)
	_check(own.way().is_running(), "stand still a while and the way you came lights up")
	own.update(0.3)
	_check(own.way().lit_points() > 0, "from your feet back (%d prints lit)" % own.way().lit_points())
	_check(_world._hint.text.contains("the way you came"), "said once: %s" % _world._hint.text)
	for k in 12:
		own.update(1.0)
	_check(not own.way().is_running(), "then it fades")
	for k in 12:
		own.update(1.0)
	_check(not own.way().is_running(), "and not again until you've walked on")


func _brush_checks() -> void:
	var own = _own()
	var rp: NhRipples = own.ripples()
	var b := _bloom_with_neighbours(2, 70.0)
	var ri: int = own.bloom_render_index(b)
	_quiet_blooms()
	_world._player.position = rp.point(b) + Vector2(0, 60)
	_world._companion.position = rp.point(b) + Vector2(3, 0)
	own._acc = 1.0
	own.update(0.0)
	_check(float(_world._world_art._interactables[ri]["flare"]) > 0.9, "a companion trotting past a lumen-bloom lights it")
	_check(rp.pending() > 0, "and the blooms close by answer it")
	_world._world_art._interactables[ri]["flare"] = 0.0
	own._acc = 1.0
	own.update(0.0)
	_check(float(_world._world_art._interactables[ri]["flare"]) < 0.1, "...and not again while it rests")


func _bright_checks() -> void:
	var own = _own()
	var today := DayClock.day_of(_net.server_unix_ms())
	var bright := NhSky.bright(today, { "occasional": { "every": 6, "salt": 17 } })
	_check(own.is_bright() == bright, "tonight is bright exactly when the rule says (%s)" % bright)
	_check(own.lilies().size() == 10, "the Mere's ten lily-lights (%d)" % own.lilies().size())
	_lily = int(own.lilies()[0])
	own.set_bright(true)
	_world._player.position = Vector2(0, -260)
	own._said.erase("bright")
	own._seen_acc = 2.0


func _bright_lit_checks() -> void:
	var own = _own()
	var it: Dictionary = _world._world_art._interactables[_lily]
	_check(float(it.get("warm_to", 0.0)) == 1.0 and _world._world_art.prop_warmth(_lily) > 0.0, "on a bright night the lily-lights blaze")
	_check(_world._hint.text.contains("brighter tonight"), "noticed once, quietly: %s" % _world._hint.text)
	own.set_bright(false)


func _snail_checks() -> void:
	var own = _own()
	own._refresh_creatures()
	var e: Dictionary = {}
	for x in _world._interactables:
		if String(x.get("kind", "")) == "creature" and is_instance_valid(x["view"]) and (x["view"] as PalView).species_name() == "lanternsnail":
			e = x
			break
	_check(not e.is_empty(), "a lanternsnail")
	if e.is_empty():
		return
	var view: PalView = e["view"]
	var base := view.position
	_world._player.position = base + Vector2(0, 40)
	for k in 6:
		view.position = base + Vector2(k * 8, 0)
		own._snail_acc = 1.0
		own.update(0.0)
	_check(own.snail_marks() >= 5, "it leaves a trail of shimmer on the moss (%d)" % own.snail_marks())


func _finish() -> bool:
	if _fails == 0:
		print("ALL NOCTHOLLOW LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("NOCTHOLLOW LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
