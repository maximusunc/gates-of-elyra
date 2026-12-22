class_name LivePose
extends RefCounted
## HOW IT HOLDS ITSELF: the pose of a companion drawn live from its 3D model (docs/3d-character-rigs-plan.md, "Drawn
## live"). Plain facts in (how fast it goes, where its eyes are, how it feels, what just happened), a row of DIALS out:
## how far it's sitting, which way its head is turned, where its ears and tail are. LiveRig turns the dials into bones
## and a picture; this knows nothing of either, so it can be tested without a screen.
##
## What its mind already decides, and a flat sheet could never show, all shows here: its head follows its eyes while its
## body walks on, it looks up at you when you're close, its tail and ears carry its mood, it sits when it means to stay,
## lies down to rest, cocks its head to listen, lifts a paw to point.
##
## THE RULE: a pose is only ever a picture. It never moves the companion, delays it or changes what it does: called while
## it's lying down, it is on its feet and walking in the same moment, whatever it looked like before.
##
## Drawn like pixel animation, not like film: the pose is worked out a dozen times a second, and every dial moves in
## steps (STEPS), so nothing shimmers, and a companion holding still needs no new picture at all (`update` says).
## Angles are degrees; + pitch is nose down and tail up. A heading is a direction on the ground as Vector2.angle() gives
## it: 0 is right, a quarter turn is toward the viewer.

enum { SIT, LIE, BOW, PAW_L, PAW_R, HEAD_YAW, HEAD_PITCH, HEAD_ROLL, EARS, EAR_L, EAR_R, EARS_OUT, TAIL_1, TAIL_2, TAIL_3, TAIL_SIDE, WAG, BREATH, BLINK, SHUT, COUNT }
## The dials by name, in the enum's order: what a kind's "live" block refers to (data/rig3d/<kind>.json).
const DIALS := ["sit", "lie", "bow", "paw_l", "paw_r", "head_yaw", "head_pitch", "head_roll", "ears", "ear_l", "ear_r", "ears_out",
	"tail_1", "tail_2", "tail_3", "tail_side", "wag", "breath", "blink", "shut"]
## How finely each dial is drawn...
const STEPS := [0.25, 0.25, 0.34, 0.5, 0.5, 12.0, 8.0, 8.0, 9.0, 17.0, 17.0, 9.0, 8.0, 8.0, 8.0, 12.0, 9.0, 1.0, 1.0, 1.0]
## ...and how quickly it gets where it's going (per second).
const RATES := [9.0, 5.0, 14.0, 12.0, 12.0, 13.0, 11.0, 9.0, 18.0, 40.0, 40.0, 12.0, 9.0, 9.0, 9.0, 7.0, 60.0, 60.0, 60.0, 60.0]
const HEADINGS := 16            # how many ways it's drawn facing (LiveRig's); settled, it stands in one of the sheet's eight
const MOVING := 6.0             # px/s that counts as walking
## What it's doing when it may sit down, if it means to stay. Anything it's asking of you, or on its way with, it does on
## its feet.
const MAY_SIT := ["idle", "follow", "wander", "come", "checkin", "compose", "recall", "pet", "way"]

## What to draw: the dials in their steps, which way it faces (0 right, 4 toward the viewer, on round), and how far it is
## into its walk.
var dials := PackedFloat32Array()
var facing := 4
var stride := 0.0
var frame := 0

var heading := PI * 0.5         # which way its body points, on the ground
var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _now := PackedFloat32Array()   # where each dial really is, between steps
var _want := PackedFloat32Array()
var _drawn := Vector2(-1, -1)      # the stride and frame last asked for
var _goal := PI * 0.5
var _turning := false
var _phase := 0.0               # of its walk, 0..1
var _still := 0.0               # how long it has stood
var _sit_at := 2.0              # when it sits, this time
var _sitting := false
var _down := 0.0                # how long it has been lying down
var _strain := 0.0              # how long it has stood awkwardly for what it's looking at
var _shuffled := 9.0            # how long ago it last turned on the spot
var _side := 1.0                # which shoulder it's looking over
var _behind := false            # what it's looking at is on the far side of it from the viewer
var _near := 1.0                # which of its sides is nearer the viewer (1: its right)
var _viewer := PI * 0.5         # the way toward the viewer, on the ground
var _road := 0.0                # walking: seconds left of watching where it's going (> 0) or you (< 0)
var _wag_phase := 0.0
var _breath_phase := 0.0
var _roll_phase := 0.0
var _last_head := 0.0
var _behavior := ""
var _frisked := false
# Seconds left of each short beat.
var _perk := 0.0
var _glad := 0.0
var _bliss := 0.0
var _sigh := 0.0
var _bow := 0.0
var _stretch := 0.0
var _wary := 0.0
var _tilt := 0.0
var _tilt_way := 1.0
var _blink := 0.0
var _shut := 0.0
var _flick := 0.0
var _flick_ear := 0
# Seconds until the next of each of the body's own small movements.
var _blink_in := 2.0
var _flick_in := 3.0
var _tilt_in := 8.0


func _init(cfg: Dictionary = {}, rng_seed: int = 0) -> void:
	_cfg = cfg
	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	dials.resize(COUNT)
	_now.resize(COUNT)
	_want.resize(COUNT)
	_sit_at = _between("sit_after", 1.2, 2.8)


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _between(key: String, low: float, high: float) -> float:
	var r: Array = _cfg.get(key, [low, high])
	return _rng.randf_range(float(r[0]), float(r[1]))


## A beat its mind just had ("perk", "hop", "sigh", "love", "delight"), felt in the body for a moment.
func cue(kind: String) -> void:
	match kind:
		"perk":
			_perk = 0.7
		"hop", "delight":
			_glad = maxf(_glad, 2.2)
			_perk = maxf(_perk, 0.4)
		"bow":
			_bow = _num("bow_time", 1.1)
		"love":
			_bliss = 1.6
			_glad = 3.0
			_wary = 0.0
		"sigh":
			_sigh = 1.3


## How often it wants working out (times a second) right now: more on the move, so its feet keep up with it.
func rate() -> float:
	return _num("walk_fps", 16.0) if stride > 0.0 or _turning else _num("pose_fps", 12.0)


## One word for the debug readout.
func posture() -> String:
	if _now[LIE] > 0.5:
		return "lying"
	if _now[BOW] > 0.5:
		return "stretching" if _stretch > 0.0 else "bowing"
	if _now[SIT] > 0.5:
		return "sitting"
	return "walking" if stride > 0.0 else "standing"


## Between footfalls, 0 (a foot down) to 1: where a glad companion's step lifts it.
func spring() -> float:
	return absf(sin(_phase * TAU)) * stride


## Put it straight into this heading, no turn (it has just appeared).
func face(dir: Vector2) -> void:
	if dir.length() > 0.01:
		heading = _snap8(dir.angle())
		_goal = heading


## Work out the pose, `dt` seconds on. True when it needs a new picture. Facts, all optional:
##   velocity   Vector2, px/s
##   face       Vector2: a way its body keeps facing whatever its feet do (backing up, dragging something), or none
##   look       Vector2: from it to what its eyes are on
##   you        Vector2: from it to its player; at_you: its eyes are on them
##   mood       Vector3: valence, arousal, security, with its usual self taken out
##   behavior   String: what its mind has it doing
##   staying    seconds it means to stay about here, before it potters off by itself
##   rest       it's lying down; asleep: and it's out
##   point      0..1 it's pointing at something, toward `point_to`; listen 0..1 it's listening
##   view_yaw   how far round the perspective camera has turned (0 from above)
func update(dt: float, f: Dictionary) -> bool:
	var velocity: Vector2 = f.get("velocity", Vector2.ZERO)
	var look: Vector2 = f.get("look", Vector2.ZERO)
	var you: Vector2 = f.get("you", Vector2.ZERO)
	var at_you: bool = f.get("at_you", false)
	var mood: Vector3 = f.get("mood", Vector3.ZERO)
	var point: float = f.get("point", 0.0)
	var listen: float = f.get("listen", 0.0)
	var asleep: bool = f.get("asleep", false)
	var rest: bool = f.get("rest", false) or asleep
	var behavior: String = f.get("behavior", "")
	var speed := velocity.length()
	var moving := speed > MOVING

	_count_down(dt)
	_watch(behavior, moving)
	_viewer = PI * 0.5 + float(f.get("view_yaw", 0.0))
	var from_viewer := angle_difference(heading, _viewer)
	if absf(sin(from_viewer)) > 0.2:
		_near = signf(sin(from_viewer))
	_still = 0.0 if moving else _still + dt
	if moving:
		_strain = 0.0
	_want.fill(0.0)

	# Which way its body points.
	var over: Variant = f.get("face")
	var aim := look
	if point > 0.05:
		aim = f.get("point_to", look)
	elif moving and at_you and not (over is Vector2):
		aim = _road_or_you(dt, velocity, you)
	var d := aim.length()
	var toward := aim.angle() if d > 1.0 else heading
	# Pointing or listening, which way it looks is the message: it bends the truth as little as it can.
	var bend := 0.12 if point > 0.05 or listen > 0.3 else 0.5 if d <= 1.0 or aim == velocity else 1.0
	toward = _in_view(toward, bend * _num("face_beyond", 50.0))
	_turn(dt, velocity, over, aim, toward, moving, rest, point)
	var staying: float = f.get("staying", 60.0)

	# Its legs. A stride covers ground, so they go as fast as it does.
	_legs(dt, speed, moving, over is Vector2 and velocity.dot(over) < 0.0)
	_postures(dt, moving, rest, behavior, mood, point, staying)
	var up := 1.0 - _want[LIE]

	# Its head: turned to what its eyes are on, up at you when you're near.
	if not asleep:
		_want[HEAD_YAW] = -_neck(toward)
	if d > 1.0 and not asleep:
		if at_you and aim == you:
			_want[HEAD_PITCH] = -lerpf(_num("look_up", 28.0), 4.0, clampf((d - 24.0) / 120.0, 0.0, 1.0)) * (1.0 - 0.5 * _want[SIT])
		elif d < 46.0 and point <= 0.05:
			_want[HEAD_PITCH] = lerpf(18.0, 2.0, d / 46.0)
	if absf(_want[HEAD_YAW] - _last_head) > 40.0 and _rng.randf() < 0.6:
		_blink = maxf(_blink, 0.09)   # a big look round comes with a blink
	_last_head = _want[HEAD_YAW]

	# Its tail and ears, at ease: level on the move, lying along the ground when it sits or lies down.
	var sat := _want[SIT]
	var standing := up * (1.0 - sat) * (1.0 - stride)
	_want[TAIL_1] = 12.0 * standing - 20.0 * sat - 8.0 * _want[LIE]
	_want[TAIL_2] = 6.0 * standing - 20.0 * sat - 6.0 * _want[LIE]
	_want[TAIL_SIDE] = -46.0 * _near * _want[LIE]   # round itself, on the side you see
	_carry(mood, at_you, you.length(), speed, moving, dt)
	_beats(f, behavior, at_you, you, point, listen, asleep, from_viewer, dt)
	if _want[HEAD_PITCH] < 0.0:
		# Tipped up while it's turned away from the viewer, its head would hide its own ears.
		var head_way := heading - deg_to_rad(_want[HEAD_YAW])
		_want[HEAD_PITCH] *= 1.0 - smoothstep(PI * 0.5, PI * 0.72, absf(angle_difference(_viewer, head_way)))
	return _settle(dt, moving, f.get("view_yaw", 0.0))


func _count_down(dt: float) -> void:
	_perk = maxf(0.0, _perk - dt)
	_glad = maxf(0.0, _glad - dt)
	_bliss = maxf(0.0, _bliss - dt)
	_sigh = maxf(0.0, _sigh - dt)
	_bow = maxf(0.0, _bow - dt)
	_stretch = maxf(0.0, _stretch - dt)
	_wary = maxf(0.0, _wary - dt)
	_tilt = maxf(0.0, _tilt - dt)
	_blink = maxf(0.0, _blink - dt)
	_shut = maxf(0.0, _shut - dt)
	_flick = maxf(0.0, _flick - dt)


## What it has just begun or finished doing, where that shows: a dash round you ends in a play bow, a pet it didn't
## welcome (no "love" came with it) puts its ears back.
func _watch(behavior: String, moving: bool) -> void:
	if behavior == "pet" and _behavior != "pet" and _bliss <= 0.0:
		_wary = 1.2
	if _behavior == "frisk" and behavior != "frisk":
		_frisked = true
	if _frisked and not moving:
		_frisked = false
		_bow = _num("bow_time", 1.1)
	_behavior = behavior


## Walking with its eyes on you: it checks on you, then minds the road, then looks again.
func _road_or_you(dt: float, velocity: Vector2, you: Vector2) -> Vector2:
	if _road > 0.0:
		_road -= dt
		if _road <= 0.0:
			_road = -_between("walk_look", 0.9, 1.8)
	else:
		_road += dt
		if _road >= 0.0:
			_road = _between("walk_mind", 1.2, 3.2)
	return velocity if _road > 0.0 else you


## Its body faces the way it walks. Standing, it lets its neck do the looking: a glance costs it nothing. Only when it
## keeps looking, and there's a clearly easier way to stand for it, does its body come round (`_stance`).
func _turn(dt: float, velocity: Vector2, over: Variant, aim: Vector2, toward: float, moving: bool, rest: bool, point: float) -> void:
	var wish: Variant = null
	_shuffled += dt
	if over is Vector2 and (over as Vector2).length() > 0.01:
		wish = (over as Vector2).angle()
	elif moving:
		wish = velocity.angle()
	elif point > 0.05:
		wish = aim.angle()
	elif _bow > 0.0:
		wish = _side_on(toward, PI * 0.25, heading)
	elif rest or _stretch > 0.0:
		_strain = 0.0
		if rest and _down <= 0.0 and absf(angle_difference(_viewer, heading)) > PI * 0.6:
			wish = _side_on(heading, PI * 0.5, toward)   # turns about before it lies down, as they do
	elif not _turning:
		var best := _stance(toward)
		if _awkward(heading, toward) - _awkward(best, toward) < 0.35:
			_strain = 0.0
		else:
			_strain += dt
			if _strain > _patience(toward):
				_strain = 0.0
				_shuffled = 0.0
				wish = best
	if wish != null and absf(angle_difference(_goal, wish)) > PI / 8.0 + deg_to_rad(8.0):
		_goal = _snap8(wish)   # one of the eight ways it stands, held until it's clearly nearer another
	var left := angle_difference(heading, _goal)
	_turning = absf(left) > 0.01
	if _turning:
		var step := deg_to_rad(_num("turn_moving", 620.0) if moving else _num("turn_still", 300.0)) * dt
		heading = wrapf(heading + clampf(left, -step, step), -PI, PI)


## Which way it's drawn looking, for something that's `toward` there. Straight side-on, its muzzle already hides its eye,
## and beyond that there's only the back of its head. So for anything to its side, or up to `beyond` degrees further
## round, it keeps its face a little toward the viewer, as anyone would draw a profile. What's really behind it, it
## really looks at.
func _in_view(toward: float, beyond: float) -> float:
	var off := angle_difference(_viewer, toward)
	var side := deg_to_rad(_num("face_side", 66.0))
	var most := PI * 0.5 + deg_to_rad(beyond - (6.0 if _behind else 0.0))
	_behind = absf(off) > most
	return toward if _behind or absf(off) <= side else _viewer + signf(off) * side


## How awkward it is to stand facing `way` and look `toward`: the crook in its neck, and showing the viewer its back,
## where nobody could see its face. 0 is quite at ease.
func _awkward(way: float, toward: float) -> float:
	var crook := absf(rad_to_deg(angle_difference(way, toward)))
	var reach := _num("neck", 78.0)
	var easy := _num("neck_easy", 40.0)
	var cost := clampf((crook - easy) / (reach - easy), 0.0, 1.0) + maxf(0.0, crook - reach) / 30.0
	var away := absf(rad_to_deg(angle_difference(_viewer, way)))
	return cost + maxf(0.0, away - 90.0) / 45.0 * (0.7 if away < 160.0 else 1.0)


## The easiest of the eight ways to stand for looking `toward`; the least turn, where two are as easy.
func _stance(toward: float) -> float:
	var best := heading
	var least := INF
	for i in 8:
		var way := wrapf(i * PI / 4.0, -PI, PI)
		var cost := _awkward(way, toward) + 0.02 * absf(angle_difference(heading, way))
		if cost < least:
			least = cost
			best = way
	return best


## How long it goes on looking before its body follows: not long for something it can't see at all from here, less when
## that has made it look up; a good while when it's only a crick in the neck. It has more patience sitting down, and just
## after it last shifted about.
func _patience(toward: float) -> float:
	var unseen := absf(rad_to_deg(angle_difference(heading, toward))) > _num("neck", 78.0)
	var t := _num("turn_unseen", 0.9) if unseen else _num("turn_easier", 1.8)
	if unseen and _perk > 0.0:
		t *= 0.3
	if _behavior == "way" or _behavior == "try":
		return t * 0.3   # one of its habits (L-12) or tricks (L-14): what it looks at is the point of it, so it turns to it at once
	if _now[SIT] > 0.5:
		t *= 2.0
	return maxf(t, _num("turn_again", 2.6) - _shuffled)


## `toward`, or if that's away from the viewer, up to `most` nearer side-on to them. When it's straight away from them
## either side would do: the one `by` is on.
func _side_on(toward: float, most: float, by: float) -> float:
	var away := angle_difference(_viewer, toward)
	if absf(away) > PI - 0.2:
		var round_by := sin(by - toward)
		away = -PI * signf(round_by) if absf(round_by) > 0.05 else PI * _near
	return _viewer + signf(away) * (absf(away) - clampf(absf(away) - PI * 0.5, 0.0, most))


## How far round its neck has to turn to look that way (degrees, + is clockwise on the screen), as far as it goes. For
## something behind it, it keeps to the shoulder it was already looking over.
func _neck(toward: float) -> float:
	var out := rad_to_deg(angle_difference(heading, toward))
	if absf(out) < 150.0:
		_side = signf(out) if out != 0.0 else _side
	var reach := _num("neck", 78.0)
	return _side * minf(absf(out), reach)


func _legs(dt: float, speed: float, moving: bool, backwards: bool) -> void:
	var going := 1.0 if moving else 0.6 if _turning and _want[LIE] < 0.5 else 0.0
	stride = going if going >= stride else maxf(going, stride - dt * 8.0)
	if stride < 0.2:
		stride = 0.0
	if stride <= 0.0:
		_phase = 0.0
		frame = 0
		return
	var turns := clampf(speed / _num("stride_px", 44.0), 0.7, _num("stride_max", 2.6)) if moving else 1.5
	_phase = fposmod(_phase + turns * dt * (-1.0 if backwards else 1.0), 1.0)
	frame = int(_phase * 8.0) % 8


## Standing, sitting, lying down, and the two bows. Setting off cancels them all at once.
func _postures(dt: float, moving: bool, rest: bool, behavior: String, mood: Vector3, point: float, staying: float) -> void:
	if moving:
		if _down > 0.0:
			_down = 0.0
		_bow = 0.0
		_stretch = 0.0
		_sit_at = _between("sit_after", 1.2, 2.8)
		_sitting = false
		return
	if rest:
		if _turning and _down <= 0.0:
			return
		# Down by way of sitting, as animals do.
		_down += dt
		if _down < _num("sit_first", 0.45):
			_want[SIT] = 1.0
		else:
			_want[LIE] = 1.0
		return
	if _down > 0.0:
		# Up again with nowhere to be: a good stretch, if it was a proper rest.
		if _down > _num("stretch_after", 14.0):
			_stretch = _num("stretch_time", 1.3)
		_down = 0.0
		_still = 0.0
		_sit_at += _num("stretch_time", 1.3) + 1.5   # it has only just got up
	if _bow > 0.0 and _turning:
		_bow += dt   # round to you first
		return
	if _stretch > 0.0 or _bow > 0.0:
		_want[BOW] = 1.0
		return
	# It gets up to turn round, and sits again soon after.
	if _turning:
		_still = minf(_still, maxf(0.0, _sit_at - 0.8))
	# If it means to stay, down it sits, until there's a reason to get up. And whatever it's waiting for, it doesn't stand
	# stock still for a quarter of a minute.
	var calm := mood.y < _num("sit_calm", 0.6) + (0.25 if _sitting else 0.0)
	if behavior == "try":
		_sitting = staying > _num("sit_for", 3.0)   # L-14: plonks itself down in your path, this instant
	elif not calm or point > 0.05 or _wary > 0.0:
		_sitting = false
	elif _still > _num("sit_anyway", 12.0):
		_sitting = true
	elif not MAY_SIT.has(behavior):
		_sitting = false
	elif _still > _sit_at and staying > _num("sit_for", 3.0):
		_sitting = true
	if _sitting and not _turning:
		_want[SIT] = 1.0


## How its feelings are carried: the tail most of all, then the head and ears. Gladness wags it.
func _carry(mood: Vector3, at_you: bool, near: float, speed: float, moving: bool, dt: float) -> void:
	var m: Dictionary = _cfg.get("mood", {})
	var glad := maxf(mood.x, 0.0)
	var low := maxf(-mood.x, 0.0)
	var unsure := maxf(-mood.z, 0.0)
	var stir := mood.y
	var greet := clampf(_glad, 0.0, 1.0)
	var free := 1.0 - 0.7 * maxf(_want[SIT], _want[LIE])   # sat or lying on it, the tail has less to say
	_want[TAIL_1] += (float(m.get("tail_glad", 90.0)) * glad + 24.0 * greet + float(m.get("tail_stir", 30.0)) * stir \
		- float(m.get("tail_low", 150.0)) * low - float(m.get("tail_unsure", 90.0)) * unsure) * free
	_want[TAIL_1] = clampf(_want[TAIL_1], -50.0, 38.0)   # any higher and it hides its own head
	_want[TAIL_2] += (30.0 * glad + 8.0 * greet - 50.0 * low - 30.0 * unsure) * free
	_want[HEAD_PITCH] += float(m.get("head_low", 60.0)) * low + float(m.get("head_unsure", 40.0)) * unsure - 14.0 * glad - 5.0 * greet
	_want[EARS] += 26.0 * maxf(stir, 0.0) - 60.0 * low - 40.0 * unsure
	_want[EARS_OUT] += 60.0 * low + float(m.get("ears_unsure", 80.0)) * unsure
	# At a run its ears go back and its tail streams out behind.
	var run := clampf((speed - 100.0) / 60.0, 0.0, 1.0)
	_want[EARS] -= 16.0 * run
	_want[TAIL_1] += 10.0 * run
	_want[HEAD_PITCH] += 6.0 * run
	# The wag: how glad it is sets how far, how stirred up how fast; your being near, and its eyes on you, bring it out.
	var with_you := 1.0 if at_you and near < 130.0 else 0.45
	var amp := (float(m.get("wag_glad", 90.0)) * maxf(0.0, glad - 0.04) + float(m.get("wag_greet", 26.0)) * greet) * with_you
	amp = minf(amp, 28.0) * (1.0 - 0.45 * _want[LIE]) * (0.5 if moving else 1.0)
	_wag_phase = fposmod(_wag_phase + lerpf(1.3, 3.2, clampf(0.4 + stir + greet * 0.6 - low, 0.0, 1.0)) * dt, 1.0)
	_want[WAG] = amp * sin(_wag_phase * TAU)


## The short beats and the body's own small life, over everything else.
func _beats(f: Dictionary, behavior: String, at_you: bool, you: Vector2, point: float, listen: float, asleep: bool, from_viewer: float, dt: float) -> void:
	var alert := clampf(_perk / 0.3, 0.0, 1.0)
	_want[EARS] += 14.0 * alert
	_want[HEAD_PITCH] -= 8.0 * alert
	_want[TAIL_1] += 6.0 * alert
	if _bow > 0.0 and not _turning:   # front down, rump up, eyes on you: come and play
		_want[HEAD_PITCH] = -32.0
		_want[EARS] = 9.0
		_want[TAIL_1] = 38.0
		_want[TAIL_2] = 16.0
		_want[TAIL_3] = 8.0
		_want[WAG] = 26.0 * sin(_wag_phase * TAU)
	elif _stretch > 0.0:   # the same shape, half asleep
		_want[HEAD_PITCH] = -20.0
		_want[HEAD_YAW] = 0.0
		_want[EARS] = -18.0
		_want[EARS_OUT] = 18.0
		_want[TAIL_1] = 30.0
		_want[TAIL_2] = 18.0
		_want[WAG] = 0.0
		_shut = maxf(_shut, 0.05)
	if _sigh > 0.0:
		var s := sin(clampf(_sigh / 1.3, 0.0, 1.0) * PI)
		_want[HEAD_PITCH] += 18.0 * s
		_want[EARS_OUT] += 18.0 * s
		_want[TAIL_1] -= 18.0 * s
	if _wary > 0.0:
		_want[HEAD_PITCH] += 12.0
		_want[EARS] -= 27.0
		_want[EARS_OUT] += 27.0
		_want[TAIL_1] -= 34.0
		_want[WAG] = 0.0
	if _bliss > 0.0:   # a pet it likes: up into your hand, eyes shut
		_want[HEAD_PITCH] = -18.0
		_want[EARS] = -9.0
		_want[EARS_OUT] = 18.0
		_shut = maxf(_shut, 0.05)
	if listen > 0.02:   # quite still, one way and then the other
		_roll_phase = fposmod(_roll_phase + 0.45 * dt, 1.0)
		_want[HEAD_ROLL] = 24.0 * sin(_roll_phase * TAU) * listen
		_want[EARS] = lerpf(_want[EARS], 18.0, listen)
		_want[WAG] *= 1.0 - listen
	if point > 0.05:   # on point: a paw up, the tail out stiff
		_want[PAW_R if _near > 0.0 else PAW_L] = 1.0   # the one you see
		_want[HEAD_PITCH] = 0.0
		_want[EARS] = 18.0
		_want[EARS_OUT] = 0.0
		_want[TAIL_1] = 26.0
		_want[TAIL_2] = 22.0
		_want[TAIL_3] = 16.0
		_want[WAG] = 0.0
	if asleep:
		_want[HEAD_PITCH] = 14.0
		_want[HEAD_YAW] = -clampf(rad_to_deg(from_viewer), -50.0, 50.0)
		_want[EARS] = -9.0
		_want[EARS_OUT] = 18.0
		_want[WAG] = 0.0
		_shut = maxf(_shut, 0.05)

	# Its own small life: a breath, a blink, an ear flicked at nothing, now and then its head cocked at you.
	var calm := 1.0 - clampf((f.get("mood", Vector3.ZERO) as Vector3).y, -0.5, 0.8)
	_breath_phase = fposmod(_breath_phase + dt / (_num("breath_time", 3.6) * lerpf(0.6, 1.0, clampf(calm, 0.0, 1.0)) * (1.35 if asleep else 1.0)), 1.0)
	_want[BREATH] = 1.0 if _breath_phase < 0.32 and stride <= 0.0 else 0.0
	if _blink_in > 0.0:
		_blink_in -= dt
	else:
		_blink_in = _between("blink_every", 2.4, 6.0)
		# At you, when all's well with it, sometimes a slow one.
		if at_you and stride <= 0.0 and you.length() < 130.0 and (f.get("mood", Vector3.ZERO) as Vector3).x > 0.05 and _rng.randf() < 0.4:
			_shut = maxf(_shut, 0.55)
		else:
			_blink = maxf(_blink, 0.09)
	_want[SHUT] = 1.0 if _shut > 0.0 else 0.0
	_want[BLINK] = 1.0 if _blink > 0.0 and _shut <= 0.0 else 0.0
	if asleep or point > 0.05 or listen > 0.3:
		return
	_flick_in -= dt
	if _flick_in <= 0.0:
		_flick = 0.13
		_flick_ear = EAR_L if _rng.randf() < 0.5 else EAR_R
		_flick_in = _between("flick_every", 4.0, 12.0)
	if _flick > 0.0:
		_want[_flick_ear] = 34.0 if _flick_ear == EAR_L else -34.0
	if stride > 0.0 or not at_you or you.length() > 130.0 or _want[BOW] > 0.0 or _want[LIE] > 0.0 or _bliss > 0.0 or behavior == "pet":
		_tilt = 0.0
		return
	_tilt_in -= dt
	if _tilt_in <= 0.0:
		_tilt = _rng.randf_range(1.1, 1.8)
		_tilt_way = 1.0 if _rng.randf() < 0.5 else -1.0
		_tilt_in = _between("tilt_every", 9.0, 24.0)
	if _tilt > 0.0:
		_want[HEAD_ROLL] += 24.0 * _tilt_way
		_want[EARS] += 9.0


## Ease every dial toward where it should be, and move what's drawn a step at a time.
func _settle(dt: float, moving: bool, view_yaw: float) -> bool:
	var changed := false
	for i in COUNT:
		var r: float = RATES[i]
		if moving and i <= PAW_R:
			r = 22.0   # up and off
		_now[i] += (clampf(_want[i], -90.0, 90.0) - _now[i]) * (1.0 - exp(-r * dt))
		var step: float = STEPS[i]
		if absf(_now[i] - dials[i]) > step * 0.6:
			dials[i] = snappedf(_now[i], step)
			changed = true
	var way := posmod(roundi((heading - view_yaw) / TAU * HEADINGS), HEADINGS)
	if way != facing:
		facing = way
		changed = true
	var now := Vector2(stride, frame)
	if now != _drawn:
		_drawn = now
		changed = true
	return changed


static func _snap8(a: float) -> float:
	return wrapf(roundf(a / (PI / 4.0)) * (PI / 4.0), -PI, PI)
