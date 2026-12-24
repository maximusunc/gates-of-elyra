extends Node
## One spot of Thimblewick in real 3D (garden3d.gd), to walk about in with NO SERVER, for trying it out on a phone (demo/make_demo.py builds the
## page). The game underneath is the real one; a row of buttons changes the lenses. Nothing is saved or sent. Not part of the game.

const ID := "13131313-1313-1313-1313-131313131313"
const Spot := preload("res://tools/antart/garden3d/spot.gd")
const Garden := preload("res://tools/antart/garden3d/garden3d.gd")
const SIZES := [["Fine", 220.0], ["Medium", 150.0], ["Big", 110.0], ["Biggest", 80.0], ["None", 0.0]]
const STEPS := ["the ground and the sky", "everything that grows", "the fence", "sunlight and shadows", "you and your companion", "the lenses"]
const EACH := 5.0      # seconds a step, on "Step by step"

var _world: Node
var _garden: Node3D
var _spec: Dictionary
var _look: Dictionary
var _eye: CanvasLayer
var _buttons: Array[Button] = []
var _fps: Label
var _said: Label
var _frames := 0
var _at := 0
var _clock := 0.0
var _slow := 0
var _by_steps := OS.get_cmdline_user_args().has("steps")


## Tells the page how far it has got, so that if it's closed on us the page can say where.
func _step(what: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.antStep && antStep(%s)" % JSON.stringify(what), true)


func _ready() -> void:
	DevMode.on = true
	_step("building the garden")
	_spec = Spot.patched()
	_look = WorldData.load_json("res://tools/antart/demo/you.json")
	_ready_made_you()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	get_viewport().scaling_3d_scale = 0.85
	Net.prime_world_spec(ID, _spec)
	WorldRouter.current_world = ID
	WorldRouter.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	_world.get_node("UI/Lobby").free()
	add_child(_world)
	Net.emit_signal("world_spec_unchanged", ID)
	Net._my_id = "me"


## The flat world underneath still wants a sheet for you: one made ahead, so it isn't drawn for nothing (see demo/demo.gd).
func _ready_made_you() -> void:
	var made := PlayerSheets.acquire(_look, "soft", "people")
	var mine := PlayerLook.clean(PlayerLook.starter())
	PlayerSheets._sheets["full|%s|%s" % [mine.get("style", "soft"), JSON.stringify(mine, "", true)]] = made


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 6:
		_begin()
	if _frames > 6 and _at < STEPS.size():
		_clock += minf(delta, 0.5)
		if not _by_steps or _clock >= EACH or _at == 0:
			_clock = 0.0
			_next()
	elif _by_steps and _said.visible and _at == STEPS.size():
		_clock += minf(delta, 0.5)
		if _clock > EACH:
			_said.text = "All six steps worked."
			_at += 1
	if _frames == 900:
		_step("")
	if _frames > 60 and _frames % 30 == 0:
		_keep_up()


func _begin() -> void:
	var c: CompanionView = _world._companion
	if not c.is_met():
		c.mark_met(0.0)
	c._brain.get_self().bond = 0.8
	c.instruct_form("rabbit", 0)
	_world._player.position = Spot.START
	c.position = Spot.START + Vector2(24, -14)
	_world._camera.snap_to(_world._player.position)
	_world._perspective.proj.center = _world._player.position
	_garden = Garden.new()
	_eye = AntGround.eye()
	_world.add_child(_eye)
	_world.move_child(_eye, _world.get_node("Vignette").get_index())
	_row()
	_choose(SIZES.size() - 1)


func _next() -> void:
	_at += 1
	_step("step %d of %d, %s" % [_at, STEPS.size(), STEPS[_at - 1]])
	_said.visible = _by_steps
	_said.text = "Step %d of %d: %s" % [_at, STEPS.size(), STEPS[_at - 1]]
	match _at:
		1:
			_world.add_child(_garden)
			_garden.setup(_world, _look)
		2: _garden.plant(_spec["trees"])
		3: _garden.build_things(_spec["trees"])
		4: _garden.cast_shadows()
		5: _garden.enter()
		6: _choose(2)


## A phone that can't keep up gets a slightly softer picture instead of a slower one.
func _keep_up() -> void:
	var fps := Engine.get_frames_per_second()
	_fps.text = "%d fps" % fps
	_slow = _slow + 1 if fps < 42 else 0
	var v := get_viewport()
	if _slow >= 4 and v.scaling_3d_scale > 0.5 and _at >= STEPS.size():
		v.scaling_3d_scale = maxf(0.5, v.scaling_3d_scale - 0.12)
		_slow = 0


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
	_said = Label.new()
	_said.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_said.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_said.offset_top = -120
	_said.visible = false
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
	for l in [name_, _fps, _said]:
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.1, 0.17))
		l.add_theme_constant_override("outline_size", 5)
	for l in [name_, _fps] + _buttons:
		l.add_theme_font_size_override("font_size", 11)
	_said.add_theme_font_size_override("font_size", 22)


func _choose(which: int) -> void:
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == which)
	_eye.visible = which < SIZES.size() - 1
	if _eye.visible:
		var m := (_eye.get_child(0) as ColorRect).material as ShaderMaterial
		m.set_shader_parameter("round_us", SIZES[which][1])
		m.set_shader_parameter("clear", Vector2(185, 330))      # (a wider clear middle than the flat trial had)
