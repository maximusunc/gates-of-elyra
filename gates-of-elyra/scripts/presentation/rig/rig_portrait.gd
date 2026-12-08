class_name RigPortrait
extends Control
## A portrait of a look (PlayerLook): the player drawn from their sheet (RigSheets), the very picture the world
## draws, scaled up and centred, feet a little below the middle. For the welcome card, and later the creator.
## Repaints only when the sheet changes or, while walking, when the walk moves on a frame (10 a second).

@export var zoom := 2.0            # game pixels to the control's pixels
@export var walk := false          # a gentle stroll on the spot

var _sheet: RigSheets.Sheet = null
var _time := 0.0
var _frame := -1


## Show this look. Call again for a new one.
func show_look(look: Dictionary) -> void:
	var old := _sheet
	_sheet = RigSheets.acquire(look, "", true)
	_sheet.changed.connect(queue_redraw)
	if old != null:
		old.changed.disconnect(queue_redraw)
		RigSheets.release(old)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _sheet.smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(walk)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _sheet != null:
		RigSheets.release(_sheet)
		_sheet = null


func _process(delta: float) -> void:
	_time += delta
	var f := int(_time * 10.0)
	if f != _frame:
		_frame = f
		queue_redraw()


func _draw() -> void:
	if _sheet == null or not _sheet.standing or _sheet.texture == null:
		return
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5 + 12.0 * zoom), 0.0, Vector2(zoom, zoom))
	SpriteActor.draw(self, _sheet.texture, {
		"facing": Vector2.DOWN, "speed": 100.0 if walk else 0.0, "time": _time,
	}, _sheet.cfg(), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
