class_name CozySheet
extends Control
## The shared shape of every window (the bag, a shop, friends, the journal, a player's card, an invite): a dusky backdrop
## over the world and one deep-blue card in the middle, in the same voice as the Gateway picker.
##
## Made for a thumb. Three parts, top to bottom:
##   * a HEADER that stays put: the title (`eyebrow`, `heading`), anything of the sheet's own beside it (`header_side`,
##     tabs or the coin count), and a big X in the corner, always in the same place;
##   * `body`, which subclasses fill in `_build()`. It is as tall as it needs, and once that's more than the screen has
##     it scrolls (TouchScroll: drag it anywhere), so nothing can ever hang off a small screen;
##   * a FOOT that stays put, for what the sheet is for (`foot_button`), when it has such a thing.
## Set `tall` for a window that lays out the whole height of the screen itself (GridSheet): `body` then fills it.
##
## Tapping the backdrop, the X or Esc closes it, unless `modal` is set (an invite waiting for an answer: no X either).
##
## A Control built in code, so it drops into the world's UI layer anywhere. "Full rect" anchors make it cover the whole
## screen, which is also what stops taps reaching the world underneath while it's up.

signal closed()

## How long after opening the sheet ignores every tap. On a phone, the browser sends its own
## "compatibility" mouse click a moment after the finger lifts, so the very tap that opened a sheet
## arrives a second time once it's on screen. Without this it lands on the backdrop (closing the sheet
## at once) or on whatever button happens to sit under the finger.
const OPEN_GRACE := 0.45
## Room kept between the card and the screen's edge, and between the card's edge and what's in it.
const EDGE := 8.0
const PAD := 10.0

var width := 420.0
var modal := false
var tall := false

var body: VBoxContainer
var header: HBoxContainer
var header_side: HBoxContainer
var foot: HBoxContainer
var scroll: TouchScroll       # the body's (null when `tall`)

var _titles: VBoxContainer
var _close_button: Button
var _outer: VBoxContainer
var _closed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.07, 0.11, 0.55)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(_on_backdrop_input)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Card"
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(16, PAD))
	center.add_child(panel)
	_outer = VBoxContainer.new()
	_outer.add_theme_constant_override("separation", 8)
	panel.add_child(_outer)

	header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_outer.add_child(header)
	_titles = VBoxContainer.new()
	_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titles.alignment = BoxContainer.ALIGNMENT_CENTER
	_titles.add_theme_constant_override("separation", 0)
	header.add_child(_titles)
	header_side = HBoxContainer.new()
	header_side.add_theme_constant_override("separation", 8)
	header_side.alignment = BoxContainer.ALIGNMENT_END
	header.add_child(header_side)

	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	foot = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 8)
	_build()
	if tall:
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_outer.add_child(body)
	else:
		scroll = TouchScroll.new()
		scroll.add_child(body)
		_outer.add_child(scroll)
		body.minimum_size_changed.connect(_fit)
	_outer.add_child(foot)
	if not modal:
		_close_button = CozySheet.close_button(close)
		header.add_child(_close_button)
	header.visible = not modal or _titles.get_child_count() > 0 or header_side.get_child_count() > 0
	resized.connect(_fit)
	_fit()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	# A transparent shield on top for the first moment: it swallows the opening tap's echo, then goes.
	var shield := Control.new()
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shield)
	get_tree().create_timer(OPEN_GRACE, true).timeout.connect(shield.queue_free)


## Fill `body`. Overridden by each sheet.
func _build() -> void:
	pass


## The widest the card's insides may be on this screen.
func room() -> Vector2:
	return get_viewport_rect().size - Vector2(2.0 * (EDGE + PAD) + 4.0, 2.0 * (EDGE + PAD) + 4.0)


## Size the card: `width` wide if the screen allows, and as tall as what's in it, up to the screen (then the body scrolls).
func _fit() -> void:
	if _outer == null or not is_inside_tree():
		return
	var most := room()
	foot.visible = foot.get_child_count() > 0
	_outer.custom_minimum_size = Vector2(minf(width, most.x), most.y if tall else 0.0)
	if scroll == null:
		return
	var taken := 0.0
	if header.visible:
		taken += header.get_combined_minimum_size().y + 8.0
	if foot.visible:
		taken += foot.get_combined_minimum_size().y + 8.0
	scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, most.y - taken)


func close() -> void:
	if _closed:
		return
	_closed = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _unhandled_input(event: InputEvent) -> void:
	if not modal and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_backdrop_input(event: InputEvent) -> void:
	if modal:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		close()


# --- small builders the sheets share ---------------------------------------------------------

## A tiny line over the title: whose window it is.
func eyebrow(text: String) -> void:
	_titles.add_child(UiStyle.pixel_label(text.to_upper(), 8, UiStyle.EYEBROW, 1))


## The title.
func heading(text: String) -> Label:
	var l := UiStyle.label(text, UiStyle.TITLE, UiStyle.INK_STRONG, 700)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_titles.add_child(l)
	return l


func note(text: String, parent: Control = null, color := UiStyle.MUTED) -> Label:
	var l := UiStyle.label(text, UiStyle.BODY, color, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(parent if parent != null else body).add_child(l)
	return l


func section(text: String, parent: Control = null) -> void:
	(parent if parent != null else body).add_child(UiStyle.pixel_label(text.to_upper(), 8, UiStyle.LABEL, 1))


## A button at the foot of the card, which stays put while the rest scrolls.
func foot_button(text: String, on_press: Callable, gold := false) -> Button:
	var b := CozySheet.pill(text, on_press, gold)
	UiStyle.touchable(b, 128.0)
	foot.add_child(b)
	return b


## Every sheet's button: at least a thumb wide and tall. It passes its touches on, so a list of them can be dragged
## (TouchScroll).
static func pill(text: String, on_press: Callable, gold := false) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if gold:
		UiStyle.gold_button(b)
	else:
		UiStyle.pill_button(b)
	UiStyle.touchable(b, 64.0)
	b.pressed.connect(on_press)
	return b


## A quiet offer that never competes with the card's own button: words with a line under them, but as big to press.
static func quiet(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	UiStyle.set_font(b, 600, UiStyle.BODY)
	UiStyle.set_button_text_color(b, UiStyle.LABEL)
	b.add_theme_color_override("font_hover_color", UiStyle.INK_STRONG)
	b.add_theme_color_override("font_pressed_color", UiStyle.INK_STRONG)
	UiStyle.set_button_boxes(b, StyleBoxEmpty.new())
	UiStyle.touchable(b)
	b.draw.connect(func() -> void:
		var w := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.BODY).x
		var y := roundf(b.size.y * 0.5 + 9.0)
		b.draw_line(Vector2((b.size.x - w) * 0.5, y), Vector2((b.size.x + w) * 0.5, y), UiStyle.PILL_BORDER.lightened(0.2), 1.0))
	b.pressed.connect(on_press)
	return b


## One of a pair of arrows that step through a list ("‹" or "›").
static func arrow(mark: String, on_press: Callable) -> Button:
	var b := CozySheet.pill(mark, on_press)
	b.add_theme_font_size_override("font_size", 24)
	UiStyle.touchable(b, 56.0)
	return b


## The X in a window's corner.
static func close_button(on_press: Callable) -> Button:
	var b := Button.new()
	b.name = "Close"
	b.tooltip_text = "Close"
	UiStyle.pill_button(b)
	UiStyle.touchable(b)
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.draw.connect(func() -> void: HudIcons.draw(b, "close", b.size * 0.5, 18.0, UiStyle.TEXT, 2.4))
	b.pressed.connect(on_press)
	return b


## A row of tabs as one control: `names` is [[key, label], ...]. Fill the box again to change which is on.
static func tabs(names: Array, current: String, on_pick: Callable) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	for n: Array in names:
		var b := Button.new()
		b.name = "Tab_" + String(n[0])
		b.text = String(n[1])
		UiStyle.tab_button(b, String(n[0]) == current)
		UiStyle.touchable(b, 72.0)
		b.pressed.connect(on_pick.bind(String(n[0])))
		box.add_child(b)
	return box


## A flow of choices that wraps onto more rows when it must.
static func flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	return f


## Two columns side by side, for a sheet with more to show than one column of big rows has room for. Returns both.
static func columns(parent: Control) -> Array[VBoxContainer]:
	var r := HBoxContainer.new()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_constant_override("separation", 18)
	parent.add_child(r)
	var out: Array[VBoxContainer] = []
	for i in 2:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = 1.0
		c.custom_minimum_size.x = 1.0
		c.add_theme_constant_override("separation", 8)
		r.add_child(c)
		out.append(c)
	return out


## A text field in the same style as the buttons beside it.
static func field(placeholder: String) -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = placeholder
	UiStyle.set_font(f, 500, UiStyle.BUTTON_TEXT)
	f.add_theme_color_override("font_color", UiStyle.INK_STRONG)
	f.add_theme_color_override("font_placeholder_color", UiStyle.LEGEND_TEXT)
	f.add_theme_color_override("caret_color", UiStyle.TEXT)
	var box := StyleBoxFlat.new()
	box.bg_color = UiStyle.PILL_BG
	box.set_border_width_all(2)
	box.border_color = UiStyle.PILL_BORDER
	box.set_corner_radius_all(12)
	box.content_margin_left = 12
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	f.add_theme_stylebox_override("normal", box)
	var focused := box.duplicate() as StyleBoxFlat
	focused.border_color = UiStyle.ACCENT
	f.add_theme_stylebox_override("focus", focused)
	UiStyle.touchable(f)
	return f


## A row: a label that takes the room, then buttons on the right.
func row(text: String, buttons: Array, parent: Control, sub := "") -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.add_child(CozySheet.row_words(text, sub))
	for b in buttons:
		(b as Button).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(b)
	parent.add_child(r)
	return r


## A row's words: a name, and a quieter line under it.
static func row_words(text: String, sub := "") -> VBoxContainer:
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	var name_label := UiStyle.label(text, UiStyle.BUTTON_TEXT, UiStyle.INK_STRONG, 700)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	words.add_child(name_label)
	if sub != "":
		var about := UiStyle.label(sub, UiStyle.SMALL, UiStyle.MUTED, 500)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(about)
	return words
