extends SceneTree
## Headless smoke test for DOZEWOOD's Odd Nights (issue #190). Loads the real World scene from the fixture, drives the
## shared clock by hand, and checks:
##   * an ordinary night: nothing odd (no Sleepwalker, lamps upright, dream pictures the right way up);
##   * a Sleepwalker night: it stands in the scenery and moves deterministically with the clock; it rests; its gift is
##     laid only at a resting place, and only once it has moved on; taking it asks the server (from close by only), and
##     the server's yes pays, says so and shows the thread's new line;
##   * noticing it tells the server once a day; the thread's line waits a moment, then shows; the next odd day, again;
##   * an upside-down night: the lamps hang from the ground, the sky pools in the ponds, dream pictures flip; standing
##     by a lamp is noticed;
##   * a dream that stays: a finished shared dream tells the server; `dream_stays` brings the lantern-whale, which swims
##     and then goes;
##   * the Dream-book page shows the thread.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_odd_nights.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"
const DAY_MS := 86_400_000
const ORDINARY := 20786
const WALKER_DAY := 20789
const WALKER_DAY_2 := 20793
const UPSIDE_DAY := 20797

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _now := 0
var _seen: Array = []
var _gifts: Array = []
var _ended := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json(FIXTURE))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			_ordinary_checks()
		2:
			_walker_checks()
		3:
			_gift_checks()
		4:
			_notice_checks()
		5:
			_upside_checks()
		6:
			_whale_checks()
		7:
			_book_checks()
			return _finish()
	return false


func _odd():
	return _world._odd_dir


func _net() -> Node:
	return root.get_node("/root/Net")


func _at(day: int, sec: float) -> void:
	_now = day * DAY_MS + int(sec * 1000.0)


func _ordinary_checks() -> void:
	var comp = _world._companion
	if not comp.is_met():
		comp.mark_met(0.0)
	var odd = _odd()
	odd.clock = func() -> int: return _now
	odd.send_seen = func(k: String) -> void: _seen.append(k)
	odd.send_gift = func(r: int) -> void: _gifts.append(r)
	_world._shared_dream_dir.send_ended = func() -> void: _ended += 1
	_check(odd.active(), "Dozewood has odd nights")
	_at(ORDINARY, 3600.0)
	odd.refresh()
	_check(odd.kind() == "", "day %d is an ordinary night" % ORDINARY)
	_check(odd.sleepwalker_view() == null and odd.sky() == null, "nothing odd in the wood")
	_check(not _world._world_art.is_upside_down("dz_hanging_lamp") and not DreamBubble.upside_down, "lamps upright, dreams the right way up")
	odd.update(0.3)
	_check(_seen.is_empty(), "nothing to notice")


func _walker_checks() -> void:
	var odd = _odd()
	_at(WALKER_DAY, 3600.0)
	odd.refresh()
	_check(odd.kind() == "sleepwalker", "day %d is a Sleepwalker night" % WALKER_DAY)
	var view = odd.sleepwalker_view()
	_check(view != null and view.get_parent() == _world._scenery, "the Sleepwalker stands in the y-sorted scenery")
	var path: SleepwalkerPath = odd.path()
	var t := float(_now) / 1000.0
	_check(view.position.is_equal_approx(path.state(t)["pos"]), "where the shared clock says")
	# a moment later it has moved on, exactly as the path says (find a walking moment first)
	var tw := _find(path, t, false)
	_now = int(tw * 1000.0)
	odd.update(0.01)
	var p0: Vector2 = view.position
	_now += 10_000
	odd.update(0.01)
	_check(view.position.is_equal_approx(path.state(tw + 10.0)["pos"]) and view.position.distance_to(p0) > 100.0,
		"ten seconds on it has walked %.0f px, exactly as the path says" % view.position.distance_to(p0))
	_check(not view.is_resting() and view.frame() < 4, "walking frames")
	var tr := _find(path, tw, true)
	_now = int(tr * 1000.0)
	odd.update(0.01)
	_check(view.is_resting() and view.frame() == 4, "it stops to rest (its resting frame)")
	_check(int(odd.sleepwalker_state()["rest"]) >= 0, "at one of its resting places")


## The first moment from `from` when it is (or isn't) resting.
func _find(path: SleepwalkerPath, from: float, resting: bool) -> float:
	var t := from
	for k in 4000:
		if bool(path.state(t)["resting"]) == resting:
			return t + 1.0
		t += 1.0
	return from


func _gift_checks() -> void:
	var odd = _odd()
	var path: SleepwalkerPath = odd.path()
	var player = _world._player
	# resting now at k: its gift is not there yet
	var st: Dictionary = odd.sleepwalker_state()
	var k := int(st["rest"])
	player.position = path.rest_at(k) + Vector2(0, 140)
	odd.update(0.3)
	var g: Dictionary = odd.gift()
	_check(not g.is_empty() and int(g["sleeper_gift"]) != k, "while it rests, nothing is left there yet (the last one lies elsewhere)")
	# it moves on: now there's a gift where it lay
	_now += int((float(st["until"]) + 2.0) * 1000.0)
	odd.update(0.3)
	g = odd.gift()
	_check(not g.is_empty() and int(g["sleeper_gift"]) == k and (g["pos"] as Vector2) == path.rest_at(k),
		"once it moves on, something is left where it lay")
	_check(_world._interactables.has(g), "...on the examine list")
	_check(_world.hint_text().contains("left in the moss"), "you watched it go: a line says so")
	# from too far: walk up first
	player.position = path.rest_at(k) + Vector2(300, 0)
	odd.on_entry(g)
	_check(_gifts.is_empty() and _world.hint_text().contains("Walk up"), "from across the moss it says to walk up")
	player.position = path.rest_at(k) + Vector2(20, 10)
	odd.on_entry(g)
	_check(_gifts == [k], "close by, taking it asks the server")
	_net().emit_signal("sleepwalker_gift_ok", 4, 120, "The wood is dreaming. You are almost sure of it now.")
	_check(odd.gift().is_empty() and not _world._interactables.has(g), "the server's yes: it's gone from the moss")
	_check(_world.hint_text().contains("4 coins") and _world.hint_text().contains("The wood is dreaming"), "it says what it held, and the book's new line")
	# it doesn't come back tonight, even when it leaves the next resting place
	var st2: Dictionary = odd.sleepwalker_state()
	_now += int((float(st2["until"]) + path.period() * 0.3) * 1000.0)
	odd.update(0.3)
	_now += int(path.period() * 0.5 * 1000.0)
	odd.update(0.3)
	_check(odd.gift().is_empty(), "no more gifts for you tonight")


func _notice_checks() -> void:
	var odd = _odd()
	var player = _world._player
	_seen.clear()
	# the night was already noticed (we stood by it): another look says nothing new
	player.position = odd.sleepwalker_state()["pos"] + Vector2(60, 40)
	odd.update(0.3)
	_check(_seen.size() <= 1, "noticed at most once tonight")
	# the next Sleepwalker night: noticing it tells the server again
	_seen.clear()
	_at(WALKER_DAY_2, 7200.0)
	odd.refresh()
	odd.update(6.0)   # (the day is looked at again)
	player.position = odd.sleepwalker_state()["pos"] + Vector2(80, 40)
	odd.update(0.3)
	_check(_seen == ["sleepwalker"], "a new odd night, noticed: the server is told once")
	odd.update(0.3)
	odd.update(0.3)
	_check(_seen.size() == 1, "...only once")
	_net().emit_signal("odd_night_noted", "Somebody fell asleep here, long before the moss.", 2)
	_check(odd.pending_note().contains("Somebody fell asleep"), "the thread's new line waits a moment")
	odd.update(5.0)
	_check(odd.pending_note() == "" and _world.hint_text().contains("Somebody fell asleep"), "then shows")


func _upside_checks() -> void:
	var odd = _odd()
	_seen.clear()
	_at(UPSIDE_DAY, 600.0)
	odd.refresh()
	_check(odd.kind() == "upside_down", "day %d is an upside-down night" % UPSIDE_DAY)
	_check(odd.sleepwalker_view() == null and odd.gift().is_empty(), "the Sleepwalker has gone (and anything it left)")
	_check(_world._world_art.is_upside_down("dz_hanging_lamp"), "the lamps hang from the ground")
	_check(odd.sky() != null and odd.sky().pond_count() == 5 and odd.sky().get_parent() == _world._world_art, "the sky pools in all five ponds")
	_check(DreamBubble.upside_down, "dream pictures are drawn upside-down")
	var lamp := Vector2.ZERO
	for p in WorldData.load_json(FIXTURE)["props"]:
		if String(p["type"]) == "dz_hanging_lamp":
			lamp = WorldData.to_vec2(p["position"])
			break
	_world._player.position = lamp + Vector2(200, 0)
	odd.update(0.3)
	_check(_seen.is_empty(), "away from the lamps, nothing noticed")
	_world._player.position = lamp + Vector2(20, 10)
	odd.update(0.3)
	_check(_seen == ["upside_down"], "standing under an upside-down lamp is noticed")
	_check(_world.hint_text().contains("hanging from the ground"), "and a line says so")
	# and back to ordinary
	_at(ORDINARY, 600.0)
	odd.refresh()
	_check(not _world._world_art.is_upside_down("dz_hanging_lamp") and not DreamBubble.upside_down and odd.sky() == null,
		"an ordinary night puts it all right again")


func _whale_checks() -> void:
	var odd = _odd()
	var sdd = _world._shared_dream_dir
	sdd._on_event("end", null, [])
	_check(_ended == 1, "a shared dream finishing tells the server")
	var whale = odd.whale()
	_check(whale != null and not whale.is_swimming(), "no lantern-whale yet")
	_net().emit_signal("dream_stays_received", _now, _now + 600_000)
	_now += 30_000
	whale._tick()
	_check(whale.is_swimming() and float(whale.state()["alpha"]) > 0.9, "a dream that stays: the lantern-whale swims")
	_check(_world.hint_text().contains("lanterns"), "and a line looks up at it")
	var p0: Vector2 = whale.state()["pos"]
	_now += 10_000
	whale._tick()
	_check((whale.state()["pos"] as Vector2).distance_to(p0) > 20.0, "slowly, across the sky")
	_check(whale.z_index > 40 and not whale.z_as_relative, "high over the wood (drawn over the scenery)")
	_now += 600_000
	whale._tick()
	_check(not whale.is_swimming() and not whale.visible, "ten minutes later it has gone")


func _book_checks() -> void:
	var book := { "pages": ["moon:hushbell"], "lines": ["The wood is dreaming. You are almost sure of it now.", "Somebody fell asleep here."] }
	var page := DreamBookPage.build(book)
	var text := ""
	for c in page.get_children():
		if c is Label:
			text += (c as Label).text + "\n"
	_check(text.contains("ODD NIGHTS  2 / 12"), "the Dream-book counts the thread's lines")
	_check(text.contains("“The wood is dreaming."), "and shows them, quoted")
	page.free()


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		print("  FAIL  ", label)
		_fails += 1


func _finish() -> bool:
	DreamBubble.upside_down = false
	print("smoke_odd_nights: ", "ALL PASSED" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
