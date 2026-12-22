class_name CompanionMemory
extends RefCounted
## L-7: what the companion REMEMBERS (docs/companion-design.md). Pure, saved with the self.
##
## Three small stores, all capped:
##   WORLDS  how many times it has come into each world, so a place can be new or old ground.
##   PLACES  per world, a few spots where something was felt. Each has a WARM strength (you rested
##           there together, a pet it welcomed, a fish landed, a find it led you to) and a SOUR one
##           (a pet it shied from, being left far behind). The warmest is its FAVOURITE place.
##   PAIRS   other players' companions it has spent time near: the server's opaque player id and a
##           count of meetings. No names, nothing else.
##
## Strengths fade each time you come back to a world (sour much faster than warm), a warm moment at
## a sour spot wears the sourness away, and the weakest entries drop when a list is full. Nothing
## here is ever shown as a number or held against the player: it only tints what the companion does.
##
## `familiarity` in the self stays the habituation store (how often a thing has been seen); this is
## about where things were FELT.

var _cfg: Dictionary = {}
var _worlds: Dictionary = {}     # world_id -> { "n": visits, "t": stamp, "p": [ {x, y, w, s} ] }
var _pairs: Dictionary = {}      # player id -> { "n": meetings, "t": stamp }
var _stamp := 0                  # counts arrivals; the oldest stamp is forgotten first

# Transient (not saved): where it is now, and this visit's running state.
var _world := ""
var _here := Vector2.ZERO
var _still := 0.0                # seconds you two have been resting together
var _rest_place: Dictionary = {} # the place this rest is being laid down in
var _apart := 0.0                # seconds left far behind
var _apart_marked := false
var _near_pairs: Dictionary = {} # id -> seconds near this visit
var _met_now: Dictionary = {}    # ids already counted this visit
var _visits_before := 0          # visits to this world before this one


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


# ---- worlds ------------------------------------------------------------------------------------

## You have just come into a world: count the visit and let this world's memories fade a little.
func arrive(world_id: String) -> void:
	_world = world_id
	_still = 0.0
	_rest_place = {}
	_apart = 0.0
	_apart_marked = false
	_near_pairs = {}
	_met_now = {}
	if world_id == "":
		_visits_before = 0
		return
	_stamp += 1
	var w: Dictionary = _worlds.get(world_id, {})
	_visits_before = int(w.get("n", 0))
	w["n"] = _visits_before + 1
	w["t"] = _stamp
	var kept: Array = []
	var warm_keep := _num("warm_keep", 0.92)
	var sour_keep := _num("sour_keep", 0.5)
	var floor_v := _num("forget_below", 0.05)
	for p in w.get("p", []):
		p["w"] = float(p["w"]) * warm_keep
		p["s"] = float(p["s"]) * sour_keep
		if float(p["s"]) < floor_v:
			p["s"] = 0.0
		if float(p["w"]) >= floor_v or float(p["s"]) > 0.0:
			kept.append(p)
	w["p"] = kept
	_worlds[world_id] = w
	var cap := int(_num("max_worlds", 24))
	while _worlds.size() > cap:
		var oldest := ""
		var oldest_t := 1 << 60
		for id in _worlds:
			var t := int(_worlds[id].get("t", 0))
			if id != world_id and t < oldest_t:
				oldest_t = t
				oldest = id
		if oldest == "":
			break
		_worlds.erase(oldest)


## How many worlds it has been in with you.
func worlds_known() -> int:
	return _worlds.size()


## How new this world is to it, 1 (never been) down to 0 (old ground, after `known_after` visits).
func newness() -> float:
	if _world == "":
		return 0.0
	return clampf(1.0 - float(_visits_before) / maxf(_num("known_after", 4.0), 1.0), 0.0, 1.0)


func visits(world_id: String) -> int:
	return int(_worlds.get(world_id, {}).get("n", 0))


# ---- places ------------------------------------------------------------------------------------

## Something was felt here. `kind` picks the strength from the config: warm kinds "pet", "catch",
## "led"; sour kinds "rebuff", "left". `pos` defaults to where the companion is.
func mark(kind: String, pos: Variant = null) -> void:
	if _world == "":
		return
	var at: Vector2 = pos if pos is Vector2 else _here
	var sour := kind == "rebuff" or kind == "left"
	var amount := _num("sour_" + kind, 0.5) if sour else _num("warm_" + kind, 0.15)
	if amount <= 0.0:
		return
	var p := _place_at(at, true)
	if sour:
		p["s"] = minf(float(p["s"]) + amount, 1.0)
	else:
		_warm(p, amount)
	_trim()


## Each frame: lay down a rest while you two are still and close, and notice being left far behind.
## facts: { companion_pos, player_speed, dist, own (it is following, wandering or idling: nobody
## sent it anywhere) }.
func update(delta: float, facts: Dictionary) -> void:
	_here = facts["companion_pos"]
	if _world == "":
		return
	var dist := float(facts["dist"])
	if float(facts["player_speed"]) <= _num("still_speed", 12.0):
		# The rest is yours (you've stopped); it only counts while the companion is by you, but a
		# little potter away and back doesn't start it over.
		_still += delta
		if _still >= _num("rest_after", 20.0) and dist <= _num("rest_near", 110.0):
			if _rest_place.is_empty():
				_rest_place = _place_at(_here, true)
				_trim()
			_warm(_rest_place, delta / maxf(_num("rest_seconds", 60.0), 1.0))
	else:
		_still = 0.0
		_rest_place = {}
	if bool(facts.get("own", true)) and dist >= _num("left_distance", 320.0):
		_apart += delta
		if _apart >= _num("left_after", 25.0) and not _apart_marked:
			_apart_marked = true
			mark("left")
	else:
		_apart = 0.0
		_apart_marked = false


## Its favourite place in this world, { pos, strength } or {}: the warmest, once warm enough, and
## never one that has soured.
func favourite() -> Dictionary:
	var best: Dictionary = {}
	var best_w := _num("favourite_min", 1.0)
	for p in _places():
		if float(p["w"]) >= best_w and float(p["s"]) <= 0.0:
			best_w = float(p["w"])
			best = p
	if best.is_empty():
		return {}
	return { "pos": Vector2(float(best["x"]), float(best["y"])), "strength": best_w }


## The sourest place within `radius` of `pos`, { pos, strength } or {}.
func sour_near(pos: Vector2, radius: float) -> Dictionary:
	var best: Dictionary = {}
	var best_s := 0.0
	for p in _places():
		var s := float(p["s"])
		if s > best_s and Vector2(float(p["x"]), float(p["y"])).distance_squared_to(pos) <= radius * radius:
			best_s = s
			best = p
	if best.is_empty():
		return {}
	return { "pos": Vector2(float(best["x"]), float(best["y"])), "strength": best_s }


func places() -> Array:
	return _places()


func _places() -> Array:
	return _worlds.get(_world, {}).get("p", [])


func _warm(p: Dictionary, amount: float) -> void:
	p["w"] = minf(float(p["w"]) + amount, _num("warm_max", 10.0))
	# A good moment here wears a sour one away.
	if float(p["s"]) > 0.0:
		p["s"] = maxf(float(p["s"]) - amount * _num("warm_heals", 2.0), 0.0)


# The place within the merge radius of `at` (the nearest), or a new one there.
func _place_at(at: Vector2, create: bool) -> Dictionary:
	var w: Dictionary = _worlds.get(_world, {})
	var list: Array = w.get("p", [])
	var r := _num("merge_radius", 80.0)
	var best: Dictionary = {}
	var best_d := r * r
	for p in list:
		var d := Vector2(float(p["x"]), float(p["y"])).distance_squared_to(at)
		if d <= best_d:
			best_d = d
			best = p
	if not best.is_empty() or not create:
		return best
	var fresh := { "x": roundf(at.x), "y": roundf(at.y), "w": 0.0, "s": 0.0 }
	list.append(fresh)
	w["p"] = list
	if not _worlds.has(_world):
		w["n"] = int(w.get("n", 1))
		w["t"] = _stamp
		_worlds[_world] = w
	return fresh


# Keep a world's list short: the weakest goes (never the one a rest is being laid down in).
func _trim() -> void:
	var list: Array = _places()
	var cap := int(_num("max_places", 8))
	while list.size() > cap:
		var weakest := -1
		var weakest_v := INF
		for i in list.size():
			var p: Dictionary = list[i]
			if is_same(p, _rest_place):
				continue
			var v := float(p["w"]) + float(p["s"])
			if v < weakest_v:
				weakest_v = v
				weakest = i
		if weakest < 0:
			break
		list.remove_at(weakest)


# ---- other pairs -------------------------------------------------------------------------------

## How many times it has met this player's companion before this visit.
func met_count(id: String) -> int:
	var n := int(_pairs.get(id, {}).get("n", 0))
	return n - 1 if _met_now.has(id) else n


## 0 (a stranger) .. 1 (an old friend, after `familiar_after` meetings).
func familiarity(id: String) -> float:
	return clampf(float(met_count(id)) / maxf(_num("familiar_after", 3.0), 1.0), 0.0, 1.0)


## Another pair's companion is near (call while it is): after `meet_seconds` near in one visit it
## counts as one meeting.
func near_pair(id: String, delta: float) -> void:
	if id == "" or _met_now.has(id):
		return
	var t := float(_near_pairs.get(id, 0.0)) + delta
	_near_pairs[id] = t
	if t < _num("meet_seconds", 6.0):
		return
	_met_now[id] = true
	_stamp += 1
	var e: Dictionary = _pairs.get(id, {})
	e["n"] = mini(int(e.get("n", 0)) + 1, 999)
	e["t"] = _stamp
	_pairs[id] = e
	var cap := int(_num("max_pairs", 20))
	while _pairs.size() > cap:
		# The least met goes; between equals, the one not seen for longest.
		var drop := ""
		var drop_n := 1 << 30
		var drop_t := 1 << 60
		for k in _pairs:
			if k == id:
				continue
			var n := int(_pairs[k].get("n", 0))
			var t2 := int(_pairs[k].get("t", 0))
			if n < drop_n or (n == drop_n and t2 < drop_t):
				drop_n = n
				drop_t = t2
				drop = k
		if drop == "":
			break
		_pairs.erase(drop)


## Stop remembering a player (you blocked them).
func forget_pair(id: String) -> void:
	_pairs.erase(id)
	_near_pairs.erase(id)
	_met_now.erase(id)


func pair_count() -> int:
	return _pairs.size()


# ---- saving ------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var worlds := {}
	for id in _worlds:
		var w: Dictionary = _worlds[id]
		var ps: Array = []
		for p in w.get("p", []):
			ps.append([int(p["x"]), int(p["y"]), snappedf(float(p["w"]), 0.001), snappedf(float(p["s"]), 0.001)])
		worlds[id] = { "n": int(w.get("n", 0)), "t": int(w.get("t", 0)), "p": ps }
	var pairs := {}
	for id in _pairs:
		pairs[id] = [int(_pairs[id].get("n", 0)), int(_pairs[id].get("t", 0))]
	return { "v": 1, "stamp": _stamp, "worlds": worlds, "pairs": pairs }


static func from_dict(data: Variant, cfg: Dictionary = {}) -> CompanionMemory:
	var m := CompanionMemory.new(cfg)
	if not (data is Dictionary):
		return m
	m._stamp = int(data.get("stamp", 0))
	var worlds: Variant = data.get("worlds", {})
	if worlds is Dictionary:
		for id in worlds:
			var w: Variant = worlds[id]
			if not (w is Dictionary):
				continue
			var ps: Array = []
			var raw: Variant = w.get("p", [])
			if raw is Array:
				for p in raw:
					if p is Array and p.size() >= 4:
						ps.append({ "x": float(p[0]), "y": float(p[1]), "w": maxf(float(p[2]), 0.0), "s": clampf(float(p[3]), 0.0, 1.0) })
			m._worlds[String(id)] = { "n": int(w.get("n", 0)), "t": int(w.get("t", 0)), "p": ps }
	var pairs: Variant = data.get("pairs", {})
	if pairs is Dictionary:
		for id in pairs:
			var e: Variant = pairs[id]
			if e is Array and e.size() >= 2:
				m._pairs[String(id)] = { "n": int(e[0]), "t": int(e[1]) }
	return m
