extends Node
## The Hollow Fire in pillows, to walk about in with NO SERVER, for trying it out on a phone (make_demo.py builds the page). The game underneath
## is the real one; a pretend friend and their fox potter about. Nothing is saved or sent. Not part of the game.

const ID := "d0d0d0d0-0000-4000-8000-000000000001"
const PACE := 62.0
const ME := { "skin": "#f0c8a8", "hair_color": "#8a4f2c", "top_color": "#d8643a", "bottom_color": "#3f4a78", "shoes": "#5a3a30" }
const FRIEND := { "skin": "#b98362", "hair": "bun", "hair_color": "#eebf6c", "top_color": "#5fb3bd", "bottom_color": "#86607a", "shoes": "#6a4540" }
const WAY := [[318, 752, 7.0], [440, 745, 1.0], [370, 690, 0.0], [196, 706, 0.0], [140, 790, 5.0], [150, 862, 2.0], [330, 850, 5.0], [446, 838, 0.0], [440, 745, 0.0]]
const LOOKS := [ME, { "skin": "#8a5a3c", "hair": "curly", "hair_color": "#5b4a86", "top": "hoodie", "top_color": "#9a84d8", "bottom_color": "#6a628c" },
	{ "kind": "critter", "skin": "#c96a34", "top_color": "#3f5f9a", "bottom_color": "#2f3f66" }, { "kind": "robot", "skin": "#aebada", "top_color": "#b8503a", "bottom_color": "#3f5f9a" },
	{ "kind": "dino", "skin": "#7fb489", "top_color": "#e0a83a", "bottom_color": "#5a4a86" }]

var world: Node
var _frames := 0
var _pos := Vector2(318, 752)
var _pet := Vector2(346, 756)
var _to := 1
var _rest := 5.0
var _beat := 0.0
var _faces := Vector2.LEFT
var _pet_faces := Vector2.DOWN
var _mine := 0
var _fps: Label


## Tells the page how far it has got, so that if it's closed on us the page can say where.
func _step(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.demoStep && demoStep(%s)" % JSON.stringify(what), true)


func _ready() -> void:
	_step("making the bed")
	Net.prime_world_spec(ID, WorldData.load_json("res://tools/softwood/demo/hollow_fire.json"))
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
		_step("sewing you")
		_begin()
	if _frames == 60:
		_step("walking about")
	if _frames == 900:
		_step("")
	if _frames > 6:
		_friend(minf(delta, 0.1))
	if _frames % 20 == 0:                 # (the wood's wild wings aren't sewn yet)
		for n in world.get_node("Scenery").get_children() if world.has_node("Scenery") else []:
			if String(n.name).begins_with("Wing"):
				n.scale = Vector2.ZERO
	if _fps != null and _frames % 30 == 0:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func _begin() -> void:
	var c: CompanionView = world._companion
	if not c.is_met():
		c.mark_met(0.0)
	c._brain.get_self().bond = 0.85
	c.instruct_form("fox", 0)
	wear(0)
	Net.emit_signal("peer_joined", "friend")
	Net.emit_signal("identity_received", "friend", { "look": FRIEND, "companion_form": { "species": "fox", "variant": 2 } })
	if DisplayServer.get_name() != "headless":
		_row()


func wear(i: int) -> void:
	_mine = i % LOOKS.size()
	world._player.apply_look(PlayerLook.drawable(LOOKS[_mine]), "pillow")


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
	var b := Button.new()
	b.text = "Be someone else"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 30)
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(func() -> void: wear(_mine + 1))
	row.add_child(b)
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
				_faces = (Vector2(250, 786) - _pos).normalized()
			_to = (_to + 1) % WAY.size()
	var heel := _pos - _faces * 32.0 + Vector2(0, 9)
	if _pet.distance_to(heel) > 4.0 and _pet.distance_to(_pos) > 30.0:
		_pet_faces = (heel - _pet).normalized()
		_pet = _pet.move_toward(heel, PACE * 1.15 * delta)
	_beat += delta
	if _beat >= 0.05:
		_beat = 0.0
		Net.emit_signal("state_received", "friend", { "p": _pos, "pf": _faces, "c": _pet, "cl": _pet_faces })
