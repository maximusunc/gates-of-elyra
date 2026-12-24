extends SceneTree
## Dev tool for the CREATOR SCREEN (player revamp step 5): screenshot every tab, then the colour picker, with a
## sample look. The screen is shown on its own (no world, no server). Needs a real renderer, e.g.:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_creator.gd -- <out_dir> [pixel]
## Prints how many frames each tab's pictures took to build.

var _out := "user://"
var _screen: CreatorScreen
var _frames := 0
var _step := 0
var _wait := 0
var _tab := 0
var _style := "soft"


func _process(_delta: float) -> bool:
	_frames += 1
	if _screen == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		if args.size() > 1:
			_style = args[1]
		var ui := CanvasLayer.new()
		root.add_child(ui)
		_screen = CreatorScreen.new()
		_screen.setup({ "style": _style, "hair": "curly", "hair_color": "#3a2a4a", "top": "overalls", "top_color": "#3f8c86", "glasses": "#2f2a2a" })
		ui.add_child(_screen)
		return false
	if _frames < 4 or PlayerSheets.busy():
		_wait += 1
		return false
	# every still built: let them reach the screen, then take the picture
	_step += 1
	if _step < 4:
		return false
	_step = 0
	var n := LookEditor.tabs().size()
	if _tab < n:
		print("tab %s: pictures built over %d frames" % [LookEditor.tabs()[_tab].id, _wait])
		_shot("creator_%s_%s" % [_style, LookEditor.tabs()[_tab].id])
		_tab += 1
		_wait = 0
		if _tab < n:
			_screen._show_tab(_tab)
		else:
			_screen._open_picker("top_color")
		return false
	_shot("creator_%s_picker" % _style)
	return true


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)
