extends HeldItemView
## THE MAGNET ON A STRING in somebody's hand: the magnet dangling a little way below it, or, lowered, the string
## running out to the water and the magnet swinging slowly along the bottom, rings on the surface above it.

const STRING := Color(0.93, 0.90, 0.80, 0.9)
const RED := Color(0.80, 0.30, 0.28)
const IRON := Color(0.82, 0.84, 0.88)
const INK := Color(0.16, 0.12, 0.12)

var _down := false
var _at := Vector2.ZERO       # in world space
var _swing := 0.0
var _tug := 0.0
var _clock := 0.0
var _yours := false


func lower(at: Vector2) -> void:
	_down = true
	_at = at
	_clock = 0.0
	queue_redraw()


func feel(swing: float, tug: float) -> void:
	_yours = true
	_swing = swing
	_tug = tug


func rest() -> void:
	_down = false
	_yours = false
	_tug = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	super(delta)
	if _down:
		_clock += delta
		if not _yours:
			_swing = sin(_clock * TAU / 3.2)
		queue_redraw()
	show_behind_parent = show_behind_parent and not _down


func _draw() -> void:
	var from := hand()
	if not _down:
		# (a "lift" after a catch turns the whole string up with the hand's angle)
		var end := from + Vector2(sin(angle()) * -6.0 + 1.0 * side(), 6.0 * cos(angle()))
		draw_line(from, end, STRING, 0.7)
		_magnet(end)
		return
	var to := PerspectiveView.local_of(self, _at)
	var across := (to - from).orthogonal().normalized()
	var at := to + across * _swing * 11.0
	at.y += sin(_clock * 30.0) * _tug * 1.4     # the string trembling
	var mid := from.lerp(at, 0.5) + Vector2(0, 5.0 * (1.0 - _tug))
	var pts := PackedVector2Array()
	for k in 9:
		var u := float(k) / 8.0
		pts.append(from.lerp(mid, u).lerp(mid.lerp(at, u), u))
	draw_polyline(pts, STRING, 0.8, true)
	for k in 2:
		var ph := fposmod(_clock * (0.6 + _tug * 1.8) + float(k) * 0.5, 1.0)
		draw_arc(at + Vector2(0, 1.0), 3.0 + ph * 8.0, 0.0, TAU, 20, Color(0.9, 0.96, 1.0, (0.3 + 0.5 * _tug) * (1.0 - ph)), 1.0, true)
	_magnet(at)
	draw_circle(at, 4.0, Color(0.4, 0.62, 0.72, 0.28))     # under the water
	if _tug > 0.6:
		draw_circle(at + Vector2(0, -8), 1.2, Color(UiStyle.GEM_GOLD, (_tug - 0.6) * 2.5))


## A little red horseshoe, poles down.
func _magnet(c: Vector2) -> void:
	draw_arc(c + Vector2(0, 2.0), 2.4, PI, TAU, 10, INK, 3.0)
	draw_arc(c + Vector2(0, 2.0), 2.4, PI, TAU, 10, RED, 1.8)
	for s in [-2.4, 2.4]:
		draw_rect(Rect2(c + Vector2(s - 1.3, 1.8), Vector2(2.6, 2.6)), INK)
		draw_rect(Rect2(c + Vector2(s - 0.8, 2.2), Vector2(1.6, 1.8)), IRON)
