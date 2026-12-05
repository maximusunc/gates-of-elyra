class_name CkAlmanac
## CLICKTON's own rules (docs/worlds/clickton.md, "Living in Clickton"). No nodes: numbers in, numbers out.
##
##   * THE LOT: a model is built in numbered steps; the server keeps, for each step that's on, the time it comes off
##     again (the top step first: `stagger`). How many steps are on at a moment is a pure function of those times
##     (`steps_on`), so every screen takes the model apart at the same pace with nothing sent.
##   * THE HARBOUR WALL: where each slot's brick is on the wall (`slot_center`), and which slot is nearest a place.
##   * REBUILT OVERNIGHT: which colour a building has been rebuilt in on a UTC day, or -1 for its own (`rebuilt_color`),
##     the same on every screen; and whether it changed between two days.
##   * THE COMPANION REBUILDING ITSELF: where each brick of the little burst is, a moment into it (`burst_offset`).
##   * words for a while (`about_days`).


## A stable 32-bit hash of a string (FNV-1a over its UTF-8 bytes): the same on every machine, unlike String.hash().
static func str_hash(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ int(b)) * 16777619) & 0xFFFFFFFF
	return h


static func _mix32(h: int) -> int:
	h = (((h >> 16) ^ h) * 0x45D9F3B) & 0xFFFFFFFF
	h = (((h >> 16) ^ h) * 0x45D9F3B) & 0xFFFFFFFF
	return ((h >> 16) ^ h) & 0xFFFFFFFF


## A stable 0..1 from three integers.
static func hash01(a: int, b: int, salt: int) -> float:
	var h := 2166136261
	for v in [a, b, salt]:
		h = ((h ^ (int(v) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
	return float(_mix32(h)) / 4294967296.0


# ------------------------------------------------------------------------------------------------------ the Lot
## When each of `n` steps comes off (ms, on the same clock as `now`): the top one first, `hold` from now, then one every
## `apart` after it, down to the first step. (The server's twin is `Server.Worlds.Clickton.stagger/4`.)
static func stagger(n: int, now: int, hold: int, apart: int) -> Array:
	var out: Array = []
	for j in n:
		out.append(now + hold + (n - 1 - j) * apart)
	return out


## How many steps are on at `now`, given when each comes off: the run of steps from the bottom that are still there.
static func steps_on(untils: Array, now: int) -> int:
	var k := 0
	for u in untils:
		if int(u) > now:
			k += 1
		else:
			break
	return k


## The moment the next step comes off by itself (ms), or -1 when none is on.
static func next_off(untils: Array, now: int) -> int:
	var k := steps_on(untils, now)
	return int(untils[k - 1]) if k > 0 else -1


## The model on the plan after model `m` is finished (of `n`): the next page.
static func next_model(m: int, n: int) -> int:
	return 0 if n <= 0 else posmod(m + 1, n)


# ------------------------------------------------------------------------------------------------ the Harbour Wall
## The centre of slot `slot`'s front face (row 0 the top course), on a wall whose first brick's left edge is at `x0`
## and whose foot is at `foot`: `stud` px a brick wide, `course` px a course tall.
static func slot_center(slot: int, x0: float, foot: float, cols: int, rows: int, stud: float, course: float) -> Vector2:
	var col := posmod(slot, maxi(1, cols))
	var row := clampi(slot / maxi(1, cols), 0, rows - 1)
	return Vector2(x0 + (col + 0.5) * stud, foot - (rows - row - 0.5) * course)


## The column nearest `x` on the wall.
static func nearest_col(x: float, x0: float, cols: int, stud: float) -> int:
	return clampi(int(floor((x - x0) / stud)), 0, cols - 1)


## Of the slots in `slots` (ints), the one nearest the column `col`, or -1.
static func nearest_slot(slots: Array, col: int, cols: int) -> int:
	var best := -1
	var bd := 1 << 30
	for s in slots:
		var d := absi(posmod(int(s), cols) - col)
		if d < bd or (d == bd and int(s) < best):
			bd = d
			best = int(s)
	return best


## Words for how long ago (days, as a float): "a little while", "a day", "3 days".
static func about_days(days: float) -> String:
	if days < 0.75:
		return "a little while"
	if days < 1.5:
		return "a day"
	return "%d days" % int(round(days))


# ---------------------------------------------------------------------------------------------- rebuilt overnight
## Which colour (an index into a palette of `n`) building `id` has been rebuilt in on UTC day `day`, or -1 for its own:
## the latest day within `look_back` days on which its hash fell under `rate` decides. The same on every screen.
static func rebuilt_color(id: String, day: int, n: int, rate: float, look_back: int) -> int:
	if n <= 0 or rate <= 0.0:
		return -1
	var h := str_hash(id)
	for d in range(day, day - maxi(1, look_back), -1):
		if hash01(h, d, 3) < rate:
			return int(hash01(h, d, 4) * n) % n
	return -1


## Whether building `id` looks different on `today` than it did on `last` (a day it was seen).
static func changed_between(id: String, last: int, today: int, n: int, rate: float, look_back: int) -> bool:
	if last >= today:
		return false
	return rebuilt_color(id, last, n, rate, look_back) != rebuilt_color(id, today, n, rate, look_back)


# --------------------------------------------------------------------------------- the companion rebuilds itself
## Where brick `i` of `n` is, `t` (0..1) into the burst: it flies out on its own arc and back in. Zero at both ends.
static func burst_offset(i: int, n: int, t: float, reach: float) -> Vector2:
	var tt := clampf(t, 0.0, 1.0)
	var ang := TAU * (float(i) + 0.5 * hash01(i, n, 7)) / float(maxi(1, n))
	var r := reach * (0.7 + 0.5 * hash01(i, n, 8)) * sin(PI * tt)
	return Vector2(cos(ang) * r, sin(ang) * r * 0.6 - 10.0 * sin(PI * tt))
