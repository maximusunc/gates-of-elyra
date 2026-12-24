extends RefCounted
## One small part of Thimblewick for trying it in real 3D: the path up to the fence and the gap with the red cotton. The live world's
## fixture, cut down to it. What stands in the way is the spec's own `trees`, so walking and routes work as ever.

const AntSpec := preload("res://tools/antart/demo/ant_spec.gd")
const PATH := [Vector2(470, 60), Vector2(560, -190), Vector2(612, -350), Vector2(575, -480), Vector2(630, -600), Vector2(636, -705)]
const GAP := Vector2(636, -700)
const REEL := Vector2(556, -640)
const START := Vector2(606, -385)
const AREA := Rect2(240, -1000, 800, 760)


static func patched() -> Dictionary:
	var spec := AntSpec.patched()
	var trees := []
	for t in spec["trees"]:
		if String(t[2]) == "picket" and absf(float(t[0]) - GAP.x) < 640.0:
			trees.append(t)
	trees.append([REEL.x, REEL.y, "reel"])
	var r := RandomNumberGenerator.new()
	r.seed = 23
	var all := AREA.grow(230.0)
	var put: Array[Vector2] = []
	for i in 2600:
		var at := Vector2(r.randf_range(all.position.x, all.end.x), r.randf_range(all.position.y, all.end.y))
		if clear(at):
			continue
		var kind: String = ["grass", "grass", "grass", "grass", "clover", "clover", "clover", "daisy", "cosmos", "grass"][r.randi() % 10]
		if r.randi() % 60 == 0:
			kind = "dandelion"
		var apart := 36.0 if kind == "grass" else 46.0
		if put.any(func(p: Vector2) -> bool: return p.distance_squared_to(at) < apart * apart):
			continue
		put.append(at)
		trees.append([roundf(at.x), roundf(at.y), kind])
	spec["trees"] = trees
	spec["bounds"] = { "min": [AREA.position.x, AREA.position.y], "max": [AREA.end.x, AREA.end.y] }
	spec["border"] = { "ring": false }
	spec["border_trees"] = []
	spec["ponds"] = []
	spec["landmarks"] = []
	spec["portals"] = []
	spec["seats"] = []
	spec["regions"] = []
	spec["player_spawn"] = [START.x, START.y]
	spec["companion_spawn"] = [START.x + 26, START.y - 12]
	spec["art"].erase("actor_look")
	spec["view"] = { "projection": "perspective", "camera": { "lens": 180, "height": 27, "back": 104, "pitch_deg": 0, "shift": 26, "far": 1000 },
		"linger_camera": { "height": 20, "back": 92, "pitch_deg": 0, "shift": 26, "far": 1000 }, "sky": {}, "backdrop": {} }
	return spec


static func off(p: Vector2, line: Array) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return best


## Where nothing tall grows: the path, along both feet of the fence, and where your companion goes beyond it.
static func clear(p: Vector2) -> bool:
	if off(p, PATH) < 46.0 or absf(p.y - GAP.y) < 34.0 or p.distance_to(REEL) < 40.0:
		return true
	return off(p, [Vector2(636, -700), Vector2(640, -745), Vector2(716, -810)]) < 52.0
