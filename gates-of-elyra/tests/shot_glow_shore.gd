extends SceneTree
## Pictures of the glowing Nocthollow (tools/nightlight/demo): xvfb-run godot --path . --fixed-fps 30 -s tests/shot_glow_shore.gd -- <dir> [seconds,...] [x,y] [friend]
## You walk in from the west for two seconds, then stand; a picture at each of the seconds given. "friend": they're there too.
var demo: Node
var out := ""
var n := 0
var at := [1.5, 8.0]
var spot := Vector2(-352, -238)
var friend := false
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if a.size() > 1:
		at = Array(a[1].split(",")).map(func(v: String) -> float: return float(v))
	if a.size() > 2:
		spot = Vector2(float(a[2].get_slice(",", 0)), float(a[2].get_slice(",", 1)))
	friend = a.size() > 3
	demo = load("res://tools/nightlight/demo/demo.tscn").instantiate()
	root.add_child(demo)
func _process(_d: float) -> bool:
	n += 1
	if n == 8 and not friend:
		demo.friend(false)
	if n < 40:
		return false
	var t := (n - 40) / 30.0
	var p := spot + Vector2(-62, 5) * maxf(2.0 - t, 0.0)
	if t <= 2.0:
		demo.world._player.position = p
		demo.world._companion.position = p + Vector2(-30, 8)
		if n == 40:
			demo.world._camera.snap_to(p)
	for i in at.size():
		if n == 40 + roundi(at[i] * 30.0):
			root.get_texture().get_image().save_png("%s/shore_%d.png" % [out, i])
	return t > at.max() + 0.2
