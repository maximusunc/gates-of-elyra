class_name HangoutDirector
extends Node
## THE HOLLOW FIRE (Dozewood, docs/dozewood-replay-design.md, "Third pass", A): somewhere to sit and be together.
## The world's spec has a `hangout` block: a `fire` (where it is, which seats are round it, its numbers and words)
## and the `gestures` offered while you sit. Sitting itself is SeatDirector's (the logs, the toadstools, the
## hammocks are ordinary seats); this adds what makes the fire a place:
##
##   * the fire burns brighter the more people sit round it, and slowly back down after they go (FireCircle,
##     pure, from who is seated: a pure function of positions everyone already has, so nothing is sent);
##   * the dreams of the sitters' companions drift up in its smoke, one at a time, taking turns (your own, from
##     Dozewood's nap, and every friend's, from their identity's `dream`, which we publish when ours dreams);
##   * while you sit, a short row of GESTURES (wave, yawn, hum: GestureBar) that everyone in the world sees over
##     your avatar (relayed by the server, `gesture` -> `gestured`). A yawn is catching: your companion, close by,
##     yawns too. A hum is heard: one soft note (`hangout.hum`), the same scale as the chimes;
##   * the CHIMES (issue #185, `hangout.chimes`): a row of tubes hanging beside the fire. Tap one, examine it, or
##     press Use near them ("Ring") and it rings; everyone in the world hears it (`chime` -> `chimed`). One
##     pentatonic scale, so any notes played together by anyone sound right. No tune to get right.
##
## Cost: the fire's count is taken a few times a second (a pass over the drawn peers), never per frame; the flames
## are FireView's, drawn only on screen. In a world with no `hangout` block nothing here runs.

const STEP := 0.25              # s between looks at who's sitting round the fire
const GESTURE_GAP := 1.2        # s between our own gestures (the server's limit is a little lower)
const CATCH_RADIUS := 160.0     # a yawn this close to your companion makes it yawn too
const CATCH_GAP := 6.0          # ...but not more often than this
const COMPANION_YAWN := Vector2(4, -6)   # over the companion's head's top (CharacterAnchors)
const CHIME_GAP := 0.12          # s between our own chimes (the server keeps a similar pace)

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _presence: PresenceDirector
var _scenery: Node2D
var _bar: GestureBar
## Hands SeatDirector the fire's seats, so it leaves the words to the fire there (SeatDirector.quiet_seats).
var _seat_dir_quiet: Callable = func(_s: Dictionary) -> void: pass
## Where the dream we publish comes from (Dozewood's nap; "" when it hasn't dreamed). Set by the world.
var dream_source: Callable

var _fire: FireCircle = null
var _view: FireView = null
var _fire_seats: Dictionary = {}     # seat index -> true, for the seats round the fire
var _pictures: Dictionary = {}       # dream key -> picture path
var _textures: Dictionary = {}       # dream key -> Texture2D (loaded when first needed)
var _lines: Dictionary = {}
var _gestures: Array = []
var _acc := 0.0
var _since_gesture := INF
var _since_catch := INF
var _said := {}
var _was_at_fire := false
## The examine list (the world controller's): each chime tube is added to it, so a tap or Examine rings it.
var interactables: Array = []
var _chimes: ChimesView = null
var _chime_at := Vector2.ZERO
var _chime_reach := 40.0
var _chime_db := -14.0
var _hum_sounds: Array = []
var _hum_db := -16.0
var _next_chime := 0             # the Use button rings them in turn, low to high and back
var _chime_dir := 1
var _since_chime := INF
var _rng := RandomNumberGenerator.new()


func setup(host: Node, player: PlayerView, companion: CompanionView, presence: PresenceDirector, scenery: Node2D, bar: GestureBar,
		seat_dir: SeatDirector = null) -> void:
	_host = host
	if seat_dir != null:
		_seat_dir_quiet = func(s: Dictionary) -> void: seat_dir.quiet_seats = s
	_player = player
	_companion = companion
	_presence = presence
	_scenery = scenery
	_bar = bar
	_bar.gestured.connect(gesture)
	Net.gestured.connect(_on_gestured)
	Net.chimed.connect(_on_chimed)
	_rng.randomize()


## Read this world's `hangout` block. Call AFTER SeatDirector.configure (the fire's seats are looked up among the
## world's seats).
func configure(data: Dictionary) -> void:
	var hang: Dictionary = data.get("hangout", {})
	if is_instance_valid(_view):
		_view.queue_free()
	_view = null
	_fire = null
	_fire_seats = {}
	_said = {}
	_was_at_fire = false
	_gestures = []
	for g in hang.get("gestures", []):
		if g is String and g != "":
			_gestures.append(g)
	_bar.set_gestures(_gestures)
	_bar.set_shown(false)
	_hum_sounds = []
	for path in hang.get("hum", {}).get("sounds", []):
		if ResourceLoader.exists(String(path)):
			_hum_sounds.append(load(String(path)))
	_hum_db = float(hang.get("hum", {}).get("volume_db", -16.0))
	_setup_chimes(hang.get("chimes", {}))
	var fire: Dictionary = hang.get("fire", {})
	if fire.is_empty():
		return
	_fire = FireCircle.new(fire)
	_pictures = fire.get("dreams", {})
	_lines = fire.get("lines", {})
	var prefix := String(fire.get("seat_prefix", ""))
	var seats := PlayerView.seats
	if seats != null and prefix != "":
		for i in seats.size():
			if String(seats.seat(i)["id"]).begins_with(prefix):
				_fire_seats[i] = true
	_seat_dir_quiet.call(_fire_seats)
	_view = FireView.new()
	_view.name = String(fire.get("node_name", "HollowFire"))
	_view.position = WorldData.to_vec2(fire.get("center", [0, 0]))
	if fire.get("look", {}) is Dictionary:
		_view.set_look(fire.get("look", {}))   # THE WORLD KIT: another world's fire (docs/world-kit.md)
	_scenery.add_child(_view)
	_view.set_warmth(_fire.warmth)


func active() -> bool:
	return _fire != null or not _gestures.is_empty() or _chimes != null


## The chimes by the fire: the view in the scenery, and one examine entry per tube (a tap or Examine rings it).
func _setup_chimes(c: Dictionary) -> void:
	if is_instance_valid(_chimes):
		_chimes.queue_free()
	_chimes = null
	if c.is_empty():
		return
	var sounds: Array = c.get("sounds", [])
	var n := int(c.get("count", sounds.size()))
	if n <= 0:
		return
	_chime_at = WorldData.to_vec2(c.get("at", [0, 0]))
	_chime_reach = float(c.get("reach", 40.0))
	_chime_db = float(c.get("volume_db", -14.0))
	_chimes = ChimesView.new()
	_chimes.name = "Chimes"
	_chimes.position = _chime_at
	_scenery.add_child(_chimes)
	if c.get("look", {}) is Dictionary:
		_chimes.set_look(c.get("look", {}))   # THE WORLD KIT: another world's chimes (docs/world-kit.md)
	_chimes.setup(n, float(c.get("spacing", 7.0)), sounds)
	var label := String(c.get("label", "a chime"))
	for i in n:
		interactables.append({
			"pos": _chime_at + Vector2(_chimes.tube_x(i), -16.0), "label": label, "id": "chime_%d" % i,
			"tags": ["music", "metal"], "kind": "chime", "render_index": -1, "lore": "", "affordances": {},
			"form_effects": {}, "flare": false, "chime": i,
		})


func chimes_view() -> ChimesView:
	return _chimes


## Ring chime `i` (yours: heard here at once, and sent so everyone else hears it too).
func ring(i: int) -> void:
	if _chimes == null or _since_chime < CHIME_GAP:
		return
	_since_chime = 0.0
	_chimes.set_level_db(_chime_db + Music.sound_offset_db())
	_chimes.ring(i)
	Net.send_chime(i)
	_companion.notify_interaction(_chime_at, "chime_%d" % i, ["music", "metal"])


## A tap or Examine on a chime tube rings it (true: handled).
func on_entry(entry: Dictionary) -> bool:
	if _chimes == null or not entry.has("chime"):
		return false
	ring(int(entry["chime"]))
	return true


## PLACE ACTION (FishingDirector.places): "Ring" near the chimes, ringing them in turn, low to high and back.
func place_action() -> Dictionary:
	# standing by them (sitting nearby, Use stays "Stand up"; a tap on a tube still rings it)
	if _chimes == null or _player.is_sitting() or _player.position.distance_to(_chime_at) > _chime_reach:
		return {}
	return { "verb": "Ring", "icon": "chimes", "rank": 1 }


func place_use() -> void:
	if _chimes == null:
		return
	ring(_next_chime)
	if _next_chime + _chime_dir < 0 or _next_chime + _chime_dir >= _chimes.count:
		_chime_dir = -_chime_dir
	_next_chime += _chime_dir


## Someone ELSE rang a chime: it rings here too.
func _on_chimed(by: String, i: int) -> void:
	if _chimes == null or by == Net.local_id():
		return
	_chimes.set_level_db(_chime_db + Music.sound_offset_db())
	_chimes.ring(i)


## A hum is heard: one soft note at whoever hummed, fading with distance like the chimes.
func _hum_at(node: Node2D) -> void:
	if _hum_sounds.is_empty() or not is_instance_valid(node):
		return
	var db := _hum_db + Music.sound_offset_db()
	if db <= -60.0:
		return
	var p := AudioStreamPlayer2D.new()
	p.name = "Hum"
	p.stream = _hum_sounds[_rng.randi() % _hum_sounds.size()]
	p.volume_db = db
	p.max_distance = 600.0
	p.position = Vector2(0, -24)
	node.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func fire_view() -> FireView:
	return _view


func fire() -> FireCircle:
	return _fire


## The seats round the fire (seat index -> true): sat on one, you can reach the kettle (TeaDirector).
func fire_seats() -> Dictionary:
	return _fire_seats


func update(delta: float) -> void:
	_since_gesture += delta
	_since_catch += delta
	_since_chime += delta
	if not active():
		return
	_bar.set_shown(not _gestures.is_empty() and _player.is_sitting())
	_acc += delta
	if _acc < STEP:
		return
	var step := _acc
	_acc = 0.0
	# Publish what our companion dreamed, the moment it does (friends round the fire see it).
	if dream_source.is_valid() and _presence != null:
		_presence.set_dream(String(dream_source.call()))
	if _fire == null:
		return
	# Who is sitting round the fire, and what each one's companion dreamed (us first, then peers by id).
	var dreams: Array = []
	var me_at_fire := _fire_seats.has(_player.seat_index()) and _player.is_sitting()
	if me_at_fire:
		dreams.append(_presence.local_dream() if _presence != null else "")
	if _presence != null:
		for s in _presence.remote_seated():
			if _fire_seats.has(int(s["seat"])):
				dreams.append(_presence.peer_dream(String(s["id"])))
	_view.set_warmth(_fire.update(step, dreams.size()))
	var shown := _fire.next_dream(step, dreams)
	if shown != "":
		var tex := _texture(shown)
		if tex != null:
			_view.tell(tex)
			if me_at_fire:
				var mine := _presence != null and shown == _presence.local_dream()
				_say_once("dream" if mine else "friend_dream")
	if me_at_fire and not _was_at_fire:
		# Once each visit: what the fire is (and, if your companion hasn't dreamed, a nudge toward the nap).
		var dreamt := _presence != null and _presence.local_dream() != ""
		_say_once("sit" if dreamt or not _lines.has("no_dream") else "no_dream")   # (a world with no naps has no nudge)
	_was_at_fire = me_at_fire


## Make a gesture (the bar, or a test): shown over us at once, and sent for everyone else to see.
func gesture(kind: String) -> void:
	if not kind in _gestures or _since_gesture < GESTURE_GAP:
		return
	_since_gesture = 0.0
	GestureFx.show_on(_player, kind)
	Net.send_gesture(kind)
	if kind == "yawn":
		_catch_yawn(_player.position)
	elif kind == "hum":
		_hum_at(_player)


## Someone ELSE gestured: show it over their avatar, if it's drawn here.
func _on_gestured(by: String, kind: String) -> void:
	if not kind in _gestures or by == Net.local_id() or _presence == null:
		return
	var avatar := _presence.peer_avatar(by)
	if avatar == null:
		return
	GestureFx.show_on(avatar, kind)
	if kind == "yawn":
		_catch_yawn(avatar.position)
	elif kind == "hum":
		_hum_at(avatar)


## A yawn is catching: your companion, close to whoever yawned, yawns a moment later.
func _catch_yawn(from: Vector2) -> void:
	if _since_catch < CATCH_GAP or not _companion.is_met() or _companion.position.distance_to(from) > CATCH_RADIUS:
		return
	_since_catch = 0.0
	var comp := _companion
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if is_instance_valid(comp):
			GestureFx.show_on(comp, "yawn", CharacterAnchors.of(comp, "top") + COMPANION_YAWN))


func _texture(key: String) -> Texture2D:
	if _textures.has(key):
		return _textures[key]
	var path := String(_pictures.get(key, ""))
	var tex: Texture2D = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	_textures[key] = tex
	return tex


func _say_once(key: String) -> void:
	if _said.has(key):
		return
	_said[key] = true
	var line := String(_lines.get(key, ""))
	if line != "" and _host != null:
		_host.show_hint(line)
