class_name TestGlowCalm
extends RefCounted
## GlowCalm (how brightly the glowing Nocthollow shines by how still people are) and GlowPlanting (what grows where in it).

const DT := 1.0 / 30.0


static func run_all() -> int:
	var bad: Array = []
	var ok := func(what: String, yes: bool) -> void:
		if not yes:
			bad.append(what)
	# you walk, then stop: it brightens at your feet first, then outward, and is all there about five seconds later
	var c := GlowCalm.new()
	var at := Vector2.ZERO
	for i in 60:
		at.x += 80.0 * DT
		c.walk(1, at, DT)
	ok.call("walking: it's dim", GlowCalm.level_at(at, c.people()) < 0.1)
	_stand(c, 1, at, 2.0)
	var here := GlowCalm.level_at(at, c.people())
	var off := GlowCalm.level_at(at + Vector2(300, 0), c.people())
	ok.call("two seconds on: brighter at your feet (%.2f) than far off (%.2f)" % [here, off], here > off + 0.15)
	_stand(c, 1, at, 4.0)
	ok.call("six seconds on: it's all there", GlowCalm.level_at(at, c.people()) > 0.9 and GlowCalm.level_at(at + Vector2(200, 0), c.people()) > 0.8)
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
	ok.call("...but not out: you are still", stirred > 0.3)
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
	ok.call("nobody about: dim", GlowCalm.level_at(at, []) < 0.05)

	# what grows where
	var g := GlowPlanting.new()
	g.ponds = [[Vector2(380, 128), 90.0]]
	g.ways = [[Vector2(-50, 60), Vector2(300, 60)]]
	g.clear = [[Vector2(100, 180), 40.0]]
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
