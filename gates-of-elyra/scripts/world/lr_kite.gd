class_name LrKite
extends RefCounted
## LOFTREACH's YOUR OWN KITE and PAPER BIRDS (docs/worlds/loftreach.md, the owner's yes of 2026-12-06), as pure
## functions: numbers in, numbers out, no nodes. The world director's kite runner (mechanics/worlds/loftreach_kites.gd)
## and its views ask these; the server's twin (Server.Worlds.LrKite) holds the look's format to the same vectors.
##
##   * a kite's LOOK: one of each authored list (shape, colour, tail), kept on the item as "s.c.t" (indices). Nothing
##     is free text and nothing is free drawing;
##   * flying it: how far it is let out as it climbs and comes down, how long its line is (longest out over the drop),
##     where it flies (LrSky.kite_tip, the shared wind) and where its tail's shadow runs on the ground;
##   * a PAPER BIRD let go on the wind: where it is, how high, how faded, at any moment after it was let go, the same
##     on every screen from the place, the wind and the server's seed; when it leaves the islands (over the drop it
##     glides down into the cloud sea, otherwise it climbs into the high clouds), and when it is gone;
##   * today's paper colour (DayClock.shuffle: the same for everyone).


## A look as "s.c.t" (shape, colour, tail indices).
static func encode(look: Array) -> String:
	if look.size() != 3:
		return ""
	return "%d.%d.%d" % [int(look[0]), int(look[1]), int(look[2])]


## "s.c.t" back to [s, c, t], or [] when it isn't one of `sizes` ([shapes, colours, tails]).
static func decode(s: String, sizes: Array) -> Array:
	var parts := s.split(".")
	if parts.size() != 3:
		return []
	var out: Array = []
	for p in parts:
		if not p.is_valid_int():
			return []
		out.append(int(p))
	return out if valid(out, sizes) else []


## Whether `look` is one choice from each list (`sizes` = [n shapes, n colours, n tails]).
static func valid(look: Array, sizes: Array) -> bool:
	if look.size() != 3 or sizes.size() != 3:
		return false
	for i in 3:
		var v: Variant = look[i]
		if not (v is int or v is float) or float(v) != floorf(float(v)):
			return false
		if int(v) < 0 or int(v) >= int(sizes[i]):
			return false
	return true


## The list sizes of a spec's `own_kite` block.
static func sizes_of(cfg: Dictionary) -> Array:
	return [(cfg.get("shapes", []) as Array).size(), (cfg.get("colors", []) as Array).size(), (cfg.get("tails", []) as Array).size()]


## How far the kite is let out (0 under your arm .. 1 all the way), after `delta` s: it climbs over `climb` s while
## flying and comes down over `fall` s once reeled in.
static func let_out(cur: float, flying: bool, delta: float, climb: float, fall: float) -> float:
	if flying:
		return minf(1.0, cur + delta / maxf(0.05, climb))
	return maxf(0.0, cur - delta / maxf(0.05, fall))


## The line's length: `line.long` when the sky is open downwind (out over the drop), else `line.short`.
static func line_length(open: bool, line: Dictionary) -> float:
	return float(line.get("long", 230.0)) if open else float(line.get("short", 150.0))


## Where a kite's line meets the hand of someone standing at `pos`.
static func hand(pos: Vector2) -> Vector2:
	return pos + Vector2(5.0, -14.0)


## A flier's own sway (radians), so two kites side by side don't swing together. Stable for an id.
static func phase_of(id: String) -> float:
	var h := 0
	for i in id.length():
		h = (h * 31 + id.unicode_at(i)) % 100003
	return float(h % 1000) / 1000.0 * TAU


## Where a kite flies from `anchor`: LrSky.kite_tip (the shared wind, its swing and bob).
static func tip(anchor: Vector2, length: float, wind: Vector2, up: float, t: float, phase: float) -> Vector2:
	return LrSky.kite_tip(anchor, length, wind, up, t, phase)


## Where the kite's shadow falls on the ground: the tip without its height (the companion chases this).
static func ground_under(anchor: Vector2, length: float, wind: Vector2, up: float, t: float, phase: float) -> Vector2:
	var l := length * clampf(up, 0.0, 1.0)
	var tt := t * 0.9 + phase
	var w := wind.normalized() if wind.length() > 0.0 else Vector2.RIGHT
	var flat := Vector2(w.x, w.y * 0.5)
	return anchor + flat * l * (0.60 + 0.06 * sin(tt * 0.7)) + Vector2(0.0, 8.0)


## How long a bird-shaped companion stays up beside your kite, by bond (0..1).
static func bird_stay(bond: float, low: float, high: float) -> float:
	return lerpf(low, high, clampf(bond, 0.0, 1.0))


# ---------------------------------------------------------------------------------------------------- paper birds
## Today's paper colour (an index into `n` papers): the same for everyone.
static func paper_today(day: int, n: int, salt: int) -> int:
	var p: Array = DayClock.shuffle(day, n, 1, salt)
	return int(p[0]) if not p.is_empty() else -1


## The ground point a paper bird is over, `t` s after it was let go at `at` into wind `wind` (seed: the server's).
static func bird_ground(at: Vector2, wind: Vector2, seed: int, t: float, f: Dictionary) -> Vector2:
	var w := wind.normalized() if wind.length() > 0.0 else Vector2.RIGHT
	var flat := Vector2(w.x, w.y * 0.5)
	var side := flat.orthogonal().normalized()
	var s1 := float(posmod(seed, 997)) / 997.0 * TAU
	var tt := maxf(0.0, t)
	return at + flat * float(f.get("speed", 34.0)) * tt + side * float(f.get("sway", 18.0)) * sin(tt * 0.8 + s1) * minf(1.0, tt / 3.0)


## When a paper bird let go at `at` first leaves the islands (`on_ground`: a ground test), sampled every `step` s up
## to its `life`; -1 when it stays over land all its life.
static func bird_edge_time(at: Vector2, wind: Vector2, seed: int, f: Dictionary, on_ground: Callable) -> float:
	if not on_ground.is_valid():
		return -1.0
	var life := float(f.get("life", 22.0))
	var step := maxf(0.05, float(f.get("step", 0.25)))
	var t := step
	while t < life:
		if not bool(on_ground.call(bird_ground(at, wind, seed, t, f))):
			return t
		t += step
	return -1.0


## When a paper bird is gone: ten seconds after it went over the edge (it has sunk into the cloud sea), or at the end of
## its life (it has climbed into the high clouds).
static func bird_end(edge_t: float, f: Dictionary) -> float:
	var life := float(f.get("life", 22.0))
	return edge_t + 10.0 if edge_t >= 0.0 and edge_t < life else life


## A paper bird `t` s after it was let go: { pos (the ground point under it), lift (px above that ground; below zero
## once it has glided down past the islands), alpha, scale, look (which way it flies), flap (-1..1) }.
static func bird_at(at: Vector2, wind: Vector2, seed: int, t: float, edge_t: float, f: Dictionary) -> Dictionary:
	var w := wind.normalized() if wind.length() > 0.0 else Vector2.RIGHT
	var flat := Vector2(w.x, w.y * 0.5)
	var s2 := float(posmod(seed / 997, 991)) / 991.0 * TAU
	var life := float(f.get("life", 22.0))
	var tt := maxf(0.0, t)
	var pos := bird_ground(at, wind, seed, tt, f)
	var lift := 12.0 + float(f.get("rise", 46.0)) * (1.0 - exp(-tt / 1.6)) + 8.0 * sin(tt * 1.3 + s2) * minf(1.0, tt / 2.0)
	var alpha := 1.0
	var scale := 1.0
	if edge_t >= 0.0 and edge_t < life and tt > edge_t:
		var d := tt - edge_t
		lift -= float(f.get("sink", 34.0)) * d
		scale = clampf(1.0 - d * 0.06, 0.35, 1.0)
		alpha = clampf(1.0 - maxf(0.0, d - 6.0) / 4.0, 0.0, 1.0)
	elif (edge_t < 0.0 or edge_t >= life) and tt > life - 4.0:
		var u := tt - (life - 4.0)
		lift += 18.0 * u * u
		scale = clampf(1.0 - u * 0.08, 0.6, 1.0)
		alpha = clampf(1.0 - u / 4.0, 0.0, 1.0)
	var ahead := bird_ground(at, wind, seed, tt + 0.1, f) - pos
	return { "pos": pos, "lift": lift, "alpha": alpha, "scale": scale,
		"look": ahead.normalized() if ahead.length() > 0.001 else flat.normalized(), "flap": sin(tt * 7.0 + s2) }
