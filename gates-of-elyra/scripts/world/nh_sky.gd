class_name NhSky
extends RefCounted
## NOCTHOLLOW's sky and water, the pure half (docs/worlds/nocthollow.md). No nodes: numbers in, numbers out.
##
##   * `bright(day, rule)`: whether tonight is one of the Mere's BRIGHT NIGHTS (every lily-light open wide). It is the
##     same DayClock rule the mere-drop's daily find uses, so the server (Server.DailyFinds) and every screen agree, and
##     the find and the bright water always come together. Never announced.
##   * `compass(from, to)`: which way something lies, in a word ("north-east"), for the falling star's line.
##   * `streak(center, toward, half)`: where a falling star crosses the view: a line through the middle of the screen,
##     heading the way `toward` lies from `center`, long enough to read across the sky. World y grows downward.


const DIRECTIONS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]


## Whether the UTC `day` is a bright night by `rule` (a DayClock rule: `{ occasional: { every, salt }, ... }`).
static func bright(day: int, rule: Dictionary) -> bool:
	return not DayClock.pick(day, 1, rule).is_empty()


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
