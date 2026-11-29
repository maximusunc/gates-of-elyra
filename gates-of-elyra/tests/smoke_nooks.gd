extends SceneTree
## Headless smoke test for DOZEWOOD's nooks (docs/dozewood-replay-design.md, "Third pass", F; issue #186). Loads the real
## World scene from the fixture and, standing in for the server with its own messages, checks:
##   * fourteen nooks round the edge of the wood, each on the examine list, each a dip with an empty hook, all free;
##   * standing in a free one, Use says "Make it yours" (beating Sit) and asks the server; nothing changes until it says;
##   * the server's `nooks` hangs our tag on the crook with a moss cushion, the companion is pleased, the cushion is a seat;
##   * in our own nook, Use says "Arrange" and opens the sheet; choosing a hammock, a jar lamp, a shelf and a fern sends
##     the whole arrangement (checked against the authored list); the server's echo furnishes it;
##   * we can lie in our own hammock (the front lip comes over us), and a hammock put away is a seat no more;
##   * a friend's nook arrives drawn and furnished, examining it reads their name and what's on its shelf, and we can sit
##     on its bench;
##   * claiming another asks first, then moves us: the old nook is let go (its hook empty again) and the new one is ours;
##   * examining our nook from across the glade opens the sheet with just "Let it go"; in it, "Let it go" asks the server
##     once, and when it frees the nook (`freed`) it says so, the hook hangs empty and Use offers "Make it yours" again;
##   * a friend's nook let go (or its owner gone a while: the server frees it the same way) is drawn bare again;
##   * the join's whole list and a rebuilt world pick it all up again; a refusal says why.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_nooks.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const FIXTURE := "res://tests/world_fixtures/dozewood.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _claims: Array = []
var _arranged: Array = []
var _released := 0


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
	# a few frames between steps, so the director's slow look (every 0.25 s) and the sheet's send can run
	if _frames % 20 != 0:
		return false
	_step += 1
	match _step:
		1:
			_layout_checks()
		2:
			_claim_checks()
		3:
			_claimed_checks()
		4:
			_arrange_checks()
		5:
			_arranged_wait()
		6:
			_furnished_checks()
		7:
			_friend_checks()
		8:
			_move_checks()
		9:
			_far_sheet_checks()
		10:
			_release_checks()
		11:
			_friend_freed_checks()
		12:
			_join_checks()
			return _finish()
	return false


func _nd():
	return _world._nook_dir


func _layout_checks() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_net._my_id = "me"
	var nd = _nd()
	_check(nd.active(), "Dozewood has nooks")
	var r: NookRules = nd.rules()
	_check(r.size() == 14, "fourteen nooks (%d)" % r.size())
	var entries: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("nook"))
	_check(entries.size() == r.size(), "each nook can be tapped or examined")
	var dips: Array = _world._world_art._interactables.filter(func(it: Dictionary) -> bool: return String(it.get("type", "")) == "dz_nook")
	_check(dips.size() == r.size() and _world._world_art._prop_base.has("dz_nook"), "each is a mossy dip (drawn)")
	var all_free := true
	for i in r.size():
		all_free = all_free and r.is_free(i) and nd.view().shown(i) == "crook_free"
	_check(all_free, "all free, each with an empty hook")
	var fire: Vector2 = WorldData.to_vec2(_world._world_data["hangout"]["fire"]["center"])
	var near_edge := true
	for i in r.size():
		var p := r.position_of(i)
		near_edge = near_edge and (absf(p.x) > 1000.0 or absf(p.y) > 700.0) and p.distance_to(fire) > 300.0
	_check(near_edge, "they lie round the edge of the wood")
	nd.send_claim = func(i: int) -> void: _claims.append(i)
	nd.send_arrange = func(i: int, arr: Dictionary) -> void: _arranged.append([i, arr])
	nd.send_release = func() -> void: _released += 1
	_world._player.position = r.position_of(2) + Vector2(0, 2)


func _claim_checks() -> void:
	var nd = _nd()
	nd._look(true)
	var a: Dictionary = nd.place_action()
	_check(String(a.get("verb", "")) == "Make it yours" and int(a.get("rank", 0)) == 3, "in a free nook, Use says Make it yours: %s" % [a])
	_world._fishing_dir._refresh_place()
	_check(_world._fishing_dir._place_owner == nd, "it takes the use button")
	nd.place_use()
	_check(_claims == [2], "it asks the server for that nook")
	_check(nd.rules().is_free(2) and nd.view().shown(2) == "crook_free", "nothing changes until the server says")
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 2, "by": "me", "name": "Mossy Wren", "claimed": true,
		"arrangement": { "cushion": "moss", "lamp": "none", "rest": "none", "shelf": "none", "pot": "none" }, "shelf": null }], "freed": [] })


func _claimed_checks() -> void:
	var nd = _nd()
	_check(nd.mine() == 2, "it's ours")
	_check(nd.view().shown(2) == "crook_tag|cushion_moss", "our tag on the crook, a moss cushion: %s" % nd.view().shown(2))
	_check(_world._hint.text.contains("This nook is yours"), "it says so: %s" % _world._hint.text)
	_check(_world._hint.text.contains("Let it go when you leave"), "the first time, with a gentle word about sharing: %s" % _world._hint.text)
	var ci: int = nd.seat_index(2, "cushion")
	_check(ci >= 0 and PlayerView.seats.is_enabled(ci), "the cushion is a seat")
	_check(not PlayerView.seats.is_enabled(nd.seat_index(2, "hammock")) and not PlayerView.seats.is_enabled(nd.seat_index(2, "bench")), "no hammock or bench yet")
	_world._player.position = nd.rules().position_of(2)
	nd._look(true)
	var a: Dictionary = nd.place_action()
	_check(String(a.get("verb", "")) == "Arrange", "in our own nook's middle, Use says Arrange: %s" % [a])


func _arrange_checks() -> void:
	var nd = _nd()
	nd.place_use()
	var panel = nd._panel
	_check(panel != null and is_instance_valid(panel), "the arrange sheet opens")
	if panel == null:
		return
	_check(panel.body.get_child_count() > 3, "it lists the slots")
	panel._choose("rest", "hammock")
	panel._choose("lamp", "jar")
	panel._choose("shelf", "shelf")
	panel._choose("pot", "fern")
	_check(_arranged.is_empty(), "quick taps wait a moment and go as one")


func _arranged_wait() -> void:
	var nd = _nd()
	if nd._panel != null and is_instance_valid(nd._panel):
		nd._panel._process(0.4)   # (headless frames are quicker than real time: let the sheet's moment pass)
	_check(_arranged.size() == 1, "one arrangement sent (%d)" % _arranged.size())
	if _arranged.is_empty():
		return
	var arr: Dictionary = _arranged[0][1]
	_check(_arranged[0][0] == 2 and arr == { "cushion": "moss", "lamp": "jar", "rest": "hammock", "shelf": "shelf", "pot": "fern" }, "the whole arrangement: %s" % [arr])
	nd.arrange(2, { "rest": "throne" })
	_check(_arranged.size() == 1 and _world._hint.text.contains("fit"), "a choice not on the list isn't sent")
	nd._panel.close()
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 2, "by": "me", "name": "Mossy Wren", "arrangement": arr,
		"shelf": { "label": "a hedge seed", "color": [0.4, 0.7, 0.4] } }], "freed": [] })


func _furnished_checks() -> void:
	var nd = _nd()
	var key: String = nd.view().shown(2)
	_check(key.contains("lamp_jar") and key.contains("hammock") and key.contains("shelf") and key.contains("pot_fern") and key.contains("curio"), "furnished: %s" % key)
	var hi: int = nd.seat_index(2, "hammock")
	_check(PlayerView.seats.is_enabled(hi) and String(PlayerView.seats.seat(hi)["pose"]) == "lie", "the hammock is a seat you lie in")
	_world._seat_dir.sit_on(hi)
	_check(_world._player.is_sitting(), "we lie in our own hammock")
	_world._seat_dir._show_fronts()
	var front: Sprite2D = nd.view().front(2)
	_check(front != null and front.visible, "its front lip comes over us")
	_world._player.stand_up()
	# a hammock put away is a seat no more
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 2, "by": "me", "name": "Mossy Wren",
		"arrangement": { "cushion": "moss", "lamp": "jar", "rest": "bench", "shelf": "shelf", "pot": "fern" },
		"shelf": { "label": "a hedge seed", "color": [0.4, 0.7, 0.4] } }], "freed": [] })
	_check(not PlayerView.seats.is_enabled(hi) and PlayerView.seats.is_enabled(nd.seat_index(2, "bench")), "swapped for a bench: the hammock is no longer a seat, the bench is")


func _friend_checks() -> void:
	var nd = _nd()
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 5, "by": "friend", "name": "Dusky Owl",
		"arrangement": { "cushion": "amber", "lamp": "paper", "rest": "bench", "shelf": "shelf", "pot": "sleepbud" },
		"shelf": { "label": "an answering stone", "color": [0.8, 0.5, 0.3] } }], "freed": [] })
	var key: String = nd.view().shown(5)
	_check(key.begins_with("crook_tag") and key.contains("cushion_amber") and key.contains("bench") and key.contains("lamp_paper"), "a friend's nook arrives furnished: %s" % key)
	_check(nd.view().nodes(5).size() >= 4, "its pieces stand in the scenery (%d)" % nd.view().nodes(5).size())
	_world._player.position = nd.rules().position_of(5) + Vector2(60, 0)
	nd.examine(5)
	_check(_world._hint.text.contains("Dusky Owl's nook") and _world._hint.text.contains("an answering stone"), "examining it reads their name and its shelf: %s" % _world._hint.text)
	_check(_claims.size() == 1 and nd._panel == null or not is_instance_valid(nd._panel) or nd._panel.nook == 2, "it isn't ours to claim or arrange")
	var bi: int = nd.seat_index(5, "bench")
	_world._seat_dir.sit_on(bi)
	_check(_world._player.is_sitting() and _world._player.seat_index() == bi, "anyone may sit on its bench")
	_world._player.stand_up()


func _move_checks() -> void:
	var nd = _nd()
	_world._player.position = nd.rules().position_of(9)
	nd._look(true)
	nd.place_use()
	_check(_claims.size() == 1 and _world._hint.text.contains("let the other go"), "claiming another asks first: %s" % _world._hint.text)
	_check(String(nd.place_action().get("verb", "")) == "Move here", "and Use says Move here")
	nd.place_use()
	_check(_claims == [2, 9], "asking again moves us")
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 9, "by": "me", "name": "Mossy Wren", "claimed": true,
		"arrangement": { "cushion": "moss", "lamp": "jar", "rest": "bench", "shelf": "shelf", "pot": "fern" },
		"shelf": { "label": "a hedge seed", "color": [0.4, 0.7, 0.4] } }], "freed": [2] })
	_check(nd.mine() == 9 and nd.rules().is_free(2) and nd.view().shown(2) == "crook_free", "the old nook is let go, its hook empty again")
	_check(not PlayerView.seats.is_enabled(nd.seat_index(2, "bench")) and not PlayerView.seats.is_enabled(nd.seat_index(2, "cushion")), "and its seats are gone")
	_check(_world._hint.text.contains("hang it here") and not _world._hint.text.contains("Let it go when"), "it says so (the courtesy word only the first time): %s" % _world._hint.text)
	_check(nd.view().shown(9).contains("bench") and nd.view().shown(9).contains("pot_fern"), "laid out as we had it: %s" % nd.view().shown(9))
	_net._dispatch("nook_refused", { "nook": 3, "reason": "taken" })
	_check(_world._hint.text.contains("just made that nook"), "a refusal says why: %s" % _world._hint.text)


func _sheet_buttons(panel) -> Array:
	var out: Array = []
	var stack: Array = [panel]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button:
			out.append((n as Button).text)
		stack.append_array(n.get_children())
	return out


func _far_sheet_checks() -> void:
	var nd = _nd()
	_world._player.position = nd.rules().position_of(9) + Vector2(70, 0)
	nd.examine(9)
	var panel = nd._panel
	_check(panel != null and is_instance_valid(panel) and not panel.can_arrange, "examining our nook from further off opens the sheet without the slots")
	if panel == null:
		return
	var buttons := _sheet_buttons(panel)
	_check("Let it go" in buttons and not ("Hammock" in buttons), "it offers only Let it go (and Done): %s" % [buttons])
	panel.queue_free()   # (closing fades over 0.15 s; headless frames are quicker than real time)


func _release_checks() -> void:
	var nd = _nd()
	_world._player.position = nd.rules().position_of(9)
	nd._look(true)
	nd.place_use()
	var panel = nd._panel
	_check(panel != null and is_instance_valid(panel) and panel.can_arrange, "standing in it, Arrange opens the full sheet")
	if panel == null:
		return
	_check("Let it go" in _sheet_buttons(panel), "with Let it go at its foot")
	panel._release()
	_check(_released == 1 and _arranged.size() == 1, "one tap asks the server to let it go (nothing else sent)")
	nd.release()
	_check(_released == 1, "and only once while it answers")
	_check(nd.mine() == 9, "still ours until the server says")
	_net._dispatch("nooks", { "full": false, "nooks": [], "freed": [9] })
	_check(nd.mine() == -1 and nd.rules().is_free(9) and nd.view().shown(9) == "crook_free", "let go: the hook hangs empty")
	_check(_world._hint.text.contains("free for someone else"), "it says so: %s" % _world._hint.text)
	_check(not PlayerView.seats.is_enabled(nd.seat_index(9, "bench")), "its seats are gone")
	nd._look(true)
	_check(String(nd.place_action().get("verb", "")) == "Make it yours", "and it's offered again: %s" % [nd.place_action()])


func _friend_freed_checks() -> void:
	var nd = _nd()
	_check(not nd.rules().is_free(5), "a friend's nook is still theirs")
	_net._dispatch("nooks", { "full": false, "nooks": [], "freed": [5] })
	_check(nd.rules().is_free(5) and nd.view().shown(5) == "crook_free", "when they let it go (or have been gone a while), it's bare again")
	_check(nd.view().nodes(5).size() <= 1, "its furniture gone from the scenery (%d)" % nd.view().nodes(5).size())
	_check(not PlayerView.seats.is_enabled(nd.seat_index(5, "bench")), "and its bench no longer a seat")
	_world._player.position = nd.rules().position_of(5) + Vector2(70, 0)
	nd.examine(5)
	_check(_world._hint.text.contains("Nobody's for now"), "examining it says it's free: %s" % _world._hint.text)


func _join_checks() -> void:
	var nd = _nd()
	_net._dispatch("nooks", { "full": true, "nooks": [{ "nook": 0, "by": "x", "name": "Pale Moth",
		"arrangement": { "rest": "hammock" } }], "freed": [] })
	_check(nd.rules().owned_by("x") == 0 and nd.rules().is_free(9) and nd.rules().is_free(5), "the join's whole list is exactly who has which")
	_check(nd.view().shown(9) == "crook_free" and nd.view().shown(0).contains("hammock"), "drawn so")
	var n_seats: int = PlayerView.seats.size()
	nd.configure(_world._world_data)
	_check(nd.rules().owned_by("x") == 0 and nd.view().shown(0).contains("hammock"), "a rebuilt world picks it up again")
	_check(PlayerView.seats.is_enabled(nd.seat_index(0, "hammock")), "with its seats")
	_check(n_seats > 0, "seats were there (%d)" % n_seats)


func _finish() -> bool:
	if _fails == 0:
		print("ALL NOOK SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("NOOK SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
