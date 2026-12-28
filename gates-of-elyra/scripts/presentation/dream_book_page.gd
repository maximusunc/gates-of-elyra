class_name DreamBookPage
extends RefCounted
## THE DREAM-BOOK (Dozewood, issue #189): a page of the journal (JournalPanel's "Dream-book" tab), the flowers you
## have pressed. The twelve moon-flowers as a grid (a pressed one drawn, the rest a faint outline and a "?"), the Night
## Garden's flowers in their own row, the dreams shared with someone ("together:<name>" pages, and "hollow:moon" once
## the Moon-Hollow has been found: Shared Dreams), and the quiet thread of odd nights (`lines`: one of twelve for each odd night
## you noticed, from the server; Odd Nights).
##
## The book comes from the server with the journal (`dream_book: { pages: ["moon:<key>" | "garden:<kind>"], lines }`);
## the names and pictures are `data/dream_book.json` (written by tools/gen_dozewood_world.py) and
## `assets/sprites/dream_book.png` (its own file, so it ships with the game, not with Dozewood's world pack).

const DATA := "res://data/dream_book.json"
const SCALE := 2.0

static var _data: Dictionary = {}
static var _atlas: Texture2D = null


## The book's names and words (cached).
static func data() -> Dictionary:
	if _data.is_empty():
		_data = WorldData.load_json(DATA)
	return _data


## Which flowers `book` holds: { moon: { key: true }, garden: { kind: true } }.
static func pressed(book: Dictionary) -> Dictionary:
	var moon := {}
	var garden := {}
	var together: Array = []
	var hollow := false
	for p in book.get("pages", []):
		var s := String(p)
		if s.begins_with("moon:"):
			moon[s.substr(5)] = true
		elif s.begins_with("garden:"):
			garden[s.substr(7)] = true
		elif s.begins_with("together:") and s.length() > 9:
			together.append(s.substr(9))   # SHARED DREAMS: a dream shared with someone (by name), oldest first
		elif s == "hollow:moon":
			hollow = true
	return { "moon": moon, "garden": garden, "together": together, "hollow": hollow }


## The page, built: a VBox ready to sit in the journal's scroll.
static func build(book: Dictionary) -> VBoxContainer:
	var d := data()
	var words: Dictionary = d.get("words", {})
	var got := pressed(book)
	var page := VBoxContainer.new()
	page.name = "DreamBook"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 6)
	page.add_child(_note(String(words.get("intro", "")), UiStyle.MUTED))

	var moon: Array = d.get("moon", [])
	var held := 0
	for m in moon:
		if (got["moon"] as Dictionary).has(String(m["key"])):
			held += 1
	page.add_child(_section("%s  %d / %d" % [String(words.get("moon", "Moon-flowers")), held, moon.size()]))
	page.add_child(_grid(moon, got["moon"], 0, 4, "MoonGrid"))
	if held == moon.size() and held > 0:
		page.add_child(_note(String(words.get("complete", "")), UiStyle.GEM_GOLD))

	var garden: Array = d.get("garden", [])
	page.add_child(_section(String(words.get("garden", "From the Night Garden"))))
	page.add_child(_grid(garden, got["garden"], 2, 5, "GardenGrid"))

	# SHARED DREAMS (issue #188): the dreams dreamed with someone, and the glade they were of.
	var together: Array = got["together"]
	if not together.is_empty() or bool(got["hollow"]):
		page.add_child(_section(String(words.get("together", "Dreamed together"))))
		var fmt := String(words.get("together_line", "Dreamed together with %s."))
		for who in together:
			page.add_child(_note(fmt % String(who) if fmt.contains("%s") else fmt, UiStyle.INK_SOFT))
		if bool(got["hollow"]):
			page.add_child(_note(String(words.get("hollow", "")), UiStyle.GEM_GOLD))

	# THE QUIET THREAD (Odd Nights, issue #190): one line for each odd night you were there for, twelve in all, in order;
	# the twelfth (the answer) in gold.
	var lines: Array = book.get("lines", [])
	if not lines.is_empty():
		var of := int(d.get("thread_lines", 12))
		page.add_child(_section("%s  %d / %d" % [String(words.get("thread", "Odd nights")), lines.size(), of]))
		if words.has("thread_intro"):
			page.add_child(_note(String(words["thread_intro"]), UiStyle.MUTED))
		for i in lines.size():
			var last := i == of - 1
			page.add_child(_note("“%s”" % String(lines[i]), UiStyle.GEM_GOLD if last else UiStyle.INK_SOFT))
	return page


## A grid of flowers from atlas row `row` (pressed) or `row + 1` (the faint outline).
static func _grid(list: Array, have: Dictionary, row: int, columns: int, name: String) -> GridContainer:
	var g := GridContainer.new()
	g.name = name
	g.columns = columns
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	var cell := _cell_size()
	for i in list.size():
		var key := String(list[i].get("key", ""))
		var on := have.has(key)
		var box := VBoxContainer.new()
		box.name = ("Pressed_" if on else "Unpressed_") + key
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 0)
		var pic := TextureRect.new()
		var at := AtlasTexture.new()
		at.atlas = _atlas_tex()
		at.region = Rect2(Vector2(i * cell.x, (row + (0 if on else 1)) * cell.y), cell)
		pic.texture = at
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.custom_minimum_size = cell * SCALE
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(pic)
		var l := UiStyle.label(String(list[i].get("name", key)) if on else "?", UiStyle.SMALL, UiStyle.INK_SOFT if on else UiStyle.MUTED_2, 600)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
		g.add_child(box)
	return g


static func _cell_size() -> Vector2:
	var c: Array = data().get("cell", [18, 26])
	return Vector2(float(c[0]), float(c[1]))


static func _atlas_tex() -> Texture2D:
	if _atlas == null:
		var path := String(data().get("atlas", ""))
		if path != "" and ResourceLoader.exists(path):
			_atlas = load(path)
	return _atlas


static func _note(text: String, color: Color) -> Label:
	var l := UiStyle.label(text, UiStyle.BODY, color, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _section(text: String) -> Label:
	return UiStyle.pixel_label(text.to_upper(), 8, UiStyle.LABEL, 1)
