class_name CompanionWants
extends RefCounted
## L-6, WANTS OF ITS OWN (docs/companion-design.md): a need that has built up (A-1) can open a
## WANT, a small project lasting a minute or two, so the companion sometimes has somewhere it
## wants to go and ASKS you. Pure; not saved (it is today's wish, not who it is).
##
##   show   curiosity has built while you stood about. It tugs: looks at you, takes a few steps
##          toward a place, looks back, up to a few times. Come with it and it leads you there
##          (waiting if you fall behind), is delighted on arriving, and the place warms in its
##          memory. The place is somewhere it likes (a warm place it remembers) or something it
##          has noticed that you have never been to.
##   rest   it is tired and you are still walking. It stops, sits back and looks at you. Stop
##          near it and it lies down at once; walk on and it comes along.
##
## The rules that keep it a companion and not a nag:
##   * It only ever asks. Not coming is never a failure: it lets out a breath and comes along.
##   * A want you turned down backs off for minutes, longer each time, and a place turned down
##     twice is not asked for again this visit.
##   * A Call is a "no". A pet is enjoyed and the want carries on. Any other order drops it
##     quietly. A look at something you did (a higher band) only pauses it: the want is picked
##     back up if that was brief, and quietly dropped if not.
##   * A fresh companion does not ask (it has its own way of going off: it roams); asking grows
##     with bond.
##
## The action (CompanionActions.WantAction) owns no rules: it asks this each frame what to do.

const NONE := ""

var kind := NONE            # "" | "show" | "rest"
var step := ""              # show: "ask" | "lead" | "arrive"      rest: "ask" | "settle"
var dest := Vector2.ZERO
var dest_id := ""
var dest_why := ""          # "likes" | "noticed" | "saw you pass" (M-3)

var _cfg: Dictionary = {}
var _backoff := 0.0         # seconds until it may want anything again
var _consider := 0.0        # seconds until it next weighs up whether to ask
var _declines := 0          # this visit
var _declined: Dictionary = {}   # place id -> times turned down this visit
var _shown: Dictionary = {}      # place id -> true, taken there this visit
var _still := 0.0           # seconds you have been standing about
var _walking := 0.0         # seconds you have been walking
var _held := 0.0            # seconds the want has been pushed aside by something else
var _t := 0.0               # seconds into the current step
var _tug := 0               # which tug of the ask it is on
var _tug_from := Vector2.ZERO
var _coming := 0.0          # seconds you have been coming its way
var _leaving := 0.0         # seconds you have been walking off
var _ask_dist := 0.0        # how far you were from the place when it asked
var _waiting := 0.0         # seconds it has waited for you on the way
var _cue: Array = []        # one-shot reactions for the next intent
var _arrived := false
var _result := ""           # the last want's end, for the debug readout


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg
	_consider = _num("first_after", 45.0)


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func active() -> bool:
	return kind != NONE


## Coming into a world: nothing carries over, and it settles in before it asks for anything.
func arrive() -> void:
	_clear()
	_declines = 0
	_declined = {}
	_shown = {}
	_backoff = 0.0
	_consider = _num("first_after", 45.0)
	_still = 0.0
	_walking = 0.0
	_result = ""


# ---- choosing a place ---------------------------------------------------------------------------

## The places it might want to take you. `things` [{ id, kind, pos }] are what is about (things
## to examine, seats), `known` says whether YOU have been to one before, `warm` [{ x, y, w }]
## are the places its memory holds here. Returns [{ id, pos, why, weight }].
## M-3: `regard` (id -> scale) says how much more a thing is worth showing for what you did and didn't
## notice (you walked past it), and `taste` (tags -> scale) how much it is your kind of thing.
func candidates(player_pos: Vector2, things: Array, known: Callable, warm: Array,
		regard: Callable = Callable(), taste: Callable = Callable()) -> Array:
	var out: Array = []
	var near := _num("place_min", 160.0)
	var far := _num("place_max", 620.0)
	for p in warm:
		var at := Vector2(float(p["x"]), float(p["y"]))
		var d := at.distance_to(player_pos)
		var w := float(p.get("w", 0.0))
		var id := "warm:%d,%d" % [int(at.x / 40.0), int(at.y / 40.0)]
		if d < near or d > far or w < _num("like_min", 0.5) or _skip(id):
			continue
		out.append({ "id": id, "pos": at, "why": "likes", "weight": _num("like_weight", 1.0) * minf(w, _num("like_cap", 3.0)) })
	var kinds: Array = _cfg.get("thing_kinds", ["examine", "sit"])
	for t in things:
		if not kinds.has(String(t.get("kind", ""))):
			continue
		var at: Vector2 = t["pos"]
		var d := at.distance_to(player_pos)
		var id := String(t["id"])
		if d < near or d > far or _skip(id):
			continue
		# Something you have never been to is worth showing; an old haunt much less so.
		var is_known := bool(known.call(id))
		var w := _num("new_weight", 1.0) if not is_known else _num("old_weight", 0.15)
		var why := "noticed"
		if not is_known and regard.is_valid():
			var r := float(regard.call(id))
			if r != 1.0:
				w *= r
				why = "saw you pass"
		if taste.is_valid():
			w *= float(taste.call(t.get("tags", [])))
		if w > 0.0:
			out.append({ "id": id, "pos": at, "why": why, "weight": w })
	return out


func _skip(id: String) -> bool:
	return _shown.has(id) or int(_declined.get(id, 0)) >= int(_num("place_declines", 2.0))


## One of `list` by weight, with `roll` in 0..1. {} if there is nothing.
static func pick(list: Array, roll: float) -> Dictionary:
	var total := 0.0
	for c in list:
		total += float(c["weight"])
	if total <= 0.0:
		return {}
	var at := clampf(roll, 0.0, 0.9999) * total
	for c in list:
		at -= float(c["weight"])
		if at < 0.0:
			return c
	return list[list.size() - 1]


# ---- opening a want -----------------------------------------------------------------------------

## Each frame while no want is open. facts: { delta, player_pos, player_speed, companion_pos, bond,
## energy, curiosity, seated (you are sitting), roll, roll_b, things, known (Callable), warm, regard and
## taste (Callables, M-3), like_show / like_rest (M-3: scales on how readily it asks, from how you have
## answered before), ask (M-3: 0 when you seem too busy to be asked) }.
## Returns true when a want has just opened.
func consider(facts: Dictionary) -> bool:
	var delta := float(facts.get("delta", 0.0))
	var speed := float(facts.get("player_speed", 0.0))
	if speed <= _num("still_speed", 12.0):
		_still += delta
		_walking = 0.0
	else:
		_walking += delta
		_still = 0.0
	_backoff = maxf(0.0, _backoff - delta)
	_consider = maxf(0.0, _consider - delta)
	if _backoff > 0.0 or _consider > 0.0:
		return false
	var bond := clampf(float(facts.get("bond", 0.0)), 0.0, 1.0)
	if bond < _num("min_bond", 0.2):
		return false
	var player_pos: Vector2 = facts["player_pos"]
	var companion_pos: Vector2 = facts["companion_pos"]
	if companion_pos.distance_to(player_pos) > _num("ask_reach", 260.0):
		return false
	var keen := lerpf(_num("chance_low", 0.25), _num("chance_high", 0.85), bond) * float(facts.get("ask", 1.0))
	var energy := float(facts.get("energy", 1.0))

	# Tired, and you are still going: it would like to stop.
	if energy <= _num("rest_at", 0.3) and _walking >= _num("rest_walking", 15.0):
		_consider = _num("consider_every", 20.0)
		if float(facts.get("roll", 1.0)) < keen * float(facts.get("like_rest", 1.0)):
			_open("rest", "ask")
			_cue = ["look"]
			return true
		return false

	# It has been quiet a while, and there is somewhere it would like to take you.
	if float(facts.get("curiosity", 0.0)) >= _num("show_at", 0.8) and energy >= _num("show_min_energy", 0.35) \
			and _still >= _num("show_still", 3.0):
		_consider = _num("consider_every", 20.0)
		if float(facts.get("roll", 1.0)) >= keen * float(facts.get("like_show", 1.0)):
			return false
		var c := pick(candidates(player_pos, facts.get("things", []), facts.get("known", func(_id): return false),
			facts.get("warm", []), facts.get("regard", Callable()), facts.get("taste", Callable())), float(facts.get("roll_b", 0.0)))
		if c.is_empty():
			return false
		_open("show", "ask")
		dest = c["pos"]
		dest_id = String(c["id"])
		dest_why = String(c["why"])
		_ask_dist = player_pos.distance_to(dest)
		_tug_from = companion_pos
		_cue = ["perk"]
		return true
	return false


func _open(k: String, s: String) -> void:
	kind = k
	step = s
	_t = 0.0
	_tug = 0
	_coming = 0.0
	_leaving = 0.0
	_waiting = 0.0
	_held = 0.0
	_arrived = false


# ---- being pushed aside, and orders -------------------------------------------------------------

## A frame in which something else (a look at what you did, a pet) had the companion instead.
func held(delta: float) -> void:
	if kind == NONE:
		return
	_held += delta
	if _held >= _num("resume_window", 20.0):
		_drop("lost")


## An order was given. A Call says no; a pet is welcome and changes nothing; anything else is
## you needing it for something, so the want is dropped without counting against it.
func ordered(command: String) -> void:
	if kind == NONE or command == "" or command == "pet":
		return
	if command == "come":
		_decline()
	else:
		_drop("ordered")


func _drop(why: String) -> void:
	_result = why
	_backoff = maxf(_backoff, _num("drop_backoff", 60.0))
	_clear()


func _decline() -> void:
	_result = "declined"
	_declines += 1
	if dest_id != "":
		_declined[dest_id] = int(_declined.get(dest_id, 0)) + 1
	_backoff = minf(_num("decline_backoff", 180.0) * float(_declines), _num("decline_backoff_max", 600.0))
	_clear()


func _clear() -> void:
	kind = NONE
	step = ""
	dest_id = ""
	dest_why = ""
	_cue = []


# ---- doing it -----------------------------------------------------------------------------------

## One frame of the open want. facts: { delta, player_pos, player_velocity, companion_pos, bond,
## walk_speed, run_speed }. Returns { move_target, speed, look_at, behavior, reactions, done
## ("" | "shown" | "rested" | "declined"), sigh }. `done` is set on the frame it ends.
func act(facts: Dictionary) -> Dictionary:
	var delta := float(facts.get("delta", 0.0))
	var player_pos: Vector2 = facts["player_pos"]
	var pv: Vector2 = facts.get("player_velocity", Vector2.ZERO)
	var companion_pos: Vector2 = facts["companion_pos"]
	var bond := clampf(float(facts.get("bond", 0.0)), 0.0, 1.0)
	var walk := float(facts.get("walk_speed", 64.0))
	var out := { "move_target": companion_pos, "speed": 0.0, "look_at": player_pos, "behavior": "want",
		"reactions": _cue, "done": "" }
	_cue = []
	if _held > 0.0:
		# Picked back up after something else had it.
		_held = 0.0
		(out["reactions"] as Array).append("perk")
		if step == "ask":
			_t = 0.0
			_tug_from = companion_pos
	_t += delta
	var moving := pv.length() > _num("still_speed", 12.0)

	if kind == "rest":
		return _act_rest(out, delta, player_pos, companion_pos, moving, walk)

	match step:
		"ask":
			# A tug: look at you, a few steps toward the place, look back. Then again.
			var look := _num("tug_look", 0.9)
			var back := _num("tug_back", 1.5)
			var reach := _tug_from + _toward(_tug_from, dest) * _num("tug_steps", 46.0)
			if _t < look:
				out["look_at"] = player_pos
			elif companion_pos.distance_to(reach) > 6.0 and _t < look + _num("tug_walk_max", 2.0):
				out["move_target"] = reach
				out["speed"] = walk
				out["look_at"] = dest
			else:
				if _t < look + _num("tug_walk_max", 2.0):
					_t = look + _num("tug_walk_max", 2.0)   # it got there: start looking back
				out["look_at"] = player_pos
				if _t >= look + _num("tug_walk_max", 2.0) + back:
					_tug += 1
					_t = look     # the next tug goes straight to the steps
					_tug_from = companion_pos
					if _tug < int(_num("tugs", 3.0)):
						(out["reactions"] as Array).append("hop")
			# Are you coming? Walking its way, or already nearer the place than when it asked.
			var to_it := _toward(player_pos, companion_pos)
			var along := pv.normalized().dot(to_it) if moving else 0.0
			_coming = _coming + delta if along >= _num("coming_dot", 0.35) else 0.0
			_leaving = _leaving + delta if moving and along <= -_num("coming_dot", 0.35) else 0.0
			if _coming >= _num("coming_time", 0.5) or player_pos.distance_to(dest) <= _ask_dist - _num("coming_gain", 40.0):
				step = "lead"
				_t = 0.0
				_waiting = 0.0
				(out["reactions"] as Array).append("hop")
			elif _tug >= int(_num("tugs", 3.0)) or _leaving >= _num("leaving_time", 1.5):
				out["done"] = "declined"
				out["sigh"] = true
				_decline()
		"lead":
			var gap := companion_pos.distance_to(player_pos)
			if companion_pos.distance_to(dest) <= _num("arrive_distance", 40.0):
				step = "arrive"
				_t = 0.0
			elif gap > _num("wait_distance", 170.0):
				# You have fallen behind: it waits, looking back. Only so long.
				_waiting += delta
				out["look_at"] = player_pos
				if _waiting >= lerpf(_num("wait_low", 6.0), _num("wait_high", 12.0), bond):
					out["done"] = "declined"
					out["sigh"] = true
					_decline()
			else:
				_waiting = maxf(0.0, _waiting - delta * 2.0)
				out["move_target"] = dest
				# Your pace when you are at its heels, its own walk otherwise.
				var pace := walk
				if gap < _num("heel_distance", 70.0):
					pace = clampf(pv.length() + _num("heel_lead", 15.0), walk, float(facts.get("run_speed", walk * 2.0)))
				out["speed"] = pace
				out["look_at"] = dest
		"arrive":
			out["look_at"] = dest if _t < _num("arrive_linger", 3.0) * 0.5 else player_pos
			if not _arrived:
				_arrived = true
				_shown[dest_id] = true
				(out["reactions"] as Array).append("delight")
				(out["reactions"] as Array).append("hop")
				out["arrived"] = { "id": dest_id, "pos": dest, "why": dest_why }
			if _t >= _num("arrive_linger", 3.0):
				out["done"] = "shown"
				_result = "shown"
				_backoff = _num("after_show", 240.0)
				_clear()
	return out


func _act_rest(out: Dictionary, delta: float, player_pos: Vector2, companion_pos: Vector2, moving: bool, walk: float) -> Dictionary:
	var gap := companion_pos.distance_to(player_pos)
	if step == "ask":
		# It has stopped and lain down, and watches you go.
		out["behavior"] = "at_rest"
		if not moving:
			_coming += delta
		else:
			_coming = 0.0
		if _coming >= _num("rest_stop_time", 1.2) and gap <= _num("rest_reach", 320.0):
			step = "settle"
			_t = 0.0
		elif _t >= _num("rest_patience", 5.0) or gap > _num("rest_leash", 240.0):
			out["done"] = "declined"
			out["sigh"] = true
			_decline()
	else:
		# You stopped for it: it comes over and lies down straight away.
		if moving:
			out["done"] = "rested"
			_result = "rested"
			_backoff = _num("after_rest", 120.0)
			_clear()
		elif gap > _num("rest_near", 70.0) and not _arrived:
			out["move_target"] = player_pos + _toward(player_pos, companion_pos) * _num("rest_spot", 46.0)
			out["speed"] = walk
		else:
			_arrived = true
			out["behavior"] = "at_rest"
			if _t >= _num("rest_hold", 40.0):
				out["done"] = "rested"
				_result = "rested"
				_backoff = _num("after_rest", 120.0)
				_clear()
	return out


static func _toward(from: Vector2, to: Vector2) -> Vector2:
	var d := to - from
	return d.normalized() if d.length() > 0.001 else Vector2.RIGHT


func snapshot() -> Dictionary:
	return { "kind": kind, "step": step, "tug": _tug, "dest": dest_id, "why": dest_why,
		"backoff": _backoff, "declines": _declines, "last": _result }
