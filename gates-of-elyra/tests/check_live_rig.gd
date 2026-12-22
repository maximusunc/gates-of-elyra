extends SceneTree
## Checks the live companion's picture against the baker's (docs/3d-character-rigs-plan.md, "Drawn live"): the same
## poses drawn by the graphics chip (LiveRig) and by tools/rig3d/bake_pals.py must come out the same, pixel for pixel.
## Run through tools/rig3d/check_live.py, which does both halves and compares; it needs a real renderer:
##
##   godot --path gates-of-elyra --script res://tests/check_live_rig.gd -- <kind> <out_dir>
##
## Writes <out_dir>/<kind>_live_<coat>.png: the walk's frames across, the five facings down, in the live picture's own
## cell. It asks for each pose and reads the picture back once that same frame has been drawn, so a chain that finished a
## frame late would show the pose before and fail. A facing that turns its head in the sheet (the third number of its
## entry in "facings") turns it here too, by the same dial. Also checks that the feet stand where the rig says they do.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <kind> <out_dir>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[1])
	var rig := LiveRig.make(args[0])
	if rig == null:
		printerr("no live model of '%s'" % args[0])
		quit(1)
		return
	root.add_child(rig)
	var cell := rig.kind.cell
	var frames := rig.kind.walk_frames
	var rest := PackedFloat32Array()
	rest.resize(LivePose.COUNT)
	var facings: Array = rig.kind.data["facings"]   # the sheet's rows, down round to up
	var fails := 0
	for coat in (rig.kind.data["variants"] as Array).size():
		rig.set_coat(coat)
		var sheet := Image.create(cell * frames, cell * facings.size(), false, Image.FORMAT_RGBA8)
		for r in facings.size():
			var heading := posmod(roundi((90.0 - float(facings[r][1])) * LiveRig.HEADINGS / 360.0), LiveRig.HEADINGS)
			var pose := rest.duplicate()
			pose[LivePose.HEAD_YAW] = float(facings[r][2]) if (facings[r] as Array).size() > 2 else 0.0
			for f in frames:
				rig.show_pose(pose, heading, 1.0, f)
				await RenderingServer.frame_post_draw
				var img := rig.texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				sheet.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i(f * cell, r * cell))
		sheet.save_png(args[1].path_join("%s_live_%d.png" % [args[0], coat]))
	var measured := []
	for h in LiveRig.HEADINGS:
		rig.show_pose(rest, h, 0.0, 0)
		await RenderingServer.frame_post_draw
		var img := rig.texture().get_image()
		var low := PalView.lowest_solid(img, Rect2i(0, 0, cell, cell)) - (cell - rig.kind.foot)
		measured.append(low)
		if float(low) != rig.foot_gap(h):
			fails += 1
	if fails == 0:
		print("feet: on the ground, all %d ways" % LiveRig.HEADINGS)
	else:
		print("feet: %d ways stand off the ground; its \"gaps\" should be %s" % [fails, measured])
	quit(1 if fails > 0 else 0)
