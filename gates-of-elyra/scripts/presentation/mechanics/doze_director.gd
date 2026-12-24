class_name DozeDirector
extends Node
## Dozewood's secret, the presentation half: a place your companion dreams of. The decisions live in the
## pure DreamGate (scripts/world); each frame this hands it where you and your companion are, how calm
## the companion is and how bonded, and whether you've poked it, and turns the answers into:
##   * the companion lying down and staying put (CompanionView.set_resting) while it is drowsy or asleep;
##   * z's drifting up, and, once it dreams, a thought bubble holding a picture of the landmark it dreams
##     of (DreamBubble);
##   * the few words of hint that go with the moments (it yawns, lies down, sleeps, dreams, wakes);
##   * `place_found` when you and it stand together at the landmark it dreamed of, which the SecretDirector
##     turns into the secret rising there.
## What counts as "safe" enough to fall asleep (a nap spot, a pet it welcomed, you still and close, a calm
## mood) is the gate's, and is data in the secret's `reveal` block. Wake it by walking away, or with a pet
## or a call: the brain's behaviour tells us ("pet"/"come"), the same way the Ruin watches a search end.
## A welcomed pet is the companion's own "love" reaction while it is petting.
##
## Everything is personal and display-only: a friend beside you sees your companion lie still, but not the
## bubble, and nothing here is networked. The decision of WHETHER you may take what's at the landmark stays
## the server's ("this world, standing at it" on the claim).

signal place_found

## THE NIGHTLY DREAM (issue #187): the hollow by the landing (spot 0) always dreams of the secret's landmark;
## the others dream of the reveal's `daily.rotating` landmarks, one each, shifting every UTC day (DreamAlmanac).
## Walking with your companion to one of THOSE leaves a small lantern there (`daily.gift`): examine it and the
## server gives a few coins, once per landmark per day. The fixed landmark is still the secret (place_found).

## How long (seconds) to hold off the companion's autonomous shape-shifting each frame it's dozing.
const DRIFT_HOLD := 30.0
## Ignore a call for this long after it falls asleep.
const POKE_GRACE := 1.3

var _host: Node
var _companion: CompanionView
var _world_art: WorldArt
var _player: PlayerView

var _gate: DreamGate
var _bubble: DreamBubble
var _reveal: Dictionary = {}
var _lines: Dictionary = {}
var _spots: Array = []
var _said := {}                 # one-time hints given this visit
var _since_asleep := 0.0
var _prev_behavior := ""
var _nap_rest := false          # whether the nap has laid the companion down (set_resting is only called on a change)
var _hollow_hint_cd := 0.0
var _last_blocker := ""
## The examine list (SecretDirector's): a dream's gift lantern is added to it.
var interactables: Array = []
var _fixed_key := ""
var _dreams: Dictionary = {}     # landmark key -> { position, gift, picture, line }
var _rotating: Array = []        # the rotating keys, in order
var _today: Array = []           # today's landmark key for each spot
var _dream_key := ""             # what it is dreaming / last dreamed of this visit
var _gift: Dictionary = {}       # the gift lantern lying out now (its examine entry), or {}
var _daily: Dictionary = {}
## SHARED DREAMS (issue #188, SharedDreamDirector): the picture of a dream shared with a friend's companion, shown in
## the bubble (bigger, moonlit) while it lasts; and whether the latest dream this visit was a shared one (so the Hollow
## Fire's smoke shows the Moon-Hollow).
var _shared_tex: Texture2D = null
var _shared_key := ""
var _last_shared := false


func setup(host: Node, companion: CompanionView, world_art: WorldArt, player: PlayerView) -> void:
	_host = host
	_companion = companion
	_world_art = world_art
	_player = player


## Lay out this world's nap spots and dream from the secret's reveal block.
func configure(secret: Dictionary) -> void:
	_reveal = secret.get("reveal", {})
	_lines = _reveal.get("lines", {})
	_spots = []
	for p in _reveal.get("spots", []):
		_spots.append(WorldData.to_vec2(p))
	var landmark := WorldData.to_vec2(_reveal.get("landmark_position", secret.get("position", [0, 0])))
	_gate = DreamGate.new(_spots, landmark, _reveal)
	_said = {}
	_dream_key = ""
	_gift = {}
	_shared_tex = null
	_shared_key = ""
	_last_shared = false
	_fixed_key = String(_reveal.get("landmark", ""))
	_dreams = { _fixed_key: { "position": landmark, "gift": landmark, "picture": String(_reveal.get("picture", "")),
		"line": String(_lines.get("dream", "")) } }
	_daily = _reveal.get("daily", {})
	_rotating = []
	for d in _daily.get("rotating", []):
		if d is Dictionary and d.has("key"):
			var key := String(d["key"])
			var pos := WorldData.to_vec2(d.get("position", [0, 0]))
			_dreams[key] = { "position": pos, "gift": WorldData.to_vec2(d.get("gift", d.get("position", [0, 0]))),
				"picture": String(d.get("picture", "")), "line": String(d.get("line", "")) }
			_rotating.append(key)
	_refresh_day()
	if is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = DreamBubble.new()
	_bubble.name = "DreamBubble"
	_companion.add_child(_bubble)
	var path := String(_reveal.get("picture", ""))
	if path != "" and ResourceLoader.exists(path):
		_bubble.set_picture(load(path) as Texture2D)
	if not _companion.reacted.is_connected(_on_reacted):
		_companion.reacted.connect(_on_reacted)
	if not Net.dream_gift_ok.is_connected(_on_gift_ok):
		Net.dream_gift_ok.connect(_on_gift_ok)
		Net.dream_gift_refused.connect(_on_gift_refused)


## Today's dreams (the UTC day by the server's clock): which landmark each hollow dreams of. Asked again as it
## falls asleep, so a nap across midnight dreams the new day's dream.
func _refresh_day() -> void:
	var day := DreamAlmanac.day_of(Net.server_unix_ms())
	_today = DreamAlmanac.today(day, _spots.size(), _fixed_key, _rotating)
	var where: Array = []
	for k in _today:
		where.append((_dreams.get(k, _dreams[_fixed_key]) as Dictionary)["position"])
	_gate.set_dreams(where)


## What it dreamed of this visit (a landmark key), or "" before it has dreamed. A dream shared with a friend's
## companion (the latest one) is the shared dream's key ("moon_hollow").
func dream_key() -> String:
	if _last_shared and _shared_key != "":
		return _shared_key
	return _dream_key if _gate != null and _gate.dreamt else ""


## Which nap spot it sleeps in right now, or -1 (awake, or drowsy): published to friends (SharedDreamDirector), so a
## friend's screen lays it down and knows when two companions share a hollow.
func rest_spot() -> int:
	if _gate == null or not _gate.is_asleep():
		return -1
	return _gate.dream_spot


## SHARED DREAMS: a dream shared with a friend's companion begins (`tex` its picture, `key` its key) or ends (null):
## the bubble swells and shows it, or goes back to its own dream.
func set_shared(tex: Texture2D, key := "") -> void:
	_shared_tex = tex
	if _bubble == null:
		return
	if tex != null:
		_shared_key = key
		_last_shared = true
		_bubble.set_picture(tex)
		_bubble.set_shared(true)
	else:
		_bubble.set_shared(false)
		var d: Dictionary = _dreams.get(_dream_key, {})
		var path := String(d.get("picture", ""))
		if path != "" and ResourceLoader.exists(path):
			_bubble.set_picture(load(path) as Texture2D)


func is_shared() -> bool:
	return _shared_tex != null


func bubble() -> DreamBubble:
	return _bubble


## Today's landmark key for each hollow (tests, and the smoke runs).
func today() -> Array:
	return _today

func gate() -> DreamGate:
	return _gate


## What it dreamed of this visit (the landmark's key, e.g. "crooked_arch"), or "" before it has dreamed. The
## Hollow Fire shows the dream in its smoke when you sit round it (HangoutDirector).
func dreamed_landmark() -> String:
	return dream_key()


func _exit_tree() -> void:
	if is_instance_valid(_companion):
		_companion.set_resting(false)
		_companion.set_asleep(false)
		if _companion.reacted.is_connected(_on_reacted):
			_companion.reacted.disconnect(_on_reacted)
	if is_instance_valid(_bubble):
		_bubble.queue_free()
	if Net.dream_gift_ok.is_connected(_on_gift_ok):
		Net.dream_gift_ok.disconnect(_on_gift_ok)
		Net.dream_gift_refused.disconnect(_on_gift_refused)


## A pet it welcomed ("love" while petting) is what tells the place it is safe.
func _on_reacted(kind: String) -> void:
	if kind == "love" and _gate != null and _companion.behavior() == "pet":
		_gate.note_pet()


## Per frame (SecretDirector.update drives it).
func update(delta: float) -> void:
	if _gate == null or _player == null or _companion == null or not _companion.is_met():
		return
	var behavior := _companion.behavior()
	var poked := false
	if _gate.is_asleep():
		_since_asleep += delta
		# Only a CALL wakes it. Petting a sleeping companion is the natural thing to do (playtest: players
		# kept petting while waiting, and every pet woke it before the dream could begin), so a pet just
		# gets a sleepy sigh and it sleeps on.
		poked = _since_asleep > POKE_GRACE and behavior == "come"
		if behavior == "pet" and _prev_behavior != "pet" and _since_asleep > POKE_GRACE:
			_say("pet_asleep")
	elif behavior == "come" and _prev_behavior != "come":
		_gate.note_call()
	_prev_behavior = behavior
	_hollow_hint_cd = maxf(0.0, _hollow_hint_cd - delta)

	var was_asleep := _gate.is_asleep()
	# DROWSE-TEA: a cup sipped a little while ago (here or in another world) makes it drift off quicker.
	_gate.set_fill_scale(TeaAlmanac.drowse_scale(Net.server_unix_ms(), Net.tea_until_ms, TeaDirector.fill_scale()))
	var r := _gate.update(delta, _companion.position, _player.position, _companion.mood_snapshot(), _companion.bond_value(), poked)
	# (only when the nap's say changes: between times someone else may lay it down, sitting with you in your nook)
	if bool(r["rest"]) != _nap_rest:
		_nap_rest = bool(r["rest"])
		_companion.set_resting(_nap_rest)
	if bool(r["rest"]):
		_companion.postpone_form_drift(DRIFT_HOLD)
	if _gate.is_asleep() != was_asleep:   # (likewise: it may have dropped off beside you in your nook)
		_companion.set_asleep(_gate.is_asleep())
	_bubble.set_sleep(1.0 if _gate.is_asleep() else 0.0)
	_bubble.set_dream(1.0 if bool(r["dream"]) or (_shared_tex != null and _gate.is_asleep()) else 0.0)
	for e in r["events"]:
		_on_event(String(e), poked, was_asleep)
	_hint_the_hollow()


func _on_event(event: String, poked: bool, was_asleep: bool) -> void:
	match event:
		"settle":
			_say_once("settle")
		"yawn":
			_bubble.puff()
			_say_once("yawn")
		"stir":
			_said.erase("settle")   # it can lie down for the first time again, as it were
		"asleep":
			_since_asleep = 0.0
			_say_once("asleep")
			_refresh_day()
		"dream":
			_begin_dream()
		"wake":
			if was_asleep:
				_say("wake_poked" if poked else "wake_left")
		"yawn_ambient":
			_bubble.puff()
			_say_once("yawn_ambient")
		"arrive":
			if _dream_key == _fixed_key or _dream_key == "":
				place_found.emit()
			else:
				_lay_gift(_dream_key)


## The dream begins: which landmark (the spot it fell asleep in, today), its picture in the bubble, and its words.
func _begin_dream() -> void:
	var spot := _gate.dream_spot
	_dream_key = String(_today[spot]) if spot >= 0 and spot < _today.size() else _fixed_key
	var d: Dictionary = _dreams.get(_dream_key, {})
	if _shared_tex != null:
		return   # dreaming together: the shared picture stays, and its words are the shared dream's
	_last_shared = false
	var path := String(d.get("picture", ""))
	if path != "" and ResourceLoader.exists(path):
		_bubble.set_picture(load(path) as Texture2D)
	if not _said.has("dream:" + _dream_key):
		_said["dream:" + _dream_key] = true
		var line := String(d.get("line", ""))
		if line != "" and _host != null:
			_host.show_hint(line)


## You and your companion reached one of today's other dreams: a small lantern is waiting beside it.
func _lay_gift(key: String) -> void:
	if not _gift.is_empty() or _world_art == null:
		return
	var d: Dictionary = _dreams.get(key, {})
	var g: Dictionary = _daily.get("gift", {})
	var pos: Vector2 = d.get("gift", d.get("position", Vector2.ZERO))
	var render_index := _world_art.add_interactable(pos, WorldData.to_color(g.get("color", [1.0, 0.9, 0.62])), String(g.get("type", "dream_lantern")))
	_gift = {
		"pos": pos, "label": String(g.get("label", "a small dream-lantern")), "id": "dream_gift_" + key, "tags": ["warm", "small"],
		"kind": "prop", "render_index": render_index, "lore": String(g.get("lore", "")), "affordances": {}, "form_effects": {},
		"flare": false, "dream_gift": key,
	}
	interactables.append(_gift)
	_say_line("found")
	_companion.notify_interaction(pos, String(_gift["id"]), _gift["tags"])
	if _host != null:
		_host.secret_taken()   # the examine scan's cached nearest is stale


## The gift lantern lying out now (its examine entry), or {} (tests).
func gift() -> Dictionary:
	return _gift


## Examining the gift: ask the server (it checks it's today's dream, that you're at it, and not had it today).
func examine_gift(entry: Dictionary) -> void:
	_companion.notify_interaction(entry["pos"], String(entry["id"]), entry["tags"])
	Net.send_dream_gift(String(entry.get("dream_gift", "")))


func _on_gift_ok(key: String, amount: int, balance: int) -> void:
	if _gift.is_empty() or String(_gift.get("dream_gift", "")) != key:
		return
	var line := String((_daily.get("lines", {}) as Dictionary).get("given", ""))
	if line.contains("%d"):
		line = line % amount
	_take_gift(line)
	if _host != null and _host.has_method("set_wallet_balance"):
		_host.set_wallet_balance(balance)


func _on_gift_refused(key: String, reason: String) -> void:
	if _gift.is_empty() or String(_gift.get("dream_gift", "")) != key:
		return
	var lines: Dictionary = _daily.get("lines", {})
	_take_gift(String(lines.get("already" if reason == "given" else "faded", "")))


func _take_gift(line: String) -> void:
	_gift["_taken"] = true
	_world_art.take_interactable(int(_gift["render_index"]))
	_gift = {}
	if _host != null:
		_host.secret_taken()
		if line != "":
			_host.show_hint(line)


func _say_line(key: String) -> void:
	var line := String((_daily.get("lines", {}) as Dictionary).get(key, ""))
	if line != "" and _host != null:
		_host.show_hint(line)


## Gentle nudges, once each, when you are in a hollow with your companion but it isn't dozing yet: the
## first tells you the hollow is a place for it, the second that it is too wound up to settle.
func _hint_the_hollow() -> void:
	var b := _gate.blocker
	if _hollow_hint_cd > 0.0 or _gate.phase != DreamGate.Phase.AWAKE:
		return
	if _gate.spot_at(_companion.position) < 0 or _player.position.distance_to(_companion.position) > float(_reveal.get("together_distance", 100.0)) * 1.5:
		return
	if b == "pet" and not _said.has("hollow"):
		_say_once("hollow")
		_hollow_hint_cd = 20.0
	elif b == "calm" and b != _last_blocker and not _said.has("calm"):
		_say_once("calm")
		_hollow_hint_cd = 20.0
	_last_blocker = b


func _say_once(key: String) -> void:
	if _said.has(key):
		return
	_said[key] = true
	_say(key)


func _say(key: String) -> void:
	var line := String(_lines.get(key, ""))
	if line != "" and _host != null:
		_host.show_hint(line)
