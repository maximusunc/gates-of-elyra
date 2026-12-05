class_name GwAlmanac
extends RefCounted
## Living in Glintwold (docs/worlds/glintwold.md), as plain arithmetic: everything here is a function of the one
## turning light (FacetLight, a pure function of the shared clock), of where things stand, or of the UTC day. No
## nodes, state in and out. The server's twin of `quarter` is Server.Worlds.Glintwold.quarter/1, held to the same
## vectors (tests/test_gw_almanac.gd, server/test/glintwold_living_test.exs).
##
##   * QUARTERS: which quarter of the sky the light stands in (0 north-west, 1 north-east, 2 south-east, 3 south-west,
##     in the order the light comes round). A shard held up to the light is cut in that quarter's colour.
##   * SETTINGS: a glint set in a socket on the Turning Floor's rim throws the light at the stone, brightest when the
##     light stands behind it (seen from the stone), so the rays come round in turn as the light does.
##   * THE STONE'S TWO PLACES: which of the authored pairs of marks is today's (a DayClock shuffle).
##   * SINGING SPIRES: a spire's flat face flashes toward you when it sits exactly between the light and your eye
##     (the mirror angle), and rings.

const QUARTERS := 4


## The quarter (0..3) of the sky the light stands in, from its angle (radians, toward the light, screen space:
## x right, y down). 0: north-west (-PI..-PI/2), 1: north-east, 2: south-east, 3: south-west.
static func quarter(angle: float) -> int:
	var a := wrapf(angle, -PI, PI)
	return clampi(int(floor((a + PI) / (PI * 0.5))), 0, QUARTERS - 1)


## The quarter at a moment of the shared clock, for a ground config (`light_period`, `light_start`).
static func quarter_at(unix_ms: int, ground_cfg: Dictionary) -> int:
	return quarter(FacetLight.from_config(ground_cfg, unix_ms))


## How far through its quarter the light is (0..1), and so how long until the next colour.
static func quarter_progress(angle: float) -> float:
	var a := wrapf(angle, -PI, PI)
	return fposmod(a + PI, PI * 0.5) / (PI * 0.5)


## How brightly a glint set at `at` throws the light at the stone at `center` while the light stands at `angle`:
## `floor` always, rising to 1 as the light comes round behind it (cosine lobe to the `power`).
static func setting_glow(at: Vector2, center: Vector2, angle: float, floor_glow := 0.18, power := 4.0) -> float:
	var u := at - center
	if u.length() < 0.001:
		return floor_glow
	var c := maxf(0.0, u.normalized().dot(FacetLight.direction(angle)))
	return clampf(floor_glow + (1.0 - floor_glow) * pow(c, power), 0.0, 1.0)


## A set glint's strength over its life: whole until the last `fade_ms`, then dulling to nothing.
static func set_strength(left_ms: int, fade_ms: int) -> float:
	if left_ms <= 0:
		return 0.0
	if fade_ms <= 0 or left_ms >= fade_ms:
		return 1.0
	return float(left_ms) / float(fade_ms)


## Whether every one of `n` settings holds a glint (the full rose).
static func full_rose(lit: int, n: int) -> bool:
	return n > 0 and lit >= n


## Which of `n` authored pairs of marks the stone answers to on `day` (the same on every screen).
static func day_pair(day: int, n: int, salt := 0) -> int:
	if n <= 0:
		return -1
	var pick := DayClock.shuffle(day, n, 1, salt)
	return int(pick[0]) if not pick.is_empty() else 0


## A spire's flat faces (unit normals on the ground plane, `count` of them), a stable hash of where it stands, so the
## same spire always has the same faces.
static func spire_faces(at: Vector2, count := 3) -> Array:
	var out: Array = []
	var h := DayClock.mix(int(round(at.x)) * 7919 + int(round(at.y)) * 104729, 0x6117)
	var base := float(h % 3600) / 3600.0 * TAU
	for i in count:
		out.append(Vector2.RIGHT.rotated(base + float(i) * TAU / float(maxi(1, count)) + float((h >> (4 + i * 3)) % 40) * 0.01))
	return out


## How squarely face `n` of a spire at `at` throws the light at `angle` toward an eye at `eye`: 1 is the exact mirror
## angle (the face's normal halfway between the light and the eye), lower is off.
static func glint(n: Vector2, at: Vector2, eye: Vector2, angle: float) -> float:
	var v := eye - at
	if v.length() < 0.001:
		return 0.0
	var h := FacetLight.direction(angle) + v.normalized()
	if h.length() < 0.001:
		return 0.0
	return n.dot(h.normalized())


## Holding a shard up to the light: { t, done, broken }. Standing still adds `delta`; moving faster than `still`
## breaks it (no harm done: try again).
static func hold_step(t: float, speed: float, delta: float, need: float, still := 14.0) -> Dictionary:
	if speed > still:
		return { "t": 0.0, "done": false, "broken": true }
	var nt := t + delta
	return { "t": nt, "done": nt >= need, "broken": false }
