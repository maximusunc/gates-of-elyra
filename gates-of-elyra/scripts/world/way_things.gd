class_name WayThings
extends RefCounted
## WHAT STANDS ABOUT, BY KIND (L-12, docs/companion-design.md, "Ways of its own"): a world's trees, stones, lamps, seats
## and so on, for a companion whose habit is about one of them. Pure: a world's spec in, "the nearest lamp to here" out.
##
## The spec knows hundreds of prop types and tree kinds; the `kinds` table in data/ways.json sorts them into a dozen by
## what's in their name. Only the kinds asked for (`watch`) are kept, in a coarse grid, so a forest of thousands costs
## nothing to a companion that cares for lamps, and next to nothing to one that sniffs at trees.

const CELL := 128.0

var _data: Dictionary = {}
var _kinds: Dictionary = {}
var _water: FishingWater = null
var _grid: Dictionary = {}        # cell -> [[kind, pos], ...]
var _watching: Array = []
var _memo: Dictionary = {}        # type -> kind
var _by_id: Dictionary = {}       # a prop you can examine -> its kind, worked out when first asked


## `kinds` is data/ways.json's table. `tide` (optional) tells water that comes and goes: (Vector2) -> bool.
func _init(data: Dictionary = {}, kinds: Dictionary = {}, tide: Callable = Callable()) -> void:
	_data = data
	_kinds = kinds
	_water = FishingWater.from_world(data)
	if tide.is_valid():
		_water.set_extra(tide)


## What kind of thing a prop type or tree kind is ("" when none): the first in the table with one of its `has` words in
## the name and none of its `not` words.
static func kind_in(type: String, kinds: Dictionary) -> String:
	for kind in kinds:
		var rule: Dictionary = kinds[kind]
		var out := false
		for word in rule.get("not", []):
			if type.contains(word):
				out = true
				break
		if out:
			continue
		for word in rule.get("has", []):
			if type.contains(word):
				return kind
	return ""


func kind_of(type: String) -> String:
	if not _memo.has(type):
		_memo[type] = kind_in(type, _kinds)
	return _memo[type]


## The kind of a thing you can examine, by its id ("" when it isn't one of the kinds).
func kind_of_id(id: String) -> String:
	if _by_id.is_empty():
		_by_id[""] = ""
		for p in _data.get("props", []):
			if bool(p.get("interactive", false)):
				_by_id[String(p.get("id", ""))] = kind_of(String(p.get("type", "")))
	return _by_id.get(id, "")


## Keep these kinds to hand (and no others).
func watch(wanted: Array) -> void:
	_watching = wanted.duplicate()
	_grid = {}
	var want := {}
	for k in wanted:
		want[k] = true
	if want.is_empty():
		return
	for p in _data.get("props", []):
		var k := kind_of(String(p.get("type", "")))
		if want.has(k):
			_put(k, WorldData.to_vec2(p["position"]))
	if want.has("tree") or want.has("flower") or want.has("bush") or want.has("stone") or want.has("log") or want.has("light") \
			or want.has("mushroom") or want.has("seat"):
		for t in _data.get("trees", []):   # [x, y, kind]: everything that grows, and in some worlds much that doesn't
			var k := kind_of(String(t[2]) if t is Array and t.size() > 2 else "tree")
			if want.has(k):
				_put(k, WorldData.to_vec2(t))
		for l in _data.get("landmarks", []):
			var k := kind_of(String(l.get("type", "tree")))
			if want.has(k):
				_put(k, WorldData.to_vec2(l["position"]))
	if want.has("seat"):
		for s in _data.get("seats", []):
			_put("seat", WorldData.to_vec2(s["at"]))
	if want.has("door"):
		for p in _data.get("portals", []):
			if p.has("position"):
				_put("door", WorldData.to_vec2(p["position"]))
		var g: Variant = _data.get("gateway")
		if g is Dictionary and (g as Dictionary).has("position"):
			_put("door", WorldData.to_vec2(g["position"]))


func watching() -> Array:
	return _watching


func _put(kind: String, at: Vector2) -> void:
	var c := Vector2i((at / CELL).floor())
	if not _grid.has(c):
		_grid[c] = []
	_grid[c].append([kind, at])


## Everything of the kinds it watches within `reach` of a point, nearest first: [{ kind, pos, d }]. With `only`, just
## those kinds. Water is the nearest point of its edge.
func near(at: Vector2, reach: float, only: Array = []) -> Array:
	var out: Array = []
	var lo := Vector2i(((at - Vector2(reach, reach)) / CELL).floor())
	var hi := Vector2i(((at + Vector2(reach, reach)) / CELL).floor())
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			for e in _grid.get(Vector2i(cx, cy), []):
				var d := at.distance_to(e[1])
				if d <= reach and (only.is_empty() or only.has(e[0])):
					out.append({ "kind": e[0], "pos": e[1], "d": d })
	if _watching.has("water") and (only.is_empty() or only.has("water")):
		var edge: Variant = water_near(at, reach)
		if edge is Vector2:
			out.append({ "kind": "water", "pos": edge, "d": at.distance_to(edge) })
	out.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	return out


## The nearest point of the water's edge within reach, or null.
func water_near(at: Vector2, reach: float) -> Variant:
	return _water.nearest_edge(at, reach) if _water != null else null


## How many things of each kind it holds (tests, the debug readout).
func counts() -> Dictionary:
	var out := {}
	for c in _grid:
		for e in _grid[c]:
			out[e[0]] = int(out.get(e[0], 0)) + 1
	return out
