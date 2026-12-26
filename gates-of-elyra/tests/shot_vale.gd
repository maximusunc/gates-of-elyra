extends SceneTree
## Dev tool: pictures of the Vale (docs/worlds/vale.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1560x720x24" godot --path gates-of-elyra --resolution 1560x720 \
##     --script res://tests/shot_vale.gd -- <out_dir> [x,y,hour[,what] ...]
## `hour` is how far toward evening it is (0 to 1). `what`: `asleep` (the Gateway and the door before a newcomer has walked up), `wake:0.5`
## (half-way through its waking), `sit` (sat at the hearth), `ui` (with the HUD). A phone's shape, 1560x720, shows about 459 x 212 of the world.

var _world: Node
var _frames := 0
var _out := "user://"
var _places: Array = []
var _at := -1
var _since := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_places.append(String(args[i]).split(","))
		if _places.is_empty():
			_places = [["0", "20", "0"], ["0", "20", "1"]]
		var id := WorldRouter.VALE_ID
		root.get_node("/root/Net").prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/vale.json"))
		root.get_node("/root/WorldRouter").current_world = id
		root.get_node("/root/WorldRouter").arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		root.get_node("/root/Net").emit_signal("world_spec_unchanged", id)
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null:
		gate.visible = false
	if _frames == 60:
		_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_world._companion.instruct_form("fox")
		_next()
	if _frames <= 60:
		return false
	var t := _frames - _since
	if t == 26:
		_world._companion.position = _world._player.position + Vector2(-26, 10)
	if t == 46:
		var img := root.get_texture().get_image()
		img.save_png("%s/%d_%s.png" % [_out, _at, "_".join(_places[_at])])
		return _next()
	return false


func _next() -> bool:
	_at += 1
	_since = _frames
	if _at >= _places.size():
		quit()
		return true
	var p: Array = _places[_at]
	var what := String(p[3]) if p.size() > 3 else ""
	var vale: Node = _world.get_node("Kit_vale")
	_world.get_node("UI").visible = what == "ui"
	_world._player.position = Vector2(float(p[0]), float(p[1]))
	_world._companion.position = _world._player.position + Vector2(-26, 10)
	_world._camera.snap_to(_world._player.position)
	vale._held = float(p[2])
	vale._wait = 0.0
	_world._gate_sleeps = what == "asleep"
	if what.begins_with("wake"):
		vale._waking = true
		vale._cover(true)
		vale._draw_back(float(what.get_slice(":", 1)))
	else:
		vale._waking = false
	if what == "sit":
		_world._seat_dir.sit_on(3)
	return false
