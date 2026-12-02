class_name NookWatch
extends RefCounted
## YOUR NOOK: WATCHING THE NIGHT (Dozewood, "Nook cottages, as built"; "Changes, 2026-11-30 (second pass)"): the pure
## half. Lying in your own cottage's hammock, you look UP: the view goes first person, from your eyes, a starry sky with a
## few trees leaning in round its edges as dark crowns. It never tilts: you CLOSE YOUR EYES on the wood, and when they
## open you're already looking up.
##
## The EYES: how shut the lids are (`lid`, 0 open .. 1 shut) over time, as a list of keys eased between (each step
## between two keys is monotonic, so nothing pops). Starting to watch: the lids close over the wood (`close` s), stay
## shut a moment (`dark`), then open by the `blink` keys (a slow first blink half-open and shut again, then fully open).
## The sky takes over from the wood (`sky_on`) only at the moment the lids are fully shut, so it is never seen before it
## is set up. Stopping (or getting up) is the reverse: the lids close over the sky (`close_out`), the wood is back while
## they're shut (`dark_out`), and they open on it (`open_out`). For a while after the sky comes in it is a little out of
## focus (`blur`, 1 .. 0 over `focus` s).
##
## SHOOTING STARS: once the eyes are fully open, now and then a star streaks across the WHOLE sky, from off one side of
## the view to off the other at a gentle slant downward (`star`: where it starts and goes in sky units, the view's height
## 1, from the middle, its tail's length, and how far through it is; the view's shape is `aspect`, width over height);
## the first `star_first` s after the eyes open, then every `star_every` s (random within each range, from a seed), each
## crossing in `star_dur` s.
##
## The camera is fixed (`camera`: a ViewProjection with the eye at `eye` units over where you lie, tilted up by `pitch_to`
## degrees, a fixed lens), and of the trees round you only a few that frame the view are drawn (`frame_trees`: the
## nearest in each of `max_trees` directions, with its crown toward the edge and its trunk showing). The spec's
## `hangout.nooks.activities.watch` tunes it. No node references.

var close := 0.7            # s for the lids to close over the wood
var dark := 0.45            # s they stay shut while the sky takes over
var blink: Array = [[0.9, 0.55], [0.35, 0.55], [0.5, 1.0], [0.25, 1.0], [1.5, 0.0]]   # [s, lid] keys after that
var close_out := 0.8        # stopping: s for the lids to close over the sky
var dark_out := 0.3         # ...shut while the wood comes back
var open_out := 1.0         # ...and opening on it
var focus := 4.5            # s from the sky coming in until it is sharp
var star_first := Vector2(2.0, 5.0)    # s after the eyes are open until the first shooting star
var star_every := Vector2(15.0, 40.0)  # s between shooting stars
var star_dur := Vector2(1.0, 1.4)      # s one takes to cross the whole view
var star_tail := 0.32                  # its tail's length (sky units: the view's height is 1)
var star_slant := Vector2(6.0, 15.0)   # deg below level it runs (a gentle diagonal)
var aspect := 16.0 / 9.0               # the view's width over its height (the view says; a star crosses all of it)
var eye := 11.0             # the eye's height, lying in the hammock (world units, like the trees' heights)
var pitch_to := -84.0       # deg: looking nearly straight up
var lens := 150.0           # the focal length (screen px per unit at unit depth)
var reach := 260.0          # trees this near can frame the view
var max_trees := 5
var edge_min := 0.6         # a framing crown's middle is at least this far out toward the view's edge (0 middle, 1 edge)
var glance_every := 6.0     # s between your companion's looks up

var _watching := false
var _sky := false           # the sky is up (the wood under it isn't drawn)
var _lid := 0.0
var _keys: Array = []       # this phase's [s, lid] keys, from its start
var _pt := 0.0              # s into this phase
var _swap_at := -1.0        # s into this phase when the sky comes in (or goes): the lids are fully shut then
var _swap_to := false
var _sky_s := 0.0           # s since the sky came in
var _rng := RandomNumberGenerator.new()
var _star_due := -1.0       # s of open eyes until the next shooting star (< 0: not counting)
var _star: Dictionary = {}  # the one crossing now: { from: Vector2, dir: Vector2, tail, dur, age }
var _stars := 0             # how many this look
static var _outlines := {}  # seed -> crown_outline, kept

const TRUNK_NEAR := 6.0     # a trunk is drawn from where it is this deep in front of the eye
const CROWN_NEAR := 24.0    # a crown nearer the eye than this isn't drawn...
const CROWN_SOLID := 48.0   # ...and fades in till it is this deep
const CLUMPS := 11          # leafy clumps round a crown's middle
const CROWN_EDGE := 0.9     # a trunk shows from this far out from its crown's middle (x the radius)...
const STUB_MIN := 3.0       # ...and a tree is drawn only once this much of its trunk (px) shows on the screen,
const STUB_FULL := 14.0     # wholly once this much does
const OUTLINE_SEGMENTS := 24  # each clump's circle, as a polygon
const FRAME_AT := 0.85      # a framing crown's middle sits about this far out toward the view's edge
const FRAME_MAX := 1.15     # ...and no further out than this (a crown just past the edge still shows, round its trunk)


static func from_spec(cfg: Dictionary) -> NookWatch:
	var w := NookWatch.new()
	w.close = maxf(0.05, float(cfg.get("close", w.close)))
	w.dark = maxf(0.05, float(cfg.get("dark", w.dark)))
	var bl: Variant = cfg.get("blink")
	if bl is Array and not (bl as Array).is_empty():
		var keys: Array = []
		for k in bl:
			if k is Array and (k as Array).size() >= 2:
				keys.append([maxf(0.01, float(k[0])), clampf(float(k[1]), 0.0, 1.0)])
		if not keys.is_empty():
			keys[keys.size() - 1][1] = 0.0   # (they always end open)
			w.blink = keys
	w.close_out = maxf(0.05, float(cfg.get("close_out", w.close_out)))
	w.dark_out = maxf(0.05, float(cfg.get("dark_out", w.dark_out)))
	w.open_out = maxf(0.05, float(cfg.get("open_out", w.open_out)))
	w.focus = maxf(0.05, float(cfg.get("focus", w.focus)))
	w.star_first = _range(cfg.get("star_first"), w.star_first, 0.0)
	w.star_every = _range(cfg.get("star_every"), w.star_every, 1.0)
	w.star_dur = _range(cfg.get("star_dur"), w.star_dur, 0.1)
	w.star_tail = clampf(float(cfg.get("star_tail", w.star_tail)), 0.02, 1.0)
	var sl := _range(cfg.get("star_slant"), w.star_slant, 0.0)
	w.star_slant = Vector2(minf(sl.x, 45.0), minf(sl.y, 45.0))
	w.eye = maxf(1.0, float(cfg.get("eye", w.eye)))
	w.pitch_to = clampf(float(cfg.get("pitch_to", w.pitch_to)), -89.5, 0.0)
	w.lens = maxf(10.0, float(cfg.get("lens", w.lens)))
	w.reach = maxf(10.0, float(cfg.get("reach", w.reach)))
	w.max_trees = clampi(int(cfg.get("max_trees", w.max_trees)), 0, 12)
	w.edge_min = clampf(float(cfg.get("edge_min", w.edge_min)), 0.0, 1.0)
	w.glance_every = maxf(1.0, float(cfg.get("glance_every", w.glance_every)))
	return w


static func _range(v: Variant, fallback: Vector2, lo: float) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		var a := maxf(lo, float(v[0]))
		return Vector2(a, maxf(a, float(v[1])))
	return fallback


## Where the shooting stars come from (tests pin it; the game seeds it from the clock).
func seed_stars(s: int) -> void:
	_rng.seed = s


## Move on `delta` s, `watching` or not: how shut the lids are now (0..1).
func step(watching: bool, delta: float) -> float:
	if watching != _watching:
		_begin(watching)
	if not active():
		return 0.0
	_pt += delta
	if _swap_at >= 0.0 and _pt >= _swap_at:
		_swap_at = -1.0
		_sky = _swap_to
		_sky_s = 0.0
		_star = {}
		_star_due = _rng.randf_range(star_first.x, star_first.y) if _sky else -1.0
		_stars = 0
	_lid = _lid_at(_pt)
	if _sky:
		_sky_s += delta
	_step_star(delta)
	return _lid


## A phase starts: from wherever the lids are now.
func _begin(watching: bool) -> void:
	_watching = watching
	_pt = 0.0
	_swap_at = -1.0
	var l := _lid
	if watching and _sky:
		# (stopping, then watching again before the wood came back: they open on the sky again)
		_keys = [[0.0, l], [l * float(blink[blink.size() - 1][0]), 0.0]]
	elif watching:
		var c := (1.0 - l) * close
		_keys = [[0.0, l], [c, 1.0], [c + dark, 1.0]]
		var t := c + dark
		for k in blink:
			t += float(k[0])
			_keys.append([t, float(k[1])])
		_swap_at = c
		_swap_to = true
	elif _sky:
		var c := (1.0 - l) * close_out
		_keys = [[0.0, l], [c, 1.0], [c + dark_out, 1.0], [c + dark_out + open_out, 0.0]]
		_swap_at = c
		_swap_to = false
	else:
		_keys = [[0.0, l], [l * open_out, 0.0]]


func _lid_at(t: float) -> float:
	if _keys.is_empty():
		return 0.0
	for i in range(1, _keys.size()):
		var k1: Array = _keys[i]
		if t < float(k1[0]):
			var k0: Array = _keys[i - 1]
			var span := float(k1[0]) - float(k0[0])
			var x := clampf((t - float(k0[0])) / span, 0.0, 1.0) if span > 0.0 else 1.0
			return lerpf(float(k0[1]), float(k1[1]), x * x * (3.0 - 2.0 * x))
	return float(_keys[_keys.size() - 1][1])


func _step_star(delta: float) -> void:
	if not _star.is_empty():
		_star["age"] = float(_star["age"]) + delta
		if float(_star["age"]) >= float(_star["dur"]):
			_star = {}
	if not eyes_open() or _star_due < 0.0:
		return
	_star_due -= delta
	if _star_due > 0.0:
		return
	_star_due = _rng.randf_range(star_every.x, star_every.y)
	_stars += 1
	# from just off one side of the view (left or right), in its upper half, across ALL of it at a gentle slant down,
	# until its tail too is off the far side (or off the bottom, whichever it reaches first)
	var side := -1.0 if _rng.randf() < 0.5 else 1.0          # the side it starts on
	var half := aspect * 0.5
	var ang := deg_to_rad(_rng.randf_range(star_slant.x, star_slant.y))
	var span := 2.0 * half + 0.08 + star_tail * cos(ang)
	var drop := span * tan(ang)
	# (high enough that it leaves the far side still in the upper sky, over the HUD's bottom row)
	var from := Vector2(side * (half + 0.04), _rng.randf_range(-0.45, maxf(-0.45, minf(-0.1, 0.1 - drop))))
	var dir := Vector2(-side, tan(ang)) * span
	_star = { "from": from, "dir": dir, "tail": star_tail, "dur": _rng.randf_range(star_dur.x, star_dur.y), "age": 0.0 }


## How shut the eyes are (0 open .. 1 shut).
func lid() -> float:
	return _lid


## Whether the view is anywhere but the ordinary one (lids moving, or the sky up).
func active() -> bool:
	return _watching or _sky or _lid > 0.0 or _swap_at >= 0.0


## Whether the sky is up (and the wood under it needn't be drawn). It only ever changes while the lids are shut.
func sky_on() -> bool:
	return _sky


## Whether it is all the way: the sky up, the eyes open (nothing about the view moves any more).
func full() -> bool:
	return _sky and _watching and _lid <= 0.0 and _pt >= float(_keys[_keys.size() - 1][0])


## Whether the eyes are open on the sky (shooting stars come then).
func eyes_open() -> bool:
	return _sky and _watching and _lid <= 0.0


## How out of focus the sky is (1 just come in .. 0 sharp).
func blur() -> float:
	return 1.0 - smoothstep(0.0, focus, _sky_s) if _sky else 0.0


## The shooting star crossing now: { from: Vector2, dir: Vector2, tail (sky units), t: 0..1 through its crossing }, or {}.
func star() -> Dictionary:
	if _star.is_empty():
		return {}
	return { "from": _star["from"], "dir": _star["dir"], "tail": _star["tail"], "t": float(_star["age"]) / float(_star["dur"]) }


## How many shooting stars this look so far.
func stars_seen() -> int:
	return _stars


## The tilt (degrees, negative is up): always the look-up pose.
func pitch_deg() -> float:
	return pitch_to


## The camera: the eye `eye` units over `at` (where you lie), facing `yaw` (0 north), tilted up, a fixed lens, the view
## centred.
func camera(at: Vector2, yaw: float) -> ViewProjection:
	var v := ViewProjection.new().configure({ "height": eye, "back": 0.0, "pitch_deg": pitch_to, "shift": 0.0 })
	v.focal_override = lens
	v.yaw = yaw
	v.center = at
	return v


## The trees near enough to frame the view: those of `trees` ([{ at: Vector2, ... }]) within `reach` of `at`, nearest
## first.
func pick_trees(at: Vector2, trees: Array) -> Array:
	var near: Array = []
	for t in trees:
		if t is Dictionary and (t as Dictionary).get("at") is Vector2 and at.distance_to(t["at"]) <= reach:
			near.append(t)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_squared_to(a["at"]) < at.distance_squared_to(b["at"]))
	return near


## The few trees that frame the view, seen through `proj` on a screen of half-size `half`: of `trees` (pick_trees'
## list), those drawn whole (their crown well in front of the eye, a good stub of trunk showing) with the crown's middle
## in the view but out toward its edge (from `edge_min` of the way out), and of those, in each of `max_trees`
## directions round the middle, the one whose crown sits nearest FRAME_AT of the way out (so it frames the view rather
## than filling it; the nearer tree on a tie). Their silhouettes, in turn round the view. The same trees for the same
## place and facing.
func frame_trees(proj: ViewProjection, trees: Array, half: Vector2) -> Array:
	if max_trees <= 0:
		return []
	var best := {}
	var score := {}
	for t in trees:
		var s := silhouette(proj, t)
		if shown(s, half) < 1.0:
			continue
		var c: Vector2 = s["crown"]
		var out := maxf(absf(c.x) / half.x, absf(c.y) / half.y)
		if out < edge_min or out > FRAME_MAX:
			continue
		var sector := int(floor(fposmod(c.angle() + PI / float(max_trees), TAU) / TAU * float(max_trees))) % max_trees
		var sc := absf(out - FRAME_AT)
		if not best.has(sector) or sc < float(score[sector]) - 0.02:   # (nearest first: a near tie keeps the nearer)
			s["a"] = 1.0
			best[sector] = s
			score[sector] = sc
	var out_list: Array = []
	for k in range(max_trees):
		if best.has(k):
			out_list.append(best[k])
	return out_list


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
	_watching = false
	_sky = false
	_lid = 0.0
	_keys = []
	_pt = 0.0
	_swap_at = -1.0
	_sky_s = 0.0
	_star = {}
	_star_due = -1.0
	_stars = 0
