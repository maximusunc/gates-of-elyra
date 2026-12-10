class_name IntentGuess
extends RefCounted
## L-3, READING YOUR INTENT: which nearby place you are walking to, guessed from your path over the
## last second or so, with your habits (L-2, PlayerHabits) as the starting belief.
##
## Each place keeps a smoothed PATH FIT, 0..1: how well your heading points at it, a little
## stronger for nearer places. A place's confidence is its fit, raised by habit, and shared out
## against its strongest rival, so two things in the same direction are each a weaker guess than one alone
## (things within `cluster` px of each other count as one: the two ends of a bench).
## Habit can also speak ALONE, before you've taken a step ("with the rod out you go to that bank"),
## unless you then walk away from it.
##
## update() returns the GOAL: { id, kind, pos, confidence, source: "path" | "habit" }, or {} when
## nothing is clear enough. It holds a goal against small wobbles (a rival must beat it by
## `margin`), so the companion's eyes don't flick between two things.
##
## Pure: no nodes, no RNG. Meant to be called a few times a second, not every frame.
## Tuned by `anticipate.guess` in companion.json.

var _cfg: Dictionary
var _fit: Dictionary = {}     # id -> smoothed path fit
var _away: Dictionary = {}    # id -> seconds you've been walking away from a habit's place
var _goal: Dictionary = {}


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


func goal() -> Dictionary:
	return _goal


## Something new has happened (you did a thing, arrived): what you turned down before is forgotten.
func reset() -> void:
	_away.clear()


## places: [{ id, kind, pos }]. habit: { id: 0..1 } from PlayerHabits.habit().
func update(delta: float, player_pos: Vector2, player_velocity: Vector2, places: Array, habit: Dictionary) -> Dictionary:
	var speed := player_velocity.length()
	var moving := speed >= _num("min_speed", 20.0)
	var dir := player_velocity / speed if moving else Vector2.ZERO
	var radius := _num("radius", 420.0)
	var arrived := _num("arrived", 30.0)
	var sharp := _num("sharpness", 8.0)
	var blend := 1.0 - exp(-delta / maxf(_num("smooth_time", 0.6), 0.001))
	var habit_boost := _num("habit_boost", 2.0)
	var habit_gate := _num("habit_gate", 0.45)
	var away_after := _num("away_after", 1.5)

	var seen := {}        # id -> its weight this round
	var where := {}       # id -> its position
	var best_id := ""
	var best_w := 0.0
	var best_d := INF
	var best_place: Dictionary = {}
	var habit_id := ""
	var habit_v := 0.0
	var habit_place: Dictionary = {}
	for p in places:
		var id := String(p["id"])
		var to: Vector2 = (p["pos"] as Vector2) - player_pos
		var d := to.length()
		var h := float(habit.get(id, 0.0))
		var fit := 0.0
		if moving and d > arrived:
			var along := dir.dot(to / d)
			if d <= radius and along > 0.0:
				fit = pow(along, sharp) * (0.4 + 0.6 * (1.0 - d / radius))
			# Walking away from where habit said you'd go: after a moment, it lets that idea drop.
			if h > 0.0:
				_away[id] = maxf(0.0, float(_away.get(id, 0.0)) + (delta if along < -0.2 else -delta))
		var old := float(_fit.get(id, 0.0))
		if fit <= 0.0 and old < 0.01:
			_fit.erase(id)
		else:
			var f := lerpf(old, fit, blend)
			_fit[id] = f
			var w := f * (1.0 + habit_boost * h)
			seen[id] = w
			where[id] = p["pos"]
			# The strongest wins; between two about as strong, the nearer one (you reach it first).
			if w > best_w * 1.25 or (w > best_w * 0.8 and d < best_d):
				best_w = w
				best_d = d
				best_id = id
				best_place = p
		if h >= habit_gate and h > habit_v and d > arrived and float(_away.get(id, 0.0)) < away_after:
			habit_v = h
			habit_id = id
			habit_place = p
	for id in _fit.keys():
		if not seen.has(id):
			_fit.erase(id)

	# The path's best guess: its own fit, times its share against its strongest RIVAL (not the sum of
	# them: in a square ringed with benches the sum would drown every guess). Things right beside it
	# (the other end of the same bench) are not rivals: going there is the same guess.
	var path_conf := 0.0
	var rivals := 0.0
	if best_id != "":
		var cluster := _num("cluster", 60.0)
		var bpos: Vector2 = where[best_id]
		var bto := bpos - player_pos
		var bd := bto.length()
		var behind := _num("behind_cos", 0.94)
		for id in seen:
			if id == best_id or bpos.distance_to(where[id]) <= cluster:
				continue
			# Something further off along the very same line isn't a rival either: you reach the
			# nearer one first, so meeting you there is right whichever you meant.
			var rto: Vector2 = (where[id] as Vector2) - player_pos
			var rd := rto.length()
			if rd > bd and bd > 0.0 and bto.dot(rto) / (bd * rd) >= behind:
				continue
			rivals = maxf(rivals, float(seen[id]))
		path_conf = minf(1.0, best_w * best_w / (best_w + rivals))
	var want := {}
	if path_conf >= _num("path_gate", 0.42):
		want = { "id": best_id, "kind": String(best_place["kind"]), "pos": best_place["pos"], "confidence": path_conf, "source": "path" }
	elif habit_id != "" and path_conf < _num("path_gate", 0.42) * 0.6:
		# Habit alone, while your feet aren't clearly saying something else.
		want = { "id": habit_id, "kind": String(habit_place["kind"]), "pos": habit_place["pos"], "confidence": habit_v, "source": "habit" }

	# Hold the current goal against a rival that is only a little better.
	if not _goal.is_empty() and not want.is_empty() and String(want["id"]) != String(_goal["id"]):
		var cur_id := String(_goal["id"])
		var cur_conf := 0.0
		if String(_goal["source"]) == "path" and seen.has(cur_id):
			var cw := float(seen[cur_id])
			cur_conf = minf(1.0, cw * cw / maxf(best_w + rivals, 0.0001))
		if cur_conf >= _num("path_gate", 0.42) * 0.7 and float(want["confidence"]) < cur_conf + _num("margin", 0.15):
			_goal["confidence"] = cur_conf
			return _goal
	_goal = want
	return _goal


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))
