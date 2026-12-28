class_name CreatorScreen
extends Control
## The CREATOR SCREEN: make yourself (docs/player-appearance-design.md, "Player revamp", step 5). You stand large on
## the left; on the right a row of tabs (Style, Body, Face, Hair, Clothes, Extras: data/rig/creator.json), each a
## short page of little pictures of you wearing each choice, colour dots with a "+" for any colour, sliders and
## switches. Done hands the look back; the world sends it to the server (PresenceDirector.apply_local_look).
##
## Opened by a newcomer after the welcome card, and from the menu's Look tile. Pure presentation over LookEditor
## (the working look, always clean). Built for the web build:
## - every picture is a STILL (PlayerSheets.acquire_still): one standing pose, drawn one a frame, the big
##   preview ahead of the tiles and the tiles ahead of everyone's sheets; a still nobody wants any more (a slider moved on) is dropped
##   before it's built;
## - only the open tab's tiles are drawn, and only their pictures change when the look does (no nodes rebuilt);
## - nothing here runs per frame.

## Done was pressed: the look made (clean).
signal done(look: Dictionary)
signal closed()

const TILE := Vector2(66, 58)
const NAME_H := 15.0
## A colour's button, and the round of paint drawn in it (the button is bigger, for a thumb).
const DOT := 46.0
const DOT_R := 17.0
const PREVIEW_EVERY := 0.1

var editor: LookEditor

var _tab := 0
var _preview: RigThumb
var _tab_buttons: Array[Button] = []
var _page: VBoxContainer
var _scroll: TouchScroll
var _tiles: Array = []        # [{field, value, thumb, button}] on the open tab
var _refreshers: Array = []   # Callables that bring the open tab's controls up to date with the look
var _closed := false
var _words: Dictionary = {}
var _shown_at := -100000
var _show_pending := false


## Start from this look (your own), offering what you own of the things the Bazaar sells.
func setup(look: Dictionary, unlocks: Array = []) -> void:
	editor = LookEditor.new(look, unlocks)


func _ready() -> void:
	if editor == null:
		editor = LookEditor.new()
	_words = LookEditor.layout()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = UiStyle.DEEP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	row.add_child(_build_stage())
	row.add_child(_build_dock())
	_show_tab(0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


# ---- the stage: you, large ------------------------------------------------------------------------------------

func _build_stage() -> Control:
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(floorf(get_viewport_rect().size.x * 0.36), 0)
	stage.clip_contents = true
	stage.draw.connect(func() -> void:
		var sz := stage.size
		stage.draw_rect(Rect2(Vector2.ZERO, sz), Color("b3cc93"))
		# a soft clearing to stand in
		stage.draw_rect(Rect2(0, sz.y * 0.72, sz.x, sz.y * 0.28), Color("a5bf86"))
		var c := Vector2(sz.x * 0.5, sz.y * 0.86)
		stage.draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
		stage.draw_circle(Vector2.ZERO, sz.x * 0.28, Color(0.2, 0.3, 0.15, 0.25))
		stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	stage.resized.connect(stage.queue_redraw)
	_preview = RigThumb.new()
	_preview.first = true
	_preview.crop = "stage"
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_preview)
	# Fit the picture to the stage (as high as it is, its feet in the clearing's middle).
	stage.resized.connect(func() -> void:
		var side := minf(stage.size.x * 1.15, stage.size.y * 0.98)
		_preview.size = Vector2(side, side)
		_preview.custom_minimum_size = _preview.size
		_preview.position = Vector2((stage.size.x - side) * 0.5, stage.size.y * 0.86 - side * (41.0 / 44.0))
		_preview.show_look(editor.look))
	return stage


# ---- the dock: header, tabs, the page ---------------------------------------------------------------------------

func _build_dock() -> Control:
	var dock := PanelContainer.new()
	dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.PANEL_TOP
	sb.border_width_left = 2
	sb.border_color = UiStyle.INK
	sb.content_margin_left = 14
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 8
	dock.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	dock.add_child(col)

	var head := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 1)
	titles.add_child(UiStyle.pixel_label(String(_words.get("eyebrow", "Make yourself")).to_upper(), 8, UiStyle.EYEBROW, 1))
	titles.add_child(UiStyle.label(String(_words.get("heading", "Who are you today?")), UiStyle.TITLE, UiStyle.INK_STRONG, 700))
	head.add_child(titles)
	var done_btn := CozySheet.pill(String(_words.get("done", "Done")), _on_done, true)
	done_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.touchable(done_btn, 96.0)
	head.add_child(done_btn)
	col.add_child(head)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	var i := 0
	for t in LookEditor.tabs():
		var b := Button.new()
		b.text = String(t.get("label", ""))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_tab(b, false)
		b.pressed.connect(_show_tab.bind(i))
		tabs.add_child(b)
		_tab_buttons.append(b)
		i += 1
	col.add_child(tabs)

	_scroll = TouchScroll.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_scroll)
	# room round the page so a chosen dot's ring is never cut off, and for the scroll bar
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 3)
	margin.add_theme_constant_override("margin_right", 4)
	_scroll.add_child(margin)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 8)
	margin.add_child(_page)
	return dock


func _show_tab(i: int) -> void:
	_tab = i
	for j in _tab_buttons.size():
		_style_tab(_tab_buttons[j], j == i)
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()   # its tiles let go of their stills (kept as spares, so coming back is instant)
	_tiles.clear()
	_refreshers.clear()
	var tab: Dictionary = LookEditor.tabs()[i]
	for sec in tab.get("sections", []):
		# (a hat's colour, and the Hat section itself, only once you have one)
		if sec.has("owned") and editor.offered(String(sec.owned)).size() < 2:
			continue
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		box.add_child(UiStyle.label(String(sec.get("label", "")), UiStyle.BODY, UiStyle.LABEL, 600))
		match String(sec.get("type", "")):
			"tiles": box.add_child(_tiles_row(sec))
			"colour": box.add_child(_colour_row(sec))
			"slider": box.add_child(_slider_row(sec))
			"toggles": box.add_child(_toggles_row(sec))
		_page.add_child(box)
	var more := String(tab.get("more", ""))
	if more != "" and (tab.get("sections", []) as Array).any(func(sec: Dictionary) -> bool: return sec.has("field") and editor.has_locked(String(sec.field))):
		var l := UiStyle.label(more, UiStyle.SMALL, UiStyle.MUTED, 500)
		l.name = "More"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_page.add_child(l)
	_scroll.scroll_vertical = 0
	_refresh_page()


func _style_tab(b: Button, on: bool) -> void:
	UiStyle.tab_button(b, on, 13, 7.0)
	UiStyle.touchable(b)


# ---- the kinds of row -----------------------------------------------------------------------------------------

## Little pictures of you with each choice.
func _tiles_row(sec: Dictionary) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	var field := String(sec.field)
	for v in editor.offered(field):
		var value := String(v)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = TILE + Vector2(0, NAME_H)
		b.tooltip_text = LookEditor.choice_name(sec, value)
		b.pressed.connect(_choose.bind(field, value))
		var thumb := RigThumb.new()
		thumb.crop = String(sec.get("crop", "full"))
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.position = Vector2(4, 3)
		thumb.size = Vector2(TILE.x - 8, TILE.y - 6)
		thumb.custom_minimum_size = thumb.size
		b.add_child(thumb)
		var name_l := UiStyle.label(LookEditor.choice_name(sec, value), UiStyle.SMALL, UiStyle.PILL_TEXT, 600)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.clip_text = true
		name_l.position = Vector2(2, TILE.y - 3)
		name_l.size = Vector2(TILE.x - 4, NAME_H)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(name_l)
		flow.add_child(b)
		_tiles.append({ "field": field, "value": value, "thumb": thumb, "button": b })
	return flow


## Suggested colours, None where the part may be left off, and "+" for any colour.
func _colour_row(sec: Dictionary) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 0)
	flow.add_theme_constant_override("v_separation", 0)
	var field := String(sec.field)
	var swatches: Array = sec.get("swatches", [])
	var dots: Array = []   # [button, value]
	if LookEditor.colour_optional(field):
		dots.append([_dot("", false), ""])
	for sw in swatches:
		dots.append([_dot(String(sw), false), String(sw)])
	# your own colour, when it isn't one of the suggestions (picked with "+")
	var own := _dot("#000000", false)
	dots.append([own, null])
	var plus := _dot("+", false)
	for d in dots:
		flow.add_child(d[0])
		if d[1] != null:
			(d[0] as Button).pressed.connect(_choose.bind(field, d[1]))
	flow.add_child(plus)
	plus.pressed.connect(_open_picker.bind(field))
	_refreshers.append(func() -> void:
		var cur := String(editor.look.get(field, ""))
		var known := cur == "" or cur in swatches
		own.visible = not known
		if not known:
			_style_dot(own, cur, true)
		for d in dots:
			if d[1] != null:
				_style_dot(d[0], String(d[1]), String(d[1]) == cur))
	return flow


func _dot(value: String, on: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(DOT, DOT)
	b.tooltip_text = "Any colour" if value == "+" else ("None" if value == "" else value)
	UiStyle.set_button_boxes(b, StyleBoxEmpty.new())
	b.draw.connect(_draw_dot.bind(b))
	_style_dot(b, value, on)
	return b


func _style_dot(b: Button, value: String, on: bool) -> void:
	if b.has_meta("dot") and b.get_meta("dot") == [value, on]:
		return
	b.set_meta("dot", [value, on])
	b.queue_redraw()


## A round of paint in the middle of its button, ringed when it's the one you're wearing.
static func _draw_dot(b: Button) -> void:
	var d: Array = b.get_meta("dot")
	var value := String(d[0])
	var c := b.size * 0.5
	if bool(d[1]):
		b.draw_circle(c, DOT_R + 4.5, UiStyle.ACCENT, true, -1.0, true)
	b.draw_circle(c, DOT_R + 2.0, UiStyle.INK, true, -1.0, true)
	b.draw_circle(c, DOT_R, Color(value) if PlayerLook.is_colour(value) else UiStyle.PILL_BG, true, -1.0, true)
	if value == "+":
		HudIcons.draw(b, "plus", c, 22.0, UiStyle.TEXT, 2.6)
	elif value == "":
		b.draw_line(c + Vector2(-9, 9), c + Vector2(9, -9), UiStyle.DANGER, 3.0, true)


## A slider over the field's range, its two ends named.
func _slider_row(sec: Dictionary) -> Control:
	var field := String(sec.field)
	var rng := LookEditor.slider_range(field)
	var ends: Array = sec.get("ends", ["", ""])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lo := UiStyle.label(String(ends[0]), UiStyle.SMALL, UiStyle.MUTED, 500)
	lo.custom_minimum_size = Vector2(42, 0)
	lo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(lo)
	var s := HSlider.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.min_value = float(rng[0])
	s.max_value = float(rng[1])
	s.step = 0.01
	s.focus_mode = Control.FOCUS_NONE
	UiStyle.slider(s)
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	s.value = float(editor.look.get(field, rng[0]))
	s.value_changed.connect(func(v: float) -> void: _choose(field, v))
	row.add_child(s)
	var hi := UiStyle.label(String(ends[1]), UiStyle.SMALL, UiStyle.MUTED, 500)
	hi.custom_minimum_size = Vector2(42, 0)
	row.add_child(hi)
	return row


## On/off switches (a nose, blush, freckles).
func _toggles_row(sec: Dictionary) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 5)
	for fl in sec.get("fields", []):
		var field := String(fl)
		var b := Button.new()
		b.text = LookEditor.choice_name(sec, field)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func() -> void: _choose(field, not bool(editor.look.get(field, false))))
		row.add_child(b)
		_refreshers.append(func() -> void: _style_tab(b, bool(editor.look.get(field, false))))
	return row


# ---- changing the look ------------------------------------------------------------------------------------------

func _choose(field: String, value: Variant) -> void:
	if editor.set_value(field, value):
		_show_changes()


## Show the look as it is now: at once for a tap, at most every PREVIEW_EVERY seconds while a slider is dragged
## (each step would be a new, large picture to build).
func _show_changes() -> void:
	var now := Time.get_ticks_msec()
	if now - _shown_at >= int(PREVIEW_EVERY * 1000.0):
		_shown_at = now
		_preview.show_look(editor.look)
		_refresh_page()
	elif not _show_pending:
		_show_pending = true
		get_tree().create_timer(PREVIEW_EVERY, true).timeout.connect(_show_pending_changes)


func _show_pending_changes() -> void:
	_show_pending = false
	_show_changes()


## Bring the open tab up to date: each tile's picture (you, with that choice) and which is chosen; dots; switches.
func _refresh_page() -> void:
	for t in _tiles:
		var field := String(t.field)
		(t.thumb as RigThumb).show_look(editor.with_value(field, t.value))
		_style_tile(t.button, String(editor.look.get(field, "")) == String(t.value))
	for r in _refreshers:
		r.call()


func _style_tile(b: Button, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.SELECTED_BG if on else UiStyle.PILL_BG
	sb.set_border_width_all(2)
	sb.border_color = UiStyle.ACCENT if on else UiStyle.PILL_BORDER
	sb.set_corner_radius_all(9)
	UiStyle.set_button_boxes(b, sb)


func _open_picker(field: String) -> void:
	var p := ColourPickerSheet.new()
	var pw: Dictionary = _words.get("picker", {})
	p.title = String(pw.get("heading", "Any colour"))
	p.confirm = String(pw.get("done", "Use this colour"))
	var cur := String(editor.look.get(field, ""))
	if PlayerLook.is_colour(cur):
		p.colour = Color(cur)
	p.picked.connect(func(c: Color) -> void: _choose(field, LookEditor.hex(c)))
	add_child(p)


func _on_done() -> void:
	if _closed:
		return
	_closed = true
	done.emit(editor.look)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func() -> void:
		closed.emit()
		queue_free())
