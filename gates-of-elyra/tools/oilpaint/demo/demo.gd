extends Node
## The west end of Kite Green painted in oils, to walk about in with NO SERVER, for trying it out on a phone (make_demo.py builds the page). The game
## underneath is the real one. Nothing is saved or sent. Not part of the game.

const ID := "d0d0d0d0-0000-4000-8000-000000000003"
const ME := { "skin": "#f0c8a8", "hair": "bob", "hair_color": "#8a4f2c", "top_color": "#d8643a", "bottom_color": "#3f4a78", "shoes": "#5a3a30" }
const SHARES := [1.0, 0.6, 0.3]
const WORDS := ["Strokes: all", "Strokes: fewer", "Strokes: fewest"]

var world: Node
var things: OilThings
var _frames := 0
var _fps: Label
var _button: Button
var _share := 0


## Tells the page how far it has got, so that if it's closed on us the page can say where.
func _step(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.demoStep && demoStep(%s)" % JSON.stringify(what), true)


func _ready() -> void:
	_step("mixing the paints")
	Net.prime_world_spec(ID, WorldData.load_json("res://tools/oilpaint/demo/green.json"))
	WorldRouter.current_world = ID
	WorldRouter.arrival_portal_id = ""
	world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	world.get_node("UI/Lobby").free()
	add_child(world)
	Net.emit_signal("world_spec_unchanged", ID)
	Net._my_id = "me"


func ground() -> OilGround:
	return world.find_child("WorldArt", true, false).oil_ground()


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 6:
		_step("painting the two of you")
		_begin()
	if _frames == 60:
		_step("walking about")
	if _frames == 900:
		_step("")
	if things != null:
		var me: Vector2 = world._player.position
		var pet: Vector2 = world._companion.position
		ground().set_folk([[me, 40.0, 6.5], [pet, 15.0, 7.5]])
		things.see([me, pet], delta)
	if _fps != null and _frames % 30 == 0:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func _begin() -> void:
	var c: CompanionView = world._companion
	if not c.is_met():
		c.mark_met(0.0)
	c._brain.get_self().bond = 0.85
	c.instruct_form("fox", 0)
	world._player.apply_look(PlayerLook.drawable(ME), "soft")
	things = OilThings.new()
	add_child(things)
	things.setup(world.get_node("Scenery"), ground(), world.find_child("WorldArt", true, false)._style, WorldData.load_json("res://tools/oilpaint/demo/green.json"))
	if DisplayServer.get_name() != "headless":
		_row()


func _row() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = 6
	row.add_theme_constant_override("separation", 8)
	layer.add_child(row)
	_button = Button.new()
	_button.text = WORDS[0]
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(130, 48)
	_button.add_theme_font_size_override("font_size", 12)
	_button.pressed.connect(func() -> void:
		_share = (_share + 1) % SHARES.size()
		ground().share = SHARES[_share]
		_button.text = WORDS[_share])
	row.add_child(_button)
	_fps = Label.new()
	_fps.add_theme_font_size_override("font_size", 13)
	_fps.add_theme_color_override("font_outline_color", Color(0.02, 0.1, 0.17))
	_fps.add_theme_constant_override("outline_size", 6)
	row.add_child(_fps)
