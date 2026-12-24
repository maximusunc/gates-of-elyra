extends Node
## Thimblewick as an ant sees it, to walk about in with NO SERVER, for trying it out on a phone (make_demo.py builds the page): the garden, you
## and your companion are the game's own, and a row of buttons changes the size of the eye's lenses. Nothing is saved or sent. Not part of
## the game.

const ID := "13131313-1313-1313-1313-131313131313"
const AntSpec := preload("res://tools/antart/demo/ant_spec.gd")
const SIZES := [["Fine", 220.0], ["Medium", 150.0], ["Big", 110.0], ["Biggest", 80.0], ["None", 0.0]]

var _world: Node
var _frames := 0
var _eye: CanvasLayer
var _buttons: Array[Button] = []
var _fps: Label
var _spec: Dictionary
var _light := OS.get_cmdline_user_args().has("light")      # (the page's "Start light": no eye to begin with, nobody redrawn)


## Tells the page how far it has got, so that if it's closed on us the page can say where.
func _step(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.antStep && antStep(%s)" % JSON.stringify(what), true)


func _ready() -> void:
	DevMode.on = true
	_step("building the garden")
	_spec = AntSpec.patched()
	if _light:
		_spec["art"].erase("actor_look")
	Net.prime_world_spec(ID, _spec)
	WorldRouter.current_world = ID
	WorldRouter.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	_world.get_node("UI/Lobby").free()
	add_child(_world)
	Net.emit_signal("world_spec_unchanged", ID)
	Net._my_id = "me"


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 2:
		_step("drawing the first pictures")
	if _frames == 6:
		_step("putting you in the garden")
		_begin()
		_step("drawing you and the garden")
	elif _frames == 90:
		_step("walking about")
	elif _frames == 900:
		_step("")
	if _frames > 6 and _frames % 30 == 0:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func _begin() -> void:
	var c: CompanionView = _world._companion
	if not c.is_met():
		c.mark_met(0.0)
	c._brain.get_self().bond = 0.8
	_world._player.position = Vector2(-20, 700)
	c.position = Vector2(16, 690)
	_world._camera.snap_to(_world._player.position)
	AntGround.dress(_world._perspective, _spec)
	_eye = AntGround.eye()
	_world.add_child(_eye)
	_world.move_child(_eye, _world.get_node("Vignette").get_index())
	var scent := ScentTrail.new()
	scent.view = _world._perspective
	_world._perspective.ground_layer().add_child(scent)
	scent.follow(_world._player, Color(1.0, 0.45, 0.78))
	scent.follow(c, Color(1.0, 0.80, 0.35))
	_row()
	_choose(4 if _light else 2)


## The lens sizes, and how fast it's running.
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
