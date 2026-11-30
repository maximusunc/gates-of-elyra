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
	fails += _test_making()
	fails += _test_show()
	fails += _test_whittle()
	fails += _test_watch()
	fails += _test_watch_ease()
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


const MAKE := {
	"kinds": [{ "key": "knit" }],
	"knit": {
		"seconds": 120,
		"pieces": [{ "key": "scarf", "name": "Scarf", "label": "a %s scarf" }, { "key": "throw", "name": "Little throw", "label": "a little %s throw" },
			{ "key": "Bad Key" }, { "key": "scarf" }],
		"colors": [{ "key": "moss", "name": "moss", "rgb": [0.2, 0.5, 0.3] }, { "key": "clay", "name": "clay", "rgb": [0.6, 0.2, 0.2] }],
	},
	"show": { "spots": 2, "at": [[-30, 10], [30, 10], [0, 14]] },
}


static func _test_making() -> int:
	var f := 0
	var a := NookActivities.from_spec(MAKE)
	f += _ok(a.can_make("knit") and not a.can_make("whittle"), "knitting can be done here")
	f += _ok(a.seconds("knit") == 120.0, "a piece takes its seconds")
	f += _ok(a.pieces("knit").size() == 2 and a.colors().size() == 2, "the pieces and the yarns (a bad key and a repeat dropped)")
	var k := NookActivities.knit_key("scarf", "moss")
	f += _ok(k == "knit:scarf:moss" and NookActivities.valid(k), "a piece's key is a relayable activity")
	f += _ok(a.makes(k) and a.makes("knit:throw:clay") and not a.makes("knit:scarf:gold") and not a.makes("knit:hat:moss") \
		and not a.makes("read:moss"), "which pieces can be made")
	f += _ok(a.label(k) == "a moss scarf" and a.label("knit:throw:clay") == "a little clay throw", "in words")
	f += _ok(a.short_label(k) == "Moss scarf" and a.short_label("knit:throw:clay") == "Little clay throw", "short, for a pill")
	f += _ok(a.tint(k).is_equal_approx(Color(0.2, 0.5, 0.3)) and a.tint("knit:x:y") == Color.WHITE, "its yarn's colour")
	f += _ok(NookActivities.frame_of(k) == "scarf" and NookActivities.frame_of("read:a") == "", "the frame it stands as")
	f += _ok(is_equal_approx(NookActivities.fraction(30000.0, 120000.0, 30.0), 0.5), "done plus the running stretch")
	f += _ok(NookActivities.fraction(110000.0, 120000.0, 60.0) == 1.0 and NookActivities.fraction(0.0, 0.0, 9.0) == 0.0, "never past the end")
	f += _ok(NookActivities.from_spec({ "kinds": [{ "key": "read" }], "knit": MAKE["knit"] }).can_make("knit") == false, "no knitting unless it's an activity")
	return f


static func _test_whittle() -> int:
	var f := 0
	var a := NookActivities.from_spec({ "kinds": [{ "key": "whittle" }], "whittle": { "seconds": 90, "subjects": [
		{ "key": "fox", "name": "Fox", "label": "a little carved fox", "companion": true },
		{ "key": "owl", "name": "Owl", "label": "a little carved owl" },
		{ "key": "sleepwalker", "name": "The Sleepwalker", "label": "a little carved Sleepwalker" }] } })
	f += _ok(a.can_make("whittle") and a.seconds("whittle") == 90.0 and a.subjects().size() == 3, "whittling: its subjects and time")
	f += _ok(NookActivities.carve_key("fox") == "whittle:fox" and a.makes("whittle:fox") and not a.makes("whittle:dragon") \
		and not a.makes("whittle:fox:red"), "a carving's key")
	f += _ok(a.companion_subject("fox")["key"] == "fox" and a.companion_subject("owl").is_empty() \
		and a.companion_subject("lumejelly").is_empty(), "the companion's animal, if it's one that can be carved")
	f += _ok(a.label("whittle:owl") == "a little carved owl" and a.short_label("whittle:owl") == "Carved owl" \
		and a.short_label("whittle:sleepwalker") == "Carved sleepwalker", "in words")
	f += _ok(NookActivities.frame_of("whittle:fox") == "carve_fox" and a.tint("whittle:fox") == Color.WHITE, "drawn as it is, from its own frame")
	return f


static func _test_watch() -> int:
	var f := 0
	var w := NookWatch.from_spec({ "ease_in": 2.0, "ease_out": 1.0, "eye": 10, "pitch_from": -20, "pitch_to": -80, "lens": 150, "sky_from": 0.5 })
	f += _ok(not w.active() and w.level() == 0.0 and w.sky_alpha() == 0.0, "not watching: the ordinary view")
	w.step(true, 1.0)
	f += _ok(w.active() and is_equal_approx(w.level(), 0.5) and is_equal_approx(w.pitch_deg(), -50.0), "halfway: half tilted up (%.1f deg)" % w.pitch_deg())
	f += _ok(w.full() and is_equal_approx(w.sky_alpha(), 1.0), "the sky has covered the ordinary view by then")
	w.step(true, 10.0)
	var cam := w.camera(Vector2(100, 200), 0.3)
	f += _ok(w.level() == 1.0 and is_equal_approx(rad_to_deg(cam.pitch), -80.0) and cam.height == 10.0 and cam.focal() == 150.0, "all the way: from your eyes, nearly straight up")
	f += _ok(cam.center == Vector2(100, 200) and cam.back == 0.0 and cam.yaw == 0.3, "from where you lie")
	# trees round you: picked nearest first, and drawn leaning in over you
	var trees := [{ "at": Vector2(160, 200), "h": 70.0, "r": 26.0, "w": 9.0 }, { "at": Vector2(900, 900) },
		{ "at": Vector2(100, 120), "h": 110.0, "r": 60.0, "w": 30.0 }, "junk"]
	var picked := w.pick_trees(Vector2(100, 200), trees)
	f += _ok(picked.size() == 2 and picked[0]["at"] == Vector2(160, 200), "the near trees, nearest first (%d)" % picked.size())
	var sil := NookWatch.silhouette(cam, picked[0])
	var to: Vector2 = sil["to"]
	var from: Vector2 = sil["from"]
	f += _ok(not sil.is_empty() and from.length() > to.length() and (sil["crown"] as Vector2).length() < from.length(), "a trunk comes in from the edge and leans in to its crown")
	f += _ok(float(sil["w_from"]) > float(sil["w_to"]) and float(sil["r"]) > 0.0, "nearer is wider")
	var big := NookWatch.silhouette(cam, picked[1])
	f += _ok(float(big["r"]) > float(sil["r"]), "a great crown looms larger")
	var behind := w.camera(Vector2(100, 200), 0.0)
	behind.pitch = deg_to_rad(-10.0)
	f += _ok(NookWatch.silhouette(behind, { "at": Vector2(100, 400), "h": 20.0, "r": 5.0 }).is_empty(), "a tree behind the eye isn't drawn")
	w.step(false, 0.5)
	f += _ok(w.level() < 1.0 and w.active(), "stopping: on its way back")
	w.step(false, 5.0)
	f += _ok(not w.active() and w.level() == 0.0 and w.sky_alpha() == 0.0, "back again")
	w.step(true, 1.0)
	w.reset()
	f += _ok(not w.active(), "reset: straight back")
	var d := NookWatch.from_spec({ "pitch_to": 30.0, "lens": -2.0, "ease_in": -1, "max_trees": 1000 })
	f += _ok(d.pitch_to == 0.0 and d.lens >= 10.0 and d.ease_in > 0.0 and d.max_trees == 64, "silly numbers are kept sensible")
	return f


## Watching the night, frame by frame through the whole ease up and back down (the owner, 2026-11-30: "the trees spin
## fast when moving into and out of the FPV", and "some of the tree tops don't connect to their trunks"). Every tree
## drawn on the screen moves only a little from one sixtieth of a second to the next, its trunk turns only a little,
## it fades in and out rather than popping, its clumps are laid out the same at every tilt, and its trunk runs up into
## its own crown with some of it showing.
static func _test_watch_ease() -> int:
	var f := 0
	var w := NookWatch.from_spec({ "ease_in": 3.0, "ease_out": 2.4, "eye": 11, "pitch_from": -24, "pitch_to": -84, "lens": 118, "reach": 320 })
	var half := Vector2(320, 180)
	var at := Vector2(500, 500)
	var trees: Array = []
	for i in 40:   # a wood round the hammock, every way and every distance
		trees.append({ "at": at + Vector2.from_angle(float(i) * 2.399) * (30.0 + float((i * 53) % 290)), "h": 118.0, "r": 34.0, "w": 9.0 })
	trees.append({ "at": at + Vector2(30, -40), "h": 150.0, "r": 66.0, "w": 52.0 })    # a cottage's great crown
	trees.append({ "at": at + Vector2(-150, 90), "h": 190.0, "r": 70.0, "w": 24.0 })   # a landmark
	var picked := w.pick_trees(at, trees)
	var seeds := {}
	for t in picked:
		seeds[NookWatch.seed_of(t["at"])] = t
	var move := 0.0
	var turn := 0.0
	var grow := 0.0
	var fade := 0.0
	var detached := 0
	var drawn := 0
	var reseeded := 0
	for yi in 8:
		w.reset()
		var prev := {}
		for fr in 400:
			w.step(fr < 220, 1.0 / 60.0)
			var cam := w.camera(at, float(yi) * TAU / 8.0)
			var now := {}
			for s in w.silhouettes(cam, picked, half, 1.0 / 60.0):
				var sd: int = s["seed"]
				if not seeds.has(sd):
					reseeded += 1
					continue
				now[sd] = s
				var c: Vector2 = s["crown"]
				if absf(c.x) > half.x or absf(c.y) > half.y:
					continue
				drawn += 1
				if (s["to"] as Vector2) != c or NookWatch.trunk_showing(s, half) <= 0.0 and float(s["a"]) >= 1.0:
					detached += 1
				if prev.has(sd) and w.sky_alpha() > 0.05:
					var p: Dictionary = prev[sd]
					move = maxf(move, (c - (p["crown"] as Vector2)).length())
					grow = maxf(grow, absf(float(s["r"]) - float(p["r"])))
					fade = maxf(fade, absf(float(s["a"]) - float(p["a"])))
					turn = maxf(turn, absf(angle_difference(((s["from"] as Vector2) - c).angle(), ((p["from"] as Vector2) - (p["crown"] as Vector2)).angle())))
			for sd in prev:   # a tree that went: it had faded out first (or the sky had)
				if not now.has(sd) and w.sky_alpha() > 0.05 and absf((prev[sd]["crown"] as Vector2).x) < half.x and absf((prev[sd]["crown"] as Vector2).y) < half.y:
					fade = maxf(fade, float(prev[sd]["a"]))
			prev = now
	f += _ok(drawn > 1000, "trees lean in all through the look (%d drawn)" % drawn)
	f += _ok(move < 8.0, "a crown on the screen moves only a little from one frame to the next (at most %.1f px)" % move)
	f += _ok(grow < 3.0, "and swells only a little (%.2f px)" % grow)
	f += _ok(rad_to_deg(turn) < 1.0, "its trunk turns only a little: no spinning (%.2f deg)" % rad_to_deg(turn))
	f += _ok(fade <= 0.06, "trees fade in and out, never pop (%.3f a frame)" % fade)
	f += _ok(reseeded == 0, "each crown's clumps are laid out from where the tree stands, the same at every tilt")
	f += _ok(NookWatch.clumps(1234) == NookWatch.clumps(1234) and NookWatch.clumps(1234) != NookWatch.clumps(4321), "the same tree, the same clumps")
	f += _ok(detached == 0, "every trunk runs up into its own crown, some of it showing (%d floating)" % detached)
	# a crown right at the edge, its trunk running off the screen under it: not drawn (it would float)
	var edge := { "crown": Vector2(-300, -100), "r": 50.0, "from": Vector2(-3000, -500), "to": Vector2(-300, -100), "a": 1.0 }
	f += _ok(NookWatch.shown(edge, half) == 0.0 and NookWatch.trunk_showing(edge, half) == 0.0, "a crown whose trunk runs off the screen under it isn't drawn")
	var mid := { "crown": Vector2(0, -40), "r": 30.0, "from": Vector2(0, 600), "to": Vector2(0, -40), "a": 1.0 }
	f += _ok(is_equal_approx(NookWatch.trunk_showing(mid, half), 220.0 - 27.0) and NookWatch.shown(mid, half) == 1.0, "one with its trunk in view is")
	return f


static func _test_show() -> int:
	var f := 0
	var a := NookActivities.from_spec(MAKE)
	f += _ok(a.spots() == 2 and a.spot(1) == Vector2(30, 10) and a.spot(5) == Vector2.ZERO, "two spots on show (the third place left out)")
	var made := { "knit:scarf:moss": 2, "knit:throw:clay": 1, "knit:scarf:clay": 0 }
	f += _ok(a.check_show(made, ["knit:scarf:moss", "knit:throw:clay"]) == ["knit:scarf:moss", "knit:throw:clay"], "things made can go on show")
	f += _ok(a.check_show(made, ["knit:scarf:clay"]) == null and a.check_show(made, ["knit:scarf:moss", "knit:scarf:moss"]) == null \
		and a.check_show(made, ["knit:scarf:moss", "knit:throw:clay", "x"]) == null, "not what isn't made, twice, or too many")
	f += _ok(a.toggle_show([], "a") == ["a"] and a.toggle_show(["a"], "a") == [] and a.toggle_show(["a", "b"], "c") == ["a", "b"], "toggling, with room")
	var r := NookRules.from_spec({ "nooks": [{ "at": [0, 0] }], "slots": [] })
	r.restore([{ "nook": 0, "by": "u", "show": ["knit:scarf:moss", "junk junk", "knit:scarf:moss", 7] }])
	f += _ok(r.claim(0)["show"] == ["knit:scarf:moss"], "a claim's things on show, junk dropped")
	r.restore([{ "nook": 0, "by": "u" }])
	f += _ok(r.claim(0)["show"] == [], "none said: nothing on show")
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
	f += _ok(a.has("knit") and a.offered("hammock").filter(func(x: Dictionary) -> bool: return x["key"] == "knit").is_empty(), "knitting too, but not in the hammock")
	f += _ok(a.pieces("knit").size() == 4 and a.colors().size() == 5 and a.seconds("knit") >= 60.0, "four pieces in five yarns, a few minutes each")
	f += _ok(a.spots() == 3 and a.show_cfg().get("frames", {}).has("scarf"), "three spots on show, with the made-things atlas")
	var frames: Dictionary = a.show_cfg().get("frames", {})
	var all_drawn := true
	for p in a.pieces("knit"):
		all_drawn = all_drawn and frames.has(String(p["key"]))
	f += _ok(all_drawn and ResourceLoader.exists(String(a.show_cfg().get("atlas", ""))), "every piece has a frame in the atlas")
	var carved := true
	for sub in a.subjects():
		carved = carved and frames.has("carve_" + String(sub["key"]))
	f += _ok(a.has("whittle") and a.subjects().size() == 8 and carved, "eight things to whittle, each with a frame")
	var animals := true
	for sp in ["fox", "cat", "rabbit", "bird", "wolf"]:
		animals = animals and not a.companion_subject(sp).is_empty()
	f += _ok(animals and a.companion_subject("owl").is_empty(), "every animal the companion wears can be carved")
	var watch_kinds: Array = a.offered("hammock").map(func(x: Dictionary) -> String: return x["key"])
	var chair_kinds: Array = a.offered("cushion").map(func(x: Dictionary) -> String: return x["key"])
	f += _ok(a.has("watch") and watch_kinds.has("watch") and not chair_kinds.has("watch") and a.line("watch") != "", "watching the night, from the hammock only")
	f += _ok(NookWatch.from_spec(cfg.get("watch", {})).pitch_to < -60.0, "it looks up")
	# the progress bar's words while knitting or whittling (3 minutes of sitting for either)
	var need := a.seconds("knit") * 1000.0
	f += _ok(a.progress_words("knit:scarf:moss", 0.0, need) == "Moss scarf, about 3 min to go", "just cast on: %s" % a.progress_words("knit:scarf:moss", 0.0, need))
	f += _ok(a.progress_words("knit:scarf:moss", 0.4, need) == "Moss scarf, about 2 min to go", "partway: %s" % a.progress_words("knit:scarf:moss", 0.4, need))
	f += _ok(a.progress_words("whittle:owl", 0.6, a.seconds("whittle") * 1000.0) == "Carved owl, about a minute to go", "a carving: %s" % a.progress_words("whittle:owl", 0.6, a.seconds("whittle") * 1000.0))
	f += _ok(a.progress_words("knit:scarf:moss", 0.9, need).ends_with("nearly done") and a.progress_words("knit:scarf:moss", 1.0, need).ends_with("finishing off"), "nearly done, then finishing off")
	f += _ok(a.left_words(150.0) == "about 3 min to go" and a.left_words(149.0) == "about 2 min to go" and a.left_words(91.0) == "about 2 min to go"
		and a.left_words(90.0) == "about a minute to go" and a.left_words(31.0) == "about a minute to go" and a.left_words(30.0) == "nearly done", "minutes, rounded")
	f += _ok(NookActivities.from_spec({}).left_words(600.0) == "about 10 min to go", "with no words in the spec, its own")
	return f
