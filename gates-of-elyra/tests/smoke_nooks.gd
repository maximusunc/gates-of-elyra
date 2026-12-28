extends SceneTree
## Headless smoke test for DOZEWOOD's nooks, the tree-hollow cottages (docs/dozewood-replay-design.md, "Third pass", F,
## and "Nook cottages, as built"; issue #186). Loads the real World scene from the fixture and, standing in for the
## server with its own messages, checks:
##   * fourteen cottages round the edge of the wood, each on the examine list, each with its floor drawn, a dark doorway
##     and an empty peg (no lit windows, no tag), all free, each with its neighbouring tree for the hammock;
##   * EVERY THING TO DO IS A BUBBLE naming it (third pass): from a little way off a free cottage, nothing; by its door
##     the bubble says "Make it yours" (and Use, the same), a tap asks the server; nothing changes until it says;
##   * the server's `nooks` lights the windows and hangs our tag, with a moss armchair inside, the hammock outside and
##     the little plan on the back wall;
##   * walking in, the trunk and crown lift away (the cutaway) and the room shows; by the chair the bubble says "Settle
##     in", by the plan "Arrange" (one at a time, whichever is nearer; the use button's ordinary "Sit" leaves the chair to
##     its bubble); a tap on the plan opens the arrange sheet; choosing a jar lamp, a shelf and a fern sends the whole
##     arrangement (checked against the authored list); the server's echo furnishes it;
##   * a tap on our chair sits us down AND opens the settle-in sheet; outside, the cutaway closes and the hammock's bubble
##     says "Settle in" too: a tap lies us down (its front lip over us) with the sheet open on Read and Watch the night;
##     a log bench in the chair's place switches the seats; behind the crown, it fades;
##   * a friend's cottage arrives lit and furnished, examining it reads their name and what's on its shelf; inside, its
##     chair says "Sit" and only sits us (no sheet), its plan doesn't prompt (tapped, it reads as theirs), its hammock
##     says "Lie down"; a seat tapped from afar says to come closer;
##   * claiming another asks first (the door's bubble then says "Move here"), then moves us: the old cottage is let go
##     (dark again) and the new one is ours;
##   * examining ours from outside opens the sheet with just "Let it go"; from the plan, "Let it go" asks the server
##     once, and when it frees the cottage (`freed`) it says so, it goes dark and its door offers it again;
##   * a friend's cottage let go is dark and bare again; the join's whole list and a rebuilt world pick it all up again;
##     a refusal says why.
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


## Stand at `off` from cottage `i`'s middle and let the director look (and the cutaway ease all the way).
func _stand(i: int, off: Vector2) -> void:
	var nd = _nd()
	_world._player.position = nd.rules().position_of(i) + off
	nd._look(true)
	nd.update(1.0)
	nd.update(1.0)
	_world._seat_dir._ask(true)


func _seat_verb() -> String:
	return String(_world._seat_dir.place_action().get("verb", ""))


## What the examine bubble says where we stand ("" none): the nearest thing's prompt.
func _bubble() -> String:
	_world._invalidate_nearest()
	var k: int = _world._nearest_interactable()
	return String(_world._interactables[k].get("prompt", "Examine")) if k >= 0 else ""


## Tap the bubble (as the player would).
func _tap() -> void:
	_world._invalidate_nearest()
	_world._try_interact()


func _sheet_open() -> bool:
	return _world._nook_act_dir._sheet_open()


func _close_sheet() -> void:
	var sh = _world._nook_act_dir._sheet
	if sh != null and is_instance_valid(sh):
		sh.queue_free()
	_world._nook_act_dir._sheet = null


func _layout_checks() -> void:
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_net._my_id = "me"
	var nd = _nd()
	_check(nd.active(), "Dozewood has nooks")
	var r: NookRules = nd.rules()
	_check(r.size() == 14, "fourteen cottages (%d)" % r.size())
	var entries: Array = _world._interactables.filter(func(e: Dictionary) -> bool: return e.has("nook"))
	_check(entries.size() == r.size() * 4, "each has four things to tap: its door, its plan, its chair, its hammock (%d)" % entries.size())
	var parts := {}
	for e in entries:
		parts[String(e["part"])] = int(parts.get(String(e["part"]), 0)) + 1
	_check(parts == { "door": 14, "plan": 14, "seat": 14, "hammock": 14 }, "one of each per cottage: %s" % [parts])
	var floors: Array = _world._world_art._interactables.filter(func(it: Dictionary) -> bool: return String(it.get("type", "")) == "dz_cottage_floor")
	_check(floors.size() == r.size() and _world._world_art._prop_base.has("dz_cottage_floor"), "each has its floor (drawn)")
	var all_free := true
	for i in r.size():
		var sh: Dictionary = nd.view().shell(i)
		all_free = all_free and r.is_free(i) and nd.view().shown(i) == "free" and sh.has("trunk") \
			and not (sh["lit"] as CanvasItem).visible and not (sh["tag"] as CanvasItem).visible
	_check(all_free, "all free: a dark doorway and an empty peg")
	var cold := true
	for i in r.size():
		var f = nd.view().fire(i)
		cold = cold and f != null and not f.lit() and f.warmth() == 0.0 and not f.is_processing() \
			and f.position.distance_to(r.position_of(i) + Vector2(44, 66)) < 0.5
	_check(cold, "a cold fire pit in front of each: no flames, nothing running")
	var trees: Array = _world._world_data.get("trees", [])
	var with_tree := 0
	for i in r.size():
		var t := r.position_of(i) + Vector2(122, 16)
		for tr in trees:
			if Vector2(float(tr[0]), float(tr[1])).distance_to(t) < 1.0:
				with_tree += 1
				break
	_check(with_tree == r.size(), "each has a tree beside it for a hammock (%d)" % with_tree)
	var fire: Vector2 = WorldData.to_vec2(_world._world_data["hangout"]["fire"]["center"])
	var near_edge := true
	for i in r.size():
		var p := r.position_of(i)
		near_edge = near_edge and (absf(p.x) > 1000.0 or absf(p.y) > 700.0) and p.distance_to(fire) > 300.0
	_check(near_edge, "they stand round the edge of the wood")
	nd.send_claim = func(i: int) -> void: _claims.append(i)
	nd.send_arrange = func(i: int, arr: Dictionary) -> void: _arranged.append([i, arr])
	nd.send_release = func() -> void: _released += 1
	_stand(2, Vector2(30, 70))


func _claim_checks() -> void:
	var nd = _nd()
	_check(_bubble() == "" and nd.place_action().is_empty(), "a little way off a free cottage: no bubble, nothing offered (%s)" % _bubble())
	nd.examine(2)
	_check(_claims.is_empty() and _world._hint.text.contains("Come up to the door"), "examining it from there says to come up to the door: %s" % _world._hint.text)
	_stand(2, Vector2(0, 50))
	_check(_bubble() == "Make it yours", "by its door the bubble says Make it yours: %s" % _bubble())
	_world._process(0.0)
	_check(_world._examine_prompt._button.text == "Make it yours", "the bubble on screen says so: %s" % _world._examine_prompt._button.text)
	var a: Dictionary = nd.place_action()
	_check(String(a.get("verb", "")) == "Make it yours" and int(a.get("rank", 0)) == 3, "Use offers the same: %s" % [a])
	_world._fishing_dir._refresh_place()
	_check(_world._fishing_dir._place_owner == nd, "it takes the use button")
	_tap()
	_check(_claims == [2], "a tap asks the server for that cottage")
	_check(nd.rules().is_free(2) and nd.view().shown(2) == "free", "nothing changes until the server says")
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 2, "by": "me", "name": "Mossy Wren", "claimed": true,
		"arrangement": { "cushion": "moss", "lamp": "none", "rest": "hammock", "shelf": "none", "pot": "none" }, "shelf": null }], "freed": [] })


func _claimed_checks() -> void:
	var nd = _nd()
	_check(nd.mine() == 2, "it's ours")
	_check(nd.view().shown(2) == "tag|plan|armchair_moss|hammock", "a moss armchair inside, the plan on the wall, the hammock outside: %s" % nd.view().shown(2))
	var sh: Dictionary = nd.view().shell(2)
	_check((sh["lit"] as CanvasItem).visible and (sh["tag"] as CanvasItem).visible, "its windows lit and our tag by the door")
	_check(_world._hint.text.contains("This little house is yours") and _world._hint.text.contains("plan"), "it says so, and where the plan is: %s" % _world._hint.text)
	_check(_world._hint.text.contains("Let it go when you leave"), "the first time, with a gentle word about sharing: %s" % _world._hint.text)
	var f = nd.view().fire(2)
	_check(f.lit() and f.warmth() > 0.0 and f.is_processing() and not nd.view().fire(3).lit(), "its fire pit catches (%.2f)" % f.warmth())
	var ci: int = nd.seat_index(2, "cushion")
	_check(ci >= 0 and PlayerView.seats.is_enabled(ci) and PlayerView.seats.is_enabled(nd.seat_index(2, "hammock")), "the armchair and the hammock are seats")
	_check(not PlayerView.seats.is_enabled(nd.seat_index(2, "bench")), "no bench")
	_check(_bubble() == "Examine" and nd.place_action().is_empty(), "by the door of our own, just Examine, and nothing on Use (%s)" % _bubble())
	# inside (and some while since the claim, so our companion notices it's home)
	nd._last_home = -1000.0
	nd._was_home = false
	_stand(2, Vector2(0, 8))
	_check(nd.view().cut(2) == 1.0 and not (sh["trunk"] as CanvasItem).visible, "walking in, the trunk and crown lift away")
	_check((sh["back"] as CanvasItem).visible and (sh["strip"] as CanvasItem).visible, "and the room shows: its back wall, the front cut low")
	var plan_shown := false
	for n in nd.view().nodes(2):
		if String((n as Node).get_meta("piece", "")) == "plan":
			plan_shown = (n as CanvasItem).visible
	_check(plan_shown, "the plan on the back wall")
	_check(_world._hint.text.contains("pleased to be home"), "our companion is pleased: %s" % _world._hint.text)
	_check(_bubble() == "Settle in" and _seat_verb() == "", "in the room, nearest the chair, its bubble says Settle in (the use button's own Sit leaves it be): %s" % _bubble())
	_check(String(nd.place_action().get("verb", "")) == "Settle in", "and Use offers the same")
	_check(nd.skip_entry(nd.entry(2, "door")) and nd.skip_entry(nd.entry(2, "hammock")), "inside, the door and the hammock don't prompt")
	_stand(2, Vector2(30, -14))
	_check(_bubble() == "Arrange", "nearer the plan, its bubble says Arrange: %s" % _bubble())
	_check(String(nd.place_action().get("verb", "")) == "Arrange", "and Use offers the same")


func _arrange_checks() -> void:
	var nd = _nd()
	_tap()
	var panel = nd._panel
	_check(panel != null and is_instance_valid(panel) and panel.can_arrange, "a tap on the plan opens the arrange sheet")
	if panel == null:
		return
	_check(panel._list.get_child_count() > 3, "it lists the slots")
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
	var inside_shown := true
	for n in nd.view().nodes(2):
		if bool((n as Node).get_meta("inside", false)):
			inside_shown = inside_shown and (n as CanvasItem).visible
	_check(inside_shown, "the room's furnishings show while we're in it")
	# the armchair: a tap sits us down and opens the settle-in sheet
	_stand(2, Vector2(-20, 0))
	_check(_bubble() == "Settle in", "by the armchair: Settle in")
	_tap()
	_check(_world._player.is_sitting() and _world._player.seat_index() == nd.seat_index(2, "cushion"), "a tap sits us in our armchair")
	_check(_sheet_open() and _world._nook_act_dir.settled() == "cushion", "and the settle-in sheet is open")
	var keys: Array = (_world._nook_act_dir._sheet.offered as Array).map(func(k: Dictionary) -> String: return String(k["key"]))
	_check(keys == ["read", "knit", "whittle"], "offering what the chair allows: %s" % [keys])
	nd._look(true)
	_check(_bubble() != "Arrange" and _bubble() != "Settle in" and nd.place_action().is_empty(), "while we sit, no cottage bubbles (%s)" % _bubble())
	_close_sheet()
	_check(String(_world._nook_act_dir.place_action().get("verb", "")) == "Settle in", "sheet closed, Use still says Settle in")
	_world._player.stand_up()
	# outside, the hammock
	_stand(2, Vector2(87, 50))
	var sh: Dictionary = nd.view().shell(2)
	_check(nd.view().cut(2) == 0.0 and (sh["trunk"] as CanvasItem).visible and not (sh["back"] as CanvasItem).visible, "outside again, the cottage closes up")
	var inside_hidden := true
	for n in nd.view().nodes(2):
		if bool((n as Node).get_meta("inside", false)):
			inside_hidden = inside_hidden and not (n as CanvasItem).visible
	_check(inside_hidden, "and its room's furnishings aren't drawn")
	_check(_bubble() == "Settle in" and _seat_verb() == "", "by the hammock its bubble says Settle in: %s" % _bubble())
	var hi: int = nd.seat_index(2, "hammock")
	_tap()
	_check(_world._player.is_sitting() and _world._player.seat_index() == hi, "a tap lies us in our own hammock")
	var hkeys: Array = (_world._nook_act_dir._sheet.offered as Array).map(func(k: Dictionary) -> String: return String(k["key"])) if _sheet_open() else []
	_check(hkeys == ["read", "watch"], "with the sheet open on Read and Watch the night: %s" % [hkeys])
	_close_sheet()
	_world._seat_dir._show_fronts()
	var front: Sprite2D = nd.view().front(2)
	_check(front != null and front.visible, "its front lip comes over us")
	_world._player.stand_up()
	# behind the crown, it fades
	_stand(2, Vector2(10, -80))
	_check((sh["crown"] as CanvasItem).modulate.a < 0.6 and (sh["trunk"] as CanvasItem).modulate.a > 0.99, "behind the crown, it fades (%.2f)" % (sh["crown"] as CanvasItem).modulate.a)
	_stand(2, Vector2(10, 90))
	_check((sh["crown"] as CanvasItem).modulate.a > 0.99, "and comes back")
	# a log bench in the armchair's place
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 2, "by": "me", "name": "Mossy Wren",
		"arrangement": { "cushion": "bench", "lamp": "jar", "rest": "hammock", "shelf": "shelf", "pot": "fern" },
		"shelf": { "label": "a hedge seed", "color": [0.4, 0.7, 0.4] } }], "freed": [] })
	_check(not PlayerView.seats.is_enabled(nd.seat_index(2, "cushion")) and PlayerView.seats.is_enabled(nd.seat_index(2, "bench")), "a log bench in the armchair's place: the bench is the seat")


func _friend_checks() -> void:
	var nd = _nd()
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 5, "by": "friend", "name": "Dusky Owl",
		"arrangement": { "cushion": "amber", "lamp": "paper", "rest": "hammock", "shelf": "shelf", "pot": "sleepbud" },
		"shelf": { "label": "an answering stone", "color": [0.8, 0.5, 0.3] } }], "freed": [] })
	var key: String = nd.view().shown(5)
	_check(key.begins_with("tag") and key.contains("armchair_amber") and key.contains("hammock") and key.contains("lamp_paper"), "a friend's cottage arrives furnished: %s" % key)
	_check(nd.view().nodes(5).size() >= 5, "its pieces stand in the scenery (%d)" % nd.view().nodes(5).size())
	_check((nd.view().shell(5)["lit"] as CanvasItem).visible, "its windows lit")
	_stand(5, Vector2(60, 70))
	nd.examine(5)
	_check(_world._hint.text.contains("Dusky Owl's nook") and _world._hint.text.contains("an answering stone"), "examining it reads their name and its shelf: %s" % _world._hint.text)
	_check(_claims.size() == 1 and (nd._panel == null or not is_instance_valid(nd._panel) or nd._panel.nook == 2), "it isn't ours to claim or arrange")
	_stand(5, Vector2(0, 8))
	_check(_bubble() == "Sit", "inside, their chair's bubble says Sit: %s" % _bubble())
	_stand(5, Vector2(30, -14))
	_check(_bubble() != "Arrange" and nd.place_action().get("verb", "") != "Arrange", "their plan doesn't prompt (%s)" % _bubble())
	nd.on_entry(nd.entry(5, "plan"))
	_check(_world._hint.text.contains("Dusky Owl's plan") and (nd._panel == null or not is_instance_valid(nd._panel) or nd._panel.nook != 5), "tapped, it reads as theirs: %s" % _world._hint.text)
	_stand(5, Vector2(-20, 0))
	_tap()
	_check(_world._player.is_sitting() and _world._player.seat_index() == nd.seat_index(5, "cushion"), "anyone may walk in and sit: a tap, in their armchair")
	_check(not _sheet_open(), "and nothing more (no sheet)")
	_world._player.stand_up()
	_stand(5, Vector2(87, 50))
	_check(_bubble() == "Lie down", "their hammock's bubble says Lie down: %s" % _bubble())
	_stand(5, Vector2(-160, 120))
	nd.on_entry(nd.entry(5, "seat"))
	_check(not _world._player.is_sitting() and _world._hint.text.contains("closer"), "tapped from afar, a seat says to come closer: %s" % _world._hint.text)


func _move_checks() -> void:
	var nd = _nd()
	_stand(9, Vector2(0, 50))
	_tap()
	_check(_claims.size() == 1 and _world._hint.text.contains("let the other go"), "claiming another asks first: %s" % _world._hint.text)
	_check(_bubble() == "Move here" and String(nd.place_action().get("verb", "")) == "Move here", "and the bubble (and Use) says Move here: %s" % _bubble())
	nd.place_use()
	_check(_claims == [2, 9], "asking again moves us")
	_net._dispatch("nooks", { "full": false, "nooks": [{ "nook": 9, "by": "me", "name": "Mossy Wren", "claimed": true,
		"arrangement": { "cushion": "bench", "lamp": "jar", "rest": "hammock", "shelf": "shelf", "pot": "fern" },
		"shelf": { "label": "a hedge seed", "color": [0.4, 0.7, 0.4] } }], "freed": [2] })
	_check(nd.mine() == 9 and nd.rules().is_free(2) and nd.view().shown(2) == "free", "the old cottage is let go, dark again")
	_check(not PlayerView.seats.is_enabled(nd.seat_index(2, "bench")) and not PlayerView.seats.is_enabled(nd.seat_index(2, "hammock")), "and its seats are gone")
	_check(_world._hint.text.contains("hang it here") and not _world._hint.text.contains("Let it go when"), "it says so (the courtesy word only the first time): %s" % _world._hint.text)
	_check(nd.view().shown(9).contains("bench") and nd.view().shown(9).contains("pot_fern"), "laid out as we had it: %s" % nd.view().shown(9))
	var old_fire = nd.view().fire(2)
	_check(not old_fire.lit() and old_fire.warmth() > 0.5 and nd.view().fire(9).lit(), "the old one's fire dies down gently (%.2f); the new one's catches" % old_fire.warmth())
	_net._dispatch("nook_refused", { "nook": 3, "reason": "taken" })
	_check(_world._hint.text.contains("just made that one"), "a refusal says why: %s" % _world._hint.text)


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
	_stand(9, Vector2(70, 60))
	nd.examine(9)
	var panel = nd._panel
	_check(panel != null and is_instance_valid(panel) and not panel.can_arrange, "examining ours from outside opens the sheet without the slots")
	if panel == null:
		return
	var buttons := _sheet_buttons(panel)
	_check("Let it go" in buttons and not ("Hammock" in buttons), "it offers only Let it go (and Done): %s" % [buttons])
	panel.queue_free()   # (closing fades over 0.15 s; headless frames are quicker than real time)


func _release_checks() -> void:
	var nd = _nd()
	_stand(9, Vector2(30, -14))
	_tap()
	var panel = nd._panel
	_check(panel != null and is_instance_valid(panel) and panel.can_arrange, "from the plan, Arrange opens the full sheet")
	if panel == null:
		return
	_check("Let it go" in _sheet_buttons(panel), "with Let it go at its foot")
	panel._release()
	_check(_released == 1 and _arranged.size() == 1, "one tap asks the server to let it go (nothing else sent)")
	nd.release()
	_check(_released == 1, "and only once while it answers")
	_check(nd.mine() == 9, "still ours until the server says")
	_net._dispatch("nooks", { "full": false, "nooks": [], "freed": [9] })
	_check(nd.mine() == -1 and nd.rules().is_free(9) and nd.view().shown(9) == "free", "let go: dark again")
	_check(not (nd.view().shell(9)["tag"] as CanvasItem).visible, "our tag gone from its peg")
	_check(_world._hint.text.contains("free for someone else"), "it says so: %s" % _world._hint.text)
	_check(not PlayerView.seats.is_enabled(nd.seat_index(9, "bench")), "its seats are gone")
	_stand(9, Vector2(0, 50))
	_check(_bubble() == "Make it yours" and String(nd.place_action().get("verb", "")) == "Make it yours", "and its door offers it again: %s" % [nd.place_action()])


func _friend_freed_checks() -> void:
	var nd = _nd()
	_check(not nd.rules().is_free(5), "a friend's cottage is still theirs")
	_net._dispatch("nooks", { "full": false, "nooks": [], "freed": [5] })
	_check(nd.rules().is_free(5) and nd.view().shown(5) == "free", "when they let it go (or have been gone a while), it's dark again")
	_check(nd.view().nodes(5).is_empty(), "its furnishings gone from the scenery (%d)" % nd.view().nodes(5).size())
	_check(not PlayerView.seats.is_enabled(nd.seat_index(5, "cushion")), "and its armchair no longer a seat")
	_stand(5, Vector2(70, 60))
	nd.examine(5)
	_check(_world._hint.text.contains("Nobody's for now"), "examining it says it's free: %s" % _world._hint.text)


func _join_checks() -> void:
	var nd = _nd()
	_net._dispatch("nooks", { "full": true, "nooks": [{ "nook": 0, "by": "x", "name": "Pale Moth",
		"arrangement": { "rest": "hammock" } }], "freed": [] })
	_check(nd.rules().owned_by("x") == 0 and nd.rules().is_free(9) and nd.rules().is_free(5), "the join's whole list is exactly who has which")
	_check(nd.view().shown(9) == "free" and nd.view().shown(0).contains("hammock"), "drawn so")
	_check(nd.view().fire(0).warmth() == 1.0 and not nd.view().fire(9).lit(), "a cottage held when we arrive has its fire already burning")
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
