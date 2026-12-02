class_name NookRules
extends RefCounted
## YOUR NOOK (Dozewood, docs/dozewood-replay-design.md, "Third pass", F and "Nook cottages"; issue #186): the pure half.
## A world's spec lists a handful of tree-hollow COTTAGES on the edge of the wood (`hangout.nooks.nooks`, each room's
## middle; `cottage` says where its spots are and how big its room is) and a few fixed SLOTS of furnishings (`slots`: a
## seat, a light, a hammock outside, a shelf, a plant), each with a few authored choices, all free. A player can make one
## nook theirs (one each per world; the server's rule, Server.Nooks) and arrange it.
##
## Each thing to do at a cottage is a thing to tap (an "examine" bubble naming the action: NookDirector): the door of a
## free one ("Make it yours"), the little PLAN pinned to your own one's back wall ("Arrange", `plan`), its chair and its
## hammock outside ("Settle in" in your own, else "Sit" / "Lie down"; SeatLogic seats with `offer: false`, so the use
## button's ordinary "Sit" leaves them to the bubbles).
##
## This keeps what we know of who has which (`restore` from the join's `nooks`, `apply` each change after), answers
## "which cottage am I at / in?" and "which is mine?", checks an arrangement against the authored list exactly as the
## server does (`arrange`), and says which seats a nook's furniture makes (`seats_on`, `seat_specs`). How long a claim
## lasts (while its owner is in the world, plus 3 minutes after they leave, or until they let it go) is the server's
## alone: it frees the nook and tells us (`freed`). No node references: positions and plain data.

## The seats a nook's furniture can make, and which slot choice makes each.
const SEAT_KINDS := ["hammock", "bench", "cushion"]
## Half the doorway's width (stepping into it opens the cutaway; the door is on the room's middle line).
const DOORWAY := 15.0
## How near the room's middle you stand to make a cottage yours (the server's reach is a little more: Server.Nooks).
const CLAIM_NEAR := 60.0

var reach := 30.0
var plan := Vector2(46, -29)    # the plan on the back wall (where its foot meets the floor), from the room's middle
var room := Vector2(56, 33)     # the room, an ellipse round its middle (the cutaway opens while you're in it)
var front := 40.0               # the trunk's front edge, from the middle
var crown := Vector2(88, 150)   # the crown over it: this far each side, this far up from the middle
var _at: Array = []             # Vector2 per nook (its room's middle)
var _slots: Array = []          # [{ key, name, default, choices: [{ key, name }] }]
var _seats: Dictionary = {}     # kind -> { at: Vector2 (relative), face, off, pose?, pose_lift? }
var _claims: Dictionary = {}    # nook index -> { nook, by, name, arrangement: {slot: choice}, shelf, show: [made key] }


## A world's nooks from its spec's `hangout.nooks` block (empty if it has none).
static func from_spec(cfg: Dictionary) -> NookRules:
	var out := NookRules.new()
	out.reach = float(cfg.get("reach", 30.0))
	var cot: Dictionary = cfg.get("cottage", {}) if cfg.get("cottage") is Dictionary else {}
	out.room = _v(cot.get("inside"), out.room)
	out.front = float(cot.get("front", out.front))
	out.crown = _v(cot.get("behind"), out.crown)
	var lay: Dictionary = cfg.get("layout", {}) if cfg.get("layout") is Dictionary else {}
	out.plan = _v(lay.get("plan"), out.plan)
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


static func _v(v: Variant, fallback: Vector2) -> Vector2:
	return Vector2(float(v[0]), float(v[1])) if v is Array and (v as Array).size() >= 2 else fallback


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


# ── the cottage: where you are ──

## Whether `pos` is near enough cottage `i`'s middle to make it yours (from its door).
func can_claim_from(i: int, pos: Vector2) -> bool:
	return i >= 0 and i < _at.size() and pos.distance_to(_at[i]) <= CLAIM_NEAR


## Whether `pos` is in cottage `i`'s room (its doorway included): the cutaway opens.
func inside(i: int, pos: Vector2) -> bool:
	if i < 0 or i >= _at.size():
		return false
	var d: Vector2 = pos - (_at[i] as Vector2)
	return (d.x / room.x) * (d.x / room.x) + (d.y / room.y) * (d.y / room.y) < 1.0 \
		or (absf(d.x) < DOORWAY and d.y >= 0.0 and d.y < front)


## Whether `pos` is behind cottage `i`'s trunk, under its crown (the crown fades so you can see yourself).
func behind(i: int, pos: Vector2) -> bool:
	if i < 0 or i >= _at.size():
		return false
	var d: Vector2 = pos - (_at[i] as Vector2)
	return absf(d.x) < crown.x and d.y < 0.0 and d.y > -crown.y and not inside(i, pos)


# ── its seats ──

## Which of a nook's seats an arrangement makes: { hammock, bench, cushion } -> bool. Inside, the seat slot (keyed
## "cushion", as the nooks' was) is an armchair in one of three coverings, or a log bench; the hammock hangs outside.
static func seats_on(arrangement: Dictionary) -> Dictionary:
	var seat := String(arrangement.get("cushion", "none"))
	return {
		"hammock": String(arrangement.get("rest", "none")) == "hammock", "bench": seat == "bench",
		"cushion": seat != "none" and seat != "bench",
	}


## Every seat nook `i` could make, in world space, in SeatLogic's spec form, each with its `kind` (ids "nook_<i>_<kind>"):
## all of them, whatever is chosen; the caller turns on the ones `seats_on` says. (The spec's seats say `offer: false`:
## each is sat on through its own bubble, not the use button's "Sit".)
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
		for k in ["pose", "pose_lift", "offer"]:
			if s.has(k):
				spec[k] = s[k]
		out.append(spec)
	return out


static func _abs(c: Vector2, rel: Variant) -> Array:
	if rel is Array and (rel as Array).size() >= 2:
		return [c.x + float(rel[0]), c.y + float(rel[1])]
	return [c.x, c.y]
