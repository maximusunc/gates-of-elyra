class_name FacetLight
extends RefCounted
## Glintwold's turning light, as plain arithmetic: where the light stands at a given moment.
##
## The lore: a light found the dull stone and began, very slowly, to turn round it, and it is still turning. So
## every flat face (a glint) changes shade slowly as it goes. The angle is a pure function of the shared clock
## (pass Net.server_unix_ms()), so everyone in the world sees the same light, with nothing simulated or sent,
## the way Ebbmere's tide works.
##
## The angle is the direction TOWARD the light on the ground plane, in radians, screen space (x right, y down):
## at `start` (by default the upper left, -3/4 PI) when the turn begins, then a full turn every `period` seconds.
## Anything that wants to agree with the ground's shading (a shard, a tree's lit side) reads the same angle.

const DEFAULT_PERIOD := 600.0      # seconds for one full turn
const DEFAULT_START := -0.75 * PI  # from the upper left


## The light's angle at `unix_ms` (radians, -PI..PI).
static func angle(unix_ms: int, period_s := DEFAULT_PERIOD, start := DEFAULT_START) -> float:
	var p := maxf(1.0, period_s) * 1000.0
	var turn := fposmod(float(unix_ms), p) / p
	return wrapf(start + turn * TAU, -PI, PI)


## A unit vector toward the light on the ground plane.
static func direction(a: float) -> Vector2:
	return Vector2(cos(a), sin(a))


## The period and start from a ground entity's config ("light_period", "light_start" in degrees).
static func from_config(cfg: Dictionary, unix_ms: int) -> float:
	return angle(unix_ms, float(cfg.get("light_period", DEFAULT_PERIOD)), deg_to_rad(float(cfg.get("light_start", -135.0))))


## ---- the light's COLOUR -------------------------------------------------------------------------------------
## As the light comes round it changes colour, the same for everyone at the same moment: one colour for each
## quarter of the sky it stands in, centred on that quarter (GwAlmanac.quarter: 0 north-west, 1 north-east,
## 2 south-east, 3 south-west, in the order the light comes round), so the wold's tint matches the colour a shard
## held up at the cutter's stone is cut in right now. Each colour holds for a while round its quarter's middle and
## eases into the next one across the quarter's edge, so a turn is four slow moods, never a flicker.
##
## The tints are MULTIPLIERS (near white; a little over 1 is fine): what the light's colour does to whatever it
## falls on. Gentle by design, so outfits, the stone's shards and every sign stay readable at every point.

const DEFAULT_TINTS := [
	Color(1.06, 0.98, 0.84),   # north-west: warm gold
	Color(0.90, 1.02, 0.96),   # north-east: pale sea-green
	Color(1.05, 0.91, 0.93),   # south-east: rose
	Color(0.90, 0.92, 1.06),   # south-west: cool violet-blue
]
const DEFAULT_HOLD := 0.4          # the share of each step a colour holds steady before it eases on
const FIRST_STOP := -0.75 * PI     # the first tint's centre: the middle of the north-west quarter


## The light's colour at angle `a` (radians, as `angle` returns). `tints` are spaced evenly round the turn from
## `first`; between two of them the colour eases (smoothstep) after holding for `hold` of the step.
static func tint(a: float, tints: Array = DEFAULT_TINTS, hold := DEFAULT_HOLD, first := FIRST_STOP) -> Color:
	var n := tints.size()
	if n == 0:
		return Color(1, 1, 1)
	if n == 1:
		return tints[0]
	var step := TAU / float(n)
	var p := fposmod(a - first, TAU) / step     # 0..n: which stop we're past, and how far toward the next
	var i := int(floorf(p)) % n
	var f := p - floorf(p)
	var h := clampf(hold, 0.0, 0.98) * 0.5
	var w := smoothstep(h, 1.0 - h, f)
	return (tints[i] as Color).lerp(tints[(i + 1) % n], w)


## The tints from a ground config (`light_tints`: [[r, g, b], ...]), or the defaults.
static func tints_from_config(cfg: Dictionary) -> Array:
	var raw: Array = cfg.get("light_tints", [])
	if raw.is_empty():
		return DEFAULT_TINTS
	var out := []
	for c in raw:
		var v: Array = c
		out.append(Color(float(v[0]), float(v[1]), float(v[2])))
	return out


## The light's colour at `unix_ms` for a ground config (its period, start, `light_tints` and `light_tint_hold`).
static func tint_from_config(cfg: Dictionary, unix_ms: int) -> Color:
	return tint(from_config(cfg, unix_ms), tints_from_config(cfg), float(cfg.get("light_tint_hold", DEFAULT_HOLD)))


## What the light's colour does to a whole scene's wash: `base` (the world's own tint) times the light's colour
## taken `strength` of the way from white.
static func wash(base: Color, light: Color, strength: float) -> Color:
	var k := clampf(strength, 0.0, 1.0)
	var m := Color(1, 1, 1).lerp(light, k)
	return Color(base.r * m.r, base.g * m.g, base.b * m.b, base.a)
