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
## KNITTING: what can be made (pieces, colours, labels), what's half-made (key -> ms done), and who to tell when a
## piece is chosen (its key: "knit:<piece>:<colour>").
var acts: NookActivities = null
var wip: Dictionary = {}
var on_make: Callable

## WHITTLING: the animal our companion is wearing right now (it can be carved, as well as the spec's other subjects).
var species := ""

var _piece := ""
var _yarn := ""
var _subject := ""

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
		b.text = { "read": "Read", "knit": "Knit", "whittle": "Whittle" }.get(key, "Start")


func _choose(key: String) -> void:
	if key == "read":
		_show_shelf()
		return
	if key == "knit" and acts != null and acts.can_make("knit"):
		_show_knit()
		return
	if key == "whittle" and acts != null and acts.can_make("whittle"):
		_show_whittle()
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


## KNITTING: what to knit (the pieces), in which yarn (the colours), how far along it is if it's on your needles
## already, and "Start knitting" / "Carry on". Whatever is furthest along is chosen to begin with.
func _show_knit() -> void:
	_clear()
	_heading.text = "Knitting"
	if _piece == "":
		_pick_default_knit()
	section("What", _list)
	var prow := HFlowContainer.new()
	prow.add_theme_constant_override("h_separation", 4)
	prow.add_theme_constant_override("v_separation", 4)
	for p in acts.pieces("knit"):
		var pk := String(p["key"])
		prow.add_child(CozySheet.pill(String(p["name"]), func() -> void: _pick(pk, _yarn), pk == _piece, 9))
	_list.add_child(prow)
	section("Yarn", _list)
	var crow := HFlowContainer.new()
	crow.add_theme_constant_override("h_separation", 4)
	crow.add_theme_constant_override("v_separation", 4)
	for c in acts.colors():
		var ck := String(c["key"])
		var b := CozySheet.pill(String(c["name"]).left(1).to_upper() + String(c["name"]).substr(1), func() -> void: _pick(_piece, ck), ck == _yarn, 9)
		var dot := ColorRect.new()
		dot.color = c["color"]
		dot.custom_minimum_size = Vector2(7, 7)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.position = Vector2(6, 9)
		b.add_child(dot)
		b.text = "   " + b.text
		crow.add_child(b)
	_list.add_child(crow)
	var key := NookActivities.knit_key(_piece, _yarn)
	var done := float(wip.get(key, -1.0))
	var need := acts.seconds("knit") * 1000.0
	if done >= 0.0:
		_note.text = "On your needles already: %s. Carry on where you left off." % _how_far(done / need)
	else:
		var l := acts.label(key)
		_note.text = "%s. About %s of knitting; stop whenever you like, it keeps." % [
			(l.left(1).to_upper() + l.substr(1)) if l != "" else "", _minutes(need / 1000.0)]
	var go := HBoxContainer.new()
	go.alignment = BoxContainer.ALIGNMENT_CENTER
	go.add_theme_constant_override("separation", 6)
	if offered.size() > 1:
		go.add_child(CozySheet.pill("Something else", _show_choices, false, 8))
	var start := CozySheet.pill("Carry on" if done >= 0.0 else "Start knitting", func() -> void: _make(key), false, 9)
	start.name = "StartKnit"
	go.add_child(start)
	_list.add_child(go)


## WHITTLING: what to carve: your companion as it is right now, the spec's other subjects (an owl, a toadstool, the
## Sleepwalker), and anything you've a carving of on the go already; then "Start whittling" / "Carry on".
func _show_whittle() -> void:
	_clear()
	_heading.text = "Whittling"
	var choices := whittle_choices()
	if _subject == "" or not choices.any(func(c: Dictionary) -> bool: return c["key"] == _subject):
		_subject = _default_subject(choices)
	section("What to carve", _list)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	for c in choices:
		var ck := String(c["key"])
		row.add_child(CozySheet.pill(String(c["pill"]), func() -> void:
			_subject = ck
			_show_whittle(), ck == _subject, 9))
	_list.add_child(row)
	var key := NookActivities.carve_key(_subject)
	var done := float(wip.get(key, -1.0))
	var need := acts.seconds("whittle") * 1000.0
	var l := acts.label(key)
	if done >= 0.0:
		_note.text = "Begun already: %s, %s. Carry on where the knife left off." % [l, _how_far(done / need)]
	else:
		_note.text = "%s. About %s of whittling; stop whenever you like, it keeps." % [
			(l.left(1).to_upper() + l.substr(1)) if l != "" else "", _minutes(need / 1000.0)]
	var go := HBoxContainer.new()
	go.alignment = BoxContainer.ALIGNMENT_CENTER
	go.add_theme_constant_override("separation", 6)
	if offered.size() > 1:
		go.add_child(CozySheet.pill("Something else", _show_choices, false, 8))
	var start := CozySheet.pill("Carry on" if done >= 0.0 else "Start whittling", func() -> void: _make(key), false, 9)
	start.name = "StartWhittle"
	go.add_child(start)
	_list.add_child(go)


## What can be carved from here: [{ key, pill }]: our companion's animal ("Your companion (fox)") first, then the other
## subjects, then any other carving on the go.
func whittle_choices() -> Array:
	var out: Array = []
	var cs := acts.companion_subject(species)
	if not cs.is_empty():
		out.append({ "key": String(cs["key"]), "pill": "Your companion (%s)" % String(cs["name"]).to_lower() })
	for s in acts.subjects():
		if not bool(s.get("companion", false)):
			out.append({ "key": String(s["key"]), "pill": String(s["name"]) })
	for k in wip:
		var d := NookActivities.decode(String(k))
		if String(d.get("kind", "")) == "whittle" and acts.makes(String(k)):
			var sk := String(d["parts"][0])
			if not out.any(func(c: Dictionary) -> bool: return c["key"] == sk):
				out.append({ "key": sk, "pill": acts.short_label(String(k)) })
	return out


func _default_subject(choices: Array) -> String:
	var best := ""
	var best_ms := -1.0
	for c in choices:
		var ms := float(wip.get(NookActivities.carve_key(String(c["key"])), -1.0))
		if ms > best_ms:
			best = String(c["key"])
			best_ms = ms
	return best if best_ms >= 0.0 else (String(choices[0]["key"]) if not choices.is_empty() else "")


func _pick_default_knit() -> void:
	var best := ""
	var best_ms := -1.0
	for k in wip:
		if String(k).begins_with("knit:") and acts.makes(String(k)) and float(wip[k]) > best_ms:
			best = String(k)
			best_ms = float(wip[k])
	if best != "":
		var parts: Array = NookActivities.decode(best)["parts"]
		_piece = String(parts[0])
		_yarn = String(parts[1])
		return
	_piece = String(acts.pieces("knit")[0]["key"])
	_yarn = String(acts.colors()[0]["key"])


func _pick(piece: String, yarn: String) -> void:
	_piece = piece
	_yarn = yarn
	_show_knit()


func _make(key: String) -> void:
	if on_make.is_valid():
		on_make.call(key)
	close()


func _find_color(key: String) -> Dictionary:
	for c in acts.colors():
		if String(c["key"]) == key:
			return c
	return {}


static func _how_far(f: float) -> String:
	if f < 0.25:
		return "just begun"
	if f < 0.5:
		return "about a third done"
	if f < 0.75:
		return "about half done"
	return "nearly finished"


static func _minutes(s: float) -> String:
	var m := int(round(s / 60.0))
	return "a minute" if m <= 1 else "%d minutes" % m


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
