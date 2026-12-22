class_name FormFeeling
extends RefCounted
## L-1, FORM AS FEELING: which FEELING the moment has, for the companion's shape to answer.
##
## Three feelings, each a strength 0..1, plus neutral (""):
##   "calm"      you've stopped and stayed (or sat down): it wants to be small and close.
##   "lively"    you've just arrived somewhere, or set off after a long rest. This one is an
##               IMPULSE that fades, so a long steady walk comes back to neutral.
##   "guarding"  it has been apart from you a while, or the place itself asks for it (a world
##               can add to any feeling, e.g. the dark of Underroot adds to guarding).
##
## feeling() is the STABLE winner: a strength must clear `threshold`, a rival must beat the
## current one by `margin`, and any change must last `settle` seconds before it is reported. So
## a nudge of the stick or a step out of range never flips it.
##
## Pure: no nodes, no RNG, plain numbers in. CompanionForm decides what shape answers a feeling;
## this only says what the feeling is. Tuned by `daemon_form.feeling` in companion.json.
##
## facts: { "player_speed": float (px/s), "apart": float (px between the pair), "seated": bool,
##   "comfort": float (optional: how far off it is still at ease; being apart only counts beyond that) }

const FEELINGS := ["calm", "lively", "guarding"]

var _cfg: Dictionary
var _world: Dictionary = {}     # feeling -> strength the place itself adds
var _lean: Dictionary = {}      # feeling -> strength its own mood adds (M-1)
var _still := 0.0               # seconds the player has been still (drains while moving)
var _apart := 0.0               # seconds the pair has been apart (drains while together)
var _lively := 0.0              # the fading impulse
var _was_moving := false
var _strengths := { "calm": 0.0, "lively": 0.0, "guarding": 0.0 }
var _current := ""
var _pending := ""
var _pending_time := 0.0


func _init(cfg: Dictionary) -> void:
	_cfg = cfg


## What the place itself adds: { feeling: strength }. Unknown feelings are ignored.
func set_world(feelings: Dictionary) -> void:
	_world = {}
	for f in FEELINGS:
		if feelings.has(f):
			_world[f] = clampf(float(feelings[f]), 0.0, 1.0)


## What its own feelings add (M-1, CompanionFeelings.form_lean): { feeling: strength }.
func set_lean(lean: Dictionary) -> void:
	_lean = lean


## You have just arrived somewhere: a lively impulse.
func arrive(scale: float = 1.0) -> void:
	_lively = maxf(_lively, _num("lively_arrive", 0.7) * scale)


func feeling() -> String:
	return _current


## The raw strengths, for the debug overlay and tests.
func strengths() -> Dictionary:
	return _strengths


func update(delta: float, facts: Dictionary) -> void:
	var speed := float(facts.get("player_speed", 0.0))
	var moving := speed > _num("still_speed", 12.0)
	var seated := bool(facts.get("seated", false))

	# Setting off after a real rest is a lively moment. Read the rest BEFORE it drains.
	if moving and not _was_moving and _still >= _num("set_off_rest", 8.0):
		_lively = maxf(_lively, _num("lively_set_off", 0.6))
	_was_moving = moving

	if moving:
		_still = maxf(0.0, _still - delta * _num("still_drain", 3.0))
	else:
		_still += delta
	_lively = maxf(0.0, _lively - delta / maxf(_num("lively_fade", 90.0), 0.001))

	# One that likes its distance (a new companion) isn't on its guard for having wandered off.
	if float(facts.get("apart", 0.0)) > maxf(_num("apart_distance", 220.0), float(facts.get("comfort", 0.0))):
		_apart += delta
	else:
		_apart = maxf(0.0, _apart - delta * _num("apart_drain", 0.5))
	_apart = minf(_apart, _num("apart_full", 14.0))
	_still = minf(_still, maxf(_num("calm_full", 14.0), _num("set_off_rest", 8.0)))

	var calm := _num("calm_level", 0.8) * _ramp(_still, _num("calm_after", 5.0), _num("calm_full", 14.0))
	if seated:
		calm = maxf(calm, _num("seated_level", 0.9))
	var guarding := _num("apart_level", 0.7) * _ramp(_apart, _num("apart_after", 6.0), _num("apart_full", 14.0))
	# While you are still, the lively impulse is spent: you have stopped, whatever came before.
	var lively := _lively if moving or _still < _num("calm_after", 5.0) else 0.0
	_strengths["calm"] = clampf(calm + float(_world.get("calm", 0.0)) + float(_lean.get("calm", 0.0)), 0.0, 1.0)
	_strengths["lively"] = clampf(lively + float(_world.get("lively", 0.0)) + float(_lean.get("lively", 0.0)), 0.0, 1.0)
	_strengths["guarding"] = clampf(guarding + float(_world.get("guarding", 0.0)) + float(_lean.get("guarding", 0.0)), 0.0, 1.0)

	var want := _winner()
	if want == _current:
		_pending = ""
		_pending_time = 0.0
		return
	if want != _pending:
		_pending = want
		_pending_time = 0.0
	_pending_time += delta
	if _pending_time >= _num("settle", 3.0):
		_current = want
		_pending = ""
		_pending_time = 0.0


## The feeling the strengths point to right now, with the current one favoured by `margin`.
func _winner() -> String:
	var threshold := _num("threshold", 0.3)
	var margin := _num("margin", 0.12)
	var best := ""
	var best_s := threshold
	for f in FEELINGS:
		var s := float(_strengths[f])
		if s > best_s:
			best_s = s
			best = f
	if _current == "" or best == _current:
		return best
	var cur_s := float(_strengths[_current])
	if cur_s <= threshold:
		return best
	return best if best_s > cur_s + margin else _current


static func _ramp(x: float, lo: float, hi: float) -> float:
	if hi <= lo:
		return 1.0 if x >= hi else 0.0
	return clampf((x - lo) / (hi - lo), 0.0, 1.0)


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))
