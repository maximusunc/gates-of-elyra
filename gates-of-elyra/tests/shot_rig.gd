extends SceneTree
## Dev tool: draw character-rig poses with the game's rig (RigPerson + RigPainter) and save each
## as a PNG, to compare against the Python design tool (tools/charart/parity.py runs this). Needs
## a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/shot_rig.gd -- <jobs.json>
## jobs.json: {"scale": 2, "jobs": [{"look": {...}, "style": "soft", "view": "front", "phase": -1, "pose": "", "out": "/abs/x.png"}]}
## Each pose is drawn on its rig canvas (300 x 580, 340 x 580 in profile) times scale, transparent.

var _jobs: Array = []
var _scale := 2.0
var _vp: SubViewport
var _tris: _Tris
var _i := -1
var _wait := 0
var _cpu_us := 0


class _Tris extends Node2D:
	var painter: RigPainter

	func _draw() -> void:
		if painter != null and not painter.indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), painter.indices, painter.points, painter.colors)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	_jobs = spec.jobs
	_scale = spec.get("scale", 2.0)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tris = _Tris.new()
	_vp.add_child(_tris)
	root.add_child(_vp)


func _process(_delta: float) -> bool:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var job: Dictionary = _jobs[_i]
			_vp.get_texture().get_image().save_png(job.out)
		return false
	_i += 1
	if _i >= _jobs.size():
		print("RIG_SHOTS %d, %.1f ms of CPU per pose" % [_jobs.size(), _cpu_us / 1000.0 / maxi(1, _jobs.size())])
		return true
	var job: Dictionary = _jobs[_i]
	var t := Time.get_ticks_usec()
	var canvas: RigCanvas
	if job.view == "side":
		canvas = RigPerson.side(job.look, job.style, maxf(0.0, job.get("phase", 0.0)), job.get("pose", ""))
	else:
		canvas = RigPerson.front(job.look, job.style, job.get("phase", -1.0), job.view == "back", job.get("pose", ""))
	var p := RigPainter.new()
	p.seg_px = 1.0
	p.paint(canvas, Transform2D(0.0, Vector2(_scale, _scale), 0.0, Vector2.ZERO))
	_cpu_us += Time.get_ticks_usec() - t
	if p.failed > 0:
		push_warning("%s: %d polygons not drawn" % [job.out, p.failed])
	_vp.size = Vector2i(roundi(canvas.w * _scale), roundi(canvas.h * _scale))
	_tris.painter = p
	_tris.queue_redraw()
	_wait = 3
	return false
