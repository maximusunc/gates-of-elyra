class_name RigThumb
extends Control
## A picture of a look standing, facing you: the creator screen's big preview and its little tiles. Drawn from a
## STILL (RigSheets.acquire_still), sharp at whatever size it's shown: the still is drawn with as many texels per
## game pixel as the screen needs here (Pixel is always drawn at 1 and shown crisp). `crop` frames the whole figure,
## the head (hair, faces, ears) or the lower body (trousers). Repaints only when the still is ready.

## What to frame: "full" (the figure), "head", "lower" (hips down) or "stage" (the whole cell, feet where the cell
## has them: the big preview).
@export var crop := "full"
## Ask for its still ahead of other stills (the big preview).
@export var first := false

var _sheet: RigSheets.Sheet = null
var _look: Dictionary = {}
var _style := ""
var _anchors: Dictionary = {}
var _px := 0


## Show this look (in `style`, or its own). The same look again costs nothing.
func show_look(look: Dictionary, style := "") -> void:
	var clean := PlayerLook.clean(look)
	var st := style if style != "" else String(clean.get("style", "soft"))
	if clean != _look or style != _style or _anchors.is_empty():
		var a := RigPerson.anchors(clean, st)
		_anchors = {}
		for k in a:
			_anchors[k] = float(a[k]) * RigSheets.CELL / RigSheets.RIG_H
	var px := _texels()
	# the same look at the same sharpness again costs nothing (a resize to a bigger size asks for a sharper one)
	if _sheet != null and clean == _look and style == _style and px == _px:
		return
	_look = clean
	_style = style
	_px = px
	var old := _sheet
	_sheet = RigSheets.acquire_still(clean, style, px, first)
	if old == _sheet:
		RigSheets.release(old)   # the same still (Pixel is always drawn at 1): keep our one hold on it
	else:
		_sheet.changed.connect(queue_redraw)
		if old != null:
			old.changed.disconnect(queue_redraw)
			RigSheets.release(old)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _sheet.smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


## Whether its picture is drawn (tests).
func ready_to_show() -> bool:
	return _sheet != null and _sheet.standing


## Texels per game pixel for a sharp picture here: the region shown, at this control's size, through the screen's
## own stretch (a phone's or a big monitor's).
func _texels() -> int:
	var r := _region_px()
	var sz := Vector2(maxf(size.x, custom_minimum_size.x), maxf(size.y, custom_minimum_size.y))
	var ui_per_px := minf(sz.x, sz.y) / maxf(r.size.y, 1.0) if sz.x > 0.0 else 2.0
	var screen := 1.0
	if is_inside_tree():
		screen = get_viewport().get_final_transform().get_scale().x
	return clampi(int(ceil(ui_per_px * maxf(screen, 1.0))), 2, 16)


## The part of the cell framed, in game pixels (the cell is RigSheets.CELL square, feet FOOT above its bottom).
func _region_px() -> Rect2:
	var cell := float(RigSheets.CELL)
	var feet := cell - RigSheets.FOOT
	var top := float(_anchors.get("top", 23.0))
	var shoulder := float(_anchors.get("shoulder", 10.0))
	match crop:
		"head":
			var side := maxf((top - shoulder) * 1.5 + 6.0, 12.0)
			var mid := feet - (top + shoulder) * 0.5 - 1.0
			return Rect2(cell * 0.5 - side * 0.5, mid - side * 0.5, side, side)
		"lower":
			var side := maxf(shoulder * 0.85 + 4.0, 12.0)
			return Rect2(cell * 0.5 - side * 0.5, feet + 2.0 - side, side, side)
		"stage":
			return Rect2(0, 0, cell, cell)
	# the whole figure, head to toe, with a little room (horns and antennae too)
	var side := clampf(top + 6.0, 22.0, cell)
	return Rect2(cell * 0.5 - side * 0.5, feet + 2.0 - side, side, side)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _sheet != null:
		RigSheets.release(_sheet)
		_sheet = null


func _draw() -> void:
	if _sheet == null or not _sheet.standing or _sheet.texture == null:
		return
	var r := _region_px()
	var k := float(_sheet.px)
	var src := Rect2(r.position * k, r.size * k)
	# fit, keeping the aspect, centred
	var s := minf(size.x / r.size.x, size.y / r.size.y)
	var dst_size := r.size * s
	draw_texture_rect_region(_sheet.texture, Rect2((size - dst_size) * 0.5, dst_size), src)
