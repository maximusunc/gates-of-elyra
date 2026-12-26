class_name PanSwirl
extends RefCounted
## A ROUND AT THE PAN: hold to swirl faster, let go and it eases. Keep the swirl in the soft band for a while and more
## stays in the pan; too fast and some slops out. Losing it only means less, never nothing. Pure.

const LOW := 0.42          # the soft band, in swirl speed
const HIGH := 0.78
const TOP := 1.2
const UP := 0.85           # speed gained a second while held
const DOWN := 0.6          # speed lost a second while not
const SLOP := 0.06         # this far over the band, it slops

var length := 5.0
var time := 0.0
var speed := 0.0
var good := 0.0            # seconds spent in the band
var slopped := 0.0         # seconds spent slopping


func _init(seconds: float = 5.0) -> void:
	length = maxf(seconds, 1.0)


func update(delta: float, held: bool) -> void:
	if done():
		return
	var dt := minf(delta, length - time)
	time += dt
	speed = clampf(speed + (UP if held else -DOWN) * dt, 0.0, TOP)
	if in_band():
		good += dt
	elif slopping():
		slopped += dt


func in_band() -> bool:
	return speed >= LOW and speed <= HIGH


func slopping() -> bool:
	return speed > HIGH + SLOP


func done() -> bool:
	return time >= length - 0.0001


func progress() -> float:
	return clampf(time / length, 0.0, 1.0)


## 0..1: how well it was swirled. Three quarters of the round in the band is as good as it gets.
func score() -> float:
	return clampf((good - slopped * 0.5) / (length * 0.75), 0.0, 1.0)
