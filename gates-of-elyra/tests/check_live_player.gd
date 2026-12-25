extends SceneTree
## Draws the live player's sheets (PlayerSheets) and saves them, to compare with the slower Python finish they copy
## (tools/rig3d/check_player.py runs this and compares) or just to look at. Needs a real renderer:
##
##   godot --path gates-of-elyra --script res://tests/check_live_player.gd -- <out_dir> <job.json>
##
## <job.json>: [{"name": "tall_soft", "look": {...}, "style": "soft", "size": "full"}, ...]
## Writes <name>.png, one whole sheet each, and <name>.colours.json, the colours Pixel worked out from the look. Shots of
## different sheets are drawn in turn, so one that landed in another's sheet, or a frame late, would show.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <out_dir> <job.json>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	var job: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var sheets := []
	for one in job:
		sheets.append(PlayerSheets.acquire(one.look, one.style, one.get("size", "full")))
		var f := FileAccess.open(args[0].path_join(String(one.name) + ".colours.json"), FileAccess.WRITE)
		var colours := PlayerStudio.pixel_colours(PlayerLook.drawable(one.look))
		for role in colours:
			colours[role] = "#" + (colours[role] as Color).to_html(false)
		f.store_string(JSON.stringify(colours))
	await process_frame
	await process_frame
	# one shot each, round and round
	var node := PlayerSheets._node
	node._rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0].plan.shots.find(a[1]) < b[0].plan.shots.find(b[1]))
	while PlayerSheets.busy():
		await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for i in sheets.size():
		var img: Image = (sheets[i] as PlayerSheets.Sheet).texture.get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(args[0].path_join(String(job[i].name) + ".png"))
	print("check_live_player: ", sheets.size(), " sheets")
	quit(0)
