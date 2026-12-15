class_name PlayerModel
extends RefCounted
## A MODEL OF YOU (M-3 in docs/companion-design.md, "One mind"). The companion keeps track of its
## player as someone with attention, a manner and tastes of their own. Pure logic: plain numbers and
## dictionaries in, the same out, no nodes. Everything here is a GUESS ABOUT THE PLAYER, the one
## thing the companion is allowed to be wrong about; nothing here is a belief about the world.
##
## Four parts:
##
##   HOW YOU SEEM (not saved). A few rolling measures of how you are moving (pace, turning, stopping
##   and starting, taps) give one word: "settled", "idle", "ambling", "walking", "exploring",
##   "restless" or "hurried". Each word has a MANNER in the config: scales on what the companion does
##   by itself (how far it roams, how long it stays by you, whether it asks you along). The word also
##   gives `stir()`, how stirring your manner is, which leans on the companion's mood (M-1).
##
##   WHAT YOU HAVE NOTICED (per visit, not saved). For each place near you: did you stop by it
##   (attended), or come close and walk on (passed)? And, kept apart, has the COMPANION looked at
##   it? "You walked past that, and I saw it" is the best reason to show you something.
##
##   YOUR TASTES (saved). Counts per tag of the things you examine and linger at. `taste(tags)` is a
##   scale round 1: above it for the kind of thing you go to, below for the kind you don't.
##
##   WHAT YOU ANSWER WARMLY (saved). One weight in -1..1 per behaviour of its own ("show", "rest",
##   "frisk", "ahead", "lead", "roam"), moved toward +1 by a yes and -1 by a no. `liking(key)` turns
##   it into a scale in a narrow band, so it shades the companion's temperament and never replaces it.

const WORDS := ["settled", "idle", "ambling", "walking", "exploring", "restless", "hurried"]

var seems := "walking"
var pace := 0.0           # 0..1, your recent speed against a full walk
var restless := 0.0       # 0..1, turning and stopping and starting

var _cfg: Dictionary = {}
var _speed := 0.0
var _turn := 0.0
var _stops := 0.0         # stop-and-starts a minute, smoothed
var _taps := 0.0          # taps a minute, smoothed
var _still_t := 0.0
var _moving_t := 0.0
var _was_moving := false
var _heading := Vector2.ZERO
var _next := ""
var _next_t := 0.0
var _manner: Dictionary = {}

var _places: Dictionary = {}   # id -> { "in": bool, "dwell": float, "attended": bool, "passed": bool, "it": bool }
var _tastes: Dictionary = {}   # tag -> count
var _likes: Dictionary = {}    # key -> weight -1..1


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


func enabled() -> bool:
	return bool(_cfg.get("enabled", false))


func _sec(name: String) -> Dictionary:
	var d: Variant = _cfg.get(name, {})
	return d if d is Dictionary else {}


static func _n(d: Dictionary, key: String, fallback: float) -> float:
	return float(d.get(key, fallback))


# ---- how you seem -------------------------------------------------------------------------------

## One frame. facts: { speed (px/s), velocity (Vector2), busy (sat down or fishing), taps (how many
## things you tapped this frame) }.
func update(delta: float, facts: Dictionary) -> void:
	if not enabled() or delta <= 0.0:
		return
	var c := _sec("seems")
	var speed := float(facts.get("speed", 0.0))
	var moving := speed > _n(c, "still_speed", 12.0)
	var k := 1.0 - exp(-delta / maxf(_n(c, "smooth", 4.0), 0.01))
	_speed += (speed - _speed) * k
	pace = clampf(_speed / maxf(_n(c, "ref_speed", 118.0), 1.0), 0.0, 1.0)

	var turn_now := 0.0
	if moving:
		var h: Vector2 = (facts.get("velocity", Vector2.ZERO) as Vector2).normalized()
		if _heading != Vector2.ZERO:
			turn_now = absf(_heading.angle_to(h)) / delta
		_heading = h
		_moving_t += delta
		if not _was_moving:
			if _still_t >= 0.3:
				_stops += 60.0 / maxf(_n(c, "rate_window", 20.0), 1.0)
			_still_t = 0.0
	else:
		_heading = Vector2.ZERO
		_still_t += delta
		if _was_moving:
			_moving_t = 0.0
	_was_moving = moving
	# A sharp turn is one event, not a rate: cap it so a single about-face doesn't read as dithering.
	_turn += (minf(turn_now, _n(c, "turn_cap", 4.0)) - _turn) * (1.0 - exp(-delta / maxf(_n(c, "turn_smooth", 5.0), 0.01)))
	var fade := exp(-delta / maxf(_n(c, "rate_window", 20.0), 1.0))
	_stops *= fade
	_taps = _taps * fade + float(facts.get("taps", 0)) * 60.0 / maxf(_n(c, "rate_window", 20.0), 1.0)

	var turn_n := clampf(_turn / maxf(_n(c, "turn_ref", 1.2), 0.01), 0.0, 1.0)
	var stops_n := clampf(_stops / maxf(_n(c, "stops_ref", 6.0), 0.01), 0.0, 1.0)
	var taps_n := clampf(_taps / maxf(_n(c, "taps_ref", 4.0), 0.01), 0.0, 1.0)
	restless = clampf(0.6 * turn_n + 0.4 * stops_n, 0.0, 1.0)

	var word := "walking"
	if bool(facts.get("busy", false)) or _still_t >= _n(c, "settled_after", 25.0):
		word = "settled"
	elif _still_t >= _n(c, "idle_after", 4.0):
		word = "idle"
	elif taps_n >= _n(c, "exploring_taps", 0.3):
		word = "exploring"
	elif restless >= _n(c, "restless_at", 0.55):
		word = "restless"
	elif moving and pace >= _n(c, "hurried_pace", 0.85) and _moving_t >= _n(c, "hurried_after", 10.0) \
			and turn_n < _n(c, "hurried_turn", 0.3):
		word = "hurried"
	elif moving and pace < _n(c, "ambling_pace", 0.55) and _moving_t >= _n(c, "ambling_after", 3.0):
		word = "ambling"
	# A new word has to hold a moment before it is believed (sitting down is believed at once).
	if word == seems:
		_next = ""
	elif bool(facts.get("busy", false)):
		seems = word
		_next = ""
	else:
		if word != _next:
			_next = word
			_next_t = 0.0
		_next_t += delta
		if _next_t >= _n(c, "settle", 1.5):
			seems = word
			_next = ""

	# The manner eases toward the word's, so nothing snaps.
	var want: Dictionary = (c.get("manner", {}) as Dictionary).get(seems, {})
	var ease := 1.0 - exp(-delta / maxf(_n(c, "manner_ease", 2.0), 0.01))
	for key in _manner.keys():
		if not want.has(key):
			_manner[key] = float(_manner[key]) + (1.0 - float(_manner[key])) * ease
	for key in want:
		var cur := float(_manner.get(key, 1.0))
		_manner[key] = cur + (float(want[key]) - cur) * ease


## A scale on something the companion does by itself, for how you seem right now (1 = no change).
## Keys in the config's manner table: range, pause, rest, pace, press, ask, curiosity, play.
func manner(key: String) -> float:
	if not enabled():
		return 1.0
	return float(_manner.get(key, 1.0))


## How stirring your manner is, -1 (settled) .. 1 (hurried), from the config's `stir` table.
func stir() -> float:
	if not enabled():
		return 0.0
	return clampf(float((_sec("seems").get("stir", {}) as Dictionary).get(seems, 0.0)), -1.0, 1.0)


# ---- what you have noticed ----------------------------------------------------------------------

## Coming into a world: what was noticed is per visit; tastes and likings fade a little.
func arrive() -> void:
	_places = {}
	_still_t = 0.0
	_moving_t = 0.0
	_stops = 0.0
	_taps = 0.0
	_turn = 0.0
	seems = "walking"
	_next = ""
	_manner = {}
	var keep := _n(_sec("tastes"), "keep", 0.98)
	for tag in _tastes.keys():
		_tastes[tag] = float(_tastes[tag]) * keep
		if float(_tastes[tag]) < 0.05:
			_tastes.erase(tag)
	var lk := _n(_sec("likes"), "keep", 0.97)
	for key in _likes.keys():
		_likes[key] = float(_likes[key]) * lk


## A few times a second. `places` [{ id, kind, pos, tags? }] are the places near you. Returns the
## places you have just lingered at (so the caller can count their tags as a taste).
func observe(dt: float, player_pos: Vector2, player_speed: float, places: Array) -> Array:
	var out: Array = []
	if not enabled():
		return out
	var c := _sec("noticed")
	var near := _n(c, "near", 130.0)
	var leave := _n(c, "leave", 230.0)
	var slow := player_speed <= _n(c, "slow_speed", 30.0)
	for p in places:
		var d := player_pos.distance_to(p["pos"])
		var id := String(p["id"])
		if d > leave and not _places.has(id):
			continue
		var st: Dictionary = _places.get(id, {})
		if d <= near:
			if st.is_empty():
				st = { "in": true, "dwell": 0.0, "attended": false, "passed": false, "it": false }
				_places[id] = st
			st["in"] = true
			if slow and not bool(st["attended"]):
				st["dwell"] = float(st["dwell"]) + dt
				if float(st["dwell"]) >= _n(c, "attend_time", 1.5):
					st["attended"] = true
					st["passed"] = false
					out.append(p)
		elif d > leave and not st.is_empty() and bool(st["in"]):
			st["in"] = false
			if not bool(st["attended"]):
				st["passed"] = true
	return out


## You went to this place (examined it, sat on it): it has had your attention.
func attended(id: String) -> void:
	var st: Dictionary = _places.get(id, {})
	if st.is_empty():
		st = { "in": true, "dwell": 0.0, "attended": true, "passed": false, "it": false }
		_places[id] = st
	st["attended"] = true
	st["passed"] = false


## The companion's own eyes went to this place.
func it_saw(id: String) -> void:
	var st: Dictionary = _places.get(id, {})
	if st.is_empty():
		_places[id] = { "in": false, "dwell": 0.0, "attended": false, "passed": false, "it": true }
	else:
		st["it"] = true


## You came close to it this visit and walked on without stopping.
func passed(id: String) -> bool:
	return bool((_places.get(id, {}) as Dictionary).get("passed", false))


func you_noticed(id: String) -> bool:
	return bool((_places.get(id, {}) as Dictionary).get("attended", false))


func it_noticed(id: String) -> bool:
	return bool((_places.get(id, {}) as Dictionary).get("it", false))


## How much more a place is worth showing you for what was and wasn't noticed (1 = nothing known).
func regard(id: String) -> float:
	if not enabled() or not passed(id):
		return 1.0
	var c := _sec("noticed")
	return _n(c, "passed_weight", 2.2) * (_n(c, "both_weight", 1.4) if it_noticed(id) else 1.0)


# ---- your tastes --------------------------------------------------------------------------------

## You gave a thing with these tags your attention. `amount` 1 for examining it, less for lingering.
func liked(tags: Array, amount: float = 1.0) -> void:
	if not enabled() or amount <= 0.0:
		return
	var c := _sec("tastes")
	var cap := _n(c, "cap", 30.0)
	for t in tags:
		var tag := String(t)
		_tastes[tag] = minf(float(_tastes.get(tag, 0.0)) + amount, cap)
	var most := int(_n(c, "max_tags", 24.0))
	while _tastes.size() > most:
		var low := ""
		for tag in _tastes:
			if low == "" or float(_tastes[tag]) < float(_tastes[low]):
				low = tag
		_tastes.erase(low)


## A scale round 1 for a thing with these tags: above 1 for the kind of thing you go to. Exactly 1
## until it has seen enough of you to say, and for a thing with no tags.
func taste(tags: Array) -> float:
	if not enabled() or tags.is_empty():
		return 1.0
	var c := _sec("tastes")
	var total := 0.0
	for tag in _tastes:
		total += float(_tastes[tag])
	if total < _n(c, "min_total", 4.0):
		return 1.0
	# How many kinds of thing there are to like: the ones it has seen you go to, the ones on this
	# thing, and never fewer than `breadth` (so one much-visited kind still stands out).
	var kinds := float(_tastes.size())
	var sum := 0.0
	for t in tags:
		if not _tastes.has(String(t)):
			kinds += 1.0
	kinds = maxf(kinds, _n(c, "breadth", 4.0))
	for t in tags:
		sum += (float(_tastes.get(String(t), 0.0)) + 1.0) / ((total + kinds) / kinds)
	var ratio := sum / float(tags.size())
	var sure := total / (total + _n(c, "sure_at", 8.0))
	return clampf(1.0 + _n(c, "gain", 0.6) * (ratio - 1.0) * sure, _n(c, "low", 0.6), _n(c, "high", 1.8))


# ---- what you answer warmly ---------------------------------------------------------------------

## You answered one of its own behaviours: `answer` above 0 is a yes, below a no (-1..1).
func answer(key: String, amount: float) -> void:
	if not enabled() or key == "":
		return
	var c := _sec("likes")
	var w := float(_likes.get(key, 0.0))
	var target := 1.0 if amount > 0.0 else -1.0
	w += (target - w) * clampf(_n(c, "rate", 0.2) * absf(amount), 0.0, 1.0)
	_likes[key] = clampf(w, -1.0, 1.0)


func weight(key: String) -> float:
	return float(_likes.get(key, 0.0))


## The scale on that behaviour: 1 with nothing learned, down to its band's low when you always say
## no and up to its high when you always say yes. Bands are per key in the config (`bands`), with
## `band` as the default.
func liking(key: String) -> float:
	if not enabled():
		return 1.0
	var w := float(_likes.get(key, 0.0))
	if w == 0.0:
		return 1.0
	var c := _sec("likes")
	var band: Variant = (c.get("bands", {}) as Dictionary).get(key, c.get("band", [0.7, 1.3]))
	var lo := 0.7
	var hi := 1.3
	if band is Array and (band as Array).size() >= 2:
		lo = float(band[0])
		hi = float(band[1])
	return lerpf(1.0, hi, w) if w > 0.0 else lerpf(1.0, lo, -w)


# ---- saving -------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var t := {}
	for tag in _tastes:
		t[tag] = snappedf(float(_tastes[tag]), 0.01)
	var l := {}
	for key in _likes:
		l[key] = snappedf(float(_likes[key]), 0.001)
	return { "tastes": t, "likes": l }


func load(data: Variant) -> void:
	_tastes = {}
	_likes = {}
	if not (data is Dictionary):
		return
	var t: Variant = (data as Dictionary).get("tastes")
	if t is Dictionary:
		for tag in t:
			if (t[tag] is float or t[tag] is int) and float(t[tag]) > 0.0 and _tastes.size() < 64:
				_tastes[String(tag)] = float(t[tag])
	var l: Variant = (data as Dictionary).get("likes")
	if l is Dictionary:
		for key in l:
			if (l[key] is float or l[key] is int) and _likes.size() < 32:
				_likes[String(key)] = clampf(float(l[key]), -1.0, 1.0)


func snapshot() -> Dictionary:
	var top: Array = _tastes.keys()
	top.sort_custom(func(a, b): return float(_tastes[a]) > float(_tastes[b]))
	var n_passed := 0
	for id in _places:
		if bool(_places[id]["passed"]):
			n_passed += 1
	return {
		"seems": seems,
		"pace": pace,
		"restless": restless,
		"tastes": top.slice(0, 3),
		"likes": _likes.duplicate(),
		"passed": n_passed,
	}
