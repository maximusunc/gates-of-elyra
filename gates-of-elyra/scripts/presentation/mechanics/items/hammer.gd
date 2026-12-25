extends ItemDirector
## THE STONE HAMMER (docs/shops-kit.md): boulders and rock faces (a brick city's walls), found in each world's own spec by
## LandSpots. A RHYTHM: each tap sends a ring out from the strike that fades over about a second; tap again as it's nearly
## gone and the tink comes back brighter, with a bigger chip. Out of time still counts, it only takes a tap more. The server
## counts and gives (Server.Items.Hammer); a worked rock stays standing with a pale scar until it's itself again.

const TINK := "res://assets/audio/land_tink.ogg"
const IMPACT := 0.14          # s into the swing the head lands
const LOOK := 0.5

var _cfg: Dictionary = {}
var _rocks: Array = []
var _scars: Dictionary = {}          # rock id -> its Scar node
var _steady := false
var _clock := 0.0
var _last := -10.0                   # when the last tap was, and on which rock
var _on := ""
var _run := 0                        # good taps in a row (the tink climbs)
var _taps := 0
var _pending := {}                   # the tap still swinging down: { rock, good, at }
var _look := 0.0
var _peer_n: Dictionary = {}


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	_cfg = WorldData.load_json(LandSpots.DATA)
	Net.item_event.connect(_on_event)


func configure(data: Dictionary) -> void:
	_rocks = LandSpots.rocks(_cfg, data)


func always() -> bool:
	return true


func set_held(item: Dictionary) -> void:
	if item.is_empty():
		_pending = {}
		_on = ""


func update(delta: float) -> void:
	_clock += delta
	if not _pending.is_empty() and _clock >= float(_pending["at"]):
		_land(_pending["rock"], _pending["good"])
		_pending = {}
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		_scar_the_worked()


# A pale scar on every worked rock near enough to see (no work at all when none is down).
func _scar_the_worked() -> void:
	for r: Dictionary in _rocks:
		var id := String(r["id"])
		var down := items.is_down(id) and kit.player.position.distance_squared_to(Vector2(r["x"], r["y"])) < 640.0 * 640.0
		if down and not _scars.has(id):
			var s := LandFx.Scar.new()
			var rc: Array = r["rect"]
			if rc.is_empty():
				s.position = Vector2(r["x"], float(r["y"]) + 0.5)
				s.lift = 9.0
			else:
				s.position = Vector2(r["x"], float(rc[1]) + float(rc[3]) + 0.5)
				s.lift = 16.0
			kit.scenery.add_child(s)
			_scars[id] = s
		elif not down and _scars.has(id):
			(_scars[id] as Node).queue_free()
			_scars.erase(id)


func _rock() -> Dictionary:
	var p := kit.player.position
	return LandSpots.rock_near(_rocks, p.x, p.y, float(_cfg["hammer"]["reach"]))


func _brick() -> bool:
	return not _rocks.is_empty() and not (_rocks[0]["rect"] as Array).is_empty()


func ready_to(_item: Dictionary) -> Dictionary:
	var r := _rock()
	if r.is_empty():
		return { "ready": false, "verb": "Find a wall" if _brick() else "Find a rock" }
	if items.is_down(String(r["id"])):
		return { "ready": false, "verb": "Resting" }
	return { "ready": true, "verb": "Tap" if _on == String(r["id"]) else "Strike" }


func busy() -> bool:
	return not _pending.is_empty() or _clock - _last < float(_cfg["hammer"]["ring_s"])


## Where the head meets a rock: on the side you're on, a little way up it.
func _strike_point(r: Dictionary) -> Vector2:
	var p := kit.player.position
	var rc: Array = r["rect"]
	if rc.is_empty():
		var c := Vector2(r["x"], r["y"])
		return c + (p - c).limit_length(float(r["r"]) * 0.7) + Vector2(0, -7)
	return Vector2(clampf(p.x, rc[0], float(rc[0]) + float(rc[2])), clampf(p.y, rc[1], float(rc[1]) + float(rc[3]))) + Vector2(0, -12)


func use(_item: Dictionary) -> void:
	var c: Dictionary = _cfg["hammer"]
	var r := _rock()
	if r.is_empty():
		kit.hint("Walk up to a wall and tap it." if _brick() else ("Walk up to a boulder and tap it." if not _rocks.is_empty() else "Nothing to tap in here."))
		return
	var id := String(r["id"])
	if items.is_down(id):
		kit.hint("This one has had enough for now.")
		return
	var gap := _clock - _last
	if not _pending.is_empty() or gap < float(c["tap_gap_ms"]) / 1000.0 + 0.03:
		return
	var window: Array = c["steady_window"] if _steady else c["window"]
	var good := _on == id and gap >= float(window[0]) and gap <= float(window[1])
	_run = _run + 1 if good else 0
	_on = id
	_last = _clock
	kit.player.look_toward(_strike_point(r) - kit.player.position)
	var view := items.held_view()
	if view != null:
		view.play("swing")
	_pending = { "rock": r, "good": good, "at": _clock + IMPACT }
	_taps += 1
	items.using("hammer", "tap", _strike_point(r), _taps)


# The head comes down: the sound, the chips, the ring to tap by, and the server's told.
func _land(r: Dictionary, good: bool) -> void:
	var at := _strike_point(r)
	var ground := Vector2(at.x, maxf(float(r["y"]), kit.player.position.y) + 1.0)
	LandFx.sound(kit.scenery, TINK, at, -9.0 if good else -12.0, 1.0 + 0.1 * mini(_run, 3) if good else 0.92)
	LandFx.puff(kit.scenery, at, _chip(), 9 if good else 4, 70.0 if good else 45.0)
	LandFx.ring(kit.scenery, ground, at, float(_cfg["hammer"]["ring_s"]), good)
	if kit.companion != null and kit.companion.is_met():
		kit.companion.glance_toward(at)
	Net.send_item("hammer", "strike", { "rock": r["id"], "good": good })


func _chip() -> Color:
	return Color(0.9, 0.34, 0.26) if _brick() else Color(0.78, 0.76, 0.76)


func on_peer(peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	if String(u.get("k", "")) != "hammer" or int(u.get("n", 0)) == int(_peer_n.get(peer_id, -1)):
		return
	_peer_n[peer_id] = int(u.get("n", 0))
	var view := items.view_of(avatar)
	if view != null:
		view.play("swing")
	var a: Variant = u.get("at")
	if a is Array and (a as Array).size() == 2:
		var at := WorldData.to_vec2(a)
		if kit.player.position.distance_to(at) < 480.0:
			LandFx.sound(kit.scenery, TINK, at, -13.0)
			LandFx.puff(kit.scenery, at, _chip(), 4, 45.0)


func _on_event(use_name: String, event: String, p: Dictionary) -> void:
	if use_name != "hammer":
		return
	match event:
		"struck":
			_steady = bool(p.get("steady", false))
		"broke":
			_on = ""
			_run = 0
			var got: Array = []
			for g in p.get("got", []):
				got.append("%s x%d" % [String(g.get("name", "something")), int(g.get("n", 1))])
			if _rocks.size() > 0:
				for r: Dictionary in _rocks:
					if r["id"] == p.get("rock"):
						LandFx.puff(kit.scenery, _strike_point(r), _chip(), 18, 100.0)
						break
			kit.hint("Out it comes: %s." % ", ".join(got))
			if kit.companion != null and kit.companion.is_met():
				kit.companion.delight_at(kit.player.position)
			_look = 0.0
		"no":
			_on = ""
			match String(p.get("reason", "")):
				"worked":
					kit.hint("This one has had enough for now.")
				"enough":
					kit.hint("That's plenty for one day.")
				"away":
					kit.hint("Step a little closer.")
