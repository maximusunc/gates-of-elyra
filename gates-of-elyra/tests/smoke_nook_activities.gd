extends SceneTree
## Headless smoke test for YOUR NOOK's activities (Dozewood, docs/dozewood-replay-design.md, "Nook activities, as
## built"). Loads the real World scene from the fixture and, standing in for the server, checks:
##   * standing in our own nook nothing is offered; tapping someone else's chair (its bubble: "Sit") only sits us there;
##   * tapping our own chair (its bubble: "Settle in") sits us down AND opens the choice sheet at once; "Read" turns it into the shelf of six books; taking one opens the reading panel
##     at its start, a book in our hands, the activity relayed in our identity ("read:<book>"), the bookmark kept;
##   * turning pages keeps the bookmark; closing the book ends reading, keeping our place, and we're still sitting;
##   * opening it again resumes at that page; standing up ends reading and closes the book;
##   * a friend reading: their screen (ours) draws the book in their hands and lays their companion down; when they stop,
##     it's gone and their companion gets up;
##   * KNITTING: "Knit" shows what to knit and in which yarn; choosing one starts at once (needles in our lap, the
##     activity relayed, the server asked to start), Use says "Stop"; once its time is in we ask the server to finish
##     (a "not yet" carries on for the time it says); the finished piece is ours (a word, it's in what we've made);
##     Stop, or standing up, puts a piece down half-made; carrying on says so;
##   * ON SHOW: the arrange sheet lists what we've made; choosing it sends it; the echo sets it out on a stone in our
##     nook (tinted with its yarn); a friend's nook's things on show are named when we examine it; a friend knitting is
##     drawn with needles in their yarn;
##   * WHITTLING: "Whittle" offers our companion's animal as it is right now and the other subjects; carving one is like
##     knitting (a knife in our lap, Stop on Use, the server's finish); the carving can go on show beside the scarf;
##   * WATCHING THE NIGHT (in the hammock only; tapping our own hammock lies us down with the sheet open on it): the view goes first person, easing up into a night sky with the trees
##     leaning in round it, the world under it not drawn; the lantern-whale and a near Sleepwalker show in it; on a
##     Sleepwalker night a word says so; Use says Stop and it eases back, the world drawn again; standing up does the
##     same; a friend watching has their companion lie down and nothing in their hands.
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
var _work: Array = []
var _shows: Array = []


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
		14:
			_knit_sheet_checks()
		15:
			_knitting_checks()
		16:
			_knit_done_checks()
		17:
			_knit_stop_checks()
		18:
			_show_checks()
		19:
			_shown_checks()
		20:
			_whittle_checks()
		21:
			_whittled_checks()
		22:
			_watch_checks()
		23:
			_watch_home_checks()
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
			"arrangement": { "cushion": "moss", "lamp": "paper", "rest": "none", "shelf": "none", "pot": "fern" }, "shelf": null },
		{ "nook": 5, "by": "friend", "name": "Fern Hollow",
			"arrangement": { "cushion": "lilac", "lamp": "none", "rest": "none", "shelf": "none", "pot": "none" }, "shelf": null },
	], "freed": [] })
	_world._player.position = _nd().rules().position_of(NOOK)
	_nd()._last_home = INF   # (our companion's "home again" isn't what this tests)


func _not_settled_checks() -> void:
	var ad = _ad()
	ad._look()
	_check(ad.settled() == "" and ad.place_action().is_empty(), "standing in our own nook: nothing to settle into yet")
	# tapping someone else's nook's chair: it only sits us there
	_tap_seat(5, "seat")


func _settle_checks() -> void:
	var ad = _ad()
	ad._look()
	_check(_world._player.is_sitting() and _world._player.seat_index() == _nd().seat_index(5, "cushion") and ad.settled() == "", "a tap on a friend's chair (\"Sit\") sits us there, nothing more")
	_check(ad.place_action().is_empty() and _sheet(NookActivityPanel) == null, "...no sheet, not even Settle in")
	_world._player.stand_up()
	_check(String(_nd().entry(NOOK, "seat").get("prompt", "")) == "Settle in", "our own chair's bubble says Settle in")
	_tap_seat(NOOK, "seat")


func _sheet_checks() -> void:
	var ad = _ad()
	ad._look()
	_check(_world._player.is_sitting() and ad.settled() == "cushion", "a tap on our own chair sits us in it: settled (%s)" % ad.settled())
	var p = _sheet(NookActivityPanel)
	_check(p != null, "and opens the choice sheet at once")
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
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "look": {},
		"activity": "read:moon_hollow" })


func _friend_checks() -> void:
	var pd = _world._presence_dir
	var fx := _friend.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.kind == "read" and fx.parts == ["moon_hollow"], "a friend reading: a book in their hands")
	_check(pd.peer_activity("friend") == "read:moon_hollow", "their activity is known")
	var comp = pd.peer_companion("friend")
	_check(comp == null or comp.is_resting(), "their companion lies down beside them (drawn: %s)" % str(comp != null))
	# junk in a friend's identity is ignored
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "look": {},
		"activity": "read:<script>" })


func _friend_stops() -> void:
	var pd = _world._presence_dir
	_check(_friend.get_node_or_null("NookActivity") == null and pd.peer_activity("friend") == "", "a junk activity draws nothing")
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "look": {},
		"activity": "read:sleepwalker" })


func _friend_stopped_checks() -> void:
	var pd = _world._presence_dir
	var fx := _friend.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.parts == ["sleepwalker"], "another book")
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "look": {} })
	var comp = pd.peer_companion("friend")
	_check(comp == null or not comp.is_resting(), "they stop: their companion gets up")


func _knit_sheet_checks() -> void:
	var ad = _ad()
	_world._player.position = _nd().rules().position_of(NOOK) + Vector2(0, 30)
	_world._seat_dir.sit_on(_nd().seat_index(NOOK, "cushion"))
	_world._player.refresh_seat()
	ad._look()
	ad.send_work = func(act: String, key: String) -> void: _work.append([act, key])
	_check(ad.settled() == "cushion", "back on our cushion")
	ad.open_choices()
	var p = _sheet(NookActivityPanel)
	_check(p != null and p.offered.map(func(k: Dictionary) -> String: return k["key"]).has("knit"), "Knit is on the sheet")
	if p == null:
		return
	p._choose("knit")
	_check(p._heading.text == "Knitting" and p._piece == "scarf" and p._yarn == "river", "Knit: what and which yarn, the first chosen (%s %s)" % [p._piece, p._yarn])
	p._pick("scarf", "moss")
	_check(p._note.text.contains("A moss scarf") and p._note.text.contains("3 minutes"), "it says what and how long: %s" % p._note.text)
	_check(p.find_child("StartKnit", true, false) != null, "a Start knitting button")
	p._make("knit:scarf:moss")


func _knitting_checks() -> void:
	var ad = _ad()
	_check(ad.activity() == "knit:scarf:moss" and ad.making() == "knit:scarf:moss", "knitting: %s" % ad.activity())
	_check(_work == [["start", "knit:scarf:moss"]], "the server is asked to start counting: %s" % [_work])
	var fx := _world._player.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.kind == "knit", "needles in our lap")
	_check(_world._presence_dir.local_activity() == "knit:scarf:moss", "friends are told")
	_check(_world._hint.text.contains("cast on a moss scarf"), "a word: %s" % _world._hint.text)
	_check(String(ad.place_action().get("verb", "")) == "Stop", "Use says Stop")
	var bar = ad.progress_view()
	_check(bar != null and bar.visible and bar.words() == "Moss scarf, about 3 min to go" and bar.fill_px() == 0, "a progress bar: %s" % (bar.words() if bar != null else "none"))
	_check(bar != null and bar.get_parent() == _world.get_node("UI") and bar.position.y + bar.size.y <= _world.get_viewport().get_visible_rect().size.y - 70.0
		and _world._hint.position.y + _world._hint.size.y <= bar.position.y, "just over the item bar, the hint above it")
	_net._dispatch("nook_work", { "made": {}, "wip": { "knit:scarf:moss": 0 }, "on": "knit:scarf:moss", "done_ms": 0, "need_ms": 180000 })
	ad._run_s = 90.0
	ad._work_step()
	_check(is_equal_approx(ad.making_fraction(), 0.5) and fx != null and is_equal_approx(fx.progress, 0.5), "halfway: the piece half grown")
	ad._refresh_progress()
	var half_px: int = bar.fill_px()
	_check(bar.words() == "Moss scarf, about a minute to go" and absi(half_px - int(bar._track_w() * 0.5)) <= 1, "halfway along the bar: %s (%d px)" % [bar.words(), half_px])
	ad._run_s = 90.2
	ad._refresh_progress()
	_check(bar.fill_px() == half_px, "a fifth of a second on: not a pixel more, so nothing redrawn")
	_check(_work.size() == 1, "nothing more asked yet")
	ad._run_s = 181.0
	ad._work_step()
	_check(_work.size() == 2 and _work[1] == ["finish", "knit:scarf:moss"], "its time in: we ask to finish it")
	_net._dispatch("nook_work_refused", { "reason": "not_yet", "left_ms": 20000 })
	_check(ad.making() == "knit:scarf:moss" and is_equal_approx(ad.making_fraction(), 160.0 / 180.0), "not yet: carry on for the time it says")
	ad._run_s = 21.0
	ad._work_step()
	_check(_work.size() == 3 and _work[2][0] == "finish", "asked again once that's in")
	ad._refresh_progress()
	_check(bar.words() == "Moss scarf, finishing off" and bar.fill_px() == int(floor(bar._track_w())), "full: finishing off")
	_net._dispatch("nook_work", { "made": { "knit:scarf:moss": 1 }, "wip": {}, "on": null, "done_ms": 0, "need_ms": 0, "made_key": "knit:scarf:moss" })


func _knit_done_checks() -> void:
	var ad = _ad()
	_check(ad.activity() == "" and ad.making() == "", "finished: the needles are put away")
	_check(not ad.progress_view().visible and _world._hint_lift == 0.0, "and the progress bar goes")
	_check(_world._hint.text.contains("cast off: a moss scarf"), "a word: %s" % _world._hint.text)
	_check(_net.nook_made() == { "knit:scarf:moss": 1 }, "it's ours")
	_check(_world._player.is_sitting(), "still sitting")
	ad.make("knit:beanie:clay")
	ad.place_use()


func _knit_stop_checks() -> void:
	var ad = _ad()
	_check(_work[-1] == ["stop", ""] and ad.activity() == "", "Stop: the server is told, the needles put away")
	_check(_world._hint.text.contains("It'll keep"), "it keeps: %s" % _world._hint.text)
	_net._dispatch("nook_work", { "made": { "knit:scarf:moss": 1 }, "wip": { "knit:beanie:clay": 30000 }, "on": null, "done_ms": 0, "need_ms": 0 })
	ad.make("knit:beanie:clay")
	_check(_world._hint.text.contains("where you left off") and is_equal_approx(ad.making_fraction(), 30.0 / 180.0), "carrying on: from where it was")
	_check(ad.progress_view().visible and ad.progress_view().words() == "Clay beanie, about 3 min to go" and ad.progress_view().fill_px() == int(floor(ad.progress_view()._track_w() / 6.0)),
		"the bar picks up where it was: %s (%d px)" % [ad.progress_view().words(), ad.progress_view().fill_px()])
	_world._player.stand_up()
	_check(_work[-1] == ["stop", ""] and ad.activity() == "", "standing up puts it down too")
	_check(not ad.progress_view().visible, "the bar goes with it")


func _show_checks() -> void:
	var nd = _nd()
	nd.send_show = func(keys: Array) -> void: _shows.append(keys)
	_world._player.position = nd.rules().position_of(NOOK)
	nd._look(true)
	nd.open_arrange(NOOK)
	var p = _sheet(NookPanel)
	_check(p != null and p.acts != null and p.made.has("knit:scarf:moss"), "the arrange sheet knows what we've made")
	if p == null:
		return
	var pills: Array = p.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Moss scarf")
	_check(pills.size() == 1, "On show: a Moss scarf pill")
	p._toggle_show("knit:scarf:moss")
	p.close()


func _shown_checks() -> void:
	var nd = _nd()
	_check(_shows == [["knit:scarf:moss"]], "putting it on show is sent: %s" % [_shows])
	var c: Dictionary = nd.rules().claim(NOOK)
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": NOOK, "by": "me", "name": "Mossy Wren",
		"arrangement": c["arrangement"], "shelf": null, "show": ["knit:scarf:moss"] },
		{ "nook": 5, "by": "friend", "name": "Fern Hollow", "arrangement": { "cushion": "lilac" }, "shelf": null,
		"show": ["knit:throw:gold", "knit:mittens:river"] }], "freed": [] })
	_check(nd.view().shown(NOOK).contains("show_knit:scarf:moss"), "the scarf on show in our nook: %s" % nd.view().shown(NOOK))
	var stones: Array = nd.view().nodes(NOOK).filter(func(n: Node) -> bool: return String(n.get_meta("piece", "")) == "show_knit:scarf:moss")
	_check(stones.size() == 1 and stones[0].get_child_count() == 1, "on a little stone")
	if stones.size() == 1:
		var tint: Color = (stones[0].get_child(0) as Sprite2D).modulate
		_check(tint.is_equal_approx(_ad().activities().tint("knit:scarf:moss")), "tinted with its yarn")
	_world._player.position = nd.rules().position_of(5) + Vector2(0, 80)
	nd.examine(5)
	_check(_world._hint.text.contains("Set out on little stones by the door: a little gold throw and a pair of river mittens"), "a friend's nook names what's on show: %s" % _world._hint.text)
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "look": {},
		"activity": "knit:throw:gold" })
	var fx := _friend.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.kind == "knit" and fx._color.is_equal_approx(_ad().activities().tint("knit:throw:gold")), "a friend knitting: needles and gold yarn")


func _whittle_checks() -> void:
	var ad = _ad()
	# (a log bench in the armchair's place)
	var arr: Dictionary = (_nd().rules().claim(NOOK)["arrangement"] as Dictionary).duplicate()
	arr["cushion"] = "bench"
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": NOOK, "by": "me", "name": "Mossy Wren",
		"arrangement": arr, "shelf": null, "show": _nd().rules().claim(NOOK)["show"] }], "freed": [] })
	_world._player.position = _nd().rules().position_of(NOOK) + Vector2(0, 10)
	_world._seat_dir.sit_on(_nd().seat_index(NOOK, "bench"))
	_world._player.refresh_seat()
	ad._look()
	_check(ad.settled() == "bench", "on our bench now")
	ad.open_choices()
	var p = _sheet(NookActivityPanel)
	if p == null:
		_check(false, "the sheet opens")
		return
	p._choose("whittle")
	var species: String = _world._companion.current_form_species()
	var choices: Array = p.whittle_choices()
	var keys: Array = choices.map(func(c: Dictionary) -> String: return c["key"])
	_check(p._heading.text == "Whittling" and keys.has("owl") and keys.has("mushroom") and keys.has("sleepwalker"), "Whittle: an owl, a toadstool, the Sleepwalker: %s" % [keys])
	var animal := species in ["fox", "cat", "rabbit", "bird", "wolf"]
	_check(not animal or (keys[0] == species and String(choices[0]["pill"]).begins_with("Your companion")), "our companion as it is now, first (%s)" % species)
	_check(not (keys.has("cat") and species != "cat") and not (keys.has("wolf") and species != "wolf"), "not the animals it isn't wearing")
	p._subject = "owl"
	p._show_whittle()
	_check(p._note.text.contains("A little carved owl"), "it says what: %s" % p._note.text)
	p._make("whittle:owl")


func _whittled_checks() -> void:
	var ad = _ad()
	_check(ad.activity() == "whittle:owl" and _work[-1] == ["start", "whittle:owl"], "whittling an owl, the server asked")
	var fx := _world._player.get_node_or_null("NookActivity") as NookActivityFx
	_check(fx != null and fx.kind == "whittle", "a knife and a bit of wood in our lap")
	_check(_world._hint.text.contains("Curls of wood"), "a word: %s" % _world._hint.text)
	_check(String(ad.place_action().get("verb", "")) == "Stop", "Use says Stop")
	_check(ad.progress_view().visible and ad.progress_view().words() == "Carved owl, about 3 min to go", "whittling has the bar too: %s" % ad.progress_view().words())
	for part in ["pile", "piece", "knife"]:
		_check((fx._p[part] as Sprite2D).texture != null and (fx._p[part] as Sprite2D).visible, "the %s, a picture" % part)
	fx.progress = 0.05
	fx._process(0.1)
	var rough: Rect2 = (fx._p["piece"] as Sprite2D).region_rect
	fx.progress = 0.8
	fx._process(0.1)
	_check((fx._p["piece"] as Sprite2D).region_rect != rough, "the wood turns into the owl as it goes")
	var knife: Vector2 = (fx._p["knife"] as Sprite2D).position
	fx._process(0.3)
	_check((fx._p["knife"] as Sprite2D).position != knife, "and the knife moves")
	# the connection dropped while we sat: the server has stopped counting, and is asked to go on
	var asked := _work.size()
	_net._dispatch("nook_work", { "made": { "knit:scarf:moss": 1 }, "wip": { "whittle:owl": 90000 }, "on": null, "done_ms": 0, "need_ms": 0 })
	_check(ad.activity() == "whittle:owl", "back after the connection dropped: still whittling")
	for k in 40:
		ad.update(0.05)
	_check(_work.size() == asked + 1 and _work[-1] == ["start", "whittle:owl"], "and the server asked to go on from there: %s" % [_work.slice(asked)])
	_net._dispatch("nook_work_refused", { "reason": "not_working" })
	_check(ad.activity() == "whittle:owl", "told it isn't counting: we don't lose the piece")
	for k in 40:
		ad.update(0.05)
	_check(_work.size() == asked + 2 and _work[-1] == ["start", "whittle:owl"], "but ask again")
	_net._dispatch("nook_work", { "made": { "knit:scarf:moss": 1 }, "wip": { "whittle:owl": 90000 }, "on": "whittle:owl", "done_ms": 90000, "need_ms": 180000 })
	_net._dispatch("nook_work", { "made": { "knit:scarf:moss": 1, "whittle:owl": 1 }, "wip": {}, "on": null,
		"done_ms": 0, "need_ms": 0, "made_key": "whittle:owl", "put_out": "whittle:owl" })
	_check(ad.activity() == "" and _world._hint.text.contains("There: a little carved owl") and _world._hint.text.contains("by your door"), "finished, and where it is: %s" % _world._hint.text)
	_world._player.stand_up()
	var nd = _nd()
	_world._player.position = nd.rules().position_of(NOOK)
	nd._look(true)
	nd.open_arrange(NOOK)
	var p = _sheet(NookPanel)
	if p == null:
		_check(false, "the arrange sheet opens")
		return
	var pills: Array = p.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Carved owl")
	_check(pills.size() == 1, "On show offers the carved owl")
	p._toggle_show("whittle:owl")
	p.close()
	_check(_shows[-1] == ["knit:scarf:moss", "whittle:owl"], "the scarf and the owl, on show together: %s" % [_shows[-1]])
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": NOOK, "by": "me", "name": "Mossy Wren",
		"arrangement": nd.rules().claim(NOOK)["arrangement"], "shelf": null, "show": ["knit:scarf:moss", "whittle:owl"] }], "freed": [] })
	var owl: Array = nd.view().nodes(NOOK).filter(func(n: Node) -> bool: return String(n.get_meta("piece", "")) == "show_whittle:owl")
	_check(owl.size() == 1 and (owl[0].get_child(0) as Sprite2D).modulate == Color.WHITE, "the owl on its stone, as carved")


func _watch_checks() -> void:
	var ad = _ad()
	var nd = _nd()
	var arr: Dictionary = (nd.rules().claim(NOOK)["arrangement"] as Dictionary).duplicate()
	arr["rest"] = "hammock"
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": NOOK, "by": "me", "name": "Mossy Wren",
		"arrangement": arr, "shelf": null, "show": [] }], "freed": [] })
	_tap_seat(NOOK, "hammock")
	_check(ad.settled() == "hammock" and _world._player.seat_index() == nd.seat_index(NOOK, "hammock"), "a tap on our own hammock lies us in it")
	var hp = _sheet(NookActivityPanel)
	var hk: Array = (hp.offered as Array).map(func(k: Dictionary) -> String: return k["key"]) if hp != null else []
	_check(hk == ["read", "watch"], "with the sheet open on Read and Watch the night: %s" % [hk])
	if hp != null:
		hp.queue_free()
	ad._sheet = null
	var offered: Array = ad.activities().offered("hammock").map(func(k: Dictionary) -> String: return k["key"])
	_check(offered.has("watch") and offered.has("read") and not offered.has("knit"), "in the hammock: watch or read (%s)" % [offered])
	var chair: Array = ad.activities().offered("cushion").map(func(k: Dictionary) -> String: return k["key"])
	_check(not chair.has("watch"), "(in the armchair, under the roof, there's no watching the night)")
	ad.odd_kind = func() -> String: return "sleepwalker"
	# a lantern-whale swimming over the wood, and the Sleepwalker near
	var whale = load("res://scripts/presentation/lantern_whale_view.gd").new()
	_world.add_child(whale)
	var now: int = _net.server_unix_ms()
	whale.swim(now - 20000, now + 500000)
	ad.whale_view = func() -> Node: return whale
	var sv = load("res://scripts/presentation/sleepwalker_view.gd").new()
	sv.setup(((_world._world_data["hangout"] as Dictionary)["odd_nights"] as Dictionary).get("sleepwalker", {}))
	var walker_at: Vector2 = _world._player.position + Vector2(90, -60)
	ad.walker_state = func() -> Dictionary: return { "pos": walker_at }
	ad.walker_view = func() -> Node: return sv
	ad.start("watch")
	_check(ad.activity() == "watch" and _world._presence_dir.local_activity() == "watch", "watching the night, and friends are told")
	_check(_world._player.get_node_or_null("NookActivity") == null, "nothing in our hands")
	_check(_world._hint.text.contains("Lie back") and _world._hint.text.contains("walking in its sleep"), "a word, and the Sleepwalker's out: %s" % _world._hint.text)
	ad.update(0.3)
	var nv = ad.night_view()
	var w = ad.watch()
	_check(nv != null and nv.visible and w.lid() > 0.0 and w.lid() < 1.0 and not w.sky_on() and _world._scenery.visible, "the eyes start to close on the wood (%.2f)" % w.lid())
	ad.update(0.5)
	_check(w.sky_on() and w.lid() == 1.0 and not _world._world_art.visible and not _world._scenery.visible and nv._root.visible, "shut: the sky has come in behind them, the world under it not drawn")
	_check(nv._lids.visible, "the lids over it")
	var seen := false
	for k in 300:
		ad.update(1.0 / 30.0)
		seen = seen or nv.star_showing()
	_check(w.full() and w.lid() == 0.0 and nv.visible and not nv._lids.visible, "open: the night sky, first person, nothing over it")
	_check(not _world._world_art.visible and not _world._scenery.visible, "the world under it isn't drawn")
	_check(nv._sil.size() >= 1 and nv._sil.size() <= 5, "a few trees frame its edges (%d)" % nv._sil.size())
	_check(nv._sil.all(func(sd: Dictionary) -> bool: return sd["to"] == sd["crown"] and NookWatch.trunk_showing(sd, nv.half_size()) > 0.0),
		"every crown sits on its own trunk, some of it showing")
	_check(nv.whale() != null and nv.whale().is_swimming(), "the lantern-whale swims over")
	_check(nv._walker.visible, "the Sleepwalker passes over the treetops")
	_check(not _world._camera._cinematic, "the world's camera is left alone")
	# a shooting star, soon after the eyes open (within the spec's first range): drawn in the sky while it crosses
	for k in 30 * 8:
		ad.update(1.0 / 30.0)
		seen = seen or nv.star_showing()
	_check(seen and w.stars_seen() >= 1 and ad._star_said and ad.activities().line("watch_star") == "A shooting star.", "a shooting star, with a quiet word the first time (%d %s %s [%s])" % [w.stars_seen(), seen, ad._star_said, ad.activities().line("watch_star")])
	_check(String(ad.place_action().get("verb", "")) == "Stop", "Use says Stop")
	ad.place_use()
	_check(ad.activity() == "" and _world._hint.text.contains("open them on the wood"), "Stop: %s" % _world._hint.text)
	ad.update(0.3)
	_check(w.sky_on() and w.lid() > 0.0 and w.lid() < 1.0 and nv._lids.visible, "the eyes close on the sky")
	ad.update(0.6)
	_check(not w.sky_on() and w.lid() > 0.5 and _world._world_art.visible and _world._scenery.visible and not nv._root.visible, "shut: the world is back behind them")
	whale.queue_free()
	sv.free()
	ad.walker_state = func() -> Dictionary: return {}


func _watch_home_checks() -> void:
	var ad = _ad()
	ad.update(10.0)
	ad.update(0.1)
	_check(not ad.watch().active() and not ad.night_view().visible, "back: the ordinary view")
	_check(_world._world_art.visible and _world._scenery.visible, "the world drawn")
	_check(_world._player.is_sitting(), "still lying in the hammock")
	ad.start("watch")
	ad.update(30.0)
	_world._player.stand_up()
	ad.update(10.0)
	ad.update(0.1)
	_check(ad.activity() == "" and not ad.watch().active() and _world._scenery.visible, "standing up brings it back too")
	_net.emit_signal("identity_received", "friend", { "name": "Fern Hollow", "companion_look": {}, "look": {}, "activity": "watch" })
	var comp = _world._presence_dir.peer_companion("friend")
	_check(_friend.get_node_or_null("NookActivity") == null and (comp == null or comp.is_resting()), "a friend watching: nothing in their hands, their companion lying down")


# ── helpers ──

## Walk up to cottage `i`'s chair (inside) or hammock (outside), and tap its bubble.
func _tap_seat(i: int, part: String) -> void:
	var nd = _nd()
	var c: Vector2 = nd.rules().position_of(i)
	_world._player.position = c + (Vector2(-20, 0) if part == "seat" else Vector2(87, 50))
	nd._look(true)
	nd.update(1.0)
	nd.update(1.0)
	nd.on_entry(nd.entry(i, part))
	_world._player.refresh_seat()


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
