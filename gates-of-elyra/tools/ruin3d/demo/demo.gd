extends Node
## The real Ruin to walk about in with NO SERVER, all of it painted by light, for trying it out on a phone (make_demo.py builds the page).
## The world, its walls, companion, puzzles and menus are the game's own; this only stands in for what the server would say: a
## sconce your companion brings a flame to is lit, a ward whose plate is found and stood on opens, and one pretend friend walks the
## Gallery with a wolf, now and then taking a flame to the far sconce. Nothing is saved or sent. Not part of the game.

const ID := "world:the-ruin"
const PACE := 88.0
const FAR := "ru_sc_gal_ne"
const FRIEND := { "skin": "#8a5a3c", "hair_color": "#2a1c18", "top_color": "#2f7f78", "bottom_color": "#584a6a", "shoes": "#3a2c28" }
const WAY := [[1056, 240, 2.5], [1180, 252, 0.0], [1312, 236, 4.0], [1180, 262, 0.0], [1056, 290, 0.0], [1056, 456, 0.0], [736, 456, 3.0], [736, 270, 5.0], [896, 262, 0.0]]

var _world: Node
var _ru: Node
var _frames := 0
var _pos := Vector2(736, 456)
var _pet := Vector2(700, 470)
var _to := 7
var _rest := 1.0
var _beat := 0.0
var _faces := Vector2.RIGHT
var _pet_faces := Vector2.RIGHT
var _heard := ""


func _ready() -> void:
	for n in ["rooms1.pck", "rooms2.pck"]:
		ProjectSettings.load_resource_pack(n)              # (play.html fetched it before the start)
	DevMode.on = true
	var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/ruin.json")
	spec.erase("portals")
	spec.erase("pickups")    # (nobody here to hand them over)
	Net.prime_world_spec(ID, spec)
	WorldRouter.current_world = ID
	WorldRouter.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	_world.get_node("UI/Lobby").free()
	add_child(_world)
	Net.emit_signal("world_spec_unchanged", ID)
	Net._my_id = "me"


func _process(delta: float) -> void:
	_frames += 1
	if _frames < 6:
		return
	if _frames == 6:
		_begin()
	_friend(minf(delta, 0.1))
	_wards()


func _begin() -> void:
	var c: CompanionView = _world._companion
	if not c.is_met():
		c.mark_met(0.0)
	c._brain.get_self().bond = 0.8
	Net.emit_signal("world_event", "ruin", { "sconces": [], "burn_ms": 10800000, "lilies": [], "tally": { "n": 0, "two": 0 }, "rubbed": [] })
	_world._player.position = Vector2(20, 1470)
	c.position = Vector2(56, 1484)
	_world._camera.snap_to(_world._player.position)
	c.instruct_form("fox", 0)
	for d in _world._kit_dirs:
		if d.has_method("show_lit"):
			_ru = d
	_ru.send_world = _hear
	_ru.show_lit(true)
	_world._show_hint("Follow the path up through the broken arch. Tap a cold sconce and your companion fetches a flame; Go look sends it searching.")
	Net.emit_signal("peer_joined", "friend")
	_dress(false)


## What the server makes of each ward, from what the game would have told it: found once uncovered, open once its plates are stood on.
func _wards() -> void:
	var out: Array = []
	for w: Dictionary in _world._ruin._wards:
		var on := bool(w["occupied_sent"]) or String(w["carry_phase"]) == "delivered"
		var plates := {}
		if bool(w["is_paired"]):
			for k in w["occ_sent"]:
				plates[k] = bool(w["occ_sent"][k]) or (String(w["wedged"]) == k and bool(w["wedge_set_sent"]))
			on = plates.values().all(func(v: bool) -> bool: return v)
		var found := bool(w["uncover_sent"]) or bool(w["kindled"]) or bool(w["is_paired"])
		var srv: Variant = { "plate": String(w["wedged"]), "by": "me", "set": true } if String(w["wedged"]) != "" and bool(w["wedge_set_sent"]) else null
		out.append({ "id": w["id"], "found": found, "open": bool(w["open"]) or (found and on), "plates": plates, "wedge": srv })
	if str(out) != _heard:
		_heard = str(out)
		Net.emit_signal("ward_state_received", out)
	for it: Dictionary in _world._world_art.pieces():       # the last Warden's lantern: here it is lit by coming up to it
		if it["type"] == "warden_lantern" and not bool(it["opened"] if it.has("opened") else false) and (it["pos"] as Vector2).distance_to(_world._player.position) < 44.0:
			it["opened"] = true
			_world._show_hint("The last Warden's lantern wakes. This is as far as this page goes, but walk about as long as you like.")


## What the server would answer.
func _hear(event: String, payload: Dictionary) -> void:
	if event == "lamp":
		_light(String(payload["id"]), 10800000, "me")


func _light(id: String, left: int, by := "friend") -> void:
	Net.emit_signal("world_event", "sconce", { "id": id, "left_ms": left, "by": by })


func _dress(flame: bool) -> void:
	Net.emit_signal("identity_received", "friend", { "look": FRIEND, "companion_form": { "species": "wolf", "variant": 0 }, "carry": "flame" if flame else "" })


func _friend(delta: float) -> void:
	if _rest > 0.0:
		_rest -= delta
	else:
		var goal := Vector2(WAY[_to][0], WAY[_to][1])
		_faces = (goal - _pos).normalized()
		_pos = _pos.move_toward(goal, PACE * delta)
		if _pos.distance_to(goal) < 1.0:
			_rest = WAY[_to][2]
			if _to == 0:
				_dress(true)
			elif _to == 2:
				_dress(false)
				_light(FAR, 660000)
				get_tree().create_timer(14.0).timeout.connect(_light.bind(FAR, 0))
			if _rest > 0.0:
				_faces = Vector2.UP if _to in [0, 2, 7] else Vector2.DOWN
			_to = (_to + 1) % WAY.size()
	var heel := _pos - _faces * 34.0 + Vector2(0, 8)
	if _pet.distance_to(heel) > 4.0 and _pet.distance_to(_pos) > 30.0:
		_pet_faces = (heel - _pet).normalized()
		_pet = _pet.move_toward(heel, PACE * 1.15 * delta)
	_beat += delta
	if _beat >= 0.05:
		_beat = 0.0
		Net.emit_signal("state_received", "friend", { "p": _pos, "pf": _faces, "c": _pet, "cl": _pet_faces })
