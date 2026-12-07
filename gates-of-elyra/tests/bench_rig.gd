extends SceneTree
## Measures the rig's CPU cost per pose: building the shapes (RigPerson) and turning them into triangles
## (RigPainter), per style. Run: godot --headless --path gates-of-elyra --script res://tests/bench_rig.gd

const SEG := 1.5

func _init() -> void:
	var cast: Dictionary = WorldData.load_json("res://data/rig/cast.json").cast
	for st in ["soft", "pixel", "button", "storybook", "inked"]:
		var build_us := 0
		var paint_us := 0
		var tris := 0
		var n := 0
		var scale := 40.0 / 580.0 * (1.0 if st == "pixel" else 2.0)
		for name in cast:
			var look: Dictionary = cast[name]
			for i in 11:
				var t0 := Time.get_ticks_usec()
				var c: RigCanvas
				if i < 8:
					c = RigPerson.side(look, st, i / 8.0)
				elif i == 8:
					c = RigPerson.front(look, st)
				elif i == 9:
					c = RigPerson.front(look, st, -1.0, false, "sit")
				else:
					c = RigPerson.side(look, st, 0.0, "lie")
				var t1 := Time.get_ticks_usec()
				var p := RigPainter.new()
				p.seg_px = SEG
				p.pattern_min_px = 3.0
				p.paint(c, Transform2D(0, Vector2(scale, scale), 0, Vector2.ZERO))
				var t2 := Time.get_ticks_usec()
				build_us += t1 - t0
				paint_us += t2 - t1
				tris += p.triangle_count()
				n += 1
		print("%-9s build %5.2f ms  paint %5.2f ms  tris %d  (per pose, %d poses)" % [st, build_us / 1000.0 / n, paint_us / 1000.0 / n, tris / n, n])
	quit()
