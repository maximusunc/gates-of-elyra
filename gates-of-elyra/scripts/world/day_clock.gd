class_name DayClock
extends RefCounted
## THE WORLD KIT's shared clock rules (docs/world-kit.md, "Rhythms"): pure functions of the UTC day, so every client
## and the server agree on "what is today like here" with nothing stored or sent. The server's twin is
## `Server.DayClock`, held to the same test vectors (tests/test_day_clock.gd and server/test/day_clock_test.exs: keep
## them equal).
##
## Generalised from Dozewood's three calendars (which keep their own scripts and vectors):
##   * `occasional`: "one day in every block of `every`, never announced" (Odd Nights). With `every` 6, two kinds and
##     salt 0 it IS OddNights.kind (which now asks this).
##   * `rotate`: `per_day` of `n` spots, shifting along by `per_day` each day (the Nightly Dream's hollows, made general).
##   * `shuffle`: `per_day` of `n`, in cycles just long enough for each to come up once, each cycle a fresh shuffle
##     (Deep Night's moon-flowers; with salt 0 it matches MoonAlmanac.open_today).
##
## `pick` reads a spec `rule` ({ mode, per_day, salt, occasional }) and answers which spot indices are live on a day.
## No node references: numbers in, numbers out.

const MASK := 0xFFFFFFFF
const DAY_MS := 86_400_000


## The UTC day number of a moment (ms since the Unix epoch).
static func day_of(unix_ms: int) -> int:
	return floori(float(unix_ms) / float(DAY_MS)) if unix_ms < 0 else unix_ms / DAY_MS


static func _floor_div(a: int, b: int) -> int:
	return floori(float(a) / float(b)) if a < 0 else a / b


## A small integer hash of a block number and a salt, 0..2^32-1 (OddNights.mix when salt is 0).
static func mix(b: int, salt := 0) -> int:
	var x := (b * 0x27D4EB2F + 0x165667B1 + salt * 0x9E3779B1) & MASK
	x = x ^ (x >> 15)
	x = (x * 0x2C1B3C6D) & MASK
	x = x ^ (x >> 12)
	x = (x * 0x297A2D39) & MASK
	return x ^ (x >> 15)


## Whether UTC `day` is the one odd day of its block of `every` days, and which of `kinds` kinds it is: the kind's
## index (0..kinds-1), or -1 for an ordinary day. Exactly one day in every block is odd.
static func occasional(day: int, every: int, kinds := 1, salt := 0) -> int:
	every = maxi(every, 1)
	kinds = maxi(kinds, 1)
	var h := mix(_floor_div(day, every), salt)
	if posmod(day, every) != h % every:
		return -1
	return (h >> 8) % kinds


## `per_day` of `n` spot indices (ascending), shifting along by `per_day` each day.
static func rotate(day: int, n: int, per_day: int) -> Array:
	if n <= 0:
		return []
	per_day = clampi(per_day, 1, n)
	var start := posmod(day * per_day, n)
	var out: Array = []
	for j in per_day:
		out.append((start + j) % n)
	out.sort()
	return out


## The shuffle's hash of (cycle, index): MoonAlmanac.mix when salt is 0.
static func shuffle_mix(c: int, i: int, salt := 0) -> int:
	var x := (c * 73856093 + i * 19349663 + 0x5BD1E995 + salt * 83492791) & MASK
	x = x ^ (x >> 15)
	x = (x * 0x2C1B3C6D) & MASK
	x = x ^ (x >> 12)
	x = (x * 0x297A2D39) & MASK
	return x ^ (x >> 15)


## `per_day` of `n` (ascending): each comes up once a cycle, each cycle a fresh shuffle.
static func shuffle(day: int, n: int, per_day: int, salt := 0) -> Array:
	if n <= 0:
		return []
	per_day = clampi(per_day, 1, n)
	var length := maxi(1, (n + per_day - 1) / per_day)
	var c := _floor_div(day, length)
	var s := posmod(day, length)
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ha := shuffle_mix(c, a, salt)
		var hb := shuffle_mix(c, b, salt)
		return ha < hb or (ha == hb and a < b))
	var slice: Array = order.slice(s * per_day, s * per_day + per_day)
	for i in order:   # the last day of an uneven cycle tops up from the start of the order
		if slice.size() >= per_day:
			break
		if not slice.has(i):
			slice.append(i)
	slice.sort()
	return slice


## Which of `n` spots are live on `day` under a spec `rule` ({} for "every spot, every day"):
##   mode "every" (default) | "rotate" | "shuffle"; per_day (default 1); salt (this world's own integer, default 0);
##   occasional { every: N, salt }: only on the one odd day of each block of N (none otherwise).
static func pick(day: int, n: int, rule: Dictionary) -> Array:
	if n <= 0:
		return []
	var salt := int(rule.get("salt", 0))
	var occ: Variant = rule.get("occasional", null)
	if occ is Dictionary:
		var o := occ as Dictionary
		if occasional(day, maxi(int(o.get("every", 6)), 1), 1, int(o.get("salt", salt))) < 0:
			return []
	var per_day := maxi(int(rule.get("per_day", 1)), 1)
	match String(rule.get("mode", "every")):
		"rotate":
			return rotate(day, n, per_day)
		"shuffle":
			return shuffle(day, n, per_day, salt)
	return range(n)
