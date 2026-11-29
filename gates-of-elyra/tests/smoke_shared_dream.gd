extends SceneTree
## Headless smoke test for DOZEWOOD's Shared Dreams and the Moon-Hollow (issue #188). Loads the real World scene from the
## fixture and checks:
##   * the glade is in the world (its prop, its clearing) and dark; a friend's identity saying their companion sleeps
##     puts their puppet to sleep here, with z's over it;
##   * our companion asleep in a DIFFERENT hollow: our identity says where, but nothing is shared;
##   * asleep in the SAME hollow: after a moment the dream is shared (our bubble and theirs swell and show the
##     Moon-Hollow), the server is told who with, and the glade lights up (only now);
##   * waking ends it; the fire's smoke would show the Moon-Hollow; the friend waking gets their puppet up;
##   * walking into the glade with our companion lays the gift; taking it asks the server; its yes pays and says so;
##   * the Dream-book page shows who we dreamed with, and the glade.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_shared_dream.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _sent_shared: Array = []
var _sent_gift := 0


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
			_layout_checks()
		2:
			_friend_asleep()
		4:
			_friend_puppet_checks()
		5:
			_apart_checks()
		6:
			_together_checks()
		7:
			# a frame later (the nap's own update shows the bubble)
			_check(_doze().bubble()._dream_target > 0.5, "and shows it, the moon-hollow's picture")
		8:
			_wake_checks()
		9:
			_glade_checks()
		10:
			_book_checks()
			return _finish()
	return false


func _sdd():
	return _world._shared_dream_dir


func _doze():
	return _world._secret_dir.doze()


func _spot(i: int) -> Vector2:
	var spots: Array = WorldData.load_json(FIXTURE)["secret"]["reveal"]["spots"]
	return WorldData.to_vec2(spots[i])


func _layout_checks() -> void:
	var comp = _world._companion
	if not comp.is_met():
		comp.mark_met(0.0)
	var sdd = _sdd()
	sdd.send_shared = func(m: Array) -> void: _sent_shared.append(m.duplicate())
	sdd.send_gift = func() -> void: _sent_gift += 1
	_check(sdd.active(), "Dozewood has a Moon-Hollow")
	var spec: Dictionary = WorldData.load_json(FIXTURE)
	var at := WorldData.to_vec2(spec["hangout"]["moon_hollow"]["at"])
	var prop_found := false
	for p in spec["props"]:
		if String(p["id"]) == "moon_hollow" and String(p["type"]) == "dz_moon_hollow":
			prop_found = true
	_check(prop_found, "the glade is a prop in the world (a dip in the moss)")
	var crowded := 0
	for t in spec["trees"]:
		if Vector2(float(t[0]), float(t[1])).distance_to(at) < 70.0:
			crowded += 1
	_check(crowded == 0, "nothing grows in the glade")
	var view = sdd.view()
	_check(view != null and view.get_parent() == _world._scenery and view.glade() == at, "its light stands in the scenery, at the glade")
	_check(not view.is_lit() and not view.visible and not sdd.lit(), "on an ordinary night it's dark (and idle)")
	_check(_doze() != null and _doze().rest_spot() == -1, "our companion is awake: no rest")
	_check(_world._hangout_dir._pictures.has("moon_hollow"), "the fire's smoke knows the Moon-Hollow's picture")


## A friend arrives at the hollow by the Moss Hollows (spot 1), their companion asleep in it.
func _friend_asleep() -> void:
	var pd = _world._presence_dir
	var net := _world.get_node("/root/Net")
	pd._on_peer_joined("friend")
	var s := _spot(1)
	net.emit_signal("state_received", "friend", { "p": s + Vector2(30, 20), "pf": Vector2.LEFT, "c": s + Vector2(-14, 4), "cl": Vector2.LEFT })
	pd.flush_puppets()
	net.emit_signal("identity_received", "friend", { "name": "Mossy Wren", "rest": 1 })
	_sdd().update(0.3)


func _friend_puppet_checks() -> void:
	var pd = _world._presence_dir
	_check(pd.peer_rest("friend") == 1, "their identity says where their companion sleeps")
	var rc = pd.peer_companion("friend")
	_check(rc != null and rc.is_resting(), "their companion is laid down here, asleep")
	var b = rc.get_node_or_null("SharedDreamBubble") if rc != null else null
	_check(b != null and b._sleep_target > 0.5 and not b.is_shared(), "with z's over it (and no dream of ours)")


## Our companion asleep in ANOTHER hollow (spot 2): nothing shared.
func _put_to_sleep(spot: int) -> void:
	var s := _spot(spot)
	_world._player.position = s + Vector2(26, 22)
	_world._companion.position = s
	var g: DreamGate = _doze().gate()
	g.phase = DreamGate.Phase.ASLEEP
	g.drowse = 1.0
	g.dream_spot = spot


func _apart_checks() -> void:
	_put_to_sleep(2)
	for k in 16:   # 4 s
		_sdd().update(0.25)
	_check(_world._presence_dir.local_rest() == 2, "our identity says our companion sleeps in hollow 2")
	_check(not _sdd().logic().shared and not _sdd().lit() and _sent_shared.is_empty(), "different hollows: no shared dream")
	_check(not _sdd().view().is_lit(), "and the glade stays dark")


func _together_checks() -> void:
	_put_to_sleep(1)
	_sdd().update(0.25)
	_check(not _sdd().logic().shared, "a moment together is not yet a shared dream")
	for k in 12:   # 3 s
		_sdd().update(0.25)
	var doze = _doze()
	_check(_sdd().logic().shared and _sdd().logic().mates == ["friend"], "the same hollow: they dream one dream")
	_check(doze.is_shared() and doze.bubble().is_shared(), "our bubble swells into the shared dream")
	var b = _world._presence_dir.peer_companion("friend").get_node("SharedDreamBubble")
	_check(b.is_shared() and b._dream_target > 0.5, "so does their companion's bubble, here")
	_check(_sent_shared.size() == 1 and _sent_shared[0] == ["friend"], "the server is told who with")
	_check(_world._hint.text.contains("Mossy Wren") and _world._hint.text.contains("same dream"), "it says so: %s" % _world._hint.text)
	_check(_sdd().lit() and _sdd().view().is_lit(), "the glade lights up, now")
	_check(_world._presence_dir.local_dream() == "moon_hollow" or doze.dream_key() == "moon_hollow", "the fire would show the Moon-Hollow")


func _wake_checks() -> void:
	var g: DreamGate = _doze().gate()
	g.phase = DreamGate.Phase.AWAKE
	_sdd().update(0.25)
	_check(_world._presence_dir.local_rest() == -1, "awake: our identity says so")
	_check(not _sdd().logic().shared and not _doze().is_shared(), "the shared dream ends")
	_check(_doze().dream_key() == "moon_hollow", "what it dreamed (for the fire's smoke) is the Moon-Hollow")
	_check(_sdd().lit(), "the glade stays lit for the visit")
	# the friend's companion wakes
	_world.get_node("/root/Net").emit_signal("identity_received", "friend", { "name": "Mossy Wren" })
	_sdd().update(0.25)
	var rc = _world._presence_dir.peer_companion("friend")
	_check(rc != null and not rc.is_resting(), "their companion wakes and gets up here too")


func _glade_checks() -> void:
	var sdd = _sdd()
	var at: Vector2 = sdd.view().glade()
	_world._player.position = at + Vector2(0, 160)
	_world._companion.position = at + Vector2(10, 170)
	sdd.update(0.25)
	_check(sdd.gift().is_empty(), "near, not in it: no gift yet")
	_world._player.position = at + Vector2(-10, 12)
	_world._companion.position = at + Vector2(20, 10)
	sdd.update(0.25)
	var gift: Dictionary = sdd.gift()
	_check(not gift.is_empty() and _world._interactables.has(gift), "walk into the glade together: a moon-lantern is waiting")
	_check(_world._hint.text.contains("glade"), "it says so: %s" % _world._hint.text)
	_check(sdd.on_entry(gift) and _sent_gift == 1, "taking it asks the server")
	_world.get_node("/root/Net").emit_signal("moon_gift_ok", 5, 42)
	_check(sdd.gift().is_empty() and bool(gift.get("_taken", false)), "the server's yes: it's taken")
	_check(_world._hint.text.contains("5 coins"), "and it says what it gave: %s" % _world._hint.text)
	sdd.update(0.25)
	_check(sdd.gift().is_empty(), "not laid again this visit")
	_world.get_node("/root/Net").emit_signal("shared_dream_noted", ["Mossy Wren"])
	_check(_world._hint.text.contains("Dream-book") and _world._hint.text.contains("Mossy Wren"), "the book's new line: %s" % _world._hint.text)


func _book_checks() -> void:
	var page := DreamBookPage.build({ "pages": ["moon:moonpenny", "together:Mossy Wren", "hollow:moon"], "lines": [] })
	var texts: Array = []
	for c in page.get_children():
		if c is Label:
			texts.append((c as Label).text)
	var joined := "\n".join(PackedStringArray(texts))
	_check(joined.contains("Dreamed together with Mossy Wren"), "the Dream-book says who we dreamed with")
	_check(joined.contains("Moon-Hollow"), "and that we found the glade")
	page.free()
	var empty := DreamBookPage.build({ "pages": [], "lines": [] })
	var none := true
	for c in empty.get_children():
		if c is Label and (c as Label).text.to_upper().contains("TOGETHER"):
			none = false
	_check(none, "an empty book has no such section")
	empty.free()


func _finish() -> bool:
	if _fails == 0:
		print("ALL SHARED DREAM SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("SHARED DREAM SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
