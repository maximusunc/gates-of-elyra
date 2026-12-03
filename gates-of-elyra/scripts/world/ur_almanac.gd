class_name UrAlmanac
extends RefCounted
## LIVING IN UNDERROOT's small rules (docs/worlds/underroot.md), as pure logic: no nodes, state in and state out, so the
## world's director (mechanics/worlds/underroot.gd) only draws what these decide.
##
##   * LAMPLIGHT NIGHTS: about one UTC day in `every`, never announced, every small folk's window is lit. The same rule
##     as the `lamplight` daily find's (DayClock.occasional with one kind), so the windows and the server always agree.
##   * TODAY'S DOOR: which small folk is home today (the `small_folk` daily find's rule, through DayClock.pick).
##   * THE GLOW-WORMS in the Lantern Room: how far out they've come (0..1), from how many people sit there. They come
##     out slowly once anyone sits (sooner the more of you there are) and go back in slowly after everyone stands. A hum
##     makes them swell for a moment. Worked out on every screen from who is drawn seated, so nothing is sent.
##   * NEAREST: the nearest few points within reach (the lit windows and cairns the dark is thinned round).

## Whether UTC `day` is a Lamplight night ({ every, salt }).
static func lamplight(day: int, rule: Dictionary) -> bool:
	if rule.is_empty():
		return false
	return DayClock.occasional(day, maxi(1, int(rule.get("every", 7))), 1, int(rule.get("salt", 0))) >= 0


## The door whose folk are home today (an index into the doors), or -1.
static func today_door(day: int, n: int, rule: Dictionary) -> int:
	var live := DayClock.pick(day, n, rule)
	return int(live[0]) if not live.is_empty() else -1


## How far out the glow-worms want to be with `sitters` people sitting in the room.
static func glow_target(sitters: int, cfg: Dictionary) -> float:
	if sitters <= 0:
		return 0.0
	return clampf(float(cfg.get("base", 0.45)) + float(cfg.get("per_sitter", 0.2)) * float(sitters - 1), 0.0, 1.0)


## One step of the glow-worms: `level` eases toward the target, coming out over `rise` seconds (quicker the more people
## sit) and going back in over `fall`.
static func glow_step(level: float, sitters: int, delta: float, cfg: Dictionary) -> float:
	var target := glow_target(sitters, cfg)
	if target > level:
		var rise := float(cfg.get("rise", 14.0)) / (1.0 + 0.5 * float(maxi(0, sitters - 1)))
		return minf(target, level + delta / maxf(0.1, rise))
	return maxf(target, level - delta / maxf(0.1, float(cfg.get("fall", 40.0))))


## A hum in the room: the swell jumps up (it fades back over `swell_fall` seconds, `swell_step`).
static func swell_hum(swell: float, cfg: Dictionary) -> float:
	return minf(1.0, swell + float(cfg.get("swell", 0.6)))


static func swell_step(swell: float, delta: float, cfg: Dictionary) -> float:
	return maxf(0.0, swell - delta / maxf(0.1, float(cfg.get("swell_fall", 4.0))))


## What the eye sees: the level, lifted by a swell (a swell shows a little even before they've come out).
static func shown(level: float, swell: float) -> float:
	if level <= 0.0 and swell <= 0.0:
		return 0.0
	return clampf(level + swell * (0.35 if level > 0.05 else 0.15), 0.0, 1.3)


## The indices of the nearest `count` points to `p` within `within`, nearest first.
static func nearest(points: Array, p: Vector2, within: float, count: int) -> Array:
	var near: Array = []
	for i in points.size():
		var d := (points[i] as Vector2).distance_to(p)
		if d <= within:
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array = []
	for k in mini(count, near.size()):
		out.append(int(near[k][1]))
	return out
