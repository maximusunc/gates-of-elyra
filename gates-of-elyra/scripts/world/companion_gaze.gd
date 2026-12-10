class_name CompanionGaze
extends RefCounted
## A-2, ALWAYS-ON ATTENTION (docs/companion-design.md, "Being alive"): where its eyes go when
## nothing in particular is asking for them. Every second or few it looks at whatever nearby is
## most worth a look (someone walking past, another companion, a creature, a thing), holds it a
## moment, and looks away again. Pure: plain positions in, a point (or nothing) out.
##
## What makes a thing worth a look: what KIND it is, how NEAR, whether it is MOVING, whether it has
## only just turned up, and whether it has been looked at lately (then it is old news for a while).
## A curious companion looks about more often; a tired one, less.
##
## The brain only lets this move the eyes while the companion is following, wandering, idling or
## lying down: a beat that needs its eyes (a lead, an order, a greeting) keeps them.

var _cfg: Dictionary = {}
var _seen: Dictionary = {}     # id -> { pos, speed, bored (seconds of "old news" left), kind }
var _target := ""
var _target_pos := Vector2.ZERO
var _hold := 0.0
var _gap := 1.0
var _startle := false          # set for one tick when a glance begins at something striking


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg
	_gap = _num("first_gap", 1.5)


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func reset() -> void:
	_seen = {}
	_target = ""
	_hold = 0.0
	_gap = _num("first_gap", 1.5)


## A few times a second: what is around. things: [{ id, kind, pos }]; `dt` is the time since the
## last call (to tell what is moving). Things no longer listed are forgotten.
func observe(dt: float, things: Array) -> void:
	var now := {}
	for t in things:
		var id := String(t["id"])
		var pos: Vector2 = t["pos"]
		var e: Dictionary = _seen.get(id, {})
		if e.is_empty():
			e = { "pos": pos, "speed": 0.0, "bored": 0.0, "new": _num("new_time", 2.0), "kind": String(t.get("kind", "thing")) }
		else:
			var sp := pos.distance_to(e["pos"]) / maxf(dt, 0.001)
			e["speed"] = lerpf(float(e["speed"]), sp, 0.6)
			e["pos"] = pos
			e["bored"] = maxf(0.0, float(e["bored"]) - dt)
			e["new"] = maxf(0.0, float(e["new"]) - dt)
		now[id] = e
		if id == _target:
			_target_pos = pos
	_seen = now
	if _target != "" and not _seen.has(_target):
		_target = ""
		_hold = 0.0


## Every frame. `keen` 0..1 is how much it feels like looking about (its curiosity, less when
## tired); the two rolls are pre-rolled dice. Returns the point to look at, or null.
func tick(delta: float, companion_pos: Vector2, keen: float, roll: float, roll_b: float) -> Variant:
	_startle = false
	if _target != "":
		_hold -= delta
		if _hold > 0.0:
			return _target_pos
		(_seen[_target] as Dictionary)["bored"] = _num("bored_time", 12.0)
		_target = ""
		_gap = lerpf(_num("gap_calm", 5.0), _num("gap_keen", 1.2), clampf(keen, 0.0, 1.0)) * lerpf(0.6, 1.4, roll_b)
		return null
	_gap -= delta
	if _gap > 0.0:
		return null
	# Choose. A little noise so the same scene doesn't always draw the same look.
	var kinds: Dictionary = _cfg.get("kinds", {})
	var radius := _num("radius", 260.0)
	var ref_speed := maxf(_num("motion_ref", 90.0), 1.0)
	var best := ""
	var best_v := _num("threshold", 0.22)
	var i := 0
	for id in _seen:
		var e: Dictionary = _seen[id]
		var d := (e["pos"] as Vector2).distance_to(companion_pos)
		if d > radius or d < _num("too_close", 10.0):
			continue
		var v := float(kinds.get(e["kind"], 0.2)) * lerpf(1.0, _num("far_weight", 0.35), d / radius)
		v *= 1.0 + _num("motion_gain", 1.0) * minf(float(e["speed"]) / ref_speed, 1.0)
		if float(e["new"]) > 0.0:
			v *= _num("new_boost", 1.8)
		if float(e["bored"]) > 0.0:
			v *= _num("bored_weight", 0.15)
		# Deterministic jitter from the one roll, different for each candidate.
		v *= lerpf(1.0 - _num("noise", 0.3), 1.0 + _num("noise", 0.3), fposmod(roll * 7.919 + float(i) * 0.6180339, 1.0))
		i += 1
		if v > best_v:
			best_v = v
			best = id
	if best == "":
		_gap = lerpf(_num("gap_calm", 5.0), _num("gap_keen", 1.2), clampf(keen, 0.0, 1.0)) * 0.5
		return null
	_target = best
	_target_pos = (_seen[best] as Dictionary)["pos"]
	_hold = lerpf(_num("dwell_min", 0.7), _num("dwell_max", 2.4), roll_b) * clampf(0.6 + best_v, 0.6, 1.6)
	_startle = best_v >= _num("startle", 0.9)
	return _target_pos


## What it is looking at ("" when nothing of its own choosing).
func target() -> String:
	return _target


## True for the one tick a glance begins at something striking (the brain adds an ear-prick).
func startled() -> bool:
	return _startle
