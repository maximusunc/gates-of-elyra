class_name NookBooks
extends RefCounted
## YOUR NOOK's storybooks (Dozewood, docs/dozewood-replay-design.md, "Nook activities, as built"): the pure half of
## reading. Six short books, the stories behind the wood's things, live in data/nook_books.json ({ books: [{ key,
## title, color, emblem, pages: [text] }] }). This reads them (skipping anything malformed) and keeps the BOOKMARKS: a
## plain { book key: page index } map (kept on the device, in user://settings.json, by NookActivityDirector). No node
## references.

const PATH := "res://data/nook_books.json"
const MAX_BOOKS := 24
const MAX_PAGES := 24

var _books: Array = []          # [{ key, title, color: Color, emblem, pages: [String] }]
var _by_key: Dictionary = {}


## The books from a parsed data file (see the header).
static func from_dict(d: Dictionary) -> NookBooks:
	var out := NookBooks.new()
	for b in d.get("books", []):
		if out._books.size() >= MAX_BOOKS:
			break
		if not (b is Dictionary):
			continue
		var key := String((b as Dictionary).get("key", ""))
		var pages: Array = []
		for p in (b as Dictionary).get("pages", []):
			if p is String and String(p).strip_edges() != "" and pages.size() < MAX_PAGES:
				pages.append(String(p))
		if key == "" or out._by_key.has(key) or pages.is_empty():
			continue
		var c: Variant = b.get("color", [])
		var color := Color(0.5, 0.5, 0.6)
		if c is Array and (c as Array).size() >= 3:
			color = Color(float(c[0]), float(c[1]), float(c[2]))
		var book := { "key": key, "title": String(b.get("title", key)), "color": color,
			"emblem": String(b.get("emblem", "")), "pages": pages }
		out._books.append(book)
		out._by_key[key] = book
	return out


## The books from data/nook_books.json.
static func load_default() -> NookBooks:
	return from_dict(WorldData.load_json(PATH))


func size() -> int:
	return _books.size()


## Every book, in order: [{ key, title, color, emblem, pages }].
func books() -> Array:
	return _books


## One book by key, or {}.
func book(key: String) -> Dictionary:
	return _by_key.get(key, {})


func has(key: String) -> bool:
	return _by_key.has(key)


func page_count(key: String) -> int:
	return (book(key).get("pages", []) as Array).size()


## Page `i` of book `key` (clamped into the book), or "".
func page(key: String, i: int) -> String:
	var pages: Array = book(key).get("pages", [])
	if pages.is_empty():
		return ""
	return String(pages[clampi(i, 0, pages.size() - 1)])


# ── bookmarks ──

## Where to open book `key` from `marks` (its last page read, clamped into the book; 0 for one never opened).
func resume_page(marks: Dictionary, key: String) -> int:
	var n := page_count(key)
	if n == 0:
		return 0
	var v: Variant = marks.get(key, 0)
	var at := int(v) if (v is int or v is float) else 0
	return clampi(at, 0, n - 1)


## `marks` with book `key` at page `i` (clamped): a new map (the old one isn't touched). A book that isn't on the
## shelf is left out, and so are marks for books no longer there (the map never grows past the shelf).
func mark(marks: Dictionary, key: String, i: int) -> Dictionary:
	var out := {}
	for k in marks:
		if has(String(k)) and (marks[k] is int or marks[k] is float):
			out[String(k)] = clampi(int(marks[k]), 0, page_count(String(k)) - 1)
	if has(key):
		out[key] = clampi(i, 0, page_count(key) - 1)
	return out


## Whether page `i` is the last of book `key`.
func is_last(key: String, i: int) -> bool:
	return i >= page_count(key) - 1


## "page 3 of 6" for where `marks` says you are in book `key`, or "" for one you haven't opened.
func progress_label(marks: Dictionary, key: String) -> String:
	if not marks.has(key):
		return ""
	var at := resume_page(marks, key)
	if is_last(key, at):
		return "read to the end"
	return "page %d of %d" % [at + 1, page_count(key)]
