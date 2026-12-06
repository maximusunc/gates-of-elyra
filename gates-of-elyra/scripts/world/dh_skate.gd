class_name DhSkate
extends RefCounted
## SKATING in DRIFTHALLOW (docs/worlds/drifthallow.md, "The owner's three yeses"): its pure rules, state in, state out.
## The world's director (mechanics/worlds/drifthallow.gd) asks these and moves and draws the answers.
##
##   * on_ice: whether a point is on skating ice: the round of Glasswater swept clear every night (every day), or
##     anywhere on the lake on a clear-ice day (a little in from its edge);
##   * wobble: whether a turn is sharp enough, at speed, for a wobble (arms out; you never fall);
##   * pair: whether two skaters are close and moving together enough to link hands, and the gentle pull that keeps
##     them together (each screen pulls its own skater toward the other's way, so it holds on both);
##   * way: how each of the companion's shapes comes onto the ice with you.


## Whether `p` is skating ice. `rink` is Vector3(x, y, r); `lake` is the lake's circles [Vector3(x, y, r)]; on a clear
## day (`clear`) all of the lake counts, `inset` px in from its edge.
static func on_ice(p: Vector2, rink: Vector3, lake: Array, clear: bool, inset: float) -> bool:
	if rink.z > 0.0 and p.distance_to(Vector2(rink.x, rink.y)) <= rink.z:
		return true
	if clear:
		for c in lake:
			var cc := Vector2(c.x, c.y)
			if p.distance_to(cc) <= c.z - inset:
				return true
	return false


## Whether turning from `velocity` toward input `dir` wobbles you: going at least `cfg.speed` and turning back
## sharper than `cfg.turn` (a dot product: -1 straight back).
static func wobble(velocity: Vector2, dir: Vector2, cfg: Dictionary) -> bool:
	if velocity.length() < float(cfg.get("speed", 95.0)) or dir.length() < 0.5:
		return false
	return velocity.normalized().dot(dir.normalized()) < float(cfg.get("turn", -0.55))


## Whether two skaters at `a` and `b`, both on the ice, are near enough (`cfg.near` px) to link hands. Their speeds
## don't have to match: whoever is slower is towed.
static func pair(a: Vector2, b: Vector2, cfg: Dictionary) -> bool:
	return a.distance_to(b) <= float(cfg.get("near", 36.0))


## The gentle pull while holding hands: `mine` eased toward `theirs` (velocities) over `delta` s, at `cfg.pull`.
static func pull(mine: Vector2, theirs: Vector2, delta: float, cfg: Dictionary) -> Vector2:
	return mine.lerp(theirs, 1.0 - exp(-float(cfg.get("pull", 1.6)) * delta))


## How a companion shape comes onto the ice: "skid", "slide", "skim", "watch" (it stays at the edge), or "" (it just
## follows). From the spec's `skate.companion.ways`.
static func way(form: String, cfg: Dictionary) -> String:
	return String((cfg.get("ways", {}) as Dictionary).get(form, ""))


## Where the companion dashes to next, alongside a skater at `pos` going `vel`: a little ahead, off to `side` (+1/-1).
static func dash_spot(pos: Vector2, vel: Vector2, side: float) -> Vector2:
	var d := vel.normalized() if vel.length() > 5.0 else Vector2.RIGHT
	return pos + d * clampf(vel.length() * 0.7, 30.0, 110.0) + d.orthogonal() * 26.0 * side
