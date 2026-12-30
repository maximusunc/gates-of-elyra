extends Node
## The Lumen Mere's shore, always aglow, to walk about in with NO SERVER, for trying it out on a phone (make_demo.py builds the page). The game underneath
## is the real one; a pretend friend and their fox wander about, stop, and wander again, and the light answers to them as it does to you. Nothing is saved
## or sent. Not part of the game.

const ID := "d0d0d0d0-0000-4000-8000-000000000002"
const PACE := 64.0
const ME := { "skin": "#f0c8a8", "hair_color": "#8a4f2c", "top_color": "#d8643a", "bottom_color": "#3f4a78", "shoes": "#5a3a30" }
const FRIEND := { "skin": "#b98362", "hair": "bun", "hair_color": "#eebf6c", "top_color": "#5fb3bd", "bottom_color": "#86607a", "shoes": "#6a4540" }
const WAY := [[-560, -184, 9.0], [-440, -212, 0.0], [-352, -240, 14.0], [-440, -210, 0.0], [-385, -150, 0.0], [-300, -120, 7.0], [-180, -60, 5.0], [-300, -120, 0.0], [-385, -150, 0.0], [-440, -210, 0.0]]
const LIFE := [["hop_0", -392, -186], ["snail_0", -243, -241], ["jelly_0", -210, -335], ["whisk_0", -168, -262], ["hop_0", -232, -176], ["jelly_1", -420, -372], ["ray_0", -300, -370], ["hop_0", -585, -148],
	["jelly_1", -520, -236], ["snail_0", -640, -120], ["hop_0", -90, -10], ["jelly_0", -760, -110], ["whisk_0", -640, -20]]
const Creature := preload("res://tools/nightlight/demo/creature.gd")

var world: Node
var _frames := 0
var _pos := Vector2(-560, -184)
var _pet := Vector2(-590, -176)
var _to := 1
var _rest := 6.0
var _beat := 0.0
var _faces := Vector2.LEFT
var _pet_faces := Vector2.DOWN
var _here := false
var _fps: Label
var _button: Button
var _life: Array = []


## Tells the page how far it has got, so that if it's closed on us the page can say where.
func _step(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.demoStep && demoStep(%s)" % JSON.stringify(what), true)


func _ready() -> void:
	_step("laying the moss")
	Net.prime_world_spec(ID, WorldData.load_json("res://tools/nightlight/demo/shore.json"))
	WorldRouter.current_world = ID
	WorldRouter.arrival_portal_id = ""
	world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	world.get_node("UI/Lobby").free()
	add_child(world)
	Net.emit_signal("world_spec_unchanged", ID)
	Net._my_id = "me"


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 6:
		_step("waking what lives here")
		_begin()
	if _frames == 60:
		_step("walking about")
	if _frames == 900:
		_step("")
	if _frames > 6:
		var dt := minf(delta, 0.1)
		if _here:
			_friend(dt)
		for c: Node2D in _life:
			c.step(dt, world._player.position)
	if _fps != null and _frames % 30 == 0:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func wood() -> GlowWood:
	return world.find_child("GlowWood", true, false)


func _begin() -> void:
	var c: CompanionView = world._companion
	if not c.is_met():
		c.mark_met(0.0)
	c._brain.get_self().bond = 0.85
	c.instruct_form("fox", 0)
	world._player.apply_look(PlayerLook.drawable(ME), "soft")
	var w := wood()
	for l: Array in LIFE:
		var n := Creature.new()
		world.get_node("Scenery").add_child(n)
		n.begin(w, l[0], Vector2(l[1], l[2]), func(p: Vector2, kind: String) -> bool:
			return kind in ["jelly", "ray"] or w._ground.planting.shore(p) > 12.0)
		_life.append(n)
	friend(true)
	if DisplayServer.get_name() != "headless":
		_row()


func friend(here: bool) -> void:
	_here = here
	if here:
		Net.emit_signal("peer_joined", "friend")
		Net.emit_signal("identity_received", "friend", { "look": FRIEND, "companion_form": { "species": "fox", "variant": 2 } })
	else:
		Net.emit_signal("peer_left", "friend")
	if _button != null:
		_button.text = "Send your friend home" if here else "Call your friend over"


func _row() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = 6
	row.add_theme_constant_override("separation", 6)
	layer.add_child(row)
	_button = Button.new()
	_button.text = "Send your friend home"
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(130, 30)
	_button.add_theme_font_size_override("font_size", 11)
	_button.pressed.connect(func() -> void: friend(not _here))
	row.add_child(_button)
	_fps = Label.new()
	_fps.add_theme_font_size_override("font_size", 11)
	_fps.add_theme_color_override("font_outline_color", Color(0.02, 0.1, 0.17))
	_fps.add_theme_constant_override("outline_size", 5)
	row.add_child(_fps)


func _friend(delta: float) -> void:
	if _rest > 0.0:
		_rest -= delta
	else:
		var goal := Vector2(WAY[_to][0], WAY[_to][1])
		_faces = (goal - _pos).normalized()
		_pos = _pos.move_toward(goal, PACE * delta)
		if _pos.distance_to(goal) < 1.0:
			_rest = WAY[_to][2]
			if _rest > 0.0:
				_faces = Vector2(0.2, 1.0).normalized()
			_to = (_to + 1) % WAY.size()
	var heel := _pos - _faces * 30.0 + Vector2(0, 7)
	if _pet.distance_to(heel) > 4.0 and _pet.distance_to(_pos) > 28.0:
		_pet_faces = (heel - _pet).normalized()
		_pet = _pet.move_toward(heel, PACE * 1.15 * delta)
	_beat += delta
	if _beat >= 0.05:
		_beat = 0.0
		Net.emit_signal("state_received", "friend", { "p": _pos, "pf": _faces, "c": _pet, "cl": _pet_faces })
