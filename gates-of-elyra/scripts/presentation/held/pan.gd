extends HeldItemView
## THE PANNING DISH in somebody's hands. At rest it's carried like anything else; while swirling it's held out low in
## front of them with water, grit and glints going round, and for yours a little gauge over your head shows the
## swirl against the soft band, and how much of the round is left.

const RIM := Color(0.40, 0.26, 0.16)
const TIN := Color(0.76, 0.56, 0.34)
const TIN_LIT := Color(0.90, 0.72, 0.46)
const WATER := Color(0.42, 0.66, 0.74, 0.92)
const GOLD := Color(1.0, 0.84, 0.36)

var _on := false
var _theirs := false
var _round: PanSwirl = null
var _turn := 0.0
var _speed := 0.0


## Carried low by the hip, the hand on its near rim (not up over the chest).
func _ready() -> void:
	grip_up = 3.5
	lean = 0.25


func begin(theirs := false) -> void:
	_on = true
	_theirs = theirs
	_speed = 0.6 if theirs else 0.0
	queue_redraw()


func show_swirl(r: PanSwirl) -> void:
	_round = r
	_speed = r.speed


func rest() -> void:
	_on = false
	_round = null
	queue_redraw()


func _process(delta: float) -> void:
	super(delta)
	if _on:
		_turn += delta * (1.0 + _speed * 8.0)
		show_behind_parent = wearer() != null and wearer().faces_away()
		queue_redraw()


func _draw() -> void:
	if not _on:
		super()
		return
	var w := wearer()
	if w == null:
		return
	var f := w.faces()
	var c := Vector2(f.x * 9.0, w.anchor_y("hand") + 1.0 + maxf(f.y, 0.0) * 2.0)
	# the dish
	_oval(c + Vector2(0, 1.6), 9.0, 4.6, RIM)
	_oval(c, 9.0, 4.4, RIM)
	_oval(c, 8.0, 3.6, TIN_LIT)
	_oval(c + Vector2(0, 0.6), 6.8, 2.9, TIN)
	_oval(c + Vector2(0, 0.6), 5.8, 2.4, WATER)
	# grit riding round, further out the faster it goes, and a glint or two
	var out := 1.6 + minf(_speed, 1.0) * 3.0
	for k in 5:
		var a := _turn + float(k) * 1.4
		var p := c + Vector2(cos(a) * out * (1.0 - 0.1 * (k % 2)), 0.6 + sin(a) * out * 0.4)
		draw_rect(Rect2(p - Vector2(0.5, 0.5), Vector2(1, 1)), GOLD if k == 0 else Color(0.34, 0.28, 0.22))
	if fposmod(_turn * 0.35, 1.0) < 0.25:
		var g := c + Vector2(cos(_turn * 0.7) * 3.0, 0.3)
		draw_line(g + Vector2(-1.6, 0), g + Vector2(1.6, 0), Color(1, 1, 1, 0.9), 0.6)
		draw_line(g + Vector2(0, -1.6), g + Vector2(0, 1.6), Color(1, 1, 1, 0.9), 0.6)
	# slopping over the side
	if _round != null and _round.slopping():
		for k in 4:
			var u := fposmod(_turn * 0.4 + float(k) * 0.25, 1.0)
			var side := 1.0 if k % 2 == 0 else -1.0
			draw_circle(c + Vector2(side * (8.0 + u * 5.0), -3.0 * sin(PI * u) + u * 3.0), 1.0, Color(WATER, 1.0 - u))
	if _round != null and not _theirs:
		_gauge(Vector2(0, w.anchor_y("top") - 9.0))


func _gauge(at: Vector2) -> void:
	var wide := 30.0
	var left := at.x - wide * 0.5
	var x := func(v: float) -> float: return left + wide * clampf(v / PanSwirl.TOP, 0.0, 1.0)
	draw_rect(Rect2(left - 1.5, at.y - 3.0, wide + 3.0, 7.5), Color(UiStyle.HUD_BG, 0.92))
	draw_rect(Rect2(left, at.y - 1.5, wide, 3.0), Color(0.24, 0.32, 0.40))
	var lo: float = x.call(PanSwirl.LOW)
	draw_rect(Rect2(lo, at.y - 1.5, x.call(PanSwirl.HIGH) - lo, 3.0), UiStyle.ACCENT)
	var here: float = x.call(_round.speed)
	draw_rect(Rect2(here - 1.0, at.y - 2.8, 2.0, 5.6), Color.WHITE)
	draw_rect(Rect2(left, at.y + 2.6, wide * _round.progress(), 1.2), GOLD)


func _oval(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * float(i) / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)
