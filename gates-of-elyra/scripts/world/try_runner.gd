class_name TryRunner
extends WayRunner
## A TRICK BEING PLAYED ON YOU (L-14, docs/companion-design.md, "It tries things on you"): the simple steps of a habit
## (WayRunner), and a few more that watch what YOU do. It stays hidden until you come looking; it dashes off and waits
## to be chased; it sits in your way until you're nearly upon it. Pure, and every step still ends by itself.
##
## More facts, each frame: came (px you have come toward it, by your own walking, since it began), coming (you're on your
## way to it this moment), yes (you have joined in), hide { spot, lean } where there is somewhere, thing (a wandering
## animal it means to pass for), them (where the ones like it are), shape (the animal it will pretend to be).

enum { GOING, THERE, OUT, LET }

const LEAN_PACE := 84.0      # px/s leaning out and back
const LEAN_FOR := 0.75       # s it looks at you, leant out
const HOLD := 4.0            # px: near enough to where it means to stand still

## You have done just what the trick was for: found it, caught it.
var joined := false
## It never got to where it was going, so nothing has been shown yet.
var lost := false
## The animal it's pretending to be ("" for itself).
var guise := ""
## It's out of sight on purpose, so nothing should give it away.
var hidden := false
## It means to sit where it is.
var sits := false

var _phase := GOING
var _leg := 0.0              # seconds in this part of the step
var _hid := 0.0              # seconds out of sight
var _peek_in := 1.0
var _lean_way := 1.0
var _left := 0               # times it will still run off
var _came_at := 0.0
var _rolls := 0


func _init(a_way: Dictionary = {}, steps: Array = [], a_hand: float = 1.0, roll: float = 0.0, more: Array = []) -> void:
	super(a_way, steps, a_hand, roll, more)
	behavior = "try"


func step(dt: float, f: Dictionary) -> Dictionary:
	hidden = false
	sits = false
	return super(dt, f)


# "if": "yes" is only for when you have joined in, "no" for when you haven't.
func _skips(s: Dictionary, _f: Dictionary) -> bool:
	match String(s.get("if", "")):
		"yes": return not (joined or bool(_f.get("yes", false)))
		"no": return joined or bool(_f.get("yes", false))
	return false


func _do(s: Dictionary, dt: float, f: Dictionary, out: Dictionary) -> bool:
	if _new:
		_phase = GOING
		_leg = 0.0
	else:
		_leg += dt
	match String(s["do"]):
		"hide": return _hide(s, dt, f, out)
		"bow":
			if _new:
				(out["reactions"] as Array).append("bow")
			return _t >= float(s["for"])
		"tease": return _tease(s, dt, f, out)
		"behind": return _behind(s, f, out)
		"block": return _block(s, f, out)
		"stalk": return _stalk(s, f, out)
		"wear":
			guise = String(f.get("shape", ""))
			return true
		"unwear":
			guise = ""
			return true
		"pretend": return _pretend(s, f, out)
	return super(s, dt, f, out)


# ---- Hiding -------------------------------------------------------------------------------------

# Behind something, out of sight, until you find it or it can't keep it up any longer. Every couple of seconds it leans
# out to see what you're doing; not while you're on your way over, when it holds its breath.
func _hide(s: Dictionary, dt: float, f: Dictionary, out: Dictionary) -> bool:
	if not f.has("hide"):
		return true
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	var spot: Vector2 = f["hide"]["spot"]
	if _phase == GOING:
		var d := at.distance_to(spot)
		if d <= HOLD:
			_to(THERE)
			_hid = 0.0
			_peek_in = 0.9 + 0.8 * _dice()
		elif _leg >= float(s.get("getting", 6.0)):
			lost = true
			return true
		else:
			_walk_to(out, at, spot, _pace(s, f))
			return false
	_hid += dt
	hidden = true
	if you.distance_to(at) <= float(s["found"]):
		joined = not bool(s.get("passing", false))
		return true
	if _hid >= float(s["max"]) or (bool(s.get("passing", false)) and (spot - you).dot(f["heading"]) < 0.0):
		return true
	var coming: bool = f.get("coming", false)
	if _phase == OUT:
		var leant := spot + Vector2(_lean_way * float(f["hide"]["lean"]), 0.0)
		if coming or _leg >= float(f["hide"]["lean"]) / LEAN_PACE + LEAN_FOR:
			_to(THERE)
			_peek_in = 1.3 + 1.4 * _dice()
		elif at.distance_to(leant) > 2.0:
			_walk_to(out, at, leant, LEAN_PACE)
			out["look_at"] = you
	if _phase == THERE:
		if at.distance_to(spot) > 2.0:
			_walk_to(out, at, spot, LEAN_PACE)
			out["look_at"] = you
		else:
			out["look_at"] = at + Vector2(0.0, 60.0)   # nose to the trunk, so that no tail sticks out
			if coming:
				_peek_in = maxf(_peek_in, 0.6)
		_peek_in -= dt
		if _peek_in <= 0.0 and not bool(s.get("quiet", false)):
			_to(OUT)
			# Round the side you're on, or either when you're straight across from it.
			var across := you.x - spot.x
			_lean_way = signf(across) if absf(across) > 24.0 else -_lean_way if _dice() < 0.7 else _lean_way
	return false


# ---- Teasing ------------------------------------------------------------------------------------

# Off it goes, then it looks back to see if you're coming. Each time you do (you've come `lead` px, or you're `near`)
# it's off again, until it lets you have it.
func _tease(s: Dictionary, dt: float, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	if _new:
		_left = int(s["times"])
		_run_off(s, f)
	match _phase:
		GOING:
			var d := at.distance_to(_mark)
			if d < _best - 1.0:
				_best = d
				_stuck = 0.0
			else:
				_stuck += dt
			if d > 9.0 and _leg < 1.6 and _stuck < 0.3:
				_walk_to(out, at, _mark, _pace(s, f), false)
				return false
			_to(THERE)
			_came_at = float(f.get("came", 0.0))
			(out["reactions"] as Array).append("bow")
		THERE:
			if you.distance_to(at) <= float(s["near"]) or float(f.get("came", 0.0)) - _came_at >= float(s.get("lead", 26.0)):
				if _left <= 0:
					_to(LET)
				else:
					_left -= 1
					_to(GOING)
					_run_off(s, f)
					(out["reactions"] as Array).append("hop")
			elif _leg >= float(s["max"]):
				return true
		LET:
			if you.distance_to(at) <= float(s.get("let", 34.0)):
				joined = true
				return true
			return _leg >= 4.5
	return false


# Away from you and a little to one side, never so far off that you'd lose it.
func _run_off(s: Dictionary, f: Dictionary) -> void:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	var way_off := _from(you, at).rotated(hand * lerpf(0.35, 0.95, _dice()) * (1.0 if _left % 2 == 0 else -1.0))
	_mark = at + way_off * float(s["away"])
	if _mark.distance_to(you) > 190.0:
		_mark = you + (_mark - you).normalized() * 190.0
	_best = INF
	_stuck = 0.0


# ---- About you ----------------------------------------------------------------------------------

# It keeps at your back: turn round, and it's round there too.
func _behind(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	var spot := you - (f["heading"] as Vector2) * float(s["off"])
	var d := at.distance_to(spot)
	if d > 5.0:
		out["move_target"] = round_you(at, spot, you, hand)
		out["desired_speed"] = clampf(d * 4.0, 40.0, float(f["paces"]["dash"]))
	return _t >= float(s["max"])


# Out ahead of you, and down it sits, right in your way, looking up at you. It hops aside rather than be walked into.
func _block(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	var v: Vector2 = f["player_velocity"]
	var h: Vector2 = f["heading"]
	match _phase:
		GOING:
			var ahead := (at - you).dot(h)
			if (ahead >= float(s["off"]) * 0.85 and absf((at - you).cross(h)) < 14.0) or _leg >= 3.0:
				_to(THERE)
				_mark = at
				lost = ahead < 60.0
				return lost
			out["move_target"] = round_you(at, you + h * float(s["off"]) + v * 0.15, you, hand)
			out["desired_speed"] = _pace(s, f)
			out["look_at"] = at + h * 60.0
		THERE:
			sits = true
			var d := at.distance_to(you)
			if v.length() > 12.0 and d <= float(s["aside"]) + v.length() * 0.08:
				_to(OUT)
				var side := v.normalized().orthogonal()
				_mark = at + side * (30.0 if side.dot(at - you) >= 0.0 else -30.0)
				(out["reactions"] as Array).append("hop")
			elif (at - you).dot(h) < -12.0 or _leg >= float(s["max"]) or (v.length() <= 12.0 and _leg > 0.4 and d < 120.0 and bool(f.get("yes", false))):
				return true
		OUT:
			if at.distance_to(_mark) <= 6.0 or _leg >= 0.5:
				return true
			_walk_to(out, at, _mark, float(f["paces"]["dash"]), false)
			out["look_at"] = you
	return false


# Up behind you, low and slow. The moment you turn round it's stock still, looking at something else altogether.
func _stalk(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	var to_it := at - you
	var d := to_it.length()
	if d <= float(s["to"]) or _t >= float(s["max"]):
		return true
	var seen := (f["heading"] as Vector2).dot(to_it / maxf(d, 1.0)) > 0.3
	if seen or (f["player_velocity"] as Vector2).length() > 20.0:
		out["look_at"] = at + to_it.orthogonal().normalized() * hand * 90.0
		return false
	out["move_target"] = you
	out["desired_speed"] = _pace(s, f)
	return false


# Somebody else entirely, going about their business: it never looks your way for more than a moment.
func _pretend(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	if _new:
		_mark = _wander_spot(s, f)
		_came_at = float(f.get("came", 0.0))
	if you.distance_to(at) <= float(s["found"]) and float(f.get("came", 0.0)) - _came_at > 12.0:
		joined = true
		return true
	if bool(f.get("yes", false)) or _t >= float(s["max"]):
		return true
	if _phase == GOING:
		if at.distance_to(_mark) > 5.0 and _leg < 4.0:
			_walk_to(out, at, _mark, float(f["paces"]["walk"]) * 0.85)
			return false
		_to(THERE)
	# It stands about, looking at nothing much; a quick look at you, to see if you're fooled.
	out["look_at"] = you if _leg > 1.0 and _leg < 1.5 else at + Vector2(hand * 60.0, 30.0) if _leg < 1.0 else at - Vector2(hand * 60.0, 10.0)
	if _leg >= 2.4:
		_to(GOING)
		_mark = _wander_spot(s, f)
	return false


func _wander_spot(s: Dictionary, f: Dictionary) -> Vector2:
	if String(s.get("among", "")) == "them" and not (f.get("them", []) as Array).is_empty():
		var at: Vector2 = f["companion_pos"]
		var best: Vector2 = f["them"][0]
		for t in f["them"]:
			if at.distance_squared_to(t) < at.distance_squared_to(best):
				best = t
		return best + Vector2.from_angle(_dice() * TAU) * lerpf(20.0, 34.0, _dice())
	_lean_way = -_lean_way   # past in front of you, one way and then the other
	return (f["player_pos"] as Vector2) + Vector2(_lean_way * lerpf(62.0, 96.0, _dice()), lerpf(16.0, 44.0, _dice()))


# ---- Odds and ends ------------------------------------------------------------------------------

func _to(phase: int) -> void:
	_phase = phase
	_leg = 0.0


# Toward a place, slowing as it gets there unless it's in a hurry.
func _walk_to(out: Dictionary, at: Vector2, goal: Vector2, pace: float, gently := true) -> void:
	var d := at.distance_to(goal)
	out["move_target"] = goal
	out["desired_speed"] = pace * (lerpf(0.35, 1.0, clampf(d / 24.0, 0.0, 1.0)) if gently else 1.0)
	out["look_at"] = goal


# A chance like any other, but the same each time this trick is played with the same first roll.
func _dice() -> float:
	_rolls += 1
	return fposmod(sin(_rolls * 12.9898 + _away * 78.233) * 43758.5453, 1.0)


func _is_by_you(to: String) -> bool:
	return to == "side" or to == "behind" or super(to)


func _place(to: String, off: float, f: Dictionary) -> Vector2:
	var you: Vector2 = f["player_pos"]
	match to:
		"side":   # beside you, where neither of you hides the other
			return you + Vector2((1.0 if (f["companion_pos"] as Vector2).x >= you.x else -1.0) * off, 4.0)
		"behind":
			return you - (f["heading"] as Vector2) * off
	return super(to, off, f)


# A start back from you, not from a thing.
func _back(s: Dictionary, f: Dictionary, out: Dictionary) -> bool:
	if String(s.get("from", "")) != "you":
		return super(s, f, out)
	var g := f.duplicate(false)
	g["thing"] = f["player_pos"]
	return super(s, g, out)
