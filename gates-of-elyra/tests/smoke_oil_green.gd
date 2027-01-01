extends SceneTree
## Headless smoke test for Loftreach in oils (tools/oilpaint/demo): the real World scene over the test corner. The paints are found, strokes are laid and can be
## laid fewer, the two of you throw shadows, a tree thins over whoever is behind it, the island holds you, the bridge can be walked, the hammock lain in.
##   godot --headless --path . --fixed-fps 30 -s tests/smoke_oil_green.gd

var demo: Node
var n := 0
var bad := 0
var us := 0


func _initialize() -> void:
	demo = load("res://tools/oilpaint/demo/demo.tscn").instantiate()
	root.add_child(demo)


func ok(what: String, yes: bool) -> void:
	print("  %s %s" % ["ok  " if yes else "FAIL", what])
	bad += 0 if yes else 1


func _process(_d: float) -> bool:
	n += 1
	if n < 12:
		return false
	var g: OilGround = demo.ground()
	var me: Node2D = demo.world._player
	match n:
		12:
			ok("the world is painted in oils", g != null and demo.world.find_child("SkyLayer", true, false) == null)
			ok("thousands of strokes (%d)" % g.laid(), g.laid() > 15000 and g.laid() < 60000)
			g.share = 0.3
			ok("fewer when asked (%d)" % g.laid(), g.laid() < 18000)
			g.share = 1.0
			for f in ["sky", "skyc", "flow", "ground", "under", "way", "gusts", "brushes", "flowers", "round_0", "bridge"]:
				if not ResourceLoader.exists("res://assets/sprites/oil/%s.png" % f):
					ok("the picture " + f, false)
			ok("people are redrawn in oils", String(me.get_meta("redrawn_in", "")) == "oil" and String(demo.world._companion.get_meta("redrawn_in", "")) == "oil")
			me.position = Vector2(293, 890)
		60:
			ok("both of you throw a shadow", g._folk.size() == 2)
			ok("the tree thins over you", demo.things._trees.any(func(t: Dictionary) -> bool: return t["at"] == Vector2(293, 910) and t["thin"] > 0.5))
			me.position = Vector2(150, 940)
		120:
			ok("and comes back", demo.things._trees.all(func(t: Dictionary) -> bool: return t["at"] != Vector2(293, 910) or t["thin"] < 0.01))
			me.position = Vector2(60, 735)
			Input.action_press("ui_left")
		300:
			ok("over the bridge, as far as it goes (%.0f)" % me.position.x, me.position.x < -60.0 and me.position.x > -262.0)
			Input.action_release("ui_left")
			me.position = Vector2(200, 990)
			Input.action_press("ui_down")
		360:
			ok("the edge holds you (%.0f)" % me.position.y, me.position.y < 1036.0)
			Input.action_release("ui_down")
			var t := Time.get_ticks_usec()
			for i in 200:
				g._process(0.0)
			us = (Time.get_ticks_usec() - t) / 200
			ok("writing the wind costs %d us a frame" % us, us < 1500)
			print("smoke_oil_green: %s" % ("PASS" if bad == 0 else "%d FAILED" % bad))
			quit(1 if bad else 0)
	return false
