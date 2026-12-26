extends Node
## DRIFTHALLOW's three winter pleasures (the owner's yeses, 2026-12-06; docs/worlds/drifthallow.md, "The owner's three
## yeses"), kept beside the world's director (mechanics/worlds/drifthallow.gd), which makes one, feeds it every frame
## and hands it taps, Use and the world's events. Everything is read from the spec's `dh_life` block:
##
##   * A SNOWMAN TO BUILD (`snowmen`): four patches of good snow. Walk up to one and Use (or tap it): you roll the next
##     part (a snowball, bigger, the middle, the head, the face), your companion nosing it along, and the server adds
##     the step for everyone (Server.Worlds.Drifthallow, `snowman`). Two can build one, a step each. It stands a while,
##     then slumps softly back into the snow (DhSnowman); a pat brings a slumping one back into shape. Whoever gives
##     it its face, their companion gives it a topper of its own shape (fox ears, a bird's twig crest). Everyone who
##     helped is paid a little, once a UTC day (`snowman_paid`).
##   * SKATING (`skate`): on the round of Glasswater swept clear every night (and on a clear-ice day all of it) your
##     feet glide (PlayerView.glide: slow to start, slow to stop, the stride slowed to a push and a coast). Blades
##     leave thin lines that fade; you leave no prints. A sharp turn at speed is a wobble, arms out, never a fall; a
##     hard turn back is a stop in a spray of ice. Skate close to a friend and you link hands (a gentle pull keeps you
##     together, on both screens). Your companion comes too in its own shape's way (a fox skids, a rabbit slides, a
##     bird skims beside you, a cat watches from the edge). All on your own screen: nothing is sent.
##   * ICE FISHING (`ice_fishing`, and the spec's `fishing` block, read by FishingWater and Server.Fishing): sit on
##     the stool by one of the four holes and fish as anywhere else (FishingDirector does all of it). The lake's own
##     catches are the glass char and, rarely, the starfin; a word when either comes up.
##
## Cost: the skating check every frame (a few circles), the rest on the director's 0.25 s step. The snowmen redraw
## only when they change or slump; the blade lines at 4 fps while there are any.

const SNOW_STEP := 0.25
const PAIR_BREAK := 1.7       # linked hands let go beyond this many times `pair.near`

var kit: WorldKit
var dir: Node                  # the world's director (its _say, _puff and _later)

# snowmen
var _sm: Dictionary = {}
var _spots: Array = []         # [Vector2]
var _state: Array = []         # per spot { steps, until, topper }
var _views: Array = []         # per spot SnowmanView
var _entries: Array = []       # per spot interactable
var _helped: Dictionary = {}   # spot -> ms we last added a step there (this snowman)
var _asked_pay: Dictionary = {}
var _rolling: Dictionary = {}  # { spot, t, puff }
var _gap_left := 0.0
var _acc := 0.0
var _near_spot := -1
var _near_age := INF
var _near_from := Vector2.INF
var _skew_ms := 0              # for tests and looks: pretend this much more time has passed
## How a step goes to the server (a test stubs it).
var send_snowman: Callable = func(i: int, form: String) -> void: Net.send_world("snowman", { "spot": i, "form": form })
var send_paid: Callable = func(i: int) -> void: Net.send_world("snowman_paid", { "spot": i })

# skating
var _sk: Dictionary = {}
var _rink := Vector3.ZERO
var _circles: Array = []
var _inset := 14.0
var _clear := false
var _on_ice := false
var _rink_view: Node2D = null
var _blades: BladeLines = null
var _last_mark := Vector2.INF
var _peer_marks: Dictionary = {}   # peer id -> last mark position
var _wobble_cd := 0.0
var _wobbles := 0
var _linked := ""                  # the peer whose hand we hold
var _link_t := 0.0
var _link_cand := ""
var _hands: HandLine = null
var _paired_with: Dictionary = {}  # peer ids we've had a word about
var _comp_t := 0.0
var _side := 1.0
var _skate_rng := RandomNumberGenerator.new()

# ice fishing
var _fish: Dictionary = {}
var _stools: Dictionary = {}       # seat index -> the hole it faces
var _on_stool := -1
var _cast_here := false
var last_catch_line := ""          # the lake's own word for the last catch of its own (for a test)


func setup(k: WorldKit, director: Node, data: Dictionary, life: Dictionary, circles: Array) -> void:
	kit = k
	dir = director
	_skate_rng.randomize()
	_circles = circles
	_configure_snowmen(life.get("snowmen", {}))
	_configure_skate(life.get("skate", {}))
	_configure_fishing(life.get("ice_fishing", {}), data)
	Net.fish_caught.connect(_on_fish_caught)


# ── for tests and looks ──────────────────────────────────────────────────────────────────────────────────────────

func snowman_state(i: int) -> Dictionary:
	var s: Dictionary = _state[i]
	var left := _left(i)
	return { "steps": int(s["steps"]), "left_ms": left, "stage": DhSnowman.stage(int(s["steps"]), left),
		"action": DhSnowman.action(int(s["steps"]), left, _sm), "topper": String(s["topper"]),
		"slump": DhSnowman.slump(left, _sm) if int(s["steps"]) > 0 else 0.0 }


func snowman_entry(i: int) -> Dictionary:
	return _entries[i]


func snowman_view(i: int) -> Node2D:
	return _views[i]


func spot_at(i: int) -> Vector2:
	return _spots[i]


func spot_count() -> int:
	return _spots.size()


func is_rolling() -> bool:
	return not _rolling.is_empty()


## Pretend `secs` more seconds have passed for the snowmen (a test, or a look at one slumping).
func age_snowmen(secs: float) -> void:
	_skew_ms += int(secs * 1000.0)
	_refresh_snowmen()


func on_ice() -> bool:
	return _on_ice


func blades() -> BladeLines:
	return _blades


func linked_with() -> String:
	return _linked


func rink_view() -> Node2D:
	return _rink_view


func set_clear(on: bool) -> void:
	_clear = on
	if _rink_view != null:
		_rink_view.visible = not on


func stool_seats() -> Dictionary:
	return _stools


# ── per frame ────────────────────────────────────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	if kit == null or kit.player == null:
		return
	_update_skate(delta)
	_update_roll(delta)
	_near_age += delta
	_acc += delta
	if _acc >= SNOW_STEP:
		var dt := _acc
		_acc = 0.0
		_gap_left = maxf(0.0, _gap_left - dt)
		_refresh_snowmen()
		_update_stool()


# ── a snowman to build ───────────────────────────────────────────────────────────────────────────────────────────

func _configure_snowmen(cfg: Dictionary) -> void:
	_sm = cfg
	if _sm.is_empty():
		return
	var tex_path := String(_sm.get("sprite", ""))
	var top_path := String(_sm.get("topper_sprite", ""))
	var tex: Texture2D = load(tex_path) if ResourceLoader.exists(tex_path) else null
	var top: Texture2D = load(top_path) if ResourceLoader.exists(top_path) else null
	var i := 0
	for s in _sm.get("spots", []):
		var at := WorldData.to_vec2((s as Dictionary).get("at", [0, 0]))
		_spots.append(at)
		_state.append({ "steps": 0, "until": 0, "topper": "" })
		var v := SnowmanView.new()
		v.name = "DhSnowman%d" % i
		v.position = at
		v.setup(tex, top, WorldData.to_vec2(_sm.get("frame", [32, 48])), WorldData.to_vec2(_sm.get("foot", [16, 46])),
			WorldData.to_vec2(_sm.get("topper_frame", [20, 14])), WorldData.to_vec2(_sm.get("topper_at", [10, 13])),
			Vector2(16, 8))
		kit.scenery.add_child(v)
		_views.append(v)
		var e := { "pos": at, "label": "", "id": "dh_snowman_%d" % i, "tags": ["small", "soft"], "kind": "prop",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "dh_snowman": i,
			"prompt": "Examine", "reach": float(_sm.get("reach", 44.0)), "_taken": false }
		kit.interactables.append(e)
		_entries.append(e)
		i += 1
	_refresh_snowmen(true)


func _ms() -> int:
	return Time.get_ticks_msec() + _skew_ms


func _left(i: int) -> int:
	return maxi(0, int(_state[i]["until"]) - _ms())


## Bring each patch's picture and its tap up to date (cheap: four snowmen, a few numbers each).
func _refresh_snowmen(force := false) -> void:
	var changed := false
	for i in _spots.size():
		var s: Dictionary = _state[i]
		var left := _left(i)
		var steps := int(s["steps"])
		var stage := DhSnowman.stage(steps, left)
		var slump := DhSnowman.slump(left, _sm) if stage > 0 else 0.0
		(_views[i] as SnowmanView).show_state(stage, slump, String(s["topper"]) if stage >= DhSnowman.STEPS else "")
		if stage == 0 and _helped.has(i):
			_helped.erase(i)
			_asked_pay.erase(i)
		var e: Dictionary = _entries[i]
		var action := DhSnowman.action(steps, left, _sm)
		var prompt := "Examine"   # a standing snowman just wants looking at
		if action == "step":
			prompt = _verb(stage)
		elif action == "pat":
			prompt = "Pat it back up"
		var label := _pick(_sm.get("labels", []), stage)
		if force or prompt != String(e["prompt"]) or label != String(e["label"]):
			e["prompt"] = prompt
			e["label"] = label
			e["lore"] = _pick(_sm.get("lore", []), stage)
			changed = true
	if changed:
		kit.invalidate_nearest()


func _verb(stage: int) -> String:
	return _pick(_sm.get("verbs", []), clampi(stage, 0, DhSnowman.STEPS - 1))


static func _pick(list: Variant, i: int) -> String:
	if not list is Array or (list as Array).is_empty():
		return ""
	return String((list as Array)[clampi(i, 0, (list as Array).size() - 1)])


func _line(key: String) -> String:
	return String((_sm.get("lines", {}) as Dictionary).get(key, ""))


## The patch in reach of where you stand, or -1 (cached: asked again only once you've moved).
func nearest_spot() -> int:
	var p := kit.player.position
	if _near_age < 0.5 and p.distance_squared_to(_near_from) < 16.0:
		return _near_spot
	_near_from = p
	_near_age = 0.0
	_near_spot = -1
	var reach := float(_sm.get("reach", 44.0))
	var best := INF
	for i in _spots.size():
		var d := p.distance_to(_spots[i])
		if d <= reach and d < best:
			best = d
			_near_spot = i
	return _near_spot


## A touch on patch `i` (Use, or a tap on it): the next step (after a little rolling), a pat, or a look.
func touch(i: int) -> void:
	if i < 0 or i >= _spots.size() or not _rolling.is_empty():
		return
	if kit.player.position.distance_to(_spots[i]) > float(_sm.get("reach", 44.0)) + 12.0:
		kit.hint(_line("away"))
		return
	var s: Dictionary = _state[i]
	var left := _left(i)
	var action := DhSnowman.action(int(s["steps"]), left, _sm)
	if action == "none":
		kit.hint(String(_entries[i]["lore"]))
		return
	if _gap_left > 0.0:
		return
	_gap_left = float(_sm.get("gap_s", 2.5))
	kit.player.look_toward(_spots[i] - kit.player.position)
	if action == "pat":
		dir._puff(_spots[i] + Vector2(0, -6), 4)
		send_snowman.call(i, _form())
		return
	# roll it: a moment of pushing snow about, your companion nosing in, then the step goes to the server
	_rolling = { "spot": i, "t": 0.0, "puff": 0.0 }
	if kit.companion != null and kit.companion.is_met() and kit.companion.pending_command() == "":
		var side := Vector2(18.0 if kit.player.position.x < _spots[i].x else -18.0, 4.0)
		kit.companion.issue_command("visit", _spots[i] + side)
		kit.companion.postpone_form_drift(10.0)


func _update_roll(delta: float) -> void:
	if _rolling.is_empty():
		return
	var i := int(_rolling["spot"])
	_rolling["t"] = float(_rolling["t"]) + delta
	_rolling["puff"] = float(_rolling["puff"]) - delta
	if float(_rolling["puff"]) <= 0.0:
		_rolling["puff"] = 0.35
		dir._puff(_spots[i] + Vector2(_skate_rng.randf_range(-8, 8), _skate_rng.randf_range(-2, 4)), 3)
	if kit.companion != null and kit.companion.position.distance_to(_spots[i]) < 30.0:
		dir._say("snowman_companion", _line("companion"))
	if float(_rolling["t"]) >= float(_sm.get("roll_s", 1.4)):
		_rolling = {}
		send_snowman.call(i, _form())


func _form() -> String:
	return kit.companion.current_form_species() if kit.companion != null and kit.companion.is_met() else ""


func _set_all(list: Variant) -> void:
	if not list is Array:
		return
	var now := _ms()
	for v in list:
		if not v is Dictionary:
			continue
		var i := int((v as Dictionary).get("spot", -1))
		if i < 0 or i >= _state.size():
			continue
		_state[i] = { "steps": int(v.get("steps", 0)), "until": now + int(v.get("left_ms", 0)),
			"topper": String(v.get("topper", "")) }
	_refresh_snowmen(true)


func _on_snowman(payload: Dictionary) -> void:
	_set_all(payload.get("snowmen", []))
	var i := int(payload.get("spot", -1))
	if i < 0 or i >= _spots.size():
		return
	var kind := String(payload.get("kind", ""))
	var steps := int(_state[i]["steps"])
	var mine := String(payload.get("by", "")) == Net.local_id()
	_views[i].pop()
	if mine:
		if kind == "pat":
			kit.hint(_line("pat"))
			return
		_helped[i] = _ms()
		var steps_lines: Array = (_sm.get("lines", {}) as Dictionary).get("steps", [])
		if steps >= 1 and steps <= steps_lines.size():
			kit.hint(String(steps_lines[steps - 1]))
		if steps >= DhSnowman.STEPS:
			_asked_pay[i] = true    # the server pays the finisher straight away
			var topper := String(_state[i]["topper"])
			var tl := String((_sm.get("topper_lines", {}) as Dictionary).get(topper, ""))
			if kit.companion != null and kit.companion.is_met():
				kit.companion.delight_at(_spots[i])
				if tl != "":
					dir._later(2.6, func() -> void: kit.hint(tl))
		return
	# someone else
	if kind != "step":
		return
	var near := kit.player.position.distance_to(_spots[i]) < float(_sm.get("help_near", 90.0))
	if near and _helped.has(i) and _ms() - int(_helped[i]) < 120_000:
		dir._say("snowman_together", _line("together"))
	elif kit.player.position.distance_to(_spots[i]) < 480.0 and not near:
		dir._say("snowman_friend", _line("friend"))
	if steps >= DhSnowman.STEPS and _helped.has(i) and not _asked_pay.has(i):
		_asked_pay[i] = true
		send_paid.call(i)
	if kit.companion != null and kit.companion.is_met() and kit.player.position.distance_to(_spots[i]) < 300.0:
		kit.companion.glance_toward(_spots[i])


func on_world_event(event: String, payload: Dictionary) -> bool:
	match event:
		"snowmen":
			_set_all(payload.get("snowmen", []))
		"snowman":
			_on_snowman(payload)
		"snowman_paid":
			var line := _line("paid")
			kit.hint(line % int(payload.get("coins", 0)) if line.contains("%d") else line)
			if payload.has("balance"):
				kit.wallet(int(payload["balance"]))
		"snowman_refused":
			match String(payload.get("reason", "")):
				"away":
					kit.hint(_line("away"))
				"standing":
					kit.hint(_line("standing"))
		_:
			return false
	return true


func on_entry(entry: Dictionary) -> bool:
	if not entry.has("dh_snowman"):
		return false
	var i := int(entry["dh_snowman"])
	var s := snowman_state(i)
	if String(s["action"]) == "none" or kit.player.position.distance_to(_spots[i]) > float(_sm.get("reach", 44.0)) + 12.0:
		var lore := String(entry.get("lore", ""))
		if float(s["slump"]) > 0.0 and int(s["stage"]) >= DhSnowman.STEPS:
			lore = _line("slumping")
		kit.hint(lore)
		if kit.companion != null:
			kit.companion.notify_interaction(_spots[i], "dh_snowman", ["small", "soft"])
		return true
	touch(i)
	return true


func place_action() -> Dictionary:
	_cast_here = false
	if _on_stool >= 0 and kit.player.is_sitting():
		# sat by a hole with the rod in hand, Use casts (a bench's "Stand up" would otherwise have the button)
		var fd: Variant = _fishing()
		if fd != null and RodStyle.is_rod(fd.held_key()) and String(fd.get("_phase")) == "":
			_cast_here = true
			return { "verb": "Cast", "icon": "rod", "rank": 1 }
	if _sm.is_empty() or not _rolling.is_empty():
		return {}
	var i := nearest_spot()
	if i < 0:
		return {}
	var prompt := String(_entries[i]["prompt"])
	if prompt == "" or prompt == "Examine":
		return {}
	return { "verb": prompt, "icon": "dh_snowball", "rank": 3, "dh_snowman": i }


func place_use() -> void:
	if _cast_here:
		var fd: Variant = _fishing()
		if fd != null:
			fd._try_cast()
		return
	touch(nearest_spot())


func _fishing() -> Variant:
	return kit.host.get("_fishing_dir") if kit.host != null else null


# ── skating ──────────────────────────────────────────────────────────────────────────────────────────────────────

func _configure_skate(cfg: Dictionary) -> void:
	_sk = cfg
	if _sk.is_empty():
		return
	var r: Dictionary = _sk.get("rink", {})
	var c := WorldData.to_vec2(r.get("center", [0, 0]))
	_rink = Vector3(c.x, c.y, float(r.get("radius", 0.0)))
	_inset = float(_sk.get("lake_inset", 14.0))
	_blades = BladeLines.new()
	_blades.name = "DhBladeLines"
	_blades.life = float(_sk.get("mark_life", 150.0))
	kit.world_art.add_child(_blades)
	if _rink.z > 0.0:
		_rink_view = dir.make_rink(c, _rink.z, float(_sk.get("rink_alpha", 0.5)))
		var rim := RinkRim.new()
		rim.name = "DhRinkRim"
		rim.position = c
		rim.radius = _rink.z
		_rink_view.add_child(rim)
		rim.position = c - _rink_view.position
	_hands = HandLine.new()
	_hands.name = "DhHands"
	_hands.visible = false
	kit.scenery.add_child(_hands)


## Whether `p` is skating ice right now (the swept round, or all the lake on a clear day).
func is_ice(p: Vector2) -> bool:
	return DhSkate.on_ice(p, _rink, _circles, _clear, _inset)


## Whether `p` is on the lake at all (the snow's prints aren't left there: it's ice).
func on_lake(p: Vector2) -> bool:
	return DhSkate.on_ice(p, _rink, _circles, true, 0.0)


func _update_skate(delta: float) -> void:
	if _sk.is_empty():
		return
	var pl := kit.player
	var on := is_ice(pl.position) and not pl.is_sitting()
	var lines: Dictionary = _sk.get("lines", {})
	if on != _on_ice:
		_on_ice = on
		if on:
			pl.glide = _sk.get("glide", {})
			dir._say("skate_first", String(lines.get("first", "")))
			if _clear:
				dir._say("skate_clear", String(lines.get("clear", "")))
			_comp_t = 1.0
			_last_mark = pl.position
		else:
			pl.glide = {}
			if pl.velocity.length() > 40.0 and not pl.is_sitting():
				dir._say("skate_off", String(lines.get("off", "")))
			_let_go()
	_update_remote_skaters(delta)
	if not on:
		return
	# blade lines behind you
	if pl.position.distance_to(_last_mark) >= float(_sk.get("mark_step", 7.0)):
		if pl.velocity.length() > 20.0:
			_blades.add(_last_mark, pl.position)
		_last_mark = pl.position
	# wobbles and stops: a sharp turn at speed is never a fall
	_wobble_cd = maxf(0.0, _wobble_cd - delta)
	var want: Vector2 = pl._input_direction()
	var wcfg: Dictionary = _sk.get("wobble", {})
	if _wobble_cd <= 0.0 and DhSkate.wobble(pl.velocity, want, wcfg):
		_wobble_cd = float(wcfg.get("cooldown", 6.0))
		if pl.velocity.normalized().dot(want.normalized()) < -0.85:
			_stop(pl)
		else:
			_wobble(pl)
	_update_pair(delta)
	_update_companion(delta)


func _wobble(pl: PlayerView) -> void:
	var tw := pl.create_tween()
	tw.tween_property(pl, "rotation", 0.20, 0.14)
	tw.tween_property(pl, "rotation", -0.16, 0.22)
	tw.tween_property(pl, "rotation", 0.08, 0.18)
	tw.tween_property(pl, "rotation", 0.0, 0.16)
	var ws: Array = (_sk.get("lines", {}) as Dictionary).get("wobble", [])
	if _wobbles < ws.size():
		dir._say("skate_wobble_%d" % _wobbles, String(ws[_wobbles]))
	_wobbles += 1
	if kit.companion != null and kit.companion.is_met():
		kit.companion.glance_toward(pl.position)


func _stop(pl: PlayerView) -> void:
	pl.velocity *= 0.35
	dir._puff(pl.position + pl.velocity.normalized() * 6.0, 7)
	dir._say("skate_stop", String((_sk.get("lines", {}) as Dictionary).get("stop", "")))


## Friends on the ice: their stride slows to a glide and their blades leave lines too (from where they're drawn).
func _update_remote_skaters(_delta: float) -> void:
	if kit.presence == null:
		return
	var pairs: Dictionary = kit.presence.get("_remote_pairs")
	for id in pairs:
		var rp: Variant = (pairs[id] as Dictionary).get("player")
		if rp == null or not is_instance_valid(rp):
			continue
		var p := rp as PlayerView
		var ice := is_ice(p.position)
		if ice and p.glide.is_empty():
			p.glide = { "fps": float((_sk.get("glide", {}) as Dictionary).get("fps", 3.0)) }
		elif not ice and not p.glide.is_empty():
			p.glide = {}
		if not ice:
			_peer_marks.erase(id)
			continue
		var last: Vector2 = _peer_marks.get(id, p.position)
		if p.position.distance_to(last) >= float(_sk.get("mark_step", 7.0)):
			_blades.add(last, p.position)
			last = p.position
		_peer_marks[id] = last


## Holding hands: a friend skating within `pair.near` of you for `pair.hold` s links hands; a gentle pull keeps your
## two speeds together (their screen does the same for them), and a hand-line is drawn between you.
func _update_pair(delta: float) -> void:
	var pc: Dictionary = _sk.get("pair", {})
	if kit.presence == null:
		return
	var pl := kit.player
	if _linked != "":
		var other := kit.presence.peer_avatar(_linked) as PlayerView
		if other == null or not is_ice(other.position) or pl.position.distance_to(other.position) > float(pc.get("near", 36.0)) * PAIR_BREAK:
			_let_go()
			return
		pl.velocity = DhSkate.pull(pl.velocity, other.velocity, delta, pc)
		_hands.show_between(pl, other)
		return
	var best := ""
	var pairs: Dictionary = kit.presence.get("_remote_pairs")
	for id in pairs:
		var rp: Variant = (pairs[id] as Dictionary).get("player")
		if rp == null or not is_instance_valid(rp):
			continue
		if is_ice((rp as Node2D).position) and DhSkate.pair(pl.position, (rp as Node2D).position, pc):
			best = String(id)
			break
	if best == "" or best != _link_cand:
		_link_cand = best
		_link_t = 0.0
		return
	_link_t += delta
	if _link_t >= float(pc.get("hold", 1.0)):
		_linked = best
		if not _paired_with.has(best):
			_paired_with[best] = true
			var line := String((_sk.get("lines", {}) as Dictionary).get("pair", ""))
			kit.hint(line % kit.presence.peer_name(best) if line.contains("%s") else line)


func _let_go() -> void:
	_linked = ""
	_link_cand = ""
	_link_t = 0.0
	if _hands != null:
		_hands.visible = false


## Your companion on the ice, its own shape's way: dashing on ahead and to the side every few seconds (a fox or wolf
## skids, a rabbit slides on its belly, a bird skims), or, a cat, sitting at the edge to watch.
func _update_companion(delta: float) -> void:
	var c := kit.companion
	if c == null or not c.is_met() or c.is_resting():
		return
	_comp_t -= delta
	if _comp_t > 0.0:
		return
	var cc: Dictionary = _sk.get("companion", {})
	var gap: Array = cc.get("gap", [2.6, 4.4])
	_comp_t = _skate_rng.randf_range(float(gap[0]), float(gap[1]))
	var pc := c.pending_command()
	if pc == "come" or pc == "pet":
		return
	var way := DhSkate.way(c.current_form_species(), cc)
	if way == "":
		return
	var said: Dictionary = (_sk.get("lines", {}) as Dictionary).get("companion", {})
	if way == "watch":
		var edge: Vector2 = dir._nearest_shore(kit.player.position)
		if c.position.distance_to(edge) > 20.0:
			c.issue_command("visit", edge)
		else:
			c.glance_toward(kit.player.position)
		dir._say("skate_comp_watch", String(said.get("watch", "")))
		return
	_side = -_side
	var spot := DhSkate.dash_spot(kit.player.position, kit.player.velocity, _side)
	if not is_ice(spot):
		spot = kit.player.position + (spot - kit.player.position) * 0.4
	c.issue_command("visit", spot)
	c.postpone_form_drift(15.0)
	if way != "skim":
		dir._later(0.9, func() -> void:
			if is_instance_valid(c) and is_ice(c.position):
				dir._puff(c.position, 5 if way == "skid" else 3)
				_blades.add(c.position - Vector2(8, 0).rotated(_skate_rng.randf_range(-0.6, 0.6)), c.position))
	dir._say("skate_comp_" + way, String(said.get(way, "")))


# ── ice fishing ──────────────────────────────────────────────────────────────────────────────────────────────────

func _configure_fishing(cfg: Dictionary, data: Dictionary) -> void:
	_fish = cfg
	if _fish.is_empty() or kit.seats == null:
		return
	var seats: SeatLogic = kit.seats.ensure_seats()
	if seats == null:
		return
	var holes: Array = (data.get("fishing", {}) as Dictionary).get("holes", []) if data.get("fishing") is Dictionary else []
	var prefix := String(_fish.get("seat_prefix", "dh_hole_stool_"))
	for i in seats.size():
		var id := String(seats.seat(i).get("id", ""))
		if not id.begins_with(prefix):
			continue
		var k := int(id.substr(prefix.length()))
		var hole: Vector2 = WorldData.to_vec2(holes[k]) if k >= 0 and k < holes.size() else (seats.seat(i)["at"] as Vector2) + Vector2(24, 0)
		_stools[i] = hole
		kit.seats.quiet_seats[i] = true   # the stool says its own word (below), not a bench's


func _update_stool() -> void:
	if _stools.is_empty():
		return
	var pl := kit.player
	var i := pl.seat_index() if pl.is_sitting() else -1
	if i == _on_stool:
		return
	_on_stool = i if _stools.has(i) else -1
	if _on_stool < 0:
		return
	var hole: Vector2 = _stools[_on_stool]
	pl.look_toward(hole - pl.position)
	var lines: Dictionary = _fish.get("lines", {})
	dir._say("fish_sit", String(lines.get("sit", "")))
	if not _owns_rod():
		dir._say("fish_no_rod", String(lines.get("no_rod", "")))
	elif kit.companion != null and kit.companion.is_met():
		dir._later(3.0, func() -> void:
			if _on_stool >= 0 and is_instance_valid(kit.companion):
				kit.companion.glance_toward(hole)
				dir._say("fish_companion", String(lines.get("companion", ""))))


func _owns_rod() -> bool:
	for it in Net.inventory():
		if it is Dictionary and RodStyle.is_rod(String((it as Dictionary).get("key", ""))):
			return true
	return false


func _on_fish_caught(item: Dictionary) -> void:
	var key := String(item.get("key", ""))
	var line := String((_fish.get("lines", {}) as Dictionary).get(key, ""))
	if line == "" or not key.begins_with("dh_"):
		return
	last_catch_line = line
	dir._later(2.2, func() -> void: kit.hint(line))


# ── drawing ──────────────────────────────────────────────────────────────────────────────────────────────────────

## One snowman patch, y-sorted in the Scenery: its stage from the six-frame atlas, squashed down and widened as it
## slumps (the untouched patch showing through as it goes), with what a companion gave it on its head. Redrawn only
## when its stage, its slump (in steps of a twentieth) or its topper change.
class SnowmanView extends Node2D:
	const TOPPERS := ["fox", "rabbit", "cat", "wolf", "bird", "sprig"]
	var _tex: Texture2D
	var _top: Texture2D
	var _frame := Vector2(32, 48)
	var _foot := Vector2(16, 46)
	var _tframe := Vector2(20, 14)
	var _tat := Vector2(10, 13)
	var _head := Vector2(16, 8)
	var _k := Vector2.ONE    # texels a world px, of the picture and of the toppers (HiArt)
	var stage := -1
	var slump := 0.0
	var topper := ""
	var _pop := 0.0

	func setup(tex: Texture2D, top: Texture2D, frame: Vector2, foot: Vector2, tframe: Vector2, tat: Vector2, head: Vector2) -> void:
		_tex = tex
		_top = top
		_frame = frame
		_foot = foot
		_tframe = tframe
		_tat = tat
		_head = head
		if tex != null:
			_k.x = 1.0 / HiArt.scale_of(tex.resource_path)
		if top != null:
			_k.y = 1.0 / HiArt.scale_of(top.resource_path)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _k.x > 1.0 else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		set_process(false)

	func show_state(st: int, sl: float, top: String) -> void:
		var q := snappedf(sl, 0.05)
		if st == stage and q == slump and top == topper:
			return
		stage = st
		slump = q
		topper = top
		queue_redraw()

	## A little bounce when someone adds to it.
	func pop() -> void:
		_pop = 1.0
		set_process(true)

	func _process(delta: float) -> void:
		_pop = maxf(0.0, _pop - delta * 3.0)
		queue_redraw()
		if _pop <= 0.0:
			set_process(false)

	func _draw() -> void:
		if _tex == null:
			return
		# the patch always lies under it (the snow it's made of, and what's left once it has gone)
		draw_texture_rect_region(_tex, Rect2(-_foot, _frame), Rect2(Vector2.ZERO, _frame * _k.x))
		if stage <= 0:
			return
		var squash := Vector2(1.0 + 0.28 * slump, maxf(0.15, 1.0 - 0.75 * slump))
		var bounce := sin(_pop * PI) * 0.06
		squash *= Vector2(1.0 - bounce * 0.5, 1.0 + bounce)
		draw_set_transform(Vector2.ZERO, 0.0, squash)
		var a := 1.0 - smoothstep(0.55, 1.0, slump)
		draw_texture_rect_region(_tex, Rect2(-_foot, _frame), Rect2(Vector2(_frame.x * stage, 0) * _k.x, _frame * _k.x), Color(1, 1, 1, a))
		if topper != "" and _top != null:
			var k := TOPPERS.find(topper)
			if k >= 0:
				draw_texture_rect_region(_top, Rect2(-_foot + _head - _tat, _tframe), Rect2(Vector2(_tframe.x * k, 0) * _k.y, _tframe * _k.y),
					Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Thin pale lines the blades cut into the ice, fading over `life` s. On the ground (WorldArt); redrawn at 4 fps
## while any are left, and only what's on screen.
class BladeLines extends Node2D:
	var life := 150.0
	var _lines: Array = []   # [{ a, b, at }]
	var _t := 0.0
	var _acc := 0.0

	func add(a: Vector2, b: Vector2) -> void:
		_lines.append({ "a": a, "b": b, "at": _t })
		if _lines.size() > 600:
			_lines.remove_at(0)
		queue_redraw()

	func count() -> int:
		return _lines.size()

	func age_all(secs: float) -> void:
		_t += secs
		_process(0.0)

	func _process(delta: float) -> void:
		_t += delta
		if _lines.is_empty():
			return
		while not _lines.is_empty() and _t - float(_lines[0]["at"]) >= life:
			_lines.remove_at(0)
		_acc += delta
		if _acc >= 0.25 or delta == 0.0:
			_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 40.0)
		for m in _lines:
			var a: Vector2 = m["a"]
			if vis.has_area() and not vis.has_point(a):
				continue
			var f := 1.0 - (_t - float(m["at"])) / life
			var b: Vector2 = m["b"]
			var n := (b - a).orthogonal().normalized() * 1.5
			for s in [n, -n]:   # a white cut, and its own dark edge
				draw_line(a + s + Vector2(0.4, 0.6), b + s + Vector2(0.4, 0.6), Color(0.12, 0.22, 0.38, 0.55 * f), 0.6, true)
				draw_line(a + s, b + s, Color(0.96, 0.95, 0.92, 0.95 * f), 0.8, true)


## The low bank of swept snow round the rink, pushed up by the broom: a lumpy ring of bare paper with the key line round it
## and a little shade on its near side. Drawn once (it never changes).
class RinkRim extends Node2D:
	const PAPER := Color(0.958, 0.946, 0.912)
	const KEY := Color(0.085, 0.125, 0.225)
	var radius := 100.0

	func _ready() -> void:
		material = CanvasItemMaterial.new()   # not the ice quad's shader
		queue_redraw()

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var out := PackedVector2Array()
		var inner := PackedVector2Array()
		var mid := PackedVector2Array()
		var a := 0.0
		while a < TAU - 0.02:   # heaps of every length, some barely there
			var span := minf(rng.randf_range(0.10, 0.46), TAU - a)
			if TAU - a - span < 0.09:
				span = TAU - a
			var high := rng.randf_range(0.5, 2.6)
			var lean := rng.randf_range(0.7, 1.5)
			var steps := int(span / 0.022) + 2
			for i in steps:
				var u := float(i) / steps
				var d := Vector2.from_angle(a + span * u)
				out.append(d * (radius + 2.2 + high * sin(pow(u, lean) * PI)))
				inner.append(d * (radius - 2.6 + 0.6 * sin((a + span * u) * 14.0) + 0.4 * sin((a + span * u) * 5.0)))
				mid.append(d * (radius - 0.2))
			a += span
		for line in [out, inner, mid]:
			line.append(line[0])
		draw_polyline(inner * Transform2D(0.0, Vector2(-1.2, -2.2)), Color(0.12, 0.22, 0.38, 0.7), 3.0, true)   # its shadow on the ice
		draw_polyline(mid, PAPER, 5.6, true)
		var pts := PackedVector2Array()   # the heaps, as one strip of triangles
		var idx := PackedInt32Array()
		for i in out.size():
			pts.append_array([mid[i], out[i]])
			if i > 0:
				var k := i * 2
				idx.append_array([k - 2, k - 1, k + 1, k - 2, k + 1, k])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, PackedColorArray([PAPER]))
		var near := out.slice(int(out.size() * 0.04), int(out.size() * 0.46))
		draw_polyline(near * Transform2D(0.0, Vector2(0.4, 1.6)), Color(0.735, 0.815, 0.872), 2.4, true)
		draw_polyline(out, KEY, 0.75, true)
		draw_polyline(inner, KEY, 0.55, true)


## Two skaters' joined hands: a short line, hand to hand, drawn between them (y-sorted with them).
class HandLine extends Node2D:
	var _a := Vector2.ZERO
	var _b := Vector2.ZERO

	func show_between(p: Node2D, q: Node2D) -> void:
		position = Vector2(0, maxf(p.position.y, q.position.y) + 1.0)
		_a = p.position - position + Vector2(0, -9)
		_b = q.position - position + Vector2(0, -9)
		visible = true
		queue_redraw()

	func _draw() -> void:
		var d := (_b - _a)
		var n := d.normalized()
		draw_line(_a + n * 4.0, _b - n * 4.0, Color(0.20, 0.22, 0.30, 0.85), 2.0)
		draw_circle(_a.lerp(_b, 0.5), 1.6, Color(0.95, 0.80, 0.70, 0.9))
