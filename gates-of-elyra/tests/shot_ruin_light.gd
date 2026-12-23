extends SceneTree
## Pictures of the test Gallery painted by light (ruin_light/), to look at; not a test. Needs a renderer:
##   xvfb-run godot --path . --resolution 1920x1080 --script res://tests/shot_ruin_light.gd -- <dir> [scenes: start walk dark behind water all]
const SCENES := {
	"start": [Vector2(-1.1, -2.6), Vector2(0.7, -3.2), Vector2(0.5, 1), Vector2(1, 0.2), []],
	"walk": [Vector2(2.6, -1.6), Vector2(4.3, -1.2), Vector2(1, 0), Vector2(1, 0), []],
	"dark": [Vector2(-6.4, -0.6), Vector2(-3.4, -1.9), Vector2(1, 0.5), Vector2(1, 0), [0, 3, 6]],
	"behind": [Vector2(1.2, 1.5), Vector2(-5.1, 1.5), Vector2(0, -1), Vector2(-1, 0), []],
	"water": [Vector2(4.2, -2.2), Vector2(5.6, -2.9), Vector2(0, 1), Vector2(1, 0.3), []],
	"all": [Vector2(-3.4, -8.6), Vector2(-1.8, -8.9), Vector2(-1, 1), Vector2(1, 0), []],
}
var _n := 0
var _room: Node
var _list: Array
var _dir := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[0]
	_list = Array(a.slice(1)) if a.size() > 1 else SCENES.keys()

func _process(_d: float) -> bool:
	_n += 1
	if _n == 1:
		_room = load("res://ruin_light/gallery_test.tscn").instantiate()
		root.add_child(_room)
		_room.set_process(false)
		return false
	var k := (_n - 2) / 4
	if k >= _list.size():
		quit()
		return true
	var s: Array = SCENES[_list[k]]
	if (_n - 2) % 4 == 0:
		_room.you = s[0]; _room.fox = s[1]; _room.you_face = s[2]; _room.fox_face = s[3]
		_room.t = 3.0
		for i in 8:
			var on: float = 1.0 if i in [0, 1, 3, 6] or _list[k] == "all" else 0.0
			_room.lit[i] = 0.0 if i in s[4] else on
			_room.now[i] = _room.lit[i]
		if _list[k] == "walk":
			_room.stride = 0.1; _room.trot = 0.3; _room.you_v = Vector2(4, 0); _room.fox_v = Vector2(4, 0)
		else:
			_room.you_v = Vector2.ZERO; _room.fox_v = Vector2.ZERO
		_room._tick(0.0)
	elif (_n - 2) % 4 == 3:
		root.get_texture().get_image().save_png("%s/light_%s.png" % [_dir, _list[k]])
		print("SHOT ", _list[k])
	return false
