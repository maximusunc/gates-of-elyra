class_name GridSheet
extends CozySheet
## A window of PICTURES (the bag, a shop): big tiles on the left, one for each thing, and on the right a pane about the one
## you've tapped, with its button at the bottom, always in the same place. So nothing small has to be aimed at: the first
## tap says "this one", the second does it.
##
## Subclasses fill the left with `shelf` and `add_tile`, and answer `_fill_detail(key)` for the tile that's picked:
## `about` and `pane` scroll if they must, `act` (the button, the slots) stays put under them.

const TILE_H := 80.0
const TILE_MIN_W := 78.0
const ART := 44.0

var left: VBoxContainer       # the shelves, in a TouchScroll
var pane: VBoxContainer       # the picked thing: words, what to bring
var act: VBoxContainer        # the picked thing's button, pinned at the bottom
var picked := ""              # the picked tile's key ("" for none)

var _tiles: Dictionary = {}   # key -> Button
var _shelf: GridContainer
var _columns := 4
var _tile_w := TILE_MIN_W
var _due := false


func _init() -> void:
	tall = true
	width = 700.0


## Lay the two sides out in `body`. Call it first in `_build()`.
func build_split() -> void:
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	body.add_child(split)
	var inner := minf(width, room().x)
	var pane_w := clampf(inner * 0.41, 272.0, 290.0)
	# Up to four across, all one width whatever the shelf holds (the list's own bar needs a little of the room).
	var across := inner - pane_w - 10.0 - 10.0
	_columns = clampi(floori((across + 6.0) / (TILE_MIN_W + 6.0)), 2, 4)
	_tile_w = floorf((across - 6.0 * (_columns - 1)) / _columns)
	var scroll_left := TouchScroll.new()
	scroll_left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(scroll_left)
	left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	scroll_left.add_child(left)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(pane_w, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.PANEL_BOTTOM
	sb.set_border_width_all(2)
	sb.border_color = UiStyle.DIVIDER
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	frame.add_theme_stylebox_override("panel", sb)
	split.add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	frame.add_child(stack)
	var scroll_pane := TouchScroll.new()
	scroll_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll_pane)
	pane = VBoxContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.add_theme_constant_override("separation", 8)
	scroll_pane.add_child(pane)
	act = VBoxContainer.new()
	act.add_theme_constant_override("separation", 8)
	stack.add_child(act)


## Take everything off the shelves (and start again).
func clear_tiles() -> void:
	_tiles.clear()
	_shelf = null
	for c in left.get_children():
		left.remove_child(c)
		c.queue_free()


## Start a shelf: a small title ("" for none) and a fresh grid under it.
func shelf(title := "") -> void:
	if title != "":
		section(title, left)
	_shelf = GridContainer.new()
	_shelf.columns = _columns
	_shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shelf.add_theme_constant_override("h_separation", 6)
	_shelf.add_theme_constant_override("v_separation", 6)
	left.add_child(_shelf)


## Put a tile on the shelf: a picture, a word or two under it, and how many in its corner. `dim` for one you can't have yet.
func add_tile(key: String, title: String, art: Control, caption: String, colour := UiStyle.INK_STRONG, count := 1, dim := false) -> Button:
	if _shelf == null:
		shelf()
	var b := Button.new()
	b.name = "Tile_" + key
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.tooltip_text = title
	b.custom_minimum_size = Vector2(_tile_w, TILE_H)
	b.pressed.connect(func() -> void: _on_tile(key))
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left = 5
	stack.offset_right = -5
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 0)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if dim:
		art.modulate.a = 0.6
	stack.add_child(art)
	var l := UiStyle.label(caption, UiStyle.SMALL, colour, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	stack.add_child(l)
	b.add_child(stack)
	if count > 1:
		b.add_child(_count_badge(count))
	_tiles[key] = b
	_style_tile(b, key == picked)
	_shelf.add_child(b)
	return b


static func _count_badge(count: int) -> Label:
	var l := UiStyle.label("x%d" % count, UiStyle.SMALL, UiStyle.INK_STRONG, 700)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.INK
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	l.add_theme_stylebox_override("normal", sb)
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_right = -4
	l.offset_top = 4
	return l


func _style_tile(b: Button, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.SELECTED_BG if on else UiStyle.PILL_BG
	sb.border_color = UiStyle.ACCENT if on else UiStyle.PILL_BORDER
	sb.set_border_width_all(3 if on else 2)
	sb.set_corner_radius_all(12)
	var down := sb.duplicate() as StyleBoxFlat
	down.bg_color = sb.bg_color.lightened(0.06)
	UiStyle.set_button_boxes(b, sb, down)


## A tile was tapped. By default it's picked; the bag, filling a slot, does something else with it.
func _on_tile(key: String) -> void:
	pick(key)


## Pick a tile: it lights, and the pane is about it. Only the two tiles that change are touched.
func pick(key: String) -> void:
	if _tiles.has(picked):
		_style_tile(_tiles[picked], false)
	picked = key
	if _tiles.has(key):
		_style_tile(_tiles[key], true)
	refresh_detail()


## Fill the pane again for what's picked.
func refresh_detail() -> void:
	for box in [pane, act]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_fill_detail(picked)


## Say what `key` is and what can be done with it. Overridden.
func _fill_detail(_key: String) -> void:
	pass


## Put everything out again, once this frame however often it's asked for (the server sends the coins, the bag and the
## bar one after another). Subclasses do it in `_fill_all`.
func refresh_soon() -> void:
	if _due:
		return
	_due = true
	(func() -> void:
		_due = false
		if is_inside_tree() and not _closed:
			_fill_all()).call_deferred()


func _fill_all() -> void:
	pass


## The top of the pane: the picture, the name, and a line under it (the price, how many you have).
func about(art: Control, title: String, sub: String, sub_colour := UiStyle.LABEL) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	var l := UiStyle.label(title, 16, UiStyle.INK_STRONG, 700)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(l)
	if sub != "":
		words.add_child(UiStyle.label(sub, UiStyle.BODY, sub_colour, 600))
	r.add_child(words)
	pane.add_child(r)


## The pane's button: big, right across, at the bottom.
func act_button(text: String, on_press: Callable, gold := true, parent: Control = null) -> Button:
	var b := CozySheet.pill(text, on_press, gold)
	b.custom_minimum_size = Vector2(0, UiStyle.TOUCH_MAIN)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	(parent if parent != null else act).add_child(b)
	return b
