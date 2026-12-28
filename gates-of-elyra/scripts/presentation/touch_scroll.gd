class_name TouchScroll
extends ScrollContainer
## A list you scroll by dragging anywhere on it, its buttons included. A Button normally keeps its touches to itself, so
## a list full of big buttons couldn't be dragged at all; the sheets' buttons PASS theirs on (CozySheet.pill,
## GridSheet.tile), the ScrollContainer starts scrolling once the finger has moved past the deadzone, and whatever
## button the finger went down on is let go of, so lifting it never presses anything.

## How far a finger travels before a touch is a scroll rather than a slightly wobbly tap.
const DEADZONE := 8


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_deadzone = DEADZONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_started.connect(_let_go.bind(self))
	style_bar(get_v_scroll_bar())
	add_theme_constant_override("scrollbar_h_separation", 6)


## Flicking `disabled` on and off is BaseButton's own way of dropping a press in progress; all within one frame, so
## nothing flickers. (Once per scroll, not per frame.)
func _let_go(n: Node) -> void:
	for c in n.get_children():
		if c is BaseButton and not (c as BaseButton).disabled and (c as BaseButton).is_pressed() and not (c as BaseButton).toggle_mode:
			(c as BaseButton).disabled = true
			(c as BaseButton).disabled = false
		_let_go(c)


## A slim bar: it shows there's more, a thumb drags the list itself.
static func style_bar(bar: VScrollBar) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = UiStyle.TOGGLE_TRACK
	track.set_corner_radius_all(3)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var grab := track.duplicate() as StyleBoxFlat
	grab.bg_color = UiStyle.PILL_BORDER
	bar.add_theme_stylebox_override("scroll", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, grab)
	bar.custom_minimum_size = Vector2(6, 0)
