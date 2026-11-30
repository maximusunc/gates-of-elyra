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

var ease_in := 3.0
var ease_out := 2.4
var eye := 11.0             # the eye's height, lying in the hammock (world units, like the trees' heights)
var pitch_from := -24.0     # deg: the look starts glancing up at the treetops...
var pitch_to := -84.0       # ...and settles nearly straight up
var lens := 150.0           # the focal length (screen px per unit at unit depth)
var reach := 260.0          # trees this near are drawn round the edges
var max_trees := 28
var sky_from := 0.55        # the sky has covered the ordinary view by this far into the look
var glance_every := 6.0     # s between your companion's looks up

var _t := 0.0               # 0..1, linear
static var _outlines := {}  # seed -> crown_outline, kept
var _shown := {}            # tree index -> how solid it is drawn now (eased toward `shown`, so nothing pops)
var _unsettled := false     # some tree was still fading at the last `silhouettes`

const TRUNK_NEAR := 6.0     # a trunk is drawn from where it is this deep in front of the eye
const CROWN_NEAR := 24.0    # a crown nearer the eye than this isn't drawn...
const CROWN_SOLID := 48.0   # ...and fades in till it is this deep
const CLUMPS := 11          # leafy clumps round a crown's middle
const CROWN_EDGE := 0.9     # a trunk shows from this far out from its crown's middle (x the radius)...
const STUB_MIN := 3.0       # ...and a tree is drawn only once this much of its trunk (px) shows on the screen,
const STUB_FULL := 14.0     # wholly once this much does
const OUTLINE_SEGMENTS := 24  # each clump's circle, as a polygon
const FADE_RATE := 3.0      # how fast a tree comes and goes (its solidness, a second)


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
	if _t <= 0.0:
		_shown.clear()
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
## lands seen through `proj`: { from, to (its trunk on the screen, from where it comes into view up to the crown's middle,
## so the crown always sits on it), w_from, w_to (the trunk's width at each end), crown: Vector2, r: float (the crown's
## middle and radius), a: how solid it is (0..1), seed: int (its clumps' layout, from where it stands in the world) },
## or {} if it is out of sight.
##
## A tree comes in only once its crown is a fair way in front of the eye (it fades in over CROWN_NEAR..CROWN_SOLID deep):
## a crown just in front of the eye is projected vast and races across the screen as the look tilts, and its trunk is
## still behind you, so it would float. The clumps' layout is fixed to the tree, never to where it lands on the screen
## (a layout seeded from the screen reshuffled every frame of the tilt: the crowns seemed to spin).
static func silhouette(proj: ViewProjection, t: Dictionary) -> Dictionary:
	var at: Vector2 = t["at"]
	var h := float(t.get("h", 60.0))
	var r := float(t.get("r", 20.0))
	var c := proj.project3(at, h)
	if c.z <= 0.0:
		return {}
	var depth := proj.focal() / c.z
	var a := smoothstep(CROWN_NEAR, CROWN_SOLID, depth)
	if a <= 0.0:
		return {}
	# the trunk comes into view where it is TRUNK_NEAR deep: z(u) = a cos(p) - (u - eye) sin(p), rising with u while the
	# look is up, so with the crown's middle CROWN_NEAR deep or more, the trunk from there up to the crown is in view
	var foot := proj.center - proj.forward() * proj.back
	var ahead := (at - foot).dot(proj.forward())
	var sp := sin(proj.pitch)
	var u0 := 0.0
	if absf(sp) > 1e-4:
		u0 = proj.height + (ahead * cos(proj.pitch) - TRUNK_NEAR) / sp
	u0 = clampf(u0, 0.0, h)
	var b0 := proj.project3(at, u0)
	if b0.z <= 0.0:
		b0 = c
	var w := float(t.get("w", 8.0))
	return {
		"from": Vector2(b0.x, b0.y), "to": Vector2(c.x, c.y), "w_from": w * b0.z, "w_to": w * c.z,
		"crown": Vector2(c.x, c.y), "r": r * c.z, "a": a, "seed": seed_of(at),
	}


## The trees to draw now, seen through `proj` on a screen of half-size `half`, `delta` s since the last call: each of
## `trees` (pick_trees' list, the same list all through one look) that shows, its silhouette with `a` how solid it is.
## That eases toward `shown` at FADE_RATE a second rather than jumping to it (a crown sliding to the edge of the view can
## lose its last bit of showing trunk in a frame or two; it fades instead of blinking). The first call of a look starts
## them where they are (the sky itself is fading in then).
func silhouettes(proj: ViewProjection, trees: Array, half: Vector2, delta: float) -> Array:
	var fresh := _shown.is_empty()
	var out: Array = []
	_unsettled = false
	for i in trees.size():
		var s := silhouette(proj, trees[i])
		var target := shown(s, half)
		var cur := move_toward(float(_shown.get(i, target if fresh else 0.0)), target, FADE_RATE * delta)
		_shown[i] = cur
		_unsettled = _unsettled or cur != target
		if cur > 0.0 and not s.is_empty():
			s["a"] = cur
			out.append(s)
	return out


## Whether some tree was still fading in or out at the last `silhouettes` (so they want working out again even with the
## look held still).
func settling() -> bool:
	return _unsettled


## How solid tree silhouette `s` is drawn on a screen of half-size `half` (centred on the view's middle): its own fade
## (`a`), and only as much as its trunk shows. A crown whose trunk runs off the screen hidden under the crown itself
## (a crown at the very edge of the view, its trunk going out past the edge) would look like a cloud of leaves
## floating on its own, so it fades out over the last STUB_FULL px of trunk showing.
static func shown(s: Dictionary, half: Vector2) -> float:
	if s.is_empty():
		return 0.0
	var stub := trunk_showing(s, half)
	return float(s.get("a", 1.0)) * smoothstep(STUB_MIN, STUB_FULL, stub)


## How much of silhouette `s`'s trunk (px) shows on a screen of half-size `half`: from its crown's edge out to where it
## leaves the screen.
static func trunk_showing(s: Dictionary, half: Vector2) -> float:
	var c: Vector2 = s["crown"]
	var d: Vector2 = (s["from"] as Vector2) - c
	var n := d.length()
	if n <= 1e-3:
		return 0.0
	var t0 := clampf(float(s["r"]) * CROWN_EDGE / n, 0.0, 1.0)
	var t1 := 1.0
	# clip the segment c + d t, t in [t0, t1], to the screen (Liang-Barsky)
	for axis in 2:
		var p0 := c[axis]
		var dv := d[axis]
		var lo := -half[axis]
		var hi := half[axis]
		if absf(dv) < 1e-6:
			if p0 < lo or p0 > hi:
				return 0.0
			continue
		var ta := (lo - p0) / dv
		var tb := (hi - p0) / dv
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
	return maxf(0.0, t1 - t0) * n


## A tree's own number, from where it stands (its crown's clumps are laid out from it).
static func seed_of(at: Vector2) -> int:
	return int(absf(at.x) * 7.0 + absf(at.y) * 13.0) & 0x7fffffff


## The leafy clumps of a crown of radius 1 seeded `seed`: [{ off: Vector2 (from the crown's middle), r: float }], the
## same for a tree at every tilt.
static func clumps(seed: int) -> Array:
	var out: Array = [{ "off": Vector2.ZERO, "r": 0.5 }]
	for k in CLUMPS:
		var hh := float((seed + k * 37) % 101) / 101.0
		var ang := float(k) / float(CLUMPS) * TAU + hh * 0.6
		out.append({ "off": Vector2.from_angle(ang) * (0.45 + 0.25 * hh), "r": 0.24 + 0.14 * float((seed + k * 53) % 7) / 7.0 })
	return out


## A crown's outline (radius 1, round its middle) seeded `seed`: its clumps merged into one shape, worked out once per
## tree and kept. One shape rather than a dozen circles, so a crown fading in or out is evenly see-through (overlapping
## see-through circles would show darker where they overlap).
static func crown_outline(seed: int) -> PackedVector2Array:
	if _outlines.has(seed):
		return _outlines[seed]
	var shape := PackedVector2Array()
	for cl in clumps(seed):
		var ring := PackedVector2Array()
		for k in OUTLINE_SEGMENTS:
			ring.append((cl["off"] as Vector2) + Vector2.from_angle(float(k) / float(OUTLINE_SEGMENTS) * TAU) * float(cl["r"]))
		if shape.is_empty():
			shape = ring
			continue
		var merged := Geometry2D.merge_polygons(shape, ring)
		for m in merged:   # the outer edge (merged clumps round a middle make no holes worth keeping)
			if not Geometry2D.is_polygon_clockwise(m) and m.size() >= 3:
				shape = m
				break
	if _outlines.size() > 512:
		_outlines.clear()
	_outlines[seed] = shape
	return shape


## Put it straight back (the world is being left).
func reset() -> void:
	_t = 0.0
	_shown.clear()
