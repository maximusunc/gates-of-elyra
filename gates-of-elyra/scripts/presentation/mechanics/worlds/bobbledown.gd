extends WorldKitDirector
## BOBBLEDOWN's own director (docs/worlds/bobbledown.md; docs/world-kit.md, "Your own world director"): living in the
## round world, where everything was breathed and still is. From the spec's `bobbledown` block it composes:
##
##   * DOUBLE BUBBLES: every visitor walks about in a soap bubble of their own (VisitorBubble); two that come close
##     join like real soap bubbles, one shared wall between them, and part with a little plip and a jiggle (BubbleJoin).
##     A friend, your companion, a crowd of you: a little foam. Drawn on every screen from where everyone is, so
##     nothing is sent.
##   * THE BURBLER'S BREATHING: every few minutes the Fizzwell heaves and lets out one big breath, which rises, drifts
##     out over the world and comes down somewhere, all a pure function of the shared clock (BurblerBreath), so
##     everyone sees the same breath in the same place. It lies there in its bubble until somebody pops it (a tap: an
##     ordinary relayed flare, so everyone near sees it go) or the next one comes down; then it's the little thing it
##     became, for a while, and the world keeps a trail of the last few. Popping the newest pays a few coins once a UTC
##     day, judged by the server's own clock and position (`w:pop_breath`, Server.Worlds.Bobbledown). Your companion
##     looks up at it going over, and shows you where it came down.
##   * THE LULLABY, OUT LOUD: every chime-bubble (the secret's seven) and every note-bubble on the Lullaby Stand plays
##     its note when it flares, for everyone. Played through, top to bottom (LullabyListener: anyone's notes count),
##     the Burbler sighs in its sleep: one big slow bubble rises out of the near water.
##   * SUGAR RAIN: on an odd UTC day, never announced (the rock-sugar find's DayClock rule, so the server agrees),
##     sugar falls, the gumdrops stand a touch taller, and your companion looks up now and then.
##   * BUBBLE-GAZING: lie on a dreaming pillow in the Pillow Dunes and the Fizzwell's dreams drift over you, now and
##     then your own companion among them (BubbleGaze). Only on your screen.
##
## Cost: per frame, the notes' and breath spots' flare reads, the joined pairs' walls (only while some are joined) and
## one BurblerBreath.aloft. A look round every 0.1 s (bubbles near you) and 0.25 s (the breaths lying about). The
## drawing (BobbleFx) runs only while it has something on screen, at 20 fps.

const STEP := 0.25
const JOIN_STEP := 0.1
const DAY_CHECK := 30.0
const HEAR := 0.05                 # a flare value jumping up by this much is a new ring (or pop)
const SUGAR_LOOK := 26.0           # s between the companion's glances up at the sugar
const JOIN_NEAR := 420.0           # bubbles farther than this from you aren't looked at
const BREATH_SEE := 520.0          # a breath aloft this near the view is drawn
const BREATH_LOOK := 9.0           # s between the companion's glances up at a breath going over
const BREATH_SPOT := 240.0         # the companion shows you a breath that's come down this near
const ATLAS := "res://assets/sprites/bd_breath@2x.png"
const FRAME := Vector2(80, 96)     # one cell of the @2x atlas (40 x 48 in the world)
const FOOT := Vector2(14, 32)

## Said once a session each (a sugar day's first line, the first gaze, the first breath seen rising, ...).
static var _said: Dictionary = {}

var _cfg: Dictionary = {}
var _clock := 0.0
var _acc := 0.0
var _day_acc := 0.0
var _fx: BobbleFx = null
var _rng := RandomNumberGenerator.new()

# the lullaby
var _streams: Array = []           # AudioStream per note
var _note_db := -12.0
var _rings: Array = []             # [{ id, note, stand: bool, pos: Vector2, ri: int, last: float, player }]
var _listener: LullabyListener = null
var _stand_line := ""
var _stand_at := Vector2.ZERO
var _stand_near := 360.0
var _sigh_at := Vector2.ZERO

# double bubbles
var _join: BubbleJoin = null
var _join_acc := 0.0
var _plip_after := 1.5
var _pairs: Array = []             # [[VisitorBubble, VisitorBubble]] joined now
var _joined_nodes: Array = []      # every bubble half given joins last time (to clear)

# the Burbler's breathing
var _breath: BurblerBreath = null
var _bcfg: Dictionary = {}
var _spot_entries: Array = []      # per spot: its interactable entry
var _spot_last: Array = []         # per spot: its flare value last frame
var _views: Dictionary = {}        # spot index -> BreathView
var _lying: Array = []
var _newest := -2147483648
var _popped := {}                  # breath k -> true (popped on this screen, by anyone)
var _claimed_day := -1             # the UTC day this player was paid for a breath (as far as we know)
var _asked_k := -2147483648        # the breath we asked the server about
var _shown_k := -2147483648        # the breath the companion last showed us
var _breath_look := 0.0
var _atlas: Texture2D = null
var _kind_row := {}

# sugar rain
var _sugar_rule: Dictionary = {}
var _sugar_n := 0
var _sugar := false
var _sugar_look := 0.0
var _gumdrops: Array = []
var _grow := 1.08

# bubble-gazing
var _gaze: BubbleGaze = null
var _gaze_seats: Dictionary = {}
var _lying_down := false
var _gaze_look := 0.0
var _pictures: Array = []          # [{ tex, rect }]

## How things go out (a smoke test swaps in its own).
var send_flare: Callable = func(id: String) -> void: Net.send_flare(id)
var send_pop: Callable = func() -> void: Net.send_world("pop_breath")

## Counters for tests.
var sung_count := 0
var popped_count := 0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()
	Net.world_event.connect(_on_world_event)


func configure(data: Dictionary) -> void:
	_cfg = data.get("bobbledown", {}) if data.get("bobbledown", {}) is Dictionary else {}
	if _cfg.is_empty():
		return
	_fx = BobbleFx.new()
	_fx.name = "BobbleFx"
	kit.host.add_child(_fx)
	kit.host.move_child(_fx, kit.scenery.get_index() + 1)
	_setup_join()
	_setup_breath()
	_setup_notes()
	_setup_sugar(data)
	_setup_gaze()
	_day_acc = DAY_CHECK


func _say_once(key: String, text: String) -> void:
	if text != "" and not _said.has(key):
		_said[key] = true
		kit.hint(text)


# ── double bubbles ──────────────────────────────────────────────────────────────────────────────────

func _setup_join() -> void:
	var j: Dictionary = _cfg.get("join", {})
	_join = BubbleJoin.new(j)
	_plip_after = float(j.get("plip_after", 1.5))


## Who's joined to whom (every JOIN_STEP): every bubble near you, in world space.
func _look_for_joins() -> void:
	var circles := {}
	var by_id := {}
	var here: Vector2 = kit.player.position
	for b in VisitorBubble.live():
		var vb := b as VisitorBubble
		if not is_instance_valid(vb) or not vb.is_visible_in_tree():
			continue
		var c := vb.world_center()
		if c.distance_to(here) > JOIN_NEAR:
			continue
		var id := str(vb.get_instance_id())
		circles[id] = { "c": c, "r": vb.radius }
		by_id[id] = vb
	var res := _join.step(circles, JOIN_STEP)
	_pairs.clear()
	for p in res["pairs"]:
		_pairs.append([by_id[p[0]], by_id[p[1]]])
	for q in res["parted"]:
		if float(q["held"]) < _plip_after:
			continue
		_fx.plip(q["at"])
		for id in [q["a"], q["b"]]:
			var vb: VisitorBubble = by_id.get(id)
			if vb != null:
				vb.jiggle()
				var fr := _front_of(vb)
				if fr != null:
					fr.jiggle()


func _front_of(back: VisitorBubble) -> VisitorBubble:
	var p := back.get_parent()
	return p.get_node_or_null("VisitorBubbleFront") as VisitorBubble if p != null else null


## Every frame while any are joined: each joined bubble is told where its partners are and where the shared wall runs,
## in its own actor's space. The first of each pair draws the wall.
func _place_walls() -> void:
	for n in _joined_nodes:
		if is_instance_valid(n):
			(n as VisitorBubble).joins = []
	_joined_nodes.clear()
	for pair in _pairs:
		var a: VisitorBubble = pair[0]
		var b: VisitorBubble = pair[1]
		if not is_instance_valid(a) or not is_instance_valid(b):
			continue
		var ca := a.world_center()
		var cb := b.world_center()
		var ends := BubbleJoin.wall(ca, a.radius, cb, b.radius)
		if ends.is_empty():
			continue
		_tell(a, cb, b.radius, ends, true)
		_tell(b, ca, a.radius, ends, false)


func _tell(back: VisitorBubble, other: Vector2, r: float, ends: Array, wall: bool) -> void:
	var origin := (back.get_parent() as Node2D).global_position
	var j := { "c": other - origin, "r": r, "ends": [(ends[0] as Vector2) - origin, (ends[1] as Vector2) - origin], "wall": false }
	back.joins.append(j)
	_joined_nodes.append(back)
	var fr := _front_of(back)
	if fr != null:
		var jf := j.duplicate()
		jf["wall"] = wall
		fr.joins.append(jf)
		_joined_nodes.append(fr)


## How many pairs of bubbles are joined right now (tests).
func joined_count() -> int:
	return _pairs.size()


# ── the Burbler's breathing ─────────────────────────────────────────────────────────────────────────

func _setup_breath() -> void:
	_bcfg = _cfg.get("breath", {})
	if _bcfg.is_empty():
		return
	_breath = BurblerBreath.new(_bcfg)
	_atlas = load(ATLAS) if ResourceLoader.exists(ATLAS) else null
	var kinds: Array = _bcfg.get("kinds", [])
	for i in kinds.size():
		_kind_row[String(kinds[i])] = i
	var ids: Array = _bcfg.get("spots", [])
	_spot_entries.resize(ids.size())
	_spot_last.resize(ids.size())
	for e in kit.interactables:
		var i := ids.find(String(e.get("id", "")))
		if i < 0:
			continue
		e["bd_spot"] = i
		e["_taken"] = true
		_spot_entries[i] = e
		_spot_last[i] = 0.0
	_newest = -2147483648


## The breaths lying about, every STEP: which spot shows what, and which entries can be touched.
func _look_at_breaths() -> void:
	if _breath == null:
		return
	var now := kit.now_ms()
	var lying := _breath.lying(now)
	var newest := _breath.landed_at(now)
	var changed := newest != _newest or lying.size() != _lying.size()
	if not changed:
		for i in lying.size():
			if int(lying[i]["spot"]) != int(_lying[i]["spot"]) or int(lying[i]["k"]) != int(_lying[i]["k"]):
				changed = true
				break
	_newest = newest
	_lying = lying
	var shown := {}
	for l in lying:
		var i := int(l["spot"])
		shown[i] = true
		var v: BreathView = _views.get(i)
		if v == null:
			v = BreathView.new()
			v.name = "BdBreath_%d" % i
			v.position = l["pos"]
			v.atlas = _atlas
			kit.scenery.add_child(v)
			_views[i] = v
		var settled := bool(l["newest"]) and not _popped.has(int(l["k"]))
		var stage := 0 if settled else (2 if float(l["fade"]) < 1.0 else 1)
		v.set_look(String(l["kind"]), int(_kind_row.get(String(l["kind"]), -1)), stage, float(l["fade"]))
		var e: Dictionary = _spot_entries[i] if i < _spot_entries.size() and _spot_entries[i] is Dictionary else {}
		if not e.is_empty():
			var was := bool(e.get("_taken", false))
			e["_taken"] = false
			e["bd_k"] = int(l["k"])
			e["bd_kind"] = String(l["kind"])
			e["bd_newest"] = bool(l["newest"])
			var nm := _kind_name(String(l["kind"]))
			e["label"] = "a breath, just settled" if settled else ("a little %s, just breathed" % nm if bool(l["newest"]) else "a little %s" % nm)
			e["prompt"] = "Pop" if settled else "Examine"
			if was:
				changed = true
	for i in _views.keys():
		if not shown.has(i):
			(_views[i] as Node).queue_free()
			_views.erase(i)
			var e: Dictionary = _spot_entries[i] if i < _spot_entries.size() and _spot_entries[i] is Dictionary else {}
			if not e.is_empty() and not bool(e.get("_taken", false)):
				e["_taken"] = true
				changed = true
	if changed:
		kit.invalidate_nearest()
	_companion_shows_breath()


func _kind_name(kind: String) -> String:
	return String((_bcfg.get("names", {}) as Dictionary).get(kind, kind))


func _line(key: String) -> String:
	return String((_bcfg.get("lines", {}) as Dictionary).get(key, ""))


## The newest breath, come down near you and not yet popped: your companion turns to show you where.
func _companion_shows_breath() -> void:
	if _lying.is_empty() or not kit.companion.is_met() or _shown_k == _newest:
		return
	var l: Dictionary = _lying[0]
	if not bool(l["newest"]) or _popped.has(int(l["k"])):
		return
	if kit.player.position.distance_to(l["pos"]) > BREATH_SPOT:
		return
	_shown_k = _newest
	kit.companion.point_at(l["pos"] + Vector2(0, -12), 0.7, 2.6)
	_say_once("settled", _line("settled"))


## Somebody's pop, here or relayed (a breath spot's flare going up), or a ring on a note.
func _hear_pops() -> void:
	var arts: Array = kit.world_art._interactables
	for i in _spot_entries.size():
		var e = _spot_entries[i]
		if not e is Dictionary:
			continue
		var ri := int(e.get("render_index", -1))
		if ri < 0 or ri >= arts.size():
			continue
		var f := float((arts[ri] as Dictionary).get("flare", 0.0))
		if f > float(_spot_last[i]) + HEAR and not bool(e.get("_taken", true)) and bool(e.get("bd_newest", false)):
			_pop(e)
		_spot_last[i] = f


## The newest breath pops on this screen (whoever popped it): a burst, and there's what it became.
func _pop(e: Dictionary) -> void:
	var k := int(e.get("bd_k", 0))
	if _popped.has(k):
		return
	_popped[k] = true
	popped_count += 1
	_fx.burst(e["pos"] + Vector2(0, -12))
	if kit.companion.is_met() and kit.companion.position.distance_to(e["pos"]) < 260.0:
		kit.companion.delight_at(e["pos"] + Vector2(0, -8))
	_look_at_breaths()


## Whether breath `k` has been popped on this screen (tests).
func is_popped(k: int) -> bool:
	return _popped.has(k)


func _breath_entry(entry: Dictionary) -> bool:
	var k := int(entry.get("bd_k", 0))
	var kind := String(entry.get("bd_kind", ""))
	var nm := _kind_name(kind)
	if not bool(entry.get("bd_newest", false)):
		kit.hint(_line("older") % [nm, String((_bcfg.get("lore", {}) as Dictionary).get(kind, ""))])
		kit.companion.notify_interaction(entry["pos"], String(entry["id"]), entry.get("tags", []))
		return true
	if kit.player.position.distance_to(entry["pos"]) > float(_bcfg.get("reach", 64.0)):
		kit.hint(_line("away"))
		return true
	kit.companion.notify_interaction(entry["pos"], String(entry["id"]), entry.get("tags", []))
	var was_popped := _popped.has(k)
	if not was_popped:
		kit.world_art.flare_interactable(int(entry.get("render_index", -1)))
		send_flare.call(String(entry["id"]))
		_pop(entry)
	if _claimed_day != kit.today() and _asked_k != k:
		_asked_k = k
		send_pop.call()
	elif was_popped:
		kit.hint(_line("seen") % [nm, String((_bcfg.get("lore", {}) as Dictionary).get(kind, ""))])
	else:
		kit.hint(_line("popped") % nm)
	return true


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"breath_ok":
			_claimed_day = kit.today()
			if payload.has("balance"):
				kit.wallet(int(payload["balance"]))
			kit.hint(_line("paid") % [_kind_name(_newest_kind()), int(payload.get("coins", 0))])
		"breath_refused":
			var reason := String(payload.get("reason", ""))
			if reason == "given":
				_claimed_day = kit.today()
				kit.hint(_line("popped") % _kind_name(_newest_kind()))
			elif reason == "away":
				_asked_k = -2147483648
				kit.hint(_line("away"))
			else:
				_asked_k = -2147483648


func _newest_kind() -> String:
	return String(_lying[0]["kind"]) if not _lying.is_empty() else ""


## The breath in the air, every frame: drawn while it's near the view; the companion looks up at it going over.
func _step_aloft(delta: float) -> void:
	if _breath == null:
		return
	var a := _breath.aloft(kit.now_ms())
	var center := _view_center()
	if a.is_empty() or (a["ground"] as Vector2).distance_to(center) > BREATH_SEE:
		_fx.set_breath({})
		return
	var kind := _breath.kind(int(a["k"]))
	a["pic"] = _picture_of(kind)
	_fx.set_breath(a)
	if String(a["phase"]) == BurblerBreath.RISE and kit.player.position.distance_to(_breath.from) < 520.0:
		_say_once("first_rise", _line("first_rise"))
	_breath_look -= delta
	if _breath_look <= 0.0 and kit.companion.is_met() and String(a["phase"]) != BurblerBreath.SWELL:
		var up: Vector2 = (a["ground"] as Vector2) - Vector2(0, float(a["height"]))
		if kit.companion.position.distance_to(a["ground"]) < 300.0:
			_breath_look = BREATH_LOOK
			kit.companion.glance_toward(up)


## A breath's picture (what it will become), for drawing it faintly inside its bubble aloft.
func _picture_of(kind: String) -> Dictionary:
	if _kind_row.has(kind) and _atlas != null:
		return { "tex": _atlas, "rect": Rect2(FRAME.x, FRAME.y * int(_kind_row[kind]), FRAME.x, FRAME.y) }
	var tex := _tex("res://assets/pals/%s_0@2x.png" % kind)
	return { "tex": tex, "rect": Rect2(0, 0, 64, 64) } if tex != null else {}


## Where breath k is right now, for tests: BurblerBreath's answer at the kit's clock.
func breath() -> BurblerBreath:
	return _breath


# ── the lullaby ─────────────────────────────────────────────────────────────────────────────────────

func _setup_notes() -> void:
	_note_db = float(_cfg.get("note_db", -12.0))
	for path in _cfg.get("notes", []):
		_streams.append(load(String(path)) if ResourceLoader.exists(String(path)) else null)
	var stand: Dictionary = _cfg.get("stand", {})
	var stand_ids: Array = stand.get("notes", [])
	var chimes: Dictionary = _cfg.get("chimes", {})
	var sum := Vector2.ZERO
	for e in kit.interactables:
		var id := String(e.get("id", ""))
		var note := -1
		var on_stand := stand_ids.has(id)
		if on_stand:
			note = stand_ids.find(id)
			sum += e["pos"]
		elif chimes.has(id):
			note = int(chimes[id])
		if note < 0 or note >= _streams.size():
			continue
		var p := AudioStreamPlayer2D.new()
		p.name = "Note_%s" % id
		p.stream = _streams[note]
		p.position = e["pos"]
		p.max_distance = 720.0
		p.bus = &"Master"
		_fx.add_child(p)
		if on_stand:
			e["bd_note"] = note
		_rings.append({ "id": id, "note": note, "stand": on_stand, "pos": e["pos"], "ri": int(e.get("render_index", -1)),
			"last": 0.0, "player": p })
	if not stand_ids.is_empty():
		_stand_at = sum / float(stand_ids.size())
	_listener = LullabyListener.new(stand.get("lullaby", []), float(stand.get("gap", 12.0)))
	_stand_line = String(stand.get("line", ""))
	_stand_near = float(stand.get("near", 360.0))
	_sigh_at = WorldData.to_vec2(stand.get("sigh", [0, 0]))


## A tap or an examine on a note-bubble rings it (the flare, relayed to everyone, does the rest); one on a breath pops
## it or reads what it became.
func on_entry(entry: Dictionary) -> bool:
	if entry.has("bd_spot"):
		return _breath_entry(entry)
	if not entry.has("bd_note"):
		return false
	var ri := int(entry.get("render_index", -1))
	kit.world_art.flare_interactable(ri)
	send_flare.call(String(entry["id"]))
	kit.companion.notify_interaction(entry["pos"], String(entry["id"]), entry.get("tags", []))
	return true


## Any of the notes' lights flaring just now (anyone's ring, here or relayed): play it, and listen for the lullaby.
func _hear_rings() -> void:
	var arts: Array = kit.world_art._interactables
	for r in _rings:
		var ri := int(r["ri"])
		if ri < 0 or ri >= arts.size():
			continue
		var f := float((arts[ri] as Dictionary).get("flare", 0.0))
		if f > float(r["last"]) + HEAR:
			_rang(r)
		r["last"] = f


func _rang(r: Dictionary) -> void:
	var p: AudioStreamPlayer2D = r["player"]
	if p.stream != null:
		p.volume_db = _note_db + Music.sound_offset_db()
		p.stop()
		p.play()
	if kit.companion.is_met() and kit.companion.position.distance_to(r["pos"]) < 220.0:
		kit.companion.glance_toward(r["pos"] + Vector2(0, -16))
	if bool(r["stand"]) and _listener != null and _listener.hear(int(r["note"]), _clock):
		_sung()


## The lullaby has just been played through: every note-bubble flares together, and the Burbler sighs in its sleep:
## one big slow bubble rises out of the near water. Seen by whoever is near the stand (they all heard the same notes).
func _sung() -> void:
	sung_count += 1
	if kit.player.position.distance_to(_stand_at) > _stand_near:
		return
	for r in _rings:
		if bool(r["stand"]):
			kit.world_art.flare_interactable(int(r["ri"]))
			r["last"] = 1.0   # that flare is ours: not a ring
	_fx.big_bubble(_sigh_at)
	kit.hint(_stand_line)
	if kit.companion.is_met():
		kit.companion.delight_at(_sigh_at + Vector2(0, -30))


# ── sugar rain ──────────────────────────────────────────────────────────────────────────────────────

func _setup_sugar(data: Dictionary) -> void:
	var sr: Dictionary = _cfg.get("sugar_rain", {})
	var key := String(sr.get("find", ""))
	_grow = float(sr.get("gumdrop_grow", 1.08))
	for f in (data.get("hangout", {}) as Dictionary).get("daily_finds", []):
		if f is Dictionary and String(f.get("key", "")) == key:
			_sugar_rule = f.get("rule", {})
			_sugar_n = (f.get("spots", []) as Array).size()
	for c in kit.scenery.get_children():
		if c is TreeView and (c as TreeView).tex != null and (c as TreeView).tex.resource_path.contains("bd_gumdrop"):
			_gumdrops.append(c)


## Whether today is a sugar-rain day: the same rule as the rock-sugar find, so the server and every screen agree.
func sugar_today(day: int) -> bool:
	return _sugar_n > 0 and not DayClock.pick(day, _sugar_n, _sugar_rule).is_empty()


func _check_day() -> void:
	_day_acc = 0.0
	set_sugar(sugar_today(kit.today()))


## Sugar rain on or off (on a day's turn, or a test).
func set_sugar(on: bool) -> void:
	if on == _sugar and (_fx == null or _fx.sugar == on):
		return
	_sugar = on
	for g in _gumdrops:
		if is_instance_valid(g):
			(g as Node2D).scale = Vector2(1.0 + (_grow - 1.0) * 0.5, _grow) if on else Vector2.ONE
	if _fx != null:
		_fx.sugar = on
		_fx.queue_redraw()
	_sugar_look = SUGAR_LOOK * 0.4
	if on:
		_say_once("sugar:%d" % kit.today(), String((_cfg.get("sugar_rain", {}) as Dictionary).get("line", "")))


func is_sugar() -> bool:
	return _sugar


# ── bubble-gazing ───────────────────────────────────────────────────────────────────────────────────

func _setup_gaze() -> void:
	var g: Dictionary = _cfg.get("gaze", {})
	for s in g.get("seats", []):
		_gaze_seats[String(s)] = true
	if _gaze_seats.is_empty():
		return
	_gaze = BubbleGaze.new(g)
	# What the bubbles dream of: Bobbledown's own growths and creatures (their front, resting frame).
	for path in ["bd_gumdrop_cherry@2x", "bd_lolli_rose@2x", "bd_puff_mint_canopy@2x", "bd_bubble_stalk_sky@2x", "bd_gumdrop_grape@2x"]:
		var tex := _tex("res://assets/sprites/%s.png" % path)
		if tex != null:
			_pictures.append({ "tex": tex, "rect": Rect2(Vector2.ZERO, tex.get_size()) })
	for sp in ["bobbling_0", "puffkin_1", "wobbler_1", "rollypoll_0", "bubblefin_2"]:
		var tex := _tex("res://assets/pals/%s@2x.png" % sp)
		if tex != null:
			_pictures.append({ "tex": tex, "rect": Rect2(0, 0, 64, 64) })


func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _on_pillow() -> bool:
	if not kit.player.is_sitting() or kit.seats == null or not kit.seats.active():
		return false
	var i: int = kit.player.seat_index()
	var logic: SeatLogic = kit.seats.ensure_seats()
	return i >= 0 and i < logic.size() and _gaze_seats.has(String(logic.seat(i)["id"]))


## The companion's own animal, as a picture (its front, resting frame), or {}.
func _companion_picture() -> Dictionary:
	var info := PalView.sheet_info(kit.companion.current_form_species(), 0)
	if info.is_empty():
		return {}
	var fr: Array = (info["sheet"] as Dictionary).get("frame", [32, 32])
	return { "tex": info["tex"], "rect": Rect2(0, 0, float(fr[0]), float(fr[1])) }


func _step_gaze(delta: float) -> void:
	if _gaze == null:
		return
	if not _lying_down and _gaze.level <= 0.0:
		return
	var level := _gaze.step(_lying_down, delta)
	_fx.gaze_level = level
	if _gaze.spawn_due(delta, _fx.gaze_count()):
		var n := _gaze.count()
		var k := BubbleGaze.picture(n, _pictures.size())
		var pic: Dictionary = _companion_picture() if k == BubbleGaze.COMPANION else _pictures[k]
		_fx.gaze_bubble(_view_center(), pic)
		if n == 1:
			_say_once("gaze", String((_cfg.get("gaze", {}) as Dictionary).get("line", "")))
	_gaze_look -= delta
	if _gaze_look <= 0.0 and level > 0.5 and kit.companion.is_met():
		_gaze_look = 7.0
		var b := _fx.a_bubble()
		if b != Vector2.INF:
			kit.companion.glance_toward(b)


## Bubble-gazing's strength right now, 0..1 (tests).
func gaze_level() -> float:
	return _gaze.level if _gaze != null else 0.0


# ── every frame ─────────────────────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	if _cfg.is_empty():
		return
	_clock += delta
	if not _rings.is_empty():
		_hear_rings()
	if not _spot_entries.is_empty():
		_hear_pops()
	_join_acc += delta
	if _join_acc >= JOIN_STEP:
		_join_acc = 0.0
		_look_for_joins()
	if not _pairs.is_empty() or not _joined_nodes.is_empty():
		_place_walls()
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_check_day()
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_lying_down = _gaze != null and _on_pillow()
		_look_at_breaths()
	_step_aloft(delta)
	_step_gaze(delta)
	if _sugar:
		_sugar_look -= delta
		if _sugar_look <= 0.0:
			_sugar_look = SUGAR_LOOK
			if kit.companion.is_met() and not kit.player.is_sitting():
				kit.companion.glance_toward(kit.companion.position + Vector2(_rng.randf_range(-20.0, 20.0), -90.0))
	for v in _views.values():
		(v as BreathView).breathe(_clock)
	if _fx.busy():
		_fx.tick(delta, _view_center())


## Where the camera looks (the player, in a headless run).
func _view_center() -> Vector2:
	var cam := kit.host.get_viewport().get_camera_2d() if kit.host.is_inside_tree() else null
	return cam.get_screen_center_position() if cam != null else kit.player.position


## One breath lying about, in the y-sorted scenery: settled in its bubble (which breathes, slowly), popped into what it
## became, or softening back into the ground. Redrawn only when its look changes; the settled one's slow breath is a
## scale on the node, not a redraw.
class BreathView extends Node2D:
	const CELL := Vector2(40, 48)    # in the world; the atlas is drawn @2x
	const BASE := Vector2(20, 44)

	var atlas: Texture2D = null
	var kind := ""
	var row := -1
	var stage := -1
	var fade := 1.0
	var _pal: Texture2D = null
	var _bubble: Texture2D = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var bp := "res://assets/sprites/bd_gaze_bubble.png"
		_bubble = load(bp) if ResourceLoader.exists(bp) else null

	func set_look(k: String, r: int, s: int, f: float) -> void:
		var f2 := snappedf(f, 0.05)
		if k == kind and r == row and s == stage and is_equal_approx(f2, fade):
			return
		if k != kind and r < 0:
			var path := "res://assets/pals/%s_0@2x.png" % k
			_pal = load(path) if ResourceLoader.exists(path) else null
		kind = k
		row = r
		stage = s
		fade = f2
		if stage != 0:
			scale = Vector2.ONE
		queue_redraw()

	## The settled breath's slow breathing (a scale about its foot); nothing for the others.
	func breathe(t: float) -> void:
		if stage == 0:
			var b := 0.04 * sin(t * 1.3 + position.x * 0.01)
			scale = Vector2(1.0 + b, 1.0 - b * 0.6)

	func _draw() -> void:
		var a := clampf(fade, 0.0, 1.0)
		if row >= 0 and atlas != null:
			var src := Rect2(CELL.x * 2.0 * stage, CELL.y * 2.0 * row, CELL.x * 2.0, CELL.y * 2.0)
			draw_texture_rect_region(atlas, Rect2(-BASE, CELL), src, Color(1, 1, 1, a))
			return
		if _pal == null:
			return
		# the rare one: a brand-new creature (its own sprite's front, resting frame), in its bubble until popped
		var size := Vector2(40, 40) * (0.75 if stage == 0 else (0.6 if stage == 2 else 1.0))
		draw_texture_rect_region(_pal, Rect2(Vector2(-size.x * 0.5, -size.y * 0.75), size), Rect2(0, 0, 64, 64),
			Color(1, 1, 1, a * (0.6 if stage == 0 else 1.0)))
		if stage == 0 and _bubble != null:
			draw_texture_rect(_bubble, Rect2(Vector2(-17, -34), Vector2(34, 34)), false)


## BOBBLEDOWN's small moving things, drawn in the world just above the scenery: the breath aloft (and the water
## heaving before it), pops and plips, sugar falling, the gazing bubbles, the lullaby's big bubble. Only ticks and
## redraws while one of them is there.
class BobbleFx extends Node2D:
	const FPS := 20.0
	const BOX := Vector2(760, 460)    # sugar falls in a box this size round the view, wrapping, anchored to the world
	const FLAKES := 70
	const SUGAR := [Color(1, 1, 1), Color(1.0, 0.8, 0.9), Color(0.78, 0.9, 1.0), Color(1.0, 0.95, 0.7), Color(0.86, 0.8, 1.0)]

	var sugar := false
	var gaze_level := 0.0
	var breath: Dictionary = {}       # BurblerBreath.aloft, plus "pic"
	var _flakes: Array = []           # [{ p: Vector2 (box space), v, c, ph }]
	var _bubbles: Array = []          # gazing: [{ p, v, r, pic, age, ph }]
	var _big: Dictionary = {}         # the lullaby's bubble: { p, age }
	var _pops: Array = []             # [{ p, d, age, life, r, c }] little bubbles and drops
	var _rings: Array = []            # [{ p, age, life, r }] a plip's or a burst's ring
	var _center := Vector2.ZERO
	var _time := 0.0
	var _since := 0.0
	var _bubble_tex: Texture2D = null
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		_rng.randomize()
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var path := "res://assets/sprites/bd_gaze_bubble.png"
		_bubble_tex = load(path) if ResourceLoader.exists(path) else null
		for i in FLAKES:
			_flakes.append({ "p": Vector2(_rng.randf() * BOX.x, _rng.randf() * BOX.y), "v": _rng.randf_range(12.0, 24.0),
				"c": SUGAR[i % SUGAR.size()], "ph": _rng.randf() * TAU, "s": _rng.randf_range(0.7, 1.3) })

	func busy() -> bool:
		return sugar or not breath.is_empty() or not _bubbles.is_empty() or not _big.is_empty() or not _pops.is_empty() \
			or not _rings.is_empty()

	## The breath aloft (BurblerBreath.aloft plus "pic"), or {} when there's none in view: cleared at once.
	func set_breath(a: Dictionary) -> void:
		if a.is_empty() and not breath.is_empty():
			queue_redraw()
		breath = a

	func gaze_count() -> int:
		return _bubbles.size()

	## A gazing bubble starts just below the view, holding `pic` ({ tex, rect }, or {} for an empty one).
	func gaze_bubble(center: Vector2, pic: Dictionary) -> void:
		_bubbles.append({ "p": center + Vector2(_rng.randf_range(-230.0, 230.0), 200.0), "v": _rng.randf_range(15.0, 22.0),
			"r": _rng.randf_range(15.0, 24.0), "pic": pic, "age": 0.0, "ph": _rng.randf() * TAU })

	## Where one of the gazing bubbles is (for the companion to look at), or INF.
	func a_bubble() -> Vector2:
		return _bubbles[_bubbles.size() - 1]["p"] if not _bubbles.is_empty() else Vector2.INF

	func big_bubble(at: Vector2) -> void:
		_big = { "p": at, "o": at, "age": 0.0 }

	func has_big_bubble() -> bool:
		return not _big.is_empty()

	## A breath popping: a ring flung out and a scatter of little bubbles.
	func burst(at: Vector2) -> void:
		_rings.append({ "p": at, "age": 0.0, "life": 0.6, "r": 14.0 })
		for k in 9:
			_pops.append({ "p": at, "d": Vector2.from_angle(TAU * k / 9.0 + 0.3) * _rng.randf_range(14.0, 26.0), "age": 0.0,
				"life": 1.1, "r": 2.6, "c": Color(1, 1, 1) })

	## Two joined bubbles letting go: a small ring where the wall was, and three drops.
	func plip(at: Vector2) -> void:
		_rings.append({ "p": at, "age": 0.0, "life": 0.4, "r": 5.0 })
		for k in 3:
			_pops.append({ "p": at, "d": Vector2.from_angle(TAU * k / 3.0 - PI * 0.5) * 9.0, "age": 0.0, "life": 0.5,
				"r": 1.2, "c": Color(1.0, 0.86, 0.95) })

	func tick(delta: float, center: Vector2) -> void:
		_center = center
		_time += delta
		if sugar:
			for f in _flakes:
				var p: Vector2 = f["p"]
				p.y = fposmod(p.y + float(f["v"]) * delta, BOX.y)
				p.x = fposmod(p.x + sin(_time * 0.9 + float(f["ph"])) * 6.0 * delta, BOX.x)
				f["p"] = p
		var top := center.y - 220.0
		for b in _bubbles:
			b["age"] = float(b["age"]) + delta
			b["p"] = (b["p"] as Vector2) + Vector2(sin(_time * 0.7 + float(b["ph"])) * 5.0, -float(b["v"])) * delta
		_bubbles = _bubbles.filter(func(b: Dictionary) -> bool: return (b["p"] as Vector2).y + float(b["r"]) > top)
		if not _big.is_empty():
			_big["age"] = float(_big["age"]) + delta
			var a := float(_big["age"])
			_big["p"] = (_big["o"] as Vector2) + Vector2(sin(a * 0.6) * 10.0, -a * 13.0)
			if a > 13.0:
				for k in 10:
					_pops.append({ "p": (_big["p"] as Vector2), "d": Vector2.from_angle(TAU * k / 10.0) * _rng.randf_range(18.0, 34.0),
						"age": 0.0, "life": 1.6, "r": 3.0, "c": Color(1, 1, 1) })
				_big = {}
		for q in _pops:
			q["age"] = float(q["age"]) + delta
		_pops = _pops.filter(func(q: Dictionary) -> bool: return float(q["age"]) < float(q["life"]))
		for q in _rings:
			q["age"] = float(q["age"]) + delta
		_rings = _rings.filter(func(q: Dictionary) -> bool: return float(q["age"]) < float(q["life"]))
		_since += delta
		if _since >= 1.0 / FPS:
			_since = 0.0
			queue_redraw()
		if not busy():
			queue_redraw()   # one last time, to clear

	func _draw() -> void:
		if sugar:
			var tl := _center - BOX * 0.5
			for f in _flakes:
				var p: Vector2 = tl + (f["p"] as Vector2)
				var tw := 0.55 + 0.45 * sin(_time * 3.0 + float(f["ph"]))
				var c: Color = f["c"]
				draw_circle(p, 0.9 * float(f["s"]), Color(c.r, c.g, c.b, 0.75 * tw + 0.2))
		_draw_breath()
		for b in _bubbles:
			var a := clampf(float(b["age"]) / 1.5, 0.0, 1.0) * gaze_level
			_draw_bubble(b["p"], float(b["r"]), a, b["pic"])
		if not _big.is_empty():
			var age := float(_big["age"])
			var a := clampf(age / 1.2, 0.0, 1.0) * (1.0 - smoothstep(11.5, 13.0, age))
			_draw_bubble(_big["p"], 22.0 + age * 0.8, a, {})
		for q in _pops:
			var t := float(q["age"]) / float(q["life"])
			var c: Color = q["c"]
			if float(q["r"]) > 2.0:
				_draw_bubble((q["p"] as Vector2) + (q["d"] as Vector2) * sqrt(t), float(q["r"]) + 2.0 * t, 1.0 - t, {})
			else:
				draw_circle((q["p"] as Vector2) + (q["d"] as Vector2) * sqrt(t), float(q["r"]) * (1.0 - t * 0.5), Color(c.r, c.g, c.b, 0.9 * (1.0 - t)))
		for q in _rings:
			var t := float(q["age"]) / float(q["life"])
			draw_arc(q["p"], float(q["r"]) * (1.0 + t * 1.4), 0.0, TAU, 24, Color(1, 1, 1, 0.6 * (1.0 - t)), 1.2, true)

	## The breath aloft: the water heaving (swell), then the bubble over its shadow, a faint picture of what it'll be.
	func _draw_breath() -> void:
		if breath.is_empty():
			return
		var g: Vector2 = breath["ground"]
		if String(breath["phase"]) == BurblerBreath.SWELL:
			var t := float(breath["t"])
			for k in 3:
				var u := fposmod(t * 1.5 + k / 3.0, 1.0)
				draw_arc(g, 10.0 + u * 34.0, 0.0, TAU, 32, Color(1, 1, 1, 0.45 * (1.0 - u) * t), 1.4, true)
			return
		var h := float(breath["height"])
		var r := float(breath["radius"])
		var shade := clampf(1.0 - h / 90.0, 0.25, 1.0)
		draw_set_transform(g, 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, r * 0.9, Color(0.44, 0.32, 0.52, 0.16 * shade), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		var wob := 1.0 + 0.03 * sin(_time * 2.1)
		_draw_bubble(g - Vector2(0, h + r * 0.4), r * wob, 1.0, breath.get("pic", {}), 0.55)

	func _draw_bubble(p: Vector2, r: float, a: float, pic: Dictionary, pic_alpha := 0.5) -> void:
		if a <= 0.01:
			return
		if not pic.is_empty() and pic.get("tex") != null:
			var rect: Rect2 = pic["rect"]
			var s := (r * 1.35) / maxf(rect.size.x, rect.size.y)
			var size := rect.size * s
			draw_texture_rect_region(pic["tex"], Rect2(p - size * 0.5 + Vector2(0, r * 0.08), size), rect, Color(1, 1, 1, pic_alpha * a))
		if _bubble_tex != null:
			draw_texture_rect(_bubble_tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, 0.9 * a))
		else:
			draw_arc(p, r, 0.0, TAU, 32, Color(1, 1, 1, 0.6 * a), 1.0, true)
