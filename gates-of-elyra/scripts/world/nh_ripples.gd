class_name NhRipples
extends RefCounted
## NOCTHOLLOW: THE ANSWERING BLOOMS, the pure half (docs/worlds/nocthollow.md). When a lumen-bloom flares, the blooms
## round it answer: each one within `reach` flares in turn, `distance / speed` seconds later, so the light runs out
## through the meadow in a ring. Where two answers from DIFFERENT places (their blooms at least `apart` px from each
## other) reach the same bloom within `window` seconds of each other, that bloom is marked to turn gold: two people
## (or you and a companion) whose light met.
##
## Every screen runs the same answers from the same flares (the server already relays a touched bloom; a companion's
## brush is worked out on every screen alike), so nothing new is sent. Blooms are points, by index; neighbours come
## from a coarse grid, once per answer. No nodes.

const CELL := 64.0
const MAX_PENDING := 600

var reach := 190.0
var speed := 120.0
var window := 0.9
var apart := 80.0
var _points: Array = []          # Vector2 per bloom
var _grid: Dictionary = {}       # Vector2i -> Array[int]
var _pending: Array = []         # [{ t, i, o }], sorted by t
var _last: Dictionary = {}       # bloom -> [t, origin] of the last light that reached it


static func from_points(points: Array, r := 190.0, v := 120.0, w := 0.9, d := 80.0) -> NhRipples:
	var rp := NhRipples.new()
	rp.reach = maxf(1.0, r)
	rp.speed = maxf(1.0, v)
	rp.window = maxf(0.0, w)
	rp.apart = maxf(0.0, d)
	for p in points:
		var i := rp._points.size()
		rp._points.append(p as Vector2)
		var c := Vector2i(floori((p as Vector2).x / CELL), floori((p as Vector2).y / CELL))
		if not rp._grid.has(c):
			rp._grid[c] = []
		(rp._grid[c] as Array).append(i)
	return rp


func size() -> int:
	return _points.size()


func point(i: int) -> Vector2:
	return _points[i]


func pending() -> int:
	return _pending.size()


## The bloom `origin` flared at clock `now` (s): it is itself a light that reached it (so an answer arriving there
## soon after can meet it), and every bloom within `r` (default `reach`) is due to answer. Returns { gold, count }:
## whether the origin itself is a meeting, and how many answers were scheduled.
func start(origin: int, now: float, r := -1.0) -> Dictionary:
	if origin < 0 or origin >= _points.size():
		return { "gold": false, "count": 0 }
	var gold := _arrive(origin, now, origin)
	var rr := reach if r < 0.0 else r
	var o: Vector2 = _points[origin]
	var span := int(ceil(rr / CELL))
	var c := Vector2i(floori(o.x / CELL), floori(o.y / CELL))
	var added := 0
	for dy in range(-span, span + 1):
		for dx in range(-span, span + 1):
			for j in _grid.get(c + Vector2i(dx, dy), []):
				if j == origin:
					continue
				var d := (_points[j] as Vector2).distance_to(o)
				if d > rr or _pending.size() >= MAX_PENDING:
					continue
				_insert({ "t": now + d / speed, "i": j, "o": origin })
				added += 1
	return { "gold": gold, "count": added }


## The answers due by clock `now`, in order: [{ i, gold, o }]. Each is taken off the queue.
func due(now: float) -> Array:
	var out: Array = []
	var k := 0
	while k < _pending.size() and float(_pending[k]["t"]) <= now:
		var a: Dictionary = _pending[k]
		out.append({ "i": int(a["i"]), "gold": _arrive(int(a["i"]), float(a["t"]), int(a["o"])), "o": int(a["o"]) })
		k += 1
	if k > 0:
		_pending = _pending.slice(k)
	return out


func _arrive(i: int, t: float, origin: int) -> bool:
	var gold := false
	if _last.has(i):
		var prev: Array = _last[i]
		var po := int(prev[1])
		gold = po != origin and t - float(prev[0]) <= window \
			and (_points[po] as Vector2).distance_to(_points[origin]) >= apart
	_last[i] = [t, origin]
	return gold


func _insert(a: Dictionary) -> void:
	var t := float(a["t"])
	var k := _pending.size()
	while k > 0 and float(_pending[k - 1]["t"]) > t:
		k -= 1
	_pending.insert(k, a)
