extends SceneTree
## Headless smoke test for the glowing Nocthollow (tools/nightlight/demo): the real World scene over the test shore. You stand still and it brightens; a friend
## walking about beside you dims it, and it comes back when they stop or go; walking dims it; the sheets, squares and light all get made; nothing leaks.
##   godot --headless --path . --fixed-fps 30 -s tests/smoke_glow_shore.gd

var demo: Node
var n := 0
var bad := 0
var _was := 0.0
const HERE := Vector2(-470, -196)


func _initialize() -> void:
	demo = load("res://tools/nightlight/demo/demo.tscn").instantiate()
	root.add_child(demo)


func ok(what: String, yes: bool) -> void:
	print("  %s %s" % ["ok  " if yes else "FAIL", what])
	bad += 0 if yes else 1


func _them(p: Vector2) -> void:
	root.get_node("/root/Net").emit_signal("state_received", "friend", { "p": p, "pf": Vector2.DOWN, "c": p + Vector2(20, 6), "cl": Vector2.DOWN })


func _process(_d: float) -> bool:
	n += 1
	if n < 12:
		return false
	var w: Node = demo.wood()
	var here := func() -> float: return w.still_at(HERE)
	demo._here = false                    # (this test moves them itself)
	var me: Node2D = demo.world._player
	if n == 12:
		ok("the world runs on the moss that glows", w != null and w._ground != null)
		me.position = HERE
	if n < 300:
		_them(HERE + Vector2(50, 0))
	elif n < 420:
		_them(HERE + Vector2(50, 0) + Vector2(0, 40) * sin((n - 300) / 30.0 * 1.6))
	elif n < 640:
		_them(HERE + Vector2(50, 0))
	if n == 290:
		_was = here.call()
		ok("both still: bright (%.2f)" % _was, _was > 0.85)
		ok("plants are up (%d squares)" % w._squares.size(), w._squares.size() >= 4)
	if n == 418:
		var v: float = here.call()
		ok("a friend walks about beside you: it dims (%.2f)" % v, v < _was - 0.2)
	if n == 638:
		ok("they stop: bright again (%.2f)" % here.call(), here.call() > 0.85)
		demo.friend(false)
	if n > 640 and n < 720:
		me.position = HERE + Vector2(80, 0) * ((n - 640) / 30.0)
	if n == 719:
		ok("you walk: it dims (%.2f)" % w.still_at(me.position), w.still_at(me.position) < 0.15)
		me.position = Vector2(60, 40)
	if n == 800:
		ok("what's far behind is let go (%d squares)" % w._squares.size(), w._squares.size() < 30)
		print("smoke_glow_shore: %s" % ("PASS" if bad == 0 else "%d FAILED" % bad))
		quit(1 if bad else 0)
	return false
