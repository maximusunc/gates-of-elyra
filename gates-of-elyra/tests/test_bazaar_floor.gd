class_name TestBazaarFloor
## Walks the Bazaar through the game's OWN collision (Solids, from the world's fixture), from where you arrive: every shop's counter, the
## great arch, the way home, every seat and the secret at the end of the alley can be got to, and nobody gets off the edge. The layout tool
## has its own check, but it can't see a fence the generator put across a doorway by mistake: one stood across the alley until 2026-12-26.

const STEP := 2.0           # (fine enough for the gap between a tea table and the wall)
const EXAMINE := 40.0     # well within reach of a thing you examine


static func run_all() -> int:
	print("TestBazaarFloor")
	var fails := 0
	var data := WorldData.load_json("res://tests/world_fixtures/bazaar.json")
	var cfg: Dictionary = data["collision"]
	var solids := Solids.build(data, [], cfg)
	var bounds := WorldData.bounds_rect(data)
	var body := float(cfg["body_radius"])
	var margin := float(cfg["margin"])
	var start := Vector2i((WorldData.to_vec2(data["player_spawn"]) / STEP).round())
	var seen := { start: true }
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if seen.has(n):
				continue
			var p := Vector2(n) * STEP
			if Solids.resolve(p, body, solids, bounds, margin).distance_to(p) < 0.01:
				seen[n] = true
				queue.append(n)
	var goals := { "the secret": [WorldData.to_vec2(data["secret"]["position"]), EXAMINE] }
	for s: Dictionary in data["shops"]:
		goals["the shop '%s'" % s["id"]] = [WorldData.to_vec2(s["at"]), 14.0]
	for s: Dictionary in data["seats"]:
		goals["the seat '%s'" % s["id"]] = [WorldData.to_vec2(s["off"]), 14.0]
	for q: Dictionary in data["portals"]:
		goals["the way home"] = [WorldData.to_vec2(q["position"]), 22.0]
	for q: Dictionary in data["props"]:
		if q.get("interactive", false):
			goals["'%s'" % q["id"]] = [WorldData.to_vec2(q["position"]), 60.0]
	var missed := PackedStringArray()
	for g: String in goals:
		if not _near(seen, goals[g][0], goals[g][1]):
			missed.append(g)
	fails += _ok(missed.is_empty(), "everything in the Bazaar can be walked to (%d places)%s" % [goals.size(), "" if missed.is_empty() else ": not " + ", ".join(missed)])
	var size := Rect2(Vector2(start) * STEP, Vector2.ZERO)
	for c: Vector2i in seen:
		size = size.expand(Vector2(c) * STEP)
	fails += _ok(bounds.grow(-20.0).encloses(size), "and nobody can walk off its edge")
	return fails


static func _near(seen: Dictionary, at: Vector2, r: float) -> bool:
	var c := Vector2i((at / STEP).round())
	var n := ceili(r / STEP)
	for x in range(-n, n + 1):
		for y in range(-n, n + 1):
			if seen.has(c + Vector2i(x, y)) and (Vector2(c + Vector2i(x, y)) * STEP).distance_to(at) <= r:
				return true
	return false


static func _ok(cond: bool, label: String) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1
