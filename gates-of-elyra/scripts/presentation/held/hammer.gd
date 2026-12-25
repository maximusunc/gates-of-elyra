extends HeldItemView
## The stone hammer in a hand: lifted, dropped onto the rock, and one small bounce back off it.


func _init() -> void:
	grip_up = 2.5
	lean = 1.15


func angle() -> float:
	var s := side()
	var rest := lean * s
	if _t < 0.0 or _move != "swing":
		return super()
	if _t < 0.3:
		return lerpf(rest, -0.6 * s, ease(_t / 0.3, 0.5))
	if _t < 0.45:
		return lerpf(-0.6 * s, 1.75 * s, (_t - 0.3) / 0.15)
	if _t < 0.65:
		return lerpf(1.75 * s, 1.2 * s, sin((_t - 0.45) / 0.2 * PI * 0.5))
	return lerpf(1.2 * s, rest, (_t - 0.65) / 0.35)
