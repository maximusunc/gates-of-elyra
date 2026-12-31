class_name NookReadingPanel
extends CozySheet
## Reading one of the nook's storybooks (Dozewood, "Nook activities, as built"): a soft page of print on warm paper, the
## book's little cover and title above it, and page turns below ("Back", "On", "page 2 of 6"), big ones,. The world stays in view
## behind it (a lighter backdrop than other sheets); closing it closes the book, keeping your place, and you stay
## sitting in your nook. Every page turn is reported (`on_page`), so the bookmark is kept as you go.

const PAPER := Color(0.96, 0.92, 0.83)
const PAPER_EDGE := Color(0.80, 0.72, 0.60)
const PRINT := Color(0.24, 0.20, 0.27)

var books: NookBooks
var book_key := ""
var page := 0
## Called with the page whenever it turns (the bookmark).
var on_page: Callable
## Called when the book is closed (the page it was left at, and whether that was the last).
var on_close: Callable

var _text: Label
var _where: Label
var _back: Button
var _on: Button


func _build() -> void:
	width = minf(340.0, get_viewport_rect().size.x * 0.5 - 40.0)
	var backdrop := get_child(0) as ColorRect
	if backdrop != null:
		backdrop.color.a = 0.22   # the wood stays in view while you read
	# The book sits in the right half of the screen, so you (in the middle) and your companion stay in view beside it.
	var center := get_child(1) as Control
	if center != null:
		center.anchor_left = 0.5
		center.offset_left = 8.0
	var bk := books.book(book_key)
	var cover := NookBookCover.make(bk, Vector2(27, 36))
	cover.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(cover)
	header.move_child(cover, 0)
	heading(String(bk.get("title", ""))).add_theme_font_size_override("font_size", 14)
	var sheet := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = PAPER_EDGE
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sheet.add_theme_stylebox_override("panel", sb)
	_text = UiStyle.label("", 13, PRINT, 500)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(0, 150)
	sheet.add_child(_text)
	body.add_child(sheet)
	_back = foot_button("Back", func() -> void: turn(-1))
	_where = UiStyle.label("", UiStyle.SMALL, UiStyle.MUTED, 500)
	_where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_where)
	_on = foot_button("On", func() -> void: turn(1))
	for b in [_back, _on]:
		(b as Button).custom_minimum_size.x = 84.0
	page = clampi(page, 0, maxi(0, books.page_count(book_key) - 1))
	_show()


## Close the book (the button, the backdrop, Esc, or the director when we stand up): reported at once, not when the
## sheet has faded, so reading ends the moment the book shuts.
func close() -> void:
	if not _closed and on_close.is_valid():
		on_close.call(page, books.is_last(book_key, page))
	super()


## Turn `by` pages (-1 back, 1 on). At the last page, "On" starts the book again from the beginning.
func turn(by: int) -> void:
	var n := books.page_count(book_key)
	if n == 0:
		return
	if by > 0 and books.is_last(book_key, page):
		page = 0
	else:
		page = clampi(page + by, 0, n - 1)
	_show()
	if on_page.is_valid():
		on_page.call(page)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		turn(1)
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		turn(-1)
	else:
		super(event)


func _show() -> void:
	var n := books.page_count(book_key)
	_text.text = books.page(book_key, page)
	var last := books.is_last(book_key, page)
	_where.text = ("page %d of %d" % [page + 1, n]) + ("  ·  the end" if last else "")
	_back.disabled = page <= 0
	_on.text = "Again" if last else "On"
