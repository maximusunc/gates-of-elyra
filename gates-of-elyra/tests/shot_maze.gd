extends SceneTree
## Dev tool: screenshot LIVING IN THE MAZE (docs/worlds/maze.md). Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_maze.gd -- <out_dir> [scene ...]
## Scenes: view (the gate, a friend's twine and a clipped fox), shapes (all five animals), bench (sat at the heart), gate (the reel and the board, a friend's twine leading off), topiary (a fresh-clipped fox at a dead end),
## shaggy (the same, most of a day on), block (an overgrown one), twine (strands in the corridors), heart (the
## Mount, the benches), mount (the view risen from the top), bloom (the hedges at the end of the week), shoots (mid-week).
## Add "ui" to keep the HUD.

const ID := "5407e5ee-0000-4000-8000-000000000001"
const SETTLE := 70

var _world: Node
var _frames := 0
var _out := "user://"
var _scenes: Array = []
var _keep_ui := false
var _at := -1
var _start := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			if args[i] == "ui":
				_keep_ui = true
			else:
				_scenes.append(args[i])
		if _scenes.is_empty():
			_scenes = ["gate", "topiary", "heart", "mount", "bloom"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/maze.json"))
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", ID)
		net._my_id = "me"
		return false
	paused = false   # the newcomer's welcome card would pause the world
	if _frames < 120:
		return false
	if _frames == 120:
		if not _keep_ui:
			for n in ["UI", "DebugOverlay"]:
				var layer := _world.get_node_or_null(n) as CanvasLayer
				if layer != null:
					layer.visible = false
		_world._companion._brain.get_self().bond = 1.0
		_next()
		return false
	var t := _frames - _start
	if t == SETTLE:
		_shot(_scenes[_at])
	if t < SETTLE and _scenes[_at] == "view":
		_world._companion.position = Vector2(104, 900)
	if t == SETTLE + 4:
		if _at + 1 >= _scenes.size():
			quit(0)
			return true
		_next()
	return false


func _mz():
	for d in _world._kit_dirs:
		if d.has_method("twine_view"):
			return d
	return null


func _twine(by: String, name: String, c: int, pts: Array, seq0 := 0) -> void:
	var mz = _mz()
	var s := seq0
	for p in pts:
		mz._on_world_event("twine", { "by": by, "name": name, "seq": s, "x": p.x, "y": p.y, "c": c, "b": s == seq0, "left_ms": 1000000 })
		s += 1


## A walk from the first of `points` through the rest, along the corridors (the companion's route grid), as the server
## would have laid it: a point every `step` px.
func _path(points: Array, step := 22.0) -> Array:
	var grid = _world._companion._nav_grid
	var walk: Array = [points[0]]
	for i in range(points.size() - 1):
		var leg: Array = grid.find_path(points[i], points[i + 1], 40000) if grid != null else []
		if leg.is_empty():
			leg = [points[i + 1]]
		walk.append_array(leg)
	var out: Array = []
	for i in range(walk.size() - 1):
		var a: Vector2 = walk[i]
		var b: Vector2 = walk[i + 1]
		var n := maxi(1, int(a.distance_to(b) / step))
		for k in n:
			out.append(a.lerp(b, float(k) / n))
	out.append(walk.back())
	return out


func _stand(p: Vector2, c: Vector2) -> void:
	_world._player.position = p
	_world._companion.position = c


func _next() -> void:
	_at += 1
	_start = _frames
	var mz = _mz()
	mz.force_week(0)
	mz.twine_view().clear_points()
	mz.twine_view().rebuild(0)
	var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/maze.json")
	var life: Dictionary = spec["mz_life"]
	var tops: Array = life["topiary"]["spots"]
	match String(_scenes[_at]):
		"gate":
			_twine("friend", "Mossy Wren", 1, _path([Vector2(-27, 905), Vector2(0, 880), Vector2(0, 800), Vector2(0, 700)]))
			_stand(Vector2(10, 905), Vector2(-14, 930))
		"view":
			_twine("friend", "Mossy Wren", 1, _path([Vector2(-27, 905), Vector2(0, 880), Vector2(0, 800), Vector2(0, 700)]))
			mz._on_world_event("topiary", { "n": 10, "shape": "fox", "by": "friend", "name": "Mossy Wren", "left_ms": 72000000, "life_ms": 72000000 })
			_world._companion.instruct_form("fox")
			_stand(Vector2(62, 896), Vector2(104, 900))
		"shapes":   # the five animals in a row (they never stand like this): every clipping, seen together
			var k := 0
			for t in mz.topiary():
				if k >= 5:
					break
				mz._on_world_event("topiary", { "n": k, "shape": ["cat", "fox", "rabbit", "bird", "wolf"][k], "by": "friend", "name": "Mossy Wren", "left_ms": 72000000, "life_ms": 72000000 })
				(t["view"] as Node2D).position = Vector2(-120 + 60 * k, 60)
				k += 1
			_stand(Vector2(0, 90), Vector2(30, 96))
		"topiary", "shaggy", "block":
			var s: Dictionary = tops[4]
			var at := WorldData.to_vec2(s["at"])
			var open := WorldData.to_vec2(s["open"])
			if _scenes[_at] != "block":
				var life_ms := 72000000
				var left := life_ms if _scenes[_at] == "topiary" else 12000000
				mz._on_world_event("topiary", { "n": 4, "shape": "fox", "by": "friend", "name": "Mossy Wren", "left_ms": left, "life_ms": life_ms })
			_world._companion.instruct_form("fox")
			_stand(at + open * 46 + Vector2(-10, 0), at + open * 40 + Vector2(18, 4))
		"twine":
			_twine("friend", "Mossy Wren", 2, _path([Vector2(0, 700), Vector2(0, 600), Vector2(100, 600), Vector2(100, 500)]))
			_twine("me", "Me", 4, _path([Vector2(-100, 700), Vector2(-100, 600), Vector2(-200, 600)]), 40)
			_stand(Vector2(0, 640), Vector2(-20, 650))
		"bench":
			_stand(Vector2(82, 102), Vector2(60, 100))
		"heart":
			_stand(Vector2(60, 10), Vector2(40, 26))
		"mount":
			_twine("friend", "Mossy Wren", 2, _path([Vector2(0, 300), Vector2(-400, 200), Vector2(-500, -300)]))
			_twine("friend2", "Fern Lark", 5, _path([Vector2(300, 300), Vector2(500, 0), Vector2(400, -300)]))
			var top := WorldData.to_vec2(life["mount"]["top"])
			_stand(top, top + Vector2(-20, 14))
		"bloom", "shoots", "flowers":
			mz.force_week(6 if _scenes[_at] == "bloom" else (2 if _scenes[_at] == "shoots" else 4))
			_stand(Vector2(0, 640), Vector2(-20, 650))


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/maze_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
