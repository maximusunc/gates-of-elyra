class_name RigThumb
extends Control
## A picture of a look standing, facing you: the creator screen's big preview and its little tiles. Drawn from a
## STILL (PlayerSheets.acquire_still), sharp at whatever size it's shown: the still is drawn as finely as the screen
## needs here (Pixel always at its own size, and shown crisp). `crop` frames the whole figure,
## the head (hair, faces, ears) or the lower body (trousers). Repaints only when the still is ready.

## What to frame: "full" (the figure), "head", "lower" (hips down) or "stage" (the whole cell, feet where the cell
## has them: the big preview).
@export var crop := "full"
## Ask for its still ahead of other stills (the big preview).
@export var first := false

var _sheet: PlayerSheets.Sheet = null
var _shown: PlayerSheets.Sheet = null      # the last one that was ready: it stays up until the next is
var _look: Dictionary = {}
var _style := ""
var _fine := 0


## Show this look (in `style`, or its own). The same look again costs nothing.
func show_look(look: Dictionary, style := "") -> void:
	var clean := PlayerLook.drawable(look)
	var st := style if style != "" else String(clean.get("style", "soft"))
	var fine := _texels()
	# the same look at the same sharpness again costs nothing (a resize to a bigger size asks for a sharper one)
	if _sheet != null and clean == _look and style == _style and fine == _fine:
		return
	_look = clean
	_style = style
	_fine = fine
	var next := PlayerSheets.acquire_still(clean, st, fine, first)
	if next == _sheet:
		PlayerSheets.release(next)   # the same still (Pixel is always drawn at one size): keep our one hold on it
		return
	_drop_waiting()
	_sheet = next
	if _sheet.done > 0:
		_ready_now()
	else:
		_sheet.changed.connect(_ready_now, CONNECT_ONE_SHOT)


func _ready_now() -> void:
	if _shown != null:
		PlayerSheets.release(_shown)
	_shown = _sheet
	material = null if _shown.smooth else CrispPixels.still_material()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()


func _drop_waiting() -> void:
	if _sheet != null and _sheet != _shown:
		_sheet.changed.disconnect(_ready_now)
		PlayerSheets.release(_sheet)


## Whether its picture is drawn (tests).
func ready_to_show() -> bool:
	return _sheet != null and _sheet == _shown


## Texels per game pixel for a sharp picture here: the region shown, at this control's size, through the screen's
## own stretch (a phone's or a big monitor's). One of three, so that a few sizes of tile share.
func _texels() -> int:
	var r := _region_px()
	var sz := Vector2(maxf(size.x, custom_minimum_size.x), maxf(size.y, custom_minimum_size.y))
	var ui_per_px := minf(sz.x, sz.y) / maxf(r.size.y, 1.0) if sz.x > 0.0 else 2.0
	var screen := 1.0
	if is_inside_tree():
		screen = get_viewport().get_final_transform().get_scale().x
	var need := ui_per_px * maxf(screen, 1.0)
	return 2 if need <= 2.5 else (4 if need <= 5.0 else 8)


## The part of the picture framed, in game pixels.
func _region_px() -> Rect2:
	var plan := PlayerSheetPlan.of("still")
	var cell := Vector2(plan.cell)
	var feet := cell.y - plan.foot + PlayerSheetPlan.SOLE
	var anchors: Dictionary = _shown.anchors if _shown != null else {}
	var top := float(anchors.get("top", 27.0))
	var shoulder := float(anchors.get("shoulder", 14.0))
	match crop:
		"head":
			var side := maxf((top - shoulder) * 1.4 + 5.0, 12.0)
			return Rect2(cell.x * 0.5 - side * 0.5, feet - top - side * 0.2, side, side)
		"lower":
			var side := maxf(shoulder * 0.85 + 4.0, 12.0)
			return Rect2(cell.x * 0.5 - side * 0.5, feet + 2.0 - side, side, side)
		"stage":
			return Rect2(Vector2.ZERO, cell)
	# the whole figure, head to toe, with a little room (horns and antennae too)
	var side := clampf(top + 7.0, 22.0, cell.y)
	return Rect2(cell.x * 0.5 - side * 0.5, feet + 2.0 - side, side, side)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_waiting()
		PlayerSheets.release(_shown)
		_sheet = null
		_shown = null


func _draw() -> void:
	if _shown == null:
		return
	var r := _region_px()
	var k := float(_shown.plan.density)
	# fit, keeping the aspect, centred (what a square frame takes from beyond the picture's edges is empty)
	var s := minf(size.x / r.size.x, size.y / r.size.y)
	var corner := (size - r.size * s) * 0.5
	var have := r.intersection(Rect2(Vector2.ZERO, _shown.plan.cell))
	draw_texture_rect_region(_shown.texture, Rect2(corner + (have.position - r.position) * s, have.size * s), Rect2(have.position * k, have.size * k))
