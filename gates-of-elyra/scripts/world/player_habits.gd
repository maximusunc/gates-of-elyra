class_name PlayerHabits
extends RefCounted
## L-2, A MODEL OF YOU: what this player tends to go to, and in what order. The companion's memory
## of your habits, saved with its self.
##
## A PLACE is something you go to, named by a key "<kind>:<id>":
##   "examine:<prop id>"   a thing you examined
##   "sit:<seat id>"       a seat you sat on
##   "fish:<cx>_<cy>"      where you stood to cast (a coarse cell, so nearby casts are one spot)
##   "leave:<portal id>"   the way out you took
## A CONTEXT is a moment that isn't a place but often comes before one: "arrive" (you've just come
## into the world), "rod" (you've just taken the rod in hand).
##
## Two tables:
##   * per world: how often you go to each place, and what follows what ("after arriving here you
##     sit on that log"; "with the rod out you go to that bank");
##   * general, across every world: what KIND follows what kind ("you usually sit soon after
##     arriving anywhere"), used where it doesn't know the place yet.
##
## habit() turns them into one number per place, 0..1: how strongly habit alone says "that's where
## you're going next". IntentGuess weighs it against the way you're actually walking.
##
## Pure: no nodes, no RNG. Bounded: old counts fade each visit and the weakest entries drop out, so
## the saved table stays small. Tuned by `anticipate.habits` in companion.json.

const CONTEXTS := ["arrive", "rod"]

var _cfg: Dictionary
var _worlds: Dictionary = {}   # world_id -> { "seen": int, "n": {key: float}, "x": {from: {key: float}}, "at": {key: [x, y]} }
var _kinds: Dictionary = {}    # from kind -> { kind: float }
var _clock := 0                # counts arrivals, so the least recently visited world can be dropped


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


## "examine:well" -> "examine"; a context is its own kind.
static func kind_of(key: String) -> String:
	return key.get_slice(":", 0)


## The key for a cast made standing at `pos`.
static func fish_key(pos: Vector2, cell: float = 96.0) -> String:
	return "fish:%d_%d" % [int(floor(pos.x / cell)), int(floor(pos.y / cell))]


## You have just come into `world_id`: fade what it knew a little and note the visit.
func arrive(world_id: String) -> void:
	if world_id == "":
		return
	_clock += 1
	var w := _world(world_id)
	w["seen"] = _clock
	var keep := _num("decay", 0.95)
	var floor_v := _num("forget_below", 0.2)
	_fade(w["n"], keep, floor_v)
	for from in (w["x"] as Dictionary).keys():
		_fade(w["x"][from], keep, floor_v)
		if (w["x"][from] as Dictionary).is_empty():
			w["x"].erase(from)
	for key in (w["at"] as Dictionary).keys():
		if not (w["n"] as Dictionary).has(key):
			w["at"].erase(key)
	# Keep only the most recently visited worlds.
	var max_worlds := int(_num("max_worlds", 24.0))
	while _worlds.size() > max_worlds:
		var oldest := ""
		var oldest_seen := _clock + 1
		for id in _worlds:
			if int(_worlds[id]["seen"]) < oldest_seen:
				oldest_seen = int(_worlds[id]["seen"])
				oldest = id
		_worlds.erase(oldest)


## You went to place `key` in `world_id`, and the thing before it was `from` (a place or a context).
## `pos` is kept for places the world doesn't list itself (fishing spots).
func note(world_id: String, from: String, key: String, pos: Variant = null) -> void:
	if world_id == "" or key == "" or CONTEXTS.has(kind_of(key)):
		return
	var w := _world(world_id)
	w["n"][key] = float(w["n"].get(key, 0.0)) + 1.0
	if from != "" and from != key:
		if not (w["x"] as Dictionary).has(from):
			w["x"][from] = {}
		w["x"][from][key] = float(w["x"][from].get(key, 0.0)) + 1.0
		var fk := kind_of(from)
		if not _kinds.has(fk):
			_kinds[fk] = {}
		_kinds[fk][kind_of(key)] = float(_kinds[fk].get(kind_of(key), 0.0)) + 1.0
	if pos is Vector2:
		w["at"][key] = [roundf((pos as Vector2).x), roundf((pos as Vector2).y)]
	_trim(w)


## Whether this world's table has anything on place `key` (so a caller can keep it among the
## candidates even when it is far away).
func knows(world_id: String, key: String) -> bool:
	return _worlds.has(world_id) and (_worlds[world_id]["n"] as Dictionary).has(key)


## Places this table knows the position of itself (fishing spots): [{ id, kind, pos }].
func spots(world_id: String) -> Array:
	var out: Array = []
	if not _worlds.has(world_id):
		return out
	var at: Dictionary = _worlds[world_id]["at"]
	for key in at:
		var a: Array = at[key]
		out.append({ "id": key, "kind": kind_of(key), "pos": Vector2(float(a[0]), float(a[1])) })
	return out


## How strongly habit says each place is next, given what you just did (`from`): { id: 0..1 }.
## places: [{ id, kind, pos }]. player_pos lets a general tendency ("you usually sit after
## arriving") land on the NEAREST place of that kind. Only places with something to say are
## returned, so the caller's work stays small.
func habit(world_id: String, from: String, places: Array, player_pos: Vector2) -> Dictionary:
	var out := {}
	var smooth := _num("smoothing", 3.0)
	var a_t := _num("weight_sequence", 0.9)
	var a_n := _num("weight_frequency", 0.3)
	var a_g := _num("weight_general", 0.8)
	var n: Dictionary = {}
	var x: Dictionary = {}
	if _worlds.has(world_id):
		n = _worlds[world_id]["n"]
		x = (_worlds[world_id]["x"] as Dictionary).get(from, {})
	var n_sum := _sum(n)
	var x_sum := _sum(x)
	# The general tendency: which kind usually follows this kind, anywhere.
	var g: Dictionary = _kinds.get(kind_of(from), {})
	var g_sum := _sum(g)
	var near_w := {}      # kind -> summed nearness weights, to share that kind's tendency out
	var reach := _num("general_reach", 600.0)
	if g_sum > 0.0:
		for p in places:
			var kind := String(p["kind"])
			if not g.has(kind):
				continue
			var d := player_pos.distance_to(p["pos"])
			if d <= reach:
				near_w[kind] = float(near_w.get(kind, 0.0)) + _nearness(d, reach)
	for p in places:
		var id := String(p["id"])
		var t := float(x.get(id, 0.0)) / (x_sum + smooth) if x_sum > 0.0 else 0.0
		var f := float(n.get(id, 0.0)) / (n_sum + smooth) if n_sum > 0.0 else 0.0
		var gen := 0.0
		var kind := String(p["kind"])
		if near_w.has(kind):
			var d := player_pos.distance_to(p["pos"])
			if d <= reach:
				gen = float(g[kind]) / (g_sum + smooth) * _nearness(d, reach) / float(near_w[kind])
		if t <= 0.0 and f <= 0.0 and gen <= 0.0:
			continue
		# Any one of the three can speak for a place; together they add up, never past 1.
		out[id] = 1.0 - (1.0 - a_t * t) * (1.0 - a_n * f) * (1.0 - a_g * gen)
	return out


func to_dict() -> Dictionary:
	return { "v": 1, "clock": _clock, "worlds": _worlds.duplicate(true), "kinds": _kinds.duplicate(true) }


static func from_dict(data: Variant, cfg: Dictionary = {}) -> PlayerHabits:
	var h := PlayerHabits.new(cfg)
	if not (data is Dictionary):
		return h
	h._clock = int((data as Dictionary).get("clock", 0))
	var worlds: Variant = (data as Dictionary).get("worlds", {})
	if worlds is Dictionary:
		for id in worlds:
			var src: Variant = worlds[id]
			if not (src is Dictionary):
				continue
			var w := { "seen": int(src.get("seen", 0)), "n": {}, "x": {}, "at": {} }
			if src.get("n") is Dictionary:
				for key in src["n"]:
					w["n"][String(key)] = float(src["n"][key])
			if src.get("x") is Dictionary:
				for from in src["x"]:
					if src["x"][from] is Dictionary:
						w["x"][String(from)] = {}
						for key in src["x"][from]:
							w["x"][String(from)][String(key)] = float(src["x"][from][key])
			if src.get("at") is Dictionary:
				for key in src["at"]:
					var a: Variant = src["at"][key]
					if a is Array and (a as Array).size() == 2:
						w["at"][String(key)] = [float(a[0]), float(a[1])]
			h._worlds[String(id)] = w
	var kinds: Variant = (data as Dictionary).get("kinds", {})
	if kinds is Dictionary:
		for fk in kinds:
			if kinds[fk] is Dictionary:
				h._kinds[String(fk)] = {}
				for k in kinds[fk]:
					h._kinds[String(fk)][String(k)] = float(kinds[fk][k])
	return h


# ── inside ──

func _world(world_id: String) -> Dictionary:
	if not _worlds.has(world_id):
		_worlds[world_id] = { "seen": _clock, "n": {}, "x": {}, "at": {} }
	return _worlds[world_id]


static func _nearness(d: float, reach: float) -> float:
	return 1.0 / (1.0 + 4.0 * d / maxf(reach, 1.0))


static func _sum(d: Dictionary) -> float:
	var s := 0.0
	for k in d:
		s += float(d[k])
	return s


static func _fade(d: Dictionary, keep: float, floor_v: float) -> void:
	for k in d.keys():
		d[k] = float(d[k]) * keep
		if float(d[k]) < floor_v:
			d.erase(k)


## Keep a world's table small: only its most-visited places, and only their strongest sequences.
func _trim(w: Dictionary) -> void:
	var max_places := int(_num("max_places", 16.0))
	var n: Dictionary = w["n"]
	while n.size() > max_places:
		var weakest := ""
		var weakest_v := INF
		for k in n:
			if float(n[k]) < weakest_v:
				weakest_v = float(n[k])
				weakest = k
		n.erase(weakest)
		w["at"].erase(weakest)
		w["x"].erase(weakest)
		for from in (w["x"] as Dictionary).keys():
			w["x"][from].erase(weakest)
			if (w["x"][from] as Dictionary).is_empty():
				w["x"].erase(from)
	var max_links := int(_num("max_links", 24.0))
	var count := 0
	for from in w["x"]:
		count += (w["x"][from] as Dictionary).size()
	while count > max_links:
		var wf := ""
		var wk := ""
		var wv := INF
		for from in w["x"]:
			for k in w["x"][from]:
				if float(w["x"][from][k]) < wv:
					wv = float(w["x"][from][k])
					wf = from
					wk = k
		w["x"][wf].erase(wk)
		if (w["x"][wf] as Dictionary).is_empty():
			w["x"].erase(wf)
		count -= 1


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))
