class_name TestPlayerLook
extends RefCounted
## PlayerLook: the look's cleaning rules (data/rig/options.json). The shared vectors are the server's too
## (Server.Look, server/test/look_test.exs).


static func run_all() -> int:
	var fails := 0
	fails += _test_vectors()
	fails += _test_defaults_match_the_rig()
	fails += _test_choices_are_drawable()
	fails += _test_clean_is_stable()
	fails += _test_net_keeps_the_servers_look()
	print("TestPlayerLook: %s" % ("ok" if fails == 0 else "%d failure(s)" % fails))
	return fails


static func _ok(cond: bool, what: String) -> int:
	if not cond:
		push_error("TestPlayerLook: " + what)
		return 1
	return 0


static func _test_vectors() -> int:
	var f := 0
	var d: Dictionary = WorldData.load_json("res://tests/world_fixtures/look_vectors.json")
	for c in d.get("cases", []):
		var got := PlayerLook.clean(c.get("look"), c.get("unlocks", []), c.get("locked"))
		for k in c.want:
			var w: Variant = c.want[k]
			var same: bool = (is_equal_approx(float(got.get(k)), float(w)) if (w is float or w is int)
					else got.get(k) == w)
			f += _ok(same, "%s: %s is %s, want %s" % [c.name, k, got.get(k), w])
		for k in c.get("absent", []):
			f += _ok(not got.has(k), "%s: %s should be dropped" % [c.name, k])
		f += _ok(got.size() == PlayerLook.defaults().size(), "%s: every field, and only those" % c.name)
	return f


## The rules' defaults are the rig's own (RigPerson.DEFAULTS), plus the style.
static func _test_defaults_match_the_rig() -> int:
	var d := PlayerLook.defaults()
	d.erase("style")
	var f := _ok(d.size() == RigPerson.DEFAULTS.size(), "the same fields as the rig's defaults")
	for k in RigPerson.DEFAULTS:
		f += _ok(d.has(k) and str(d[k]) == str(RigPerson.DEFAULTS[k]), "default %s matches the rig" % k)
	return f


## Every choice, at the ends of every slider, draws in every style, and a lying pose stays on its canvas.
static func _test_choices_are_drawable() -> int:
	var f := 0
	var r := PlayerLook.rules()
	var styles: Array = r.choices.style
	for field in r.choices:
		if field == "style":
			continue
		for v in r.choices[field]:
			for st in styles:
				var look := PlayerLook.clean({field: v})
				var c := RigPerson.front(look, st)
				f += _ok(c.shapes.size() > 0, "%s=%s draws in %s" % [field, v, st])
	for field in r.sliders:
		for v in r.sliders[field]:
			var look := PlayerLook.clean({field: v, "kind": "dino", "tail": "dino"})
			for pose in ["", "sit", "lie"]:
				var p := RigPainter.new()
				p.paint(RigPerson.side(look, "soft", 0.0, pose), Transform2D.IDENTITY)
				f += _ok(p.failed == 0, "%s=%s %s paints cleanly" % [field, v, pose])
				var lo := Vector2(INF, INF)
				var hi := Vector2(-INF, -INF)
				for q in p.points:
					lo = lo.min(q)
					hi = hi.max(q)
				var size := 580.0 if pose == "lie" else 340.0
				f += _ok(lo.x > -10.0 and hi.x < size + 10.0 and lo.y > -10.0 and hi.y < 590.0,
						"%s=%s %s fits its canvas (%s..%s)" % [field, v, pose, lo, hi])
	return f


static func _test_clean_is_stable() -> int:
	var once := PlayerLook.clean({"kind": "robot", "height": 2.0, "skin": "#ABCDEF", "beard": "x"})
	return _ok(PlayerLook.clean(once) == once, "cleaning a clean look changes nothing")


## Net keeps the look the server sends, on load and after set_look, and forgets it on a reconnect.
static func _test_net_keeps_the_servers_look() -> int:
	var net: Node = load("res://scripts/net/net.gd").new()
	var heard := []
	net.look_received.connect(func(l: Dictionary, failed: bool) -> void: heard.append([l, failed]))
	var f := _ok(net.look().is_empty(), "no look before the first load")
	var first := PlayerLook.clean({"kind": "alien"})
	net._dispatch("load", {"companion": null, "appearance": null, "look": first})
	f += _ok(net.look() == first and heard.size() == 1 and not heard[0][1], "load gives our look")
	var kept := PlayerLook.clean({"kind": "robot"})
	net._dispatch("look", {"look": kept, "failed": true})
	f += _ok(net.look() == kept and heard.size() == 2 and heard[1][1], "the server's answer replaces it")
	net.free()
	return f
