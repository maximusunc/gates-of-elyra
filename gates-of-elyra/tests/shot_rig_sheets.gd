extends SceneTree
## Dev tool: LOOK at baked rig sheets (RigSheets) drawn as the game draws players (SpriteActor), at 3x like a
## 1920x1080 screen: a row per style, the cast standing front, walking side and back, sitting, lying.
## Also saves each style's raw sheet for the first cast member. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/shot_rig_sheets.gd -- <out_dir> [n_cast]

const STYLES := ["soft", "pixel", "button", "storybook", "inked"]
const ZOOM := 3.0
const GRASS := Color(0.62, 0.74, 0.50)

var _out := "user://"
var _vp: SubViewport
var _sheets: Array = []
var _frames := 0
var _cast: Array = []


class _Actor extends Node2D:
	var sheet: RigSheets.Sheet
	var params := {}

	func _draw() -> void:
		if sheet != null and sheet.texture != null:
			SpriteActor.draw(self, sheet.texture, params, sheet.cfg(), true)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	var n := int(args[1]) if args.size() > 1 else 6
	var all: Dictionary = WorldData.load_json("res://data/rig/cast.json").cast
	for k in all:
		if _cast.size() < n:
			_cast.append(all[k])
	_vp = SubViewport.new()
	_vp.size = Vector2i(1920, 1080)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = GRASS
	bg.size = Vector2(1920, 1080)
	_vp.add_child(bg)
	var world := Node2D.new()
	world.scale = Vector2(ZOOM, ZOOM)
	_vp.add_child(world)
	root.add_child(_vp)
	var poses := [
		{"facing": Vector2.DOWN}, {"facing": Vector2.RIGHT, "speed": 50.0, "time": 0.25},
		{"facing": Vector2.LEFT, "speed": 50.0, "time": 0.05}, {"facing": Vector2.UP},
		{"facing": Vector2.DOWN, "sit": {"pose": "sit", "face": Vector2.DOWN}},
		{"facing": Vector2.RIGHT, "sit": {"pose": "sit", "face": Vector2.RIGHT}},
		{"facing": Vector2.RIGHT, "sit": {"pose": "lie", "face": Vector2.LEFT}},
	]
	for si in STYLES.size():
		for ci in _cast.size():
			var sheet := RigSheets.acquire(_cast[ci], STYLES[si])
			_sheets.append(sheet)
			for pi in poses.size():
				var a := _Actor.new()
				a.sheet = sheet
				a.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if sheet.smooth else CanvasItem.TEXTURE_FILTER_NEAREST
				a.params = poses[pi]
				a.position = Vector2(14 + (ci * poses.size() + pi) * 15 % 620, 60 + si * 68 + ((ci * poses.size() + pi) * 15 / 620) * 34)
				world.add_child(a)
				sheet.changed.connect(a.queue_redraw)


func _process(_delta: float) -> bool:
	_frames += 1
	if RigSheets.busy() or _frames < 20:
		_frames = mini(_frames, 15) if RigSheets.busy() else _frames
		return false
	_vp.get_texture().get_image().save_png(_out.path_join("rig_sheets_game.png"))
	for st in STYLES:
		var s: RigSheets.Sheet = _sheets[STYLES.find(st) * _cast.size()]
		s.texture.get_image().save_png(_out.path_join("rig_sheet_%s.png" % st))
	print("RIG_SHEETS ", _out)
	return true
