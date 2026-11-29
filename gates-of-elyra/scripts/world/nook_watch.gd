class_name NookWatch
extends RefCounted
## YOUR NOOK: WATCHING THE NIGHT (Dozewood, "Nook activities, as built"): the pure half. Settled in your own nook, you
## lean back and the view slowly lifts and widens to the treetops, the dusk deepening a little, for as long as you stay;
## stop (or get up) and it comes gently home. This keeps how far the view has gone (0 home .. 1 fully up), easing in over
## `ease_in` s and back over `ease_out` s, and says where the camera looks and how wide (`view`) and how deep the sky
## goes (`sky`). The spec's `hangout.nooks.activities.watch` tunes it. No node references.

var ease_in := 6.0
var ease_out := 2.5
var zoom := 0.72          # the camera's zoom fully up (smaller is wider)
var lift := 56.0          # how far up the view looks, fully up (px above you)
var deep := 0.4           # how far toward Deep Night the sky goes, fully up
var glance_every := 6.0   # s between your companion's looks up

var _t := 0.0             # 0..1, linear


static func from_spec(cfg: Dictionary) -> NookWatch:
	var w := NookWatch.new()
	w.ease_in = maxf(0.1, float(cfg.get("ease_in", w.ease_in)))
	w.ease_out = maxf(0.1, float(cfg.get("ease_out", w.ease_out)))
	w.zoom = clampf(float(cfg.get("zoom", w.zoom)), 0.4, 1.0)
	w.lift = float(cfg.get("lift", w.lift))
	w.deep = clampf(float(cfg.get("deep", w.deep)), 0.0, 1.0)
	w.glance_every = maxf(1.0, float(cfg.get("glance_every", w.glance_every)))
	return w


## Move on `delta` s, `watching` or not: how far up the view is now (eased, 0..1).
func step(watching: bool, delta: float) -> float:
	if watching:
		_t = minf(1.0, _t + delta / ease_in)
	else:
		_t = maxf(0.0, _t - delta / ease_out)
	return level()


## How far up the view is (eased, 0..1).
func level() -> float:
	return _t * _t * (3.0 - 2.0 * _t)


## Whether the view is anywhere but home.
func active() -> bool:
	return _t > 0.0


## Where the camera looks and how wide, from where you sit: { center: Vector2, zoom: float }.
func view(from: Vector2) -> Dictionary:
	var lv := level()
	return { "center": from + Vector2(0.0, -lift * lv), "zoom": lerpf(1.0, zoom, lv) }


## How deep the sky goes now (0..deep), for Deep Night's wash.
func sky() -> float:
	return deep * level()


## Put it straight home (the world is being left).
func reset() -> void:
	_t = 0.0
