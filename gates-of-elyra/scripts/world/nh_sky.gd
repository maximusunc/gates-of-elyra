class_name NhSky
extends RefCounted
## NOCTHOLLOW's sky and water, the pure half (docs/worlds/nocthollow.md). No nodes: numbers in, numbers out.
##
##   * `star_at(unix_ms, cfg)`: STARFALL. A star falls every `period_s` on the shared clock and lies glowing where it
##     landed for `lie_s`. Where: one of `spots`, freshly shuffled each fall (DayClock.shuffle over the fall's number),
##     or, on a bright night, one of `mere_spots`. The server's twin is Server.Worlds.Nocthollow.star_at, held to the
##     same vectors (tests/test_nh_sky.gd, server/test/nocthollow_test.exs), so everyone sees the same star in the
##     same place and the server can check a claim honestly.
##   * `bright(day, rule)`: whether tonight is one of the Mere's BRIGHT NIGHTS (every lily-light open wide). A DayClock
##     rule, so the server (for where stars land) and every screen agree. Never announced.
##   * `compass(from, to)`: which way something lies, in a word ("north-east").
##   * `streak(center, toward, half)`: where a falling star crosses the view.
##   * `edge_point(view, toward, inset)`: where on the edge of the view a light far off shows (FAR LIGHTS).
## World y grows downward; screen up is north.


const DIRECTIONS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]


## Whether the UTC `day` is a bright night by `rule` (a DayClock rule: `{ occasional: { every, salt } }`).
static func bright(day: int, rule: Dictionary) -> bool:
	return not DayClock.pick(day, 1, rule).is_empty()


## The star at `unix_ms` for a `starfall` block: { n, fall_ms, since_ms, lying, mere, spot, pos }. `n` is the fall's
## number (unix_ms / period), `fall_ms` when it fell, `since_ms` how long ago, `lying` whether it still glows where it
## landed, `mere` whether it came down by the Mere (a bright night, judged on the day it fell), `spot` its index in
## `spots` (or `mere_spots`), `pos` where. With no spots, `spot` is -1 and it is never lying.
static func star_at(unix_ms: int, cfg: Dictionary) -> Dictionary:
	var period := maxi(1, int(cfg.get("period_s", 360))) * 1000
	var lie := clampi(int(cfg.get("lie_s", 300)) * 1000, 0, period)
	var n := floori(float(unix_ms) / float(period)) if unix_ms < 0 else unix_ms / period
	var fall_ms := n * period
	var since := unix_ms - fall_ms
	var mere_spots: Array = cfg.get("mere_spots", [])
	var rule: Variant = cfg.get("bright", null)
	var mere := not mere_spots.is_empty() and rule is Dictionary and bright(DayClock.day_of(fall_ms), rule)
	var spots: Array = mere_spots if mere else cfg.get("spots", [])
	var spot := -1
	var pos := Vector2.ZERO
	if not spots.is_empty():
		spot = int(DayClock.shuffle(n, spots.size(), 1, int(cfg.get("salt", 0)))[0])
		var p: Array = spots[spot]
		pos = Vector2(float(p[0]), float(p[1]))
	return { "n": n, "fall_ms": fall_ms, "since_ms": since, "lying": spot >= 0 and since < lie, "mere": mere,
		"spot": spot, "pos": pos }


## The compass word for the way from `from` to `to` (screen up is north), or "" if they're the same place.
static func compass(from: Vector2, to: Vector2) -> String:
	var d := to - from
	if d.length() < 0.5:
		return ""
	var sector := int(round(atan2(d.y, d.x) / (PI / 4.0)))
	return DIRECTIONS[posmod(sector, 8)]


## A falling star's path across the view: [start, end]. It runs parallel to the way from `center` to `toward` (or a
## gentle slant down to the right when there's no way to point), `1.3 * min(half.x, half.y)` long, starting a
## little behind the middle so most of its fall is on the far side, where it's heading. It passes a little to the
## upper side of `center` (0.4 of the short half), so it crosses the sky over you rather than through you.
static func streak(center: Vector2, toward: Vector2, half: Vector2) -> Array:
	var d := toward - center
	d = d.normalized() if d.length() > 0.5 else Vector2(0.9, 0.44).normalized()
	var short := minf(absf(half.x), absf(half.y))
	var side := Vector2(-d.y, d.x)
	if side.y > 0.0 or (is_zero_approx(side.y) and side.x > 0.0):
		side = -side
	var c := center + side * short * 0.4
	var length := 1.3 * short
	return [c - d * length * 0.35, c + d * length * 0.65]


## Where a light at `toward`, outside the `view`, shows on the view's edge: the point where the line from the view's
## middle toward it leaves the view shrunk by `inset` on every side. A `toward` inside the shrunk view is returned
## as it is.
static func edge_point(view: Rect2, toward: Vector2, inset: float) -> Vector2:
	var r := view.grow(-inset)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return view.get_center()
	if r.has_point(toward):
		return toward
	var c := r.get_center()
	var d := toward - c
	var half := r.size * 0.5
	var tx := INF if is_zero_approx(d.x) else half.x / absf(d.x)
	var ty := INF if is_zero_approx(d.y) else half.y / absf(d.y)
	return c + d * minf(tx, ty)
