class_name RigPortrait
extends Control
## A portrait of a look (PlayerLook): the player drawn from their sheet (PlayerSheets), the very picture the world
## draws, scaled up and centred, feet a little below the middle. For the welcome card.
## Repaints only when the picture changes.

@export var zoom := 2.0            # game pixels to the control's pixels
@export var walk := false          # a gentle stroll on the spot

const STROLL := 30.0               # px a second

var _sheet: PlayerSheets.Sheet = null
var _time := 0.0
var _stride := StrideClock.new()
var _cfg := {}
var _shown := []


## Show this look. Call again for a new one.
func show_look(look: Dictionary) -> void:
	var old := _sheet
	_sheet = PlayerSheets.acquire(look, "", "full", true)
	_sheet.changed.connect(_refresh)
	if old != null:
		old.changed.disconnect(_refresh)
		PlayerSheets.release(old)
	_refresh()


func _refresh() -> void:
	_cfg = _sheet.cfg() if _sheet.done > 0 else {}
	if not _cfg.is_empty():
		CrispPixels.dress(self, _cfg)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shown = []
	_step()


func _step() -> void:
	if _cfg.is_empty():
		return
	var shown := SpriteActor.pick({ "facing": Vector2.DOWN, "speed": STROLL if walk else 0.0, "time": _time, "stride": _stride }, _cfg)
	if shown != _shown:
		_shown = shown
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _sheet != null:
		PlayerSheets.release(_sheet)
		_sheet = null


func _process(delta: float) -> void:
	_time += delta
	_step()


func _draw() -> void:
	if _shown.is_empty():
		return
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5 + 12.0 * zoom), 0.0, Vector2(zoom, zoom))
	SpriteActor.draw(self, _sheet.texture, { "shown": _shown }, _cfg, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
