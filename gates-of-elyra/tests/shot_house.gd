extends SceneTree
## Dev tool: screenshot a house fixture (home_house_empty / built / warm / cool), inside and from outside, by day
## and at dusk. Needs a renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --rendering-driver opengl3 --script res://tests/shot_house.gd -- <out_dir> <fixture> [<fixture> ...]
## Add "close" to also take a picture of each half of the house at twice the size, or "sheets" for the furnishing
## sheets (one spot, and the whole house) with a few things in the bag.

const OWNER := "owner-under-test"

var _out := "user://"
var _fixtures: Array = []
var _close := false
var _sheets := false
var _at := -1
var _world: Node
var _frames := 0
var _shots: Array = []
var _shot := 0


func _process(_delta: float) -> bool:
	if _at < 0:
		var args := OS.get_cmdline_user_args()
		_out = args[0]
		for i in range(1, args.size()):
			if args[i] == "close":
				_close = true
			elif args[i] == "sheets":
				_sheets = true
			else:
				_fixtures.append(args[i])
		_next_fixture()
		return false
	paused = false
	_frames += 1
	if _frames < 90:
		return false
	var view = _world._house_dir.view()
	var mid := Vector2(view.position.x, view.position.y - view.depth * 0.5)
	if _frames == 90:
		for n in ["UI", "DebugOverlay"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		_shots = [
			["day", 0.0, mid + Vector2(-40, 76), mid + Vector2(0, -6), 1.1],
			["dusk", 1.0, mid + Vector2(-40, 76), mid + Vector2(0, -6), 1.1],
			["outside", 0.0, Vector2(view.position.x + 60, view.position.y + 70), view.position + Vector2(0, -70), 1.1],
		]
		if _close:
			for dusk in [0.0, 1.0]:
				_shots.append(["west%d" % int(dusk), dusk, mid + Vector2(-40, 76), mid + Vector2(-134, -28), 2.2])
				_shots.append(["east%d" % int(dusk), dusk, mid + Vector2(-40, 76), mid + Vector2(134, -28), 2.2])
		if _close:
			_shots.append(["wall_w", 0.0, mid + Vector2(-40, 76), mid + Vector2(-134, -108), 2.2])
			_shots.append(["wall_e", 0.0, mid + Vector2(-40, 76), mid + Vector2(134, -108), 2.2])
		if _sheets:
			_shots = [["sheet_spot", 0.0, mid + Vector2(-40, 76), mid + Vector2(0, -6), 1.1, "bed"], ["sheet_house", 0.0, mid + Vector2(-40, 76), mid + Vector2(0, -6), 1.1, ""]]
			(_world.get_node("UI") as CanvasLayer).visible = true
			var bag: Array = []
			for it in [["bed_oak", "Carved Oak Bed"], ["bed_canopy", "Canopy Bed"], ["rug_stars", "Star Rug"]]:
				bag.append({ "item_def_id": 1, "key": it[0], "name": it[1], "category": "furniture", "color": [0.6, 0.5, 0.4], "quantity": 1,
					"attrs": { "fits": "rug" if it[0].begins_with("rug") else "bed" } })
			root.get_node("/root/Net")._inventory = bag
		_shot = 0
		_frames = 91
		_place()
		return false
	if _frames < 91 + 70:
		return false
	var s: Array = _shots[_shot]
	if OS.has_environment("SHOTDBG"):
		print("inside=", view._inside, " player=", _world._player.position, " built=", view.built, " paused=", paused, " fps=", Engine.get_frames_per_second(), " fp=", view.footprint())
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _fixtures[_at], s[0]])
	_shot += 1
	_frames = 91
	if _shot < _shots.size():
		_place()
		return false
	_world.queue_free()
	if _at + 1 >= _fixtures.size():
		quit(0)
		return true
	_next_fixture()
	return false


func _place() -> void:
	var s: Array = _shots[_shot]
	_world._player.set_process(false)
	_world._player.set_physics_process(false)
	_world._player.position = s[2]
	_world._companion.position = s[2] + Vector2(24, 6)
	_world._day_enabled = false
	_world._apply_daycycle(s[1])
	if s.size() > 5:
		var fd = _world._house_dir.furnish
		if is_instance_valid(fd._panel):
			fd._panel.queue_free()
		fd._open_panel(s[5])
	var cam := _world.get_viewport().get_camera_2d()
	cam.set_process(false)
	cam.set_physics_process(false)
	cam.position_smoothing_enabled = false
	cam.limit_left = -100000
	cam.limit_top = -100000
	cam.global_position = s[3]
	cam.offset = Vector2.ZERO
	cam.zoom = Vector2.ONE * float(s[4])


func _next_fixture() -> void:
	_at += 1
	_frames = 0
	var router := root.get_node("/root/WorldRouter")
	var net := root.get_node("/root/Net")
	var home_id: String = router.HOME_PREFIX + OWNER
	net.prime_world_spec(home_id, WorldData.load_json("res://tests/world_fixtures/%s.json" % _fixtures[_at]))
	router.current_world = home_id
	router.arrival_portal_id = ""
	router.pending_transition = true
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	net._my_id = OWNER
	net.emit_signal("world_spec_unchanged", home_id)
	net.leave()
	paused = false
