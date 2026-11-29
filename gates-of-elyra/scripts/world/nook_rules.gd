class_name NookRules
extends RefCounted
## YOUR NOOK (Dozewood, docs/dozewood-replay-design.md, "Third pass", F; issue #186): the pure half. A world's spec lists
## a handful of small hollows on the edge of the wood (`hangout.nooks.nooks`, their centres) and a few fixed SLOTS of
## furniture (`slots`: a cushion, a lamp, somewhere to rest, a shelf, a pot), each with three or four authored choices,
## all free. A player can make one nook theirs (one each per world; the server's rule, Server.Nooks) and arrange it.
##
## This keeps what we know of who has which (`restore` from the join's `nooks`, `apply` each change after), answers
## "which nook am I standing in?" and "which is mine?", checks an arrangement against the authored list exactly as the
## server does (`arrange`), and says which seats a nook's furniture makes (`seats_on`, `seat_specs`). How long a claim
## lasts (while its owner is in the world, plus 3 minutes after they leave, or until they let it go) is the server's
## alone: it frees the nook and tells us (`freed`). No node references: positions and plain data.

## The seats a nook's furniture can make, and which slot choice makes each.
const SEAT_KINDS := ["hammock", "bench", "cushion"]

var reach := 30.0
var _at: Array = []             # Vector2 per nook (its centre)
var _slots: Array = []          # [{ key, name, default, choices: [{ key, name }] }]
var _seats: Dictionary = {}     # kind -> { at: Vector2 (relative), face, off, pose?, pose_lift? }
var _claims: Dictionary = {}    # nook index -> { nook, by, name, arrangement: {slot: choice}, shelf, show: [made key] }


## A world's nooks from its spec's `hangout.nooks` block (empty if it has none).
static func from_spec(cfg: Dictionary) -> NookRules:
	var out := NookRules.new()
	out.reach = float(cfg.get("reach", 30.0))
	for n in cfg.get("nooks", []):
		if n is Dictionary and (n as Dictionary).get("at") is Array and ((n as Dictionary)["at"] as Array).size() >= 2:
			out._at.append(Vector2(float(n["at"][0]), float(n["at"][1])))
	for sl in cfg.get("slots", []):
		if not (sl is Dictionary) or String((sl as Dictionary).get("key", "")) == "":
			continue
		var choices: Array = []
		for ch in (sl as Dictionary).get("choices", []):
			if ch is Dictionary and String((ch as Dictionary).get("key", "")) != "":
				choices.append({ "key": String(ch["key"]), "name": String(ch.get("name", ch["key"])) })
			elif ch is String and ch != "":
				choices.append({ "key": ch, "name": ch })
		if choices.is_empty():
			continue
		var keys := choices.map(func(c: Dictionary) -> String: return c["key"])
		var def := String(sl.get("default", ""))
		out._slots.append({
			"key": String(sl["key"]), "name": String(sl.get("name", sl["key"])),
			"default": def if def in keys else String(keys[0]), "choices": choices,
		})
	var seats: Dictionary = cfg.get("seats", {})
	for kind in SEAT_KINDS:
		if seats.get(kind) is Dictionary:
			out._seats[kind] = seats[kind]
	return out


func size() -> int:
	return _at.size()


func position_of(i: int) -> Vector2:
	return _at[i]


## The slots, in order: [{ key, name, default, choices: [{ key, name }] }].
func slots() -> Array:
	return _slots


## A freshly claimed nook's furnishings: every slot at its default.
func default_arrangement() -> Dictionary:
	var out := {}
	for sl in _slots:
		out[sl["key"]] = sl["default"]
	return out


## `asked` (slot -> choice) checked against the authored list, on top of `current` (a slot left out keeps its choice,
## else its default; a stored choice no longer on the list goes back to the default): the whole arrangement, or {} if
## `asked` names a slot or a choice that isn't on the list. The same rule as Server.Nooks.arrange.
func arrange(asked: Dictionary, current: Dictionary = {}) -> Dictionary:
	var by_key := {}
	for sl in _slots:
		by_key[sl["key"]] = sl
	for k in asked:
		if not by_key.has(String(k)) or not (asked[k] is String) or not _has_choice(by_key[String(k)], String(asked[k])):
			return {}
	var out := {}
	for sl in _slots:
		var k := String(sl["key"])
		var v := String(current.get(k, sl["default"]))
		out[k] = v if _has_choice(sl, v) else String(sl["default"])
		if asked.has(k):
			out[k] = String(asked[k])
	return out


static func _has_choice(sl: Dictionary, key: String) -> bool:
	for ch in sl["choices"]:
		if ch["key"] == key:
			return true
	return false


# ── who has which ──

## The whole list, as the server sent it on joining.
func restore(list: Array) -> void:
	_claims = {}
	apply(list, [])


## A change: claims new or rearranged (`list`), and nooks let go of (`freed`). The nooks touched, in order.
func apply(list: Array, freed: Array) -> Array:
	var touched := {}
	for f in freed:
		var i := int(f)
		if _claims.erase(i):
			touched[i] = true
	for c in list:
		if not (c is Dictionary):
			continue
		var i := int((c as Dictionary).get("nook", -1))
		if i < 0 or i >= _at.size():
			continue
		var by := String(c.get("by", ""))
		# one each: whoever takes this nook no longer holds any other (the server said so with `freed` too)
		for j in _claims.keys():
			if j != i and String(_claims[j]["by"]) == by:
				_claims.erase(j)
				touched[j] = true
		var arr: Variant = c.get("arrangement", {})
		var shelf: Variant = c.get("shelf", null)
		var show: Array = []
		var sv: Variant = c.get("show", [])
		if sv is Array:
			for k in sv:
				if k is String and NookActivities.valid(k) and not (k in show) and show.size() < 4:
					show.append(k)
		_claims[i] = {
			"nook": i, "by": by, "name": String(c.get("name", "")),
			"arrangement": arrange({}, arr if arr is Dictionary else {}),
			"shelf": shelf if shelf is Dictionary else {},
			"show": show,
		}
		touched[i] = true
	var out := touched.keys()
	out.sort()
	return out


## Nook `i`'s claim ({ nook, by, name, arrangement, shelf }), or {} if it is free.
func claim(i: int) -> Dictionary:
	return _claims.get(i, {})


func is_free(i: int) -> bool:
	return not _claims.has(i)


## The nook `user_id` holds here, or -1.
func owned_by(user_id: String) -> int:
	if user_id == "":
		return -1
	for i in _claims:
		if String(_claims[i]["by"]) == user_id:
			return int(i)
	return -1


## The nook whose centre is within `r` of `pos` (the nearest), or -1.
func nook_at(pos: Vector2, r: float) -> int:
	var best := -1
	var best_d := r * r
	for i in _at.size():
		var d := pos.distance_squared_to(_at[i])
		if d <= best_d:
			best = i
			best_d = d
	return best


# ── its seats ──

## Which of a nook's seats an arrangement makes: { hammock, bench, cushion } -> bool.
static func seats_on(arrangement: Dictionary) -> Dictionary:
	var rest := String(arrangement.get("rest", "none"))
	return {
		"hammock": rest == "hammock", "bench": rest == "bench",
		"cushion": String(arrangement.get("cushion", "none")) != "none",
	}


## Every seat nook `i` could make, in world space, in SeatLogic's spec form, each with its `kind` (ids "nook_<i>_<kind>"):
## all of them, whatever is chosen; the caller turns on the ones `seats_on` says.
func seat_specs(i: int) -> Array:
	var out: Array = []
	var c := _at[i] as Vector2
	for kind in SEAT_KINDS:
		if not _seats.has(kind):
			continue
		var s: Dictionary = _seats[kind]
		var spec := { "id": "nook_%d_%s" % [i, kind], "kind": kind, "on": false,
			"at": _abs(c, s.get("at", [0, 0])), "face": s.get("face", [0, 1]) }
		if s.has("off"):
			spec["off"] = _abs(c, s["off"])
		for k in ["pose", "pose_lift"]:
			if s.has(k):
				spec[k] = s[k]
		out.append(spec)
	return out


static func _abs(c: Vector2, rel: Variant) -> Array:
	if rel is Array and (rel as Array).size() >= 2:
		return [c.x + float(rel[0]), c.y + float(rel[1])]
	return [c.x, c.y]
