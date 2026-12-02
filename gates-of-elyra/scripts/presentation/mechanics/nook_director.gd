class_name NookDirector
extends Node
## YOUR NOOK (Dozewood, docs/dozewood-replay-design.md, "Third pass", F and "Nook cottages"; issue #186): a little
## house that is yours. Fourteen TREE-HOLLOW COTTAGES on the edge of the wood (the spec's `hangout.nooks`), each a great
## old tree with a round doorway and one cosy room; a free one has a dark doorway and an empty peg by the door.
##
## EVERY THING TO DO IS A THING TO TAP: each has its own examine bubble, naming the action (an entry's `prompt`; the
## world controller shows one bubble at a time, for whichever is nearest), and the use button offers the same (it
## mirrors the nearest one's bubble, as the kettle's "Brew" and the chimes' "Ring" offer the place's action):
##   * CLAIM: a free cottage's DOOR says "Make it yours" (from outside, near enough: NookRules.CLAIM_NEAR). We send
##     `nook_claim`; the server gives it to us (one each per world), laid out the way we last had one here, and tells
##     everyone (`nooks`), us included: then its windows light and our tag hangs by the door. If we already have one,
##     the first ask says so (the bubble then says "Move here") and the second moves us. It's ours while we're in the
##     wood, plus 3 minutes after we leave.
##   * ARRANGE: the little PLAN pinned to our own cottage's back wall says "Arrange" (from inside the room): NookPanel, a
##     sheet of fixed slots, each a few authored choices, all free. We send `nook_arrange`. (Someone else's plan is a
##     picture on their wall; it doesn't prompt.)
##   * SIT / SETTLE IN: the chair inside (from inside the room) and the hammock outside (from nearby, outside) say "Sit"
##     / "Lie down", or in our own cottage "Settle in": a tap sits us down there (SeatDirector.sit_on; the seats are
##     SeatLogic seats with `offer: false`, so the use button's ordinary "Sit" leaves them to these bubbles), and in our
##     own it opens NookActivityDirector's sheet at once (`settle`).
##   * LET IT GO: the sheet's "Let it go" (our cottage's door, examined from outside, opens the sheet with just that)
##     sends `nook_release`; the server frees it for everyone at once.
## None of them prompts while we sit.
## SEEING: every claimed cottage is drawn lit and furnished (NookView); examining it reads "<Name>'s nook" (and what's
## on its shelf, and what's on show by the door). Walking in, its trunk and crown lift away (the cutaway) so you see the
## room; behind it, its crown fades. Its seats are added to the world's (SeatLogic.add), on as furnished: anyone may walk
## in and sit. HOME: stepping into your own, your companion is pleased (a delight, now and then).
##
## Cost: every STEP s, and only if you've moved, "which cottage am I at?" (fourteen distances); every frame only while
## you're at one, two point-in-ellipse tests for the cutaway and the crown's fade. The bubbles' words are set only when a
## claim (or a "move here?") changes; sprites are rebuilt only when a claim changes.

const STEP := 0.25
const MOVE := 3.0
const ANSWER_WAIT := 4.0
const CONFIRM_FOR := 10.0      # s the "move here?" question stays open
const NEAR := 170.0            # px from a cottage's middle that you're "at" it (its things prompt, its cutaway watched)
const DOOR_REACH := 30.0       # px from the door's examine point it prompts (so a claim is always within the server's reach)
const SEAT_REACH := 70.0       # px from a seat a tap on it sits you down (nearer than that, or step closer)
const HOME_GAP := 90.0         # s at least between two of the companion's "home again"s
const FRIEND_NEAR := 420.0

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _scenery: Node2D
var _seat_dir: SeatDirector
## The examine list (the world controller's): each nook is on it.
var interactables: Array = []
## How a claim and an arrangement are sent (Net; a test swaps in its own).
var send_claim: Callable = func(i: int) -> void: Net.send_nook_claim(i)
var send_arrange: Callable = func(i: int, arr: Dictionary) -> void: Net.send_nook_arrange(i, arr)
var send_release: Callable = func() -> void: Net.send_nook_release()
## How what's on show is sent (Nook activities; a test swaps in its own), and what we've made (Net's, as last told).
var send_show: Callable = func(keys: Array) -> void: Net.send_nook_show(keys)
var made_now: Callable = func() -> Dictionary: return Net.nook_made()
## Who we are (Net.local_id; a test swaps in its own).
var me: Callable = func() -> String: return Net.local_id()
## Settling in, once a tap on our own chair or hammock has sat us down (NookActivityDirector.settle_in, via the world).
var settle: Callable = func() -> void: pass

var _rules: NookRules = null
var _acts: NookActivities = null   # what can be made here, and the spots to show it (the arrange sheet's "On show")
var _view: NookView = null
var _lines: Dictionary = {}
var _seat_ix: Array = []       # per nook: { kind: seat index }
var _entries: Array = []       # per nook: { door, plan, seat, hammock } its examine entries (the same dictionaries)
var _here := -1                # the cottage we're at (within NEAR of its middle), last time we looked
var _inside := false           # whether we're in its room (the cutaway)
var _was_sitting := false
var _asked_at := Vector2.INF
var _acc := 0.0
var _clock := 0.0
var _wait := 0.0
var _confirm := -1             # the nook we were asked "move here?" about
var _confirm_left := 0.0
var _last_home := -INF
var _was_home := false
var _panel: NookPanel = null
var _releasing := 0.0          # s we still wait for the server to free the nook we let go of
## Whether the courtesy note has been said this session (the first claim says it; later ones don't).
static var _courtesy_said := false


func setup(host: Node, player: PlayerView, companion: CompanionView, scenery: Node2D, seat_dir: SeatDirector) -> void:
	_host = host
	_player = player
	_companion = companion
	_scenery = scenery
	_seat_dir = seat_dir
	Net.nooks_received.connect(_on_nooks)
	Net.nook_refused.connect(_on_refused)


## Read this world's `hangout.nooks` block: draw every nook (each on the examine list), add the seats their furniture
## can make, and show who has which as far as we know (the join's `nooks`, cached in Net). After SeatDirector.configure.
func configure(data: Dictionary) -> void:
	_rules = null
	_here = -1
	_inside = false
	_asked_at = Vector2.INF
	_confirm = -1
	_was_home = false
	_seat_ix = []
	_entries = []
	if _view != null:
		_view.free_all()
		_view = null
	var cfg: Dictionary = (data.get("hangout", {}) as Dictionary).get("nooks", {})
	var r := NookRules.from_spec(cfg)
	if r.size() == 0:
		return
	_rules = r
	_lines = cfg.get("lines", {})
	_acts = NookActivities.from_spec(cfg.get("activities", {}) if cfg.get("activities") is Dictionary else {})
	var centres: Array = []
	var seats_cfg: Dictionary = cfg.get("seats", {}) if cfg.get("seats") is Dictionary else {}
	for i in r.size():
		var c := r.position_of(i)
		centres.append(c)
		# its things to tap, each with its own bubble (the words are set in _label): the door, the plan on the back wall,
		# the chair (armchair or bench, the same place) and the hammock outside
		var ents := {
			"door": _entry(i, "door", c + Vector2(0, r.front - 10.0), "a little house in a tree", DOOR_REACH),
			"plan": _entry(i, "plan", c + r.plan + Vector2(0, -6.0), "a little plan of the room", 0.0),
		}
		var seat_at := _rel(seats_cfg.get("cushion", {}), Vector2(-30, -12))
		# (the chair's bubble points into its back, so it covers as little of the wall's shelf as it can)
		ents["seat"] = _entry(i, "seat", c + seat_at + Vector2(0, 6.0), "a chair", 0.0)
		ents["hammock"] = _entry(i, "hammock", c + _rel(seats_cfg.get("hammock", {}), Vector2(87, 24)), "a hammock", 0.0)
		for k in ents:
			interactables.append(ents[k])
		_entries.append(ents)
	_view = NookView.new()
	_view.setup(_scenery, cfg, centres)
	var seats := _seat_dir.ensure_seats() if _seat_dir != null else PlayerView.seats
	for i in r.size():
		var ix := {}
		if seats != null:
			for sp in r.seat_specs(i):
				var k := seats.add(sp)
				if k >= 0:
					ix[String(sp["kind"])] = k
		_seat_ix.append(ix)
	var st: Variant = Net.nooks_state()
	if st is Array:
		_rules.restore(st)
	for i in r.size():
		_show(i, false)


static func _entry(i: int, part: String, pos: Vector2, label: String, reach: float) -> Dictionary:
	var e := {
		"pos": pos, "label": label, "id": "nook_%d" % i if part == "door" else "nook_%d_%s" % [i, part],
		"tags": ["soft", "made"], "kind": "nook", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {},
		"flare": false, "nook": i, "part": part, "prompt": "Examine",
	}
	if reach > 0.0:
		e["reach"] = reach
	return e


static func _rel(seat: Variant, fallback: Vector2) -> Vector2:
	var v: Variant = (seat as Dictionary).get("at") if seat is Dictionary else null
	return Vector2(float(v[0]), float(v[1])) if v is Array and (v as Array).size() >= 2 else fallback


func active() -> bool:
	return _rules != null


## The pure state (tests).
func rules() -> NookRules:
	return _rules


## The drawing (tests).
func view() -> NookView:
	return _view


## The nook we hold here, or -1.
func mine() -> int:
	return _rules.owned_by(String(me.call())) if _rules != null else -1


## Whether we're in cottage `i`'s room right now.
func is_inside(i: int) -> bool:
	return _inside and _here == i


## Whether one of the cottages' examine entries shouldn't prompt right now (the world's nearest-thing scan asks; the
## answer only changes when we move, sit or stand, or a claim changes, and each of those asks the scan again): a door
## from inside its room; the plan only from inside our own; the chair only from inside its room, furnished; the hammock
## only from outside, near its cottage, hung; none of the others while we sit.
func skip_entry(e: Dictionary) -> bool:
	if _rules == null:
		return true
	var i := int(e.get("nook", -1))
	var part := String(e.get("part", "door"))
	if part == "door":
		return is_inside(i)
	if _here != i or _player.is_sitting():
		return true
	var c := _rules.claim(i)
	match part:
		"plan":
			return not _inside or i != mine()
		"seat":
			return not _inside or c.is_empty() or _seat_of(i) < 0
		"hammock":
			return _inside or c.is_empty() or not bool(NookRules.seats_on(c.get("arrangement", {})).get("hammock", false))
	return true


## The seat index of cottage `i`'s chair (its armchair or bench, whichever it has), or -1.
func _seat_of(i: int) -> int:
	var on := NookRules.seats_on(_rules.claim(i).get("arrangement", {}))
	for kind in ["cushion", "bench"]:
		if bool(on.get(kind, false)):
			return seat_index(i, kind)
	return -1


## Cottage `i`'s examine entry for `part` (door, plan, seat, hammock; tests).
func entry(i: int, part: String) -> Dictionary:
	return (_entries[i] as Dictionary).get(part, {}) if _rules != null and i >= 0 and i < _entries.size() else {}


## The seat index of nook `i`'s `kind` seat (hammock, bench, cushion), or -1 (tests).
func seat_index(i: int, kind: String) -> int:
	return int((_seat_ix[i] as Dictionary).get(kind, -1)) if _rules != null and i < _seat_ix.size() else -1


func update(delta: float) -> void:
	if _rules == null:
		return
	if _here >= 0 and _view != null:
		# (every frame only while we're at a cottage: is its room open, is its crown over us?)
		var p := _player.position
		var inside := _rules.inside(_here, p)
		_view.set_inside(_here, inside)
		_view.set_behind(_here, _rules.behind(_here, p))
		if inside != _inside:
			_inside = inside
			_came_in()
			_rescan()   # (inside, the door stops prompting and the plan and chair start)
	if _view != null:
		_view.step(delta)
	_clock += delta
	_wait = maxf(0.0, _wait - delta)
	_releasing = maxf(0.0, _releasing - delta)
	if _confirm >= 0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_set_confirm(-1)
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	var sitting := _player.is_sitting()
	_look(sitting != _was_sitting)
	if sitting != _was_sitting:
		_rescan()   # (no cottage bubbles while we sit)
	_was_sitting = sitting


# ── the use button ──

## PLACE ACTION (FishingDirector.places): whatever the nearest cottage thing's bubble says ("Make it yours", "Arrange",
## "Settle in", "Sit", "Lie down"), when that's the thing the world is pointing at; nothing for a plain "Examine" (a
## cottage that isn't free, from outside) and nothing while we sit (SeatDirector's "Stand up", or NookActivityDirector's
## "Settle in" / "Stop", speak then).
func place_action() -> Dictionary:
	var e := _nearest_entry()
	if e.is_empty() or _wait > 0.0 or (_panel != null and is_instance_valid(_panel) and not _panel._closed):
		return {}
	var verb := String(e.get("prompt", "Examine"))
	if verb == "Examine":
		return {}
	return { "verb": verb, "icon": "seat" if String(e["part"]) in ["seat", "hammock"] else "nook", "rank": 3 }


func place_use() -> void:
	var e := _nearest_entry()
	if not e.is_empty():
		on_entry(e)


## The cottage entry the world's examine bubble points at now, or {} (none, or not a cottage's, or we sit).
func _nearest_entry() -> Dictionary:
	if _rules == null or _here < 0 or _player.is_sitting() or _host == null or not _host.has_method("_nearest_interactable"):
		return {}
	var k: int = _host._nearest_interactable()
	if k < 0 or k >= interactables.size():
		return {}
	var e: Dictionary = interactables[k]
	return e if e.has("nook") and e.has("part") else {}


## A tap or the bubble on one of a cottage's things (true: handled).
func on_entry(entry: Dictionary) -> bool:
	if _rules == null or not entry.has("nook"):
		return false
	var i := int(entry["nook"])
	match String(entry.get("part", "door")):
		"plan":
			use_plan(i)
		"seat":
			use_seat(i, _seat_of(i))
		"hammock":
			use_seat(i, seat_index(i, "hammock"))
		_:
			examine(i)
	return true


## The door: a free cottage is claimed (near enough) or, from further off, described; ours opens the sheet with just
## "Let it go" (arranging is the plan's, inside); someone else's is read.
func examine(i: int) -> void:
	var c := _rules.claim(i)
	if c.is_empty():
		if _rules.can_claim_from(i, _player.position):
			claim(i)
		else:
			_host.show_hint(_line("free"))
	elif i == mine():
		open_arrange(i, false)
	else:
		var who := String(c.get("name", ""))
		var line := _line("theirs") % (who if who != "" else "Somebody")
		var shelf := _shelf_line(c)
		var shown := _show_line(c)
		_host.show_hint(line + ((" " + shelf) if shelf != "" else "") + ((" " + shown) if shown != "" else ""))
	_companion.notify_interaction(_rules.position_of(i), "nook_%d" % i, ["soft", "made"])


## The plan on cottage `i`'s back wall: ours (from inside) opens the arrange sheet; someone else's is read.
func use_plan(i: int) -> void:
	var c := _rules.claim(i)
	if c.is_empty():
		return
	if i != mine():
		var who := String(c.get("name", ""))
		_host.show_hint(_line("plan_theirs") % (who if who != "" else "Somebody"))
	elif not is_inside(i):
		_host.show_hint(_line("plan_far"))
	else:
		open_arrange(i, true)


## Cottage `i`'s seat `k` (its chair or its hammock): sit down on it (near enough, and nobody on it), and in our own
## cottage settle in at once (the sheet of what to do there).
func use_seat(i: int, k: int) -> void:
	var seats := PlayerView.seats
	if k < 0 or seats == null or not seats.is_enabled(k) or _seat_dir == null:
		return
	var ours := i == mine()
	if _player.is_sitting():
		if ours and _player.seat_index() == k:
			settle.call()
		return
	var at: Vector2 = seats.seat(k)["at"]
	if _player.position.distance_to(at) > SEAT_REACH:
		_host.show_hint(_line("closer"))
		return
	if _seat_dir.is_taken(k):
		_host.show_hint(_line("seat_taken"))
		return
	_seat_dir.sit_on(k, ours)
	if ours:
		settle.call()


## Ask to make cottage `i` ours (near its door). If we have one already, the first ask says what it would mean (the
## bubble says "Move here" for a while); asking again moves us.
func claim(i: int) -> void:
	if _rules == null or _wait > 0.0 or not _rules.is_free(i):
		return
	if not _rules.can_claim_from(i, _player.position):
		_host.show_hint(_line("away"))
		return
	if mine() >= 0 and _confirm != i:
		_set_confirm(i)
		_host.show_hint(_line("move"))
		return
	_set_confirm(-1)
	_wait = ANSWER_WAIT
	send_claim.call(i)


## Open the arrange sheet for our cottage `i` (`near`: from its plan, inside; from its door it offers only "Let it go").
func open_arrange(i: int, near := true) -> void:
	if _rules == null or i != mine() or (_panel != null and is_instance_valid(_panel)):
		return
	var c := _rules.claim(i)
	var panel := NookPanel.new()
	panel.rules = _rules
	panel.nook = i
	panel.can_arrange = near
	panel.far_note = _line("far")
	panel.arrangement = (c.get("arrangement", {}) as Dictionary).duplicate()
	panel.shelf = c.get("shelf", {})
	panel.on_change = func(arr: Dictionary) -> void: arrange(i, arr)
	panel.on_release = func() -> void: release()
	if _acts != null and _acts.spots() > 0:
		panel.acts = _acts
		panel.made = made_now.call()
		panel.show = (c.get("show", []) as Array).duplicate()
		panel.on_show = func(keys: Array) -> void: show_made(i, keys)
	_panel = panel
	_companion.glance_toward(_rules.position_of(i))
	_host.open_sheet(panel)


## Send our nook's new arrangement (checked against the authored list first, as the server will).
func arrange(i: int, arr: Dictionary) -> void:
	if _rules == null or i != mine():
		return
	var cur: Dictionary = _rules.claim(i).get("arrangement", {})
	var ok := _rules.arrange(arr, cur)
	if ok.is_empty():
		_host.show_hint(_line("bad"))
		return
	send_arrange.call(i, ok)


## Put `keys` (things we've made) on show in our nook `i` (checked first, as the server will).
func show_made(i: int, keys: Array) -> void:
	if _rules == null or _acts == null or i != mine():
		return
	var ok: Variant = _acts.check_show(made_now.call(), keys)
	if ok == null:
		_host.show_hint(_line("bad"))
		return
	send_show.call(ok)


## Let our nook go now, for someone else to curl up in (how it was arranged is remembered for next time).
func release() -> void:
	if _rules == null or mine() < 0 or _releasing > 0.0:
		return
	_releasing = ANSWER_WAIT
	_set_confirm(-1)
	send_release.call()


# ── the server ──

func _on_nooks(full: bool, list: Array, freed: Array) -> void:
	if _rules == null:
		return
	var was_mine := mine()
	var touched: Array
	if full:
		_rules.restore(list)
		touched = range(_rules.size())
	else:
		touched = _rules.apply(list, freed)
	var my_id := String(me.call())
	for i in touched:
		_show(int(i), not full)
	_rescan()
	if was_mine >= 0 and mine() != was_mine and _panel != null and is_instance_valid(_panel) and _panel.nook == was_mine:
		_panel.close()
	if full:
		return
	if was_mine >= 0 and mine() < 0 and was_mine in freed and _releasing > 0.0:
		_releasing = 0.0
		_host.show_hint(_line("released"))
	for c in list:
		if not (c is Dictionary):
			continue
		var i := int(c.get("nook", -1))
		if i < 0 or i >= _rules.size():
			continue
		var by := String(c.get("by", ""))
		if by == my_id:
			if _panel != null and is_instance_valid(_panel) and _panel.nook == i:
				_panel.refresh(_rules.claim(i).get("arrangement", {}), _rules.claim(i).get("shelf", {}), _rules.claim(i).get("show", []))
			if _wait > 0.0:   # our claim, answered
				_wait = 0.0
				_host.show_hint(_claimed_line(c, not freed.is_empty()))
				_companion.delight_at(_rules.position_of(i))
				_last_home = _clock
				_was_home = true
		elif _player.position.distance_to(_rules.position_of(i)) <= FRIEND_NEAR and freed.is_empty() \
				and String(c.get("name", "")) != "" and bool(c.get("claimed", false)):
			_host.show_hint(_line("friend") % String(c["name"]))


func _on_refused(_i: int, reason: String) -> void:
	_wait = 0.0
	_releasing = 0.0
	match reason:
		"away":
			_host.show_hint(_line("away"))
		"taken":
			_host.show_hint(_line("taken"))
		"bad":
			_host.show_hint(_line("bad"))


# ── helpers ──

## What to say when our claim is answered: the first time this session, the courtesy note; a nook laid out the way we
## last had one says so; a move says we took the tag across.
func _claimed_line(c: Dictionary, moved: bool) -> String:
	var line := _line("moved") if moved else ""
	if line == "":
		var arr: Variant = c.get("arrangement", {})
		var as_before := arr is Dictionary and _rules.arrange({}, arr) != _rules.default_arrangement()
		line = _line("claimed_back" if as_before else "claimed")
	if not _courtesy_said:
		_courtesy_said = true
		line += " " + _line("courtesy")
	return line


## Bring nook `i`'s drawing, seats and bubbles up to what we know.
func _show(i: int, pop: bool) -> void:
	_label(i)
	var c := _rules.claim(i)
	var front: Sprite2D = _view.show_nook(i, c, pop) if _view != null else null
	var on := NookRules.seats_on(c.get("arrangement", {})) if not c.is_empty() else {}
	var seats := PlayerView.seats
	var ix: Dictionary = _seat_ix[i] if i < _seat_ix.size() else {}
	for kind in ix:
		if seats != null:
			seats.set_enabled(int(ix[kind]), bool(on.get(kind, false)))
	if _seat_dir != null and ix.has("hammock"):
		_seat_dir.bind_front(int(ix["hammock"]), front)


## Which cottage we're at (only asked again once we've moved).
func _look(force := false) -> void:
	var p := _player.position
	if not force and p.distance_squared_to(_asked_at) < MOVE * MOVE:
		return
	_asked_at = p
	var was := _here
	_here = _rules.nook_at(p, NEAR)
	if was != _here:
		if was >= 0 and _view != null:
			_view.set_inside(was, false)
			_view.set_behind(was, false)
		_inside = false
		_rescan()
	if _confirm >= 0 and _here != _confirm:
		_set_confirm(-1)


## Stepping into a cottage (or out): in our own, our companion is pleased to be home, now and then.
func _came_in() -> void:
	var home := _inside and _here >= 0 and _here == mine()
	if home and not _was_home and _clock - _last_home >= HOME_GAP and _companion.is_met():
		_last_home = _clock
		_companion.delight_at(_rules.position_of(_here))
		_host.show_hint(_line("home"))
	_was_home = home


## What cottage `i`'s bubbles say: its door "Make it yours" while it's free ("Move here" once we've been asked), else
## "Examine"; its plan "Arrange"; its chair and hammock "Settle in" in our own, else "Sit" / "Lie down".
func _label(i: int) -> void:
	if i < 0 or i >= _entries.size():
		return
	var ents: Dictionary = _entries[i]
	var ours := i == mine()
	var free := _rules.is_free(i)
	ents["door"]["prompt"] = ("Move here" if _confirm == i else "Make it yours") if free else "Examine"
	ents["plan"]["prompt"] = "Arrange"
	ents["seat"]["prompt"] = "Settle in" if ours else "Sit"
	ents["hammock"]["prompt"] = "Settle in" if ours else "Lie down"


## The "move here?" question, open for cottage `i` (or none, -1): its door's bubble says so.
func _set_confirm(i: int) -> void:
	if i == _confirm:
		return
	var was := _confirm
	_confirm = i
	_confirm_left = CONFIRM_FOR if i >= 0 else 0.0
	if was >= 0:
		_label(was)
	if i >= 0:
		_label(i)


## Ask the world's examine scan again (what prompts here has changed while we may not have moved).
func _rescan() -> void:
	if _host != null and _host.has_method("_invalidate_nearest"):
		_host._invalidate_nearest()


func _shelf_line(c: Dictionary) -> String:
	if String((c.get("arrangement", {}) as Dictionary).get("shelf", "none")) == "none":
		return ""
	var what := String((c.get("shelf", {}) as Dictionary).get("label", ""))
	return _line("shelf") % what if what != "" else _line("shelf_plain")


## What a nook has on show, in words ("Set out on little stones: a moss scarf and a little clay throw."), or "".
func _show_line(c: Dictionary) -> String:
	if _acts == null or _line("on_show") == "":
		return ""
	var names: Array = []
	for k in c.get("show", []):
		var l := _acts.label(String(k))
		if l != "":
			names.append(l)
	if names.is_empty():
		return ""
	var said := String(names[0])
	if names.size() > 1:
		said = ", ".join(names.slice(0, names.size() - 1)) + " and " + String(names[-1])
	return _line("on_show") % said


func _line(key: String) -> String:
	return String(_lines.get(key, ""))
