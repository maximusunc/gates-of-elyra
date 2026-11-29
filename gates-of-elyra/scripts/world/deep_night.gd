class_name DeepNight
extends RefCounted
## DEEP NIGHT (Dozewood, issue #189): how far YOUR sky has gone to night, 0 (the wood's ordinary dusk) .. 1 (deep
## blue night). Only ever on your own screen: nothing about it is sent, and friends just see you lying in a hammock.
##
##   * Lie in a hammock for `lie_for` s and the night comes down over `fade_in` s.
##   * Get up (or walk off) and it HOLDS for `linger` s, time to walk to a moon-flower, then eases back to dusk over
##     `fade_out` s. Lying down again in the meantime brings it straight back.
##
## The moon-flowers show only while it's night enough (`flower_alpha`). Feed it `step(lying, delta)` each frame;
## the level it returns is already eased (smoothstep) for drawing. No node references.

var lie_for := 4.0
var fade_in := 6.0
var linger := 90.0
var fade_out := 20.0

var _lying_t := 0.0
var _raw := 0.0      # linear 0..1
var _hold := 0.0     # s of night still held after getting up


static func from_spec(cfg: Dictionary) -> DeepNight:
	var d := DeepNight.new()
	d.lie_for = maxf(0.0, float(cfg.get("lie_seconds", d.lie_for)))
	d.fade_in = maxf(0.05, float(cfg.get("fade_in", d.fade_in)))
	d.linger = maxf(0.0, float(cfg.get("linger", d.linger)))
	d.fade_out = maxf(0.05, float(cfg.get("fade_out", d.fade_out)))
	return d


## Advance by `delta` s, lying in a hammock or not. Returns the eased level.
func step(lying: bool, delta: float) -> float:
	if lying:
		_lying_t += delta
		if _lying_t >= lie_for or _raw > 0.0:
			_raw = minf(1.0, _raw + delta / fade_in)
			_hold = linger
	else:
		_lying_t = 0.0
		if _raw > 0.0 and _hold > 0.0:
			_hold = maxf(0.0, _hold - delta)
			_raw = minf(1.0, _raw + delta / fade_in)   # a night that had begun finishes coming down
		elif _raw > 0.0:
			_raw = maxf(0.0, _raw - delta / fade_out)
	return level()


## How deep the night is now, eased (0 dusk .. 1 night).
func level() -> float:
	return smoothstep(0.0, 1.0, _raw)


## Whether it's night at all (the sky has begun to turn).
func is_night() -> bool:
	return _raw > 0.0


## How strongly the moon-flowers show (0 hidden .. 1 fully open): they open late in the coming night and close early
## in the going.
func flower_alpha() -> float:
	return smoothstep(0.45, 0.9, _raw)


## Seconds of night still held once you get up (the full `linger` while lying; 0 once it has begun to fade).
func held() -> float:
	return _hold


## Back to dusk at once (a new world, or a test).
func reset() -> void:
	_lying_t = 0.0
	_raw = 0.0
	_hold = 0.0
