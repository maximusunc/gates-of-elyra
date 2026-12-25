class_name LandSpots
extends RefCounted
## WHERE THE LAND TOOLS' THINGS ARE (docs/shops-kit.md): the net's winged things, the hammer's rocks and the spade's buried
## spots, as pure functions of a world's spec, the shared clock and the UTC day, so every screen and the server agree with
## nothing simulated or sent. The server's twin is `Server.LandSpots`, held to the same vectors
## (tests/world_fixtures/land_vectors.json: keep them equal). The numbers are data/land.json (`cfg`).
##
## All sums are done in floats, never Vector2 (which is 32 bit), so both sides land on the same place.

const MASK := 0xFFFFFFFF
const DATA := "res://data/land.json"


## FNV-1a over a string, then an avalanche (DigPlan's recipe).
static func hash32(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ int(b)) * 16777619) & MASK
	h ^= h >> 15
	h = (h * 2246822519) & MASK
	return h ^ (h >> 13)


## The same, 0 to 1.
static func roll(s: String) -> float:
	return float(hash32(s)) / 4294967296.0


static func world_of(spec: Dictionary) -> String:
	var w := String(spec.get("world_id", ""))
	return "home" if w.begins_with("home") else w


## Whether this world has a tool switched off (our own list, and the spec's `items_off`).
static func off(cfg: Dictionary, spec: Dictionary, tool: String) -> bool:
	return world_of(spec) in (cfg["off"].get(tool, []) as Array) or tool in (spec.get("items_off", []) as Array)


static func _pt(v: Variant) -> Array:
	return [float(v[0]), float(v[1])] if v is Array and (v as Array).size() >= 2 else []


static func _dist(x: float, y: float, at: Array) -> float:
	var dx := x - float(at[0])
	var dy := y - float(at[1])
	return sqrt(dx * dx + dy * dy)


static func _secret(spec: Dictionary) -> Array:
	var s: Variant = spec.get("secret")
	return _pt((s as Dictionary).get("position")) if s is Dictionary else []


static func _bounds(spec: Dictionary) -> Array:
	var b: Dictionary = spec.get("bounds", {})
	var lo := _pt(b.get("min"))
	var hi := _pt(b.get("max"))
	return [] if lo.is_empty() or hi.is_empty() else [lo[0], lo[1], hi[0], hi[1]]


# ── the net ──

## What the wings of a world gather round: { slots, things: [[x, y]], water: [[x, y, r]], bounds, secret, world }. Made once.
static func net_world(cfg: Dictionary, spec: Dictionary) -> Dictionary:
	var c: Dictionary = cfg["net"]
	var b := _bounds(spec)
	if b.is_empty() or off(cfg, spec, "net"):
		return { "slots": 0 }
	var secret := _secret(spec)
	var keep := float(c["keep_from_secret"])
	var edge := float(c["edge"])
	var things: Array = []
	var places: Array = []
	for t in spec.get("trees", []):
		places.append(_pt(t))
	for p in spec.get("props", []):
		places.append(_pt((p as Dictionary).get("position")))
	for at in places:
		if at.is_empty() or at[0] < b[0] + edge or at[0] > b[2] - edge or at[1] < b[1] + edge or at[1] > b[3] - edge:
			continue
		if not secret.is_empty() and _dist(at[0], at[1], secret) < keep:
			continue
		things.append(at)
	var water: Array = []
	for pd in spec.get("ponds", []):
		var at := _pt((pd as Dictionary).get("center", (pd as Dictionary).get("position")))
		if not at.is_empty() and (secret.is_empty() or _dist(at[0], at[1], secret) >= keep + float(pd.get("radius", 40))):
			water.append([at[0], at[1], float(pd.get("radius", 40))])
	var area: float = (b[2] - b[0]) * (b[3] - b[1])
	var slots := clampi(int(floor(area / float(c["area_per_slot"]) + 0.5)), 1, int(c["max_slots"]))
	return { "slots": slots, "things": things, "water": water, "bounds": b, "secret": secret, "world": world_of(spec) }


static func _offset(cfg: Dictionary, w: Dictionary, slot: int) -> int:
	return hash32("%s/%d/offset" % [w["world"], slot]) % int(cfg["net"]["period_ms"])


## Which period slot `slot` is in at `ms` of the shared clock.
static func period_of(cfg: Dictionary, w: Dictionary, slot: int, ms: int) -> int:
	return (ms + _offset(cfg, w, slot)) / int(cfg["net"]["period_ms"])


## When that period began, and ended.
static func period_start(cfg: Dictionary, w: Dictionary, slot: int, period: int) -> int:
	return period * int(cfg["net"]["period_ms"]) - _offset(cfg, w, slot)


## What slot `slot` holds in period `period`: { kind, x, y, water } (its anchor), or {} for nothing.
static func wing(cfg: Dictionary, w: Dictionary, slot: int, period: int) -> Dictionary:
	if slot < 0 or slot >= int(w.get("slots", 0)):
		return {}
	var c: Dictionary = cfg["net"]
	var key := "%s/%d/%d/" % [w["world"], slot, period]
	if roll(key + "here") >= float(c["present"]):
		return {}
	var b: Array = w["bounds"]
	var edge := float(c["edge"])
	var ang := roll(key + "angle") * TAU
	var things: Array = w["things"]
	var water: Array = w["water"]
	var wet := not water.is_empty() and roll(key + "water") < float(c["water"])
	var x := 0.0
	var y := 0.0
	if wet:
		var p: Array = water[hash32(key + "pond") % water.size()]
		x = p[0] + cos(ang) * (p[2] + 12.0)
		y = p[1] + sin(ang) * (p[2] + 12.0)
	elif things.size() >= 4:
		var t: Array = things[hash32(key + "thing") % things.size()]
		x = t[0] + cos(ang) * float(c["off_thing"])
		y = t[1] + sin(ang) * float(c["off_thing"])
	else:
		x = lerpf(b[0] + edge, b[2] - edge, roll(key + "x"))
		y = lerpf(b[1] + edge, b[3] - edge, roll(key + "y"))
	x = clampf(x, b[0] + edge, b[2] - edge)
	y = clampf(y, b[1] + edge, b[3] - edge)
	var secret: Array = w["secret"]
	if not secret.is_empty() and _dist(x, y, secret) < float(c["keep_from_secret"]):
		return {}
	return { "kind": _kind(c, w, key, wet, posmod(period_start(cfg, w, slot, period), int(c["day_ms"])) >= int(c["day_ms"]) / 2),
		"x": x, "y": y, "water": wet }


static func _kind(c: Dictionary, w: Dictionary, key: String, wet: bool, night: bool) -> String:
	var only: Dictionary = c["only"]
	if only.has(w["world"]):
		return String(only[w["world"]])
	if roll(key + "rare") < float(c["rare"]):
		if roll(key + "which") < 0.5:
			return "wing_glasswing"
		return "wing_moonlace" if night else "wing_sungold"
	if wet and roll(key + "fly") < float(c["dragonfly"]):
		return "wing_dragonfly"
	if not night:
		return "wing_blue"
	return "wing_moth" if roll(key + "night") < 0.6 else "wing_light"


## Where it is at `ms`: { x, y, settled }. It flutters a small loop round its anchor and settles on it now and then.
static func flight(cfg: Dictionary, w: Dictionary, slot: int, period: int, anchor: Dictionary, ms: int) -> Dictionary:
	var c: Dictionary = cfg["net"]
	var key := "%s/%d/%d/" % [w["world"], slot, period]
	var cycle := float(c["cycle_s"])
	var fly := float(c["fly_s"])
	var u := float(ms - period_start(cfg, w, slot, period)) / 1000.0 + roll(key + "beat") * cycle
	var n := floorf(u / cycle)
	var f := u - n * cycle
	var flown := n * fly + minf(f, fly)
	var a := roll(key + "p1") * TAU
	var bb := roll(key + "p2") * TAU
	var d := roll(key + "p3") * TAU
	return { "x": float(anchor["x"]) + 16.0 * sin(flown * 0.9 + a) + 6.0 * sin(flown * 2.3 + bb),
		"y": float(anchor["y"]) + 11.0 * sin(flown * 1.3 + d), "settled": f >= fly }


# ── the hammer ──

## Every rock of a world: [{ id, x, y, r, rect }] (`rect` [x, y, w, h] for a building's wall, else []).
static func rocks(cfg: Dictionary, spec: Dictionary) -> Array:
	var out: Array = []
	if off(cfg, spec, "hammer"):
		return out
	var c: Dictionary = cfg["hammer"]
	var secret := _secret(spec)
	var keep := float(c["keep_from_secret"])
	var bricks: bool = world_of(spec) in (c["brick_worlds"] as Array)
	var kinds: Array = c["brick_props"] if bricks else c["prop_rocks"]
	var radii: Dictionary = (spec.get("collision", {}) as Dictionary).get("kind_radius", {})
	if not bricks:
		var trees: Array = spec.get("trees", [])
		for i in trees.size():
			var t: Variant = trees[i]
			if t is Array and (t as Array).size() > 2 and String(t[2]) in (c["tree_rocks"] as Array):
				out.append({ "id": "k%d" % i, "x": float(t[0]), "y": float(t[1]),
					"r": float(radii.get(String(t[2]), 7.0)), "rect": [] })
	for p in spec.get("props", []):
		var d: Dictionary = p
		var at := _pt(d.get("position"))
		# (a thing with words to read is for reading, not for tapping)
		if at.is_empty() or not String(d.get("type", "")) in kinds or bool(d.get("interactive", false)) or not d.has("id"):
			continue
		out.append({ "id": String(d["id"]), "x": at[0], "y": at[1], "r": float(d.get("collision_radius", 8.0)), "rect": [] })
	if bricks:
		var i := 0
		for b in spec.get("buildings", []):
			var rc: Variant = (b as Dictionary).get("rect")
			if rc is Array and (rc as Array).size() == 4:
				out.append({ "id": "b%d" % i, "x": float(rc[0]) + float(rc[2]) * 0.5, "y": float(rc[1]) + float(rc[3]) * 0.5,
					"r": 0.0, "rect": [float(rc[0]), float(rc[1]), float(rc[2]), float(rc[3])] })
			i += 1
	if not secret.is_empty():
		out = out.filter(func(k: Dictionary) -> bool: return _rock_gap(k, secret[0], secret[1]) >= keep)
	return out


## How far (x, y) is from a rock's edge.
static func _rock_gap(rock: Dictionary, x: float, y: float) -> float:
	var rc: Array = rock["rect"]
	if rc.is_empty():
		return _dist(x, y, [rock["x"], rock["y"]]) - float(rock["r"])
	var dx := maxf(maxf(float(rc[0]) - x, 0.0), x - (float(rc[0]) + float(rc[2])))
	var dy := maxf(maxf(float(rc[1]) - y, 0.0), y - (float(rc[1]) + float(rc[3])))
	return sqrt(dx * dx + dy * dy)


## The nearest rock whose edge is within `reach` of (x, y), or {}.
static func rock_near(list: Array, x: float, y: float, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var gap := reach
	for k in list:
		var g := _rock_gap(k, x, y)
		if g <= gap:
			gap = g
			best = k
	return best


# ── the spade ──

## What a buried spot has to keep clear of, gathered into buckets the size of a cell. Made once for a world.
static func spade_world(cfg: Dictionary, spec: Dictionary) -> Dictionary:
	var c: Dictionary = cfg["spade"]
	var b := _bounds(spec)
	if b.is_empty() or off(cfg, spec, "spade"):
		return {}
	var cell := float(c["cell"])
	var w := { "world": world_of(spec), "bounds": b, "circles": {}, "segments": [], "rects": [], "rings": [], "memo": {} }
	var col: Dictionary = spec.get("collision", {})
	var radii: Dictionary = col.get("kind_radius", {})
	for t in spec.get("trees", []):
		var r := float(radii.get(String(t[2]), 7.0)) if (t as Array).size() > 2 else float(col.get("tree_radius", 7.0))
		if r > 0.0:
			_circle(w, cell, float(t[0]), float(t[1]), r + 14.0)
	for p in spec.get("props", []):
		var at := _pt((p as Dictionary).get("position"))
		if not at.is_empty():
			_circle(w, cell, at[0], at[1], maxf(float(p.get("collision_radius", 8.0)), 8.0) + 14.0)
	for l in spec.get("landmarks", []):
		_circle(w, cell, float(l["position"][0]), float(l["position"][1]), 60.0)
	for pd in spec.get("ponds", []):
		var at := _pt(pd.get("center", pd.get("position")))
		if not at.is_empty():
			_circle(w, cell, at[0], at[1], float(pd.get("radius", 40)) * 1.15 + 16.0)
	var secret := _secret(spec)
	if not secret.is_empty():
		_circle(w, cell, secret[0], secret[1], float(c["keep_from_secret"]))
	for h in spec.get("hedges", []) + spec.get("walls", []) + spec.get("fences", []):
		w["segments"].append([float(h["from"][0]), float(h["from"][1]), float(h["to"][0]), float(h["to"][1]), float(h.get("thickness", 28.0)) * 0.5 + 14.0])
	for h in spec.get("paths", []):
		w["segments"].append([float(h["from"][0]), float(h["from"][1]), float(h["to"][0]), float(h["to"][1]), 34.0])
	var flats: Array = spec.get("buildings", []) + spec.get("plates", [])
	if spec.get("river") is Dictionary:
		flats.append(spec["river"])
	for f in flats:
		var rc: Variant = (f as Dictionary).get("rect")
		if rc is Array and (rc as Array).size() == 4:
			w["rects"].append([float(rc[0]) - 14.0, float(rc[1]) - 14.0, float(rc[0]) + float(rc[2]) + 14.0, float(rc[1]) + float(rc[3]) + 14.0])
	var shore: Array = spec.get("shore", [])
	if shore.size() >= 3:
		var ring: Array = []
		for p in shore:
			ring.append(_pt(p))
		w["rings"].append(ring)
	return w


static func _circle(w: Dictionary, cell: float, x: float, y: float, r: float) -> void:
	for cx in range(int(floor((x - r) / cell)), int(floor((x + r) / cell)) + 1):
		for cy in range(int(floor((y - r) / cell)), int(floor((y + r) / cell)) + 1):
			var k := Vector2i(cx, cy)
			if not w["circles"].has(k):
				w["circles"][k] = []
			w["circles"][k].append([x, y, r])


## Whether (x, y) is open ground, clear of everything a hole shouldn't be by.
static func open_ground(cfg: Dictionary, w: Dictionary, x: float, y: float) -> bool:
	var cell := float(cfg["spade"]["cell"])
	var b: Array = w["bounds"]
	if x < b[0] + 40.0 or x > b[2] - 40.0 or y < b[1] + 40.0 or y > b[3] - 40.0:
		return false
	for s in w["circles"].get(Vector2i(int(floor(x / cell)), int(floor(y / cell))), []):
		if _dist(x, y, s) < s[2]:
			return false
	for r in w["rects"]:
		if x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
			return false
	for s in w["segments"]:
		if _off_segment(x, y, s[0], s[1], s[2], s[3]) < s[4]:
			return false
	for ring in w["rings"]:
		var inside := false
		var j: int = ring.size() - 1
		for i in ring.size():
			var p: Array = ring[i]
			var q: Array = ring[j]
			if _off_segment(x, y, p[0], p[1], q[0], q[1]) < 18.0:
				return false
			if (p[1] > y) != (q[1] > y) and x < (q[0] - p[0]) * (y - p[1]) / (q[1] - p[1]) + p[0]:
				inside = not inside
			j = i
		if inside:
			return false
	return true


static func _off_segment(x: float, y: float, ax: float, ay: float, bx: float, by: float) -> float:
	var dx := bx - ax
	var dy := by - ay
	var l := dx * dx + dy * dy
	var t := clampf(((x - ax) * dx + (y - ay) * dy) / l, 0.0, 1.0) if l > 0.0 else 0.0
	return _dist(x, y, [ax + dx * t, ay + dy * t])


## The buried spot of cell (cx, cy) on UTC `day`: [x, y], or [] for none.
static func buried(cfg: Dictionary, w: Dictionary, day: int, cx: int, cy: int) -> Array:
	if w.is_empty():
		return []
	var k := "%d/%d/%d" % [day, cx, cy]
	var memo: Dictionary = w["memo"]
	if memo.has(k):
		return memo[k]
	var c: Dictionary = cfg["spade"]
	var cell := float(c["cell"])
	var key := "%s/%s/" % [w["world"], k]
	var out: Array = []
	if roll(key + "here") < float(c["present"]):
		for i in int(c["tries"]):
			var x := (float(cx) + 0.08 + 0.84 * roll(key + "x%d" % i)) * cell
			var y := (float(cy) + 0.08 + 0.84 * roll(key + "y%d" % i)) * cell
			if open_ground(cfg, w, x, y):
				out = [x, y]
				break
	memo[k] = out
	return out
