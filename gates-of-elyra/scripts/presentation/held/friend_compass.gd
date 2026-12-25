extends HeldItemView
## THE FRIEND COMPASS in somebody's hand: a little brass case lying flat on the palm, its red needle swinging round to
## where a friend is (or idling, when there's nobody to point at). Redrawn only while the needle moves.

var _want := NAN
var _at := 0.0
var _idle := 0.0


func point(angle_to: float) -> void:
	_want = angle_to


func _process(delta: float) -> void:
	super(delta)
	var want := _want
	if is_nan(want):
		_idle += delta
		want = sin(_idle * 0.8) * 0.6
	var d := angle_difference(_at, want)
	if absf(d) > 0.02:
		_at += d * (1.0 - exp(-7.0 * delta))
		queue_redraw()


func _draw() -> void:
	var c := hand() + Vector2(side() * 1.0, -3.0)
	draw_circle(c + Vector2(0, 0.8), 6.0, Color(0.15, 0.1, 0.12))
	draw_circle(c, 5.6, Color(0.15, 0.1, 0.12))
	draw_circle(c, 4.8, Color(0.83, 0.65, 0.28))
	draw_circle(c, 3.8, Color(0.96, 0.92, 0.8))
	var d := Vector2(sin(_at), -cos(_at))
	draw_line(c, c - d * 3.0, Color(0.34, 0.4, 0.55), 1.4)
	draw_line(c, c + d * 3.6, Color(0.85, 0.24, 0.2), 1.6)
	draw_circle(c, 0.8, Color(0.15, 0.1, 0.12))
