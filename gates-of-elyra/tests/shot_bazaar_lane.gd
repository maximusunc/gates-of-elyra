extends SceneTree
## Dev tool: pictures of the Bazaar's new lane (docs/bazaar-revamp-design.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_bazaar_lane.gd -- <out_dir> [x,y,hour[,ui] ...]
## `hour` is how far toward evening it is (0 to 1). At each place you walk a few steps east with your companion first.

var _world: Node
var _frames := 0
var _out := "user://"
var _places: Array = []
var _at := -1
var _since := 0
var _busy := false


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_places.append(String(args[i]).split(","))
		if _places.is_empty():
			_places = [["210", "43", "0"], ["150", "43", "0.5"], ["-150", "30", "1"]]
		var id := WorldRouter.LANE_ID
		root.get_node("/root/Net").prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/bazaar_lane.json"))
		root.get_node("/root/WorldRouter").current_world = id
		root.get_node("/root/WorldRouter").arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		root.get_node("/root/Net").emit_signal("world_spec_unchanged", id)
		return false
	paused = false
	var gate := _world.find_child("Lobby", true, false) as CanvasItem
	if gate != null:
		gate.visible = false
	if _frames == 90:
		_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_world._companion.instruct_form("fox")
		_next()
	if _frames <= 90 or _busy:
		return false
	var t := _frames - _since
	if t == 2:
		Input.action_press("ui_right")
	if t == 30:
		_shot("%d_walk" % _at)
		Input.action_release("ui_right")
	if t == 75:
		_shot(str(_at))
	if t == 80:
		if _at + 1 >= _places.size():
			quit(0)
			return true
		_next()
	return false


func _next() -> void:
	_at += 1
	_since = _frames
	var p: Array = _places[_at]
	(_world.get_node("UI") as CanvasLayer).visible = p.size() > 3
	(_world.get_node("DebugOverlay") as CanvasLayer).visible = false
	_world._player.position = Vector2(float(p[0]), float(p[1]))
	_world._companion.position = _world._player.position + Vector2(-34, 12)
	_world._camera.snap_to(_world._player.position)
	for d in _world._kit_dirs:
		if d.has_method("evening"):
			d._held = float(p[2])


func _shot(tag: String) -> void:
	_busy = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/lane_%s.png" % [_out, tag])
	print("SHOT ", tag, " evening ", _places[_at][2], " player ", _world._player.position)
	_busy = false
