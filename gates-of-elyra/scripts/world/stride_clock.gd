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
## A gait with a "beat" (a bird's flight) is in the air: nothing touches the ground, so nothing can slide, and wings
## beat at their own rate (beats a second) however fast it goes. "rise" is how high, in px, its sheet draws it there;
## `height` eases it up off the ground and down again, so it takes off and lands instead of jumping.
##
## "air" says when in the stride (0 to 1) all its paws are off the ground: `lift` rises then and is 0 while they're down,
## so whatever raises the whole animal (a glad companion's spring) follows its legs. A gait without one never leaves the
## ground (a cat's walk).
##
## One of these per drawn animal. Asking twice at the same moment gives the same answer (a reflection asks again).

const RISE_SECS := 0.18     # to take off, or to land
const LONGEST_GAP := 0.25   # seconds: a longer one (it was off screen) isn't walked through

var _turn := 0.0            # where in the stride it is, 0..1
var _gait := 0
var _last := -1.0
var _aloft := -1.0          # 0 on the ground, 1 at its flying height; -1 before it was first drawn
var _aloft_at := 0.0


static func has_gaits(sheet: Dictionary) -> bool:
	return not (sheet.get("gaits", []) as Array).is_empty()


## The gait this animal flies with, or {} for one that doesn't.
static func flight(sheet: Dictionary) -> Dictionary:
	for g in sheet.get("gaits", []):
		if (g as Dictionary).has("beat"):
			return g
	return {}


## Whether the gait it's moving in is a flying one (asked of an animal on the move; a still one stands).
func in_air(sheet: Dictionary) -> bool:
	var gaits: Array = sheet.get("gaits", [])
	return _gait < gaits.size() and (gaits[_gait] as Dictionary).has("beat")


## How far up (negative) or down (positive) to draw it, in px, while it takes off or lands: 0 once it's there.
func height(sheet: Dictionary, flying: bool, time: float) -> float:
	var rise := float(flight(sheet).get("rise", 0.0)) * float(sheet.get("size", 1.0))
	var want := 1.0 if flying else 0.0
	if _aloft < 0.0:
		_aloft = want
	_aloft = move_toward(_aloft, want, maxf(0.0, time - _aloft_at) / RISE_SECS)
	_aloft_at = time
	var k := smoothstep(0.0, 1.0, _aloft)
	return rise * (1.0 - k) if flying else -rise * k


## How high it is off the ground right now, in px, as last drawn: for whatever is attached to it (an emote).
func up(sheet: Dictionary) -> float:
	return float(flight(sheet).get("rise", 0.0)) * float(sheet.get("size", 1.0)) * smoothstep(0.0, 1.0, maxf(0.0, _aloft))


## How far through a leap it is right now, 0 (a paw is down) to 1 (highest), as last drawn; less when it leaves the ground
## more than once a stride, since those are smaller. In flight 0: the wings do the lifting.
func lift(sheet: Dictionary) -> float:
	var gaits: Array = sheet.get("gaits", [])
	if _gait >= gaits.size():
		return 0.0
	var air: Array = (gaits[_gait] as Dictionary).get("air", [])
	if air.is_empty():
		return 0.0
	var k := maxf(0.0, cos(TAU * air.size() * (_turn - float(air[0]))))
	return k * k / air.size()


## The sheet column to draw at `time` (seconds), moving at `speed` px/s (negative: stepping backwards). `steady`: the speed
## to choose the gait by, for a mover whose own is uneven (another player's, eased along between updates).
func column(sheet: Dictionary, speed: float, time: float, steady := -1.0) -> int:
	var gaits: Array = sheet["gaits"]
	var pace := absf(speed) if steady < 0.0 else steady
	_gait = _choose(gaits, mini(_gait, gaits.size() - 1), pace)
	var g: Dictionary = gaits[_gait]
	var dt := clampf(time - _last, 0.0, LONGEST_GAP) if _last >= 0.0 else 0.0
	_last = time
	if g.has("beat"):
		_turn = fposmod(_turn + float(g["beat"]) * dt, 1.0)
	else:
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
