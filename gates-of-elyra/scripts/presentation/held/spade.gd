extends HeldItemView
## The little spade in a hand: carried by its handle with the blade hanging, pushed into the ground and levered back.


func _init() -> void:
	grip_up = 2.0           # by the handle, so the blade hangs below the hand
	lean = 2.15


func angle() -> float:
	var s := side()
	if _t < 0.0 or _move != "poke":
		return super()
	var rest := lean * s
	var down := 2.6 * s      # driven in ahead of the feet
	if _t < 0.3:
		return lerpf(rest, down, ease(_t / 0.3, 0.5))
	if _t < 0.7:
		return down + sin((_t - 0.3) / 0.4 * PI) * 0.45 * s
	return lerpf(down, rest, (_t - 0.7) / 0.3)


func hand() -> Vector2:
	var at := super()
	if _t >= 0.0 and _move == "poke":
		at += Vector2(1.5 * side(), 2.0) * sin(clampf(_t / 0.7, 0.0, 1.0) * PI)
	return at
