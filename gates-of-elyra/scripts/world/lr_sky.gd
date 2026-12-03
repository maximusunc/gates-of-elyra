class_name LrSky
extends RefCounted
## LOFTREACH's small rules for living up there (docs/worlds/loftreach.md), as pure functions: numbers in, numbers out,
## no nodes. The world director (mechanics/worlds/loftreach.gd) and the sky's own drawing (SkyAir, SkyLayer) ask these.
##
##   * what the clouds drew today: which island the high clouds draw over, and which picture (DayClock: the same on
##     every screen, and the island is the server's too, since it judges the tuft's claim by the same rule);
##   * whether the bird has the picture in view (the same sum SkyView does for the arrow);
##   * the wind: its way on an ordinary day, and on the one day in six it turns (the lost kite's spot); a vane's
##     heading with a little swing; where a kite flies for that wind and how far it is let out;
##   * a rope bridge giving under the feet on it;
##   * over the drop: where the view drifts, how the cloud sea parts, and where the world far below is drawn.


## Today's picture: { island, shape } (indices; -1 when there are none). `rule` is the find's rule (DayClock.pick).
static func cloud_today(day: int, n_islands: int, rule: Dictionary, n_shapes: int, shape_salt: int) -> Dictionary:
	var isl: Array = DayClock.pick(day, n_islands, rule)
	var shp: Array = DayClock.shuffle(day, n_shapes, 1, shape_salt)
	return { "island": int(isl[0]) if not isl.is_empty() else -1, "shape": int(shp[0]) if not shp.is_empty() else -1 }


## Whether `target` is inside the bird's view: centred on `center`, the viewport `view` divided by the camera's
## `zoom`, shrunk by `margin` on every side.
static func in_view(target: Vector2, center: Vector2, view: Vector2, zoom: float, margin: float) -> bool:
	var size := view / maxf(0.01, zoom)
	return Rect2(center - size * 0.5, size).grow(-margin).has_point(target)


## The "held it in view" clock: it fills while looking, and backs off (never resets hard) while not.
static func see_step(t: float, looking: bool, delta: float) -> float:
	return t + delta if looking else maxf(0.0, t - delta)


## The lost kite's spot today (the turned wind blows toward it), or -1 on an ordinary day.
static func turned_spot(day: int, n_spots: int, rule: Dictionary) -> int:
	var live: Array = DayClock.pick(day, n_spots, rule)
	return int(live[0]) if not live.is_empty() else -1


## Which way the wind points for something standing at `from`: toward `turned_to` on a turned day (a finite point),
## else the ordinary way, `normal`.
static func wind_dir(normal: Vector2, turned_to: Vector2, from: Vector2) -> Vector2:
	if turned_to.is_finite() and turned_to.distance_to(from) > 1.0:
		return (turned_to - from).normalized()
	return normal.normalized() if normal.length() > 0.0 else Vector2.RIGHT


## A vane's heading (radians) for wind `dir` at time `t`: steady, with a small slow swing of about `swing`.
static func vane_angle(dir: Vector2, t: float, phase: float, swing: float) -> float:
	return dir.angle() + (sin(t * 0.9 + phase) + 0.35 * sin(t * 2.3 + phase * 1.7)) * swing


## Ease angle `cur` toward `to` the short way round, `rate` (1/s), framerate-independent.
static func ease_angle(cur: float, to: float, delta: float, rate: float) -> float:
	return cur + wrapf(to - cur, -PI, PI) * (1.0 - exp(-rate * maxf(0.0, delta)))


## Where a kite flies: from `anchor` on a line `length` long, let out `up` (0 on the grass .. 1 all the way), in the
## wind `wind` (a world direction; the sideways part of the flight is foreshortened like the ground), swinging and
## bobbing with time. With the wind due east and fully out it is the old fixed kite (0.6 out, 0.8 up).
static func kite_tip(anchor: Vector2, length: float, wind: Vector2, up: float, t: float, phase: float) -> Vector2:
	var l := length * clampf(up, 0.0, 1.0)
	var tt := t * 0.9 + phase
	var w := wind.normalized() if wind.length() > 0.0 else Vector2.RIGHT
	var flat := Vector2(w.x, w.y * 0.5)
	return anchor + flat * l * (0.60 + 0.06 * sin(tt * 0.7)) + Vector2(0.0, -l * (0.80 + 0.05 * sin(tt * 0.9 + 1.0)))


## Where along a bridge from `a` to `b` the point `p` stands (0 .. length), or -1 when it is not on it (further than
## `half_w` from its line, or past an end).
static func along(p: Vector2, a: Vector2, b: Vector2, half_w: float) -> float:
	var ab := b - a
	var ln := ab.length()
	if ln < 1.0:
		return -1.0
	var u := ab / ln
	var s := (p - a).dot(u)
	if s < 0.0 or s > ln:
		return -1.0
	if absf((p - a).dot(u.orthogonal())) > half_w:
		return -1.0
	return s


## How far the deck dips (px, downward) at `s` along a bridge `length` long, with walkers at `feet` (distances along
## it). Each foot pulls a soft dip round itself, deeper toward the middle of the span; the ends stay at their posts.
static func bridge_dip(s: float, length: float, feet: PackedFloat32Array, depth: float, sigma: float) -> float:
	if feet.is_empty() or length <= 1.0:
		return 0.0
	var d := 0.0
	var sg := maxf(1.0, sigma)
	for w in feet:
		var mid := 0.35 + 0.65 * sin(PI * clampf(w / length, 0.0, 1.0))
		d += depth * exp(-pow((s - w) / sg, 2.0)) * mid
	var pin := pow(sin(PI * clampf(s / length, 0.0, 1.0)), 0.6)
	return minf(d, depth * 1.6) * pin


## Over the drop: the view at level `k` (0 .. 1) for a hammock at `at`, drifting `look` px out over the edge and
## easing the camera's zoom from 1 to `zoom`. { center, zoom }.
static func drop_view(at: Vector2, look: Vector2, zoom: float, k: float) -> Dictionary:
	var e := smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0))
	return { "center": at + look * e, "zoom": lerpf(1.0, zoom, e) }


## How much of a cloud of the sea still shows at distance `d` from the gap (alpha factor): the gap is `radius` across,
## soft at its rim, as open as `amount` (0 closed .. 1 open).
static func part_alpha(d: float, radius: float, amount: float) -> float:
	var r := maxf(1.0, radius)
	return 1.0 - clampf(amount, 0.0, 1.0) * (1.0 - smoothstep(r * 0.45, r, d))


## Where the world far below is drawn for a view centred on `view_center`: it was laid at `anchor` (the view at its
## fullest) and slides only `parallax` as much as the ground does, so it reads as very far down.
static func below_center(anchor: Vector2, view_center: Vector2, parallax: float) -> Vector2:
	return anchor + (view_center - anchor) * (1.0 - clampf(parallax, 0.0, 1.0))
