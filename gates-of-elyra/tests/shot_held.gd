extends SceneTree
## Dev tool: LOOK at held items on players (RodView, LanternView, AxeView hang off PlayerView.hand, grip and anchor_y), on
## a short, a default and a tall look, each facing all five ways: the rod slung on the back, the rod in hand while
## fishing, the lantern, the axe, and the axe and lantern again on the move. Drawn at 3x. [style] after the folder. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/shot_held.gd -- <out_dir>

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ZOOM := 3.0
const LOOKS := [{"height": 0.8, "legs_len": 0.85, "hair": "curly"}, {}, {"height": 1.3, "legs_len": 1.2, "hair": "bun"}]
const FACES := [Vector2.DOWN, Vector2(1, 1), Vector2.RIGHT, Vector2(1, -1), Vector2.UP]
const ITEMS := ["rod_back", "rod_hand", "lantern", "axe", "lantern_moving", "axe_moving"]

var _out := "user://"
var _vp: SubViewport
var _style := "soft"
var _walking := []
var _frames := 0
var _settle := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_style = args[1]
	_vp = SubViewport.new()
	_vp.size = Vector2i(1860, 1080)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var bg := ColorRect.new()
	bg.color = Color(0.62, 0.74, 0.50)
	bg.size = Vector2(_vp.size)
	_vp.add_child(bg)
	var world := Node2D.new()
	world.scale = Vector2(ZOOM, ZOOM)
	_vp.add_child(world)
	for i in ITEMS.size():
		for j in LOOKS.size():
			for f in FACES.size():
				var p := PLAYER_SCENE.instantiate() as PlayerView
				p.set_remote()
				var at := Vector2(22 + (j * FACES.size() + f) * 41, 44 + i * 60)
				p.position = at
				p.set_remote_state(at, FACES[f])
				world.add_child(p)
				p.apply_look(LOOKS[j].merged({"style": _style}))
				if ITEMS[i].ends_with("moving"):
					_walking.append([p, at, FACES[f].normalized()])
				match ITEMS[i].trim_suffix("_moving"):
					"rod_back", "rod_hand":
						var rod := RodView.new()
						p.add_child(rod)
						rod.set_held(true)
						if ITEMS[i] == "rod_hand":
							rod.set_fishing("wait", at * ZOOM + FACES[f] * 60.0 + Vector2(0, 30))
					"lantern":
						p.add_child(LanternView.new())
					"axe":
						p.add_child(AxeView.new())


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 20 or PlayerSheets.busy():
		_settle = 0
		return false
	for w in _walking:      # on the spot: carried back as far as they go
		var p: PlayerView = w[0]
		p.velocity = w[2] * 100.0
		p._steady = 100.0
		p._time += 1.0 / 60.0
		p._facing = w[2]
		p.set_process(false)
		p._redraw_if_pose_changed()
	# a sheet's last poses are marked done a couple of frames after the queue empties
	_settle += 1
	if _settle < 16:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join("held_%s.png" % _style))
	print("SHOT saved ", _out.path_join("held_%s.png" % _style))
	return true
