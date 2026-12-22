class_name WayRunner
extends RefCounted
## A HABIT BEING DONE (L-12, docs/companion-design.md, "Ways of its own"): plays the few simple steps of one way (they
## are written in data/ways.json) from wherever the companion and its player really are. Pure: plain facts in, where to
## go and what to look at out, an empty answer once it is over.
##
## Every step ends by itself: a place it can't get to counts as reached once it stops getting nearer, and each has a time
## it gives up after. So a habit can be cut short at any moment, and can never leave the companion stuck.
##
## facts, each frame: companion_pos, player_pos, player_velocity, heading (the way you're going, or last went), paces
## { creep, walk, trot, run, dash }, stood (where you were standing before you set off), and where there is one:
## thing (it may move), door (where you came in), water (the nearest edge).

const ARRIVE := 4.0          # near enough to a place it walks to
const STUCK := 0.6           # seconds of getting no nearer that count as having got there
const HOP_TIME := 0.42       # one hop

var way: Dictionary = {}
var behavior := "way"        # what its body is told it's doing
var hand := 1.0              # which way round it goes: 1 or -1
var total := 0.0
var _steps: Array = []
var _i := 0
var _t := 0.0
var _new := true             # this step has only just begun
var _mark := Vector2.ZERO    # a place worked out once, as the step began
var _best := INF
var _stuck := 0.0
var _angle := 0.0
var _swept := 0.0
var _hops := 0
var _far := 0.0              # seconds spent getting to the ring it's to go round
var _away := 0.0             # a direction for turning round in, where nothing else says


## `more`: steps to add at the end (a look at you, the first few times it does something).
func _init(a_way: Dictionary = {}, steps: Array = [], a_hand: float = 1.0, roll: float = 0.0, more: Array = []) -> void:
	way = a_way
	_steps = steps + more
	hand = a_hand
	_away = roll * TAU


func id() -> String:
	return String(way.get("id", ""))


## The step it's on ("" when it's over).
func doing() -> String:
	return String(_steps[_i]["do"]) if _i < _steps.size() else ""


## Whether what it's doing just now only works while you stand still (walking round you).
func needs_you_still() -> bool:
	return _i < _steps.size() and String(_steps[_i]["do"]) == "circle" and String(_steps[_i]["of"]) == "you"


## One frame of it: { behavior, move_target, desired_speed, look_at, reactions }, or {} when it is over.
func step(dt: float, f: Dictionary) -> Dictionary:
	total += dt
	_t += dt
	var out := {
		"behavior": behavior, "move_target": f["companion_pos"], "desired_speed": 0.0,
		"look_at": f["player_pos"], "reactions": [],
	}
	while _i < _steps.size():
		var s: Dictionary = _steps[_i]
		if not (_new and _skips(s, f)) and not _do(s, dt, f, out):
			_new = false
			return out
		# Over: the next one begins in this same frame.
		_i += 1
		_new = true
		_t = 0.0
		_best = INF
		_stuck = 0.0
		_far = 0.0
		dt = 0.0
	return {}


# Whether a step is passed over altogether, asked as it comes up.
func _skips(_s: Dictionary, _f: Dictionary) -> bool:
	return false


# One frame of one step, written into `out`. True when the step is over.
func _do(s: Dictionary, dt: float, f: Dictionary, out: Dictionary) -> bool:
	match String(s["do"]):
		"go": return _go(s, dt, f, out)
		"look": return _look(s, f, out)
		"circle": return _circle(s, dt, f, out)
		"hop": return _hop(s, f, out)
		"wait":
			out["look_at"] = f["player_pos"]
			return (f["companion_pos"] as Vector2).distance_to(f["player_pos"]) <= float(s["near"]) or _t >= float(s["max"])
		"back": return _back(s, f, out)
		"lie":
			out["behavior"] = "at_rest"
			out["look_at"] = f["player_pos"]
			return _t >= float(s["for"]) or (f["player_velocity"] as Vector2).length() > 30.0
	return true


func _go(s: Dictionary, dt: float, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var to := String(s["to"])
	var off := float(s["off"])
	if _new and to == "out":
		_mark = at + _from(f["player_pos"], at) * off
	var goal := _place(to, off, f)
	var d := at.distance_to(goal)
	var pace := _pace(s, f)
	var with_you := _is_by_you(to)
	var you_speed := (f["player_velocity"] as Vector2).length()
	if with_you and you_speed > 20.0:
		# The place moves as you do: your speed, and a little more for every step it is short of it.
		pace = clampf(you_speed + d * 1.2, pace, maxf(pace, float(f["paces"]["dash"])))
	elif d < _best - 1.0:
		_best = d
		_stuck = 0.0
	else:
		_stuck += dt
	if d <= maxf(ARRIVE, pace * 0.06) or _t >= float(s["max"]) or _stuck > STUCK:
		return true
	if pace < 110.0:
		pace *= lerpf(0.55, 1.0, clampf(d / 26.0, 0.0, 1.0))   # it slows as it gets there
	out["move_target"] = round_you(at, goal, f["player_pos"], hand)
	out["desired_speed"] = pace
	out["look_at"] = f["thing"] if (to == "thing" or to == "beside") and f.has("thing") else goal
	return false


# Places that go where you go.
func _is_by_you(to: String) -> bool:
	return to == "you" or to == "front" or to == "ahead" or to == "feet"


## The way to somewhere on your far side: past you, not through you. The goal itself when you aren't in the way.
static func round_you(at: Vector2, goal: Vector2, you: Vector2, hand_way: float) -> Vector2:
	var line := goal - at
	var length := line.length()
	if length < 10.0:
		return goal
	var dir := line / length
	var along := (you - at).dot(dir)
	if along < 4.0 or along > length - 4.0:
		return goal
	var gap := at + dir * along - you
	if gap.length() >= 20.0:
		return goal
	var side := gap.normalized() if gap.length() > 2.0 else dir.orthogonal() * hand_way
	return you + side * 25.0


func _look(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	if _new and s.has("cue"):
		(out["reactions"] as Array).append(String(s["cue"]))
	out["look_at"] = _sight(String(s["at"]), f)
	return _t >= float(s["for"])


func _circle(s: Dictionary, dt: float, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var r := float(s["r"])
	var of := String(s["of"])
	if _new:
		_swept = 0.0
		if of == "self":
			_mark = at - Vector2.from_angle(_away) * r   # it is on the ring already
	var centre: Vector2 = _mark if of == "self" else f["player_pos"] if of == "you" else _place("thing", 0.0, f)
	var rel := at - centre
	if rel.length() < 0.5:
		rel = Vector2.from_angle(_away) * 0.5
	var a := rel.angle()
	if not _new:
		_swept += angle_difference(_angle, a) * hand
	_angle = a
	if _swept >= float(s["turns"]) * TAU - 0.3 or _t >= float(s["max"]):
		return true
	var pace := _pace(s, f)
	if rel.length() > r + 24.0:
		# Still on its way there: it comes along at a trot, and hasn't begun yet.
		pace = maxf(pace, float(f["paces"]["trot"]))
		_swept = 0.0
		_far += dt
		if _far < 5.0:
			_t -= dt
	# Along the ring, drawn in or let out to it, and turned in a little early for the body's own swing.
	var out_way := rel.normalized()
	var way_on := out_way.rotated(hand * PI * 0.5) - out_way * clampf((rel.length() - r) / 12.0, -1.0, 1.5)
	way_on = way_on.normalized().rotated(hand * minf(0.9, pace / r * 0.12))
	out["move_target"] = at + way_on * 40.0
	out["desired_speed"] = pace
	match String(s.get("look", "")):
		"thing": out["look_at"] = _place("thing", 0.0, f)
		"down": out["look_at"] = at + way_on * 12.0
		_: out["look_at"] = at + way_on * 40.0
	return false


func _hop(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	var times := int(s["times"])
	if _new:
		_hops = 0
	if _hops < times and _t >= _hops * HOP_TIME:
		_hops += 1
		(out["reactions"] as Array).append("hop")
	out["look_at"] = f.get("thing", f["player_pos"])
	return _t >= times * HOP_TIME


# A start back from the thing: quick, and over at once.
func _back(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var thing := _place("thing", 0.0, f)
	if _new:
		_mark = at + _from(thing, at) * float(s["off"])
		(out["reactions"] as Array).append("hop")
	out["look_at"] = thing
	if at.distance_to(_mark) <= 6.0 or _t >= 0.7:
		return true
	out["move_target"] = _mark
	out["desired_speed"] = float(f["paces"]["run"])
	return false


func _pace(s: Dictionary, f: Dictionary) -> float:
	return float((f["paces"] as Dictionary).get(String(s.get("pace", "walk")), 64.0))


# From one place toward another; from right on top of it, the way it happened to be going to turn.
func _from(centre: Vector2, at: Vector2) -> Vector2:
	var d := at - centre
	return d.normalized() if d.length() > 1.0 else Vector2.from_angle(_away)


# Where a step goes, `off` short of (or beyond) what it names. A thing with no place is where it already is.
func _place(to: String, off: float, f: Dictionary) -> Vector2:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	match to:
		"thing", "water":
			var t: Vector2 = f.get("water", at) if to == "water" else f.get("thing", at)
			return t + _from(t, at) * off
		"under":
			return (f.get("thing", at) as Vector2) + Vector2(4.0 * hand, off)
		"beside":
			# With its nose to it, and neither of them hidden: at the nearer end of it, unless that's where you are.
			var by: Vector2 = f.get("thing", at)
			var end := signf(at.x - by.x) if absf(at.x - by.x) > 1.0 else hand
			if you.distance_to(by + Vector2(end * off, 6.0)) < 18.0:
				end = -end
			return by + Vector2(end * off, 6.0)
		"you":
			return you + _from(you, at) * off
		"front", "ahead":
			return you + (f["heading"] as Vector2) * off
		"feet":
			return you + Vector2(0.0, off)
		"stood":
			var from: Vector2 = f.get("stood", at)
			return from + _from(from, at) * off
		"out":
			return _mark
	return at


# What it looks at: a point on the ground out that way.
func _sight(what: String, f: Dictionary) -> Vector2:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	match what:
		"thing": return f.get("thing", you)
		"water": return f.get("water", you)
		"door": return f.get("door", at - (f["heading"] as Vector2) * 120.0)
		"stood": return f.get("stood", you)
		"back": return at - (f["heading"] as Vector2) * 120.0
		"far": return at + (f["heading"] as Vector2) * 160.0
		"away": return at + _from(you, at) * 120.0
		"down": return at + _from(you, at) * -8.0
		"n": return at + Vector2(0.0, -120.0)
		"s": return at + Vector2(0.0, 120.0)
		"e": return at + Vector2(120.0, 0.0)
		"w": return at + Vector2(-120.0, 0.0)
	return you
