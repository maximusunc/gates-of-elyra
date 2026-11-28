class_name FireCircle
extends RefCounted
## THE HOLLOW FIRE (Dozewood, docs/dozewood-replay-design.md, "Third pass", A): the pure half of a fire people
## sit round. Two small decisions, both from plain data:
##
##   * how warm it burns. Nobody stores the fire: its warmth follows how many are SITTING round it right now
##     (being seated is already a pure function of position and stillness, SeatLogic), eased so it builds up
##     as people arrive and burns slowly down after they go. Every screen works it out for itself from the same
##     positions, so it needs no message and nothing on the server;
##   * whose dream rises in the smoke next. Each sitter whose companion has dreamed brings a picture; the fire
##     lets them drift up one at a time, taking turns, so a circle of friends sees each other's dreams side by
##     side ("yours was the pond? mine was the arch").
##
## The fire's spec (the world's `hangout.fire` block) names its seats by id prefix (`seat_prefix`, the seats
## round it in the world's `seats` list) and every number; see DEFAULTS. No node references: counts and
## strings in, numbers and strings out.

const DEFAULTS := {
	"embers": 0.22,        # warmth with nobody here: banked embers, a thread of smoke
	"per_sitter": 0.26,    # how much each sitter adds...
	"full": 1.0,           # ...up to this
	"rise_seconds": 6.0,   # time constant of the fire building up (people sat down)
	"fall_seconds": 45.0,  # time constant of it burning down (they got up): slow, so a short stretch doesn't put it out
	"tell_every": 7.0,     # seconds between dreams rising in the smoke
	"tell_first": 2.5,     # ...and before the first, once someone with a dream sits down
}

var warmth := 0.0
var _cfg: Dictionary = {}
var _until_tell := 0.0
var _turn := 0            # whose dream is next, counting round the sitters
var _had_dreams := false


func _init(cfg: Dictionary = {}) -> void:
	_cfg = DEFAULTS.duplicate()
	for k in DEFAULTS:
		if cfg.has(k):
			_cfg[k] = float(cfg[k])
	warmth = float(_cfg["embers"])


func param(key: String) -> float:
	return float(_cfg.get(key, 0.0))


## The warmth the fire is heading for with `sitters` people sat round it.
func target(sitters: int) -> float:
	return clampf(float(_cfg["embers"]) + float(_cfg["per_sitter"]) * float(maxi(sitters, 0)), 0.0, float(_cfg["full"]))


## Advance `delta` seconds with `sitters` sat round it. Returns the warmth (0..1).
func update(delta: float, sitters: int) -> float:
	var goal := target(sitters)
	var tau := float(_cfg["rise_seconds"]) if goal > warmth else float(_cfg["fall_seconds"])
	warmth += (goal - warmth) * (1.0 - exp(-delta / maxf(tau, 0.001)))
	return warmth


## Whose dream rises next. `dreams` is what each sitter's companion dreamed, in a fixed order (by sitter), ""
## for one that hasn't. Returns the dream to show now, or "" when it isn't time yet (or nobody has dreamed).
## Call it each update with the same `delta`.
func next_dream(delta: float, dreams: Array) -> String:
	var any := false
	for d in dreams:
		if String(d) != "":
			any = true
			break
	if not any:
		_had_dreams = false
		return ""
	if not _had_dreams:
		_had_dreams = true
		_until_tell = float(_cfg["tell_first"])
	_until_tell -= delta
	if _until_tell > 0.0:
		return ""
	_until_tell = float(_cfg["tell_every"])
	# The next sitter round the circle who has a dream.
	var n := dreams.size()
	for k in n:
		var i := (_turn + k) % n
		if String(dreams[i]) != "":
			_turn = (i + 1) % n
			return String(dreams[i])
	return ""
