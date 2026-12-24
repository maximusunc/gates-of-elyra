class_name MzMaze
extends RefCounted
## LIVING IN THE MAZE's pure rules (docs/worlds/maze.md): no nodes, state in and out. The world's director
## (mechanics/worlds/maze.gd) draws what these decide; the server hook (Server.Worlds.Maze) holds the twin of the one
## rule it also checks (`can_clip`), to the same vectors (tests/test_mz_maze.gd, server/test/maze_living_test.exs).
##
##   * THE TOPIARY: a dead end's block of hedge, clipped into a shape, grows back over `life`. Its stage from how long
##     is left: crisp, then soft, then shaggy, then an overgrown block again. It may be clipped again once it is no
##     longer crisp (`fresh`).
##   * THE HEDGE'S WEEK: the walls grow through the UTC week, the same for everyone (`week_stage`): clipped on day 0,
##     shoots, honeysuckle in bud, in flower, dog-roses, everything at once, then clipped again. `sprig_frame` says what
##     one spot on a hedge top shows on a given stage.
##   * THE TWINE: the points the server laid, sorted into strands (a fresh end starts a new strand).
##   * THE MOUNT: whether you're on its top, and whom your companion should fetch from there.

enum Stage { OVERGROWN = -1, CRISP = 0, SOFT = 1, SHAGGY = 2 }

## Sprig frames in the maze's sprigs picture (tools/threadart/maze.py).
const SHOOT := 0
const SHOOT_TALL := 1
const HONEY_BUD := 2
const HONEY := 3
const ROSE_PINK := 4
const ROSE_WHITE := 5


## A topiary's stage, from how long its clipping has left (ms; <= 0 when there is none) of `life_ms`.
static func topiary_stage(left_ms: int, life_ms: int, fresh_ms: int) -> int:
	if left_ms <= 0 or life_ms <= 0:
		return Stage.OVERGROWN
	var age := life_ms - left_ms
	if age < fresh_ms:
		return Stage.CRISP
	if float(age) < float(life_ms) * 0.6:
		return Stage.SOFT
	return Stage.SHAGGY


## Whether it may be clipped now: overgrown, or past its crisp first hours. (Server.Worlds.Maze.can_clip?/3.)
static func can_clip(left_ms: int, life_ms: int, fresh_ms: int) -> bool:
	return left_ms <= 0 or life_ms - left_ms >= fresh_ms


## The shape a clip takes: the companion's current animal if it's one the topiary knows, else the fallback.
static func shape_for(species: String, shapes: Array, fallback: String) -> String:
	return species if shapes.has(species) else fallback


## Where the hedges are in their week on UTC `day` (0 clipped .. 6 in full flower).
static func week_stage(day: int, salt: int) -> int:
	return posmod(day + salt, 7)


## A small, stable hash of a spot (deterministic on every screen).
static func mix(n: int) -> int:
	var h := (n * 73856093 + 19349663) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return h ^ (h >> 16)


## What spot `seed` on a hedge top shows on week stage `stage`: a sprig frame, or -1 (nothing there yet).
static func sprig_frame(seed: int, stage: int) -> int:
	if stage <= 0:
		return -1
	var h := mix(seed)
	var appear := 1 + h % 6           # the day of the week it first pokes up
	if stage < appear:
		return -1
	var kind := (h / 7) % 4           # 0: a shoot, 1-2: honeysuckle, 3: a dog-rose
	match kind:
		1, 2:
			if stage >= 5:
				return HONEY
			if stage >= 4:
				return HONEY_BUD
		3:
			if stage >= 5:
				return ROSE_PINK if (h / 31) % 2 == 0 else ROSE_WHITE
	return SHOOT if stage - appear < 2 else SHOOT_TALL


## Whether the hedges are flowering on this stage (the companion goes to sniff them).
static func flowering(stage: int) -> bool:
	return stage >= 4


## The twine's points ([{ by, seq, x, y, b }]) as strands per person: { by: [PackedVector2Array, ...] }, in the order
## they were laid. A point with `b` true starts a new strand (a fresh end taken at the reel).
static func strands(points: Array) -> Dictionary:
	var out: Dictionary = {}
	var r := runs(points)
	for who in r:
		var list: Array = []
		for run in r[who]:
			var pts := PackedVector2Array()
			for p in run:
				pts.append(Vector2(float(p["x"]), float(p["y"])))
			list.append(pts)
		out[who] = list
	return out


## The same, keeping each point's own dictionary: { by: [[point, ...], ...] }.
static func runs(points: Array) -> Dictionary:
	var by: Dictionary = {}
	for p in points:
		var who := String(p.get("by", ""))
		if not by.has(who):
			by[who] = []
		by[who].append(p)
	var out: Dictionary = {}
	for who in by:
		var list: Array = by[who]
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["seq"]) < int(b["seq"]))
		var found: Array = []
		var cur: Array = []
		var last_seq := -2
		for p in list:
			var s := int(p["seq"])
			# a new end, or a gap where points were gathered up: start again
			if (bool(p.get("b", false)) or s != last_seq + 1) and not cur.is_empty():
				found.append(cur)
				cur = []
			cur.append(p)
			last_seq = s
		if not cur.is_empty():
			found.append(cur)
		out[who] = found
	return out


## Whether `pos` is on the Mount's top.
static func on_mount(pos: Vector2, top: Vector2, radius: float) -> bool:
	return pos.distance_to(top) <= radius


## Whom to fetch from the Mount: of `peers` ([{ id, pos }]), the nearest to `from` who isn't already at the heart
## (further than `heart_r` from `heart`); "" when nobody is lost.
static func fetch_target(from: Vector2, heart: Vector2, heart_r: float, peers: Array) -> String:
	var best := ""
	var best_d := INF
	for p in peers:
		var pos: Vector2 = p["pos"]
		if pos.distance_to(heart) <= heart_r:
			continue
		var d := pos.distance_to(from)
		if d < best_d:
			best_d = d
			best = String(p["id"])
	return best
