class_name SkyLayer
extends Node2D
## The sky of a sky-island world (Loftreach), as far as it is not a matter of paint: which way the clouds drift, how far they have parted over the drop, and the rope
## bridges (how much of each is there, and how far it gives underfoot). WorldArt builds one when the world's spec has a `sky` block; OilSky is the one that draws it, and
## what hangs overhead (the windmill's sails, kites, the picture in the high clouds) is SkyAir, its child. Collision and walkability are SkyRealm's, from the very
## same island and bridge data.

var _sky: Dictionary = {}
var _bounds := Rect2()
var _drift := Vector2(9.0, -3.0)
var _bridges: Array = []        # [{ id, a, b, u, n, hw, hidden, reveal, length }]
var _time := 0.0
var _air: SkyAir = null
# Living in Loftreach (docs/worlds/loftreach.md), set by its world director:
var _drift_to := Vector2.ZERO      # the drift it is easing toward (set_drift); ZERO until set: keep the spec's
var _below_amount := 0.0           # 0 closed .. 1 the cloud wide open over the world far below
var _feet: Array = []              # walkers' positions this frame (bridges give under them)
var _give := { "depth": 0.0, "sigma": 46.0, "reach": 18.0 }


func air() -> SkyAir:
	return _air


## The cloud sea's drift (px/s): it eases there, so a turned wind brings the clouds round slowly.
func set_drift(d: Vector2) -> void:
	_drift_to = d


func drift() -> Vector2:
	return _drift


## Over the drop: the world far below (`tex`), laid at `anchor` (the view at its fullest), sliding `parallax` as much
## as the ground does; the cloud sea parts round it as far as `amount` (0 .. 1), `radius` across.
func set_below(_tex: Texture2D, _anchor: Vector2, _parallax: float, amount: float, _radius: float, _alpha: float = 0.92) -> void:
	_below_amount = clampf(amount, 0.0, 1.0)


func below_amount() -> float:
	return _below_amount


## Bridges that give: who is standing where this frame, and how much a foot pulls the deck down
## ({ depth, sigma, reach }: depth 0 turns it off).
func set_feet(feet: Array, give: Dictionary) -> void:
	_feet = feet
	_give = give


## How far the deck of bridge `id` dips at `s` px along it right now (tests and the director).
func bridge_dip_at(id: String, s: float) -> float:
	for b in _bridges:
		if String(b["id"]) == id:
			return LrSky.bridge_dip(s, float(b["length"]), _feet_on(b), float(_give.get("depth", 0.0)), float(_give.get("sigma", 46.0)))
	return 0.0


func _feet_on(b: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if _feet.is_empty() or float(_give.get("depth", 0.0)) <= 0.0 or float(b["reveal"]) < 0.99:
		return out
	var hw := float(b["hw"]) + float(_give.get("reach", 18.0))
	for f in _feet:
		var s := LrSky.along(f, b["a"], b["b"], hw)
		if s >= 0.0:
			out.append(s)
	return out


func _build_bridges() -> void:
	_bridges.clear()
	for b in _sky.get("bridges", []):
		var ends := SkyRealm.bridge_ends(b)
		var a: Vector2 = ends[0]
		var c: Vector2 = ends[1]
		var length := a.distance_to(c)
		var u := (c - a) / maxf(1.0, length)
		var hidden := bool(b.get("hidden", false))
		_bridges.append({
			"id": String(b.get("id", "")), "a": a, "b": c, "u": u, "n": u.orthogonal(), "hw": SkyRealm.bridge_width(b) * 0.5 - 4.0, "length": length,
			"hidden": hidden, "reveal": 1.0 if (not hidden or SkyRealm.is_open(b, _sky)) else 0.0,
		})


## 0 (not there) .. 1 (all of it) for a hidden bridge: it unspools from its head toward the far end.
func set_bridge_reveal(id: String, t: float) -> void:
	for b in _bridges:
		if String(b["id"]) == id:
			b["reveal"] = clampf(t, 0.0, 1.0)
	queue_redraw()


func bridge_reveal(id: String) -> float:
	for b in _bridges:
		if String(b["id"]) == id:
			return float(b["reveal"])
	return 1.0


## Where a bridge's far edge of unspooling has reached right now (for sparkles), or the head if hidden.
func bridge_front(id: String) -> Vector2:
	for b in _bridges:
		if String(b["id"]) == id:
			return (b["a"] as Vector2) + (b["u"] as Vector2) * float(b["length"]) * float(b["reveal"])
	return Vector2.ZERO
