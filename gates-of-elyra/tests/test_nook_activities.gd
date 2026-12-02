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
	fails += _test_watch_eyes()
	fails += _test_watch_stars()
	fails += _test_watch_trees()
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
	var w := NookWatch.from_spec({ "close": 0.5, "dark": 0.4, "blink": [[0.8, 0.5], [0.3, 0.5], [0.4, 1.0], [0.2, 1.0], [1.2, 0.0]],
		"close_out": 0.6, "dark_out": 0.3, "open_out": 0.8, "focus": 4.0, "eye": 10, "pitch_to": -80, "lens": 150,
		"star_first": [2.0, 4.0], "star_every": [15.0, 40.0], "star_dur": [0.5, 0.8] })
	w.seed_stars(7)
	f += _ok(not w.active() and w.lid() == 0.0 and not w.sky_on() and w.blur() == 0.0, "not watching: the ordinary view")
	f += _ok(w.step(false, 1.0) == 0.0 and not w.active(), "not watching stays put")
	w.step(true, 0.25)
	f += _ok(w.active() and w.lid() > 0.2 and w.lid() < 0.8 and not w.sky_on(), "the eyes start to close on the wood (%.2f)" % w.lid())
	w.step(true, 0.3)
	f += _ok(w.lid() == 1.0 and w.sky_on() and is_equal_approx(w.blur(), 1.0 - smoothstep(0.0, 4.0, 0.05)) or w.blur() > 0.9, "shut: and the sky has come in behind them, out of focus")
	var cam := w.camera(Vector2(100, 200), 0.3)
	f += _ok(is_equal_approx(rad_to_deg(cam.pitch), -80.0) and cam.height == 10.0 and cam.focal() == 150.0 and w.pitch_deg() == -80.0, "looking up already: from your eyes, nearly straight up")
	f += _ok(cam.center == Vector2(100, 200) and cam.back == 0.0 and cam.yaw == 0.3, "from where you lie")
	w.step(true, 10.0)
	f += _ok(w.lid() == 0.0 and w.full() and w.eyes_open() and w.blur() < 0.01, "open: the sky, sharp")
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
	w.step(false, 0.3)
	f += _ok(w.sky_on() and w.lid() > 0.0 and w.lid() < 1.0, "stopping: the eyes close on the sky")
	w.step(false, 0.35)
	f += _ok(not w.sky_on() and w.lid() == 1.0, "shut: the wood is back behind them")
	w.step(false, 5.0)
	f += _ok(not w.active() and w.lid() == 0.0 and not w.sky_on(), "open again on the wood")
	w.step(true, 1.0)
	w.reset()
	f += _ok(not w.active() and w.lid() == 0.0 and not w.sky_on(), "reset: straight back")
	var d := NookWatch.from_spec({ "pitch_to": 30.0, "lens": -2.0, "close": -1, "max_trees": 1000, "blink": [[0.5, 0.4], [-3, 2.0]], "star_every": [50, 10] })
	f += _ok(d.pitch_to == 0.0 and d.lens >= 10.0 and d.close > 0.0 and d.max_trees == 12, "silly numbers are kept sensible")
	f += _ok(d.blink.size() == 2 and float(d.blink[1][0]) > 0.0 and float(d.blink[1][1]) == 0.0 and d.star_every == Vector2(50, 50), "the blink always ends open; a range is a range")
	return f


## Watching the night, frame by frame (the owner, 2026-11-30: "instead of tilting into FPV, it's an opening your eyes kind
## of animation"): through closing on the wood, the sky coming in, the slow first blink, fully open, and back. The lids
## only ever move one way between two keys (one slow blink: shut, half-open, shut, open), never jump, and the sky comes
## and goes only while they are fully shut, so it is never seen before it is set up, and nor is the wood under it.
static func _test_watch_eyes() -> int:
	var f := 0
	var w := NookWatch.from_spec({ "close": 0.7, "dark": 0.45, "blink": [[0.9, 0.55], [0.35, 0.55], [0.5, 1.0], [0.25, 1.0], [1.5, 0.0]],
		"close_out": 0.8, "dark_out": 0.3, "open_out": 1.0, "focus": 4.5 })
	var dt := 1.0 / 60.0
	var jump := 0.0
	var turns := 0
	var dir := 0
	var bad_swap := 0
	var swaps := 0
	var min_blink := 1.0
	var reopened := false
	var shut_once := false
	var last_lid := 0.0
	var last_sky := false
	var blurs: Array = []
	for fr in 900:   # 15 s: 8 s watching, then stopping
		var lid := w.step(fr < 480, dt)
		jump = maxf(jump, absf(lid - last_lid))
		var dl := signi(int(signf(lid - last_lid)))
		if absf(lid - last_lid) > 1e-6:
			if dir != 0 and dl != dir:
				turns += 1
			dir = dl
		if w.sky_on() != last_sky:
			swaps += 1
			if lid < 0.999:
				bad_swap += 1
		if fr < 480:
			if lid >= 0.999:
				if reopened:
					shut_once = true
			elif w.sky_on() and not shut_once:
				reopened = true
				min_blink = minf(min_blink, lid)
			if w.sky_on():
				blurs.append(w.blur())
		last_lid = lid
		last_sky = w.sky_on()
	f += _ok(jump < 0.05, "the lids never jump (at most %.3f a frame)" % jump)
	f += _ok(bad_swap == 0 and swaps == 2, "the sky comes in and goes only while the eyes are shut (%d swaps, %d not shut)" % [swaps, bad_swap])
	f += _ok(turns == 5, "shut, half open, shut again, open; then shut and open on the wood: each step one way (%d turns)" % turns)
	f += _ok(min_blink > 0.4 and min_blink < 0.7 and shut_once, "the first blink only half opens (%.2f)" % min_blink)
	var monotonic := true
	for i in range(1, blurs.size()):
		monotonic = monotonic and float(blurs[i]) <= float(blurs[i - 1])
	f += _ok(monotonic and float(blurs[0]) > 0.95 and float(blurs[blurs.size() - 1]) < 0.05, "the sky starts out of focus and comes sharp")
	f += _ok(not w.active() and w.lid() == 0.0 and not w.sky_on(), "back on the wood, eyes open")
	# stopping before the lids had even shut: they open again on the wood; the sky never came
	w.reset()
	w.step(true, 0.3)
	var sky_seen := false
	for fr in 120:
		w.step(false, dt)
		sky_seen = sky_seen or w.sky_on()
	f += _ok(not sky_seen and not w.active(), "stopped while they were still closing: open on the wood, no sky")
	# watching again while closing on the sky to stop: they open on the sky again; the wood never came back
	w.reset()
	w.step(true, 10.0)
	w.step(false, 0.3)
	var wood_seen := false
	for fr in 240:
		w.step(true, dt)
		wood_seen = wood_seen or not w.sky_on()
	f += _ok(not wood_seen and w.lid() == 0.0 and w.full(), "changed your mind while closing: open on the sky again")
	return f


## The shooting stars: none until the eyes are open, the first soon after, then a gentle while apart; each crosses the
## WHOLE view (the owner, 2026-12-01: "go across the whole screen"), from off one side to off the other, its tail gone
## too, at a gentle slant down, leaving still in the upper sky, in a second or so.
static func _test_watch_stars() -> int:
	var f := 0
	var w := NookWatch.from_spec({ "star_first": [2.5, 6.0], "star_every": [15.0, 40.0], "star_dur": [1.0, 1.4] })
	w.seed_stars(12345)
	w.aspect = 16.0 / 9.0
	var half := w.aspect * 0.5
	var sides := {}
	var dt := 1.0 / 30.0
	var t := 0.0
	var opened := -1.0
	var starts: Array = []
	var early := 0
	var longest := 0.0
	var run := 0.0
	var backwards := 0
	var last_t := -1.0
	for fr in 30 * 300:   # five minutes
		w.step(true, dt)
		t += dt
		if opened < 0.0 and w.eyes_open():
			opened = t
		var st := w.star()
		if st.is_empty():
			run = 0.0
			last_t = -1.0
			continue
		if not w.eyes_open():
			early += 1
		if last_t < 0.0:
			starts.append(t)
		elif float(st["t"]) < last_t:
			backwards += 1
		last_t = float(st["t"])
		run += dt
		longest = maxf(longest, run)
		var dirv: Vector2 = st["dir"]
		var fromv: Vector2 = st["from"]
		var endv := fromv + dirv
		var tail := float(st["tail"])
		var slant := rad_to_deg(atan2(dirv.y, absf(dirv.x)))
		# off one side to start; at the end its tail is off the other side, or below the view
		var tail_end := endv - dirv.normalized() * tail
		var gone := absf(tail_end.x) >= half
		if absf(fromv.x) < half or fromv.y < -0.5 or fromv.y > 0.0 or signf(dirv.x) == signf(fromv.x) \
				or not gone or slant < 5.9 or slant > 15.1 or endv.y > 0.15:
			backwards += 100
		sides[signf(fromv.x)] = true
	f += _ok(early == 0 and opened > 0.0, "no shooting star until the eyes are open")
	f += _ok(starts.size() >= 7 and starts.size() == w.stars_seen(), "several over five minutes (%d)" % starts.size())
	f += _ok(starts.size() > 0 and float(starts[0]) - opened >= 2.5 - dt and float(starts[0]) - opened <= 6.0 + dt, "the first soon after they open (%.1f s)" % (float(starts[0]) - opened))
	var gaps_ok := true
	for i in range(1, starts.size()):
		var g := float(starts[i]) - float(starts[i - 1])
		gaps_ok = gaps_ok and g >= 15.0 - dt and g <= 40.0 + 1.0
	f += _ok(gaps_ok, "then 15 to 40 s apart")
	f += _ok(longest >= 0.99 and longest < 1.45 and backwards == 0, "each crosses the whole view, side to side, gently slanting down, onward, in about a second (%.2f s)" % longest)
	f += _ok(sides.size() == 2, "some from the left, some from the right")
	var w2 := NookWatch.from_spec({ "star_first": [2.5, 6.0], "star_every": [15.0, 40.0], "star_dur": [1.0, 1.4] })
	w2.seed_stars(12345)
	w.reset()
	w.seed_stars(12345)
	var same := true
	for fr in 30 * 60:
		w.step(true, dt)
		w2.step(true, dt)
		same = same and w.star() == w2.star()
	f += _ok(same, "the same seed, the same stars")
	return f


## The few trees that frame the view (the owner, 2026-11-30: "I think there are too many trees"): from a wood all round the
## hammock, only a handful are drawn, each in its own direction round the view, out toward its edge, solid, on its own
## trunk with some of it showing; the same ones every time for the same place and facing.
static func _test_watch_trees() -> int:
	var f := 0
	var w := NookWatch.from_spec({ "eye": 11, "pitch_to": -84, "lens": 118, "reach": 320, "max_trees": 5, "edge_min": 0.5 })
	var half := Vector2(320, 180)
	var at := Vector2(500, 500)
	var trees: Array = []
	for i in 40:   # a wood round the hammock, every way and every distance
		trees.append({ "at": at + Vector2.from_angle(float(i) * 2.399) * (30.0 + float((i * 53) % 290)), "h": 118.0, "r": 34.0, "w": 9.0 })
	trees.append({ "at": at + Vector2(30, -40), "h": 150.0, "r": 66.0, "w": 52.0 })    # a cottage's great crown
	trees.append({ "at": at + Vector2(-150, 90), "h": 190.0, "r": 70.0, "w": 24.0 })   # a landmark
	var near := w.pick_trees(at, trees)
	var fewest := 99
	var most := 0
	var off_edge := 0
	var floating := 0
	var shared := 0
	var steady := true
	for yi in 8:
		var cam := w.camera(at, float(yi) * TAU / 8.0)
		var framed := w.frame_trees(cam, near, half)
		steady = steady and framed == w.frame_trees(cam, near, half)
		fewest = mini(fewest, framed.size())
		most = maxi(most, framed.size())
		var sectors := {}
		for s in framed:
			var c: Vector2 = s["crown"]
			if maxf(absf(c.x) / half.x, absf(c.y) / half.y) < 0.5:
				off_edge += 1
			if s["to"] != c or NookWatch.shown(s, half) < 1.0 or float(s["a"]) != 1.0:
				floating += 1
			var sec := int(floor(fposmod(c.angle() + PI / 5.0, TAU) / TAU * 5.0)) % 5
			if sectors.has(sec):
				shared += 1
			sectors[sec] = true
	f += _ok(near.size() > 30, "a wood all round (%d near)" % near.size())
	f += _ok(fewest >= 2 and most <= 5, "only a few frame the view (%d to %d)" % [fewest, most])
	f += _ok(off_edge == 0, "out toward the edges, so the sky is the picture")
	f += _ok(shared == 0, "one to a side")
	f += _ok(floating == 0, "each solid, on its own trunk, some of it showing")
	f += _ok(steady, "the same trees each time")
	f += _ok(NookWatch.clumps(1234) == NookWatch.clumps(1234) and NookWatch.clumps(1234) != NookWatch.clumps(4321), "the same tree, the same clumps")
	# a crown right at the edge, its trunk running off the screen under it: not drawn (it would float)
	var edge := { "crown": Vector2(-300, -100), "r": 50.0, "from": Vector2(-3000, -500), "to": Vector2(-300, -100), "a": 1.0 }
	f += _ok(NookWatch.shown(edge, half) == 0.0 and NookWatch.trunk_showing(edge, half) == 0.0, "a crown whose trunk runs off the screen under it isn't drawn")
	var mid := { "crown": Vector2(0, -40), "r": 30.0, "from": Vector2(0, 600), "to": Vector2(0, -40), "a": 1.0 }
	f += _ok(is_equal_approx(NookWatch.trunk_showing(mid, half), 220.0 - 27.0) and NookWatch.shown(mid, half) == 1.0, "one with its trunk in view is")
	f += _ok(NookWatch.from_spec({ "max_trees": 0 }).frame_trees(w.camera(at, 0.0), near, half).is_empty(), "none asked for, none drawn")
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
	var ww := NookWatch.from_spec(cfg.get("watch", {}))
	f += _ok(ww.pitch_to < -60.0 and ww.max_trees <= 6 and ww.blink.size() >= 3 and ww.star_every.x >= 10.0, "it looks up, through a few trees, by opening its eyes; shooting stars now and then")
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
