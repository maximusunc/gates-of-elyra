class_name RuGroveLight
extends RefCounted
## THE LIGHT IN THE GROVE (docs/worlds/the-ruin.md): where the ceiling of the Sunken Grove fell in, a shaft of daylight
## comes down on the still pool, and it MOVES. It goes slowly round the pool, resting a few minutes at each of a few
## places (one of them the last Warden's carving), one round about every 24 minutes. Where it is is a pure function of
## the shared clock, so everyone sees it in the same place and nothing is sent. Pale grove-lilies grow at each resting
## place: closed in the dark, open while the light rests on them.
##
## `cfg` is the spec's `ru_life.grove`: center [x, y], places [[x, y], ...] (in the order the light visits them, going
## round), period_s (one round), rest_s (how long it rests at each), salt_s (shifts the whole round).
## `resting/2` has an Elixir twin (Server.Worlds.Ruin.grove_rest/2), held to the same vectors (test_ru_grove_light,
## server/test/ruin_living_test.exs): the server checks a lily is open, or the carving lit, by it.

enum Stage { CLOSED, HALF, OPEN }


## Where in its round the light is at `unix_ms`: { k: the place it rests at (or last left), resting: bool, f: 0..1 how far
## along the way to the next place (0 while resting) }.
static func phase(unix_ms: int, cfg: Dictionary) -> Dictionary:
	var n: int = maxi(1, (cfg.get("places", []) as Array).size())
	var seg: int = maxi(1, int(float(cfg.get("period_s", 1440)) * 1000.0) / n)
	var rest: int = clampi(int(float(cfg.get("rest_s", 180)) * 1000.0), 0, seg)
	var ph: int = posmod(unix_ms + int(float(cfg.get("salt_s", 0)) * 1000.0), n * seg)
	var k: int = ph / seg
	var u: int = ph % seg
	if u < rest or rest >= seg:
		return { "k": k, "resting": true, "f": 0.0 }
	return { "k": k, "resting": false, "f": float(u - rest) / float(seg - rest) }


## The place the light rests at right now, or -1 while it moves between two.
static func resting(unix_ms: int, cfg: Dictionary) -> int:
	var p := phase(unix_ms, cfg)
	return int(p["k"]) if bool(p["resting"]) else -1


## Where the patch of light lies on the ground at `unix_ms`: at a place while it rests, else eased round the pool
## (its angle and distance from the centre each eased), so it sweeps round rather than cutting across the water.
static func position(unix_ms: int, cfg: Dictionary) -> Vector2:
	var places: Array = cfg.get("places", [])
	if places.is_empty():
		return Vector2.ZERO
	var p := phase(unix_ms, cfg)
	var k: int = int(p["k"])
	var a := _v(places[k])
	if bool(p["resting"]):
		return a
	var b := _v(places[(k + 1) % places.size()])
	var c := _v(cfg.get("center", [0, 0]))
	var t := smoothstep(0.0, 1.0, float(p["f"]))
	var a0 := (a - c).angle()
	var da := fposmod((b - c).angle() - a0, TAU)
	var r := lerpf((a - c).length(), (b - c).length(), t)
	return c + Vector2.from_angle(a0 + da * t) * r


## How open the lily at place `k` is: OPEN while the light rests on it, HALF as the light comes near or just after it
## leaves, else CLOSED. Changes only a few times a round, so a view can redraw only when it does.
static func lily_stage(k: int, unix_ms: int, cfg: Dictionary) -> int:
	var n: int = (cfg.get("places", []) as Array).size()
	if n == 0:
		return Stage.CLOSED
	var p := phase(unix_ms, cfg)
	var at: int = int(p["k"])
	if bool(p["resting"]):
		return Stage.OPEN if at == k else Stage.CLOSED
	var f := float(p["f"])
	if at == k and f < 0.35:
		return Stage.HALF
	if (at + 1) % n == k and f > 0.65:
		return Stage.HALF
	return Stage.CLOSED


## Milliseconds until the light next comes to rest at place `k` (0 if it rests there now): for a gentle "wait for it".
static func ms_until(k: int, unix_ms: int, cfg: Dictionary) -> int:
	var n: int = maxi(1, (cfg.get("places", []) as Array).size())
	var seg: int = maxi(1, int(float(cfg.get("period_s", 1440)) * 1000.0) / n)
	var ph: int = posmod(unix_ms + int(float(cfg.get("salt_s", 0)) * 1000.0), n * seg)
	if resting(unix_ms, cfg) == k:
		return 0
	return posmod(k * seg - ph, n * seg)


static func _v(a: Variant) -> Vector2:
	if a is Vector2:
		return a
	if a is Array and (a as Array).size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return Vector2.ZERO
