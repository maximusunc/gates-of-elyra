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
var _by_steps := OS.get_cmdline_user_args().has("steps")      # (the page's "Step by step": one thing at a time, each named on screen)
var _said: Label
var _at := 0
var _clock := 0.0

const EACH := 5.0      # seconds a step
const STEPS := ["the garden from above", "the ant's view", "you and your companion redrawn", "the lenses", "you, drawn live from the 3D model"]


## Tells the page how far it has got, so that if it's closed on us the page can say where.
func _step(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.antStep && antStep(%s)" % JSON.stringify(what), true)


func _ready() -> void:
	DevMode.on = true
	_step("building the garden")
	_spec = AntSpec.patched()
	_ready_made_you()
	Net.prime_world_spec(ID, _spec)
	WorldRouter.current_world = ID
	WorldRouter.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	_world.get_node("UI/Lobby").free()
	add_child(_world)
	Net.emit_signal("world_spec_unchanged", ID)
	Net._my_id = "me"
	if _by_steps:
		_world._perspective.set_on(false)
		_redrawing(false)


## You from a picture made ahead (one of the Bazaar's people), so the live 3D model isn't needed. PlayerSheets hands out whatever sheet
## it has under a look's key, so this puts one there.
func _ready_made_you() -> void:
	var made := PlayerSheets.acquire(WorldData.load_json("res://tools/antart/demo/you.json"), "soft", "people")
	if PlayerSheets._node != null:
		push_warning("demo: you.json is not one of the people drawn ahead (assets/sprites/rig_baked)")
	var mine := PlayerLook.clean(PlayerLook.starter())
	PlayerSheets._sheets["full|%s|%s" % [mine.get("style", "soft"), JSON.stringify(mine, "", true)]] = made


func _redrawing(yes: bool) -> void:
	ScratchLook._instance().set_process(yes)


func _next_step() -> void:
	_at += 1
	if _at > STEPS.size():
		_said.text = "All five steps worked."
		return
	_said.text = "Step %d of 5: %s" % [_at, STEPS[_at - 1]]
	_step(_said.text)
	match _at:
		2:
			_world._perspective.set_on(true)
			_ground()
		3: _redrawing(true)
		4: _choose(2)
		5: _world._player.apply_look(PlayerLook.clean({"style": "soft", "top_colour": "#c0563f"}))


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 2:
		_step("drawing the first pictures")
	if _frames == 6:
		_step("putting you in the garden")
		_begin()
		_step("drawing you and the garden")
	elif _frames == 90 and not _by_steps:
		_step("walking about")
	elif _frames == 900 and not _by_steps:
		_step("")
	if _by_steps and _frames > 6 and _at <= STEPS.size():
		_clock += minf(delta, 0.5)
		if _clock >= EACH:
			_clock = 0.0
			_next_step()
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
	_eye = AntGround.eye()
	_world.add_child(_eye)
	_world.move_child(_eye, _world.get_node("Vignette").get_index())
	if not _by_steps:
		_ground()
	_row()
	_choose(4 if _by_steps else 2)
	if _by_steps:
		_next_step()


## The soil and everyone's scent on it (the ground is there only while the view is the ant's).
func _ground() -> void:
	AntGround.dress(_world._perspective, _spec)
	var scent := ScentTrail.new()
	scent.view = _world._perspective
	_world._perspective.ground_layer().add_child(scent)
	scent.follow(_world._player, Color(1.0, 0.45, 0.78))
	scent.follow(_world._companion, Color(1.0, 0.80, 0.35))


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
	if _by_steps:
		_said = Label.new()
		_said.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_said.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_said.offset_top = -120
		_said.add_theme_font_size_override("font_size", 22)
		_said.add_theme_color_override("font_outline_color", Color(0.02, 0.1, 0.17))
		_said.add_theme_constant_override("outline_size", 9)
		layer.add_child(_said)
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
