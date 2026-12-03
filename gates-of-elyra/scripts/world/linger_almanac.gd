class_name LingerAlmanac
extends RefCounted
## LINGERLONG's small rules for living there (docs/worlds/lingerlong.md), pure and tested (tests/test_linger_almanac.gd).
## No nodes: numbers in, numbers out. The world's own director (mechanics/worlds/lingerlong.gd) draws from them.
##
##   * SOMEBODY'S BIRTHDAY: whether a UTC day is one, by the birthday cake's own daily-find rule (DayClock.pick), so the
##     decorations, the cake and the server always agree. About one day in eight; never announced.
##   * WAVING BACK: a wave answers another when it comes within `window` s after it (either of you first).
##   * THE FOUNTAIN RISES FOR COMPANY: how much company is sitting round it (each sitter adds some, up to 1), eased up
##     quickly and back down slowly, and how high the jets should stand for it.
##   * BUNTING: the points along a string hung between two posts, sagging in the middle, a flag every `spacing` px.
##   * LETTING THE AFTERNOON GO: how far the view has drifted out over the pool toward the edge (0 home .. 1 out),
##     easing toward where it should be, and where the camera looks from there.


## Whether UTC `day` is somebody's birthday: the cake find (`rule`, over its `spots` spots) is live that day.
static func is_birthday(day: int, rule: Dictionary, spots: int) -> bool:
	if spots <= 0 or rule.is_empty():
		return false
	return not DayClock.pick(day, spots, rule).is_empty()


## Whether a wave at `later` s answers one at `earlier` s: after it, and within `window` s.
static func waved_back(earlier: float, later: float, window: float) -> bool:
	return later >= earlier and later - earlier <= maxf(0.0, window)


## How much company `sitters` people sitting round the fountain make (0..1), `per` each.
static func company_for(sitters: int, per: float) -> float:
	return clampf(float(maxi(sitters, 0)) * maxf(0.0, per), 0.0, 1.0)


## Company `c` eased toward `target` over `delta` s: up over about `rise` s, back down over about `fall` s (people
## leaving, the fountain settles slowly). Lands exactly on the target at the end.
static func ease_company(c: float, target: float, delta: float, rise: float, fall: float) -> float:
	var secs := rise if target > c else fall
	var n := move_toward(c, target, delta / maxf(0.01, secs))
	return clampf(n, 0.0, 1.0)


## How far the fountain's jets should be swelled for `company` (0..1), at `k` per unit of it.
static func swell_for(company: float, k: float) -> float:
	return clampf(company, 0.0, 1.0) * maxf(0.0, k)


## Points along a string hung from `a` to `b`, sagging `sag` px at its middle (a parabola), one every about
## `spacing` px, both ends included. Where each flag hangs.
static func bunting(a: Vector2, b: Vector2, sag: float, spacing: float) -> Array:
	var out: Array = []
	var n := maxi(1, int(round(a.distance_to(b) / maxf(1.0, spacing))))
	for i in n + 1:
		var t := float(i) / float(n)
		out.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	return out


## The view at the pool's edge: `v` (0..1) eased toward 1 while `out` (sat there with the evening come), else toward
## 0, over about `secs` s. Snaps the last little bit, so it settles exactly at 0 and 1.
static func ease_view(v: float, out: bool, delta: float, secs: float) -> float:
	var target := 1.0 if out else 0.0
	var n := lerpf(v, target, 1.0 - exp(-delta / maxf(0.01, secs)))
	if absf(n - target) < 0.002:
		n = target
	return clampf(n, 0.0, 1.0)


## Where the camera looks, and its zoom, with the view `v` of the way out: from `home` (where you sit) toward
## `home + look`, and from zoom 1 toward `zoom`. Smoothstepped, so it leaves and arrives gently.
static func view_at(home: Vector2, look: Vector2, zoom: float, v: float) -> Dictionary:
	var e := smoothstep(0.0, 1.0, clampf(v, 0.0, 1.0))
	return { "center": home + look * e, "zoom": lerpf(1.0, zoom, e) }
