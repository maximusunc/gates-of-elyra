class_name EffectRules
extends RefCounted
## FOOD'S EFFECTS AND TREATS, the pure part (scripts/presentation/effects; data/effects.json): who has what until when, the
## words for how long is left, when companions play together, and how much a treat warms the bond. Plain facts in and out.

## Who has which effect, by player id: one each, a new one takes the old one's place.
class Holds extends RefCounted:
	var _by: Dictionary = {}       # id -> [kind, until_ms]

	## `id` has `kind` for `left_ms` from `now`. Returns the DIFFERENT kind it takes the place of, or "".
	func start(id: String, kind: String, left_ms: int, now: int) -> String:
		var was := kind_of(id, now)
		if left_ms <= 0 or kind == "":
			return ""
		_by[id] = [kind, now + left_ms]
		return was if was != kind else ""

	func kind_of(id: String, now: int) -> String:
		var h: Array = _by.get(id, [])
		return String(h[0]) if not h.is_empty() and int(h[1]) > now else ""

	func left(id: String, now: int) -> int:
		return int(_by[id][1]) - now if kind_of(id, now) != "" else 0

	func ids(kind: String, now: int) -> Array:
		return _by.keys().filter(func(id: String) -> bool: return kind_of(id, now) == kind)

	## Everybody who has anything.
	func all(now: int) -> Array:
		return _by.keys().filter(func(id: String) -> bool: return kind_of(id, now) != "")


## Roughly how long is left, short enough for a chip.
static func label(left_ms: int) -> String:
	if left_ms < 60000:
		return "<1 min"
	return "%d min" % ceili(left_ms / 60000.0)


## ...and as a sentence.
static func about(left_ms: int) -> String:
	if left_ms < 60000:
		return "Less than a minute left."
	var m := ceili(left_ms / 60000.0)
	return "About %d minute%s left." % [m, "" if m == 1 else "s"]


## Which turn of play the shared clock is in, so both screens start at the same moment...
static func play_slot(now_ms: int, every_s: float) -> int:
	return int(now_ms / maxi(1, int(every_s * 1000.0)))


## ...and which way round they go this time.
static func play_turn(slot: int) -> float:
	return 1.0 if posmod(slot, 2) == 0 else -1.0


## Whose companion a treat in your hand is for: somebody else's if it's within `reach` of you and nearer than your own,
## else yours (""). `others` is [{ "id", "pos" }].
static func treat_for(me: Vector2, own: Vector2, others: Array, reach: float) -> String:
	var best := ""
	var best_d := minf(reach, me.distance_to(own))
	for o in others:
		var d := me.distance_to(o["pos"])
		if d < best_d:
			best = String(o["id"])
			best_d = d
	return best


## How many treats your companion has had on `day` (`saved` is what's kept on this device).
static func treats_today(saved: Dictionary, day: int) -> int:
	return int(saved.get("n", 0)) if int(saved.get("day", -1)) == day else 0


static func treated(saved: Dictionary, day: int) -> Dictionary:
	return { "day": day, "n": treats_today(saved, day) + 1 }


## How much a treat warms the bond: less each time in a day.
static func warmth(base: float, taper: float, had: int) -> float:
	return maxf(0.0, base) * pow(clampf(taper, 0.0, 1.0), maxi(0, had))
