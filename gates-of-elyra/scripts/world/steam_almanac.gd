class_name SteamAlmanac
extends RefCounted
## STEAMHOLLOW's rhythms, as pure functions of the shared clock (docs/worlds/steamhollow.md), so every screen agrees
## with nothing sent:
##   * the mist's ODD DAYS: one UTC day in every `every` is odd (DayClock.occasional, two kinds), never announced:
##     a THIN day, when the mist draws back, or a FLOAT day, when little paper lanterns drift on the Grand Soak;
##   * where each floating lantern is at a given moment (a slow orbit of its own round the pool);
##   * which of today's spots a daily find is at (the same DayClock.pick the server uses);
##   * which lit things are near enough to hold a room in the mist (the nearest few).
## No nodes, no state.

const NONE := -1
const THIN := 0
const FLOAT := 1


## Today's odd kind: NONE on an ordinary day, else THIN or FLOAT.
static func odd_kind(day: int, every: int, salt: int) -> int:
	if every < 2:
		return NONE
	return DayClock.occasional(day, every, 2, salt)


## Where floating lantern `i` of `n` is at `unix_ms`: each on its own circle (between `inner` and `outer` from the
## centre) at its own slow pace (a round takes about `period` s), with a small bob in and out, so they drift past one
## another and never bunch. The same for everyone (the shared clock).
static func float_at(i: int, n: int, unix_ms: int, center: Vector2, inner: float, outer: float, period: float) -> Vector2:
	var k := float(i)
	var frac_r := fposmod(k * 0.618034, 1.0)
	var r := lerpf(inner, outer, frac_r)
	var pace := 0.65 + 0.35 * fposmod(k * 0.381966 + 0.2, 1.0)   # rounds per period, each its own
	var dir := 1.0 if i % 2 == 0 else -1.0                        # alternate ones drift the other way
	var t := float(unix_ms % 86400000) / 1000.0
	var a := TAU * (k / maxf(1.0, float(n))) + dir * TAU * pace * t / maxf(1.0, period)
	var bob := sin(t * TAU / (period * 0.37) + k * 1.7) * 6.0
	return center + Vector2(cos(a), sin(a)) * (r + bob)


## The first live spot of a find today (or -1): what the server's `daily_find` rule says (DayClock.pick).
static func today_spot(day: int, n: int, rule: Dictionary) -> int:
	var live: Array = DayClock.pick(day, n, rule)
	return int(live[0]) if not live.is_empty() else -1


## Of `points`, the indices within `within` of `from`, nearest first, at most `count` of them.
static func nearest(points: Array, from: Vector2, within: float, count: int) -> Array:
	var near: Array = []
	for i in points.size():
		var d := (points[i] as Vector2).distance_to(from)
		if d <= within:
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	for p in near.slice(0, maxi(0, count)):
		out.append(int(p[1]))
	return out
