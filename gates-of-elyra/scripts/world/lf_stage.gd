class_name LfStage
extends RefCounted
## LANTERNFOLD's living-in rules (docs/worlds/lanternfold.md), as pure logic: no nodes, state in and numbers out.
## Everything here grows out of the one thing the world does, the great lantern throwing whatever stands in its light
## onto the cliff-face screen (ShadowCast):
##
##   * TONIGHT'S BILL: which play the theatre puts on today (one of the spec's plays, in turn, by the UTC day: the
##     same on every screen and on the server, which pays for it through the kit's daily find), and the ground point a
##     companion must stand on for its shadow to be the right size in the right place (`role_spot`, ShadowCast.ground_for);
##   * KEPT SHADOWS: "everything throws a shadow here, and the cliff keeps them". How a kept shadow's ink sinks back into
##     the paper (`kept_alpha`), and the still-hold that asks the cliff to keep you (`hold_step`);
##   * LANTERN SLIDES: a paper cut-out held up to the lantern throws a shadow far bigger than the screen, which sails
##     across it (`slide_pose`: a pure function of how far through its life it is, so every screen agrees);
##   * SHADOWS THAT MEET: two casters standing well apart on the ground whose shadows touch on the cliff, a trick of
##     the light (`meeting`). Nothing is sent: every screen sees every shadow, so every screen sees them meet.

## Which play is on, on UTC `day`, of `n` plays (an index; -1 for none). One a day, in turn (DayClock.rotate, the same
## rule the daily find's server side uses, so the reward and the bill always agree).
static func play_of(day: int, n: int) -> int:
	var r := DayClock.rotate(day, n, 1)
	return int(r[0]) if not r.is_empty() else -1


## The ground point a companion must stand on for its (standing) shadow to land at face-x `x` at scale `s`.
static func role_spot(face: Dictionary, lantern: Vector2, x: float, s: float) -> Vector2:
	return ShadowCast.ground_for(face, lantern, x, s)


## How dark a kept shadow is, `left_ms` before it has sunk back into the paper, of a `life_ms` life: it is kept
## at full ink for most of its life and fades over the last `fade` of it (0..1 of the life). `ink` is its darkest.
static func kept_alpha(left_ms: int, life_ms: int, ink: float = 0.55, fade: float = 0.6) -> float:
	if life_ms <= 0 or left_ms <= 0:
		return 0.0
	var k := clampf(float(left_ms) / float(life_ms), 0.0, 1.0)
	var f := clampf(fade, 0.01, 1.0)
	return ink * (1.0 if k >= f else smoothstep(0.0, 1.0, k / f))


## The still-hold before the cliff keeps you: `t` seconds held so far, `speed` px/s you're moving at now.
## Returns { t, done, broken }: still enough, `t` grows and `done` comes at `need`; moving more than `still_speed`
## breaks it (the caller says something gentle and lets it go).
static func hold_step(t: float, speed: float, delta: float, need: float, still_speed: float = 8.0) -> Dictionary:
	if speed > still_speed:
		return { "t": 0.0, "done": false, "broken": true }
	var nt := t + maxf(delta, 0.0)
	return { "t": minf(nt, need), "done": nt >= need, "broken": false }


## Where a lantern slide's shadow is, `k` (0..1) through its life, on a face { x0, x1, base_y, height }: it sails in
## from one side (`dir` +1 from the left, -1 from the right), huge and soft, crosses, and leaves by the other,
## rising and falling a little as if it were breathing, and turning very slightly. Returns
## { x, v, scale, angle, alpha }: x across the face (world px), v up from the foot (px), scale (px per shape unit),
## angle (radians) and alpha (0..1; it fades in and out at the ends).
static func slide_pose(k: float, face: Dictionary, dir: float = 1.0, size: float = 40.0) -> Dictionary:
	k = clampf(k, 0.0, 1.0)
	var x0 := float(face["x0"]) - size * 0.6
	var x1 := float(face["x1"]) + size * 0.6
	var e := k * k * (3.0 - 2.0 * k) * 0.35 + k * 0.65          # a gentle start and finish
	var x := lerpf(x0, x1, e) if dir >= 0.0 else lerpf(x1, x0, e)
	var h := float(face["height"])
	var v := h * 0.52 + sin(k * TAU * 1.5) * h * 0.08
	var alpha := smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.9, 1.0, k))
	return { "x": x, "v": v, "scale": size * (1.0 + 0.06 * sin(k * TAU * 2.0)), "angle": sin(k * TAU) * 0.08, "alpha": alpha }


## Whether two shadows on the face are MEETING: a = { x, v, s, w, ground: Vector2 }, b the same (x across the face,
## v up it, s its scale, w its half-width at scale 1, ground where its caster stands). They meet when they stand
## side by side on the face, just touching (their edges within `touch` px of each other, and not one swallowed by the
## other), at much the same height, while their casters stand at least `apart` px from each other on the ground: it
## is the light that brought them together, not their feet.
static func meeting(a: Dictionary, b: Dictionary, apart: float = 80.0, touch: float = 6.0) -> bool:
	var ga: Vector2 = a["ground"]
	var gb: Vector2 = b["ground"]
	if ga.distance_to(gb) < apart:
		return false
	var wa := float(a["w"]) * float(a["s"])
	var wb := float(b["w"]) * float(b["s"])
	var gap := absf(float(a["x"]) - float(b["x"])) - (wa + wb)
	if gap > touch or gap < -minf(wa, wb):
		return false
	var hv := 14.0 * minf(float(a["s"]), float(b["s"]))
	return absf(float(a["v"]) - float(b["v"])) <= hv


## Where two meeting shadows touch, on the face (world px: x, and v up the foot): halfway between their facing edges,
## at the smaller one's head height (`head` px above the feet at scale 1).
static func meet_point(a: Dictionary, b: Dictionary, head: float = 14.0) -> Vector2:
	var left := a if float(a["x"]) <= float(b["x"]) else b
	var right := b if float(a["x"]) <= float(b["x"]) else a
	var xe := float(left["x"]) + float(left["w"]) * float(left["s"])
	var xr := float(right["x"]) - float(right["w"]) * float(right["s"])
	var v := minf(float(a["v"]) + head * float(a["s"]), float(b["v"]) + head * float(b["s"]))
	return Vector2((xe + xr) * 0.5, v)
