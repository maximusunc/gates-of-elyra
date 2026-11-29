class_name SharedDreamDirector
extends Node
## SHARED DREAMS and THE MOON-HOLLOW (Dozewood, docs/dozewood-replay-design.md layer 2, issue #188): the reason to come
## back with someone. The world's spec has a `hangout.moon_hollow` block; in any world without one nothing here runs.
##
##   * KNOWING A FRIEND'S COMPANION IS ASLEEP: while your companion sleeps in a nap spot (the DozeDirector's), we publish
##     which one in our identity (`rest`, PresenceDirector.set_rest), and take it back when it wakes. A friend's puppet
##     whose identity says it's asleep is laid down here (CompanionView.set_resting) with z's drifting up over it (a
##     DreamBubble of its own).
##   * A SHARED DREAM: your companion asleep in a hollow, a friend's asleep in the SAME one (and lying there, as far as
##     this screen can tell), for a couple of seconds: the pure SharedDream says the dream is shared. Your bubble swells
##     and shows the Moon-Hollow (DozeDirector.set_shared), and so does the friend's companion's (on their screen too: the
##     same rule runs there). We tell the server (`shared_dream`), which notes it in both Dream-books.
##   * THE MOON-HOLLOW: a real glade in the wood's north-east corner. After a shared dream (this visit) it lights up for
##     you (MoonHollowView); walk down into it with your companion (no need to arrive with the friend) and a small
##     moon-lantern is waiting: examine it and the server gives a few coins, once a UTC day (`moon_gift`).
##
## Cost: one look every STEP seconds (a pass over the peers whose companions are asleep, usually none); the glade's light
## is drawn only while lit and on screen.

const STEP := 0.25
const TAP_SLACK := 24.0
const PUPPET_BUBBLE := "SharedDreamBubble"
const KEY := "moon_hollow"

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _presence: PresenceDirector
var _scenery: Node2D
var _world_art: WorldArt
## Where your companion's nap lives (SecretDirector.doze()); set by the world.
var doze_source: Callable
## The examine list (the world controller's): the moon-lantern is added to it.
var interactables: Array = []
## How we tell the server (the smoke test listens in).
var send_shared: Callable = func(mates: Array) -> void: Net.send_shared_dream(mates)
var send_gift: Callable = func() -> void: Net.send_moon_gift()
## A DREAM THAT STAYS (Odd Nights): the shared dream finished; the server lets a lantern-whale swim over the wood.
var send_ended: Callable = func() -> void: Net.send_dream_ended()

var _cfg: Dictionary = {}
var _lines: Dictionary = {}
var _logic: SharedDream = null
var _view: MoonHollowView = null
var _picture: Texture2D = null
var _at := Vector2.ZERO
var _reach := 70.0
var _companion_reach := 110.0
var _notice := 320.0
var _spots: Array = []          # Vector2 per nap spot
var _spot_radius := 120.0
var _acc := 0.0
var _said := {}
var _sleeping := {}             # peer id -> true: puppets we have laid down
var _gift: Dictionary = {}      # the moon-lantern lying in the glade now (its examine entry), or {}
var _gift_done := false         # taken (or had already today), this visit


func setup(host: Node, player: PlayerView, companion: CompanionView, presence: PresenceDirector, scenery: Node2D,
		world_art: WorldArt) -> void:
	_host = host
	_player = player
	_companion = companion
	_presence = presence
	_scenery = scenery
	_world_art = world_art
	Net.moon_gift_ok.connect(_on_gift_ok)
	Net.moon_gift_refused.connect(_on_gift_refused)
	Net.shared_dream_noted.connect(_on_noted)


## Read this world's `hangout.moon_hollow` (and the nap spots, from the secret's reveal).
func configure(data: Dictionary) -> void:
	if is_instance_valid(_view):
		_view.queue_free()
	_view = null
	_logic = null
	_said = {}
	_sleeping = {}
	_gift = {}
	_gift_done = false
	_acc = 0.0
	if _presence != null:
		_presence.set_rest(-1)
	_cfg = (data.get("hangout", {}) as Dictionary).get("moon_hollow", {})
	if _cfg.is_empty():
		return
	_lines = _cfg.get("lines", {})
	_at = WorldData.to_vec2(_cfg.get("at", [0, 0]))
	_reach = float(_cfg.get("reach", 70.0))
	_companion_reach = float(_cfg.get("companion_reach", 110.0))
	_notice = float(_cfg.get("notice", 320.0))
	_logic = SharedDream.new(_cfg)
	var path := String(_cfg.get("picture", ""))
	_picture = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	var reveal: Dictionary = (data.get("secret", {}) as Dictionary).get("reveal", {})
	_spots = []
	for p in reveal.get("spots", []):
		_spots.append(WorldData.to_vec2(p))
	_spot_radius = float(reveal.get("spot_radius", 120.0))
	_view = MoonHollowView.new()
	_view.name = "MoonHollow"
	_scenery.add_child(_view)
	_view.place(_at)


func active() -> bool:
	return _logic != null


func logic() -> SharedDream:
	return _logic


func view() -> MoonHollowView:
	return _view


## Whether the glade is lit for us (a dream has been shared this visit).
func lit() -> bool:
	return _logic != null and _logic.had


## The moon-lantern lying in the glade now (its examine entry), or {} (tests).
func gift() -> Dictionary:
	return _gift


func update(delta: float) -> void:
	if _logic == null:
		return
	_acc += delta
	if _acc < STEP:
		return
	var step := _acc
	_acc = 0.0
	var doze: Variant = doze_source.call() if doze_source.is_valid() else null
	var my_spot: int = (doze as DozeDirector).rest_spot() if doze != null else -1
	_presence.set_rest(my_spot)
	var peers := _peers()
	var r := _logic.update(step, my_spot, peers)
	for e in r["events"]:
		_on_event(String(e), doze, r["with"])
	_lay_puppets(peers, r["with"] if bool(r["shared"]) else [])
	if bool(r["shared"]):
		_gather_bubbles(doze, r["with"])
	if _logic.had:
		_near_the_glade()


## Every peer whose companion is asleep, with whether (as far as this screen knows) it is lying in that spot.
func _peers() -> Array:
	var out: Array = []
	for p in _presence.peer_rests():
		var spot := int(p["spot"])
		var near := true
		var c: Variant = p.get("c")
		if c is Vector2 and spot < _spots.size():
			near = (c as Vector2).distance_to(_spots[spot]) <= _spot_radius * 1.5
		elif spot >= _spots.size():
			near = false
		out.append({ "id": String(p["id"]), "spot": spot, "near": near })
	return out


func _on_event(event: String, doze: Variant, mates: Array) -> void:
	match event:
		"begin":
			if doze != null:
				(doze as DozeDirector).set_shared(_picture, KEY)
			send_shared.call(mates)
			if _view != null:
				_view.set_lit(true)
			if not _said.has("shared"):
				_said["shared"] = true
				var line := String(_lines.get("shared_with", ""))
				if line.contains("%s") and mates.size() == 1:
					_say(line % _presence.peer_name(String(mates[0])))
				else:
					_say(String(_lines.get("shared", "")))
		"join":
			send_shared.call(mates)
			_say_once("joined")
		"end":
			if doze != null:
				(doze as DozeDirector).set_shared(null)
			send_ended.call()   # Odd Nights' "a dream that stays": the forest keeps a trace of it, for everyone
			_say_once("ended")


## Lay down (and wake) the friends' companion puppets whose identity says they're asleep, with z's over them; the ones
## sharing our dream show it in their bubble too.
func _lay_puppets(peers: Array, mates: Array) -> void:
	var asleep := {}
	for p in peers:
		asleep[String(p["id"])] = true
	for id in asleep:
		var rc := _presence.peer_companion(String(id))
		if rc == null:
			continue
		_sleeping[id] = true
		(rc as CompanionView).set_resting(true)
		var b := _bubble_on(rc)
		b.set_sleep(1.0)
		var sharing: bool = id in mates and _picture != null
		if sharing:
			b.set_picture(_picture)
		b.set_shared(sharing)
		b.set_dream(1.0 if sharing else 0.0)
		if not sharing:
			b.set_share_to(Vector2.ZERO)
	for id in _sleeping.keys():
		if asleep.has(id):
			continue
		_sleeping.erase(id)
		var rc := _presence.peer_companion(String(id))
		if rc == null:
			continue
		(rc as CompanionView).set_resting(false)
		var b := rc.get_node_or_null(PUPPET_BUBBLE) as DreamBubble
		if b != null:
			b.set_sleep(0.0)
			b.set_dream(0.0)
			b.set_shared(false)


## One shared dream, one bubble: it floats over the middle of the dreamers' companions. Ours draws it; each friend's
## companion here only sends its trail of thought-circles to it. (On a friend's screen theirs draws it: every screen
## shows one bubble, over its own player's companion's side.)
func _gather_bubbles(doze: Variant, mates: Array) -> void:
	if doze == null or (doze as DozeDirector).bubble() == null:
		return
	var nodes: Array = [_companion]
	for id in mates:
		var rc := _presence.peer_companion(String(id))
		if rc != null:
			nodes.append(rc)
	var mid := Vector2.ZERO
	for n in nodes:
		mid += (n as Node2D).global_position
	mid /= float(nodes.size())
	(doze as DozeDirector).bubble().set_share_to(mid - _companion.global_position)
	for i in range(1, nodes.size()):
		var b := _bubble_on(nodes[i])
		b.set_share_to(mid - (nodes[i] as Node2D).global_position, true)


## A friend's companion's bubble (made the first time it falls asleep here; freed with the puppet).
func _bubble_on(rc: Node2D) -> DreamBubble:
	var b := rc.get_node_or_null(PUPPET_BUBBLE) as DreamBubble
	if b == null:
		b = DreamBubble.new()
		b.name = PUPPET_BUBBLE
		rc.add_child(b)
	return b


## The glade, after a shared dream: your companion notices it as you come near; walk into it together and the
## moon-lantern is waiting.
func _near_the_glade() -> void:
	if not _companion.is_met():
		return
	if not _said.has("near") and _player.position.distance_to(_at) <= _notice and _companion.position.distance_to(_at) <= _notice:
		_said["near"] = true
		_companion.glance_toward(_at)
		_companion.notify_interaction(_at, "moon_hollow", ["soft", "together"])
		_say(String(_lines.get("near", "")))
	if _gift.is_empty() and not _gift_done and \
			SharedDream.together_at(_at, _player.position, _companion.position, _reach, _companion_reach):
		_lay_gift()


func _lay_gift() -> void:
	if _world_art == null:
		return
	var g: Dictionary = _cfg.get("gift", {})
	var pos := _at + Vector2(14, -2)
	var render_index := _world_art.add_interactable(pos, WorldData.to_color(g.get("color", [0.8, 0.88, 1.0])), String(g.get("type", "dream_lantern")))
	_gift = {
		"pos": pos, "label": String(g.get("label", "a moon-lantern")), "id": "moon_gift", "tags": ["soft", "small", "together"],
		"kind": "prop", "render_index": render_index, "lore": String(g.get("lore", "")), "affordances": {}, "form_effects": {},
		"flare": false, "moon_gift": true,
	}
	interactables.append(_gift)
	_say(String(_lines.get("arrive", "")))
	_companion.notify_interaction(pos, "moon_gift", _gift["tags"])
	if _host != null and _host.has_method("secret_taken"):
		_host.secret_taken()   # the examine scan's cached nearest is stale


## A tap or Examine on the moon-lantern (true: handled).
func on_entry(entry: Dictionary) -> bool:
	if _logic == null or not entry.has("moon_gift"):
		return false
	if _player.position.distance_to(entry["pos"]) > _reach + TAP_SLACK:
		_say(String(_lines.get("away", "")))
		return true
	_companion.notify_interaction(entry["pos"], String(entry["id"]), entry["tags"])
	send_gift.call()
	return true


func _on_gift_ok(amount: int, balance: int) -> void:
	if _gift.is_empty():
		return
	var line := String(_lines.get("given", ""))
	_take_gift(line % amount if line.contains("%d") else line)
	if _host != null and _host.has_method("set_wallet_balance"):
		_host.set_wallet_balance(balance)


func _on_gift_refused(reason: String) -> void:
	if _gift.is_empty():
		return
	if reason == "too_soon":
		return
	if reason == "away":
		_say(String(_lines.get("away", "")))
		return
	_take_gift(String(_lines.get("already" if reason == "given" else "faded", "")))


func _take_gift(line: String) -> void:
	_gift["_taken"] = true
	_world_art.take_interactable(int(_gift["render_index"]))
	_gift = {}
	_gift_done = true
	if _host != null:
		if _host.has_method("secret_taken"):
			_host.secret_taken()
		if line != "":
			_host.show_hint(line)


## The server noted the shared dream in our Dream-book (the names new to it).
func _on_noted(names: Array) -> void:
	if _logic == null or names.is_empty():
		return
	var line := String(_lines.get("noted", ""))
	if line.contains("%s"):
		_say(line % " and ".join(PackedStringArray(names)))


func _say_once(key: String) -> void:
	if _said.has(key):
		return
	_said[key] = true
	_say(String(_lines.get(key, "")))


func _say(line: String) -> void:
	if line != "" and _host != null:
		_host.show_hint(line)


func _exit_tree() -> void:
	if Net.moon_gift_ok.is_connected(_on_gift_ok):
		Net.moon_gift_ok.disconnect(_on_gift_ok)
		Net.moon_gift_refused.disconnect(_on_gift_refused)
		Net.shared_dream_noted.disconnect(_on_noted)
