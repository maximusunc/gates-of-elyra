extends HeldItemView
## The watering can, carried by its handle: pouring, it tips and water arcs from the rose, pattering.

const DROPS := 9

var pouring := false:
	set(v):
		if v == pouring:
			return
		pouring = v
		if _voice != null:
			PlantKit.sound(_voice, v)
		queue_redraw()

var _clock := 0.0
var _voice: AudioStreamPlayer2D


func _ready() -> void:
	_voice = PlantKit.voice(self, "res://assets/audio/pt_pour.ogg")


func angle() -> float:
	return 0.55 * side() if pouring else super.angle() * 0.2


func _process(delta: float) -> void:
	super._process(delta)
	if pouring:
		_clock += delta
		queue_redraw()


func _draw() -> void:
	if tex == null:
		return
	var s := side()
	var sz := Vector2(tex.get_width(), tex.get_height()) / PX
	var a := angle()
	# (drawn with its rose to the left: turned about for whichever way they face)
	draw_set_transform(hand(), a, Vector2(-s, 1.0))
	draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.55, -1.5), sz), false)
	draw_set_transform(Vector2.ZERO)
	if not pouring:
		return
	var rose := hand() + Vector2(s * sz.x * 0.52, 2.0).rotated(a)
	var fall := maxf(6.0, -rose.y)      # down to the ground they stand on
	for i in DROPS:
		var k := fmod(_clock * 1.7 + float(i) / DROPS, 1.0)
		var p := rose + Vector2(s * (10.0 * k + float(i % 3 - 1) * 2.0 * k), -3.0 * k + (fall + 3.0) * k * k)
		draw_rect(Rect2(p.floor(), Vector2(1, 2)), Color(0.72, 0.90, 1.0, 0.95 - 0.4 * k))
