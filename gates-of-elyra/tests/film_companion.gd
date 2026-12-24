extends SceneTree
## Dev tool: film your companion in a real world, with its real mind, both ways at once: drawn live from its 3D model
## (LiveBody) and from its sheet as it is without that, the very same moment twice over, so the two can be compared.
## Needs a real renderer (not --headless), and --fixed-fps so a slow machine films at the right speed:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --audio-driver Dummy --resolution 1280x720 \
##     --fixed-fps 60 --script res://tests/film_companion.gd -- <fixture> <kind> <out_dir> <x,y> [bond=0.6] [every=5] [160x110] [on=it] \
##     [ways=light_hello+twice_round] [try=hide] [tired] [coat=1] [only=live] [become=cat] [script]
## <script> is what YOU do, a comma-separated list: r1.5 (walk right 1.5 s; also l u d and the diagonals ru rd lu ld), w4
## (stand 4 s), pet, call, sit9 (on the nearest seat, for 9 s). And what a world would ask of it: rest5 (lie down; sleep5 with its eyes shut) until up, point3 (at
## something up to its left), listen3 (to a sound down to its left). skip40 lets 40 s go by unfilmed (just arrived, it's too
## excited to sit). Writes <out_dir>/live_0000.png and sheet_0000.png..., the part of the view round the two of you (that
## size, in game pixels), one picture every `every` frames. on=it keeps the companion in the middle, not the pair. ways= gives
## it just these habits (data/ways.json), known to you already; tired has it ready to lie down; only=live leaves the sheet out, and
## only=sheet the 3D model (what the game shows while live_body is off: it sits, lies down and so on by RestPose).
## try= is the trick it tries on you (data/tries.json, L-14) at the word try in the script, once you're doing what it waits for;
## after in the script walks you to wherever it is just then. become= names the animal it turns into at the word become in the
## script (its own animal changing, L-13).

const WAYS := { "r": Vector2(1, 0), "l": Vector2(-1, 0), "u": Vector2(0, -1), "d": Vector2(0, 1),
	"ru": Vector2(1, -1), "rd": Vector2(1, 1), "lu": Vector2(-1, -1), "ld": Vector2(-1, 1) }

var _world: Node
var _comp: CompanionView
var _frames := 0
var _args: PackedStringArray
var _kind := "fox"
var _out := ""
var _at := Vector2.ZERO
var _bond := 0.6
var _every := 5
var _size := Vector2i(160, 110)
var _beats: Array = []         # [{ do, t }]
var _beat_t := 0.0
var _n := 0
var _view := Vector2.INF       # where the film looks, easing after the two of them
var _shown: LiveBody           # set aside while the sheet's turn is filmed
var _filming := false
var _on_it := false
var _ways: Array = []
var _tired := false
var _coat := 0
var _only_live := false
var _only_sheet := false
var _become := ""
var _try := ""
var _doing := ""
var _there := Vector2.ZERO     # what it's pointing at, or listening to


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	_kind = _args[1]
	_out = _args[2]
	DirAccess.make_dir_recursive_absolute(_out)
	var xy := _args[3].split(",")
	_at = Vector2(float(xy[0]), float(xy[1]))
	for a in _args.slice(4):
		if a.begins_with("bond="):
			_bond = float(a.substr(5))
		elif a.begins_with("every="):
			_every = int(a.substr(6))
		elif a == "on=it":
			_on_it = true
		elif a.begins_with("ways="):
			_ways = Array(a.substr(5).split("+"))
		elif a == "tired":
			_tired = true
		elif a.begins_with("coat="):
			_coat = int(a.substr(5))
		elif a == "only=live":
			_only_live = true
		elif a == "only=sheet":
			_only_sheet = true
		elif a.begins_with("become="):
			_become = a.substr(7)
		elif a.begins_with("try="):
			_try = a.substr(4)
		elif a.contains("x") and a.split("x").size() == 2:
			_size = Vector2i(int(a.split("x")[0]), int(a.split("x")[1]))
		else:
			for b in a.split(","):
				var word := b.rstrip("0123456789.")
				_beats.append({ "do": word, "t": float(b.substr(word.length())) if b.length() > word.length() else 0.1 })


func _process(delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		var id := "5407e5ee-0000-4000-8000-000000000001"
		net.prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/%s.json" % _args[0]))
		router.current_world = id
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", id)
		return false
	if _filming:
		return false
	paused = false
	if _frames < 100:
		return false
	if _frames > 100 and _world.has_node("UI/Lobby"):
		(_world.get_node("UI/Lobby") as Control).visible = false   # with no server there's a gate over the world, and it keeps its tricks for when you can see it
	if _frames == 100:
		for n in ["UI", "DebugOverlay"]:
			(_world.get_node(n) as CanvasLayer).visible = false
		_comp = _world._companion
		_comp._brain.get_self().bond = _bond
		_comp._brain.get_self().met = true
		if not _ways.is_empty():
			_comp._brain.get_self().ways.set_ways(_ways)
			_comp._brain.get_self().ways._shy = {}
			_comp._brain.get_self().ways._thing_gap = 1.0   # and it's ready for whatever is about
		if _tired:
			_comp._brain.get_self().needs.energy = 0.1
		_comp.set_live_body(not _only_sheet)
		_comp.instruct_form(_kind, _coat)
		_comp._form.postpone_drift(1000.0)
		_comp._emotes.clear()
		if _try != "":
			# As itself, so that it can pretend to be something else.
			var own: Dictionary = _comp._brain.get_self().own
			own["species"] = _kind
			own["told"] = true
			own["coats"][_kind] = _coat
			_comp._init_daemon_form()
			_comp._brain.get_self().tries.find(_comp._brain.get_self().birth)
		_world._player.position = _at
		_comp.position = _at + Vector2(-34, 12)
		return false
	if _frames < 130:
		return false
	if _beats.is_empty():
		print("filmed %d pictures" % _n)
		quit()
		return true
	var skipping: bool = _beats[0].do == "skip"
	_act(delta)
	var tries: Dictionary = _comp._brain.get_self().tries.snapshot()
	var doing := "%s %s%s" % [_comp.behavior(), _comp._brain.get_self().ways.now(), " %s: %s%s" % [tries["now"], tries["step"], "  (you joined in)" if float(tries["warmth"]) > 0.0 else ""] if tries["now"] != "" else ""]
	if doing != _doing:   # what it's up to, beside the pictures
		_doing = doing
		print("%5.1f s  picture %3d  %s" % [_frames / 30.0, _n, doing])
	if _frames % _every == 0 and not skipping:
		_film()
	return false


func _act(delta: float) -> void:
	var b: Dictionary = _beats[0]
	if _beat_t == 0.0:
		var way: Vector2 = WAYS.get(b.do, Vector2.ZERO)
		for k in [["ui_right", way.x > 0], ["ui_left", way.x < 0], ["ui_down", way.y > 0], ["ui_up", way.y < 0]]:
			if k[1]:
				Input.action_press(k[0])
			else:
				Input.action_release(k[0])
		if b.do == "pet":
			_comp.issue_command("pet")
		elif b.do == "call":
			_comp.issue_command("come")
		elif b.do == "try":
			_comp._brain.get_self().tries.ask_for(_try)
		elif b.do == "become":
			_comp._brain.get_self().own["species"] = _kind
			_comp._begin_becoming(_become)
		elif b.do == "sit":
			var i := PlayerView.seats.nearest_free(_world._player.position, 400.0) if PlayerView.seats != null else -1
			if i >= 0:
				_world._seat_dir.sit_on(i, true)
		elif b.do in ["rest", "sleep", "up"]:
			_comp.set_resting(b.do != "up")
			_comp.set_asleep(b.do == "sleep")
		_there = _comp.position + (Vector2(-70, 40) if b.do == "listen" else Vector2(-70, -45))
	if b.do == "after":
		var to: Vector2 = _comp.position - _world._player.position
		if to.length() < 22.0:
			to = Vector2.ZERO
		for k in [["ui_right", to.x], ["ui_left", -to.x], ["ui_down", to.y], ["ui_up", -to.y]]:
			if float(k[1]) > to.length() * 0.38:
				Input.action_press(k[0])
			else:
				Input.action_release(k[0])
	if b.do == "point":
		_comp.point_at(_there, 1.0)
	elif b.do == "listen":
		_comp.listen_toward(_there, 1.0)
	_beat_t += delta
	if _beat_t >= b.t:
		_beats.pop_front()
		_beat_t = 0.0
		if b.do == "point":
			_comp.point_at(_there, 0.0)


## This moment, drawn live; then, with everything held still, the same moment drawn from its sheet.
func _film() -> void:
	_filming = true
	await RenderingServer.frame_post_draw
	_grab("sheet" if _only_sheet else "live")
	if _only_live or _only_sheet:
		_n += 1
		_filming = false
		return
	paused = true
	_shown = _comp._live
	_comp._live = null
	_comp.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	_grab("sheet")
	_comp._live = _shown
	paused = false
	_n += 1
	_filming = false


func _grab(which: String) -> void:
	var img := root.get_texture().get_image()
	var zoom := float(img.get_width()) / root.get_visible_rect().size.x
	if which == "live" or _only_sheet:
		var mid := _on_screen(_comp) if _on_it else (_on_screen(_world._player) + _on_screen(_comp)) * 0.5
		mid += Vector2(0, -10)
		_view = mid if _view == Vector2.INF or _on_it else _view.lerp(mid, 0.12)
	var size := Vector2i(Vector2(_size) * zoom)
	var corner := (Vector2i((_view * zoom).round()) - size / 2).clamp(Vector2i.ZERO, img.get_size() - size)
	img.get_region(Rect2i(corner, size)).save_png(_out.path_join("%s_%04d.png" % [which, _n]))


## Where this stands in the picture: from above, or as the inside view shows it.
func _on_screen(node: Node2D) -> Vector2:
	var at := PerspectiveView.to_screen(node, node.global_position)
	return Vector2(at.x, at.y)
