class_name StillLake
extends RefCounted
## STILLGLASS's small pure rules for LIVING BY THE LAKE (docs/worlds/stillglass.md): state in, state out, no nodes,
## so they are tested (tests/test_still_lake.gd) and, where the server must agree, held to the same vectors as their
## Elixir twin (Server.Worlds.Stillglass, server/test/stillglass_living_test.exs).
##
##   * THE REFLECTED BOAT: where the boat that is only ever in the water is, a pure function of the shared clock. It
##     lies moored below the west post, rows itself across, lies moored below the east post, rows back. The server
##     uses the same rule to decide whether the boat is in when somebody takes its lily (boat_state).
##   * A SKIPPED STONE's flight: its hops across the water, shrinking, and on an odd skip a few more that only its
##     reflection makes, evenly spaced, "a little too neat" (skip_path, skip_at). The server decides how many hops
##     and whether it is odd; this only lays them out, the same on every screen.
##   * THE LAKE HUMS BACK when two or more people hum at the steps within a few seconds of each other (chorus).
##   * A KEPT NIGHT: about one UTC day in `every`, never announced, the lake keeps last night's stars (kept_night).
##   * THE LOOKING STONE's view, drifting out over the water as the lake's night comes down (look_view).


# ------------------------------------------------------------------------------------------------- the boat
## The boat at unix time `unix_ms` for a `boat` block { moor_s, cross_s, offset_s }. Returns { moored: 0 | 1 | -1,
## from, to (post indices while crossing, else both the post), t (0..1 along the crossing, 0 while moored) }.
static func boat_state(unix_ms: int, cfg: Dictionary) -> Dictionary:
	var moor := maxi(1, int(cfg.get("moor_s", 150))) * 1000
	var cross := maxi(1, int(cfg.get("cross_s", 110))) * 1000
	var period := 2 * (moor + cross)
	var ph := posmod(unix_ms + int(cfg.get("offset_s", 0)) * 1000, period)
	if ph < moor:
		return { "moored": 0, "from": 0, "to": 0, "t": 0.0 }
	ph -= moor
	if ph < cross:
		return { "moored": -1, "from": 0, "to": 1, "t": float(ph) / float(cross) }
	ph -= cross
	if ph < moor:
		return { "moored": 1, "from": 1, "to": 1, "t": 0.0 }
	ph -= moor
	return { "moored": -1, "from": 1, "to": 0, "t": float(ph) / float(cross) }


## Where along `route` (points, west mooring first, east mooring last) the boat is for a boat_state, and which way it
## faces: { pos, face (+1 east, -1 west), moving }. It eases away from one mooring and in to the other.
static func boat_pos(route: Array, state: Dictionary) -> Dictionary:
	if route.is_empty():
		return { "pos": Vector2.ZERO, "face": 1.0, "moving": false }
	var first: Vector2 = route[0]
	var last: Vector2 = route[route.size() - 1]
	var moored := int(state.get("moored", 0))
	if moored == 0:
		return { "pos": first, "face": -1.0, "moving": false }
	if moored == 1:
		return { "pos": last, "face": 1.0, "moving": false }
	var t := clampf(float(state.get("t", 0.0)), 0.0, 1.0)
	var e := t * t * (3.0 - 2.0 * t)     # eased off and in
	var east := int(state.get("to", 1)) == 1
	var k := e if east else 1.0 - e
	return { "pos": along(route, k), "face": 1.0 if east else -1.0, "moving": true }


## The point a fraction `k` (0..1) of the way along a polyline, by length.
static func along(route: Array, k: float) -> Vector2:
	if route.size() == 1:
		return route[0]
	var total := 0.0
	for i in range(route.size() - 1):
		total += (route[i] as Vector2).distance_to(route[i + 1])
	var want := clampf(k, 0.0, 1.0) * total
	for i in range(route.size() - 1):
		var a: Vector2 = route[i]
		var b: Vector2 = route[i + 1]
		var seg := a.distance_to(b)
		if want <= seg or i == route.size() - 2:
			return a.lerp(b, 0.0 if seg <= 0.0 else clampf(want / seg, 0.0, 1.0))
		want -= seg
	return route[route.size() - 1]


# ------------------------------------------------------------------------------------------ a skipped stone
## The flight of a stone skipped from `origin` along `dir` (a unit vector across the water): `hops` real hops, each
## shorter than the last, then, when `odd`, `flight.odd_hops` more that only its reflection makes, all the same length.
## Returns the arcs: [{ a, b (ground points), t0, t1 (s), h (peak height), lift (height at a), ghost }].
static func skip_path(origin: Vector2, dir: Vector2, hops: int, odd: bool, flight: Dictionary) -> Array:
	var d := dir.normalized() if dir.length() > 0.0 else Vector2.DOWN
	var first := float(flight.get("first", 70.0))
	var shrink := clampf(float(flight.get("shrink", 0.78)), 0.3, 0.98)
	var ratio := float(flight.get("height", 0.32))
	var speed := maxf(20.0, float(flight.get("speed", 230.0)))
	var lift := float(flight.get("lift", 14.0))
	var out: Array = []
	var at := origin
	var t := 0.0
	var step := first
	for i in maxi(1, hops):
		var b := at + d * step
		var dt := step / speed
		out.append({ "a": at, "b": b, "t0": t, "t1": t + dt, "h": step * ratio, "lift": lift if i == 0 else 0.0, "ghost": false })
		at = b
		t += dt
		step *= shrink
	if odd:
		var even := float(flight.get("odd_step", 40.0))
		for i in maxi(0, int(flight.get("odd_hops", 3))):
			var b := at + d * even
			var dt := even / speed * 1.25
			out.append({ "a": at, "b": b, "t0": t, "t1": t + dt, "h": even * ratio, "lift": 0.0, "ghost": true })
			at = b
			t += dt
	return out


## The stone at `t` seconds into its flight: { on (still flying), pos (the ground point under it), height, ghost (only
## the reflection is flying now), seg (which arc) }. Past the end, { on: false } with pos at the last touch.
static func skip_at(path: Array, t: float) -> Dictionary:
	if path.is_empty():
		return { "on": false, "pos": Vector2.ZERO, "height": 0.0, "ghost": false, "seg": -1 }
	for i in path.size():
		var s: Dictionary = path[i]
		if t < float(s["t1"]):
			var u := clampf((t - float(s["t0"])) / maxf(0.001, float(s["t1"]) - float(s["t0"])), 0.0, 1.0)
			var h := float(s["lift"]) * (1.0 - u) + 4.0 * float(s["h"]) * u * (1.0 - u)
			return { "on": true, "pos": (s["a"] as Vector2).lerp(s["b"], u), "height": h, "ghost": bool(s["ghost"]), "seg": i }
	var last: Dictionary = path[path.size() - 1]
	return { "on": false, "pos": last["b"], "height": 0.0, "ghost": bool(last["ghost"]), "seg": path.size() }


## How long a flight lasts (s).
static func skip_length(path: Array) -> float:
	return 0.0 if path.is_empty() else float((path[path.size() - 1] as Dictionary)["t1"])


# ------------------------------------------------------------------------------------ the lake hums back
## How many different people hummed at the steps in the last `window` seconds (`hums`: [{ by, t }]).
static func chorus_voices(hums: Array, now: float, window: float) -> int:
	var seen := {}
	for h in hums:
		if now - float(h["t"]) <= window and now >= float(h["t"]):
			seen[String(h["by"])] = true
	return seen.size()


## Whether the lake hums back now: at least `need` voices together, and not within `cooldown` s of its last answer.
static func chorus(hums: Array, now: float, window: float, last_answer: float, cooldown: float, need := 2) -> bool:
	if now - last_answer < cooldown:
		return false
	return chorus_voices(hums, now, window) >= need


## The hums still worth keeping (inside the window).
static func prune_hums(hums: Array, now: float, window: float) -> Array:
	return hums.filter(func(h: Dictionary) -> bool: return now - float(h["t"]) <= window)


# -------------------------------------------------------------------------------------------- kept nights
## Whether UTC day `day` is a kept night (the lake keeps last night's stars all day): one day in each block of
## `every`, from DayClock, never announced.
static func kept_night(day: int, cfg: Dictionary) -> bool:
	var every := int(cfg.get("every", 5))
	if every < 2:
		return false
	return DayClock.occasional(day, every, 1, int(cfg.get("salt", 0))) >= 0


# ----------------------------------------------------------------------------------- the looking stone's view
## The camera while the lake's night comes down at the looking stone: from where you sit (`from`), drifted by `look`
## and zoomed toward `zoom`, as far as `k` (0..1). { center, zoom }.
static func look_view(from: Vector2, look: Vector2, zoom: float, k: float) -> Dictionary:
	var e := clampf(k, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	return { "center": from + look * e, "zoom": lerpf(1.0, zoom, e) }


## Ease a view amount toward 1 (on) or 0 (off) at `rate` per second.
static func ease_toward(v: float, on: bool, delta: float, rate: float) -> float:
	return clampf(v + (delta * rate if on else -delta * rate), 0.0, 1.0)
