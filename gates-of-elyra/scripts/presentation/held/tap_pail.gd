extends HeldItemView
## The pail, swinging by its handle below the hand.


func angle() -> float:
	return sin(_t * TAU * 2.0) * 0.3 * (1.0 - _t) if _t >= 0.0 else 0.0


func _draw() -> void:
	if tex == null:
		return
	var sz := Vector2(tex.get_width(), tex.get_height()) / PX
	draw_set_transform(hand(), angle(), Vector2(side(), 1.0))
	draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.5, -1.0), sz), false)
	draw_set_transform(Vector2.ZERO)
