extends SceneTree
## Perf harness: what ONE world costs a client each frame, so a hot spot has a name. (perf_crowd.gd is the one for other people.)
## It builds a world fixture offline and measures the frame's own script time (every _process, then every queued _draw; not what the
## engine renders), standing still and walking, then whose it was. Needs a renderer, since nothing is culled headless:
##
##   xvfb-run -a -s "-screen 0 2600x1400x24" godot --path gates-of-elyra --rendering-driver opengl3 --audio-driver Dummy \
##     --fixed-fps 60 --resolution 320x180 --script res://tests/perf_worlds.gd -- <fixture> [out.json]
##
## "bare" among the arguments leaves out whatever is drawn by the thousand (Loftreach's brushstrokes take a software renderer
## minutes): what the scripts cost is the same. "worst" is the longest frame but two: jitter shows there, not in a mean.
## A small window keeps the rendering out of the way. For what the PIXELS cost, run it at a few --resolution sizes and compare
## "frame_ms" (844x390, 1688x780 and 2532x1170 are a phone at 1, 2 and 3 dots to a point).
## --fixed-fps matters: every frame is then a sixtieth of a second long however fast it ran, so whatever goes by time (drawing 30
## times a second) falls as it would in play. It reports MEANS, since work done every other frame doesn't show in a median.
## Compare runs on one machine only: the numbers are relative, and a phone's browser is slower.
## (Farmeadow's perspective pass runs just before drawing, outside "script_ms"; time it in a browser.)

const SETTLE := 150
const FRAMES := 240

var _world: Node
var _fixture := "vale"
var _out := ""
var _bare := false
var _phase := "settle"
var _at := 0
var _began := 0
var _wall := 0
var _script: Array = []
var _frame: Array = []
var _draws := 0.0
var _own: Array = []
var _spent := {}       # script -> usec in _process
var _drawing := {}     # script -> usec in _draw
var _redrawn := {}     # script -> how many times
var _last := ""
var _last_t := 0
var _res := {}


class FirstNode extends Node:
	var harness
	func _process(_d: float) -> void:
		harness._began = Time.get_ticks_usec()


class LastNode extends Node:
	var harness
	func _process(d: float) -> void:
		if harness._phase == "whose":
			harness._run_them(d)
		harness._frame_end.call_deferred()   # after the queued redraws


func _process(_delta: float) -> bool:
	_at += 1
	if _world == null:
		_build()
		return false
	paused = false
	if _bare:
		for n in root.find_children("*", "MultiMeshInstance2D", true, false) if _at % 60 == 2 else []:
			n.self_modulate.a = 0.0
			n.multimesh.visible_instance_count = 1
	var lobby := _world.get_node_or_null("UI/Lobby") as Control
	if lobby != null:      # (no server: the gate would be up, its fox trotting)
		lobby.visible = false
		lobby.process_mode = Node.PROCESS_MODE_DISABLED
	if _phase != "settle" and _phase != "still":
		_pace()
	if _phase == "settle" and _at > SETTLE and (not PlayerSheets.busy() or _at > 1500):
		_world._companion._brain.get_self().bond = 1.0
		_go("still")
	elif _phase == "still" and _at > FRAMES:
		_note("still")
		_go("walking")
	elif _phase == "walking" and _at > FRAMES:
		_note("walking")
		_take_over()
		_go("whose")
	elif _phase == "whose" and _at > FRAMES:
		_res["process_ms"] = _top(_spent, 1000.0)
		_res["draw_ms"] = _top(_drawing, 1000.0)
		_res["redraws_a_frame"] = _top(_redrawn, 1.0)
		var text := JSON.stringify(_res, "  ", false)
		print(text)
		if _out != "":
			var f := FileAccess.open(_out, FileAccess.WRITE)
			f.store_string(text)
			f.close()
		quit(0)
		return true
	return false


func _build() -> void:
	var args := Array(OS.get_cmdline_user_args())
	_bare = "bare" in args
	args.erase("bare")
	if args.size() > 0:
		_fixture = args[0]
	if args.size() > 1:
		_out = args[1]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for end in [FirstNode.new(), LastNode.new()]:
		end.harness = self
		end.process_priority = -1000000 if end is FirstNode else 1000000
		root.add_child(end)
	var router := root.get_node("/root/WorldRouter")
	var net := root.get_node("/root/Net")
	var id: String = router.VALE_ID if _fixture == "vale" else "5407e5ee-0000-4000-8000-000000000001"
	net.prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/%s.json" % _fixture))
	router.current_world = id
	router.arrival_portal_id = ""
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	net.emit_signal("world_spec_unchanged", id)
	paused = false
	_res["world"] = _fixture


## Up and down, a second each way, so it never walks out of the world.
func _pace() -> void:
	if _at % 60 == 1:
		var up := (_at / 60) % 2 == 0
		Input.action_release("ui_down" if up else "ui_up")
		Input.action_press("ui_up" if up else "ui_down")


func _go(phase: String) -> void:
	_phase = phase
	_at = 0
	_script.clear()
	_frame.clear()
	_draws = 0.0


func _frame_end() -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	if _at >= 5 and _began > 0:
		_script.append(now - _began)
		_frame.append(now - _wall)
		_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_wall = now


func _note(tag: String) -> void:
	_res[tag] = { "script_ms": _mean(_script), "worst_script_ms": _worst(_script), "frame_ms": _mean(_frame), "draw_calls": roundi(_draws / maxf(1.0, _script.size())) }


func _worst(us: Array) -> float:
	var by := us.duplicate()
	by.sort()
	return snappedf(by[maxi(0, by.size() - 3)] / 1000.0, 0.01)


func _mean(us: Array) -> float:
	var sum := 0.0
	for u in us:
		sum += u
	return snappedf(sum / maxf(1.0, us.size()) / 1000.0, 0.01)


## From here on the harness calls every node's _process itself, to time each, and listens for every drawing.
func _take_over() -> void:
	for n in root.find_children("*", "", true, false):
		if n is FirstNode or n is LastNode:
			continue
		if n.get_script() != null and n.is_processing() and n.has_method("_process"):
			n.set_process(false)
			_own.append(n)
		_listen(n)
	_own.sort_custom(func(a: Node, b: Node) -> bool: return a.process_priority < b.process_priority)
	node_added.connect(_listen)


func _listen(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).draw.connect(_drew.bind(_name_of(n)))


func _run_them(d: float) -> void:
	for n in _own:
		if is_instance_valid(n) and n.is_inside_tree():
			var key := _name_of(n)
			var t := Time.get_ticks_usec()
			n._process(d)
			_spent[key] = _spent.get(key, 0) + Time.get_ticks_usec() - t


## A node is about to draw: whatever drew before it has just finished.
func _drew(key: String) -> void:
	var now := Time.get_ticks_usec()
	_close(now)
	_redrawn[key] = _redrawn.get(key, 0) + 1
	_last = key
	_last_t = now


func _close(now: int) -> void:
	if _last != "":
		_drawing[_last] = _drawing.get(_last, 0) + now - _last_t
		_last = ""


func _name_of(n: Node) -> String:
	var s := n.get_script() as Script
	if s == null:
		return n.get_class()
	return s.resource_path.get_file() if s.resource_path != "" else String(n.name)


func _top(by: Dictionary, unit: float) -> Dictionary:
	var keys := by.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b])
	var out := {}
	for k in keys.slice(0, 12):
		out[k] = snappedf(by[k] / unit / FRAMES, 0.001)
	return out
