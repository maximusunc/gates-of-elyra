class_name Solids
extends RefCounted
## Barriers as pure logic: the world's solid things as a list of circles, plus a
## resolver that keeps a moving body out of them and inside the map. No nodes, no
## physics engine — just geometry in, geometry out — so it's unit-testable, runs
## headless, and could later enforce the same collision on a server. The presentation
## layer (player/companion) calls resolve() right after its manual move; the companion
## *brain* never sees any of this.

## Built-in "solid" prop types and their blocking radii. Tall things block; flat,
## walk-over things (flowers, mushrooms, chime_stone, basin) are simply absent here.
## A prop can override via "solid"/"collision_radius" in the world spec.
const SOLID_TYPES := {
	"bench": 11.0,
	"signpost": 7.0,
	"lantern": 6.0,
	"crystal": 9.0,
	"log": 13.0,
	"berry_bush": 9.0,
}


const ROCK_OVER := Vector2(20, 0)      # how far over a turned rock goes


## Build the full list of solid circles [{ center: Vector2, radius: float }] from the
## world data: hand-placed trees + the border ring, great-tree landmarks, the tall
## props, and (optionally) ponds. `border_pts` is the world's border treeline, generated
## SERVER-SIDE now (Server.WorldBorder) and shipped in the spec as "border_trees" — the
## client draws and collides against those authoritative points rather than generating them.
## cfg is the world spec's "collision" block.
static func build(world_data: Dictionary, border_pts: Array, cfg: Dictionary) -> Array:
	var solids: Array = []
	var tree_r := float(cfg.get("tree_radius", 7.0))
	var great_r := float(cfg.get("great_tree_radius", 16.0))
	var pond_blocks := bool(cfg.get("pond_blocks", true))
	var organic := PondShape.organic_in(world_data)

	# A tree KIND may have its own radius (the collision block's "kind_radius": a lamp post is thinner than a
	# palm in its planter); every other tree blocks with tree_radius. A radius of 0 does not block at all.
	var kind_r: Dictionary = cfg.get("kind_radius", {})
	for t in world_data.get("trees", []):
		var r := tree_r
		if t is Array and t.size() > 2 and kind_r.has(String(t[2])):
			r = float(kind_r[String(t[2])])
		if r > 0.0:
			solids.append({ "center": WorldData.to_vec2(t), "radius": r })
	for p in border_pts:
		solids.append({ "center": p as Vector2, "radius": tree_r })
	for lm in world_data.get("landmarks", []):
		solids.append({ "center": WorldData.to_vec2(lm["position"]), "radius": great_r })
	for it in world_data.get("props", []):
		var type := String(it.get("type", ""))
		if not bool(it.get("solid", SOLID_TYPES.has(type))):
			continue
		# (a prop that fills a doorway, a Ruin's ward door, blocks with its footprint instead of a circle)
		if it.has("collision_rect"):
			solids.append_array(rect_solids(it["collision_rect"]))
			continue
		var r := float(it.get("collision_radius", SOLID_TYPES.get(type, 8.0)))
		solids.append({ "center": WorldData.to_vec2(it["position"]), "radius": r })
	# A hunt's rocks, where they are big enough to be in the way ("rock_radius"). One that has been turned over ("rocks_over") lies beside where it was.
	var rock_r := float(cfg.get("rock_radius", 0.0))
	for i in (world_data.get("rocks", []).size() if rock_r > 0.0 else 0):
		solids.append({ "center": WorldData.to_vec2(world_data["rocks"][i]) + (ROCK_OVER if world_data.get("rocks_over", {}).has(i) else Vector2.ZERO), "radius": rock_r })
	if pond_blocks:
		if world_data.has("pond"):
			solids.append(_pond_solid(world_data["pond"], organic))
		for pd in world_data.get("ponds", []):
			solids.append(_pond_solid(pd, organic))
	# Hedge walls (the maze): each is a SEGMENT solid — a line from "from" to "to" with a
	# half-thickness radius (a capsule). resolve() pushes bodies off the nearest point of the
	# segment, so one entry blocks a whole long hedge run rather than a string of circles.
	# A souk's WALLS (the Bazaar's lane) are the same kind of segment solid as the maze's hedges.
	# A world's FENCES (Farmeadow's) are the same segments with nothing drawn for them: the fence you see is a
	# row of upright panels (tree kinds), and this is what actually stops you between them.
	for h in world_data.get("hedges", []) + world_data.get("walls", []) + world_data.get("fences", []):
		solids.append({
			"a": WorldData.to_vec2(h["from"]),
			"b": WorldData.to_vec2(h["to"]),
			"radius": float(h.get("thickness", 28.0)) * 0.5,
		})
	# Brick BUILDINGS and solid plates (Clickton): a footprint rect becomes a stack of segment solids
	# (see rect_solids), so everything that already understands segments (the resolver, the nav grid)
	# understands a building.
	# (An arch has `solid_rects`, just its legs, so the opening between them can be walked through.)
	for b in world_data.get("buildings", []):
		if b.has("solid_rects"):
			for r in b["solid_rects"]:
				solids.append_array(rect_solids(r))
		else:
			solids.append_array(rect_solids(b["rect"]))
	for pl in world_data.get("plates", []):
		if bool(pl.get("solid", false)):
			solids.append_array(rect_solids(pl["rect"]))
	# A sky-island world (Loftreach): every island's edge is a fence, bridges cut gaps in it (see SkyRealm).
	if world_data.has("sky"):
		solids.append_array(SkyRealm.solids(world_data["sky"]))
	# A floating plaza (Lingerlong): the outline of its floors and pool is a fence, and past it is sky (PlazaRealm).
	if world_data.has("plaza"):
		solids.append_array(PlazaRealm.solids(world_data["plaza"]))
	return solids


## A footprint [x, y, w, h] as segment solids: horizontal capsules of radius RECT_R stacked down the
## rect, at most RECT_STEP apart, so they cover it edge to edge (its corners round off by RECT_R).
const RECT_R := 10.0
const RECT_STEP := 20.0

static func rect_solids(rect: Array) -> Array:
	var x := float(rect[0])
	var y := float(rect[1])
	var w := float(rect[2])
	var h := float(rect[3])
	var out: Array = []
	var r := minf(RECT_R, minf(w, h) * 0.5)
	var rows := maxi(1, ceili((h - 2.0 * r) / RECT_STEP) + 1)
	var span := h - 2.0 * r
	for i in rows:
		var cy := y + r + (span * float(i) / float(rows - 1) if rows > 1 else span * 0.5)
		out.append({ "a": Vector2(x + r, cy), "b": Vector2(x + w - r, cy), "radius": r })
	return out


## A pond blocks along its drawn bank, not a circle: the solid carries the bank's `shore_seed` (see
## PondShape), and reach() reads its radius in the direction of whoever is pushing against it. A soft
## world's water is truly round, so its ponds stay plain circles.
static func _pond_solid(pond: Dictionary, organic: bool) -> Dictionary:
	var c := WorldData.to_vec2(pond["center"])
	var s := { "center": c, "radius": float(pond["radius"]) }
	if organic:
		s["shore_seed"] = PondShape.seed_for(c)
	return s


## How far solid `s` reaches out from its nearest point toward `p`: its radius, except for a pond, whose
## wobbly bank is nearer or farther from its centre depending on the direction you come at it from.
static func reach(s: Dictionary, p: Vector2) -> float:
	if s.has("shore_seed"):
		return PondShape.radius_toward(p, s["center"], float(s["radius"]), float(s["shore_seed"]))
	return float(s["radius"])


## The most solid `s` ever reaches from its nearest point (for bounding boxes).
static func max_reach(s: Dictionary) -> float:
	return PondShape.max_radius(float(s["radius"])) if s.has("shore_seed") else float(s["radius"])


## The point of solid `s` nearest to `p` — the blocking point a body is pushed away from.
## Circle solids carry a "center"; segment solids (hedges) carry "a"/"b", and for those the
## blocking point is the closest point on the segment. The ONE definition of the solid-dict
## shape, shared by the resolver here and by NavGrid's rasterizer — so a new solid shape
## can't silently mean different things to collision and to routing.
static func nearest_point(s: Dictionary, p: Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(p, s["a"], s["b"]) if s.has("a") else s["center"]


## Move a body by `step`, a little at a time, so that one long step (a frame that took too long) can't carry it through a wall.
## An ordinary step is one resolve, as ever.
const STRIDE := 6.0

static func walk(from: Vector2, step: Vector2, radius: float, solids: Array, bounds: Rect2, margin: float) -> Vector2:
	var n := clampi(ceili(step.length() / STRIDE), 1, 64)
	var p := from
	for i in n:
		p = resolve(p + step / n, radius, solids, bounds, margin)
	return p


## Keep a body of the given radius inside `bounds` and out of every solid. Clamps to
## the map edge, then pushes out of any overlapping circle (a couple of passes for
## corner stability). Only the into-the-obstacle component is corrected, so motion
## along a surface survives — i.e. you slide along walls and around trunks.
static func resolve(pos: Vector2, radius: float, solids: Array, bounds: Rect2, margin: float) -> Vector2:
	var r := radius + margin
	var p := pos
	p = _clamp_bounds(p, r, bounds)
	# A big world (the Vale's wood: thousands of trunks) is searched through a grid of the solids near you; a
	# small one is simply walked, exactly as it always was.
	var big := solids.size() >= INDEX_FROM
	for _pass in 2:
		for s in (_near(solids, p, r + 4.0) if big else solids):
			var center := nearest_point(s, p)
			var min_dist := r + reach(s, p)
			var d := p - center
			var dist := d.length()
			if dist < min_dist:
				if dist < 0.0001:
					d = Vector2.UP
					dist = 0.0001
				p = center + d / dist * min_dist
		p = _clamp_bounds(p, r, bounds)
	return p


# --- the grid for big lists ---------------------------------------------------------------------------------
# A solids list is never edited in place (a change builds a new one, Solids.build), so a grid is kept per list
# (by identity) and built the first time that list is resolved against. A few lists are kept: the player, the
# companion and the wild pals share one, and a rebuild leaves the old one to drop out.
const INDEX_FROM := 160
const INDEX_CELL := 64.0
const INDEX_KEEP := 3
static var _indexes: Array = []   # [[solids, size, cells: Dictionary(Vector2i -> PackedInt32Array)], ...]


## The solids that could touch a body of radius `r` at `p`, from the list's grid (each solid is filed under
## every cell its reach covers, so the cells under the body's own box are enough). In list order, no repeats.
static func _near(solids: Array, p: Vector2, r: float) -> Array:
	var cells := _index_for(solids)
	var c0 := Vector2i(floori((p.x - r) / INDEX_CELL), floori((p.y - r) / INDEX_CELL))
	var c1 := Vector2i(floori((p.x + r) / INDEX_CELL), floori((p.y + r) / INDEX_CELL))
	if c0 == c1:
		var only: Variant = cells.get(c0)
		var out: Array = []
		if only != null:
			for i in only as PackedInt32Array:
				out.append(solids[i])
		return out
	var ids := {}
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var cell: Variant = cells.get(Vector2i(cx, cy))
			if cell != null:
				for i in cell as PackedInt32Array:
					ids[i] = true
	var keys := ids.keys()
	keys.sort()
	var res: Array = []
	for i in keys:
		res.append(solids[i])
	return res


static func _index_for(solids: Array) -> Dictionary:
	for entry in _indexes:
		if is_same(entry[0], solids) and int(entry[1]) == solids.size():
			return entry[2]
	var cells := {}
	for i in solids.size():
		var s: Dictionary = solids[i]
		var box: Rect2
		if s.has("a"):
			box = Rect2(s["a"], Vector2.ZERO).expand(s["b"])
		else:
			box = Rect2(s["center"], Vector2.ZERO)
		box = box.grow(max_reach(s) + 1.0)
		for cy in range(floori(box.position.y / INDEX_CELL), floori(box.end.y / INDEX_CELL) + 1):
			for cx in range(floori(box.position.x / INDEX_CELL), floori(box.end.x / INDEX_CELL) + 1):
				var k := Vector2i(cx, cy)
				if not cells.has(k):
					cells[k] = PackedInt32Array()
				var arr: PackedInt32Array = cells[k]
				arr.append(i)
				cells[k] = arr
	_indexes.push_front([solids, solids.size(), cells])
	if _indexes.size() > INDEX_KEEP:
		_indexes.resize(INDEX_KEEP)
	return cells


static func _clamp_bounds(p: Vector2, r: float, bounds: Rect2) -> Vector2:
	return Vector2(
		clampf(p.x, bounds.position.x + r, bounds.end.x - r),
		clampf(p.y, bounds.position.y + r, bounds.end.y - r))
