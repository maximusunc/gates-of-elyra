class_name TestGlowCalm
extends RefCounted
## GlowCalm (how brightly the glowing Nocthollow shines by how still people are) and GlowPlanting (what grows where in it).

const DT := 1.0 / 30.0


static func run_all() -> int:
	var bad: Array = []
	var ok := func(what: String, yes: bool) -> void:
		if not yes:
			bad.append(what)
	# you walk: dark round you, and further off it shines on
	var c := GlowCalm.new()
	var at := Vector2.ZERO
	for i in 60:
		at.x += 80.0 * DT
		c.walk(1, at, DT)
	var lit := func(where: Vector2) -> float: return GlowCalm.level_at(where, c.people())
	ok.call("walking: dark at your feet and round you", lit.call(at) < 0.01 and lit.call(at + Vector2(100, 0)) < 0.01)
	ok.call("...and as bright as ever further off", absf(lit.call(at + Vector2(235, 0)) - GlowCalm.USUAL) < 0.02 and absf(lit.call(at + Vector2(0, 170)) - GlowCalm.USUAL) < 0.02)
	# you stop: the darkness closes in on you, and then it's brighter than anywhere
	_stand(c, 1, at, 2.7)
	ok.call("you stop: light again near by (%.2f) before at your feet (%.2f)" % [lit.call(at + Vector2(130, 0)), lit.call(at)], lit.call(at + Vector2(130, 0)) > 0.4 and lit.call(at) < 0.2)
	_stand(c, 1, at, 3.3)
	ok.call("six seconds on: brightest where you are", lit.call(at) > 0.95 and lit.call(at) > lit.call(at + Vector2(200, 0)) + 0.1)
	# ...and out again at once when you set off
	for i in 20:
		at.x += 80.0 * DT
		c.walk(1, at, DT)
	ok.call("you set off: out in well under a second", GlowCalm.level_at(at, c.people()) < 0.01)
	# what you walk up to shuts, each at its own moment; what's behind you opens; standing still opens it all
	for i in 60:
		at.x += 80.0 * DT
		c.walk(1, at, DT)
	var ahead := func(px: float, own: float) -> float: return GlowCalm.fold_at(at + Vector2(px, 0), c.people(), own)
	ok.call("shut at your feet", ahead.call(8.0, 0.0) > 0.95 and ahead.call(8.0, 1.0) > 0.95)
	ok.call("open well ahead of you", ahead.call(100.0, 0.0) < 0.01)
	ok.call("some let you nearer than others", ahead.call(50.0, 0.0) > ahead.call(50.0, 1.0) + 0.3)
	ok.call("open again a good way behind", ahead.call(-190.0, 0.5) < 0.05 and ahead.call(-40.0, 0.5) > 0.9)
	_stand(c, 1, at, 1.0)
	ok.call("you stop: not at once", ahead.call(15.0, 0.5) > 0.8)
	_stand(c, 1, at, 5.0)
	ok.call("but they trust you in a while", ahead.call(15.0, 0.0) < 0.01 and ahead.call(15.0, 1.0) < 0.05)
	# a friend beside you sets off: it dims, though you never stirred, and comes back once they stop
	var them := at + Vector2(60, 0)
	_stand2(c, at, them, 8.0)
	var both := GlowCalm.level_at(at, c.people())
	ok.call("two of you still: bright", both > 0.9)
	for i in 120:
		them.y += 60.0 * DT * (1.0 if i < 60 else -1.0)
		c.walk(1, at, DT)
		c.walk(2, them, DT)
	var stirred := GlowCalm.level_at(at, c.people())
	ok.call("a friend walks about beside you: dimmer (%.2f)" % stirred, stirred < both - 0.25)
	_stand2(c, at, them, 7.0)
	ok.call("they stop: bright again", GlowCalm.level_at(at, c.people()) > 0.9)
	# they walk about a long way off: nothing changes round you
	var far := at + Vector2(900, 0)
	for i in 120:
		far.y += 60.0 * DT
		c.walk(1, at, DT)
		c.walk(2, far, DT)
	ok.call("a friend far off changes nothing here", GlowCalm.level_at(at, c.people()) > 0.9)
	c.keep([1])
	ok.call("somebody who left is forgotten", c.people().size() == 1)
	ok.call("nobody about: it glows", absf(GlowCalm.level_at(at, []) - GlowCalm.USUAL) < 0.001)

	# what grows where
	var g := GlowPlanting.new()
	g.ponds = [[Vector2(380, 128), 90.0]]
	g.set_ways([[Vector2(-50, 60), Vector2(300, 60)]])
	g.keep_clear(Vector2(100, 180), 40.0)
	var a := g.square(Vector2i.ZERO)
	ok.call("a square comes out the same each time", str(a) == str(g.square(Vector2i.ZERO)))
	ok.call("plenty grows there (%d)" % a["plants"].size(), a["plants"].size() > 60)
	for p: Array in a["plants"]:
		var spot: Vector2 = p[2]
		if p[0] == "reeds":
			continue
		ok.call("dry", g.shore(spot) >= 12.9)
		ok.call("off the way", absf(spot.y - 60.0) >= 25.9)
		ok.call("clear of what's there", ((spot - Vector2(100, 180)) / Vector2(1.0, 0.8)).length() >= 39.9)
	var open := GlowPlanting.new()
	var n := 0
	for y in 4:
		for x in 4:
			n += open.square(Vector2i(x, y))["plants"].size()
	var share := n / (16.0 * GlowPlanting.SIDE * GlowPlanting.SIDE / (GlowPlanting.ACROSS * GlowPlanting.DOWN))
	ok.call("about nine spots in ten are taken (%.2f)" % share, share > 0.86 and share < 0.94)
	# a region grows what it says, and not far outside it
	var odd := GlowPlanting.new()
	odd.set_regions([{ "min": [0, 0], "max": [1024, 1024], "grows": { "mix": { "stars": 1.0 }, "hues": [[1, 0, 0]], "cover": 0.5 } }])
	var inside: Array = odd.square(Vector2i(1, 1))["plants"]
	ok.call("what the region says grows in it", inside.all(func(p: Array) -> bool: return p[0] == "stars" and p[3] == Color(1, 0, 0)))
	ok.call("as thickly as it says (%d)" % inside.size(), absf(inside.size() / 180.6 - 0.5) < 0.12)
	ok.call("and the usual, well outside", odd.square(Vector2i(6, 1))["plants"].all(func(p: Array) -> bool: return p[0] != "stars"))
	for b: String in bad.slice(0, 12):
		print("  FAIL glow_calm: ", b)
	print("TestGlowCalm: %s" % ("ok" if bad.is_empty() else "%d failed" % bad.size()))
	return bad.size()


static func _stand(c: GlowCalm, id: int, at: Vector2, secs: float) -> void:
	for i in int(secs / DT):
		c.walk(id, at, DT)


static func _stand2(c: GlowCalm, a: Vector2, b: Vector2, secs: float) -> void:
	for i in int(secs / DT):
		c.walk(1, a, DT)
		c.walk(2, b, DT)
