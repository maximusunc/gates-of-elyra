extends SceneTree
## Dev tool: LOOK at held items on rig players (RodView, LanternView, AxeView hang off PlayerView.anchor_y), on
## a short, a default and a tall look, each facing down, right and up: the rod slung on the back, the rod in
## hand while fishing, the lantern, the axe. Drawn at 4x. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/shot_held.gd -- <out_dir>

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ZOOM := 4.0
const LOOKS := [{"height": 0.8, "legs_len": 0.85}, {}, {"height": 1.3, "legs_len": 1.2, "hair": "bun"}]
const FACES := [Vector2.DOWN, Vector2.RIGHT, Vector2.UP]
const ITEMS := ["rod_back", "rod_hand", "lantern", "axe"]

var _out := "user://"
var _vp: SubViewport
var _frames := 0
var _settle := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_vp = SubViewport.new()
	_vp.size = Vector2i(1500, 1000)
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
				var at := Vector2(20 + (j * 3 + f) * 40, 34 + i * 60)
				p.position = at
				p.set_remote_state(at, FACES[f])
				world.add_child(p)
				p.apply_look(LOOKS[j])
				match ITEMS[i]:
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
	if _frames < 20 or RigSheets.busy():
		_settle = 0
		return false
	# a sheet's last poses are marked done a couple of frames after the queue empties
	_settle += 1
	if _settle < 6:
		return false
	var img := _vp.get_texture().get_image()
	img.save_png(_out.path_join("held.png"))
	print("SHOT saved ", _out.path_join("held.png"))
	return true
