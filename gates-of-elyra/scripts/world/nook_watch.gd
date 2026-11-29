class_name NookWatch
extends RefCounted
## YOUR NOOK: WATCHING THE NIGHT (Dozewood, "Nook cottages, as built"): the pure half. Lying in your own cottage's
## hammock, you look UP: the view goes first person, from your eyes, tilting up from the treetops to nearly straight
## overhead, a starry sky with the trees leaning in round its edges as dark shapes. Stop (or get up) and it eases back.
##
## This keeps how far the look has gone (0 the ordinary view .. 1 looking up; eased in over `ease_in` s, back over
## `ease_out` s) and says what follows from it: the camera (`camera`: a ViewProjection with the eye at `eye` units over
## where you lie, tilted up by a pitch eased from `pitch_from` to `pitch_to` degrees, a fixed lens), how much of the sky
## covers the ordinary view (`sky_alpha`), and where each nearby tree's trunk and crown land on the screen
## (`pick_trees`, `silhouette`). The spec's `hangout.nooks.activities.watch` tunes it. No node references.

var ease_in := 2.2
var ease_out := 1.6
var eye := 11.0             # the eye's height, lying in the hammock (world units, like the trees' heights)
var pitch_from := -24.0     # deg: the look starts glancing up at the treetops...
var pitch_to := -84.0       # ...and settles nearly straight up
var lens := 150.0           # the focal length (screen px per unit at unit depth)
var reach := 260.0          # trees this near are drawn round the edges
var max_trees := 28
var sky_from := 0.55        # the sky has covered the ordinary view by this far into the look
var glance_every := 6.0     # s between your companion's looks up

var _t := 0.0               # 0..1, linear

const TRUNK_NEAR := 6.0     # a trunk is drawn from where it is this deep in front of the eye


static func from_spec(cfg: Dictionary) -> NookWatch:
	var w := NookWatch.new()
	w.ease_in = maxf(0.1, float(cfg.get("ease_in", w.ease_in)))
	w.ease_out = maxf(0.1, float(cfg.get("ease_out", w.ease_out)))
	w.eye = maxf(1.0, float(cfg.get("eye", w.eye)))
	w.pitch_from = clampf(float(cfg.get("pitch_from", w.pitch_from)), -89.0, 0.0)
	w.pitch_to = clampf(float(cfg.get("pitch_to", w.pitch_to)), -89.5, 0.0)
	w.lens = maxf(10.0, float(cfg.get("lens", w.lens)))
	w.reach = maxf(10.0, float(cfg.get("reach", w.reach)))
	w.max_trees = clampi(int(cfg.get("max_trees", w.max_trees)), 0, 64)
	w.sky_from = clampf(float(cfg.get("sky_from", w.sky_from)), 0.05, 1.0)
	w.glance_every = maxf(1.0, float(cfg.get("glance_every", w.glance_every)))
	return w


## Move on `delta` s, `watching` or not: how far the look has gone now (eased, 0..1).
func step(watching: bool, delta: float) -> float:
	if watching:
		_t = minf(1.0, _t + delta / ease_in)
	else:
		_t = maxf(0.0, _t - delta / ease_out)
	return level()


## How far the look has gone (eased, 0..1).
func level() -> float:
	return _t * _t * (3.0 - 2.0 * _t)


## Whether the view is anywhere but the ordinary one.
func active() -> bool:
	return _t > 0.0


## Whether it is all the way up (the ordinary view is wholly covered: nothing under it needs drawing).
func full() -> bool:
	return sky_alpha() >= 1.0


## How much of the night sky covers the ordinary view (0..1): it has all come in by `sky_from` of the way.
func sky_alpha() -> float:
	var x := clampf(level() / sky_from, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## The tilt now (degrees, negative is up).
func pitch_deg() -> float:
	return lerpf(pitch_from, pitch_to, level())


## The camera now: the eye `eye` units over `at` (where you lie), facing `yaw` (0 north), tilted up, a fixed lens,
## the view centred.
func camera(at: Vector2, yaw: float) -> ViewProjection:
	var v := ViewProjection.new().configure({ "height": eye, "back": 0.0, "pitch_deg": pitch_deg(), "shift": 0.0 })
	v.focal_override = lens
	v.yaw = yaw
	v.center = at
	return v


## The trees to draw round the edges: those of `trees` ([{ at: Vector2, ... }]) within `reach` of `at`, nearest first,
## at most `max_trees`.
func pick_trees(at: Vector2, trees: Array) -> Array:
	var near: Array = []
	for t in trees:
		if t is Dictionary and (t as Dictionary).get("at") is Vector2 and at.distance_to(t["at"]) <= reach:
			near.append(t)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_squared_to(a["at"]) < at.distance_squared_to(b["at"]))
	return near.slice(0, max_trees)


## Where tree `t` ({ at: Vector2, h: its crown's middle, r: the crown's radius, w: the trunk's width }, world units)
## lands seen through `proj`: { from, to (its trunk on the screen, from where it comes into view up to the crown),
## w_from, w_to (the trunk's width at each end), crown: Vector2, r: float (the crown's middle and radius) }, or {} if it
## is out of sight (its crown behind the eye).
static func silhouette(proj: ViewProjection, t: Dictionary) -> Dictionary:
	var at: Vector2 = t["at"]
	var h := float(t.get("h", 60.0))
	var r := float(t.get("r", 20.0))
	var c := proj.project3(at, h)
	if c.z <= 0.0:
		return {}
	# the trunk comes into view where it is TRUNK_NEAR deep: z(u) = a cos(p) - (u - eye) sin(p)
	var foot := proj.center - proj.forward() * proj.back
	var a := (at - foot).dot(proj.forward())
	var sp := sin(proj.pitch)
	var top := h - r * 0.5
	var u0 := 0.0
	if absf(sp) > 1e-4:
		u0 = proj.height + (a * cos(proj.pitch) - TRUNK_NEAR) / sp
	u0 = clampf(maxf(u0, 0.0), 0.0, top)
	var b0 := proj.project3(at, u0)
	var b1 := proj.project3(at, top)
	if b0.z <= 0.0 or b1.z <= 0.0:
		b0 = b1
	var w := float(t.get("w", 8.0))
	return {
		"from": Vector2(b0.x, b0.y), "to": Vector2(b1.x, b1.y), "w_from": w * b0.z, "w_to": w * b1.z,
		"crown": Vector2(c.x, c.y), "r": r * c.z,
	}


## Put it straight back (the world is being left).
func reset() -> void:
	_t = 0.0
