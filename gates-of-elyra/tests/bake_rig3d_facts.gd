extends SceneTree
## Renders the player's 3D model as FACTS for the smooth styles (docs/player-3d-look-plan.md, "One model, five styles").
## Run by tools/rig3d/styles.py, which finishes the facts in each style; run it by hand only to look:
##
##   godot --path gates-of-elyra --script res://tests/bake_rig3d_facts.gd -- <kind.json> <out_dir> <job.json>
## (it needs a real renderer: on Linux without a screen, wrap it in xvfb-run -a -s "-screen 0 1280x720x24")
##
## <kind.json> is data/rig3d/player.json, as bake_rig3d_codes.gd reads it. <job.json>:
##   { "columns": [["idle", 0], ...],  "bodies": { "soft": {"headk": 1.0, "hk": 1.0, "look": {"height": 1.2, ...}}, ... } }
##   and, if the bodies aren't named after their styles, "styles": the faces to draw. Per body: a style's own proportions, and the look of the player to draw (its sliders, hair and ears: PlayerBody)
## Writes, per body, <name>.what.png (which part, how far away) and <name>.turn.png (which way the surface faces, from the camera), one cell per facing (rows) and column at K times the
## sheet's size, and <name>.json: the parts' numbers, and where the head is in every cell, which is what the drawn face
## is placed by. Also <style>.face.png, the 2D rig's own eyes, mouths and the rest in each style (RigPerson), in tiles (PlayerFace).

const K := 4
const PX_PER_UNIT := 32.0
const FPS := 24.0
const UNIT := 40.0 / 580.0 / PX_PER_UNIT                  # one of the 2D rig's units, in the model's
const HEAD := Vector3(0.0, 284.7 * 1.06, 4.0) * UNIT      # the middle of the head at rest (elyra_player.py: HEAD)
const FACE := ["eye_l", "eye_r", "mouth", "nose", "blush_l", "blush_r"]   # the model's own marks for these aren't drawn
const TILE := PlayerFace.TILE                                         # a face drawing's tile, in head units (a radius is 100)
const TILE_PX := 2                                        # ...and its pixels a head unit
const LINES_BOLDER := 1.8
const EYES_BIGGER := 1.35
const WHAT := "shader_type spatial;
render_mode unshaded, cull_back;
uniform float part;   // which part, 0.3 + 0.7 / 64 a step; how far away, in 128 steps of 3 units and then 128 of a step
void fragment() {
	float d = clamp((-VERTEX.z - 18.5) / 3.0, 0.0, 0.999) * 128.0;
	ALBEDO = vec3(0.3 + part / 64.0 * 0.7, 0.3 + floor(d) / 128.0 * 0.7, 0.3 + fract(d) * 0.7);
}"
const TURN := "shader_type spatial;
render_mode unshaded, cull_back;
void fragment() { ALBEDO = vec3(0.65) + 0.35 * normalize(NORMAL); }"
const NOTHING := "shader_type spatial;
void fragment() { discard; }"

var _vp: SubViewport
var _cam: Camera3D


class _Tris extends Node2D:
	var painter: RigPainter

	func _draw() -> void:
		if painter != null and not painter.indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), painter.indices, painter.points, painter.colors)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		printerr("usage: -- <kind.json> <out_dir> <job.json>")
		quit(2)
		return
	var kind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var out := args[1]
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	DirAccess.make_dir_recursive_absolute(out)
	await _faces(out, job.get("styles", job.bodies.keys()))

	var world := Vector2i(int(kind.cell[0]), int(kind.cell[1]))
	var px := world * int(kind.density) * K
	var elev := deg_to_rad(float(kind.elevation))
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.size = px
	root.add_child(_vp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 0.1
	_cam.far = 100.0
	_vp.add_child(_cam)
	var tall := float(world.y) / PX_PER_UNIT
	var fwd := Vector3(0, -sin(elev), -cos(elev))
	var up := Vector3(0, cos(elev), -sin(elev))
	var centre := up * (tall * 0.5 - float(kind.foot) / PX_PER_UNIT)
	_cam.size = tall
	_cam.look_at_from_position(centre - fwd * 20.0, centre, Vector3.UP)

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var model := String(kind.model)
	if doc.append_from_file(model if model.is_absolute_path() else ProjectSettings.globalize_path("res://" + model), state) != OK:
		printerr("couldn't load ", model)
		quit(1)
		return
	var scene: Node3D = doc.generate_scene(state, FPS)
	_vp.add_child(scene)
	var parts := {}
	var looks := _materials(scene, parts)
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	ap.playback_default_blend_time = 0.0
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var figure := PlayerBody.new(scene)
	var head_rest := skel.get_bone_global_rest(skel.find_bone("head"))
	var head_at := head_rest.affine_inverse() * (skel.transform.affine_inverse() * HEAD)
	var facings: Array = kind.facings
	var columns: Array = job.columns

	for body in job.bodies:
		var one: Dictionary = job.bodies[body]
		figure.set_look(one.get("look", {}), float(one.headk), float(one.hk))
		var sizes := PlayerBody.sizes(one.get("look", {}), float(one.headk))
		var sheets := []
		for i in 2:
			sheets.append(Image.create(px.x * columns.size(), px.y * facings.size(), false, Image.FORMAT_RGBA8))
		var heads := []
		for r in facings.size():
			var row := []
			for c in columns.size():
				var action: String = columns[c][0]
				skel.reset_bone_poses()
				ap.play(action)
				ap.seek(float(columns[c][1]) / FPS, true)
				ap.pause()
				figure.pose(action.begins_with("lie"))
				scene.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(facings[r][1]))), Vector3.ZERO)
				var place: Dictionary = (kind.get("place", {}) as Dictionary).get(action, {})
				if place.has("rows") and not (place.rows as Array).has(facings[r][0]):
					row.append(null)
					continue
				var shift: Array = place.get("shift", [0, 0])
				scene.position = (Vector3.RIGHT * float(shift[0]) - up * float(shift[1])) / PX_PER_UNIT
				for i in 2:
					for l in looks:
						(l[0] as MeshInstance3D).set_surface_override_material(l[1], l[2 + i])
					await RenderingServer.frame_post_draw
					await RenderingServer.frame_post_draw
					var img := _vp.get_texture().get_image()
					img.convert(Image.FORMAT_RGBA8)
					(sheets[i] as Image).blit_rect(img, Rect2i(Vector2i.ZERO, px), Vector2i(c, r) * px)
				var h := scene.transform * figure.bone("head")
				var to_head := h * head_at
				var axes := (h.basis * head_rest.basis.inverse()).orthonormalized()   # x their left, y up, z the way they look
				var per: float = 74.0 / 100.0 * UNIT * sizes.head            # one head unit, in the model's
				row.append({"at": _on(to_head, px.x), "left": _dir(axes.x * per * sizes.wide, px.x), "up": _dir(axes.y * per, px.x), "ahead": _dir(axes.z * per * sizes.wide, px.x)})
			heads.append(row)
		sheets[0].save_png(out.path_join(body + ".what.png"))
		sheets[1].save_png(out.path_join(body + ".turn.png"))
		var f := FileAccess.open(out.path_join(body + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"k": K, "cell": [px.x / K, px.y / K], "foot": kind.foot, "rows": facings.map(func(x): return x[0]),
				"columns": columns, "place": kind.get("place", {}), "parts": parts, "heads": heads}))
		f.close()
	print("bake_rig3d_facts: ", out)
	quit(0)


## Where a point is in its cell, in texels.
func _on(p: Vector3, size: float) -> Array:
	var v := _cam.global_transform.affine_inverse() * p
	return [size * (0.5 + v.x / _cam.size), size * (0.5 - v.y / _cam.size)]


## A direction in the picture (right, down, toward us), in texels.
func _dir(d: Vector3, size: float) -> Array:
	var v := _cam.global_transform.basis.inverse() * d * size / _cam.size
	return [v.x, -v.y, v.z]


## [mesh, surface, its code material, its turn material]; fills parts: a part's name -> its number in the code.
func _materials(scene: Node3D, parts: Dictionary) -> Array:
	var out := []
	var turn := ShaderMaterial.new()
	turn.shader = Shader.new()
	turn.shader.code = TURN
	var coded := Shader.new()
	coded.code = WHAT
	var nothing := ShaderMaterial.new()
	nothing.shader = Shader.new()
	nothing.shader.code = NOTHING
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var part := mi.get_active_material(i).resource_name.trim_prefix("region.")
			if part in FACE:
				out.append([mi, i, nothing, nothing])
				continue
			if not parts.has(part):
				parts[part] = parts.size() + 1
			var what := ShaderMaterial.new()
			what.shader = coded
			what.set_shader_parameter("part", float(parts[part]))
			out.append([mi, i, what, turn])
	return out


## The 2D rig's own face, a tile a feature (PlayerFace: which column is what), a row a view (front, side). Each tile's middle
## is the feature's own middle (PlayerFace.marks knows where that is on the head).
func _faces(out: String, styles: Array) -> void:
	var drawn := await draw_faces(root, styles)
	for name in drawn:
		(drawn[name] as Image).save_png(out.path_join(name + ".face.png"))


## {style: its picture}
static func draw_faces(under: Node, styles: Array) -> Dictionary:
	var out := {}
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var tris := _Tris.new()
	vp.add_child(tris)
	under.add_child(vp)
	for name in styles:
		var c := RigCanvas.new(RigParts.style(name), TILE * PlayerFace.COLUMNS, TILE * 2)
		for row in 2:
			for col in PlayerFace.COLUMNS:
				var at := Transform2D(0.0, Vector2((col + 0.5) * TILE, (row + 0.5) * TILE))
				var one := RigCanvas.new(RigParts.style(name), 300, 300)
				var middle := _draw_feature(one, row == 1, col)
				_bolder(one, col)
				for s in one.shapes:
					s.xf = at * Transform2D(0.0, -middle) * s.xf
					if s.clip != null:
						s.clip_xf = at * Transform2D(0.0, -middle) * s.clip_xf
					c.shapes.append(s)
		var p := RigPainter.new()
		p.seg_px = 1.0
		p.paint(c, Transform2D(0.0, Vector2.ONE * TILE_PX * 2.0, 0.0, Vector2.ZERO))   # twice as big, halved: smooth edges
		vp.size = Vector2i(TILE * PlayerFace.COLUMNS, TILE * 2) * TILE_PX * 2
		tris.painter = p
		tris.queue_redraw()
		for i in 3:
			await RenderingServer.frame_post_draw
		out[name] = vp.get_texture().get_image()
	vp.queue_free()
	return out


## The game shows a face about thirty pixels across, and a smile's line is half a pixel wide there. The 2D player's come out a
## whole hard pixel; shrunk smoothly they'd all but fade away. So lines on their own (mouths, shut eyes, brows) are drawn
## thicker, and the small eyes bigger. The outline of something filled in stays as it is.
static func _bolder(one: RigCanvas, col: int) -> void:
	var solid := {}
	for s in one.shapes:
		if s.filled:
			solid[s.path] = true
	for s in one.shapes:
		if s.stroked and not solid.has(s.path):
			s.width *= LINES_BOLDER
	var eyes: String = PlayerFace.EYES[col / 2] if col < PlayerFace.MOUTH else ""
	if (one.style.get("eyes", {}) as Dictionary).get(eyes, eyes) in ["dot", "calm"]:
		var fills := one.shapes.filter(func(x: RigShape) -> bool: return x.filled)
		var sum := Vector2.ZERO
		for s: RigShape in fills:
			sum += s.xf * _middle(s)
		var mid: Vector2 = sum / maxi(fills.size(), 1)
		for s: RigShape in fills:
			s.xf = Transform2D(0.0, Vector2.ONE * EYES_BIGGER, 0.0, mid * (1.0 - EYES_BIGGER)) * s.xf


## Draws one feature as the 2D rig does, in head units, and returns its middle.
static func _draw_feature(one: RigCanvas, side: bool, col: int) -> Vector2:
	var none := Transform2D.IDENTITY
	if col < PlayerFace.MOUTH:
		var eyes: String = PlayerFace.EYES[col / 2]
		var high := PlayerFace.eye_middle(eyes)
		var drawn: String = (one.style.get("eyes", {}) as Dictionary).get(eyes, eyes)
		if side:
			if eyes == "screen" and col % 2 == 0:
				one.blob(RigPath.oval(0.0, 0.0, 9.0, 12.0), RigPerson.SCREEN)
			elif eyes == "screen_shut" and col % 2 == 0:
				one.stroke(RigPath.parse("M-8,0 L8,0"), RigPerson.SCREEN, 4.0)
			if eyes.begins_with("screen"):
				return Vector2.ZERO
			if col % 2 == 0:
				RigPerson._side_eye(one, drawn, 0.0, 0.0, none)
			return Vector2(0, high - 4.0)
		RigPerson._eyes(one, drawn, none)
		var s := 1.0 if col % 2 == 0 else -1.0             # their left eye is on our right
		one.shapes.assign(one.shapes.filter(func(x: RigShape) -> bool: return signf((x.xf * _middle(x)).x) == s))
		return Vector2(38.0 * s, high)
	if col < PlayerFace.BLUSH:
		var mouth: String = PlayerFace.MOUTHS[col - PlayerFace.MOUTH]
		if mouth.begins_with("dino"):                      # along its snout
			if side:
				one.stroke(RigPath.parse("M-28,1 Q2,9 28,-9"), RigCanvas.LINE, 3.5)
				if mouth == "dino_fang":
					one.shape(RigPath.parse("M2,5 L6,15 L10,4 Z"), "#fff", null, "", true, 2.0)
			return Vector2.ZERO
		if not side:
			RigPerson._mouth(one, mouth, none)
			return Vector2(0, 46)
		if mouth == "screen":
			one.stroke(RigPath.parse("M-10,-2 Q0,6 10,-2"), RigPerson.SCREEN, 4.0)
			return Vector2.ZERO
		RigPerson._side_mouth(one, mouth, 0.0, none)
		return Vector2(0, 50)
	if col == PlayerFace.BLUSH:
		one.blob(RigPath.oval(0, 0, 16 if side else 18, 9 if side else 10), "#ef8f7e", none, 0.45)
	elif col >= PlayerFace.GLASSES:                        # their black takes the look's colour; the glass is a little white
		if col == PlayerFace.GLASSES + 2:
			if not side:
				one.stroke(RigPath.parse("M20,-2 L-20,-4"), "#000000", 3.5)
		elif not side:
			var s := 1.0 if col == PlayerFace.GLASSES else -1.0
			one.put(RigCanvas.raw(RigPath.oval(5.0 * s, 0, 24, 22), "#ffffff", none, 0.18))
			one.stroke(RigPath.oval(5.0 * s, 0, 24, 22), "#000000", 3.5)
			one.stroke(RigPath.parse("M%f,-4 Q%f,-6 %f,-7" % [-19.0 * s, -26.0 * s, -33.0 * s]), "#000000", 3.5)
		elif col == PlayerFace.GLASSES:
			one.put(RigCanvas.raw(RigPath.oval(0, 0, 16, 20), "#ffffff", none, 0.18))
			one.stroke(RigPath.oval(0, 0, 16, 20), "#000000", 3.5)
		else:
			one.stroke(RigPath.parse("M28,2 L-28,-2"), "#000000", 3.5)
	elif col < PlayerFace.NOSE:                            # a cheek's freckles, and the nose: only their shape matters
		var out := 1.0 if col == PlayerFace.FRECKLES else -1.0
		for f: Vector2 in ([Vector2(-6, -6), Vector2(4, 2), Vector2(-10, 4)] if side else [Vector2(2, -6), Vector2(-8, 2), Vector2(8, 4)]):
			if not side or out > 0.0:
				one.blob(RigPath.oval(f.x * (1.0 if side else out), f.y, 2.6, 2.6), "#000000", none, 0.8)
	elif col == PlayerFace.NOSTRILS:
		for x: float in ([0.0] if side else [-12.0, 12.0]):
			one.blob(RigPath.oval(x, 0.0, 4.0, 3.0), "#000000")
	elif not side:
		one.stroke(RigPath.parse("M2,24 Q8,34 0,36"), "#000000", 3.0)
		return Vector2(3, 30)
	return Vector2.ZERO


static func _middle(s: RigShape) -> Vector2:
	var p := RigPainter.new().flatten(s.path, Transform2D.IDENTITY)
	var sum := Vector2.ZERO
	var n := 0
	for sub in p:
		for q in sub[0]:
			sum += q
			n += 1
	return sum / maxi(n, 1)
