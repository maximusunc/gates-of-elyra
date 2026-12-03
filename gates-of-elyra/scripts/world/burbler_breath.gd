class_name BurblerBreath
extends RefCounted
## BOBBLEDOWN's breathing (docs/worlds/bobbledown.md, "The Burbler's breathing"): the Old Burbler asleep under the
## Fizzwell breathes out one big breath every `period` seconds, and this says, as a pure function of the shared clock,
## where that breath is. Every screen and the server agree with nothing sent: the server's twin is
## `Server.Worlds.Bobbledown.Breath`, held to the same vectors (tests/test_bobbledown.gd, server/test/bobbledown_test.exs).
##
## Breath `k` starts at `k * period`. Within it, at `s` seconds:
##   * 0 .. swell: the water heaves where it will come up (nothing in the air yet);
##   * swell .. rise: it rises straight up out of the Fizzwell, growing;
##   * rise .. drift: it drifts over the world to its spot, along a gentle bend, bobbing;
##   * drift .. land: it comes down there;
##   * from land: it lies at its spot in its bubble until breath k+1 lands (unless somebody pops it first), then it is
##     the little thing it became, for `keep` more breaths.
## Which spot (never the same as the breath before's) and what it becomes are hashed from `k` (DayClock.mix).
##
## No nodes: numbers in, numbers out.

const SWELL := "swell"
const RISE := "rise"
const DRIFT := "drift"
const DOWN := "down"

var period := 240.0
var swell := 6.0
var rise := 24.0
var drift := 150.0
var land := 162.0
var keep := 5
var from := Vector2.ZERO
var height := 56.0
var radius := 17.0
var salt := 23
var spots: Array = []          # Vector2 per spot
var kinds: Array = []          # what a breath can become
var rare := ""
var rare_every := 0


func _init(cfg: Dictionary = {}) -> void:
	period = maxf(30.0, float(cfg.get("period", period)))
	swell = float(cfg.get("swell", swell))
	rise = float(cfg.get("rise", rise))
	drift = float(cfg.get("drift", drift))
	land = clampf(float(cfg.get("land", land)), drift, period - 1.0)
	keep = maxi(0, int(cfg.get("keep", keep)))
	var f: Array = cfg.get("from", [0, 0])
	from = Vector2(float(f[0]), float(f[1]))
	height = float(cfg.get("height", height))
	radius = float(cfg.get("radius", radius))
	salt = int(cfg.get("salt", salt))
	for p in cfg.get("positions", []):
		spots.append(Vector2(float(p[0]), float(p[1])))
	kinds = (cfg.get("kinds", []) as Array).duplicate()
	rare = String(cfg.get("rare", ""))
	rare_every = int(cfg.get("rare_every", 0))


func period_ms() -> int:
	return int(round(period * 1000.0))


func land_ms() -> int:
	return int(round(land * 1000.0))


## The breath that started most recently at `t_ms` (unix ms).
func index_at(t_ms: int) -> int:
	return _floor_div(t_ms, period_ms())


## The newest breath that has come down by `t_ms`: the one lying at its spot now.
func landed_at(t_ms: int) -> int:
	return _floor_div(t_ms - land_ms(), period_ms())


## When breath `k` comes down (unix ms).
func landed_ms(k: int) -> int:
	return k * period_ms() + land_ms()


## Which spot breath `k` comes down at (an index into `spots`), never the same as the breath before's: even breaths
## come down at even-numbered spots and odd ones at odd-numbered, each hashed among its half.
func spot(k: int) -> int:
	var n := spots.size()
	if n <= 1:
		return n - 1
	var half := posmod(k, 2)
	var count := (n - half + 1) / 2
	return half + 2 * (DayClock.mix(k, salt) % count)


func spot_pos(k: int) -> Vector2:
	var i := spot(k)
	return spots[i] if i >= 0 else from


## What breath `k` becomes: one of `kinds`, or now and then (one in `rare_every`) the `rare` one.
func kind(k: int) -> String:
	var h := DayClock.mix(k, salt + 1)
	if rare != "" and rare_every > 0 and (h >> 20) % rare_every == 0:
		return rare
	if kinds.is_empty():
		return ""
	return String(kinds[(h >> 8) % kinds.size()])


## Breath `k`'s bend: a sideways nudge, -1..1, so no two drifts take quite the same way.
func bend(k: int) -> float:
	return float(DayClock.mix(k, salt + 2) % 2001) / 1000.0 - 1.0


## Where the breath that's in the air at `t_ms` is: { k, phase, ground: Vector2, height, radius, t } or {} when none
## is up (it has landed). `ground` is the point under it; `height` how far above that it floats.
func aloft(t_ms: int) -> Dictionary:
	var k := index_at(t_ms)
	var s := float(t_ms - k * period_ms()) / 1000.0
	if s >= land:
		return {}
	var target := spot_pos(k)
	if s < swell:
		return { "k": k, "phase": SWELL, "ground": from, "height": 0.0, "radius": 0.0, "t": s / swell }
	if s < rise:
		var u := (s - swell) / (rise - swell)
		var e := 1.0 - pow(1.0 - u, 2.0)
		return { "k": k, "phase": RISE, "ground": from, "height": height * e, "radius": radius * (0.3 + 0.7 * e), "t": u }
	if s < drift:
		var u2 := (s - rise) / (drift - rise)
		var e2 := u2 * u2 * (3.0 - 2.0 * u2)
		var mid := (from + target) * 0.5
		var d := target - from
		var side := Vector2(-d.y, d.x).normalized() * d.length() * 0.22 * bend(k)
		var q := mid + side
		var g := from.lerp(q, e2).lerp(q.lerp(target, e2), e2)
		var bob := sin(s * 0.9 + float(k % 7)) * 4.0
		return { "k": k, "phase": DRIFT, "ground": g, "height": height + bob, "radius": radius, "t": u2 }
	var u3 := (s - drift) / (land - drift)
	var e3 := u3 * u3 * (3.0 - 2.0 * u3)
	return { "k": k, "phase": DOWN, "ground": target, "height": height * (1.0 - e3), "radius": radius * (1.0 - 0.25 * e3), "t": u3 }


## The breaths lying about at `t_ms`, newest first: [{ k, spot, pos, kind, newest: bool, age (s since it landed),
## fade (1 down to 0 over its last 30 s) }]. The newest is still in its bubble unless somebody popped it; the others
## have become what they became. A spot holds only its newest.
func lying(t_ms: int) -> Array:
	var out: Array = []
	var taken := {}
	var newest := landed_at(t_ms)
	var life := float(keep + 1) * period
	for j in keep + 1:
		var k := newest - j
		var i := spot(k)
		if i < 0 or taken.has(i):
			continue
		taken[i] = true
		var age := float(t_ms - landed_ms(k)) / 1000.0
		out.append({ "k": k, "spot": i, "pos": spots[i], "kind": kind(k), "newest": j == 0, "age": age,
			"fade": clampf((life - age) / 30.0, 0.0, 1.0) })
	return out


## Whether a claim standing at `pos` at `t_ms` is by the breath lying newest (or, for `grace_s` after a landing, the one
## before it): the server's rule, here so both sides read the same.
func at_newest(t_ms: int, pos: Vector2, reach: float, grace_s := 20.0) -> bool:
	var k := landed_at(t_ms)
	if pos.distance_to(spot_pos(k)) <= reach:
		return true
	return float(t_ms - landed_ms(k)) / 1000.0 < grace_s and pos.distance_to(spot_pos(k - 1)) <= reach


static func _floor_div(a: int, b: int) -> int:
	return floori(float(a) / float(b)) if a < 0 else a / b
