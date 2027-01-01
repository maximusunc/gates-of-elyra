extends SceneTree
## Pictures of Loftreach in oils (tools/oilpaint/demo): xvfb-run godot --path . --fixed-fps 30 -s tests/shot_oil_green.gd -- <dir> [name:x,y,...]
## At each place you walk in from the left for a second, then stand; a picture a second and a half after you've stopped. A name starting "walk" is taken on the move.
var demo: Node
var out := ""
var n := 0
var spots: Array = []
const EACH := 75
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	for s in (a.slice(1) if a.size() > 1 else ["green:150,915", "behind:300,895", "bridge:-60,705", "walk:230,800"]):
		spots.append([s.get_slice(":", 0), Vector2(float(s.get_slice(":", 1).get_slice(",", 0)), float(s.get_slice(",", 1)))])
	demo = load("res://tools/oilpaint/demo/demo.tscn").instantiate()
	root.add_child(demo)
func _process(_d: float) -> bool:
	n += 1
	if n < 90:
		return false
	var k := (n - 90) / EACH
	if k >= spots.size():
		return true
	var t := (n - 90) % EACH
	var p: Vector2 = spots[k][1] - Vector2(62, 0) * maxf(1.0 - t / 30.0, 0.0)
	if t <= 30:
		demo.world._player.position = p
		demo.world._companion.position = p + Vector2(-30, 8)
		if t == 0:
			demo.world._camera.snap_to(p)
	if t == (26 if String(spots[k][0]).begins_with("walk") else EACH - 2):
		root.get_texture().get_image().save_png("%s/oil_%s.png" % [out, spots[k][0]])
	return false
