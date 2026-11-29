class_name TestNookActivities
## Tests for the pure halves of Your Nook's activities (Dozewood, "Nook activities, as built"): NookActivities (the
## spec's list, which seats allow what, the relayed string and the server's rule for it) and NookBooks (the storybooks
## and their bookmarks). Also checks the real data: data/nook_books.json and the Dozewood spec.

const BOOKS := {
	"books": [
		{ "key": "a", "title": "Book A", "color": [0.2, 0.4, 0.6], "emblem": "moon", "pages": ["one", "two", "three"] },
		{ "key": "a", "title": "A again", "pages": ["dup"] },
		{ "key": "b", "pages": ["only", "", 7] },
		{ "key": "empty", "pages": [] },
		"junk",
		{ "title": "no key", "pages": ["x"] },
	],
}

const ACTS := {
	"kinds": [
		{ "key": "read", "name": "Read", "blurb": "A story", "seats": ["cushion", "bench", "hammock"] },
		{ "key": "knit", "name": "Knit", "seats": ["cushion", "bench", "sofa"] },
		{ "key": "dance" },
		{ "key": "read" },
		{ "key": "watch" },
	],
	"lines": { "read": "You open %s." },
}


static func run_all() -> int:
	var fails := 0
	print("TestNookActivities")
	fails += _test_books()
	fails += _test_bookmarks()
	fails += _test_activities()
	fails += _test_relayed()
	fails += _test_real_data()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_books() -> int:
	var f := 0
	var b := NookBooks.from_dict(BOOKS)
	f += _ok(b.size() == 2, "two good books (a duplicate key, an empty book and junk are skipped)")
	f += _ok(b.book("a")["title"] == "Book A" and b.page_count("a") == 3, "a book's title and pages")
	f += _ok(b.page_count("b") == 1 and b.book("b")["title"] == "b", "blank and non-text pages are dropped; a title defaults to the key")
	f += _ok((b.book("a")["color"] as Color).is_equal_approx(Color(0.2, 0.4, 0.6)) and b.book("a")["emblem"] == "moon", "its colour and emblem")
	f += _ok(b.page("a", 1) == "two" and b.page("a", 9) == "three" and b.page("a", -2) == "one", "a page (clamped into the book)")
	f += _ok(b.page("nope", 0) == "" and b.page_count("nope") == 0 and not b.has("nope"), "a book not on the shelf")
	f += _ok(b.is_last("a", 2) and not b.is_last("a", 1), "the last page")
	return f


static func _test_bookmarks() -> int:
	var f := 0
	var b := NookBooks.from_dict(BOOKS)
	f += _ok(b.resume_page({}, "a") == 0, "a book never opened opens at the start")
	var m := b.mark({}, "a", 1)
	f += _ok(m == { "a": 1 } and b.resume_page(m, "a") == 1, "marked at page 2, it opens there")
	var m2 := b.mark(m, "b", 5)
	f += _ok(m2 == { "a": 1, "b": 0 } and m == { "a": 1 }, "another book's mark, clamped; the old map untouched")
	f += _ok(b.mark({ "gone": 3, "a": 9, "b": "x" }, "", 0) == { "a": 2 }, "marks for books no longer on the shelf (or junk) are dropped, the rest clamped")
	f += _ok(b.resume_page({ "a": 40 }, "a") == 2 and b.resume_page({ "a": "x" }, "a") == 0, "a stored mark past the end, or junk, still opens the book")
	f += _ok(b.progress_label({}, "a") == "" and b.progress_label({ "a": 1 }, "a") == "page 2 of 3" \
		and b.progress_label({ "a": 2 }, "a") == "read to the end", "where you are, in words")
	return f


static func _test_activities() -> int:
	var f := 0
	var a := NookActivities.from_spec(ACTS)
	f += _ok(a.size() == 3 and a.has("read") and a.has("knit") and a.has("watch") and not a.has("dance"), "known kinds only, once each")
	f += _ok(a.kinds()[0]["name"] == "Read" and a.kinds()[0]["blurb"] == "A story", "a name and a line")
	f += _ok(a.kinds()[1]["seats"] == ["cushion", "bench"], "unknown seat kinds are dropped")
	f += _ok(a.kinds()[2]["seats"] == NookRules.SEAT_KINDS, "no seats listed: every nook seat")
	var on_hammock := a.offered("hammock").map(func(k: Dictionary) -> String: return k["key"])
	f += _ok(on_hammock == ["read", "watch"], "in the hammock: read and watch, not knit (%s)" % [on_hammock])
	f += _ok(a.offered("cushion").size() == 3 and a.offered("throne").is_empty(), "on the cushion: all; on something else: none")
	f += _ok(a.line("read") == "You open %s." and a.line("nope") == "", "its lines")
	f += _ok(NookActivities.from_spec({}).size() == 0, "no block: nothing to do")
	var ours := { "hammock": 30, "bench": 31, "cushion": 32 }
	f += _ok(NookActivities.settled_on(ours, 32) == "cushion" and NookActivities.settled_on(ours, 30) == "hammock", "which of our nook's seats we sit on")
	f += _ok(NookActivities.settled_on(ours, 5) == "" and NookActivities.settled_on(ours, -1) == "" and NookActivities.settled_on({}, 3) == "", "someone else's seat, or none: not settled")
	return f


static func _test_relayed() -> int:
	var f := 0
	f += _ok(NookActivities.encode("read", ["lamp_round"]) == "read:lamp_round" and NookActivities.encode("watch") == "watch", "encode")
	f += _ok(NookActivities.encode("knit", ["scarf", "", "lilac"]) == "knit:scarf:lilac", "encode skips empty parts")
	var d := NookActivities.decode("knit:scarf:lilac")
	f += _ok(d["kind"] == "knit" and d["parts"] == ["scarf", "lilac"], "decode")
	for good in ["read", "read:lamp_round", "knit:scarf:lilac", "whittle:fox", "watch"]:
		f += _ok(NookActivities.valid(good), "valid: %s" % good)
	for bad in ["", "dance", "read:", "read:a:b:c", "read:Lamp", "read:<b>", "read:" + "a".repeat(17),
			"whittle:" + "a".repeat(16) + ":" + "b".repeat(16)]:
		f += _ok(not NookActivities.valid(bad) and NookActivities.decode(bad).is_empty(), "not valid: %s" % bad)
	return f


static func _test_real_data() -> int:
	var f := 0
	var b := NookBooks.load_default()
	f += _ok(b.size() == 6, "six storybooks (%d)" % b.size())
	var ok_len := true
	var emblems := true
	for bk in b.books():
		var n: int = (bk["pages"] as Array).size()
		ok_len = ok_len and n >= 4 and n <= 8
		emblems = emblems and String(bk["emblem"]) in ["boulder", "lamp", "flame", "arch", "nightcap", "moon"]
	f += _ok(ok_len, "each four to eight pages")
	f += _ok(emblems, "each with an emblem the cover can draw")
	var spec := WorldData.load_json("res://tests/world_fixtures/dozewood.json")
	var cfg: Dictionary = (((spec.get("hangout", {}) as Dictionary).get("nooks", {}) as Dictionary).get("activities", {}))
	var a := NookActivities.from_spec(cfg)
	f += _ok(a.has("read") and a.offered("hammock").size() >= 1, "Dozewood's nooks offer reading, even in the hammock")
	f += _ok(a.line("read").contains("%s") and a.line("settle_hint") != "", "with its words")
	return f
