class_name MagnetSense
extends RefCounted
## FEELING FOR THE TUG: the magnet swings slowly along the bottom like a pendulum, and somewhere along its swing lies
## something iron. The nearer it passes, the stronger the tug; close the grab while it's over it. Pure.

var spot := 0.0            # where the iron lies along the swing, -1..1
var period := 3.2          # seconds for a swing there and back
var reach := 0.22          # how near counts as on it
var time := 0.0


func _init(iron_at: float = 0.5, swing_seconds: float = 3.2, on_reach: float = 0.22) -> void:
	spot = clampf(iron_at, -0.8, 0.8)
	period = maxf(swing_seconds, 0.5)
	reach = clampf(on_reach, 0.05, 0.6)


func update(delta: float) -> void:
	time += delta


## Where the magnet is along its swing, -1..1.
func at() -> float:
	return sin(time * TAU / period)


func on_it() -> bool:
	return absf(at() - spot) <= reach


## 0 (nowhere near) to 1 (right over it): how strong the tug is.
func tug() -> float:
	return clampf(1.0 - absf(at() - spot) / (reach * 3.0), 0.0, 1.0)
