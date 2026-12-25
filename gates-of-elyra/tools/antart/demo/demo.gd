extends Node
## Thimblewick in real 3D (scripts/presentation/ant3d/), to walk about in with NO SERVER, for trying it out on a phone (make_demo.py
## builds the page). The game underneath is the real one; a row of buttons changes the lenses. Nothing is saved or sent. Not part of the game.

const ID := "13131313-1313-1313-1313-131313131313"
const SIZES := [["Fine", 220.0], ["Medium", 150.0], ["Big", 110.0], ["Biggest", 80.0], ["None", 0.0]]

var _world: Node
var _spec: Dictionary
var _look: Dictionary
var _eye: CanvasLayer
var _buttons: Array[Button] = []
var _fps: Label
var _frames := 0


## Tells the page how far it has got, so that if it's closed on us the page can say where.
func _step(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.antStep && antStep(%s)" % JSON.stringify(what), true)


func _ready() -> void:
	DevMode.on = true
	_step("building the garden")
	_spec = WorldData.load_json("res://tests/world_fixtures/thimblewick.json")
	_look = WorldData.load_json("res://tools/antart/demo/you.json")
	_ready_made_you()
	Net.prime_world_spec(ID, _spec)
	WorldRouter.current_world = ID
	WorldRouter.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	_world.get_node("UI/Lobby").free()
	add_child(_world)
	Net.emit_signal("world_spec_unchanged", ID)
	Net._my_id = "me"


## The flat world underneath still wants a sheet for you: one made ahead, so it isn't drawn for nothing.
func _ready_made_you() -> void:
	var made := PlayerSheets.acquire(_look, "soft", "people")
	for look in [PlayerLook.starter(), _look]:
		var mine := PlayerLook.clean(look)
		PlayerSheets._sheets["full|%s|%s" % [mine.get("style", "soft"), JSON.stringify(mine, "", true)]] = made


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 2:
		_step("drawing the first pictures")
	if _frames == 6:
		_step("putting you in the garden")
		_begin()
	if _frames == 60:
		_step("walking about")
	if _frames == 900:
		_step("")
	if _frames > 60 and _frames % 30 == 0:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func _begin() -> void:
	var c: CompanionView = _world._companion
	if not c.is_met():
		c.mark_met(0.0)
	c._brain.get_self().bond = 0.8
	c.instruct_form("rabbit", 0)
	_world._player.apply_look(_look, "soft")
	_eye = _world.get_node("AntEye")
	_row()
	_choose(2)


func _row() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = 6
	row.add_theme_constant_override("separation", 4)
	layer.add_child(row)
	var name_ := Label.new()
	name_.text = "Lenses"
	row.add_child(name_)
	for i in SIZES.size():
		var b := Button.new()
		b.text = SIZES[i][0]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(48, 30)
		b.pressed.connect(_choose.bind(i))
		row.add_child(b)
		_buttons.append(b)
	_fps = Label.new()
	row.add_child(_fps)
	for l in [name_, _fps]:
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.1, 0.17))
		l.add_theme_constant_override("outline_size", 5)
	for l in [name_, _fps] + _buttons:
		l.add_theme_font_size_override("font_size", 11)


func _choose(which: int) -> void:
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == which)
	_eye.visible = which < SIZES.size() - 1
	if _eye.visible:
		((_eye.get_child(0) as ColorRect).material as ShaderMaterial).set_shader_parameter("round_us", SIZES[which][1])
