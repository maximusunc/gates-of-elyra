extends SceneTree
## Plays the test Gallery (ruin_light/) without a screen: walk to a place, send the fox to every light, put its flame out and back.
##   godot --headless --path . --script res://tests/smoke_ruin_light.gd

const Room := preload("res://ruin_light/gallery_room.gd")
var _fails := 0
var _ran := false


func _process(_d: float) -> bool:
	if _ran:
		return true
	_ran = true
	var g: Node = load("res://ruin_light/gallery_test.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	_run(g, 0.5)
	for to: Vector2 in [Vector2(7.5, -9.0), Vector2(-9.5, -4.0), Vector2(-1.8, 3.6)]:
		g._tap(Room.to_px(to))
		_run(g, 9.0)
		_ok(g.you.distance_to(to) < 0.6, "you walk to %s (got to %s)" % [to, g.you])
	for i in range(2, 8):
		var was: float = g.lit[i]
		g._tap(Room.to_px(Vector2(g.lamp_at[i].x, g.lamp_at[i].y), g.lamp_at[i].z))
		_ok(g.errand == i, "a tap on %s sends the fox" % g.NAMES[i])
		var t := 0.0
		while g.errand == i and t < 14.0:
			_run(g, 0.1)
			t += 0.1
		_ok(g.lit[i] != was, "it sees to %s (%.1f s)" % [g.NAMES[i], t])
	g.carrying = 0.0
	_run(g, 1.0)
	_ok(g.flame.w < 0.01, "its own flame goes out")
	g.carrying = 1.0
	_run(g, 1.0)
	_ok(g.flame.w > 0.7, "and comes back")
	print("smoke_ruin_light: ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
	quit(1 if _fails > 0 else 0)
	return true


func _run(g: Node, seconds: float) -> void:
	for n in int(seconds * 60.0):
		g._tick(1.0 / 60.0)


func _ok(good: bool, what: String) -> void:
	print("  ", "ok   " if good else "FAIL ", what)
	_fails += 0 if good else 1
