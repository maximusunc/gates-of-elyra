class_name HzMeadow
extends RefCounted
## FARMEADOW's living rules, as pure logic (no nodes): the things the meadow does that everyone sees the same, and
## the small choices its director makes (docs/worlds/farmeadow.md). Everything here is a function of its inputs, so
## it can be tested without a scene and every screen agrees.
##
##   * THE WIND: where it comes from and how hard it blows, a pure function of the shared clock. Each UTC day has
##     its prevailing quarter; through the day it veers slowly either side of it, and every quarter of an hour or so
##     there is a lull, when it all but drops. The four windmills turn their caps into it and their sails go round
##     with it; the kites stream down it.
##   * THE MILLS: a cap turns slowly toward the wind (a few degrees a second), so you can watch one come round
##     through its views; the sails' quarter-turn phase advances with the wind's strength (and, in a lull, a mill
##     nobody is looking at still moves its sails a little: you come back to it and they've shifted).
##   * KITES: where a kite flown from a post hangs (the ground point under it and its height), down the wind, higher
##     in a breeze and low in a lull, with a slow sway. Two kites up at once sway together.
##   * HIDE AND SEEK: which haystack your companion hides behind (one standing between it and you) and where.
##   * THE LONG WALK: whether a walk from the road's end to the keep counts.

const DAY_MS := 86400000


## A small hash of two integers, 0..1 (DayClock.mix underneath).
static func hash01(a: int, b: int) -> float:
	return float(DayClock.mix(a, b)) / 4294967296.0


static func _f(cfg: Dictionary, key: String, d: float) -> float:
	return float(cfg.get(key, d))


# ------------------------------------------------------------------------------------------------------- the wind

## The wind at a moment: Vector2(bearing it blows FROM, in degrees 0..360, 0 north, clockwise; strength 0..1).
## `cfg`: base_deg (the usual quarter it comes from), day_swing (how far a day's prevailing wind strays from it),
## veer_deg / veer_period_s (the slow veer through the day), gust_period_s (the main rise and fall), lull_every_s /
## lull_s (one lull in each block, at a hashed moment), lull_floor (how little is left in a lull), salt.
static func wind_at(unix_ms: int, cfg: Dictionary) -> Vector2:
	var salt := int(cfg.get("salt", 0))
	var day := DayClock.day_of(unix_ms)
	var t := float(unix_ms) / 1000.0   # seconds (GDScript floats are doubles: plenty of precision)
	var base := _f(cfg, "base_deg", 225.0) + (hash01(day, salt) - 0.5) * 2.0 * _f(cfg, "day_swing", 45.0)
	var veer := _f(cfg, "veer_deg", 35.0) * sin(TAU * t / _f(cfg, "veer_period_s", 5400.0) + hash01(day, salt + 1) * TAU)
	var bearing := fposmod(base + veer, 360.0)
	var gust := _f(cfg, "gust_period_s", 310.0)
	var s := 0.58 + 0.24 * sin(TAU * t / gust) + 0.12 * sin(TAU * t / (gust * 0.31) + 1.3)
	s *= lull_factor(unix_ms, cfg)
	return Vector2(bearing, clampf(s, 0.0, 1.0))


## How much of the wind is left (1 = all of it): one soft lull in each block of `lull_every_s`, at a hashed moment.
static func lull_factor(unix_ms: int, cfg: Dictionary) -> float:
	var every := maxi(int(_f(cfg, "lull_every_s", 900.0) * 1000.0), 1000)
	var len_ms := clampi(int(_f(cfg, "lull_s", 100.0) * 1000.0), 1000, every - 1000)
	var block := DayClock._floor_div(unix_ms, every)
	var start := int(hash01(block, int(cfg.get("salt", 0)) + 7) * float(every - len_ms))
	var into := unix_ms - block * every - start
	if into < 0 or into > len_ms:
		return 1.0
	var edge := minf(float(into), float(len_ms - into)) / maxf(1.0, minf(20000.0, len_ms * 0.3))
	var k := clampf(edge, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return lerpf(1.0, _f(cfg, "lull_floor", 0.06), k)


## Whether the wind has all but dropped (a lull, or nearly).
static func is_lull(strength: float, cfg: Dictionary) -> bool:
	return strength < _f(cfg, "still_below", 0.15)


## The way the wind blows TO, as a unit vector on the ground (world: +y south), from a bearing it blows FROM.
static func downwind(from_deg: float) -> Vector2:
	var r := deg_to_rad(from_deg)
	return -Vector2(sin(r), -cos(r))


# ------------------------------------------------------------------------------------------------------ the mills

## A mill's cap a step nearer the wind: `facing` (radians, the bearing its front faces) turned toward `from_deg` by
## at most `deg_per_s * delta` degrees, the short way round.
static func turn_cap(facing: float, from_deg: float, deg_per_s: float, delta: float) -> float:
	var want := deg_to_rad(from_deg)
	var d := angle_difference(facing, want)
	var step := deg_to_rad(deg_per_s) * delta
	if absf(d) <= step:
		return wrapf(want, 0.0, TAU)
	return wrapf(facing + signf(d) * step, 0.0, TAU)


## The sails' phase (in quarter turns: 1.0 brings them back to where they look the same) after `delta` seconds.
## `rate` quarter-turns a second at full strength; nothing in a lull, except that a mill nobody is looking at
## (`seen` false) creeps on at `unseen_rate` anyway.
static func sail_step(phase: float, strength: float, delta: float, seen: bool, cfg: Dictionary) -> float:
	var r := 0.0 if is_lull(strength, cfg) else _f(cfg, "sail_rate", 1.4) * strength
	if not seen:
		r = maxf(r, _f(cfg, "unseen_rate", 0.35))
	return fposmod(phase + r * delta, 1.0)


## Which of `frames` sail frames a phase shows.
static func sail_frame(phase: float, frames: int) -> int:
	return clampi(int(floor(fposmod(phase, 1.0) * frames)), 0, maxi(frames - 1, 0))


# ------------------------------------------------------------------------------------------------------- the kites

## Where a kite flown from `post` hangs: { ground: Vector2 (the point on the ground under it), height: float, tilt }.
## `index` sets its own sway; `together` (two or more up) makes every kite sway in step. `cfg`: line ([near, far]
## along the ground), height ([low, high]), sway (units), sway_period_s.
static func kite_pose(post: Vector2, unix_ms: int, wind: Vector2, index: int, together: bool, cfg: Dictionary) -> Dictionary:
	var s := clampf(wind.y, 0.0, 1.0)
	var line: Array = cfg.get("line", [60.0, 110.0])
	var high: Array = cfg.get("height", [46.0, 190.0])
	var down := downwind(wind.x)
	var side := Vector2(-down.y, down.x)
	var t := float(unix_ms) / 1000.0
	var period := _f(cfg, "sway_period_s", 7.0)
	var ph := 0.0 if together else float(index) * 1.7
	var sw := sin(TAU * t / period + ph) * _f(cfg, "sway", 22.0) * (0.4 + 0.6 * s)
	var bob := sin(TAU * t / (period * 0.53) + ph * 1.3) * 6.0
	var along := lerpf(float(line[0]), float(line[1]), s)
	return {
		"ground": post + down * along + side * sw,
		"height": lerpf(float(high[0]), float(high[1]), s) + bob,
		"tilt": sw / maxf(1.0, _f(cfg, "sway", 22.0)) * 0.35,
	}


# ---------------------------------------------------------------------------------------------- hide and seek

## Where your companion hides: behind one of `stacks` (haystack positions), on the far side of it from `from` (where
## you stand), at `off` from its middle. Only a stack at least `near` and at most `far` from you will do, and never
## the one it hid behind last time (`last`); `seed` picks among the rest. { index, spot }, or index -1 if none fits.
## `look_from`, when given, is where the view is seen from (the perspective camera's eye, a way behind you): it hides
## on the far side from THAT, so the stack truly stands between the screen and it.
static func hide_spot(stacks: Array, from: Vector2, last: int, seed: int, off := 24.0, near := 80.0, far := 420.0, look_from := Vector2.INF) -> Dictionary:
	var ok: Array = []
	for i in stacks.size():
		var d := (stacks[i] as Vector2).distance_to(from)
		if i != last and d >= near and d <= far:
			ok.append(i)
	if ok.is_empty():
		return { "index": -1, "spot": from }
	var i: int = ok[DayClock.mix(seed, 31) % ok.size()]
	var st: Vector2 = stacks[i]
	var dir := (st - (from if look_from == Vector2.INF else look_from)).normalized()
	return { "index": i, "spot": st + dir * off }


## Whether you've found it: near enough, or near enough and round the side of the stack it hid behind.
static func found(player: Vector2, companion: Vector2, reach := 46.0) -> bool:
	return player.distance_to(companion) <= reach


## Today's find in the hay (an index into `n` finds), the same for everyone and for the server (DayClock.shuffle).
static func hay_find(day: int, n: int, salt: int) -> int:
	if n <= 0:
		return -1
	return int(DayClock.shuffle(day, n, 1, salt)[0])


# ------------------------------------------------------------------------------------------------ the long walk

## Whether a walk counts: set out from the road's end (`set_out_ms`, or -1 for never) at least `min_s` seconds
## ago, and standing now within `reach` of the keep's door.
static func walk_counts(set_out_ms: int, now_ms: int, pos: Vector2, keep: Vector2, reach: float, min_s: float) -> bool:
	return set_out_ms >= 0 and now_ms - set_out_ms >= int(min_s * 1000.0) and pos.distance_to(keep) <= reach
