class_name CompanionFeelings
extends RefCounted
## M-1, THE EMOTIONAL CORE (docs/companion-design.md, "One mind"): the one place where what happens
## to the companion is FELT, and the one place every behaviour reads how it feels. Pure.
##
## Three numbers, each about -1..1, on two timescales:
##   valence   bad .. good
##   arousal   calm .. stirred up
##   security  unsure (keeps close, watchful) .. sure of you and of the place (bold, ranges far)
##
##   FEELINGS  (valence, arousal, security): fast. An event pushes them and they relax in seconds
##             toward where they rest, which is its temperament PLUS its mood.
##   MOOD      (mood): slow. Every feeling leaves a share of itself here, needs going unmet lean on
##             it, and a little weather drifts it. It fades over minutes, and by the time away
##             between sessions, so leaving and coming straight back keeps it.
##
## APPRAISAL (feel): an event is judged on two questions, did it EXPECT this and did it WANT this.
## Wanted and unexpected is delight; wanted and expected is contentment; unwanted and expected is
## resignation; unwanted and unexpected is a start. Neither much: nothing is felt. The strongest
## recent feeling is kept by name with its cause (and where), so the body can look at it.
##
## ALWAYS COMPETENT: nothing here decides whether the companion does a thing or gets it right.
## carriage() only bends HOW it carries itself (pace, distance, range, posture), and never under
## an order (the brain applies it only to its own behaviours).

const AXES := ["valence", "arousal", "security"]

var valence := 0.0
var arousal := 0.0
var security := 0.0
var mood := Vector3.ZERO          # x valence, y arousal, z security

# The feeling it is having, by name. "" when nothing much is felt.
var feeling := ""
var cause := ""
var where: Variant = null          # Vector2 or null
var strength := 0.0
var fresh := false                 # true until the brain has seen this feeling begin
# The mild floor every feeling is clamped to (cozy asymmetry), set by CompanionSelf from `mood`.
var neg_floor := -1.0

var _cfg: Dictionary = {}
var _age := 0.0
var _urge_frisk := false
var _urge_t := 0.0                 # the urge passes if it isn't taken within a few seconds
var _reunion := 0.0                # how long it was away (seconds), waiting to be felt on return
var _carriage: Dictionary = {}
var _carriage_t := 1.0             # seconds since the carriage was last worked out (ten times a second is plenty)
var _rest := Vector3.ZERO
var _felt := Vector2.ZERO           # what recent events left (valence, arousal), fading in seconds


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg
	_carriage = carriage_of(0.0, 0.0, 0.0, {})


func enabled() -> bool:
	return bool(_cfg.get("enabled", false))


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


# ---- events --------------------------------------------------------------------------------

## Push the feelings directly (the older, hand-tuned events come in this way). A share goes to the
## mood. `label` names the feeling if it is strong enough to notice.
func impulse(dv: float, da: float, ds: float = 0.0, label: String = "", why: String = "", at: Variant = null) -> void:
	var lo := neg_floor
	valence = clampf(valence + dv, lo, 1.0)
	arousal = clampf(arousal + da, lo, 1.0)
	if not enabled():
		return
	security = clampf(security + ds, lo, 1.0)
	_felt = Vector2(clampf(_felt.x + dv, -1.0, 1.0), clampf(_felt.y + da, -1.0, 1.0))
	var share := _num("mood_share", 0.3)
	_push_mood(Vector3(dv * share, da * _num("mood_share_arousal", 0.15), ds * share))
	var s := clampf(absf(dv) + 0.5 * absf(da) + 0.5 * absf(ds), 0.0, 1.0)
	if label != "" and s >= _num("notice", 0.12) and s >= strength * _num("displace", 0.8):
		feeling = label
		cause = why
		where = at
		strength = s
		_age = 0.0
		fresh = true
		# Glad to have you back, strongly enough: it wants to run it off. (Not a find: that has its
		# own beat, and a dash after every find would wear thin and get in the way.)
		if label == "glad" and s >= _num("frisk_at", 0.55):
			_urge_frisk = true
			_urge_t = _num("frisk_keep", 4.0)


## APPRAISE an event by kind (the `events` table in the config). facts may carry: wanted (-1..1) and
## expected (0..1) to replace the table's, scale (0..1+), cause, pos. Returns { name, strength }.
func feel(kind: String, facts: Dictionary = {}) -> Dictionary:
	if not enabled():
		return { "name": "", "strength": 0.0 }
	var ev: Variant = (_cfg.get("events", {}) as Dictionary).get(kind)
	if not (ev is Dictionary):
		return { "name": "", "strength": 0.0 }
	var scale := float(facts.get("scale", 1.0))
	var wanted := clampf(float(facts.get("wanted", ev.get("wanted", 0.0))), -1.0, 1.0) * scale
	var expected := clampf(float(facts.get("expected", ev.get("expected", 0.5))), 0.0, 1.0)
	var stir := float(ev.get("stir", 0.0)) * scale
	var secure := float(ev.get("secure", 0.0)) * scale
	var a := appraise(wanted, expected, stir, _cfg.get("appraise", {}))
	var label := String(ev.get("name", a["name"]))
	if expected >= 0.5 and ev.has("name_expected"):
		label = String(ev["name_expected"])
	if String(a["name"]) == "":
		label = ""
	impulse(float(a["valence"]), float(a["arousal"]), secure, label, String(facts.get("cause", kind)), facts.get("pos"))
	return { "name": label, "strength": float(a["strength"]) }


## The two questions, as numbers. Pure and static so it can be tested on its own.
static func appraise(wanted: float, expected: float, stir: float, cfg: Dictionary = {}) -> Dictionary:
	var surprise := 1.0 - clampf(expected, 0.0, 1.0)
	var v_gain := float(cfg.get("valence_gain", 0.5))
	var a_gain := float(cfg.get("arousal_gain", 0.5))
	var dull := float(cfg.get("expected_share", 0.55))   # how much of a thing lands when it was expected
	var dv := wanted * v_gain * lerpf(dull, 1.0, surprise)
	var da := absf(wanted) * surprise * a_gain + stir
	if wanted < 0.0 and surprise < 0.5:
		da = -absf(wanted) * a_gain * 0.5 + stir          # resignation lets the air out
	var s := clampf(absf(wanted) * lerpf(dull, 1.0, surprise) + 0.5 * absf(stir), 0.0, 1.0)
	var label := ""
	if s >= float(cfg.get("nothing_much", 0.08)):
		if wanted > 0.05:
			label = "delight" if surprise >= 0.5 else "content"
		elif wanted < -0.05:
			label = "startled" if surprise >= 0.5 else "resigned"
		else:
			label = "curious"
	return { "valence": dv, "arousal": da, "strength": s, "name": label }


# ---- every frame ---------------------------------------------------------------------------

## Where the feelings rest for this companion (temperament and bond), set by CompanionSelf.
func set_rest(v: float, a: float, s: float) -> void:
	_rest = Vector3(v, a, s)


## Put its feelings where they rest (a new companion starts as it usually is, not at a blank zero).
func settle(v: float, a: float, s: float) -> void:
	set_rest(v, a, s)
	if enabled():
		valence = v
		arousal = a
		security = s


## What SHOWS: its mood, plus what recent events left, plus how far its security is from where its
## temperament rests it. Its usual self is taken out, so a companion in its ordinary mood moves as
## it always did; and the moment-to-moment flutter of the fast feelings (their own weather, your
## pace rubbing off) is left out, so its pace and distance never jiggle.
func lift() -> Vector3:
	if not enabled():
		return Vector3.ZERO
	return Vector3(mood.x + _felt.x, mood.y + _felt.y, security - _rest.z)


## One frame. facts: { closeness, energy, curiosity (its needs, 0..1), dist, near (bool), bond,
## player_still (bool), newness (0..1), guard (0..1, what the place adds), you_stir (-1..1, M-3) }. `rng` is its own stream.
func update(delta: float, facts: Dictionary, rng: RandomNumberGenerator) -> void:
	if not enabled() or delta <= 0.0:
		return
	var bond := clampf(float(facts.get("bond", 0.0)), 0.0, 1.0)
	# SECURITY relaxes like the other two (they are relaxed by CompanionSelf.update_mood, which
	# owns the older drivers); its own drivers follow.
	var relax := 1.0 - exp(-_num("security_relax", 0.12) * delta)
	var s_rest := _rest.z + mood.z - _num("new_ground", 0.2) * clampf(float(facts.get("newness", 0.0)), 0.0, 1.0) \
		- _num("guard_place", 0.3) * clampf(float(facts.get("guard", 0.0)), 0.0, 1.0)
	security += (s_rest - security) * relax
	if bool(facts.get("near", true)):
		if bool(facts.get("player_still", false)):
			security += _num("settle_gain", 0.02) * delta
	else:
		security -= _num("apart_rate", 0.03) * bond * delta
	security = clampf(security, neg_floor, 1.0)

	# MOOD: needs going unmet lean on it, a little weather drifts it, and it fades. Each lean is
	# written as WHERE THE MOOD WOULD SETTLE if things stayed that way (so it can be tuned by eye);
	# the fade below is what holds it there.
	var lean := Vector3.ZERO
	var closeness := float(facts.get("closeness", 0.0))
	if closeness > _num("lonely_at", 0.5):
		var l := (closeness - _num("lonely_at", 0.5)) * 2.0
		lean.x += _num("lonely_valence", -0.25) * l
		lean.z += _num("lonely_security", -0.25) * l
	var energy := float(facts.get("energy", 1.0))
	if energy < _num("tired_at", 0.4):
		lean.y += _num("tired_arousal", -0.2) * (1.0 - energy / maxf(_num("tired_at", 0.4), 0.01))
	if float(facts.get("curiosity", 0.0)) > _num("restless_at", 0.9):
		lean.y += _num("restless_arousal", 0.1)
	if bool(facts.get("near", true)):
		lean.x += _num("company_valence", 0.08) * bond
		lean.z += _num("company_security", 0.08) * bond
	# M-3: how you seem rubs off (the brain has already scaled it by this companion's temperament).
	lean.y += _num("you_arousal", 0.2) * clampf(float(facts.get("you_stir", 0.0)), -1.0, 1.0)
	lean *= 0.6931 / maxf(_num("half_life", 480.0), 1.0)
	var walk := _num("weather", 0.006) * sqrt(delta)
	mood += lean * delta + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * walk
	fade(delta, _num("half_life", 480.0))

	if _urge_frisk:
		_urge_t -= delta
		if _urge_t <= 0.0:
			_urge_frisk = false
	# The named feeling passes.
	if feeling != "":
		_age += delta
		strength = maxf(0.0, strength - delta / maxf(_num("feeling_time", 6.0), 0.1))
		if strength <= 0.0:
			feeling = ""
			cause = ""
			where = null
	_felt *= pow(0.5, delta / maxf(_num("felt_half_life", 12.0), 0.01))
	_carriage_t += delta
	if _carriage_t >= 0.1:
		_carriage_t = 0.0
		var l := shown()
		_carriage = carriage_of(l.x, l.y, l.z, _cfg.get("carriage", {}))


## The mood eases toward nothing: half gone every `half_life` seconds.
func fade(seconds: float, half_life: float) -> void:
	if seconds <= 0.0:
		return
	mood *= pow(0.5, seconds / maxf(half_life, 0.001))
	_push_mood(Vector3.ZERO)


func _push_mood(d: Vector3) -> void:
	var lo := -_num("mood_low", 0.35)
	var hi := _num("mood_high", 0.6)
	mood = Vector3(clampf(mood.x + d.x, lo, hi), clampf(mood.y + d.y, lo, hi), clampf(mood.z + d.z, lo, hi))


## What the feelings rest at right now: temperament plus mood (CompanionSelf relaxes toward this).
func rest_point() -> Vector3:
	return _rest + mood if enabled() else _rest


# ---- what it does to the body and the behaviour ----------------------------------------------

## How it carries itself (see carriage_of). Refreshed once a frame.
func carriage() -> Dictionary:
	return _carriage


func carry(key: String) -> float:
	return float(_carriage.get(key, 1.0))


## How three numbers show (its lift: see lift()). Every scale is exactly 1 (and every offset 0) at
## (0, 0, 0), so a companion in its ordinary mood moves as it always did. Static and pure: a friend's
## screen works out the same carriage from the three numbers it is sent.
##   pace       its own walking pace            follow   how near it keeps (below 1 = nearer)
##   range      how far it roams                pause    the pause between roams
##   rest       how soon it lies down by you    look_you chance its idle eyes come to you (0..1)
##   spring     px of bounce in its step        posture  body squash added (+ tall, - low)
##   liveliness idle sway and fidget (x)        gait     how loose its walk is (x)
static func carriage_of(v: float, a: float, s: float, cfg: Dictionary) -> Dictionary:
	var glad := clampf(v, 0.0, 1.0)
	var low := clampf(-v, 0.0, 1.0)
	var stirred := clampf(a, -1.0, 1.0)
	var sure := clampf(s, 0.0, 1.0)
	var unsure := clampf(-s, 0.0, 1.0)
	var a01 := clampf((a + 1.0) * 0.5, 0.0, 1.0)
	return {
		"pace": clampf(1.0 + _c(cfg, "pace_glad", 0.1) * glad - _c(cfg, "pace_low", 0.18) * low + _c(cfg, "pace_stir", 0.06) * stirred, 0.8, 1.15),
		"follow": clampf(1.0 - _c(cfg, "follow_unsure", 0.5) * unsure - _c(cfg, "follow_low", 0.2) * low + _c(cfg, "follow_sure", 0.2) * sure, 0.6, 1.25),
		"range": clampf(1.0 + _c(cfg, "range_sure", 0.35) * sure - _c(cfg, "range_unsure", 0.6) * unsure + _c(cfg, "range_stir", 0.15) * stirred, 0.5, 1.4),
		"pause": clampf(1.0 - _c(cfg, "pause_stir", 0.35) * stirred + _c(cfg, "pause_low", 0.4) * low, 0.6, 1.6),
		"rest": clampf(1.0 + _c(cfg, "rest_stir", 0.5) * stirred - _c(cfg, "rest_low", 0.3) * low, 0.5, 1.6),
		"look_you": clampf(_c(cfg, "look_base", 0.12) + _c(cfg, "look_unsure", 0.6) * unsure + _c(cfg, "look_glad", 0.3) * glad, 0.0, 0.85),
		"spring": _c(cfg, "spring", 2.6) * glad * (0.4 + 0.6 * a01),
		"posture": _c(cfg, "posture_glad", 0.05) * glad + _c(cfg, "posture_sure", 0.03) * sure \
			- _c(cfg, "posture_low", 0.07) * low - _c(cfg, "posture_unsure", 0.04) * unsure,
		"liveliness": clampf(1.0 + _c(cfg, "lively_stir", 0.7) * stirred - _c(cfg, "lively_low", 0.4) * low, 0.4, 1.9),
		"gait": clampf(1.0 + _c(cfg, "gait_glad", 0.4) * glad * a01 - _c(cfg, "gait_low", 0.3) * low, 0.6, 1.5),
	}


static func _c(cfg: Dictionary, key: String, fallback: float) -> float:
	return float(cfg.get(key, fallback))


## The lift less a small dead zone: what the body and the behaviour read.
func shown() -> Vector3:
	var d := _num("dead_zone", 0.03)
	var l := lift()
	return Vector3(_dead(l.x, d), _dead(l.y, d), _dead(l.z, d))


static func _dead(x: float, d: float) -> float:
	return signf(x) * maxf(absf(x) - d, 0.0)


## What the moment's feeling adds to the SHAPE it wants to wear (FormFeeling's three), 0..1 each.
func form_lean() -> Dictionary:
	if not enabled():
		return {}
	var k := _num("form_lean", 0.5)
	var l := shown()
	return {
		"calm": k * clampf(-l.y, 0.0, 1.0) * (1.0 if l.x >= 0.0 else 0.5),
		"lively": k * clampf(l.y, 0.0, 1.0) * clampf(0.5 + l.x, 0.0, 1.0),
		"guarding": k * clampf(-l.z, 0.0, 1.0) * 1.5,
	}


## It is glad enough to want to run it off (a frisk). Taken once.
func take_frisk() -> bool:
	var u := _urge_frisk
	_urge_frisk = false
	return u


func wants_frisk() -> bool:
	return _urge_frisk


## The feeling has been seen beginning (the brain turns its eyes to the cause once).
func seen() -> void:
	fresh = false


## How long it was away before this session, waiting to be felt as a reunion. Taken once.
func take_reunion() -> float:
	var r := _reunion
	_reunion = 0.0
	return r


# ---- saving --------------------------------------------------------------------------------

## The mood and when it was saved (`now`, unix seconds), so the time away can fade it on return.
func to_dict(now: float) -> Dictionary:
	return { "mood": [snappedf(mood.x, 0.001), snappedf(mood.y, 0.001), snappedf(mood.z, 0.001)],
		"security": snappedf(security, 0.001), "at": floorf(now) }


## Take a saved mood, faded by the time since it was saved. A clock that has gone backwards counts
## as no time at all (the mood is kept), so re-joining can never re-roll it.
func load(data: Variant, now: float) -> void:
	if not (data is Dictionary) or not enabled():
		return
	var m: Variant = data.get("mood")
	if m is Array and (m as Array).size() == 3:
		mood = Vector3(float(m[0]), float(m[1]), float(m[2]))
	security = clampf(float(data.get("security", 0.0)), neg_floor, 1.0)
	var away := maxf(0.0, now - float(data.get("at", now)))
	fade(away, _num("away_half_life", 1200.0))
	_reunion = away
	if away > _num("away_half_life", 1200.0):
		security = 0.0   # long enough away that how sure it felt is forgotten; it rests where it rests


func snapshot() -> Dictionary:
	return {
		"valence": valence, "arousal": arousal, "security": security,
		"mood": [mood.x, mood.y, mood.z],
		"feeling": feeling, "cause": cause, "strength": strength,
	}
