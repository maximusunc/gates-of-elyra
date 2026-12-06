class_name BzKeepers
extends RefCounted
## THE BAZAAR's keepers and their rounds (docs/worlds/bazaar.md, "The keepers and the pedlar"), as pure functions: no
## nodes, no state. A keeper's round is the spec's `bazaar.keepers.keepers[i]`: a home (where they stand at their stall),
## the way they face, and a few beats, each `{ do, at, stay, path, face, pace?, pace_s?, with? }`: at `at` seconds into
## the shared `cycle_s` round they walk `path` (from home) at `speed`, stay `stay` seconds there (pacing between the two
## `pace` points every `pace_s` if it has them: sweeping, beating a rug, measuring the lane), and walk the same way back.
## Where everyone is is therefore a pure function of the server's clock: the same on every screen, nothing sent. On
## market day nobody leaves their stall.


## A path's length (an Array of Vector2, or of [x, y]).
static func length_of(path: Array) -> float:
	var total := 0.0
	for i in range(path.size() - 1):
		total += _v(path[i]).distance_to(_v(path[i + 1]))
	return total


## The point `d` along `path` from its start (clamped to its ends), and the way it's heading there.
static func point_along(path: Array, d: float) -> Array:
	if path.is_empty():
		return [Vector2.ZERO, Vector2.ZERO]
	if path.size() == 1 or d <= 0.0:
		var dir0 := (_v(path[1]) - _v(path[0])).normalized() if path.size() > 1 else Vector2.ZERO
		return [_v(path[0]), dir0]
	var left := d
	for i in range(path.size() - 1):
		var a := _v(path[i])
		var b := _v(path[i + 1])
		var seg := a.distance_to(b)
		if left <= seg or i == path.size() - 2:
			var t := clampf(left / seg, 0.0, 1.0) if seg > 0.0 else 1.0
			return [a.lerp(b, t), (b - a).normalized()]
		left -= seg
	return [_v(path[-1]), Vector2.ZERO]


## How long a beat takes, out, there and back, at `speed` px/s.
static func beat_duration(beat: Dictionary, speed: float) -> float:
	return length_of(beat.get("path", [])) / maxf(speed, 1.0) * 2.0 + float(beat.get("stay", 0.0))


## Where keeper `k` is at `t_s` (the shared clock, in seconds) and what they're doing:
## `{ do: "mind" | the beat's do, beat: index or -1, leg: "home" | "out" | "there" | "back", pos, face, moving,
##    progress: how far along its path (px) }`. `market`: market day, when nobody leaves.
static func state_at(k: Dictionary, t_s: float, cycle_s: float, speed: float, market := false) -> Dictionary:
	var home := _v(k.get("home", [0, 0]))
	var face := _v(k.get("face", [0, 1]))
	var out := { "do": "mind", "beat": -1, "leg": "home", "pos": home, "face": face, "moving": false, "progress": 0.0 }
	if market or cycle_s <= 0.0:
		return out
	var u := fposmod(t_s, cycle_s)
	var beats: Array = k.get("beats", [])
	for i in beats.size():
		var b: Dictionary = beats[i]
		var start := float(b.get("at", 0.0))
		var path: Array = b.get("path", [])
		var length := length_of(path)
		var walk := length / maxf(speed, 1.0)
		var stay := float(b.get("stay", 0.0))
		var e := u - start
		if e < 0.0 or e >= walk * 2.0 + stay:
			continue
		out["do"] = String(b.get("do", ""))
		out["beat"] = i
		if e < walk:
			var p := point_along(path, e * speed)
			out.merge({ "leg": "out", "pos": p[0], "face": p[1], "moving": true, "progress": e * speed }, true)
		elif e < walk + stay:
			out.merge({ "leg": "there", "pos": _v(path[-1]) if not path.is_empty() else home, "face": _v(b.get("face", face)),
				"progress": length }, true)
			var pace: Array = b.get("pace", [])
			if pace.size() == 2:
				var period := maxf(0.2, float(b.get("pace_s", 2.0)))
				# 0..2: there, then back, starting (and, with a stay that's a whole number of turns, ending) in the middle
				var ph := fposmod((e - walk) / period + 0.5, 2.0)
				var t := ph if ph <= 1.0 else 2.0 - ph
				out["pos"] = _v(pace[0]).lerp(_v(pace[1]), t)
				out["moving"] = true
		else:
			var back := length - (e - walk - stay) * speed
			var q := point_along(path, back)
			out.merge({ "leg": "back", "pos": q[0], "face": -(q[1] as Vector2), "moving": true, "progress": maxf(back, 0.0) }, true)
		return out
	return out


## Where a keeper who's been called back is, `elapsed` seconds after setting off from `progress` px along `path`,
## walking home along it: `[pos, heading, home?]`.
static func walk_home(path: Array, progress: float, elapsed: float, speed: float) -> Array:
	var left := progress - elapsed * speed
	if left <= 0.0:
		return [_v(path[0]) if not path.is_empty() else Vector2.ZERO, Vector2.ZERO, true]
	var p := point_along(path, left)
	return [p[0], -(p[1] as Vector2), false]


static func _v(p: Variant) -> Vector2:
	if p is Vector2:
		return p
	if p is Array and (p as Array).size() >= 2:
		return Vector2(float(p[0]), float(p[1]))
	return Vector2.ZERO
