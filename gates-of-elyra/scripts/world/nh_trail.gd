class_name NhTrail
extends RefCounted
## NOCTHOLLOW: YOUR WAY, REMEMBERED, the pure half (docs/worlds/nocthollow.md). Every step here leaves a print of
## light that fades in a few seconds. The planet remembers them a little longer: stand still a while and the prints
## you and your companion left this visit light up again, the light running back from your feet along the way you
## came. This keeps the way (a point every `spacing` px, the newest last, at most `cap`) and says how bright each
## point is a time `t` after the light set off. No nodes.

var spacing := 22.0
var cap := 520
var points: Array = []           # Vector2, oldest first


func _init(s := 22.0, c := 520) -> void:
	spacing = maxf(1.0, s)
	cap = maxi(2, c)


## Note where the walker is: a new point when it has gone `spacing` from the last one. True when one was added.
func add(p: Vector2) -> bool:
	if not points.is_empty() and (points[points.size() - 1] as Vector2).distance_to(p) < spacing:
		return false
	points.append(p)
	if points.size() > cap:
		points = points.slice(points.size() - cap)
	return true


func size() -> int:
	return points.size()


## How bright point `k` is (0..1) `t` seconds after the light set off from the newest point, running back at
## `speed` px/s (by the way's own length: `spacing` a point): dark until the light reaches it, a quick bloom (0.25 s),
## then fading out over `life`.
func glow(k: int, t: float, speed: float, life: float) -> float:
	if k < 0 or k >= points.size():
		return 0.0
	var age := t - arrival(k, speed)
	if age < 0.0:
		return 0.0
	if age < 0.25:
		return age / 0.25
	return clampf(1.0 - (age - 0.25) / maxf(0.01, life), 0.0, 1.0)


## When the light running back reaches point `k` (s after it set off).
func arrival(k: int, speed: float) -> float:
	return float(points.size() - 1 - k) * spacing / maxf(1.0, speed)


## How long the whole way takes to light and fade (s).
func duration(speed: float, life: float) -> float:
	return arrival(0, speed) + 0.25 + life
