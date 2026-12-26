extends HeldItemView
## The shears in a hand: while a snip is on, the blades open and shut slowly and draw downward, with one long soft sound.

var snipping := false:
	set(v):
		if v == snipping:
			return
		snipping = v
		_beat = 0.0
		if _voice != null:
			PlantKit.sound(_voice, v)
		queue_redraw()

var _shut: Texture2D
var _beat := 0.0
var _voice: AudioStreamPlayer2D
var _frame := 0


func _ready() -> void:
	lean = 0.9
	_shut = load("res://assets/sprites/items/held/shears_shut.png")
	_voice = PlantKit.voice(self, "res://assets/audio/pt_snip.ogg")


func angle() -> float:
	return 1.9 * side() + sin(_beat * 9.0) * 0.08 if snipping else super.angle()


func _process(delta: float) -> void:
	super._process(delta)
	if snipping:
		_beat += delta
		queue_redraw()


func _draw() -> void:
	var was := tex
	if snipping and fmod(_beat, 0.36) > 0.2:
		tex = _shut
	super._draw()
	tex = was
