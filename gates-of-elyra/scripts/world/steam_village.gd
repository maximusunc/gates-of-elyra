class_name SteamVillage
extends RefCounted
## STEAMHOLLOW's small rules for finding each other in the fog (docs/worlds/steamhollow.md), as pure functions: no
## nodes, no state. The world's own director turns the answers into the mist, the steam and the companion's ears.
##   * THE GRAND SOAK: how much the mist lifts over the pool for the people in it (`company_radius`, eased by
##     `ease_toward`), and whether a soaker has soaked long enough to come out steaming (`steams`);
##   * HEARING EACH OTHER: which of the people in the world your companion turns its head toward (`unseen_nearest`:
##     the nearest one you can't see but it can hear);
##   * THE FOG BELL: how far its shiver through the mist has spread, and how strongly, `t` seconds after it's rung
##     (`ripple`).


## The radius of clear air over the Grand Soak for `soakers` people in the water: none for nobody, `base` for one, and
## `per` more for each one after, up to `most`.
static func company_radius(soakers: int, base: float, per: float, most: float) -> float:
	if soakers <= 0:
		return 0.0
	return minf(most, base + per * float(soakers - 1))


## Ease `current` toward `target`: up at `most / rise` px a second, back down at `most / fall` (slower, so the clear
## air lingers a while after people climb out).
static func ease_toward(current: float, target: float, delta: float, most: float, rise: float, fall: float) -> float:
	if target > current:
		return minf(target, current + delta * most / maxf(0.05, rise))
	return maxf(target, current - delta * most / maxf(0.05, fall))


## Seconds a soaker steams for once they climb out: `steam_seconds` if they soaked at least `warm_after`, else none.
static func steams(soaked: float, warm_after: float, steam_seconds: float) -> float:
	return steam_seconds if soaked >= warm_after else 0.0


## Of `others` (positions of the people in the world), the index of the nearest one you can't see from `from` (further
## than `sight`) but who is within `reach`; -1 if there's nobody like that.
static func unseen_nearest(from: Vector2, others: Array, sight: float, reach: float) -> int:
	var best := -1
	var best_d := INF
	for i in others.size():
		var o: Variant = others[i]
		if not (o is Vector2):
			continue
		var d := from.distance_to(o)
		if d > sight and d <= reach and d < best_d:
			best = i
			best_d = d
	return best


## The fog bell's shiver through the mist `t` seconds after it was rung: Vector2(radius, strength). It spreads out
## fast (most of the way in the first third), then fades over the rest of `seconds`; nothing before or after.
static func ripple(t: float, seconds: float, radius: float) -> Vector2:
	if t < 0.0 or t >= seconds or seconds <= 0.0:
		return Vector2.ZERO
	var k := t / seconds
	var spread := 1.0 - pow(1.0 - clampf(k / 0.35, 0.0, 1.0), 2.0)
	var strength := 1.0 - smoothstep(0.3, 1.0, k)
	return Vector2(radius * spread, strength)
