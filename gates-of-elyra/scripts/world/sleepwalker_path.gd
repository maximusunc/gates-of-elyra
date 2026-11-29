class_name SleepwalkerPath
extends RefCounted
## THE SLEEPWALKER (Dozewood's Odd Nights, issue #190): where it is. On a Sleepwalker night a vast, slow, gentle creature
## crosses the wood along a closed route, and where it is, is a pure function of the SHARED CLOCK (like Ohmstead's
## runners, RunnerRoutes): every client works out the same place from the same time, with nothing simulated or sent.
##
## The route is a loop of points; some of them are RESTING PLACES (`rests`: indices into the route), where it stops for
## `rest_s` seconds before walking on at `speed` px/s. Its whole round takes `period()` s and starts again.
##
## When it moves on from a resting place, it has left something there: `gift` is the resting place it last LEFT, and the
## gift lies there until it leaves the next one (so there is always exactly one, and it appears only once it has gone).
##
## Pure logic: no nodes. `t` is seconds on the shared clock (Net.server_unix_ms() / 1000).

var _segs: Array = []      # [{ rest: int (-1 walking), a: Vector2, b: Vector2, start: float, dur: float }]
var _rests: Array = []     # Vector2 per resting place, in the order it reaches them
var _period := 0.0


## `route`: Array of Vector2 (or [x, y]); `rests`: route indices, in route order; `speed` px/s; `rest_s` s per stop.
func _init(route: Array, rests: Array, speed: float, rest_s: float) -> void:
	var pts: Array = []
	for p in route:
		pts.append(p if p is Vector2 else Vector2(float(p[0]), float(p[1])))
	if pts.size() < 2 or speed <= 0.0:
		return
	var stops := {}
	for r in rests:
		var i := int(r)
		if i >= 0 and i < pts.size():
			stops[i] = true
	var t := 0.0
	for i in pts.size():
		if stops.has(i):
			_segs.append({ "rest": _rests.size(), "a": pts[i], "b": pts[i], "start": t, "dur": maxf(0.0, rest_s) })
			_rests.append(pts[i])
			t += maxf(0.0, rest_s)
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var dur := a.distance_to(b) / speed
		if dur > 0.0:
			_segs.append({ "rest": -1, "a": a, "b": b, "start": t, "dur": dur })
			t += dur
	_period = t


## How long one round of the wood takes (s), rests included.
func period() -> float:
	return _period


func rest_count() -> int:
	return _rests.size()


## Resting place `i` (in the order it reaches them).
func rest_at(i: int) -> Vector2:
	return _rests[i] if i >= 0 and i < _rests.size() else Vector2.INF


## Where it is at `t`: { pos, dir (its heading, last heading while resting), resting (bool), rest (the resting place it
## is at, or -1), gift (the resting place it last left: where its gift lies), left (s since it left there), until (s
## until it moves on, while resting; until it arrives at the next one, while walking) }.
func state(t: float) -> Dictionary:
	if _segs.is_empty() or _period <= 0.0:
		return { "pos": Vector2.ZERO, "dir": Vector2.RIGHT, "resting": false, "rest": -1, "gift": -1, "left": 0.0, "until": 0.0 }
	var u := fposmod(t, _period)
	var n := _segs.size()
	var k := 0
	for i in n:
		var s: Dictionary = _segs[i]
		if u < float(s["start"]) + float(s["dur"]) or i == n - 1:
			k = i
			break
	var seg: Dictionary = _segs[k]
	var f := clampf((u - float(seg["start"])) / maxf(0.001, float(seg["dur"])), 0.0, 1.0)
	var resting := int(seg["rest"]) >= 0
	var pos: Vector2 = (seg["a"] as Vector2).lerp(seg["b"], f)
	# heading: this leg's, or (resting) the leg that brought it here
	var dir := Vector2.RIGHT
	for j in n:
		var w: Dictionary = _segs[posmod(k - j, n)]
		if int(w["rest"]) < 0:
			dir = ((w["b"] as Vector2) - (w["a"] as Vector2)).normalized()
			break
	# the resting place it last left, and how long ago
	var gift := -1
	var left := 0.0
	for j in range(1, n + 1):
		var w: Dictionary = _segs[posmod(k - j, n)]
		if int(w["rest"]) >= 0:
			gift = int(w["rest"])
			var end := float(w["start"]) + float(w["dur"])
			left = u - end if end <= u else u + _period - end
			break
	var until := float(seg["start"]) + float(seg["dur"]) - u
	if not resting:
		until = 0.0
		for j in range(0, n):
			var w: Dictionary = _segs[(k + j) % n]
			if int(w["rest"]) >= 0:
				break
			until += float(w["dur"]) - (u - float(w["start"]) if j == 0 else 0.0)
	return { "pos": pos, "dir": dir, "resting": resting, "rest": int(seg["rest"]), "gift": gift, "left": left, "until": until }
