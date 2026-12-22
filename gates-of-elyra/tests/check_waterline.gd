extends SceneTree
## Is Ebbmere's painted waterline where the water is? Draws the sea alone (the real TideLayer, its foam turned magenta and
## the wet sand black) at several tides, finds the outer edge of the foam, and measures how far each point of it lies from
## the line where TideField says the water starts. Needs a real renderer (not --headless):
##   xvfb-run -a godot --path gates-of-elyra --script res://tests/check_waterline.gd
## Fails if the edge is more than 4 px out on average anywhere, or if 1 point in 20 is more than 8 px out.

const SIZE := Vector2i(900, 600)
const VIEWS := [Vector2(-500, 480), Vector2(1330, -196), Vector2(-700, 0), Vector2(300, 150), Vector2(0, -350)]
const LEVELS := [0.36, 0.45, 0.55, 0.65, 0.74, 0.78]
const FAR := 40

var _started := false


func _process(_d: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	var spec := WorldData.load_json("res://tests/world_fixtures/ebbmere.json")
	var tide: Dictionary = (spec["tide"] as Dictionary).duplicate(true)
	tide["look"]["foam"] = [1, 0, 1]
	var field := TideField.from_spec(tide["field"], float(tide["deep_elev"]))
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sea := TideLayer.new()
	vp.add_child(sea)
	sea.setup(tide, field, Callable())
	for c in ["wet_col", "sky_col", "blush_col"]:
		(sea.material as ShaderMaterial).set_shader_parameter(c, Color.BLACK)
	var cam := Camera2D.new()
	vp.add_child(cam)
	cam.make_current()
	var bad := 0
	var seen := 0
	for at in VIEWS:
		for l in LEVELS:
			cam.position = at
			sea.set_level(l)
			for _i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var offs := _measure(vp.get_texture().get_image(), at, field, l)
			if offs.size() < 60:
				continue
			seen += 1
			offs.sort()
			var mean := 0.0
			for o in offs:
				mean += o
			mean /= offs.size()
			var p95: float = offs[int(offs.size() * 0.95)]
			var ok := mean <= 4.0 and p95 <= 8.0
			bad += 0 if ok else 1
			print("%s %s level %.2f: %d points, mean %.1f px, 95%% within %.0f px" % ["ok  " if ok else "FAIL", at, l, offs.size(), mean, p95])
	print("WATERLINE ", "PASSED" if bad == 0 and seen > 8 else "FAILED", " (%d views with an edge in them)" % seen)
	quit(1 if bad or seen <= 8 else 0)


static func _foam(img: Image, x: int, y: int) -> bool:
	var c := img.get_pixel(x, y)
	return c.r > 0.55 and c.b > 0.55 and c.g < 0.45


## For each foam pixel with bare (dark) sand beside it: the distance to the nearest px where wet and dry meet.
func _measure(img: Image, at: Vector2, field: TideField, level: float) -> Array:
	var org := at - Vector2(SIZE) * 0.5
	var out: Array = []
	for y in range(FAR, SIZE.y - FAR, 3):
		for x in range(FAR, SIZE.x - FAR):
			if not _foam(img, x, y):
				continue
			var edge := Vector2.ZERO
			for d in [Vector2i(1, 0), Vector2i(-1, 0)]:
				var c := img.get_pixel(x + d.x * 2, y)
				if c.r < 0.3 and c.g < 0.3 and c.b < 0.3:
					edge = Vector2(d)
			if edge == Vector2.ZERO:
				continue
			var p := org + Vector2(x, y)
			var wet := field.elev_at(p) < level
			var best := float(FAR)
			for r in FAR:
				for k in 16:
					if (field.elev_at(p + Vector2.from_angle(k * TAU / 16.0) * r) < level) != wet:
						best = r
						break
				if best < FAR:
					break
			out.append(best)
	return out
