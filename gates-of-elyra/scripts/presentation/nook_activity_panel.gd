class_name NookActivityPanel
extends CozySheet
## YOUR NOOK: "Settle in" (Dozewood, "Nook activities, as built"). Sitting in your own nook, Use opens this: what would
## you like to do? One row per activity the seat allows (NookActivities.offered), each a name, a short line and a
## button. "Read" turns the sheet into the little SHELF of storybooks (a small drawn cover each, and where you are in
## it); choosing one hands over to NookReadingPanel (NookActivityDirector). Nothing here is sent anywhere.

## The activities on offer here ([{ key, name, blurb }]) and the books (for the shelf).
var offered: Array = []
var books: NookBooks
## Where you are in each book ({ key: page }).
var marks: Dictionary = {}
## Called with an activity's key when it's chosen ("read" isn't: it opens the shelf).
var on_choose: Callable
## Called with a book's key when one is taken off the shelf.
var on_book: Callable
## Open straight onto the shelf.
var start_on_shelf := false

var _list: VBoxContainer
var _heading: Label
var _note: Label


func _build() -> void:
	width = 330.0
	eyebrow("Your nook")
	_heading = heading("Settle in")
	_note = note("")
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	body.add_child(_list)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(CozySheet.pill("Not now", close, false, 9))
	body.add_child(foot)
	if start_on_shelf:
		_show_shelf()
	else:
		_show_choices()


func _clear() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()


func _show_choices() -> void:
	_clear()
	_heading.text = "Settle in"
	_note.text = "Stay a while. Your companion will curl up beside you."
	for k in offered:
		var key := String(k["key"])
		var b := CozySheet.pill(String(k["name"]), func() -> void: _choose(key), false, 9)
		b.custom_minimum_size.x = 92
		row(String(k["name"]), [b], _list, String(k.get("blurb", "")))
		b.text = "Read" if key == "read" else "Start"


func _choose(key: String) -> void:
	if key == "read":
		_show_shelf()
		return
	if on_choose.is_valid():
		on_choose.call(key)
	close()


## The shelf: every book, a cover and a title each, two to a row; where you are in it, if you've opened it.
func _show_shelf() -> void:
	_clear()
	_heading.text = "The little shelf"
	_note.text = "Stories about the wood. You'll keep your place in each."
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	_list.add_child(grid)
	for bk in books.books():
		grid.add_child(_book_button(bk))
	if offered.size() > 1:
		var back := HBoxContainer.new()
		back.alignment = BoxContainer.ALIGNMENT_CENTER
		back.add_child(CozySheet.pill("Something else", _show_choices, false, 8))
		_list.add_child(back)


func _book_button(bk: Dictionary) -> Button:
	var key := String(bk["key"])
	var b := Button.new()
	UiStyle.pill_button(b, 9, 600, 8, 4.0, 3.0)
	b.custom_minimum_size = Vector2(150, 42)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: _take(key))
	b.name = "Book_" + key
	var row_box := HBoxContainer.new()
	row_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row_box.offset_left = 5
	row_box.offset_right = -4
	row_box.add_theme_constant_override("separation", 6)
	row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row_box)
	var cover := NookBookCover.make(bk, Vector2(24, 32))
	cover.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_box.add_child(cover)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UiStyle.label(String(bk["title"]), 8, UiStyle.INK_STRONG, 700)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(t)
	var where := books.progress_label(marks, key)
	if where != "":
		var w := UiStyle.label(where, 7, UiStyle.MUTED, 500)
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(w)
	row_box.add_child(words)
	return b


func _take(key: String) -> void:
	if on_book.is_valid():
		on_book.call(key)
	close()
