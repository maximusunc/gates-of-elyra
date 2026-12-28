extends SceneTree
## Pictures of the Hollow Fire in pillows (tools/softwood/demo): xvfb-run godot --path . -s tests/shot_pillow_fire.gd -- <dir> [which,...] [times bigger] [bare]
var demo: Node
var out := ""
var n := 0
const ALL := { "a": [Vector2(236, 850), 0], "b": [Vector2(300, 742), 1], "c": [Vector2(120, 912), 2], "d": [Vector2(470, 700), 4], "sit": [Vector2(191, 815), 0] }
const EACH := 30
const WALK := [Vector2(150, 905), Vector2(330, 880), Vector2(420, 850), Vector2(400, 790), Vector2(330, 760), Vector2(300, 850), Vector2(170, 850)]
var want: Array = ALL.keys()
func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1:
		want = Array(OS.get_cmdline_user_args()[1].split(","))
	root.size = Vector2i(1280, 720)
	demo = load("res://tools/softwood/demo/demo.tscn").instantiate()
	root.add_child(demo)
func _process(_d: float) -> bool:
	n += 1
	if want.has("walk"):
		if n <= 20:
			return false          # round and about, to see the footprints
		var along := (n - 20) * 3.0
		for k in WALK.size() - 1:
			var far: float = WALK[k].distance_to(WALK[k + 1])
			if along <= far:
				var p: Vector2 = WALK[k].lerp(WALK[k + 1], along / far)
				demo.world._player.position = p
				demo.world._companion.position = p + Vector2(-26, 14)
				demo.world._camera.snap_to(Vector2(300, 830))
				return false
			along -= far
		demo.world.get_node("UI").visible = false
		if along > 60.0:
			root.get_texture().get_image().save_png(out + "/walk.png")
			return true
		return false
	var i := (n - 20) / EACH
	if n < 20 or i >= want.size():
		return n > 20
	var s: Array = ALL[want[i]]
	if (n - 20) % EACH == 0:
		demo.wear(s[1])
		demo.world._player.position = s[0] + Vector2(0, 8 if want[i] != "sit" else 0)
		demo.world._companion.position = s[0] + Vector2(34, 6)
		demo.world._camera.snap_to(s[0])
		if OS.get_cmdline_user_args().size() > 2:
			root.size = Vector2i(1280, 720) * int(OS.get_cmdline_user_args()[2])
		if want[i] == "sit":
			demo.world._player.refresh_seat()
	demo.world.get_node("UI").visible = not OS.get_cmdline_user_args().has("bare")
	if (n - 20) % EACH == EACH - 1:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, want[i]])
	return false
