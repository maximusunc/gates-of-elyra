class_name NookProgressView
extends Control
## The PROGRESS BAR while you knit or whittle in your nook (Dozewood, "Nook cottages, as built", fixes 2026-11-30): a small
## sea-blue pill just above the item bar saying what you're making and roughly how long is left ("Moss scarf, about 2 min
## to go"), over a thin track that fills in sea-glass teal as the server-counted time goes by. Only on your own screen.
##
## Pure presentation: NookActivityDirector pushes the words and how far through (`show_progress`, a few times a second at
## most) or hides it (`hide_progress`). It redraws only when the words change or the fill moves a whole pixel; it never
## takes taps.

const H := 27.0             # the pill's height
const MIN_W := 168.0
const PAD := 12.0
const TRACK_H := 4.0
const FONT_SIZE := 11
const ABOVE_BAR := Hotbar.CLEAR     # its bottom, this far up from the screen's bottom (just over the selected item's name)

var _words := ""
var _widest := ""
var _fraction := 0.0
var _fill_px := -1
var _view := Vector2.ZERO


func _ready() -> void:
	name = "NookProgress"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Show it: `words` and `fraction` (0..1) of the way through; `widest` the longest it will say for this piece (laid out
## that wide, so it keeps its size as the words change).
func show_progress(words: String, fraction: float, widest := "") -> void:
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else _view
	var f := clampf(fraction, 0.0, 1.0)
	var relay := words != _words or view != _view or not visible or widest != _widest
	_words = words
	_widest = widest
	_fraction = f
	if relay:
		_view = view
		_layout()
	visible = true
	var px := int(floor(f * _track_w()))
	if relay or px != _fill_px:
		_fill_px = px
		queue_redraw()


func hide_progress() -> void:
	visible = false
	_words = ""


## How much room it takes over the item bar while it shows (the hint pill sits above it then).
func lift() -> float:
	return H + 4.0 if visible else 0.0


func fill_px() -> int:
	return _fill_px


func words() -> String:
	return _words


func _layout() -> void:
	var font := UiFonts.grotesk(600)
	var tw := 120.0
	if font != null:
		tw = maxf(font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x, font.get_string_size(_widest, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	var w := minf(maxf(MIN_W, tw + PAD * 2.0), maxf(MIN_W, _view.x - 140.0))
	size = Vector2(round(w), H)
	position = Vector2(round((_view.x - w) * 0.5), round(_view.y - ABOVE_BAR - H))


func _track_w() -> float:
	return maxf(1.0, size.x - PAD * 2.0)


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = UiStyle.HUD_BG
	box.border_color = UiStyle.PILL_BORDER
	box.set_border_width_all(1)
	box.set_corner_radius_all(int(H * 0.5))
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var font := UiFonts.grotesk(600)
	if font != null:
		draw_string(font, Vector2(PAD, 13.0), _words, HORIZONTAL_ALIGNMENT_CENTER, _track_w(), FONT_SIZE, UiStyle.PAPER)
	var track := Rect2(Vector2(PAD, H - 8.0 - TRACK_H * 0.5), Vector2(_track_w(), TRACK_H))
	var tb := StyleBoxFlat.new()
	tb.bg_color = UiStyle.TOGGLE_TRACK
	tb.set_corner_radius_all(int(TRACK_H * 0.5))
	tb.anti_aliasing = true
	draw_style_box(tb, track)
	if _fill_px > 0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = UiStyle.ACCENT
		fill.set_corner_radius_all(int(TRACK_H * 0.5))
		fill.anti_aliasing = true
		draw_style_box(fill, Rect2(track.position, Vector2(float(_fill_px), TRACK_H)))
