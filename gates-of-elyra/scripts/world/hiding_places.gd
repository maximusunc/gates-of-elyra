class_name HidingPlaces
extends RefCounted
## WHERE IT CAN HIDE (L-14, docs/companion-design.md, "It tries things on you"): the trees in a world that a companion
## standing behind them can't be seen for. Pure: a world's spec in, "somewhere to hide near here" out.
##
## data/cover.json has, for every kind of tree and each of its pictures, how far behind the trunk that is, and how far it
## then has to lean out for its face to show (tools/gen_cover.py measures the pictures; nothing reads one while you play).

const CELL := 128.0
const TABLE := "res://data/cover.json"

static var _table: Dictionary = {}

var _grid: Dictionary = {}      # cell -> [{ foot, spot, lean, tree }]
var _count := 0
var _stands: Callable           # (number of the tree in the spec's list) -> bool: not felled
var _clear: Callable            # (Vector2) -> bool: nothing else stands there


## `stands` and `clear` are optional: whether a tree is still up, and whether a companion could stand at a spot.
func _init(data: Dictionary = {}, stands: Callable = Callable(), clear: Callable = Callable()) -> void:
	_stands = stands
	_clear = clear
	if _table.is_empty():
		_table = WorldData.load_json(TABLE)
	var view: Variant = data.get("view", {})
	if view is Dictionary and String((view as Dictionary).get("projection", "")) == "perspective":
		return   # from among them, no tree hides anything for long
	var kinds: Dictionary = _table.get(String(data.get("world_id", "")), {})   # every player's home says just "home"
	if kinds.is_empty():
		return
	var trees: Array = data.get("trees", [])
	for i in trees.size():
		var t: Array = trees[i]
		_put(WorldData.to_vec2(t), kinds.get(String(t[2]) if t.size() > 2 else "tree", []), i)
	for l in data.get("landmarks", []):
		_put(WorldData.to_vec2(l["position"]), kinds.get(String(l.get("type", "great_tree")), []), -1)


func _put(foot: Vector2, hides: Array, tree: int) -> void:
	if hides.is_empty():
		return
	var h: Variant = hides[WorldData.variant_at(foot, hides.size())]
	if not (h is Array):
		return   # this one of its pictures is too thin
	var c := Vector2i((foot / CELL).floor())
	if not _grid.has(c):
		_grid[c] = []
	_grid[c].append({ "foot": foot, "spot": foot - Vector2(0.0, float(h[0])), "lean": float(h[1]), "tree": tree })
	_count += 1


## Every place to hide within `reach` of a point: [{ foot (of the tree), spot (where to stand), lean }], in no order.
func near(at: Vector2, reach: float) -> Array:
	var out: Array = []
	var lo := Vector2i(((at - Vector2(reach, reach)) / CELL).floor())
	var hi := Vector2i(((at + Vector2(reach, reach)) / CELL).floor())
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			for h in _grid.get(Vector2i(cx, cy), []):
				if at.distance_to(h["spot"]) <= reach:
					out.append(h)
	return out


## Whether it can really go there just now: the tree hasn't been felled, and nothing else stands in the way.
func open(h: Dictionary) -> bool:
	if int(h["tree"]) >= 0 and _stands.is_valid() and not bool(_stands.call(int(h["tree"]))):
		return false
	return not _clear.is_valid() or bool(_clear.call(h["spot"]))


func size() -> int:
	return _count
