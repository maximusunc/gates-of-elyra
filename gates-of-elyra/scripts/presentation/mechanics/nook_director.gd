class_name NookDirector
extends Node
## YOUR NOOK (Dozewood, docs/dozewood-replay-design.md, "Third pass", F and "Nook cottages"; issue #186): a little
## house that is yours. Fourteen TREE-HOLLOW COTTAGES on the edge of the wood (the spec's `hangout.nooks`), each a great
## old tree with a round doorway and one cosy room; a free one has a dark doorway and an empty peg by the door.
##
## ONE SPOT PER JOB, each a soft outline on the ground with a small glyph (NookView.show_spots: faint while you're at
## the cottage, bright under your feet):
##   * CLAIM, on a free cottage's DOORSTEP (a heart): Use says "Make it yours" (or examine it there). We send
##     `nook_claim`; the server gives it to us (one each per world), laid out the way we last had one here, and tells
##     everyone (`nooks`), us included: then its windows light and our tag hangs by the door. If we already have one,
##     the first ask says so and the second moves us. It's ours while we're in the wood, plus 3 minutes after we leave.
##   * ARRANGE, on our own cottage's DOORMAT just inside (a little house): Use says "Arrange" (or examine it there):
##     NookPanel, a sheet of fixed slots, each a few authored choices, all free. We send `nook_arrange`.
##   * SIT / LIE DOWN, on each seat's own outline (a chair inside; a hammock outside): SeatDirector's "Sit" / "Lie down"
##     (the seats are SeatLogic seats with a `spot`). Sat on our own, NookActivityDirector offers "Settle in".
##   * LET IT GO: the sheet's "Let it go" (examining our cottage from anywhere but its doormat opens the sheet with just
##     that) sends `nook_release`; the server frees it for everyone at once.
## SEEING: every claimed cottage is drawn lit and furnished (NookView); examining it reads "<Name>'s nook" (and what's
## on its shelf, and what's on show by the door). Walking in, its trunk and crown lift away (the cutaway) so you see the
## room; behind it, its crown fades. Its seats are added to the world's (SeatLogic.add), on as furnished: anyone may walk
## in and sit. HOME: stepping into your own, your companion is pleased (a delight, now and then).
##
## Cost: every STEP s, and only if you've moved, "which cottage am I at?" (fourteen distances) and its spots; every
## frame only while you're at one, two point-in-ellipse tests for the cutaway and the crown's fade. Sprites are rebuilt
## only when a claim changes.

const STEP := 0.25
const MOVE := 3.0
const ANSWER_WAIT := 4.0
const CONFIRM_FOR := 10.0      # s the "move here?" question stays open
const NEAR := 170.0            # px from a cottage's middle that you're "at" it (its spots show, its cutaway watched)
const SPOTS_NEAR := 120.0      # px from a spot it shows (outside), faintly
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

var _rules: NookRules = null
var _acts: NookActivities = null   # what can be made here, and the spots to show it (the arrange sheet's "On show")
var _view: NookView = null
var _lines: Dictionary = {}
var _seat_ix: Array = []       # per nook: { kind: seat index }
var _here := -1                # the cottage we're at (within NEAR of its middle), last time we looked
var _spot := ""                # which of its spots we stand on ("doorstep", "doormat", "")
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
	_spot = ""
	_inside = false
	_asked_at = Vector2.INF
	_confirm = -1
	_was_home = false
	_seat_ix = []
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
	for i in r.size():
		centres.append(r.position_of(i))
		interactables.append({
			"pos": r.position_of(i) + Vector2(0, r.front - 10.0), "label": "a little house in a tree", "id": "nook_%d" % i,
			"tags": ["soft", "made"],
			"kind": "nook", "render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
			"nook": i,
		})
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


## Whether we're in cottage `i`'s room right now (its examine entry doesn't prompt there).
func is_inside(i: int) -> bool:
	return _inside and _here == i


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
			_spots()
			if _host.has_method("_invalidate_nearest"):
				_host._invalidate_nearest()   # (the cottage stops prompting "Examine" while we're in it)
	if _view != null:
		_view.step(delta)
	_clock += delta
	_wait = maxf(0.0, _wait - delta)
	_releasing = maxf(0.0, _releasing - delta)
	if _confirm >= 0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_confirm = -1
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	var sitting := _player.is_sitting()
	_look(sitting != _was_sitting)   # (sitting down or getting up on the spot changes which outlines show)
	_was_sitting = sitting


# ── the use button ──

## PLACE ACTION (FishingDirector.places): "Make it yours" on a free cottage's doorstep; "Arrange" on our own one's
## doormat. Each only there (one spot per job). Never while you sit.
func place_action() -> Dictionary:
	if _rules == null or _here < 0 or _wait > 0.0 or _player.is_sitting():
		return {}
	if _spot == "doorstep" and _rules.is_free(_here):
		return { "verb": "Move here" if _confirm == _here else "Make it yours", "icon": "nook", "rank": 3 }
	if _spot == "doormat" and _here == mine():
		return { "verb": "Arrange", "icon": "nook", "rank": 3 }
	return {}


func place_use() -> void:
	if _rules == null:
		return
	_look(true)
	if _here < 0:
		return
	if _spot == "doorstep" and _rules.is_free(_here):
		claim(_here)
	elif _spot == "doormat" and _here == mine():
		open_arrange(_here)


## A tap or Examine on a cottage (true: handled): a free one is claimed (standing on its doorstep) or described; ours
## opens the sheet (all of it on the doormat, else just "Let it go"); someone else's is read.
func on_entry(entry: Dictionary) -> bool:
	if _rules == null or not entry.has("nook"):
		return false
	examine(int(entry["nook"]))
	return true


func examine(i: int) -> void:
	var spot := _rules.spot_at(i, _player.position)
	var c := _rules.claim(i)
	if c.is_empty():
		if spot == "doorstep":
			claim(i)
		else:
			_host.show_hint(_line("free"))
	elif i == mine():
		# (anywhere but the doormat, the sheet offers only "Let it go": arranging is done standing on it)
		open_arrange(i, spot == "doormat")
	else:
		var who := String(c.get("name", ""))
		var line := _line("theirs") % (who if who != "" else "Somebody")
		var shelf := _shelf_line(c)
		var shown := _show_line(c)
		_host.show_hint(line + ((" " + shelf) if shelf != "" else "") + ((" " + shown) if shown != "" else ""))
	_companion.notify_interaction(_rules.position_of(i), "nook_%d" % i, ["soft", "made"])


## Ask to make cottage `i` ours (standing on its doorstep). If we have one already, the first ask says what it would
## mean; asking again (within CONFIRM_FOR s) moves us.
func claim(i: int) -> void:
	if _rules == null or _wait > 0.0 or not _rules.is_free(i):
		return
	if _rules.spot_at(i, _player.position) != "doorstep":
		_host.show_hint(_line("away"))
		return
	if mine() >= 0 and _confirm != i:
		_confirm = i
		_confirm_left = CONFIRM_FOR
		_host.show_hint(_line("move"))
		return
	_confirm = -1
	_wait = ANSWER_WAIT
	send_claim.call(i)


## Open the arrange sheet for our cottage `i` (`near`: standing on its doormat; anywhere else it offers only "Let it
## go").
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
	_confirm = -1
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
	_spots()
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


## Bring nook `i`'s drawing and seats up to what we know.
func _show(i: int, pop: bool) -> void:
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


## Which cottage we're at and which of its spots we stand on (only asked again once we've moved), and its spots shown.
func _look(force := false) -> void:
	var p := _player.position
	if not force and p.distance_squared_to(_asked_at) < MOVE * MOVE:
		return
	_asked_at = p
	var was := _here
	_here = _rules.nook_at(p, NEAR)
	if was >= 0 and was != _here and _view != null:
		_view.set_inside(was, false)
		_view.set_behind(was, false)
		_view.show_spots(was, [])
		_inside = false
	_spot = _rules.spot_at(_here, p) if _here >= 0 else ""
	if _confirm >= 0 and (_here != _confirm or _spot != "doorstep"):
		_confirm = -1
	_spots()


## Stepping into a cottage (or out): in our own, our companion is pleased to be home, now and then.
func _came_in() -> void:
	var home := _inside and _here >= 0 and _here == mine()
	if home and not _was_home and _clock - _last_home >= HOME_GAP and _companion.is_met():
		_last_home = _clock
		_companion.delight_at(_rules.position_of(_here))
		_host.show_hint(_line("home"))
	_was_home = home


## The spots at the cottage we're at, each a soft outline with its glyph (bright under our feet): a free one's doorstep;
## inside a claimed one, its seat's outline (and the doormat, in ours); outside, its hammock's. None while we sit.
func _spots() -> void:
	if _view == null or _here < 0:
		return
	var p := _player.position
	var c := _rules.position_of(_here)
	var out: Array = []
	if not _player.is_sitting():
		var claim := _rules.claim(_here)
		if claim.is_empty():
			var at := c + _rules.doorstep
			if p.distance_to(at) <= SPOTS_NEAR:
				out.append({ "kind": "claim", "at": at, "lit": _spot == "doorstep" })
		else:
			var on := NookRules.seats_on(claim.get("arrangement", {}))
			for sp in _rules.seat_specs(_here):
				var kind := String(sp["kind"])
				if not bool(on.get(kind, false)) or not sp.has("spot"):
					continue
				var at := Vector2(float(sp["spot"][0]), float(sp["spot"][1]))
				var lying := kind == "hammock"
				if lying == _inside or (lying and p.distance_to(at) > SPOTS_NEAR):
					continue   # (the room's seats while we're in it; the hammock while we're outside, near it)
				out.append({ "kind": "lie" if lying else "sit", "at": at, "lit": p.distance_to(at) <= _rules.spot_r })
			if _inside and _here == mine():
				out.append({ "kind": "mat", "at": c + _rules.doormat, "lit": _spot == "doormat" })
	_view.show_spots(_here, out)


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
