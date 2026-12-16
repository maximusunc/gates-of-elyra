class_name CompanionNeeds
extends RefCounted
## A-1, NEEDS (docs/companion-design.md, "Being alive"): four slow wants that build and are spent,
## so the companion has a rhythm over a session instead of behaving the same in minute 40 as in
## minute 2. Pure; NOT saved (it is how it feels today, not who it is).
##
##   energy     1 fresh .. 0 tired. Runs down with being up and about, comes back standing still and
##              much faster lying down. Bends its pace, how far it ranges, how soon it lies down.
##   curiosity  builds while nothing new happens (faster on new ground), spent by roaming and by
##              looking into things. Bends how soon it sets off, how far, how much its eyes wander.
##   closeness  builds while it is apart from you (more, the deeper the bond), eases beside you.
##              Bends how near it keeps.
##   play       builds while it is fresh and content, spent in a frisk (a dash round you).
##
## These never decide anything on their own and are never shown as numbers: the brain and the
## actions read them to bend what they already do.

var energy := 1.0
var curiosity := 0.5
var closeness := 0.0
var play := 0.0
var _cfg: Dictionary = {}


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg
	energy = _num("energy_start", 1.0)
	curiosity = _num("curiosity_start", 0.5)
	closeness = _num("closeness_start", 0.0)
	play = _num("play_start", 0.0)


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## Coming into a world: a new place wakes it up a little and makes it curious (more so on new ground).
func arrive(newness: float) -> void:
	energy = minf(1.0, energy + _num("arrive_energy", 0.15))
	curiosity = maxf(curiosity, lerpf(_num("arrive_curiosity_known", 0.5), _num("arrive_curiosity_new", 0.9), clampf(newness, 0.0, 1.0)))


## One frame. facts: { speed (its own, px/s), walk_speed, dist (to you), behavior, resting (lying
## down), bond, newness, valence, energy_trait, curiosity_gain, play_gain (M-3: scales on how fast
## those two build, from how you seem; 1 if absent) }.
func update(delta: float, facts: Dictionary) -> void:
	var speed := float(facts.get("speed", 0.0))
	var walk := maxf(float(facts.get("walk_speed", 64.0)), 1.0)
	var behavior := String(facts.get("behavior", ""))
	var bond := clampf(float(facts.get("bond", 0.0)), 0.0, 1.0)

	# ENERGY. An energetic companion tires more slowly.
	var stamina := lerpf(_num("stamina_low", 1.3), _num("stamina_high", 0.75), clampf(float(facts.get("energy_trait", 0.5)), 0.0, 1.0))
	if bool(facts.get("resting", false)):
		energy += _num("recover_rest", 1.0 / 100.0) * delta
	elif speed < walk * 0.15:
		energy += (_num("recover_still", 1.0 / 420.0) - _num("drain_awake", 1.0 / 2400.0) * stamina) * delta
	else:
		energy -= (_num("drain_awake", 1.0 / 2400.0) + _num("drain_move", 1.0 / 800.0) * speed / walk) * stamina * delta
	energy = clampf(energy, 0.0, 1.0)

	# CURIOSITY.
	if behavior == "wander" and speed >= walk * 0.15:
		curiosity -= _num("spend_roam", 1.0 / 25.0) * delta
	elif behavior == "curious" or behavior == "lead" or behavior == "visit":
		curiosity -= _num("spend_look", 1.0 / 8.0) * delta
	else:
		curiosity += _num("build_curiosity", 1.0 / 90.0) * (1.0 + _num("new_ground_gain", 1.0) * clampf(float(facts.get("newness", 0.0)), 0.0, 1.0)) \
			* float(facts.get("curiosity_gain", 1.0)) * delta
	curiosity = clampf(curiosity, 0.0, 1.0)

	# CLOSENESS.
	var dist := float(facts.get("dist", 0.0))
	if dist >= _num("apart_distance", 400.0):
		closeness += _num("build_apart", 1.0 / 40.0) * lerpf(_num("apart_bond_low", 0.2), 1.0, bond) * delta
	elif dist <= _num("close_distance", 120.0):
		closeness -= _num("ease_close", 1.0 / 30.0) * delta
	if behavior == "pet":
		closeness -= _num("ease_pet", 0.5) * delta
	closeness = clampf(closeness, 0.0, 1.0)

	# PLAY: only when it has the energy and is in decent spirits; it ebbs when tired.
	if energy >= _num("play_min_energy", 0.4) and float(facts.get("valence", 0.0)) >= _num("play_min_valence", -0.1):
		play += _num("build_play", 1.0 / 240.0) * energy * float(facts.get("play_gain", 1.0)) * delta
	else:
		play -= _num("ebb_play", 1.0 / 120.0) * delta
	play = clampf(play, 0.0, 1.0)


## A frisk has been had.
func spend_play() -> void:
	play = maxf(0.0, play - _num("frisk_spend", 0.85))
	energy = maxf(0.0, energy - _num("frisk_energy", 0.04))


# ---- how the needs bend things (each is exactly 1.0 at the starting values) ----------------------

## Pace: `running` is the catch-up pace, which tiredness barely touches (it must still keep up).
func speed_scale(running: bool) -> float:
	if running:
		return lerpf(_num("run_tired", 0.95), _num("run_fresh", 1.0), energy)
	return lerpf(_num("walk_tired", 0.8), _num("walk_fresh", 1.0), energy)


## Its comfortable distance from you: nearer when it has missed you, a little looser when it is
## fresh and curious.
func follow_scale() -> float:
	# Missing you wins over wanting to range: the looser pull fades as closeness builds.
	var keen := clampf((curiosity - 0.5) * 2.0, 0.0, 1.0) * energy * (1.0 - closeness)
	return lerpf(1.0, _num("follow_close", 0.7), closeness) * lerpf(1.0, _num("follow_loose", 1.2), keen)


## How far it roams: less when tired, more when curiosity has built.
func range_scale() -> float:
	return lerpf(_num("range_tired", 0.55), 1.0, energy) * lerpf(_num("range_sated", 0.8), _num("range_keen", 1.2), curiosity)


## The pause between roams: longer when sated or tired, shorter when curiosity has built.
func pause_scale() -> float:
	return lerpf(_num("pause_sated", 1.5), _num("pause_keen", 0.5), curiosity) * lerpf(_num("pause_tired", 1.6), 1.0, energy)


## How long you must have stood still before it lies down by you: soon when tired.
func rest_wait() -> float:
	return lerpf(_num("rest_wait_tired", 8.0), _num("rest_wait_fresh", 90.0), energy)


func snapshot() -> Dictionary:
	return { "energy": energy, "curiosity": curiosity, "closeness": closeness, "play": play }
