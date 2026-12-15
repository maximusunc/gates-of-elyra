class_name Expectations
extends RefCounted
## PREDICTION AS ONE ENGINE (M-2 in docs/companion-design.md, "One mind"). The companion always
## expects something of YOU, and the gap between what it expected and what you did is SURPRISE, one
## signal the rest of its mind uses. Pure logic: numbers in, numbers out, no nodes.
##
## It predicts the player only, never the world (the always-competent rule). Each question is a KEY
## holding a running average of something you do, how much that varies, and how often it has seen it:
##   "stay:<world>:<place>"   how long you stay at a place (seconds); "stay:kind:<kind>" for any such
##   "pause"                  how long you stand when you stop in the open (seconds)
##   "visit:<world>"          how long you stay in a world (seconds)
##   "come:<what>"            whether you come when it asks or leads (1 or 0, so the average is a chance)
##
## `expect(key)` is { value, spread, confidence }. `surprise(key, x)` is 0..1: how far x is from what
## it expected, in units of how much you usually vary, scaled by how sure it was. Nothing is
## surprising until it has seen enough to expect anything.

var _cfg: Dictionary = {}
var _keys: Dictionary = {}   # key -> [mean, spread, n, last_used]
var _clock := 0


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


func enabled() -> bool:
	return bool(_cfg.get("enabled", false))


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## You did it again: `x` is what was seen this time.
func note(key: String, x: float) -> void:
	if not enabled() or key == "":
		return
	_clock += 1
	if not _keys.has(key):
		_keys[key] = [x, 0.0, 1.0, _clock]
		_trim()
		return
	var e: Array = _keys[key]
	var n := minf(float(e[2]) + 1.0, _num("memory", 12.0))
	var gap := absf(x - float(e[0]))
	e[0] = float(e[0]) + (x - float(e[0])) / n
	e[1] = float(e[1]) + (gap - float(e[1])) / n
	e[2] = n
	e[3] = _clock


## What it expects: { value, spread, confidence (0..1) }. Confidence is 0 for a key it has never seen.
func expect(key: String) -> Dictionary:
	if not enabled() or not _keys.has(key):
		return { "value": 0.0, "spread": 0.0, "confidence": 0.0 }
	var e: Array = _keys[key]
	var n := float(e[2])
	var mean := float(e[0])
	# Sure when it has seen it often AND you do it much the same each time.
	var steady := 1.0 - clampf(float(e[1]) / maxf(absf(mean), 0.001), 0.0, 1.0) * _num("spread_doubt", 0.6)
	return { "value": mean, "spread": float(e[1]), "confidence": clampf((n - 1.0) / (n - 1.0 + _num("sure_at", 3.0)), 0.0, 1.0) * steady }


## The first of `keys` it is at all sure about (so a particular place can fall back to its kind).
func expect_any(keys: Array) -> Dictionary:
	var best := { "value": 0.0, "spread": 0.0, "confidence": 0.0 }
	for k in keys:
		var e := expect(String(k))
		if float(e["confidence"]) >= _num("min_confidence", 0.3):
			return e
		if float(e["confidence"]) > float(best["confidence"]):
			best = e
	return best


## How surprising `x` would be, 0..1. Call it BEFORE note().
func surprise(key: String, x: float) -> float:
	return surprise_of(expect(key), x)


func surprise_of(e: Dictionary, x: float) -> float:
	var conf := float(e["confidence"])
	if conf <= 0.0:
		return 0.0
	var mean := float(e["value"])
	# What counts as "about the usual": how much you vary, and never less than a share of the usual.
	var usual := maxf(float(e["spread"]), maxf(absf(mean) * _num("slack", 0.25), _num("slack_min", 0.05)))
	var off := absf(x - mean) / usual
	return conf * clampf((off - 1.0) / maxf(_num("full_at", 3.0) - 1.0, 0.01), 0.0, 1.0)


## For a yes/no key: how surprising a yes (x = 1) or a no (x = 0) is, 0..1.
func surprise_chance(key: String, x: float) -> float:
	var e := expect(key)
	var n := float(_keys[key][2]) if _keys.has(key) else 0.0
	var sure := clampf((n - 1.0) / (n - 1.0 + _num("sure_at", 3.0)), 0.0, 1.0)
	return sure * absf(x - clampf(float(e["value"]), 0.0, 1.0)) if n > 0.0 else 0.0


## The chance it gives a yes on a yes/no key, pulled toward `prior` while it has seen little.
func chance(key: String, prior: float = 0.5) -> float:
	if not enabled() or not _keys.has(key):
		return prior
	var e: Array = _keys[key]
	var n := float(e[2])
	var sure := clampf(n / (n + _num("sure_at", 3.0)), 0.0, 1.0)
	return lerpf(prior, clampf(float(e[0]), 0.0, 1.0), sure)


func _trim() -> void:
	var most := int(_num("max_keys", 80.0))
	while _keys.size() > most:
		var old := ""
		for k in _keys:
			if old == "" or int(_keys[k][3]) < int(_keys[old][3]):
				old = k
		_keys.erase(old)


func size() -> int:
	return _keys.size()


func to_dict() -> Dictionary:
	var out := {}
	for k in _keys:
		var e: Array = _keys[k]
		out[k] = [snappedf(float(e[0]), 0.01), snappedf(float(e[1]), 0.01), float(e[2])]
	return out


func load(data: Variant) -> void:
	_keys = {}
	_clock = 0
	if not (data is Dictionary):
		return
	for k in data:
		var e: Variant = data[k]
		if not (e is Array) or (e as Array).size() < 3 or _keys.size() >= int(_num("max_keys", 80.0)):
			continue
		var ok := true
		for i in 3:
			if not (e[i] is float or e[i] is int):
				ok = false
		if not ok:
			continue
		_clock += 1
		_keys[String(k)] = [float(e[0]), maxf(float(e[1]), 0.0), clampf(float(e[2]), 1.0, _num("memory", 12.0)), _clock]
