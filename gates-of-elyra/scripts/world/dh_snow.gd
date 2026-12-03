class_name DhSnow
extends RefCounted
## LIVING IN DRIFTHALLOW's pure rules (docs/worlds/drifthallow.md): state in, state out, no nodes. The world's own
## director (mechanics/worlds/drifthallow.gd) asks these and draws the answers. The idea that runs through them: the
## snow keeps a record of who passed, for a little while, then fills it back in.
##
##   * today_trail: which of last night's creatures left the fresh line today (DayClock, so every screen and the
##     server agree: the server's hook asks Server.DayClock.pick the same question);
##   * clear_ice: whether Glasswater has been swept clear overnight (one day in `every`, never announced);
##   * ice_song: whether the ice is singing at this moment, where, and how far through (a pure function of the shared
##     clock, so everyone hears it at once);
##   * depth / mark_alpha: how far a shape pressed in the snow has filled back in;
##   * play_kind: what each of the companion's shapes does in deep snow;
##   * row: how many fresh angels lie side by side;
##   * look_back: whether you've walked far enough to stop and look back, and the view that frames your line.

## Today's fresh trail among `n` (an index), or -1. `rule` is a DayClock rule ({ mode, per_day, salt }).
static func today_trail(day: int, n: int, rule: Dictionary) -> int:
	if n <= 0:
		return -1
	var picks := DayClock.pick(day, n, rule)
	return int(picks[0]) if not picks.is_empty() else -1


## Whether Glasswater is clear (black) ice today: exactly one day in each block of `every`.
static func clear_ice(day: int, cfg: Dictionary) -> bool:
	return DayClock.occasional(day, maxi(1, int(cfg.get("every", 5))), 1, int(cfg.get("salt", 0))) >= 0


## The ice's song at `unix_ms`: once in each slot of `every_s` seconds, for `dur_s`, at an offset hashed from the slot.
## { on: bool, t: 0..1 through it, crack: which crack (index into `cracks`), slot, start_ms }.
static func ice_song(unix_ms: int, cfg: Dictionary) -> Dictionary:
	var every := maxi(10, int(cfg.get("every_s", 240)))
	var dur := clampf(float(cfg.get("dur_s", 4.5)), 0.5, float(every) - 1.0)
	var slot := DayClock._floor_div(unix_ms, every * 1000)
	var span := maxi(1, every - int(ceil(dur)))
	var h := DayClock.mix(slot, int(cfg.get("salt", 0)))
	var start_ms := slot * every * 1000 + (h % span) * 1000
	var n := maxi(1, (cfg.get("cracks", []) as Array).size())
	var out := { "on": false, "t": 0.0, "crack": (h / span) % n, "slot": slot, "start_ms": start_ms }
	var since := unix_ms - start_ms
	if since >= 0 and since < int(dur * 1000.0):
		out["on"] = true
		out["t"] = float(since) / (dur * 1000.0)
	return out


## How deep a pressed shape still is, `age` s into a life of `life` s: 1 fresh, easing to 0 (filled in).
static func depth(age: float, life: float) -> float:
	if life <= 0.0 or age >= life:
		return 0.0
	var t := clampf(age / life, 0.0, 1.0)
	return (1.0 - t) * (1.0 - t)


## A shape's alpha: it sets quickly (over `set_s`), then fills back in over its life.
static func mark_alpha(age: float, life: float, set_s := 0.4) -> float:
	return depth(age, life) * clampf(age / maxf(0.01, set_s) + 0.3, 0.0, 1.0)


## What a companion shape does in deep snow ("" for none).
static func play_kind(form: String) -> String:
	return { "fox": "dive", "bird": "wings", "rabbit": "hops", "wolf": "roll", "cat": "shake" }.get(form, "")


## The longest run of fresh angels lying side by side: `angels` are [{ pos: Vector2, at: float (s) }], fresh if made
## within `window` s of `now`, side by side if within `gap` px of a neighbour on the same row (|dy| < 20).
static func row(angels: Array, now: float, gap: float, window: float) -> int:
	var xs: Array = []
	for a in angels:
		if now - float(a["at"]) <= window:
			xs.append(a["pos"])
	if xs.is_empty():
		return 0
	xs.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var best := 1
	var run := 1
	for i in range(1, xs.size()):
		var p: Vector2 = xs[i - 1]
		var q: Vector2 = xs[i]
		if q.x - p.x <= gap and absf(q.y - p.y) < 20.0:
			run += 1
		else:
			run = 1
		best = maxi(best, run)
	return best


## Keep a walked line: append `pos` at time `t` if it's `spacing` px from the last point, and drop points older than
## `window` s (and beyond `max_points`). A jump of more than 8 spacings starts the line again. Returns the same array.
static func record(points: Array, pos: Vector2, t: float, spacing: float, window: float, max_points: int) -> Array:
	if not points.is_empty() and (points.back()["pos"] as Vector2).distance_to(pos) > spacing * 8.0:
		points.clear()   # a jump (a portal, a set-down) is not a walk: start the line again
	if points.is_empty() or (points.back()["pos"] as Vector2).distance_to(pos) >= spacing:
		points.append({ "pos": pos, "t": t })
	while not points.is_empty() and (t - float(points[0]["t"]) > window or points.size() > max_points):
		points.remove_at(0)
	return points


## Looking back: from your recent line (`points`, oldest first) and how long you've stood still, whether to look back
## now, and the view that frames the line. { ok, walked, far, center, zoom }. `view` is the screen size in world px.
static func look_back(points: Array, still_s: float, view: Vector2, cfg: Dictionary) -> Dictionary:
	var out := { "ok": false, "walked": 0.0, "far": 0.0, "center": Vector2.ZERO, "zoom": 1.0 }
	if points.size() < 2:
		return out
	var here: Vector2 = points.back()["pos"]
	var walked := 0.0
	var far := 0.0
	var lo := here
	var hi := here
	for i in points.size():
		var p: Vector2 = points[i]["pos"]
		if i > 0:
			walked += (points[i - 1]["pos"] as Vector2).distance_to(p)
		far = maxf(far, p.distance_to(here))
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	out["walked"] = walked
	out["far"] = far
	var m := float(cfg.get("margin", 70.0))
	var size := (hi - lo) + Vector2(m, m) * 2.0
	out["center"] = (lo + hi) * 0.5
	out["zoom"] = clampf(minf(view.x / maxf(1.0, size.x), view.y / maxf(1.0, size.y)), float(cfg.get("min_zoom", 0.55)), 1.0)
	out["ok"] = still_s >= float(cfg.get("still", 3.5)) and walked >= float(cfg.get("min_walk", 800.0)) \
		and far >= float(cfg.get("min_far", 260.0))
	return out
