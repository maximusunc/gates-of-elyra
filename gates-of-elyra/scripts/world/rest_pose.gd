class_name RestPose
extends RefCounted
## WHAT IT DOES WITH ITSELF WHEN IT ISN'T GOING ANYWHERE (A-3 in docs/companion-design.md): whether a companion drawn from
## its sheets stands, sits, lies down or sleeps curled up, and the small things it does now and then: it stretches when it
## gets up from a rest, sniffs at what it has come to look at, scratches an ear, shakes itself. Pure: plain facts in, the
## name of a pose out, how long it has been at it and which way it holds it. PalSprite draws it (data/pals.json "poses").
##
## THE RULE: a pose is only ever a picture. It never moves the companion, delays it or changes what it does: the moment
## it sets off, or anything is asked of it, it is on its feet. And nobody is told: a friend's companion is sent as one
## small number (CODES).

## What a pose is called on the wire: its place in this list. Only ever add to the end.
const CODES := ["", "sit", "lie", "curl", "stretch", "sniff", "scratch", "shake"]
const DOWN := ["sit", "lie", "curl"]                 # postures it stays in; the rest are over by themselves
const MOVING := 6.0                                  # px/s that counts as walking (PalSprite.MOVE_GATE)
## What it's doing when it may sit down, and what it may go on sitting through.
const SITS := ["idle", "follow", "wander", "come", "checkin"]
const SITS_ON := ["pet", "recall", "anticipate"]
## ...and when it may put its nose to something.
const NOSES := ["curious", "compose", "way", "wander"]

var pose := ""
var time := 0.0                     # seconds it has been in it
var facing := Vector2.DOWN          # which way it holds it (only means anything in a pose)

var _cfg: Dictionary = {}
var _list: Dictionary = {}          # the poses there are: name -> { col, frames, fps, times }
var _rng := RandomNumberGenerator.new()
var _still := 0.0                   # how long it has stood about
var _sit_at := 3.0                  # when it sits, this time
var _act_in := 40.0                 # until the next scratch or shake
var _down := 0.0                    # how long it has been lying down
var _up := 0.0                      # ...and since it got up
var _rested := false                # it was a proper rest, so there's a stretch in it
var _sniffed := false               # it has, here
var _asked := false                 # it's doing one it was told to (act), so what it's busy with doesn't stop it
var _rate := 1.0                    # how fast it goes through this one
var _turned := 0.0                  # how long what it's looking at has been well round from the way it sits
var _side := 1.0


func _init(cfg: Dictionary, list: Dictionary, rng_seed := 0) -> void:
	_cfg = cfg
	_list = list
	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	_sit_at = _between("sit_after", 2.5, 5.0)
	_act_in = _between("act_every", 30.0, 80.0)


static func code_of(name: String) -> int:
	return maxi(0, CODES.find(name))


static func name_of(code: Variant) -> String:
	return CODES[int(code)] if (code is int or code is float) and int(code) >= 0 and int(code) < CODES.size() else ""


## How long a pose that is over by itself takes.
func seconds(name: String) -> float:
	var p: Dictionary = _list.get(name, {})
	return float(p.get("frames", 1)) * float(p.get("times", 1)) / maxf(float(p.get("fps", 4.0)), 0.1)


## Which of its pictures to show now.
func frame() -> int:
	var p: Dictionary = _list.get(pose, {})
	var n := maxi(1, int(p.get("frames", 1)))
	var i := int(time * float(p.get("fps", 4.0)))
	return i % n if DOWN.has(pose) or int(p.get("times", 1)) > 1 else mini(i, n - 1)


## Do one of them now, whatever it's in the middle of (a cue: the bow that says "come and play" is a quick stretch). Only
## setting off cuts it short. False when it hasn't got that one.
func act(name: String, look: Vector2, rate := 1.0) -> bool:
	if not _list.has(name) or DOWN.has(name):
		return false
	_stand()
	_take(name, look)
	_asked = true
	_rate = rate
	return true


## One frame on. Returns the pose ("": it's on its feet, as ever). Facts, all optional:
##   speed      px/s
##   look       Vector2: the way it's looking
##   behavior   what its mind has it doing; staying: seconds it means to stay about here
##   busy       its body is wanted for something: pointing, listening, hopping up or down, backing away
##   rest       it's lying down; asleep: and it's out; up: on a chair or a table, so it sits
##   thing      what it's looking at is right in front of its nose
##   energy     0 tired .. 1 fresh
##   told       a friend's companion: what its owner says it's doing
func update(dt: float, f: Dictionary) -> String:
	time += dt * _rate
	var look: Vector2 = f.get("look", Vector2.DOWN)
	var behavior: String = f.get("behavior", "")
	if float(f.get("speed", 0.0)) > MOVING:
		_stand()
		_sniffed = false
		_rested = false
		_down = 0.0
		return pose
	_still += dt
	var told: String = f.get("told", "")
	if _asked:
		if time >= seconds(pose):
			_stand()
	elif told != "":
		_take(told, look)
	elif bool(f.get("busy", false)):
		_stand()
	elif bool(f.get("rest", false)) or bool(f.get("asleep", false)):
		_lie_down(dt, f, look)
	else:
		if _down > 0.0:
			_rested = _down >= _num("stretch_after", 14.0)
			_up = 0.0
			_down = 0.0
			_still = 0.0
			_stand()
		_about(dt, f, look, behavior)
	if pose == "sit":
		_shift_about(dt, look)
	return pose


func _lie_down(dt: float, f: Dictionary, look: Vector2) -> void:
	_down += dt
	if bool(f.get("up", false)):
		_take("sit", look)
	elif pose != "lie" and pose != "curl" and _down < _num("sit_first", 0.45):
		_take("sit", look)       # down by way of sitting, as animals do
	else:
		_take("curl" if bool(f.get("asleep", false)) else "lie", look)


# On its feet, or sitting: with nothing much to do.
func _about(dt: float, f: Dictionary, look: Vector2, behavior: String) -> void:
	_up += dt
	if pose != "" and not DOWN.has(pose):
		if (SITS.has(behavior) or SITS_ON.has(behavior) or (pose == "sniff" and NOSES.has(behavior))) and time < seconds(pose):
			return
		var on := pose == "scratch" and SITS.has(behavior)
		_stand()
		if on:
			_take("sit", look)   # it was sitting
		return
	var staying: float = f.get("staying", 0.0)
	if behavior == "try" and staying >= 30.0:
		_take("sit", look)       # plonked down in your path (L-14)
		return
	if bool(f.get("thing", false)) and NOSES.has(behavior):
		if not _sniffed and _still > 0.35:
			_sniffed = true
			_take("sniff", look)
		return
	if not SITS.has(behavior):
		if pose == "sit" and SITS_ON.has(behavior):
			return
		_stand()
		return
	if _rested and _up >= _num("stretch_wait", 0.35):
		_rested = false
		if staying >= 1.0:
			_take("stretch", look)
			return
	_act_in -= dt * lerpf(0.5, 1.2, clampf(float(f.get("energy", 0.8)), 0.0, 1.0))
	if _act_in <= 0.0 and _still > 1.0 and staying >= 1.5:
		_act_in = _between("act_every", 30.0, 80.0)
		_take("scratch" if pose == "sit" and _rng.randf() < _num("scratch_share", 0.65) else "shake", look)
		return
	if pose == "" and ((_still >= _sit_at and staying >= _num("sit_for", 2.0)) or _still >= _num("sit_anyway", 10.0)):
		_take("sit", look)


func _stand() -> void:
	if pose != "":
		pose = ""
		time = 0.0
	_asked = false
	_rate = 1.0
	if _still > 0.0:
		_still = 0.0
		_sit_at = _between("sit_after", 2.5, 5.0)


func _take(name: String, look: Vector2) -> void:
	if name == pose or not _list.has(name):
		return
	if absf(look.x) > 0.15:
		_side = signf(look.x)
	if pose == "" or name == "lie" or name == "sniff":
		facing = look.normalized() if look.length() > 0.01 else facing
		if name == "lie" or name == "curl":
			facing = lying(facing, _side)
	_turned = 0.0
	pose = name
	time = 0.0


## The way it lies: seen from straight in front or behind an animal lying down is hard to tell from one standing up, so
## it lies a little to the side it was last looking to.
static func lying(way: Vector2, side: float) -> Vector2:
	if absf(way.x) >= 0.38:   # (sin 22.5: the edge of the sheet's straight down and straight up)
		return way
	return Vector2(side, signf(way.y) if way.y != 0.0 else 1.0).normalized()


# Sitting, it turns round only for something it can't comfortably see, and only once it goes on looking.
func _shift_about(dt: float, look: Vector2) -> void:
	if look.length() < 0.01 or absf(facing.angle_to(look)) < deg_to_rad(_num("sit_turn", 70.0)):
		_turned = 0.0
		return
	_turned += dt
	if _turned >= _num("sit_turn_wait", 1.0):
		_turned = 0.0
		facing = look.normalized()


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _between(key: String, low: float, high: float) -> float:
	var r: Array = _cfg.get(key, [low, high])
	return _rng.randf_range(float(r[0]), float(r[1]))
