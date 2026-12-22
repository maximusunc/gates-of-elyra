class_name StrideClock
extends RefCounted
## Keeps an animal's legs in step with the ground it covers, so its paws don't slide. Pure logic: no nodes.
##
## An animal baked from a 3D rig knows how far one stride carries it (its sheet's "gaits": each {col, frames, stride},
## stride in game px at size 1). So the legs aren't played against a clock: they turn over by the distance travelled,
## faster when it hurries and slower when it dawdles. Legs can only turn over so fast before they blur, which is why a
## real animal changes gait instead; a gait with "from" is taken up at that speed (px/s) and dropped again under
## "until", a little lower, so a speed hovering at the border doesn't flicker between the two.
##
## One of these per drawn animal. Asking twice at the same moment gives the same answer (a reflection asks again).

const LONGEST_GAP := 0.25   # seconds: a longer one (it was off screen) isn't walked through

var _turn := 0.0            # where in the stride it is, 0..1
var _gait := 0
var _last := -1.0


static func has_gaits(sheet: Dictionary) -> bool:
	return not (sheet.get("gaits", []) as Array).is_empty()


## The sheet column to draw at `time` (seconds), moving at `speed` px/s (negative: stepping backwards).
func column(sheet: Dictionary, speed: float, time: float) -> int:
	var gaits: Array = sheet["gaits"]
	var pace := absf(speed)
	_gait = _choose(gaits, mini(_gait, gaits.size() - 1), pace)
	var g: Dictionary = gaits[_gait]
	var dt := clampf(time - _last, 0.0, LONGEST_GAP) if _last >= 0.0 else 0.0
	_last = time
	var stride := maxf(1.0, float(g["stride"]) * float(sheet.get("size", 1.0)))
	_turn = fposmod(_turn + speed * dt / stride, 1.0)
	var frames := maxi(1, int(g["frames"]))
	return int(g["col"]) + mini(int(_turn * frames), frames - 1)


static func _choose(gaits: Array, now: int, pace: float) -> int:
	while now + 1 < gaits.size() and pace >= float(gaits[now + 1].get("from", INF)):
		now += 1
	while now > 0 and pace < float(gaits[now].get("until", gaits[now].get("from", 0.0))):
		now -= 1
	return now
