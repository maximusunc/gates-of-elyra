class_name LampRound
extends RefCounted
## THE LAMP ROUND (Dozewood, docs/dozewood-replay-design.md, "Third pass", C; issue #183): which of a world's lamps
## are warm, and until when. Pure: no nodes, no clock of its own (every call is handed `now`, in ms), so it can be
## tested headless. The server is the authority (Server.Lamps): a lamp turns warm here only when the server says
## someone lit it (`light`, from `lamp_lit`, or `restore`, from the join's `lamps`), and dims here when the time
## it was given runs out (`expire`), the same moment it dims on everyone else's screen.

var _pos: Dictionary = {}     # id -> Vector2 (where the lamp's post stands)
var _ids: Array = []          # every lamp, in spec order
var _until: Dictionary = {}   # id -> ms (on the caller's clock) when it dims; only warm lamps


## The props of `type` in a spec's `props` list ({ id, type, position }) are the lamps.
static func from_props(props: Array, type: String) -> LampRound:
	return from_types(props, [] if type == "" else [type])


## The same for several prop types (the world kit's `hangout.lamps.types`: a brazier and a glowstone both light).
static func from_types(props: Array, types: Array) -> LampRound:
	var r := LampRound.new()
	if types.is_empty():
		return r
	for it in props:
		if it is Dictionary and types.has(String((it as Dictionary).get("type", ""))) and (it as Dictionary).has("position"):
			r.add(String(it.get("id", "")), WorldData.to_vec2(it["position"]))
	return r


## The lamp types a `hangout.lamps` block names: `type` and/or `types` (as the server's Server.Lamps.lamp_types/1).
static func types_of(cfg: Dictionary) -> Array:
	var out: Array = []
	if String(cfg.get("type", "")) != "":
		out.append(String(cfg["type"]))
	var more: Variant = cfg.get("types", [])
	if more is Array:
		for t in more:
			if t is String and t != "" and not out.has(t):
				out.append(t)
	return out


func add(id: String, pos: Vector2) -> void:
	if id == "" or _pos.has(id):
		return
	_pos[id] = pos
	_ids.append(id)


func size() -> int:
	return _ids.size()


func ids() -> Array:
	return _ids


func has(id: String) -> bool:
	return _pos.has(id)


func position_of(id: String) -> Vector2:
	return _pos.get(id, Vector2.ZERO)


## Lamp `id` was lit (by anyone): warm for `left_ms` from `now`. False for a lamp this world doesn't have.
func light(id: String, left_ms: int, now: int) -> bool:
	if not _pos.has(id) or left_ms <= 0:
		return false
	_until[id] = now + left_ms
	return true


## The whole picture, as the server sent it on joining: exactly these lamps are warm ([{ id, left_ms }]).
func restore(lit: Array, now: int) -> void:
	_until.clear()
	for d in lit:
		if d is Dictionary:
			light(String((d as Dictionary).get("id", "")), int((d as Dictionary).get("left_ms", 0)), now)


func is_warm(id: String, now: int) -> bool:
	return int(_until.get(id, 0)) > now


## How long until lamp `id` dims (0 if it's dim).
func left_ms(id: String, now: int) -> int:
	return maxi(0, int(_until.get(id, 0)) - now)


## Every warm lamp, in spec order.
func warm_ids(now: int) -> Array:
	var out: Array = []
	for id in _ids:
		if is_warm(id, now):
			out.append(id)
	return out


## The lamps whose time ran out by `now`: forgotten here and returned, so the caller can dim them.
func expire(now: int) -> Array:
	var out: Array = []
	for id in _until.keys():
		if int(_until[id]) <= now:
			out.append(id)
	for id in out:
		_until.erase(id)
	return out


## The nearest DIM lamp within `reach` of `pos`, or "" for none. `skip` (id -> anything) leaves some out.
func nearest_dim(pos: Vector2, reach: float, now: int, skip: Dictionary = {}) -> String:
	var best := ""
	var best_d := reach * reach
	for id in _ids:
		if is_warm(id, now) or skip.has(id):
			continue
		var d := pos.distance_squared_to(_pos[id])
		if d <= best_d:
			best = id
			best_d = d
	return best
