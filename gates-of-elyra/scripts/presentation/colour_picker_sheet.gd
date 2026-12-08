class_name ColourPickerSheet
extends CozySheet
## The creator screen's "+": any colour at all. A square of saturation and brightness for one hue, a hue strip under
## it, and the colour so far beside its hex code. Drag or tap either; "Use this colour" hands it back. Both pickers
## are one small shader each (assets/ui_hsv.gdshader), so nothing is redrawn per pixel on the CPU.

## The reader settled on a colour.
signal picked(colour: Color)

const SQUARE := Vector2(180, 96)
const STRIP := Vector2(180, 14)

var title := "Any colour"
var confirm := "Use this colour"
## The colour it opens on.
var colour := Color("c9603d")

var _h := 0.0
var _s := 0.0
var _v := 0.0
var _square: ColorRect
var _strip: ColorRect
var _square_mat: ShaderMaterial
var _sample: ColorRect
var _hex: Label


func _build() -> void:
	width = 230.0
	_h = colour.h
	_s = colour.s
	_v = colour.v
	heading(title)
	_square_mat = ShaderMaterial.new()
	_square_mat.shader = load("res://assets/ui_hsv.gdshader")
	_square = _picker(SQUARE, _square_mat, _on_square, _draw_square_mark)
	var strip_mat := ShaderMaterial.new()
	strip_mat.shader = _square_mat.shader
	strip_mat.set_shader_parameter("mode", 1)
	_strip = _picker(STRIP, strip_mat, _on_strip, _draw_strip_mark)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	_sample = ColorRect.new()
	_sample.custom_minimum_size = Vector2(28, 18)
	row.add_child(_sample)
	_hex = UiStyle.label("", 10, UiStyle.INK_SOFT, 600)
	row.add_child(_hex)
	body.add_child(row)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	buttons.add_child(CozySheet.pill("Back", close, false, 10))
	buttons.add_child(CozySheet.pill(confirm, _confirm, true, 10))
	body.add_child(buttons)
	_refresh()


func _picker(sz: Vector2, mat: ShaderMaterial, on_at: Callable, mark: Callable) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = sz
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.material = mat
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.gui_input.connect(func(e: InputEvent) -> void:
		var drag: bool = e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		var press: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
		var touch: bool = (e is InputEventScreenTouch and e.pressed) or e is InputEventScreenDrag
		if drag or press or touch:
			on_at.call((e.position / r.size).clamp(Vector2.ZERO, Vector2.ONE))
			r.accept_event())
	# The marker is drawn by a child on top, so the shader stays the background's alone.
	var m := Control.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.draw.connect(mark.bind(m))
	r.add_child(m)
	body.add_child(r)
	return r


func _on_square(at: Vector2) -> void:
	_s = at.x
	_v = 1.0 - at.y
	_refresh()


func _on_strip(at: Vector2) -> void:
	_h = minf(at.x, 0.999)
	_refresh()


func _refresh() -> void:
	colour = Color.from_hsv(_h, _s, _v)
	_square_mat.set_shader_parameter("hue", _h)
	_sample.color = colour
	_hex.text = LookEditor.hex(colour)
	for r in [_square, _strip]:
		(r.get_child(0) as Control).queue_redraw()


func _draw_square_mark(m: Control) -> void:
	var at := Vector2(_s, 1.0 - _v) * m.size
	m.draw_arc(at, 5.0, 0.0, TAU, 16, UiStyle.INK, 3.0)
	m.draw_arc(at, 5.0, 0.0, TAU, 16, UiStyle.TEXT, 1.5)


func _draw_strip_mark(m: Control) -> void:
	var x := _h * m.size.x
	m.draw_rect(Rect2(x - 2.0, -2.0, 4.0, m.size.y + 4.0), UiStyle.TEXT, false, 1.5)


func _confirm() -> void:
	if _closed:
		return
	picked.emit(colour)
	close()
