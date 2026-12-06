class_name TestLrKite
## Tests for LOFTREACH's YOUR OWN KITE and PAPER BIRDS (LrKite): the look's format (the server's twin is held to the same
## vectors, server/test/loftreach_living_test.exs), letting out and the line, the shadow the companion chases, today's
## paper, and a paper bird's flight (the same everywhere, over the drop or up into the high clouds, then gone).


static func run_all() -> int:
	var fails := 0
	print("TestLrKite")
	fails += _test_look()
	fails += _test_flying()
	fails += _test_paper()
	fails += _test_bird()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


const SIZES := [4, 6, 4]
const FLIGHT := { "life": 22.0, "speed": 34.0, "rise": 46.0, "sway": 18.0, "sink": 34.0, "step": 0.25 }


static func _test_look() -> int:
	var f := 0
	# the same vectors as Server.Worlds.LrKite's test
	f += _ok(LrKite.encode([2, 5, 1]) == "2.5.1", "a look is 's.c.t'")
	f += _ok(LrKite.decode("2.5.1", SIZES) == [2, 5, 1], "and back")
	f += _ok(LrKite.decode("0.0.0", SIZES) == [0, 0, 0] and LrKite.decode("3.5.3", SIZES) == [3, 5, 3], "every end of every list")
	for bad in ["4.0.0", "0.6.0", "0.0.4", "-1.0.0", "1.2", "1.2.3.4", "a.b.c", "", "1..2"]:
		f += _ok(LrKite.decode(bad, SIZES).is_empty(), "not a look: '%s'" % bad)
	f += _ok(not LrKite.valid([1.5, 0, 0], SIZES) and not LrKite.valid(["1", 0, 0], SIZES), "only whole choices")
	f += _ok(LrKite.encode([1, 2]) == "", "three choices, no fewer")
	f += _ok(LrKite.sizes_of({ "shapes": [1, 2], "colors": [1], "tails": [] }) == [2, 1, 0], "the lists' sizes from the spec")
	return f


static func _test_flying() -> int:
	var f := 0
	var up := 0.0
	for i in 20:
		up = LrKite.let_out(up, true, 0.1, 3.0, 1.6)
	f += _ok(absf(up - 2.0 / 3.0) < 0.001, "it climbs over three seconds (%.2f after two)" % up)
	for i in 20:
		up = LrKite.let_out(up, true, 0.1, 3.0, 1.6)
	f += _ok(up == 1.0, "and stays all the way out")
	up = LrKite.let_out(up, false, 1.0, 3.0, 1.6)
	f += _ok(up > 0.3 and up < 0.4, "reeled in, it comes down faster (%.2f)" % up)
	up = LrKite.let_out(up, false, 5.0, 3.0, 1.6)
	f += _ok(up == 0.0, "and is under your arm")
	var line := { "short": 150, "long": 230 }
	f += _ok(LrKite.line_length(true, line) == 230.0 and LrKite.line_length(false, line) == 150.0, "a longer line out over the drop")
	var hand := LrKite.hand(Vector2(100, 100))
	f += _ok(hand.y < 100.0, "the line is held in the hand")
	var tip := LrKite.tip(hand, 200.0, Vector2.RIGHT, 1.0, 0.0, 0.0)
	f += _ok(tip.x > hand.x + 100.0 and tip.y < hand.y - 140.0, "it flies downwind and high: %s" % tip)
	var west := LrKite.tip(hand, 200.0, Vector2.LEFT, 1.0, 0.0, 0.0)
	f += _ok(west.x < hand.x - 100.0, "the turned wind takes it the other way")
	var g := LrKite.ground_under(hand, 200.0, Vector2.RIGHT, 1.0, 0.0, 0.0)
	f += _ok(absf(g.x - tip.x) < 1.0 and g.y > hand.y, "its shadow lies on the ground under it")
	f += _ok(LrKite.phase_of("abc") == LrKite.phase_of("abc") and LrKite.phase_of("abc") != LrKite.phase_of("abd"), "each flier sways their own way")
	f += _ok(LrKite.phase_of("x") >= 0.0 and LrKite.phase_of("x") < TAU, "in a turn")
	f += _ok(LrKite.bird_stay(0.0, 10.0, 22.0) == 10.0 and LrKite.bird_stay(1.0, 10.0, 22.0) == 22.0, "a closer bond stays up longer")
	return f


static func _test_paper() -> int:
	var f := 0
	var seen := {}
	for d in range(20000, 20005):
		var p := LrKite.paper_today(d, 5, 1223)
		f += _ok(p >= 0 and p < 5, "a paper for day %d (%d)" % [d, p]) if d == 20000 else 0
		seen[p] = true
	f += _ok(seen.size() == 5, "every colour in its turn over five days")
	f += _ok(LrKite.paper_today(20000, 5, 1223) == LrKite.paper_today(20000, 5, 1223), "the same for everyone")
	f += _ok(LrKite.paper_today(20000, 0, 1) == -1, "no paper, no colour")
	return f


static func _test_bird() -> int:
	var f := 0
	var at := Vector2(500, 500)
	var a := LrKite.bird_at(at, Vector2.RIGHT, 4242, 3.0, -1.0, FLIGHT)
	var b := LrKite.bird_at(at, Vector2.RIGHT, 4242, 3.0, -1.0, FLIGHT)
	f += _ok(a["pos"] == b["pos"] and a["lift"] == b["lift"], "the same bird on every screen")
	var c := LrKite.bird_at(at, Vector2.RIGHT, 99, 3.0, -1.0, FLIGHT)
	f += _ok(a["pos"] != c["pos"], "another seed, another flight")
	var start := LrKite.bird_at(at, Vector2.RIGHT, 4242, 0.0, -1.0, FLIGHT)
	f += _ok((start["pos"] as Vector2).distance_to(at) < 0.01 and float(start["lift"]) > 0.0, "it leaves your hand where you let it go")
	var later := LrKite.bird_at(at, Vector2.RIGHT, 4242, 10.0, -1.0, FLIGHT)
	f += _ok((later["pos"] as Vector2).x > at.x + 250.0, "the wind carries it off (%s)" % later["pos"])
	f += _ok(float(later["lift"]) > float(start["lift"]), "and up")
	var turned := LrKite.bird_at(at, Vector2.UP, 4242, 10.0, -1.0, FLIGHT)
	f += _ok((turned["pos"] as Vector2).y < at.y - 100.0, "whichever way the wind goes")
	# a little island: everything within 200 px of `at`
	var isle := func(p: Vector2) -> bool: return p.distance_to(at) < 200.0
	var edge := LrKite.bird_edge_time(at, Vector2.RIGHT, 4242, FLIGHT, isle)
	f += _ok(edge > 4.0 and edge < 8.0, "it goes over the edge (%.2f s)" % edge)
	var over := LrKite.bird_at(at, Vector2.RIGHT, 4242, edge + 4.0, edge, FLIGHT)
	var not_over := LrKite.bird_at(at, Vector2.RIGHT, 4242, edge + 4.0, -1.0, FLIGHT)
	f += _ok(float(over["lift"]) < float(not_over["lift"]) - 100.0, "over the drop it glides down toward the clouds")
	var sunk := LrKite.bird_at(at, Vector2.RIGHT, 4242, LrKite.bird_end(edge, FLIGHT), edge, FLIGHT)
	f += _ok(float(sunk["alpha"]) == 0.0 and float(sunk["scale"]) < 0.6, "and is gone into them")
	f += _ok(LrKite.bird_end(edge, FLIGHT) == edge + 10.0, "ten seconds after the edge")
	var land := func(_p: Vector2) -> bool: return true
	f += _ok(LrKite.bird_edge_time(at, Vector2.RIGHT, 4242, FLIGHT, land) == -1.0, "over land all its life")
	f += _ok(LrKite.bird_end(-1.0, FLIGHT) == 22.0, "it ends with its life")
	var high := LrKite.bird_at(at, Vector2.RIGHT, 4242, 21.0, -1.0, FLIGHT)
	var mid := LrKite.bird_at(at, Vector2.RIGHT, 4242, 15.0, -1.0, FLIGHT)
	f += _ok(float(high["lift"]) > float(mid["lift"]) + 50.0 and float(high["alpha"]) < 0.5, "then climbs into the high clouds, fading")
	f += _ok(float(LrKite.bird_at(at, Vector2.RIGHT, 4242, 22.0, -1.0, FLIGHT)["alpha"]) == 0.0, "gone")
	f += _ok(LrKite.bird_edge_time(at, Vector2.RIGHT, 1, FLIGHT, Callable()) == -1.0, "no ground test: never over the edge")
	return f
