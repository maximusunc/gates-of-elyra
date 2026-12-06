class_name RuProcession
extends RefCounted
## THE PROCESSION (docs/worlds/the-ruin.md): the Gallery of Two's carvings show the Rite, pairs walking the colonnade
## two by two. Two lanes of paired flagstones run its length. Two walkers are IN PROCESSION when both are on the
## colonnade's floor, abreast (close along it, side by side across it) and walking the same way. Worked out from
## positions every client already draws, so nothing is sent (like Dozewood's FireCircle).
##
## `cfg` is the spec's `ru_life.procession`: rect [x0, y0, x1, y1] (the floor), lanes [y, y], from_x / to_x / step
## (where the flagstone pairs lie), abreast (most px apart along it), gap [min, max] (px apart across it), speed (the
## slowest px/s that counts as walking), end_x (the far end, by the Rite carving).


## Whether `p` is on the colonnade's floor.
static func on_floor(p: Vector2, cfg: Dictionary) -> bool:
	var r: Array = cfg.get("rect", [0, 0, 0, 0])
	return p.x >= float(r[0]) and p.x <= float(r[2]) and p.y >= float(r[1]) and p.y <= float(r[3])


## Whether two walkers (positions and velocities) are in procession: 0 if not, else the way they walk (+1 east,
## toward the Rite carving; -1 west).
static func abreast(a: Vector2, av: Vector2, b: Vector2, bv: Vector2, cfg: Dictionary) -> int:
	if not on_floor(a, cfg) or not on_floor(b, cfg):
		return 0
	if absf(a.x - b.x) > float(cfg.get("abreast", 44)):
		return 0
	var gap: Array = cfg.get("gap", [22, 96])
	var across := absf(a.y - b.y)
	if across < float(gap[0]) or across > float(gap[1]):
		return 0
	var slow := float(cfg.get("speed", 14))
	if absf(av.x) < slow or absf(bv.x) < slow or signf(av.x) != signf(bv.x):
		return 0
	return int(signf(av.x))


## Every pair in procession among `walkers` ([{ pos, vel }]): [[i, j, way], ...], each walker in at most one pair (the
## nearest that qualifies), in order.
static func pairs(walkers: Array, cfg: Dictionary) -> Array:
	var out: Array = []
	var used := {}
	for i in walkers.size():
		if used.has(i):
			continue
		var best := -1
		var best_way := 0
		var best_d := INF
		for j in range(i + 1, walkers.size()):
			if used.has(j):
				continue
			var w: Dictionary = walkers[i]
			var o: Dictionary = walkers[j]
			var way := abreast(w["pos"], w["vel"], o["pos"], o["vel"], cfg)
			var d := (w["pos"] as Vector2).distance_to(o["pos"])
			if way != 0 and d < best_d:
				best = j
				best_way = way
				best_d = d
		if best >= 0:
			used[i] = true
			used[best] = true
			out.append([i, best, best_way])
	return out


## How many flagstone pairs there are, and which pair is under `x` (-1 off the ends).
static func stone_count(cfg: Dictionary) -> int:
	var step := maxf(1.0, float(cfg.get("step", 40)))
	return int(floor((float(cfg.get("to_x", 0)) - float(cfg.get("from_x", 0))) / step)) + 1


static func stone_at(x: float, cfg: Dictionary) -> int:
	var step := maxf(1.0, float(cfg.get("step", 40)))
	var i := int(round((x - float(cfg.get("from_x", 0))) / step))
	return i if i >= 0 and i < stone_count(cfg) else -1


## Where flagstone pair `i`'s stone in lane `lane` lies.
static func stone_pos(i: int, lane: int, cfg: Dictionary) -> Vector2:
	var lanes: Array = cfg.get("lanes", [0, 0])
	return Vector2(float(cfg.get("from_x", 0)) + float(i) * float(cfg.get("step", 40)), float(lanes[clampi(lane, 0, 1)]))


## The lane `y` is walking in (0 or 1), or -1 if it's off both by more than `slack`.
static func lane_of(y: float, cfg: Dictionary, slack := 20.0) -> int:
	var lanes: Array = cfg.get("lanes", [0, 0])
	var best := -1
	var best_d := slack
	for i in lanes.size():
		var d := absf(y - float(lanes[i]))
		if d <= best_d:
			best = i
			best_d = d
	return best


## Whether a walker going `way` at `x` has reached the far end (the Rite carving, east).
static func at_end(x: float, way: int, cfg: Dictionary) -> bool:
	return way > 0 and x >= float(cfg.get("end_x", 0))


## Where a companion keeps abreast of you in the other lane: level with you, in the lane you're not in.
static func abreast_spot(you: Vector2, your_lane: int, cfg: Dictionary) -> Vector2:
	var lanes: Array = cfg.get("lanes", [0, 0])
	var other := float(lanes[1 - clampi(your_lane, 0, 1)])
	var r: Array = cfg.get("rect", [0, 0, 0, 0])
	return Vector2(clampf(you.x, float(r[0]), float(r[2])), other)
