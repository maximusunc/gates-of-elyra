class_name PlantRules
extends RefCounted
## THE PLANT TOOLS' rules (shears, picking pole, tap and pail, watering can), pure: what in a world can be snipped, shaken or
## tapped, and where the little tufts come up today. The data is data/plants.json; the server has a copy and its own twin of
## these rules (Server.Plants), held to the same vectors (tests/world_fixtures/plant_vectors.json). Keep the two in step.
##
## A NODE is what's cut: "t<i>" (the spec's tree i), "g<day>_<cx>_<cy>" (a tuft) or a prop's id. No nodes (the Godot kind).

const PATH := "res://data/plants.json"
const MASK := 0xFFFFFFFF
# Tree kinds that aren't wood (keep in step with Server.Harvest's @not_wood).
const NOT_WOOD := ["picket", "grass", "clover", "daisy", "poppy", "cosmos", "dandelion", "foxglove", "bluebell",
	"crystal_spire", "bell_flower", "spore_stalk", "bubble_stalk", "lolli", "gumdrop", "pillar", "mound", "fungus",
	"gw_spire", "gw_hill", "gw_boulder"]

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = WorldData.load_json(PATH)
	return _cfg


static func world_of(core: Dictionary) -> String:
	return String(core.get("world_id", ""))


## FNV-1a, stirred: the same number here and on the server.
static func stir(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & MASK
	h ^= h >> 15
	h = (h * 0x2C1B3C6D) & MASK
	return h ^ (h >> 12)


# ── tufts ──

## Today's tufts in a world: [{ id, x, y, kind }] ([] where there are none).
static func tufts(core: Dictionary, day: int) -> Array:
	var out: Array = []
	var w: Variant = (config()["tufts"]["worlds"] as Dictionary).get(world_of(core))
	var b: Variant = core.get("bounds")
	if not (w is Dictionary) or not (b is Dictionary):
		return out
	var cell := int(w["cell"])
	for cy in ceili((float(b["max"][1]) - float(b["min"][1])) / cell):
		for cx in ceili((float(b["max"][0]) - float(b["min"][0])) / cell):
			var t := tuft(core, day, cx, cy)
			if not t.is_empty():
				out.append(t)
	return out


## The tuft in one cell today, or {}.
static func tuft(core: Dictionary, day: int, cx: int, cy: int) -> Dictionary:
	var w: Dictionary = config()["tufts"]["worlds"][world_of(core)]
	var cell := int(w["cell"])
	var kinds: Array = w["kinds"]
	for n in 4:
		var key := "%s|%d|%d|%d|%d" % [world_of(core), day, cx, cy, n]
		var x := int(float(core["bounds"]["min"][0])) + cx * cell + stir(key + "|x") % cell
		var y := int(float(core["bounds"]["min"][1])) + cy * cell + stir(key + "|y") % cell
		if _open(core, x, y):
			return { "id": "g%d_%d_%d" % [day, cx, cy], "x": x, "y": y, "kind": String(kinds[stir(key + "|k") % kinds.size()]) }
	return {}


# Whether a tuft may stand at (x, y): in the world, on the ground, clear of everything that matters.
static func _open(core: Dictionary, x: int, y: int) -> bool:
	var b: Dictionary = core["bounds"]
	if not (x > float(b["min"][0]) + 40 and x < float(b["max"][0]) - 40 and y > float(b["min"][1]) + 40 and y < float(b["max"][1]) - 40):
		return false
	if not _clear([core.get("player_spawn")], x, y, 80) or not _clear(_at(core.get("portals")), x, y, 60):
		return false
	if not _clear([(core.get("secret", {}) as Dictionary).get("position")], x, y, 200):
		return false
	var ponds: Array = (core.get("ponds", []) as Array).duplicate()
	if core.get("pond") is Dictionary:
		ponds.append(core["pond"])
	for p in ponds:
		var c: Array = p.get("center", [])
		if c.size() == 2:
			var r := float(p.get("radius", 0)) + 18
			if (float(c[0]) - x) * (float(c[0]) - x) + (float(c[1]) - y) * (float(c[1]) - y) <= r * r:
				return false
	var river: Variant = core.get("river")
	if river is Dictionary and (river as Dictionary).get("rect") is Array:
		var rc: Array = river["rect"]
		if x > float(rc[0]) - 10 and x < float(rc[0]) + float(rc[2]) + 10 and y > float(rc[1]) - 10 and y < float(rc[1]) + float(rc[3]) + 10:
			return false
	if not _clear(core.get("no_tufts", []), x, y, 30):      # (a world's own say: a brook that only its drawing knows of)
		return false
	if not _clear(core.get("trees", []), x, y, 30) or not _clear(_at(core.get("landmarks")), x, y, 90):
		return false
	if not _clear(_at(core.get("props")), x, y, 40) or not _clear(_at(core.get("pickups")), x, y, 30):
		return false
	for p in core.get("paths", []):
		if not (p is Dictionary and p.has("from") and p.has("to")):
			continue
		var ax := float(p["from"][0])
		var ay := float(p["from"][1])
		var dx := float(p["to"][0]) - ax
		var dy := float(p["to"][1]) - ay
		var len2 := dx * dx + dy * dy
		var t := clampf(((x - ax) * dx + (y - ay) * dy) / len2, 0.0, 1.0) if len2 > 0 else 0.0
		var ex := ax + dx * t - x
		var ey := ay + dy * t - y
		if ex * ex + ey * ey <= 22 * 22:
			return false
	return _ground(core.get("sky"), x, y)


static func _at(list: Variant) -> Array:
	var out: Array = []
	if list is Array:
		for e in list:
			if e is Dictionary and e.has("position"):
				out.append(e["position"])
	return out


static func _clear(points: Array, x: int, y: int, r: int) -> bool:
	for p in points:
		if p is Array and (p as Array).size() >= 2:
			var dx := float(p[0]) - x
			var dy := float(p[1]) - y
			if dx * dx + dy * dy <= r * r:
				return false
	return true


# A sky world: on an island, with a little turf to spare on every side.
static func _ground(sky: Variant, x: int, y: int) -> bool:
	if not (sky is Dictionary and (sky as Dictionary).has("islands")):
		return true
	for o in [[0, 0], [20, 0], [-20, 0], [0, 20], [0, -20]]:
		var found := false
		for i in sky["islands"]:
			if _inside(i.get("poly", []), float(x + o[0]), float(y + o[1])):
				found = true
				break
		if not found:
			return false
	return true


static func _inside(poly: Array, x: float, y: float) -> bool:
	if poly.is_empty():
		return false
	var inside := false
	var last: Array = poly[poly.size() - 1]
	for a in poly:
		var ax := float(a[0])
		var ay := float(a[1])
		var by := float(last[1])
		if (ay > y) != (by > y) and x < (float(last[0]) - ax) * (y - ay) / (by - ay) + ax:
			inside = not inside
		last = a
	return inside


# ── what each tool can work on ──

## Everything here the shears can cut today: [{ node, pos, give, of: "tree" | "prop" | "tuft", kind }].
static func cuttable(core: Dictionary, day: int) -> Array:
	var out: Array = []
	var s: Dictionary = config()["shears"]
	if world_of(core) in (s["worlds_off"] as Array):
		return out
	var trees: Array = core.get("trees", [])
	for i in trees.size():
		var t: Array = trees[i]
		var kind := String(t[2]) if t.size() > 2 else "tree"
		if s["trees"].has(kind):
			out.append({ "node": "t%d" % i, "pos": WorldData.to_vec2(t), "give": s["trees"][kind], "of": "tree", "kind": kind })
	for p in core.get("props", []):
		if p is Dictionary and s["props"].has(String(p.get("type", ""))) and String(p.get("id", "")) != "":
			out.append({ "node": String(p["id"]), "pos": WorldData.to_vec2(p["position"]), "give": s["props"][p["type"]], "of": "prop", "kind": String(p["type"]) })
	for g in tufts(core, day):
		out.append({ "node": g["id"], "pos": Vector2(g["x"], g["y"]), "give": config()["tufts"]["gives"][g["kind"]], "of": "tuft", "kind": g["kind"] })
	return out


## Whether a world lets its trees be shaken for what falls, and tapped for syrup: each on unless its spec says `"shaking": false` or
## `"tapping": false`. Neither has anything to do with the axe (`"chopping"`, HarvestDirector).
static func shaking(core: Dictionary) -> bool:
	return core.get("shaking", true) != false


static func tapping(core: Dictionary) -> bool:
	return core.get("tapping", true) != false


## Every tree the picking pole can hook here: [{ tree: index, pos }].
static func shakeable(core: Dictionary) -> Array:
	var out: Array = []
	if not shaking(core):
		return out
	var skip: Array = config()["shake"]["skip"]
	var trees: Array = core.get("trees", [])
	for i in trees.size():
		var t: Array = trees[i]
		var kind := String(t[2]) if t.size() > 2 else "tree"
		if not (kind in NOT_WOOD or kind in skip or kind.begins_with("ru_") or kind.begins_with("ll_")):
			out.append({ "tree": i, "pos": WorldData.to_vec2(t) })
	return out


## Every big old tree a pail can hang on here: [{ node, pos, great }].
static func tappable(core: Dictionary) -> Array:
	var out: Array = []
	var tap: Dictionary = config()["tap"]
	if not tapping(core):
		return out
	var kinds: Array = (tap["kinds"] as Array) + ((tap["kinds_in"] as Dictionary).get(world_of(core), []) as Array)
	var trees: Array = core.get("trees", [])
	for i in trees.size():
		var t: Array = trees[i]
		if t.size() > 2 and String(t[2]) in kinds:
			out.append({ "node": "t%d" % i, "pos": WorldData.to_vec2(t), "great": false })
	var lms: Array = core.get("landmarks", [])
	for i in lms.size():
		if String(lms[i].get("type", "great_tree")) in (tap["great"] as Array):
			out.append({ "node": "l%d" % i, "pos": WorldData.to_vec2(lms[i]["position"]), "great": true })
	return out
