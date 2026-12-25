extends HeldItemView
## The butterfly net in a hand: held up over the shoulder, and swept right over and down in front in one wide, soft arc.


func _init() -> void:
	grip_up = 5.0
	lean = -0.55            # over the shoulder, out of their face


func angle() -> float:
	var s := side()
	var rest := lean * s
	if _t < 0.0 or _move != "swing":
		return super()
	if _t < 0.25:
		return lerpf(rest, -1.3 * s, ease(_t / 0.25, 0.5))
	if _t < 0.6:
		return lerpf(-1.3 * s, 2.2 * s, ease((_t - 0.25) / 0.35, 0.6))
	return lerpf(2.2 * s, rest, ease((_t - 0.6) / 0.4, -2.0))
