extends SceneTree
## Headless smoke test for YOUR NOOK's activities (Dozewood, docs/dozewood-replay-design.md, "Nook activities, as
## built"). Loads the real World scene from the fixture and, standing in for the server, checks:
##   * standing in our own nook, or sitting in someone else's, nothing is offered; sitting on our own nook's cushion,
##     Use says "Settle in" (it takes the button from "Stand up") and a word says so the first time;
##   * "Settle in" opens the choice sheet; "Read" turns it into the shelf of six books; taking one opens the reading panel
##     at its start, a book in our hands, the activity relayed in our identity ("read:<book>"), the bookmark kept;
##   * turning pages keeps the bookmark; closing the book ends reading, keeping our place, and we're still sitting;
##   * opening it again resumes at that page; standing up ends reading and closes the book;
##   * a friend reading: their screen (ours) draws the book in their hands and lays their companion down; when they stop,
##     it's gone and their companion gets up.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_nook_activities.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"
const NOOK := 2

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _saved: Array = []
var _friend: Node2D = null


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json(FIXTURE))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	if _frames % 20 != 0:
		return false
	_step += 1
	match _step:
		1:
			_setup()
		2:
			_not_settled_checks()
		3:
			_settle_checks()
		4:
			_sheet_checks()
		5:
			_reading_checks()
		6:
			_turn_checks()
		7:
			_closed_checks()
		8:
			_reopen_checks()
		9:
			_stand_checks()
		10:
			_friend_arrives()
		11:
			_friend_checks()
		12:
			_friend_stops()
		13:
			_friend_stopped_checks()
			return _finish()
	return false


func _ad():
	return _world._nook_act_dir


func _nd():
	return _world._nook_dir


func _setup() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_net._my_id = "me"
	var ad = _ad()
	ad.load_marks = func() -> Dictionary: return {}
	ad.save_marks = func(m: Dictionary) -> void: _saved.append(m.duplicate())
	_check(ad.active(), "Dozewood's nooks have things to do")
	_net._dispatch("nooks", { "full": false, "nooks": [
		{ "nook": NOOK, "by": "me", "name": "Mossy Wren", "claimed": true,
			"arrangement": { "cushion": "moss", "lamp": "paper", "rest": "bench", "shelf": "none", "pot": "fern" }, "shelf": null },
		{ "nook": 5, "by": "friend", "name": "Fern Hollow",
			"arrangement": { "cushion": "lilac", "lamp": "none", "rest": "none", "shelf": "none", "pot": "none" }, "shelf": null },
	], "freed": [] })
	_world._player.position = _nd().rules().position_of(NOOK)


func _not_settled_checks() -> void:
	var ad = _ad()
	ad._look()
	_check(ad.settled() == "" and ad.place_action().is_empty(), "standing in our own nook: nothing to settle into yet")
	# sitting on someone else's nook's cushion: not ours
	_world._seat_dir.sit_on(_nd().seat_index(5, "cushion"))


func _settle_checks() -> void:
	var ad = _ad()
	ad._look()
	_check(_world._player.is_sitting() and ad.settled() == "", "sat in a friend's nook: nothing offered")
	_check(ad.place_action().is_empty(), "...not even Settle in")
	_world._player.stand_up()
	_world._seat_dir.sit_on(_nd().seat_index(NOOK, "cushion"))
	_world._player.refresh_seat()


func _sheet_checks() -> void:
	var ad = _ad()
	ad._look()
	_check(ad.settled() == "cushion", "sat on our own nook's cushion: settled (%s)" % ad.settled())
	var a: Dictionary = ad.place_action()
	_check(String(a.get("verb", "")) == "Settle in", "Use says Settle in: %s" % [a])
	_world._fishing_dir._refresh_place()
	_check(_world._fishing_dir._place_owner == ad, "it takes the use button from Stand up")
	_check(_world._hint.text.contains("Settle in"), "the first time, a word says so: %s" % _world._hint.text)
	ad.place_use()
	var p = _sheet(NookActivityPanel)
	_check(p != null, "Settle in opens the choice sheet")
	if p == null:
		return
	_check(p.offered.size() >= 1 and p.offered[0]["key"] == "read", "Read is on it")
	_check(ad.place_action().is_empty(), "while it's open, Use offers nothing more")
	p._choose("read")
	var titles := _find_all(p, "Book_")
	_check(titles.size() == 6, "Read opens the little shelf: six books (%d)" % titles.size())
	p._take("lamp_round")


func _reading_checks() -> void:
	var ad = _ad()
	var r = _sheet(NookReadingPanel)
	_check(r != null and r.book_key == "lamp_round" and r.page == 0, "the book opens at its start")
	_check(ad.activity() == "read:lamp_round", "we're reading: %s" % ad.activity())
	var fx := _world._player.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.kind == "read", "a book in our hands")
	_check(_world._presence_dir.local_activity() == "read:lamp_round", "friends are told (our identity's activity)")
	_check(String(_world._presence_dir._local_identity().get("activity", "")) == "read:lamp_round", "...in the identity packet")
	_check(_world._hint.text.contains("Who Lights the Lamps"), "a word names the book: %s" % _world._hint.text)
	_check(not _saved.is_empty() and _saved[-1] == { "lamp_round": 0 }, "the bookmark is kept: %s" % [_saved])
	if r != null:
		_check(r._text.text.begins_with("Nobody hung the lamps"), "its first page: %s" % r._text.text.left(30))


func _turn_checks() -> void:
	var r = _sheet(NookReadingPanel)
	if r == null:
		_check(false, "the reading panel is open")
		return
	r.turn(1)
	r.turn(1)
	_check(r.page == 2 and _saved[-1] == { "lamp_round": 2 }, "two page turns: page 3, bookmarked (%s)" % [_saved[-1]])
	r.turn(-1)
	_check(r.page == 1 and not r._back.disabled, "and one back")
	r.turn(1)
	r.close()


func _closed_checks() -> void:
	var ad = _ad()
	_check(ad.activity() == "", "closing the book ends reading")
	_check(_world._player.is_sitting(), "...and we're still sitting")
	_check(_world._player.get_node_or_null("NookActivity") == null, "the book is put away")
	_check(_world._presence_dir.local_activity() == "", "friends are told")
	_check(_world._hint.text.contains("keeping your place"), "it says so: %s" % _world._hint.text)
	_check(ad.bookmarks() == { "lamp_round": 2 }, "our place is kept")
	_check(String(ad.place_action().get("verb", "")) == "Settle in", "Use says Settle in again")
	ad.open_book("lamp_round")


func _reopen_checks() -> void:
	var ad = _ad()
	var r = _sheet(NookReadingPanel)
	_check(r != null and r.page == 2, "opened again, it's at page 3")
	_check(_world._hint.text.contains("find your place"), "it says we found our place: %s" % _world._hint.text)
	_world._player.stand_up()


func _stand_checks() -> void:
	var ad = _ad()
	_check(ad.activity() == "" and not _world._player.is_sitting(), "standing up ends reading")
	_check(_sheet(NookReadingPanel) == null, "and closes the book")
	_check(ad.settled() == "" and ad.place_action().is_empty(), "no Settle in standing")


func _friend_arrives() -> void:
	var pd = _world._presence_dir
	pd._on_peer_joined("friend")
	var at: Vector2 = PlayerView.seats.seat(_nd().seat_index(5, "cushion"))["at"]
	_net.emit_signal("state_received", "friend", { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(16, 6), "cl": Vector2.UP })
	pd.flush_puppets()
	_friend = pd._remote_pairs["friend"]["player"]
	_world._player.position = at + Vector2(40, 0)
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "appearance": {},
		"activity": "read:moon_hollow" })


func _friend_checks() -> void:
	var pd = _world._presence_dir
	var fx := _friend.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.kind == "read" and fx.parts == ["moon_hollow"], "a friend reading: a book in their hands")
	_check(pd.peer_activity("friend") == "read:moon_hollow", "their activity is known")
	var comp = pd.peer_companion("friend")
	_check(comp == null or comp.is_resting(), "their companion lies down beside them (drawn: %s)" % str(comp != null))
	# junk in a friend's identity is ignored
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "appearance": {},
		"activity": "read:<script>" })


func _friend_stops() -> void:
	var pd = _world._presence_dir
	_check(_friend.get_node_or_null("NookActivity") == null and pd.peer_activity("friend") == "", "a junk activity draws nothing")
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "appearance": {},
		"activity": "read:sleepwalker" })


func _friend_stopped_checks() -> void:
	var pd = _world._presence_dir
	var fx := _friend.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.parts == ["sleepwalker"], "another book")
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "appearance": {} })
	var comp = pd.peer_companion("friend")
	_check(comp == null or not comp.is_resting(), "they stop: their companion gets up")


# ── helpers ──

func _sheet(cls) -> Node:
	for c in _world.get_node("UI").get_children():
		if is_instance_of(c, cls) and not (c as CozySheet)._closed:
			return c
	return null


func _find_all(n: Node, prefix: String) -> Array:
	var out: Array = []
	for c in n.find_children("*", "Button", true, false):
		if String(c.name).begins_with(prefix):
			out.append(c)
	return out


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  PASS  ", what)
	else:
		_fails += 1
		print("  FAIL  ", what)


func _finish() -> bool:
	if _fails == 0:
		print("SMOKE NOOK ACTIVITIES: ALL PASSED")
	else:
		print("SMOKE NOOK ACTIVITIES: %d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
