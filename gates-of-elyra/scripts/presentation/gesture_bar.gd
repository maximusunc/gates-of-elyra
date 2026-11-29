class_name GestureBar
extends Control
## The GESTURES you can make while you sit (Dozewood's Hollow Fire): a short row of round line-icon buttons just
## above the Use button, bottom-right, so "things you do" stay in one corner. It only shows while you're sitting
## in a world that offers gestures (proximity chat is a separate, later effort; these are how you say hello for
## now). A full-screen control that lets taps through everywhere but its own buttons.
##
## Pure presentation: HangoutDirector says which gestures (set_gestures) and when to show (set_shown), and hears
## `gestured`.

signal gestured(kind: String)

const SIZE := 32.0
const GAP := 4.0
const PAD := 4.0                 # the pill round the row
const MARGIN := Vector2(12, 12)
const ABOVE_USE := 64.0          # the Use button's height and its gap, from the bottom margin
const LABELS := { "wave": "Wave", "yawn": "Yawn", "hum": "Hum" }

var _row: Control
var _kinds: Array = []
var _shown := false
## Kept out of sight regardless (the first-meeting search).
var suppressed := false:
	set(value):
		suppressed = value
		_apply_visible()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = Control.new()
	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.draw.connect(_draw_row)
	add_child(_row)
	_apply_visible()
	_layout.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_layout()


func set_gestures(kinds: Array) -> void:
	if kinds == _kinds:
		return
	_kinds = kinds.duplicate()
	if _row == null:
		return
	for c in _row.get_children():
		c.queue_free()
	for k in _kinds:
		var kind := String(k)
		var b := HudTile.new()
		b.look = "ghost"
		b.icon = kind
		b.icon_size = 18.0
		b.radius = SIZE * 0.5
		b.size = Vector2(SIZE, SIZE)
		b.tooltip_text = String(LABELS.get(kind, kind.capitalize()))
		b.name = "Gesture_" + kind
		b.pressed.connect(func() -> void: gestured.emit(kind))
		_row.add_child(b)
	_layout()
	_apply_visible()


func set_shown(on: bool) -> void:
	if on == _shown:
		return
	_shown = on
	_apply_visible()


func is_shown() -> bool:
	return visible


func _apply_visible() -> void:
	visible = _shown and not suppressed and not _kinds.is_empty()


func _layout() -> void:
	if _row == null:
		return
	var n := _row.get_child_count()
	var w := float(n) * SIZE + float(maxi(n - 1, 0)) * GAP + PAD * 2.0
	_row.size = Vector2(w, SIZE + PAD * 2.0)
	_row.position = Vector2(size.x - MARGIN.x - w, size.y - MARGIN.y - ABOVE_USE - _row.size.y)
	var x := PAD
	for c in _row.get_children():
		(c as Control).position = Vector2(x, PAD)
		x += SIZE + GAP
	_row.queue_redraw()


## The row sits in the same pale pill as the companion column, so its icons read over any world.
func _draw_row() -> void:
	if _row.get_child_count() == 0:
		return
	var sb := UiStyle.hud_box(int(_row.size.y * 0.5))
	sb.anti_aliasing = true
	_row.draw_style_box(sb, Rect2(Vector2.ZERO, _row.size))


## The interactive Controls the joystick must leave alone.
func tap_targets() -> Array:
	return _row.get_children() if _row != null else []
