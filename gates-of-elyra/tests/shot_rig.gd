extends SceneTree
## Dev tool: LOOK at the character rig. Draws the cast (data/rig/cast.json) with the game's rig
## (RigPerson + RigPainter), one row a player and one column a pose, and saves a sheet per style.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/shot_rig.gd -- \
##     <out_dir> [soft pixel button storybook inked] [only=sweater,dino]
## Poses: front, side, back, a walk step front and side, sitting front, side and back, lying across
## and along. Smooth styles are drawn at 2x and halved; Pixel is drawn at game size (a 40 px cell),
## hard-edged and outlined (as the game will), then shown 6x.

const POSES := [
	["front", -1.0, ""], ["side", 0.0, ""], ["back", -1.0, ""], ["front", 0.25, ""], ["side", 0.25, ""],
	["front", -1.0, "sit"], ["side", 0.0, "sit"], ["back", -1.0, "sit"], ["side", 0.0, "lie"], ["front", -1.0, "lie"],
]
const CELL := 40          # the pixel style's cell, in game pixels
const PIXEL_ZOOM := 6
const SMOOTH_CELL := 290  # a smooth style's cell on the sheet (half the rig's 580)
const GRASS := Color(0.70, 0.80, 0.58)

var _out := "user://"
var _styles: Array = []
var _cast: Dictionary = {}
var _vp: SubViewport
var _tris: _Tris
var _queue: Array = []    # [style, name, row, col]
var _sheet: Image
var _sheet_style := ""
var _wait := 0
var _cur: Array = []


class _Tris extends Node2D:
	var painter: RigPainter

	func _draw() -> void:
		if painter != null and not painter.indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), painter.indices, painter.points, painter.colors)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var only := PackedStringArray()
	for i in args.size():
		if i == 0:
			_out = args[0]
		elif args[i].begins_with("only="):
			only = args[i].trim_prefix("only=").split(",")
		else:
			_styles.append(args[i])
	if _styles.is_empty():
		_styles = ["soft", "pixel", "button", "storybook", "inked"]
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rig/cast.json")).cast
	for n in all:
		if only.is_empty() or n in only:
			_cast[n] = all[n]
	for st in _styles:
		var row := 0
		for n in _cast:
			for col in POSES.size():
				_queue.append([st, n, row, col])
			row += 1
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tris = _Tris.new()
	_vp.add_child(_tris)
	root.add_child(_vp)


func _cell(style: String) -> int:
	return CELL * PIXEL_ZOOM if style == "pixel" else SMOOTH_CELL


func _process(_delta: float) -> bool:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_place(_vp.get_texture().get_image())
		return false
	if _queue.is_empty():
		_save()
		print("RIG_SHEETS ", _out)
		return true
	_cur = _queue.pop_front()
	var style: String = _cur[0]
	if style != _sheet_style:
		_save()
		_sheet_style = style
		var c := _cell(style)
		_sheet = Image.create(c * POSES.size(), c * _cast.size(), false, Image.FORMAT_RGBA8)
		_sheet.fill(GRASS)
	var pose: Array = POSES[_cur[3]]
	var look: Dictionary = _cast[_cur[1]]
	var canvas: RigCanvas
	if pose[0] == "side":
		canvas = RigPerson.side(look, style, pose[1], pose[2])
	else:
		canvas = RigPerson.front(look, style, pose[1], pose[0] == "back", pose[2])
	# the rig's 580-unit height becomes the cell (pixel), or twice the cell (smooth, halved later)
	var k := float(CELL) / 580.0 if style == "pixel" else 2.0 * SMOOTH_CELL / 580.0
	var p := RigPainter.new()
	p.seg_px = 1.0
	p.geometry_patterns = true   # big previews: the patterns as real geometry
	p.min_stroke = 1.0 if style == "pixel" else 0.0
	p.paint(canvas, Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO))
	_vp.size = Vector2i(ceili(canvas.w * k), ceili(canvas.h * k))
	_tris.painter = p
	_tris.queue_redraw()
	_wait = 3
	return false


func _place(img: Image) -> void:
	var style: String = _cur[0]
	if style == "pixel":
		img = _outline(img)
		img.resize(img.get_width() * PIXEL_ZOOM, img.get_height() * PIXEL_ZOOM, Image.INTERPOLATE_NEAREST)
	else:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	var c := _cell(style)
	var at := Vector2i(_cur[3] * c + (c - img.get_width()) / 2, _cur[2] * c + (c - img.get_height()) / 2)
	_sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)


## The pixel style's finish: drop half-see-through pixels, then a 1 px outline tinted from the
## darkest colour beside it.
static func _outline(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var img := Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a > 0.63:
				img.set_pixel(x + 1, y + 1, Color(c.r, c.g, c.b, 1.0))
	var out := img.duplicate()
	for y in h + 2:
		for x in w + 2:
			if img.get_pixel(x, y).a > 0.0:
				continue
			var best := Color(9, 9, 9)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= w + 2 or q.y >= h + 2:
					continue
				var n := img.get_pixel(q.x, q.y)
				if n.a > 0.0 and n.r + n.g + n.b < best.r + best.g + best.b:
					best = n
			if best.r < 9.0:
				out.set_pixel(x, y, Color(best.r * 0.32, best.g * 0.32, best.b * 0.32, 1.0))
	return out


func _save() -> void:
	if _sheet != null and _sheet_style != "":
		_sheet.save_png(_out.path_join("rig_%s.png" % _sheet_style))
