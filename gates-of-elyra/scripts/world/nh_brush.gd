class_name NhBrush
extends RefCounted
## NOCTHOLLOW: which lumen-blooms a companion brushes past (docs/worlds/nocthollow.md). A companion trotting through
## the blooms lights them, the way a hand does, but only now and then: a bloom brushed once rests `cooldown` seconds
## before it lights for a companion again. Pure: the blooms are points (by index), lookups go through a coarse grid
## so a touch costs a few dictionary reads however many blooms the world has. No nodes.

const CELL := 64.0

var radius := 12.0
var cooldown := 25.0
var _points: Array = []          # Vector2 per bloom
var _grid: Dictionary = {}       # Vector2i -> Array[int]
var _last: Dictionary = {}       # bloom index -> clock (s) it last lit for a companion


static func from_points(points: Array, r := 12.0, rest := 25.0) -> NhBrush:
	var b := NhBrush.new()
	b.radius = maxf(1.0, r)
	b.cooldown = maxf(0.0, rest)
	for p in points:
		b._add(p as Vector2)
	return b


func _add(p: Vector2) -> void:
	var i := _points.size()
	_points.append(p)
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not _grid.has(c):
		_grid[c] = []
	(_grid[c] as Array).append(i)


func size() -> int:
	return _points.size()


## The blooms a companion at `p` brushes at clock `now` (s), lit now: each within `radius`, rested since it last lit.
## They're marked, so asking again straight away gives [].
func touch(p: Vector2, now: float) -> Array:
	var out: Array = []
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for i in _grid.get(c + Vector2i(dx, dy), []):
				if (_points[i] as Vector2).distance_to(p) > radius:
					continue
				if _last.has(i) and now - float(_last[i]) < cooldown:
					continue
				_last[i] = now
				out.append(i)
	out.sort()
	return out
