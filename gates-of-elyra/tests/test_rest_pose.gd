class_name TestRestPose
## Tests for what a companion does with itself when it isn't going anywhere (RestPose), and for the sheets it's drawn from.
##
## Pins the design: it sits when it's staying, lies down to rest and curls up asleep; a stretch, a sniff, a scratch and a
## shake come now and then and are over by themselves; and none of it is ever in the way of anything.

const DT := 1.0 / 30.0
const RIGHT := Vector2(80, 0)


static func run_all() -> int:
	print("TestRestPose")
	var fails := 0
	fails += _test_sits_when_it_stays()
	fails += _test_never_in_the_way()
	fails += _test_lies_down_and_sleeps()
	fails += _test_a_stretch_after_a_rest()
	fails += _test_a_sniff_at_something_new()
	fails += _test_now_and_then()
	fails += _test_a_cue()
	fails += _test_a_friends()
	fails += _test_where_it_faces()
	fails += _test_the_sheets()
	fails += _test_on_the_ground()
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  PASS  " if cond else "  FAIL  ", label)
	return 0 if cond else 1


static func _list() -> Dictionary:
	return PalView.registry()["poses"]["list"]


static func _pose(more := {}) -> RestPose:
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")["rest_pose"].duplicate()
	cfg["act_every"] = [1000.0, 1000.0]
	cfg.merge(more, true)
	return RestPose.new(cfg, _list(), 7)


static func _facts(more := {}) -> Dictionary:
	var f := { "speed": 0.0, "look": RIGHT, "behavior": "follow", "staying": 60.0 }
	f.merge(more, true)
	return f


## Hold these facts for `seconds`; every pose it went through, in order.
static func _run(p: RestPose, seconds: float, more := {}) -> Array:
	var went: Array = []
	for i in int(seconds / DT):
		p.update(DT, _facts(more))
		if went.is_empty() or went[-1] != p.pose:
			went.append(p.pose)
	return went


static func _test_sits_when_it_stays() -> int:
	var fails := 0
	var p := _pose()
	fails += _ok(_run(p, 2.0) == [""], "stopped, it stands for a bit")
	fails += _ok(_run(p, 4.0) == ["", "sit"], "staying, it sits down")
	fails += _ok(_run(_pose(), 8.0, { "staying": 0.5 }) == [""], "about to potter off, it doesn't bother")
	fails += _ok(_run(_pose(), 12.0, { "staying": 0.5 })[-1] == "sit", "but it won't stand about for ever")
	fails += _ok(_run(_pose(), 0.2, { "behavior": "try", "staying": 60.0 })[-1] == "sit", "plonked down in your path, it sits at once")
	return fails


static func _test_never_in_the_way() -> int:
	var fails := 0
	for told in [{}, { "rest": true }, { "rest": true, "asleep": true }]:
		var p := _pose()
		_run(p, 8.0, told)
		var was := p.pose
		p.update(DT, _facts({ "speed": 30.0 }.merged(told)))
		fails += _ok(was != "" and p.pose == "", "setting off, it's on its feet that instant (from %s)" % was)
	for b in ["seek", "guide", "lead", "visit", "frisk"]:
		fails += _ok(_run(_pose(), 15.0, { "behavior": b }) == [""], "at something you asked for or that it's up to (%s), it stays on its feet" % b)
	var p := _pose()
	_run(p, 8.0)
	p.update(DT, _facts({ "busy": true }))
	fails += _ok(p.pose == "", "pointing at something, or listening, it stands")
	_run(p, 8.0)
	p.update(DT, _facts({ "behavior": "pet" }))
	fails += _ok(p.pose == "sit", "petted, it stays sitting")
	return fails


static func _test_lies_down_and_sleeps() -> int:
	var fails := 0
	var p := _pose()
	fails += _ok(_run(p, 3.0, { "rest": true }) == ["sit", "lie"], "it lies down by way of sitting")
	fails += _ok(_run(p, 1.0, { "rest": true, "asleep": true }) == ["curl"], "and curls up when it drops off")
	fails += _ok(_run(p, 1.0, { "rest": true }) == ["lie"], "awake, it lies there again")
	fails += _ok(_run(_pose(), 3.0, { "rest": true, "up": true }) == ["sit"], "up on a chair or a table it sits")
	return fails


static func _test_a_stretch_after_a_rest() -> int:
	var fails := 0
	var p := _pose()
	_run(p, 20.0, { "rest": true })
	fails += _ok(_run(p, 5.0).slice(0, 3) == ["", "stretch", ""], "getting up from a proper rest, it has a stretch")
	p = _pose()
	_run(p, 5.0, { "rest": true })
	fails += _ok(not _run(p, 5.0).has("stretch"), "not after a short one")
	p = _pose()
	_run(p, 20.0, { "rest": true })
	p.update(DT, _facts({ "speed": 40.0 }))
	fails += _ok(not _run(p, 5.0).has("stretch"), "nor if it had to be off at once")
	return fails


static func _test_a_sniff_at_something_new() -> int:
	var fails := 0
	var p := _pose()
	var near := { "behavior": "curious", "thing": true }
	fails += _ok(_run(p, 1.0, near) == ["", "sniff"], "come to look at something, it puts its nose to it")
	fails += _ok(_run(p, 6.0, near) == ["sniff", ""], "once")
	fails += _ok(_run(_pose(), 3.0, { "behavior": "curious" }) == [""], "not at something it only sees from here")
	p.update(DT, _facts({ "speed": 40.0 }))
	fails += _ok(_run(p, 1.0, near).has("sniff"), "and again at the next thing")
	p = _pose()
	_run(p, 0.6, near)
	p.update(DT, _facts({ "behavior": "come" }))
	p.update(DT, _facts({ "behavior": "seek" }))
	fails += _ok(p.pose == "", "called away, it stops")
	return fails


static func _test_now_and_then() -> int:
	var fails := 0
	var p := _pose({ "act_every": [30.0, 80.0] })
	var counts := {}
	var was := ""
	for i in int(1800.0 / DT):
		p.update(DT, _facts({ "energy": 0.8 }))
		if p.pose != was:
			counts[p.pose] = int(counts.get(p.pose, 0)) + 1
		was = p.pose
	var acts := int(counts.get("scratch", 0)) + int(counts.get("shake", 0))
	fails += _ok(acts >= 20 and acts <= 60 and counts.has("scratch") and counts.has("shake"), "in half an hour of standing about it scratches and shakes itself now and then (%s)" % counts)
	fails += _ok(not counts.has("stretch") and not counts.has("sniff"), "and nothing it has no reason to")
	for name in ["scratch", "stretch", "sniff", "shake"]:
		fails += _ok(p.seconds(name) > 0.5 and p.seconds(name) < 3.0, "a %s is over in a moment (%.1f s)" % [name, p.seconds(name)])
	return fails


static func _test_a_cue() -> int:
	var fails := 0
	var p := _pose()
	fails += _ok(p.act("stretch", RIGHT, 2.0) and p.pose == "stretch", "told to bow, it does, there and then")
	fails += _ok(_run(p, 0.8, { "behavior": "want" }) == ["stretch"] and _run(p, 0.6, { "behavior": "want" })[-1] == "", "whatever it's in the middle of, for about a second")
	p.act("stretch", RIGHT, 2.0)
	p.update(DT, _facts({ "speed": 50.0 }))
	fails += _ok(p.pose == "", "and off it goes when it goes")
	fails += _ok(not p.act("lie", RIGHT) and not p.act("dance", RIGHT), "nothing else can be asked of it like that")
	return fails


static func _test_a_friends() -> int:
	var fails := 0
	for i in RestPose.CODES.size():
		fails += _ok(RestPose.name_of(i) == RestPose.CODES[i] and RestPose.code_of(RestPose.CODES[i]) == i, "a friend's: %d is %s" % [i, "on its feet" if i == 0 else RestPose.CODES[i]])
	var junk := true
	for x in [-1, 99, "lie", null, [], NAN]:
		junk = junk and RestPose.name_of(x) == ""
	fails += _ok(junk, "anything else is nothing")
	var p := _pose()
	fails += _ok(_run(p, 1.0, { "told": "curl", "behavior": "", "staying": 0.0 }) == ["curl"], "it does what its owner says")
	fails += _ok(_run(p, 30.0, { "behavior": "", "staying": 0.0 }) == [""], "and nothing of its own")
	p.update(DT, _facts({ "told": "sit", "speed": 40.0 }))
	fails += _ok(p.pose == "", "never while it's still on its way")
	return fails


static func _test_where_it_faces() -> int:
	var fails := 0
	var p := _pose()
	_run(p, 8.0)
	fails += _ok(p.facing.is_equal_approx(Vector2.RIGHT), "it sits facing where it was looking")
	_run(p, 3.0, { "look": Vector2(80, 60) })
	fails += _ok(p.facing.is_equal_approx(Vector2.RIGHT), "a look to the side doesn't turn it")
	_run(p, 0.5, { "look": Vector2.LEFT })
	fails += _ok(p.facing.is_equal_approx(Vector2.RIGHT), "nor a glance behind")
	_run(p, 1.5, { "look": Vector2.LEFT })
	fails += _ok(p.facing.is_equal_approx(Vector2.LEFT) and p.pose == "sit", "only something it goes on looking at")
	for way in [Vector2.DOWN, Vector2.UP]:
		p = _pose()
		_run(p, 2.0, { "rest": true, "look": way })
		fails += _ok(absf(p.facing.x) > 0.5 and signf(p.facing.y) == signf(way.y), "it lies a little to one side, not end on (%s)" % p.facing)
	return fails


## The second sheets: there for every animal and coat, as big as the registry says, and as the rig baked them.
static func _test_the_sheets() -> int:
	var fails := 0
	var list := _list()
	var wrap := int(PalView.registry()["poses"]["wrap"])
	for sp in ["cat", "fox", "wolf", "rabbit", "bird"]:
		var rig: Dictionary = WorldData.load_json("res://data/rig3d/%s.json" % sp)["poses"]
		var col := 0
		var same := int(rig["wrap"]) == wrap and (rig["columns"] as Array).size() == list.size()
		for c in rig["columns"]:
			same = same and int(list[c[0]]["col"]) == col and int(list[c[0]]["frames"]) == int(c[1]) and col / wrap == (col + int(c[1]) - 1) / wrap
			col += int(c[1])
		fails += _ok(same, "the %s's poses are where the registry says" % sp)
		for v in int(PalView.registry()["species"][sp]["variants"]):
			var s: Dictionary = PalView.sheet_info(sp, v)["sheet"]
			var got := PalView.posed(s, "lie")
			var frame := Vector2(s["frame"][0], s["frame"][1])
			var size: Vector2 = (got["tex"] as Texture2D).get_size() if not got.is_empty() else Vector2.ZERO
			fails += _ok(size == Vector2(wrap, 5 * ceili(float(col) / wrap)) * frame, "%s %d has them all (%s)" % [sp, v, size])
			var redrawn := ScratchLook.layout(Vector2i(size / frame), frame * ScratchLook.OUT_PX / float(s["density"]))
			fails += _ok(int(redrawn["wrap"]) == 0, "...and no more than fits a phone when a world redraws them (%s)" % redrawn["size"])
	var s: Dictionary = PalView.sheet_info("fox", 0)["sheet"]
	fails += _ok(PalView.posed(s, "").is_empty() and PalView.posed(s, "dance").is_empty(), "no such pose, no sheet")
	fails += _ok(is_same(PalView.posed(s, "sit"), PalView.posed(s, "sit")), "worked out once, not every frame")
	# In bricks (Clickton) only the pictures it needs are built, the same as if the whole sheet had been.
	var n := Node2D.new()
	n.set_meta("brick_cell", 2)
	var got := PalView.posed(s, "lie")
	var f: Array = s["frame"]
	var all := BrickLook.brickify(got["tex"], 2, 0.3, Vector2i(f[0], f[1]), 2).get_image()
	var some := BrickLook.some_cells(n, got["tex"], Rect2i(8, 3, 8, 1), f, 2).get_image()
	var w := int(f[0]) / 2
	var h := int(f[1]) / 2
	fails += _ok(some.get_size() == Vector2i(8 * w, h) and some.get_data() == all.get_region(Rect2i(8 * w, 3 * h, 8 * w, h)).get_data(), "in bricks, just this pose's pictures are built, and alike")
	n.free()
	fails += _ok(PalView.posed(PalView.sheet_info("lumejelly", 0)["sheet"], "sit").is_empty(), "a jellyfish doesn't sit")
	return fails


## A pose it stays in is set down on the ground, and what hangs over its head comes down with it.
static func _test_on_the_ground() -> int:
	var fails := 0
	for sp in ["cat", "fox", "wolf", "rabbit", "bird"]:
		var s: Dictionary = PalView.sheet_info(sp, 0)["sheet"]
		var fw := int(s["frame"][0])
		var fh := int(s["frame"][1])
		var standing := CharacterAnchors.of_animal(s, "top").y
		var worst := 0.0
		var tops := {}
		for name in ["sit", "lie", "curl", "scratch"]:
			var got := PalView.posed(s, name)
			var cfg: Dictionary = got["sheet"]
			var img: Image = (got["tex"] as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			var head := 0.0
			var seen := int(PalView.registry()["rows"][PalView.registry()["species"][sp].get("head_row", "down")])
			for row in 5:
				var low := 0
				for i in int(_list()[name]["frames"]):
					var at := PalSprite.cell_at(cfg, int(cfg["pose_col"]) + i, row)
					var cell := Rect2i(at.x * fw, at.y * fh, fw, fh)
					low = maxi(low, PalView.lowest_solid(img, cell))
					if row == seen:
						head = minf(head, PalSprite.cell_bottom(cfg, row) - (fh - img.get_region(cell).get_used_rect().position.y) * float(cfg["scale"]))
				worst = maxf(worst, absf(PalSprite.cell_bottom(cfg, row) - (fh - low) * float(cfg["scale"])))
			tops[name] = CharacterAnchors.of_animal(cfg, "top").y
			fails += _ok(absf(tops[name] - head) < 0.6, "the %s's head, %s, is where its anchor is (%.1f, drawn %.1f)" % [sp, name, tops[name], head])
		fails += _ok(worst < 0.01, "the %s sits, lies and sleeps on the ground (off by %.2f px)" % [sp, worst])
		fails += _ok(tops["curl"] > standing and tops["lie"] > standing, "lower than it stands (%.1f)" % standing)
	return fails
