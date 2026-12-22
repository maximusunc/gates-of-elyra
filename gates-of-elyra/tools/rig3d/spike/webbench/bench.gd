extends Node
## Times the 3D spike's sheet rendering in a web build (or anywhere): a whole person sheet (30 poses) and a whole
## fox sheet (125 poses), Soft at 2x, antialiased two ways: 4x MSAA at the sheet's size, or drawn 4x larger
## (oversampled). One frame per pose, as a real renderer would. Prints one line: BENCH {json}.

const PX_PER_UNIT := 32.0
const FPS := 24.0
const LIGHT := Vector3(-0.55, 0.75, 0.5)
const PALETTES := {
	"person": {"skin": "#eec3a1", "hair": "#7a4a2e", "top": "#c9603d", "bottom": "#4f6a8a",
		"shoes": "#6b4630", "accent": "#f4e6cc", "eyes": "#2a2030", "face": "#eec3a1"},
	"fox": {"coat": "#d86a2a", "dark": "#7a3416", "cream": "#f6e3c4", "eyes": "#2a1a14", "nose": "#2a1a14"},
}
var MODELS := {
	"person": {"file": "res://person.bin", "cell": 40, "foot": 3, "facings": [0.0, 90.0, 180.0],
		"poses": [["stand", 0], ["walk", 0], ["walk", 1], ["walk", 2], ["walk", 3], ["walk", 4], ["walk", 5],
			["walk", 6], ["walk", 7], ["sit", 0]]},
	"fox": {"file": "res://fox.bin", "cell": 32, "foot": 5, "facings": [0.0, 45.0, 90.0, 135.0, 180.0]},
}

var _toon: Shader
var _hull: Shader
var _face: Texture2D
var _vp: SubViewport
var _cam: Camera3D


func _ready() -> void:
	var fox_poses := [["stand", 0]]
	for i in 8:
		fox_poses.append(["trot", i])
	for i in 16:
		fox_poses.append(["idle", i])
	MODELS.fox["poses"] = fox_poses
	_toon = Shader.new()
	_toon.code = TOON
	_hull = Shader.new()
	_hull.code = HULL
	_face = ImageTexture.create_from_image(_png("res://face.bin"))
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_vp.add_child(_cam)
	var view := TextureRect.new()   # show the viewport, so the page has something to look at
	view.texture = _vp.get_texture()
	add_child(view)
	await get_tree().process_frame
	var out := {"adapter": RenderingServer.get_video_adapter_name(), "runs": []}
	for model in ["person", "fox"]:
		for mode in ["msaa4", "ss4"]:
			out.runs.append(await _sheet(model, mode))
	print("BENCH " + JSON.stringify(out))


func _png(path: String) -> Image:
	var img := Image.new()
	img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	return img


func _sheet(model: String, mode: String) -> Dictionary:
	var m: Dictionary = MODELS[model]
	var ss := 4 if mode == "ss4" else 1
	var px := int(m.cell) * 2 * ss
	_vp.size = Vector2i(px, px)
	_vp.msaa_3d = Viewport.MSAA_4X if mode == "msaa4" else Viewport.MSAA_DISABLED
	var cell := float(m.cell) / PX_PER_UNIT
	var foot := float(m.foot) / PX_PER_UNIT
	var e := deg_to_rad(20.0)
	_cam.size = cell
	var fwd := Vector3(0, -sin(e), -cos(e))
	var up := Vector3(0, cos(e), -sin(e))
	var centre := up * (cell * 0.5 - foot)
	_cam.look_at_from_position(centre - fwd * 20.0, centre, Vector3.UP)

	var t_load := Time.get_ticks_usec()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_buffer(FileAccess.get_file_as_bytes(m.file), "", state)
	var scene: Node3D = doc.generate_scene(state)
	_vp.add_child(scene)
	_dress(scene, model)
	var load_us := Time.get_ticks_usec() - t_load
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	ap.playback_default_blend_time = 0.0
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]

	var pose_us: Array = []
	var frame_us: Array = []
	var first_us := 0
	var t_sheet := Time.get_ticks_usec()
	for facing in m.facings:
		scene.rotation = Vector3(0, deg_to_rad(facing), 0)
		for p in m.poses:
			var t0 := Time.get_ticks_usec()
			skel.reset_bone_poses()
			if ap.has_animation(p[0]):
				ap.play(p[0])
				ap.seek(float(p[1]) / FPS, true)
				ap.pause()
			pose_us.append(Time.get_ticks_usec() - t0)
			var t1 := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var dt := Time.get_ticks_usec() - t1
			if first_us == 0:
				first_us = dt
			else:
				frame_us.append(dt)
	var sheet_us := Time.get_ticks_usec() - t_sheet
	scene.queue_free()
	await get_tree().process_frame
	pose_us.sort()
	frame_us.sort()
	return {"model": model, "mode": mode, "texels": px, "poses": pose_us.size(), "load_us": load_us,
		"pose_us_median": pose_us[pose_us.size() / 2], "pose_us_max": pose_us[-1],
		"pose_us_total": pose_us.reduce(func(a, b): return a + b, 0),
		"first_frame_us": first_us, "frame_us_median": frame_us[frame_us.size() / 2],
		"frame_us_p90": frame_us[int(frame_us.size() * 0.9)], "sheet_us": sheet_us}


func _dress(scene: Node3D, model: String) -> void:
	var palette: Dictionary = PALETTES[model]
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "eyes_modelled":
			mi.visible = false
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			var region := src.resource_name.trim_prefix("region.") if src != null else ""
			var base := Color.html(palette.get(region, "#ff00ff"))
			var mat := ShaderMaterial.new()
			mat.shader = _toon
			mat.set_shader_parameter("base", base)
			mat.set_shader_parameter("light_dir", LIGHT.normalized())
			if region == "face":
				mat.set_shader_parameter("use_tex", true)
				mat.set_shader_parameter("face_tex", _face)
			if not region in ["eyes", "nose", "face"]:
				var hull := ShaderMaterial.new()
				hull.shader = _hull
				hull.set_shader_parameter("width", 0.85 / PX_PER_UNIT)
				hull.set_shader_parameter("line_color", base.darkened(0.62).lerp(Color.html("#33251f"), 0.4))
				mat.next_pass = hull
			mi.set_surface_override_material(i, mat)


const TOON := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec4 base : source_color;
uniform vec3 light_dir;
uniform bool use_tex = false;
uniform sampler2D face_tex : source_color, filter_linear;
varying vec3 world_normal;
void vertex() {
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	float d = dot(normalize(world_normal), light_dir);
	vec3 c = base.rgb;
	vec3 col = d > 0.15 ? c : (d > -0.4 ? c * vec3(0.80, 0.76, 0.84) : c * vec3(0.60, 0.55, 0.68));
	if (use_tex) {
		vec4 t = texture(face_tex, UV);
		if (t.a < 0.5) { discard; }
		col = t.rgb;
	}
	ALBEDO = col;
}
"""

const HULL := """
shader_type spatial;
render_mode unshaded, cull_front;
uniform vec4 line_color : source_color;
uniform float width;
void vertex() {
	VERTEX += normalize(NORMAL) * width;
}
void fragment() {
	ALBEDO = line_color.rgb;
}
"""
