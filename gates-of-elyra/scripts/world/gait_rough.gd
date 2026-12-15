class_name GaitRough
extends RefCounted
## A-5, ROUGHER MOVEMENT (docs/companion-design.md, "Being alive"): how the body gets to where the
## mind wants, made a little less like a machine. Pure: where it is and where it is going in, the
## velocity it should want this frame out. It never changes WHERE it ends up.
##
##   PACE     its speed drifts a few percent up and down over a couple of seconds.
##   SWAY     its line bends a few degrees either way, so a walk is a shallow curve; the bend
##            fades out near the destination, so it always arrives.
##   TURNING  it swings round over a moment instead of pivoting on the spot.
##   EASING   it slows over the last few steps instead of stopping dead.
##   A BEAT   when it sets off after standing, it starts a fraction of a second late (longer when
##            tired), as if it had to notice first.
##
## Only for its own, unhurried behaviours (the list in the config). An order, a lead, or a route
## round a wall is walked exactly as before.

var _cfg: Dictionary = {}
var _t := 0.0
var _p: Array = [0.0, 0.0, 0.0, 0.0]
var _rng := RandomNumberGenerator.new()
var _still := 10.0       # seconds it has not been asked to move
var _lag := 0.0


func _init(cfg: Dictionary = {}, seed_value: int = 0) -> void:
	_cfg = cfg
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	for i in 4:
		_p[i] = _rng.randf_range(0.0, TAU)
	_t = _rng.randf_range(0.0, 100.0)


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _noise(period: float, a: int) -> float:
	var w := TAU / maxf(period, 0.1)
	return 0.6 * sin(w * _t + float(_p[a])) + 0.4 * sin(w * 1.618 * _t + float(_p[a + 1]))


## The velocity to want this frame. facts: { behavior, routing (a route round a wall is being
## walked), energy (0..1), walk_speed }.
func desired(delta: float, pos: Vector2, target: Vector2, speed: float, velocity: Vector2, facts: Dictionary) -> Vector2:
	_t += delta
	var to := target - pos
	var dist := to.length()
	if speed <= 0.0 or dist <= 2.0:
		_still += delta
		_lag = 0.0
		return Vector2.ZERO
	var dir := to / dist
	var behavior := String(facts.get("behavior", ""))
	var plain := bool(facts.get("routing", false)) or not (_cfg.get("behaviors", []) as Array).has(behavior)
	# A BEAT before setting off.
	if _still >= _num("lag_rest", 0.6) and not plain and (_cfg.get("lag_behaviors", []) as Array).has(behavior):
		_lag = lerpf(_num("lag_min", 0.08), _num("lag_max", 0.3), _rng.randf()) \
			* lerpf(_num("lag_tired", 1.8), 1.0, clampf(float(facts.get("energy", 1.0)), 0.0, 1.0))
	_still = 0.0
	if _lag > 0.0:
		_lag -= delta
		return Vector2.ZERO
	if plain:
		return dir * speed

	var running := speed > float(facts.get("walk_speed", 64.0)) * 1.3
	# PACE.
	# M-1: a glad, stirred-up companion walks looser; a low one, flatter.
	var loose := float(facts.get("loose", 1.0))
	var v := speed * (1.0 + _num("pace_amp", 0.09) * loose * (_num("pace_run", 0.4) if running else 1.0) * _noise(_num("pace_period", 2.6), 0))
	# EASING into a stop.
	var ease_dist := _num("ease_distance", 36.0)
	if dist < ease_dist:
		v *= lerpf(_num("ease_min", 0.45), 1.0, dist / ease_dist)
	# SWAY and TURNING, both gone by the time it is close.
	var straighten := maxf(_num("straighten", 60.0), 1.0)
	var free := clampf((dist - straighten) / straighten, 0.0, 1.0)
	if free > 0.0:
		dir = dir.rotated(_num("sway", 0.2) * loose * _noise(_num("sway_period", 3.4), 2) * free)
		if velocity.length() > _num("turn_min_speed", 12.0):
			var heading := velocity.normalized()
			var ang := heading.angle_to(dir)
			var max_turn := _num("turn_rate", 5.0) * delta / free
			if absf(ang) > max_turn:
				dir = heading.rotated(signf(ang) * max_turn)
	return dir * v
