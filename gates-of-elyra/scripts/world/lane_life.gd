class_name LaneLife
extends RefCounted
## THE BAZAAR'S LANE, the parts that turn with the shared clock (docs/bazaar-revamp-design.md), as pure functions: how far the
## day has gone toward evening, what light someone stands in, and where everybody walking about is. No nodes, no state, and
## nothing sent: everyone sees the same.


## How far toward evening it is, 0 (day) to 1 (evening), at `ms` on the server's clock. `cfg`: `day_s` and `evening_s`, how long
## each holds, and `turn_s`, how long it takes to go from one to the other.
static func evening(ms: int, cfg: Dictionary) -> float:
	var day := float(cfg.get("day_s", 240.0))
	var turn := maxf(float(cfg.get("turn_s", 120.0)), 0.001)
	var eve := float(cfg.get("evening_s", 240.0))
	var u := fposmod(ms / 1000.0, day + eve + 2.0 * turn)
	if u < day:
		return 0.0
	if u < day + turn:
		return smoothstep(0.0, 1.0, (u - day) / turn)
	if u < day + turn + eve:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (u - day - turn - eve) / turn)


## The gold of the hour between, over everything.
static func gold(t: float) -> Color:
	return Color.WHITE.lerp(Color(1.07, 0.90, 0.70), 4.0 * t * (1.0 - t) * 0.6)


## What someone is lit by, standing where there's `sun` and `lamp` (0 to 1): a colour to multiply them by. The same steps as
## the scenery's (assets/line_light.gdshader), but eased, so nobody flickers walking over an edge.
static func on_someone(sun: float, lamp: float, t: float) -> Color:
	var day := Color(0.78, 0.73, 0.88).lerp(Color.WHITE, sun)
	var dark := Color(0.50, 0.50, 0.76)
	var mid := Color(0.84, 0.70, 0.74)
	var lit := Color(1.06, 0.96, 0.80)
	var g := lamp * lamp * 0.8
	var eve := dark.lerp(mid, smoothstep(0.02, 0.10, g)).lerp(lit, smoothstep(0.18, 0.42, g))
	var c := day.lerp(eve, t) * gold(t)
	c.a = 1.0
	return c


## Where someone on `route` is at `ms`. A route is a round: `stops`, each `[x, y, pause_s, look_x, look_y]` (the last three may be
## left out), walked at `speed` px a second and closed back to the first. Gives `pos`, `face`, `moving`, and `gone`, how far
## they've walked (for their legs).
static func walker_at(route: Dictionary, ms: int) -> Dictionary:
	var stops: Array = route.get("stops", [])
	if stops.is_empty():
		return { "pos": Vector2.ZERO, "face": Vector2.DOWN, "moving": false, "gone": 0.0 }
	var speed := maxf(float(route.get("speed", 24.0)), 1.0)
	var round_s := 0.0
	for i in stops.size():
		round_s += _pause(stops[i]) + _at(stops[i]).distance_to(_at(stops[(i + 1) % stops.size()])) / speed
	var u := fposmod(ms / 1000.0 + float(route.get("offset", 0.0)), maxf(round_s, 0.001))
	var gone := 0.0
	for i in stops.size():
		var a := _at(stops[i])
		var b := _at(stops[(i + 1) % stops.size()])
		if u < _pause(stops[i]) or stops.size() == 1:
			return { "pos": a, "face": _look(stops[i]), "moving": false, "gone": gone }
		u -= _pause(stops[i])
		var length := a.distance_to(b)
		if u * speed < length:
			return { "pos": a.move_toward(b, u * speed), "face": (b - a).normalized(), "moving": true, "gone": gone + u * speed }
		u -= length / speed
		gone += length
	return { "pos": _at(stops[0]), "face": _look(stops[0]), "moving": false, "gone": gone }


static func _at(s: Array) -> Vector2:
	return Vector2(float(s[0]), float(s[1]))


static func _pause(s: Array) -> float:
	return float(s[2]) if s.size() > 2 else 0.0


static func _look(s: Array) -> Vector2:
	return Vector2(float(s[3]), float(s[4])) if s.size() > 4 else Vector2.DOWN


## Which row of a crowd sheet shows someone facing `d` (0 toward us, 1 to the right, 2 away), and whether it's mirrored.
static func row_of(d: Vector2) -> Array:
	if absf(d.x) >= absf(d.y):
		return [1, d.x < 0.0]
	return [2 if d.y < 0.0 else 0, false]
