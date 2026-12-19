extends SceneTree
## Phase 1 spike (docs/3d-character-rigs-plan.md): render the 3D blockouts (tools/rig3d/spike/*.glb, built
## by build_spike.py) into sprite sheets in the game's layouts, in several variants, so they can be compared
## with today's art. Throwaway: it proves the look and measures the cost; it isn't the game's renderer.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/spike_rig3d.gd -- <out_dir>
##
## Writes one RAW sheet per variant, <model>_<style>_d<density>_e<elevation>_<face>.png: rows the facings,
## columns the poses, each cell rendered at density x SS texels a game pixel (SS = 4 oversampling for smooth
## styles, 1 for Pixel), plus timings.json. tools/rig3d/spike/compose.py shrinks and lays them out.
##
## How a cell is drawn: an orthographic camera looks down at the chosen elevation; the model turns to each
## facing (the light stays put, from the screen's upper left). Every colour region is filled from a palette,
## as the game would fill a look's colours. Soft: three flat light bands (cel shading) and an inverted-hull
## outline (a slightly fattened copy of the mesh drawn inside out in the line colour). Pixel: the bands, no
## hull, rendered at game size; the outline is added afterwards like today's rig_pixel_outline.gdshader.

const SPIKE := "res://tools/rig3d/spike/"
const PX_PER_UNIT := 32.0
const FPS := 24.0          # Blender's frame rate: frame N is at N / 24 s
const SS := 4              # oversampling for the smooth styles
const LIGHT := Vector3(-0.55, 0.75, 0.5)   # toward the light: from the upper left, in front
const LINE_PX := 0.85      # the Soft outline's width, in game pixels

const PALETTES := {
	"person": {"skin": "#eec3a1", "hair": "#7a4a2e", "top": "#c9603d", "bottom": "#4f6a8a",
		"shoes": "#6b4630", "accent": "#f4e6cc", "eyes": "#2a2030", "face": "#eec3a1"},
	"fox": {"coat": "#d86a2a", "dark": "#7a3416", "cream": "#f6e3c4", "eyes": "#2a1a14", "nose": "#2a1a14"},
}
const NO_OUTLINE := ["eyes", "nose", "face"]

var MODELS := {
	"person": {"file": "spike_person.glb", "cell": 40, "foot": 3,
		"facings": [["front", 0.0], ["side", 90.0], ["back", 180.0]],
		"poses": [["stand", 0]] + _frames("walk", 8) + [["sit", 0]]},
	"fox": {"file": "spike_fox.glb", "cell": 32, "foot": 5,
		"facings": [["down", 0.0], ["down_right", 45.0], ["right", 90.0], ["up_right", 135.0], ["up", 180.0]],
		"poses": [["stand", 0]] + _frames("trot", 8) + _frames("idle", 16)},
}

# [model, style, density, elevation, face]
var VARIANTS := [
	["person", "soft", 1, 20, "modelled"], ["person", "soft", 2, 20, "modelled"], ["person", "soft", 3, 20, "modelled"],
	["person", "soft", 1, 20, "painted"], ["person", "soft", 2, 20, "painted"], ["person", "soft", 3, 20, "painted"],
	["person", "pixel", 1, 20, "painted"], ["person", "pixel", 2, 20, "painted"],
	["person", "soft", 2, 0, "painted"], ["person", "soft", 2, 35, "painted"],
	["fox", "soft", 1, 20, ""], ["fox", "soft", 2, 20, ""], ["fox", "soft", 3, 20, ""],
	["fox", "pixel", 1, 20, ""], ["fox", "pixel", 2, 20, ""],
	["fox", "soft", 2, 0, ""], ["fox", "soft", 2, 35, ""],
]

var _out := ""
var _vp: SubViewport
var _cam: Camera3D
var _toon: Shader
var _hull: Shader
var _face_tex: Texture2D
var _timings := {"pose_usec": [], "frame_usec": [], "first_frame_usec": {}}


static func _frames(anim: String, n: int) -> Array:
	var a := []
	for i in n:
		a.append([anim, i])
	return a


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path("user://spike_rig3d")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_toon = Shader.new()
	_toon.code = TOON
	_hull = Shader.new()
	_hull.code = HULL
	_face_tex = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(SPIKE + "face.png")))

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

	for v in VARIANTS:
		await _render_variant(v[0], v[1], v[2], v[3], v[4])

	var f := FileAccess.open(_out.path_join("timings.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_summary(), "  "))
	f.close()
	print("spike: done -> ", _out)
	quit(0)


func _summary() -> Dictionary:
	var s := {}
	for k in ["pose_usec", "frame_usec"]:
		var a: Array = _timings[k].duplicate()
		a.sort()
		s[k] = {"n": a.size(), "median": a[a.size() / 2], "p90": a[int(a.size() * 0.9)], "max": a[-1]}
	s["first_frame_usec"] = _timings["first_frame_usec"]
	s["renderer"] = RenderingServer.get_video_adapter_name()
	return s


func _load(file: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(SPIKE + file), state)
	assert(err == OK, "couldn't load " + file)
	return doc.generate_scene(state)


func _render_variant(model: String, style: String, density: int, elev: float, face: String) -> void:
	var m: Dictionary = MODELS[model]
	var ss := SS if style != "pixel" else 1
	var px: int = int(m.cell) * density * ss
	_vp.size = Vector2i(px, px)
	_aim(float(m.cell) / PX_PER_UNIT, float(m.foot) / PX_PER_UNIT, deg_to_rad(elev))

	var scene := _load(m.file)
	_vp.add_child(scene)
	_dress(scene, model, style, face)
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	ap.playback_default_blend_time = 0.0
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	print("spike: ", model, " animations ", ap.get_animation_list())

	var poses: Array = m.poses
	var facings: Array = m.facings
	var sheet := Image.create(px * poses.size(), px * facings.size(), false, Image.FORMAT_RGBA8)
	var name := "%s_%s_d%d_e%d%s" % [model, style, density, int(elev), ("_" + face) if face != "" else ""]
	var first := true
	for r in facings.size():
		scene.rotation = Vector3(0, deg_to_rad(facings[r][1]), 0)
		for c in poses.size():
			var t0 := Time.get_ticks_usec()
			# Back to rest first: Blender's exporter leaves out a pose whose bones never leave rest (stand), and
			# a pose only sets the bones it moves, so without this the last pose would linger.
			skel.reset_bone_poses()
			if ap.has_animation(poses[c][0]):
				ap.play(poses[c][0])
				ap.seek(float(poses[c][1]) / FPS, true)
				ap.pause()
			_timings.pose_usec.append(Time.get_ticks_usec() - t0)
			var t1 := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw   # two frames: make sure the skin has caught up
			var dt := Time.get_ticks_usec() - t1
			if first:
				_timings.first_frame_usec[name] = dt
				first = false
			else:
				_timings.frame_usec.append(dt)
			var img := _vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, Rect2i(0, 0, px, px), Vector2i(c * px, r * px))
	sheet.save_png(_out.path_join(name + ".png"))
	print("spike: ", name, " ", sheet.get_size())
	scene.queue_free()
	await process_frame


## The camera: orthographic, looking down by `elev`, its view `cell` units tall, with the origin (the feet)
## `foot` units above the view's bottom edge, centred across.
func _aim(cell: float, foot: float, elev: float) -> void:
	_cam.size = cell
	var fwd := Vector3(0, -sin(elev), -cos(elev))
	var up := Vector3(0, cos(elev), -sin(elev))
	var centre := up * (cell * 0.5 - foot)
	_cam.look_at_from_position(centre - fwd * 20.0, centre, Vector3.UP)


func _dress(scene: Node3D, model: String, style: String, face: String) -> void:
	var palette: Dictionary = PALETTES[model]
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "face_card":
			mi.visible = face == "painted"
		elif mi.name == "eyes_modelled":
			mi.visible = face != "painted"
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
				mat.set_shader_parameter("face_tex", _face_tex)
			if style == "soft" and not region in NO_OUTLINE:
				var hull := ShaderMaterial.new()
				hull.shader = _hull
				hull.set_shader_parameter("width", LINE_PX / PX_PER_UNIT)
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
