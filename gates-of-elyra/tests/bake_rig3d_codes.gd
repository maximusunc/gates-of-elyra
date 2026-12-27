extends SceneTree
## Renders a 3D model's CODE sheet for the pixel look (docs/3d-character-rigs-plan.md, Phases 1b and 3). Run by
## tools/rig3d/bake_pals.py, which turns the code into the game's sprite sheets; run it by hand only to look:
##
##   godot --path gates-of-elyra --script res://tests/bake_rig3d_codes.gd -- <kind.json> <out_dir>
## (it needs a real renderer: on Linux without a screen, wrap it in xvfb-run -a -s "-screen 0 1280x720x24")
##
## <kind.json> (data/rig3d/) names the model, the cell size and its density, where the feet stand in the cell, the
## camera's elevation, the facings (the model turns; the camera and the light don't; a facing may also turn its head,
## below, and "turns" says which way a pose is seen instead: {action: {facing: degrees}}) and the columns (actions and
## their frame counts). Writes <out_dir>/<kind>.codes.png, one cell per facing (rows) and frame (columns) at K times the
## sheet's size, and <kind>.codes.json, which says what each tone index in it is.
##
## The code, per texel, is assets/rig3d_code.gdshader's: which TONE it is (a region's base, or its shade on the side away
## from the light), how far it is from the camera, and its weight in the vote down to 1x.

## A kind with a "finish" (the smooth look the players' Soft style has) is rendered as FACTS instead, as the player is by
## bake_rig3d_facts.gd: <kind>.what.png (which region, and how far away, finely) and <kind>.turn.png (which way it faces).

const Facts := preload("res://tests/bake_rig3d_facts.gd")
const K := 4                  # texels a sheet pixel in the code
const PX_PER_UNIT := 32.0     # the Blender convention (tools/rig3d/blender/elyra_rig3d.py)
const FPS := 24.0             # Blender's frame rate: frame N is at N / 24 s
const LIGHT := Vector3(-0.55, 0.75, 0.5)   # toward the light: from the screen's upper left, in front

var _vp: SubViewport
var _cam: Camera3D
var _code: Shader
var _tone_step := 0.035       # how far apart two tones are in the code


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <kind.json> <out_dir>")
		quit(2)
		return
	var kind_path := _abs(args[0])
	var out := args[1]
	DirAccess.make_dir_recursive_absolute(out)
	var kind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(kind_path))
	if kind == null or kind.is_empty():
		printerr("couldn't read ", kind_path)
		quit(1)
		return
	var name := kind_path.get_file().get_basename()

	_code = load("res://assets/rig3d_code.gdshader")   # the live companion writes the same codes (LiveRig)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 0.1
	_cam.far = 100.0
	_vp.add_child(_cam)

	# The cell is in GAME pixels (how much of the world it covers); density is sheet pixels per game pixel.
	var world := Vector2i(int(kind.cell[0]), int(kind.cell[1]))
	var density := int(kind.get("density", 1))
	var px := world * density * K
	_vp.size = px
	_aim(float(world.y) / PX_PER_UNIT, float(kind.foot) / PX_PER_UNIT, deg_to_rad(float(kind.elevation)))

	var scene := _load(_abs(kind.model))
	if scene == null:
		quit(1)
		return
	_vp.add_child(scene)
	if kind.has("sheets"):        # the player has too many parts for that
		_tone_step = 0.7 / 64.0
	var tones := _dress(scene, kind.tones)
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	ap.playback_default_blend_time = 0.0
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var figure: PlayerBody = null
	if kind.has("sheets"):    # the player: whose body, hair and clothes to draw them with (the starter's, if it doesn't say)
		figure = PlayerBody.new(scene)
		figure.set_look(kind.get("look", {}))

	var columns := []
	for c in kind.columns:
		if not ap.has_animation(c[0]):
			printerr("the model has no '%s' action (it has %s)" % [c[0], ap.get_animation_list()])
			quit(1)
			return
		for i in int(c[1]):
			columns.append([c[0], i])
	var facings: Array = kind.facings
	var smooth: Array = _facts(scene, kind.tones) if kind.has("finish") else []
	var sheets: Array[Image] = []
	for i in (2 if kind.has("finish") else 1):
		sheets.append(Image.create(px.x * columns.size(), px.y * facings.size(), false, Image.FORMAT_RGBA8))
	for r in facings.size():
		var look := float(facings[r][2]) if (facings[r] as Array).size() > 2 else 0.0
		for c in columns.size():
			# Back to rest first: Blender's exporter leaves out a pose whose bones never leave rest, and a pose only
			# sets the bones it moves, so without this the last pose would linger.
			skel.reset_bone_poses()
			ap.play(columns[c][0])
			ap.seek(float(columns[c][1]) / FPS, true)
			ap.pause()
			var turned: Dictionary = (kind.get("turns", {}) as Dictionary).get(columns[c][0], {})   # a pose may be seen from its own best side
			scene.rotation.y = deg_to_rad(float(turned.get(facings[r][0], facings[r][1])))
			_look(skel, kind, look)
			if figure != null:
				figure.pose(String(columns[c][0]).begins_with("lie"))
			var place: Dictionary = (kind.get("place", {}) as Dictionary).get(columns[c][0], {})
			if place.has("rows") and not (place.rows as Array).has(facings[r][0]):
				continue   # nobody is ever seen this way: left empty
			var shift: Array = place.get("shift", [0, 0])
			scene.position = _across_the_picture(float(shift[0]), float(shift[1]), deg_to_rad(float(kind.elevation)))
			for i in sheets.size():
				for l in smooth:
					(l[0] as MeshInstance3D).set_surface_override_material(l[1], l[2 + i])
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw   # two frames: make sure the skin has caught up
				var img := _vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				sheets[i].blit_rect(img, Rect2i(Vector2i.ZERO, px), Vector2i(c, r) * px)
	for i in sheets.size():
		sheets[i].save_png(out.path_join(name + ([".what.png", ".turn.png"][i] if kind.has("finish") else ".codes.png")))
	var meta := {"cell": [world.x * density, world.y * density], "density": density, "k": K, "rows": facings.map(func(f): return f[0]), "columns": columns, "tones": tones, "tone_step": _tone_step}
	var f := FileAccess.open(out.path_join(name + ".codes.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()
	print("bake_rig3d_codes: ", out.path_join(name), " ", sheets[0].get_size())
	quit(0)


## How far to move the model so its picture moves right and down by so many game pixels (a pose sits in its cell where the
## game's seats expect it).
func _across_the_picture(right: float, down: float, elev: float) -> Vector3:
	return (Vector3.RIGHT * right - Vector3(0, cos(elev), -sin(elev)) * down) / PX_PER_UNIT


## Turns its head `degrees` to its own left, over the pose, the way the live companion does (LiveRig): each bone that
## answers the dial "head_yaw" takes its share, about the model's own upright.
func _look(skel: Skeleton3D, kind: Dictionary, degrees: float) -> void:
	if degrees == 0.0:
		return
	var bones: Dictionary = kind.live.bones
	for bone in bones:   # parents first, so each one's turn carries the next
		var share := float((bones[bone].get("yaw", {}) as Dictionary).get("head_yaw", 0.0))
		if share == 0.0:
			continue
		var i := skel.find_bone(bone)
		var over := skel.get_bone_global_pose(skel.get_bone_parent(i)).basis.get_rotation_quaternion()
		var turn := Quaternion(Vector3.UP, deg_to_rad(degrees * share))
		skel.set_bone_pose_rotation(i, (over.inverse() * turn * over * skel.get_bone_pose_rotation(i)).normalized())


func _abs(p: String) -> String:
	if p.begins_with("res://") or p.begins_with("user://"):
		return ProjectSettings.globalize_path(p)
	if p.is_absolute_path():
		return p
	return ProjectSettings.globalize_path("res://" + p)


func _load(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(path, state)
	if err != OK:
		printerr("couldn't load ", path, " (", err, ")")
		return null
	return doc.generate_scene(state, FPS)   # its poses at Blender's own frames (30 a second by default, which blurs them)


## Orthographic, looking down by `elev`, its view `cell` units tall, with the origin (the feet) `foot` units above
## the view's bottom edge, centred across.
func _aim(cell: float, foot: float, elev: float) -> void:
	_cam.size = cell
	var fwd := Vector3(0, -sin(elev), -cos(elev))
	var up := Vector3(0, cos(elev), -sin(elev))
	var centre := up * (cell * 0.5 - foot)
	_cam.look_at_from_position(centre - fwd * 20.0, centre, Vector3.UP)


## [mesh, surface, its "what" material, its "turn" material], with each region numbered as _dress numbers it.
func _facts(scene: Node3D, regions: Dictionary) -> Array:
	var out := []
	var coded := Shader.new()
	coded.code = Facts.WHAT
	var turn := ShaderMaterial.new()
	turn.shader = Shader.new()
	turn.shader.code = Facts.TURN
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var what := ShaderMaterial.new()
			what.shader = coded
			what.set_shader_parameter("part", float(regions.keys().find(mi.mesh.surface_get_material(i).resource_name.trim_prefix("region.")) + 1))
			out.append([mi, i, what, turn])
	return out


## Gives every surface the code shader for its region and returns the tone table: index -> {region, role,
## priority, line, self_lines, line_step}. A region with a shade gets two indices (its base, then its shade, whose line is the outline).
func _dress(scene: Node3D, regions: Dictionary) -> Dictionary:
	var tones := {}
	var index_of := {}
	var k := 1
	for region in regions:
		var t: Dictionary = regions[region]
		var shade: String = t.get("shade", "")
		index_of[region] = [k, k + 1 if shade != "" else k]
		var own_lines: bool = t.get("self_lines", false)
		tones[str(k)] = {"region": region, "role": t.role, "priority": int(t.get("priority", 1)),
			"line": t.get("line", "outline"), "self_lines": own_lines, "line_step": float(t.get("line_step", 0.0))}
		k += 1
		if shade != "":
			tones[str(k)] = {"region": region, "role": shade, "priority": int(t.get("priority", 1)), "line": "outline",
				"self_lines": own_lines, "line_step": float(t.get("line_step", 0.0))}
			k += 1
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			var region := src.resource_name.trim_prefix("region.") if src != null else ""
			if not regions.has(region):
				printerr("a surface of '%s' is region '%s', which the kind's tones don't list" % [mi.name, region])
			var t: Dictionary = regions.get(region, {})
			var idx: Array = index_of.get(region, [0, 0])
			var mat := ShaderMaterial.new()
			mat.shader = _code
			mat.set_shader_parameter("base_index", float(idx[0]))
			mat.set_shader_parameter("shade_index", float(idx[1]))
			mat.set_shader_parameter("shade_below", float(t.get("shade_below", -2.0)))
			mat.set_shader_parameter("tone_step", _tone_step)
			mat.set_shader_parameter("priority", float(t.get("priority", 1)))
			mat.set_shader_parameter("light_dir", LIGHT.normalized())
			mi.set_surface_override_material(i, mat)
	return tones
