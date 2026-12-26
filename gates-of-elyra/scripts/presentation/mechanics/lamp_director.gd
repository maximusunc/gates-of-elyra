class_name LampDirector
extends Node
## THE LAMP ROUND (Dozewood, docs/dozewood-replay-design.md, "Third pass", C; issue #183): tending, a ritual and
## not a chore. The wood's hanging lamps rest dim (still a faint glow); a touch lights one, and it stays warm FOR
## EVERYONE in the world for a while (the server's Server.Lamps, 10 minutes), then dims again. Nobody has to.
##
##   * a touch: tap a lamp or Examine it (each lamp is on the examine list), or Use beside a dim one ("Light").
##     Nothing is needed in hand. We send `light_lamp`; the server checks we're standing by it and tells
##     everyone (`lamp_lit`), us included, and that is when it lights here: one source of truth, so every screen
##     agrees. A newcomer is told which lamps are warm on joining (`lamps`);
##   * its look is WorldArt's: the lamp's prop light eases from its resting glow to warm (a bigger, warmer pool that
##     flickers a little, a bright core in the paper) and, when its time is up, slowly back (set_prop_warm);
##   * your companion, out walking with you, notices a dim lamp nearby now and then: it looks, perks up, and
##     often trots over to it (glance_toward + notify_interaction, presentation and an ordinary curiosity; it
##     never lights anything itself).
##
## The spec's `hangout.lamps` block: `type` and/or `types` (which props are lamps), `reach` (how near Use offers
## "Light"), `notice` (how near your companion notices one), `lines`, and for other worlds (docs/world-kit.md) `label`
## (the examine bubble's name, default "a hanging lamp"), `verb` (Use's word, default "Light") and `icon` (an ItemIcon
## key, default "paper_lamp"). The server's warm time is `warm_seconds` (Server.Lamps). Pure state is LampRound (scripts/world, tested).
##
## Cost: nothing per frame but the cached Use answer. Every STEP s: dim what has run out, and (only when you've
## moved) look again for a dim lamp in reach; every NOTICE_STEP s, maybe let the companion notice one. Each is a
## pass over ~50 lamps. The light easing is WorldArt's, only for lamps on the move.

const STEP := 0.25            # s between looks (what's run out; a dim lamp in reach)
const MOVE := 4.0             # px moved before "a dim lamp in reach?" is asked again
const NOTICE_STEP := 1.0      # s between the companion's looks round for a dim lamp
const NOTICE_GAP := 18.0      # s at least between two of its notices
const NOTICE_CHANCE := 0.45   # ...and then only now and then
const NOTICE_FORGET := 240.0  # s before it notices the same lamp again
const NOTICE_MIN_SPEED := 20.0  # px/s: only while you're out walking, not standing about or sitting
const TAP_SLACK := 12.0       # a tap or Examine reaches a little further than Use offers
const DEFAULT_LINES := {
	"first": "You touch the lamp and it wakes up, warm. It will stay that way a while, for anyone passing.",
	"lit": ["The lamp wakes up warm under your hand."],
	"warm": "It's warm already. Your touch keeps it so a while longer.",
	"far": "Walk up to the lamp to light it.",
}

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _art: WorldArt
## The examine list (the world controller's): each lamp is on it (its own entry, or its prop's, tagged).
var interactables: Array = []

var _round: LampRound = null
var _index: Dictionary = {}    # lamp id -> render index (its prop's place in the world's props: WorldArt's)
var _reach := 44.0
var _notice_r := 150.0
var _label := "a hanging lamp"
var _verb := "Light"
var _icon := "paper_lamp"
var _lines: Dictionary = DEFAULT_LINES
var _lit_any := false          # we've lit one this visit (the first one says a little more)
var _near := ""                # the dim lamp in reach, last time we asked ("" none)
var _asked_at := Vector2.INF
var _acc := 0.0
var _notice_acc := 0.0
var _since_notice := INF
var _noticed: Dictionary = {}  # lamp id -> clock (s) when the companion last noticed it
var _clock := 0.0
var _last_p := Vector2.INF
var _speed := 0.0
var _rng := RandomNumberGenerator.new()
## How a touch is sent (Net.send_light_lamp; a test swaps in its own to see what would be sent).
var send_light: Callable = func(id: String) -> void: Net.send_light_lamp(id)


func setup(host: Node, player: PlayerView, companion: CompanionView, art: WorldArt) -> void:
	_host = host
	_player = player
	_companion = companion
	_art = art
	Net.lamp_lit.connect(_on_lamp_lit)
	Net.lamps_received.connect(_on_lamps)
	Net.lamp_refused.connect(_on_refused)
	_rng.randomize()


## Read this world's `hangout.lamps` block and its lamps (the props of its `type`, in `data["props"]`, whose places
## are WorldArt's render indices). Each lamp goes on the examine list. What's warm comes from the join (Net).
func configure(data: Dictionary) -> void:
	_round = null
	_index = {}
	_near = ""
	_asked_at = Vector2.INF
	_lit_any = false
	_noticed = {}
	var cfg: Dictionary = data.get("hangout", {}).get("lamps", {})
	var types := LampRound.types_of(cfg)
	if types.is_empty():
		return
	var props: Array = data.get("props", [])
	var r := LampRound.from_types(props, types)
	if r.size() == 0:
		return
	_round = r
	_reach = float(cfg.get("reach", 44.0))
	_notice_r = float(cfg.get("notice", 150.0))
	_label = String(cfg.get("label", "a hanging lamp"))
	_verb = String(cfg.get("verb", "Light"))
	_icon = String(cfg.get("icon", "paper_lamp"))
	_lines = DEFAULT_LINES.duplicate()
	_lines.merge(cfg.get("lines", {}), true)
	for i in props.size():
		var it: Dictionary = props[i]
		if types.has(String(it.get("type", ""))) and r.has(String(it.get("id", ""))):
			_index[String(it["id"])] = i
	# On the examine list: tag the lamp's own entry where it's already examinable (it has lore), else add one.
	var have := {}
	for e in interactables:
		if _index.has(String(e.get("id", ""))):
			e["lamp"] = String(e["id"])
			have[String(e["id"])] = true
	for id in r.ids():
		if have.has(id):
			continue
		interactables.append({
			"pos": r.position_of(id), "label": _label, "id": id, "tags": ["light"], "kind": "prop",
			"render_index": int(_index.get(id, -1)), "lore": "", "affordances": {}, "form_effects": {}, "flare": false,
			"lamp": id,
		})
	_apply(Net.lamps_lit())


func active() -> bool:
	return _round != null


## The pure state (tests).
func lamp_round() -> LampRound:
	return _round


## Whether lamp `id` is warm right now.
func is_warm(id: String) -> bool:
	return _round != null and _round.is_warm(id, _now())


## A tap or Examine on a lamp touches it (true: handled).
func on_entry(entry: Dictionary) -> bool:
	if _round == null or not entry.has("lamp"):
		return false
	touch(String(entry["lamp"]))
	return true


## Touch lamp `id`: standing by it, ask the server to light it (it lights here when the server says so, for
## everyone at once); from afar, a word on how.
func touch(id: String) -> void:
	if _round == null or not _round.has(id):
		return
	var at := _round.position_of(id)
	if _player.position.distance_to(at) > _reach + TAP_SLACK:
		_host.show_hint(String(_lines.get("far", "")))
		return
	if _round.is_warm(id, _now()):
		_host.show_hint(String(_lines.get("warm", "")))
	_art.pulse_interactable(int(_index.get(id, -1)))
	send_light.call(id)
	_companion.notify_interaction(at, id, ["light"])


## PLACE ACTION (FishingDirector.places): "Light" beside a dim lamp. Below Sit (2), level with Ring (1); never
## while you sit (Use is "Stand up" then).
func place_action() -> Dictionary:
	if _round == null or _near == "" or _player.is_sitting():
		return {}
	return { "verb": _verb, "icon": _icon, "rank": 1 }


func place_look() -> void:
	if _round != null:
		_ask(false)


func place_use() -> void:
	if _round == null:
		return
	_ask(true)
	if _near != "":
		touch(_near)


func update(delta: float) -> void:
	if _round == null:
		return
	_clock += delta
	_since_notice += delta
	_acc += delta
	if _acc < STEP:
		return
	var step := _acc
	_acc = 0.0
	var p := _player.position
	_speed = 0.0 if _last_p == Vector2.INF else p.distance_to(_last_p) / step
	_last_p = p
	for id in _round.expire(_now()):
		_art.set_prop_warm(int(_index.get(id, -1)), 0.0)
		_asked_at = Vector2.INF   # a lamp nearby may have just dimmed
	_ask(false)
	_notice_acc += step
	if _notice_acc >= NOTICE_STEP:
		_notice_acc = 0.0
		_maybe_notice()


## Look again for a dim lamp in reach, unless we asked from about here a moment ago.
func _ask(force: bool) -> void:
	var p := _player.position
	if not force and p.distance_squared_to(_asked_at) < MOVE * MOVE:
		return
	_asked_at = p
	_near = _round.nearest_dim(p, _reach, _now())


## Now and then, out walking, your companion notices a dim lamp near you and goes to look at it.
func _maybe_notice() -> void:
	if _since_notice < NOTICE_GAP or _player.is_sitting() or _speed < NOTICE_MIN_SPEED or not _companion.is_met():
		return
	var skip := {}
	for id in _noticed:
		if _clock - float(_noticed[id]) < NOTICE_FORGET:
			skip[id] = true
	var id := _round.nearest_dim(_player.position, _notice_r, _now(), skip)
	if id == "" or _rng.randf() > NOTICE_CHANCE:
		return
	_since_notice = 0.0
	_noticed[id] = _clock
	var at := _round.position_of(id)
	_companion.glance_toward(at + Vector2(0, -12))
	_companion.notify_interaction(at, id, ["light"])


## The server says someone (maybe us) lit lamp `id`: it warms here, now.
func _on_lamp_lit(id: String, left_ms: int, by: String) -> void:
	if _round == null or not _round.light(id, left_ms, _now()):
		return
	_art.set_prop_warm(int(_index.get(id, -1)), 1.0)
	if id == _near:
		_near = ""
		_asked_at = Vector2.INF
	if by != "" and by == Net.local_id():
		var key := "lit" if _lit_any else "first"
		_lit_any = true
		var line: Variant = _lines.get(key, "")
		if line is Array and not (line as Array).is_empty():
			line = (line as Array)[_rng.randi() % (line as Array).size()]
		if String(line) != "":
			_host.show_hint(String(line))


## Joining: exactly these lamps are warm.
func _on_lamps(lit: Array) -> void:
	if _round != null:
		_apply(lit)


func _apply(lit: Array) -> void:
	_round.restore(lit, _now())
	var now := _now()
	for id in _round.ids():
		_art.set_prop_warm(int(_index.get(id, -1)), 1.0 if _round.is_warm(id, now) else 0.0)
	_asked_at = Vector2.INF


## A touch the server didn't honour: only "too far" says anything (we thought we were close enough).
func _on_refused(_id: String, reason: String) -> void:
	if _round != null and reason == "too_far":
		_host.show_hint(String(_lines.get("far", "")))


func _now() -> int:
	return Time.get_ticks_msec()
