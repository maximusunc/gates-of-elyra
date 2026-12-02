class_name SteamShapes
extends RefCounted
## STEAM-WATCHING (Steamhollow, docs/worlds/steamhollow.md), as pure logic: sat by the Grand Soak a while, the steam
## over the water gathers into a shape now and then (an animal, a fish, a teapot, a bell, the moon), holds it a moment
## and comes apart. This decides WHEN and WHICH; SteamShapeFx (in the world's director) draws them. Only on your own
## screen: nothing is sent.
##
##   * Nothing shows until you have been watching (`watching`: sat on one of the Soak's benches) for `settle` s.
##   * Then one shape, and after that one every `gap` [min, max] s.
##   * The FIRST is your companion's own animal, if it wears one the steam knows (`prefer`), so the steam seems to
##     have noticed it; after that any shape but the last one.
##   * Each has an `offset` from the pool's centre (within `spread`, flatter than wide) so they don't all rise from
##     one spot.
##   * Getting up resets it: sit down again and it starts from the settle.
## Deterministic for a given seed (its own RandomNumberGenerator), so tests can count on it.

var _shapes: Array = []
var _settle := 6.0
var _gap := Vector2(10.0, 20.0)
var _spread := 70.0
var _rng := RandomNumberGenerator.new()
var _sat := 0.0
var _next := -1.0
var _count := 0
var _last := ""


func _init(cfg: Dictionary = {}, seed_value: int = 1) -> void:
	_shapes = (cfg.get("shapes", ["fish", "teapot", "bell", "moon"]) as Array).duplicate()
	_settle = maxf(0.0, float(cfg.get("settle", 6.0)))
	var g: Variant = cfg.get("gap", [10.0, 20.0])
	if g is Array and (g as Array).size() >= 2:
		_gap = Vector2(maxf(0.5, float(g[0])), maxf(float(g[0]), float(g[1])))
	_spread = float(cfg.get("spread", 70.0))
	_rng.seed = seed_value


## Back to the start (you got up).
func reset() -> void:
	_sat = 0.0
	_next = -1.0
	_count = 0
	_last = ""


## How many shapes this sitting has shown.
func shown() -> int:
	return _count


## Seconds watched this sitting.
func watched() -> float:
	return _sat


## Advance by `delta`. `watching`: you're sat on one of the benches. `prefer`: your companion's animal ("" if none).
## Returns the shapes that appear now: [{ shape: String, offset: Vector2, first: bool, own: bool }].
func update(delta: float, watching: bool, prefer: String = "") -> Array:
	if not watching:
		if _sat > 0.0 or _count > 0:
			reset()
		return []
	if _shapes.is_empty():
		return []
	_sat += maxf(0.0, delta)
	if _next < 0.0:
		_next = _settle
	if _sat < _next:
		return []
	var shape := ""
	var own := false
	if _count == 0 and prefer != "" and _shapes.has(prefer):
		shape = prefer
		own = true
	else:
		var pool: Array = _shapes.filter(func(s: String) -> bool: return s != _last)
		if pool.is_empty():
			pool = _shapes
		shape = String(pool[_rng.randi_range(0, pool.size() - 1)])
		own = shape == prefer
	var off := Vector2(_rng.randf_range(-_spread, _spread), _rng.randf_range(-_spread * 0.45, _spread * 0.45))
	var ev := { "shape": shape, "offset": off, "first": _count == 0, "own": own }
	_count += 1
	_last = shape
	_next = _sat + _rng.randf_range(_gap.x, _gap.y)
	return [ev]
