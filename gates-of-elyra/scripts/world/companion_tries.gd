class_name CompanionTries
extends RefCounted
## IT TRIES THINGS ON YOU (L-14, docs/companion-design.md): now and then the companion does some small cheeky thing just
## to see what you'll do. It hides behind a tree; it dashes off and looks back; it sits down in your path. Then it
## watches you, and what gets a rise out of you it does again: straight away, and more and more as the days go by. What
## never does, it drops. So what the two of you end up playing is yours, and nobody chose it. Pure: what is happening
## in, what it does about it out.
##
## The list is data (data/tries.json); TryRunner plays the steps. This holds every rule:
##   * WHEN. Every few minutes at most, when it feels like playing and nothing else is going on. Never while you're in a
##     hurry, sitting, fishing or looking at something else; never with anything it was asked to do. Any order ends it.
##   * WHICH. Mostly one you have liked, otherwise one it hasn't tried or isn't sure of. Then it waits for the right
##     moment (you standing about, you walking along, you coming up to it) and, if that doesn't come, thinks of another.
##   * WHAT YOU DID. Going after it, stopping for it, turning to look, and always a pet: yes. Walking off or asking it for
##     something else: no. Nothing at all: it wasn't noticed, or wasn't funny. You having been away: that doesn't count.
##   * WHAT IT MAKES OF IT. One running guess per trick at how well it goes down with you, saved with the companion.
## Being ignored is never a failure: it looks at you a moment and carries on.

const BOOK := "res://data/tries.json"

static var _book: Dictionary = {}

var _cfg: Dictionary = {}
# What it has learnt of you (saved).
var _known: Dictionary = {}     # id -> { e: how well it goes down (0..1), n: times, y: times you joined in, d: times dropped, until }
var _played := 0.0              # seconds together
# What it's inclined to, before it knows better: by the temperament it was born with.
var _start: Dictionary = {}
var _hand := 1.0

# What it's thinking of doing.
var _gap := 45.0                # until the next one
var _quiet := 0.0               # since the last one (or since it got here)
var _wish := ""                 # the one it has in mind
var _wish_left := 0.0
var _look_in := 0.0
var _last: Array = []           # the last two it did
var _when: Dictionary = {}      # id -> when it last did it
var _ignored := 0               # in a row
var _again := 0                 # times it will do the same again, because you liked it
var _again_in := 0.0
var _hello_in := 0.0            # until its favourite may again be the first thing it does somewhere
var _hello := false             # what it has in mind is that
var _asked := ""                # Developer mode: this one, as soon as it can

# What it's doing.
var _run: TryRunner = null
var _fixed: Dictionary = {}     # facts settled as it began: hide, shape
var _thing := ""                # the wandering animal it's about, by its id
var _unheard := 0.0
var _unseen := 0.0
var _playing := 0.0             # a moment after, in which you can still join in
var _hid: Array = []            # trees it has lately hidden behind

# What you are doing.
var _heading := Vector2.DOWN
var _walked := 0.0
var _stood := 0.0
var _still := 0.0               # since you last did anything at all
var _coming := 0.0              # seconds you've been making straight for it
var _weighed := false           # it has made up its mind whether to skip away, this time you're coming up to it
var _turned_ago := 9.0
var _own_speed := 0.0
var _last_at := Vector2.INF

# What you have done about this one, since it began.
var _on := ""                   # the one it's watching for your answer to
var _left_to_see := 0.0
var _came := 0.0
var _came_from := 0.0           # how far off it was when you set out toward it
var _gone := 0.0
var _turns := 0
var _stood_at := Vector2.ZERO   # where you were when it began
var _stopped := 0.0
var _warmth := 0.0              # how you've answered so far: 0 (not) .. 1 (joined right in)
var _sure := false              # ...and there's no mistaking it. You have come its way, but are you only walking by?
var _by_it := 0.0               # seconds you have stood there with it
var _no := false
var _called := false
var _repeat := false
var _fair := true               # you were there, and could see it
var _joy := false

var places: HidingPlaces = null


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg
	_gap = _between("first", 40.0, 60.0, 0.5)


## data/tries.json, read once: { list: [try], by_id }.
static func book() -> Dictionary:
	if _book.is_empty():
		var by_id := {}
		var list: Array = WorldData.load_json(BOOK).get("tries", [])
		for t in list:
			by_id[String(t["id"])] = t
		_book = { "list": list, "by_id": by_id }
	return _book


static func trick(id: String) -> Dictionary:
	return book()["by_id"].get(id, {})


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _between(key: String, low: float, high: float, roll: float) -> float:
	var r: Variant = _cfg.get(key, [low, high])
	return lerpf(float(r[0]), float(r[1]), roll) if r is Array and (r as Array).size() >= 2 else lerpf(low, high, roll)


func enabled() -> bool:
	return bool(_cfg.get("enabled", false))


# ---- What it knows ------------------------------------------------------------------------------

## What it leans toward trying, from the temperament it was born with: the same each time, and its own.
func find(birth: Dictionary) -> void:
	var mark := ""
	var keys: Array = birth.keys()
	keys.sort()
	for k in keys:
		mark += "%s%d|" % [k, roundi(float(birth[k]) * 10000.0)]
	_hand = 1.0 if hash(mark + "tries") % 2 == 0 else -1.0
	for t in book()["list"]:
		var id := String(t["id"])
		var lean := (float(birth.get(String(t.get("likes", "")), 0.5)) - 0.5) * 0.4
		_start[id] = clampf(0.5 + lean + (float(posmod(hash(mark + id), 1000)) / 1000.0 - 0.5) * 0.2, 0.38, 0.62)


## How well it thinks this one goes down with you, 0..1.
func guess(id: String) -> float:
	return float((_known[id] as Dictionary)["e"]) if _known.has(id) else float(_start.get(id, 0.5))


func times(id: String) -> int:
	return int((_known[id] as Dictionary)["n"]) if _known.has(id) else 0


func yeses(id: String) -> int:
	return int((_known[id] as Dictionary)["y"]) if _known.has(id) else 0


## Dropped, for now: it never got anywhere with you.
func given_up(id: String) -> bool:
	return _known.has(id) and float(_known[id].get("until", 0.0)) > _played


## Whether you have liked this one.
func likes(id: String) -> bool:
	return yeses(id) > 0 and guess(id) >= _n("liked_at", 0.6) and not given_up(id)


## The one that has become the two of you's own game ("" when none has yet).
func favourite() -> String:
	var best := ""
	for id in _known:
		if yeses(id) >= int(_n("favourite_yes", 2.0)) and likes(id) and (best == "" or guess(id) > guess(best)):
			best = id
	return best


func _entry(id: String) -> Dictionary:
	if not _known.has(id):
		_known[id] = { "e": guess(id), "n": 0, "y": 0, "d": 0, "until": 0.0 }
	return _known[id]


# ---- What happens -------------------------------------------------------------------------------

## You have come into a world. Once it has a favourite, that is one of the first things it does there.
func arrive() -> void:
	_run = null
	_on = ""
	_again = 0
	_quiet = 0.0
	_playing = 0.0
	_wish = ""
	_hello = false
	_hid = []
	_last_at = Vector2.INF
	_gap = _between("first", 40.0, 60.0, 0.5)
	var fav := favourite()
	if fav != "" and _hello_in <= 0.0:
		_hello_in = _n("hello_again", 600.0)
		_hello = true
		_wish = fav
		_wish_left = 45.0
		_gap = _between("hello", 12.0, 20.0, 0.5)


## Each frame: how you're moving, and what that says about the trick it has just played or is playing. `f`: the facts
## consider() takes.
func watch(dt: float, f: Dictionary) -> void:
	_played += dt
	_gap = maxf(0.0, _gap - dt)
	_quiet = _quiet + dt if _run == null else 0.0
	_playing = maxf(0.0, _playing - dt)
	_hello_in = maxf(0.0, _hello_in - dt)
	_turned_ago += dt
	var v: Vector2 = f["player_velocity"]
	var speed := v.length()
	var at: Vector2 = f["companion_pos"]
	_own_speed = lerpf(_own_speed, at.distance_to(_last_at) / maxf(dt, 0.0001), minf(1.0, dt * 6.0)) if _last_at != Vector2.INF else 0.0
	_last_at = at
	var toward := 0.0
	if speed > 20.0:
		var way := v / speed
		if _heading.dot(way) < 0.5 and _turned_ago > 0.3:
			_turned_ago = 0.0
			if (f["player_pos"] as Vector2).distance_to(_stood_at) < 45.0:
				_turns += 1   # round on the spot, to look; not you setting off somewhere
		_heading = _heading.slerp(way, 1.0 - exp(-dt / 0.1)) if _heading.dot(way) > -0.9 else way
		_walked += dt
		_stood = 0.0
		_still = 0.0
		var to_it := at - (f["player_pos"] as Vector2)
		toward = way.dot(to_it.normalized())
	else:
		_stood += dt
		_still += dt
		if _stood > 0.3:
			_walked = 0.0
	if int(f.get("taps", 0)) > 0:
		_still = 0.0
	_coming = _coming + dt if toward > 0.86 else 0.0
	_weighed = _weighed and _coming > 0.0
	if _on != "":
		_see(dt, f, speed, toward)


# Your answer to the trick in hand, as it comes in.
func _see(dt: float, f: Dictionary, speed: float, toward: float) -> void:
	var t := trick(_on)
	var yes: Array = t.get("yes", [])
	if toward > 0.6:
		if _came <= 0.0:
			_came_from = float(f["dist"])
		_came += speed * dt
	elif toward < -0.2:
		_came = maxf(0.0, _came - 0.5 * speed * dt)
		_gone += speed * dt
	# Half the way to it, so that somebody only walking by doesn't count.
	if yes.has("come") and _came >= clampf(_came_from * 0.5, _n("came", 42.0), 90.0):
		_warmth = maxf(_warmth, 0.8)
		_no = false
	if yes.has("turn") and _turns >= 2:
		_warm(0.7)
	if yes.has("face") and _turns > 0 and _heading.dot(((f["companion_pos"] as Vector2) - (f["player_pos"] as Vector2)).normalized()) > 0.6:
		_warm(0.6)
	# Right there in front of it, while it's at it: you stop for all sorts of reasons of your own.
	if yes.has("stop") and _run != null and speed < 12.0 and float(f["dist"]) < _n("stop_near", 75.0):
		_stopped += dt
		if _stopped >= 0.4:
			_warm(0.5)
	if _warmth > 0.0 and not _sure and speed < 12.0 and float(f["dist"]) < 90.0:
		_by_it += dt
		if _by_it >= 0.35:
			_warm(_warmth)
	if _gone >= _n("gone", 70.0) and not _sure:
		_no = true   # away from it, or right on past it
		_warmth = 0.0
	if not bool(f.get("seen", true)):
		_fair = false
	if _run != null:
		if _run.joined:
			_warm(1.0)
		return
	_left_to_see -= dt
	if _left_to_see <= 0.0:
		_make_of_it(float(f["roll_b"]))


func _warm(amount: float) -> void:
	_joy = _joy or not _sure
	_sure = true
	_warmth = maxf(_warmth, amount)
	_no = false


## It has been given an order, or petted, with a trick in hand: is that a yes? Being petted always is; being called may be
## either, by what it was up to. Anything else to do, for you or for the world, says nothing about the trick.
func answered(command: String) -> void:
	_still = 0.0
	if _on == "":
		return
	match command:
		"pet":
			_warm(1.0)
			_joy = false   # the petting says it all
		"come":
			_called = true
			if (trick(_on).get("yes", []) as Array).has("call"):
				_warm(0.6)
				_joy = false
			elif _warmth <= 0.0 and bool(trick(_on).get("call_no", false)):
				_no = true
		_:
			if _warmth <= 0.0:
				_fair = false


# The time for answering is up: what it makes of it, and what comes next.
func _make_of_it(roll: float) -> void:
	var id := _on
	_on = ""
	if not _fair or (_warmth <= 0.0 and not _no and _still > _n("away", 60.0)):
		_gap = maxf(_gap, _between("gap", 150.0, 240.0, roll))
		_again = 0
		return   # you weren't there
	var k := _entry(id)
	if _warmth > 0.0 or not _repeat:   # nobody minds the third time falling flat
		k["n"] = int(k["n"]) + 1
		var told := 0.6 + 0.4 * _warmth if _warmth > 0.0 else _n("no", 0.15) if _no else _n("nothing", 0.22)
		# It learns fastest the first few times, and most from a yes: that's what it was hoping for.
		k["e"] = lerpf(float(k["e"]), told, maxf(_n("learn", 0.25), 1.0 / (float(k["n"]) + (1.5 if _warmth > 0.0 else 2.5))))
	if _warmth > 0.0:
		k["y"] = int(k["y"]) + 1
		k["d"] = 0
		_ignored = 0
		_gap = _between("gap_liked", 90.0, 150.0, roll)
		if not _repeat:
			# Straight away again, the first time you like it; once it's an old game, as the mood takes it.
			var most := int(_n("again", 2.0))
			_again = 0 if _called else most if int(k["y"]) == 1 else mini(int(roll * (most + 1)), most)
		_again_in = _between("again_in", 1.0, 4.0, roll)
	else:
		if not _repeat:
			_ignored += 1
		_again = 0
		_gap = minf(_between("gap", 150.0, 240.0, roll) * (1.0 + 0.5 * _ignored), _n("gap_most", 600.0))
	if float(k["e"]) < _n("drop_below", 0.3):
		# It has got nowhere with this. In a good few hours it may have another go; after that, in twice as many.
		k["until"] = _played + _n("drop_for", 7200.0) * pow(2.0, mini(int(k["d"]), 5))
		k["d"] = int(k["d"]) + 1
		k["e"] = _n("back_at", 0.42)


## What it could try on you just now. True when it has begun (act() plays it).
## f: companion_pos, player_pos, player_velocity, dist, paces, bond, play and energy (how it feels), free (nothing else is
## going on), hurried, busy (sat down, fishing), listening, seen (nothing covers the world), side (0 from above), wearing
## (its shape), shapes (the ones it could take just now), creatures [{ id, pos, species }], taps, roll, roll_b.
func consider(dt: float, f: Dictionary) -> bool:
	if _run != null:
		return true
	_look_in -= dt
	if not enabled() or not bool(f["free"]) or bool(f.get("hurried", false)) or bool(f.get("busy", false)) \
			or bool(f.get("listening", false)) or not bool(f.get("seen", true)):
		return false
	if _asked != "":
		if _ready(trick(_asked), f) and _look_in <= 0.0:
			_look_in = 0.25
			return _begin(trick(_asked), f)
		return false
	if _on != "" or float(f["energy"]) < _n("min_energy", 0.3) or _still > _n("away", 60.0) * 4.0:
		return false
	if _again > 0:
		_again_in -= dt
		if _again_in > 0.0 or _look_in > 0.0:
			return false
		_look_in = 0.25
		if _again_in < -7.0:
			_again = 0   # the moment has gone
			return false
		var same := trick(last_one())
		if _ready(same, f) and _begin(same, f, true):
			_again -= 1
			return true
		return false
	var playful := float(f["play"]) >= _n("min_play", 0.3)
	# You coming straight up to it is a moment of its own, whatever it had in mind and whenever it meant to.
	if _coming > 0.0 and not _weighed and playful and _quiet >= _n("near_after", 60.0):
		for t in book()["list"]:
			if String(t["when"]) == "near" and _may(t, f) and _ready(t, f):
				_weighed = true
				if float(f["roll"]) < clampf(guess(String(t["id"])) * 1.2, 0.2, 0.95):
					return _begin(t, f)
	# The two of you's own game, when you come into a world, it is always in the mood for.
	if _gap > 0.0 or not (playful or _hello):
		return false
	_wish_left -= dt
	if _wish == "" or _wish_left <= 0.0:
		_hello = false
		_wish = _choose(f)
		_wish_left = _between("wish", 12.0, 20.0, float(f["roll_b"]))
	if _wish == "" or _look_in > 0.0 or not _ready(trick(_wish), f):
		return false
	_look_in = 0.4
	return _may(trick(_wish), f) and _begin(trick(_wish), f)


# Whether this one could be played at all: enough trust, not dropped, and what it needs is about.
func _may(t: Dictionary, f: Dictionary) -> bool:
	if t.is_empty() or float(f["bond"]) < float(t.get("bond", 0.0)) or given_up(String(t["id"])):
		return false
	if bool(t.get("above", false)) and float(f.get("side", 0.0)) != 0.0:
		return false
	for need in t.get("needs", []):
		match String(need):
			"hide":
				if places == null or places.size() == 0:
					return false
			"shape":
				if _other_shapes(f).is_empty():
					return false
			"them":
				if _them(f).is_empty():
					return false
	return true


# Whether you are doing what this one waits for.
func _ready(t: Dictionary, f: Dictionary) -> bool:
	if t.is_empty():
		return false
	var d := float(f["dist"])
	match String(t["when"]):
		"stand": return _stood >= _n("stood", 2.2) and d <= _n("reach", 190.0)
		"walk": return _walked >= _n("walked", 1.6) and (f["player_velocity"] as Vector2).length() > 60.0 and d <= 120.0
		"near": return _coming >= 0.08 and _own_speed < 30.0 and d <= 84.0 and d >= 26.0
	return false


# One you have liked, more often than not, unless it has only just done it; otherwise whichever it's curious about, the
# untried first.
func _choose(f: Dictionary) -> String:
	var liked: Array = []
	var all: Array = []
	var fresh := 0.0
	for t in book()["list"]:
		if String(t["when"]) == "near" or not _may(t, f):
			continue
		var id := String(t["id"])
		var w := pow(maxf(guess(id) - 0.15, 0.03), 2.0)
		if likes(id):
			var rested := clampf((_played - float(_when.get(id, -INF))) / _n("again_after", 900.0), 0.1, 1.0)
			fresh = maxf(fresh, rested)
			liked.append([id, w * rested])
		all.append([id, w * (_n("untried", 1.8) if times(id) == 0 else 1.0) * (0.12 if _last.has(id) else 1.0) * (0.3 if id == _wish else 1.0)])
	var roll := float(f["roll"])
	var p := _n("prefer", 0.7) * fresh
	if not liked.is_empty() and roll < p:
		return _draw(liked, roll / p)
	return _draw(all, (roll - p) / (1.0 - p) if not liked.is_empty() else roll)


static func _draw(from: Array, roll: float) -> String:
	var sum := 0.0
	for c in from:
		sum += float(c[1])
	var at := clampf(roll, 0.0, 0.9999) * sum
	for c in from:
		at -= float(c[1])
		if at < 0.0:
			return String(c[0])
	return String(from.back()[0]) if not from.is_empty() else ""


func _other_shapes(f: Dictionary) -> Array:
	var out: Array = (f.get("shapes", []) as Array).duplicate()
	out.erase(f.get("wearing", ""))
	return out


# The wandering animals it could pass for: [{ id, pos, species }], nearest you first.
func _them(f: Dictionary) -> Array:
	var out: Array = []
	var you: Vector2 = f["player_pos"]
	for c in f.get("creatures", []):
		var sp := String(c.get("species", ""))
		var d := you.distance_to(c["pos"])
		if d >= 50.0 and d <= _n("them_reach", 200.0) and (sp == String(f.get("wearing", "")) or (f.get("shapes", []) as Array).has(sp)):
			out.append(c)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return you.distance_squared_to(a["pos"]) < you.distance_squared_to(b["pos"]))
	return out


# Begin it, if the place for it is there. False when it isn't.
func _begin(t: Dictionary, f: Dictionary, repeat: bool = false) -> bool:
	var fixed := {}
	_thing = ""
	for need in t.get("needs", []):
		match String(need):
			"hide":
				var h := _somewhere_to_hide(f, String(t["when"]) == "walk")
				if h.is_empty():
					return false
				fixed["hide"] = h
				_hid.append(h["foot"])
				if _hid.size() > 2:
					_hid.pop_front()
			"shape":
				var shapes := _other_shapes(f)
				if shapes.is_empty():
					return false
				fixed["shape"] = shapes[int(float(f["roll_b"]) * shapes.size()) % shapes.size()]
			"them":
				var them := _them(f)
				if them.is_empty():
					return false
				_thing = String(them[0]["id"])
				fixed["shape"] = String(them[0]["species"])
	var id := String(t["id"])
	_fixed = fixed
	_run = TryRunner.new(t, t["steps"], _hand, float(f["roll_b"]), [{ "do": "look", "at": "you", "for": 1.0, "if": "no" }])
	_asked = ""
	_wish = ""
	_hello = false
	_unheard = 0.0
	_unseen = 0.0
	_last.append(id)
	if _last.size() > 2:
		_last.pop_front()
	_when[id] = _played
	_stood_at = f["player_pos"]
	_on = id
	_repeat = repeat
	_came = 0.0
	_came_from = 0.0
	_gone = 0.0
	_turns = 0
	_stopped = 0.0
	_warmth = 0.0
	_sure = false
	_by_it = 0.0
	_no = false
	_called = false
	_fair = true
	_joy = false
	return true


# A tree with room behind it. Standing about: near it, and in good view of you. Walking: some way on, close by where
# you're going, and where it can be hidden before you're there.
func _somewhere_to_hide(f: Dictionary, on_your_way: bool) -> Dictionary:
	if places == null:
		return {}
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	var speed := maxf((f["player_velocity"] as Vector2).length(), 60.0)
	var bolt := float((f["paces"] as Dictionary).get("bolt", 270.0)) * 0.92
	var found: Array = []
	for h in places.near(you + _heading * 290.0, 170.0) if on_your_way else places.near(at, 210.0):
		var to_it: Vector2 = h["spot"] - you
		var cost := 0.0
		if on_your_way:
			var on := to_it.dot(_heading)
			var aside := absf(to_it.cross(_heading))
			if on > 430.0 or aside > 90.0 or at.distance_to(h["spot"]) / bolt + 0.7 > (on - 72.0) / speed:
				continue
			cost = on + aside
		else:
			var d := to_it.length()
			if d < 70.0 or d > 210.0 or absf(to_it.y) > 125.0:
				continue
			cost = at.distance_to(h["spot"]) + absf(d - 115.0) * 0.6
		if _hid.has(h["foot"]):
			cost += 70.0
		found.append([cost, h])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i in mini(found.size(), 6):
		if places.open(found[i][1]):
			return found[i][1]
	return {}


## It's in the middle of one.
func running() -> bool:
	return _run != null


## The one it's doing ("" when none).
func now() -> String:
	return _run.id() if _run != null else ""


## The last one it did ("" when none yet).
func last_one() -> String:
	return String(_last.back()) if not _last.is_empty() else ""


## It's playing with you, or was a moment ago: a pet reaches it wherever it has got to, and is always welcome.
func playing() -> bool:
	return _run != null or _playing > 0.0


## Out of sight on purpose: nothing should give it away.
func hidden() -> bool:
	return _run != null and _run.hidden


func sits() -> bool:
	return _run != null and _run.sits


## The animal it's pretending to be ("" for itself).
func guise() -> String:
	return _run.guise if _run != null else ""


## True once, when you have joined in and it's in the open to be glad about it.
func take_joy() -> bool:
	if not _joy or hidden() or (_run != null and not _run.joined):
		return false
	_joy = false
	return true


## Whatever it was up to is over: you've asked it for something, or gone.
func stop() -> void:
	if _run == null:
		return
	_run = null
	_playing = _n("playing_after", 3.0)
	_left_to_see = 0.6


## Called each frame while one is running: false when it should let go. `heard`: whether it really had the body last frame.
func holds(dt: float, f: Dictionary, heard: bool) -> bool:
	if _run == null:
		return false
	_unheard = 0.0 if heard else _unheard + dt
	_unseen = 0.0 if bool(f.get("seen", true)) else _unseen + dt
	if _unheard > 0.4 or _run.lost:
		# Something else had it, or it couldn't get there: nothing has been tried.
		_run = null
		_on = ""
		_gap = maxf(_gap, 15.0)
		return false
	if float(f["dist"]) > _n("leash", 340.0) or _run.total > _n("max_time", 32.0) or _unseen > 0.5 or bool(f.get("busy", false)) \
			or (bool(f.get("hurried", false)) and _run.total > 5.0 and _warmth <= 0.0):
		stop()
		return false
	return true


## One frame of what it's doing: an intent, or {} when it's over.
func act(dt: float, f: Dictionary) -> Dictionary:
	if _run == null:
		return {}
	var g := f.duplicate(false)
	g["heading"] = _heading
	g["came"] = _came
	g["coming"] = _coming > 0.1
	g["yes"] = _warmth > 0.0
	g.merge(_fixed, true)
	if _thing != "":
		var them: Array = []
		for c in f.get("creatures", []):
			if String(c.get("species", "")) == String(_fixed.get("shape", "")):
				them.append(c["pos"])
			if String(c["id"]) == _thing:
				g["thing"] = c["pos"]
		g["them"] = them
	var out := _run.step(dt, g)
	if out.is_empty():
		if _run.joined:
			_warm(1.0)
		_run = null
		_playing = _n("playing_after", 3.0)
		_left_to_see = 1.5 if _warmth > 0.0 else _n("see_for", 4.5)
	return out


# ---- For us -------------------------------------------------------------------------------------

## Developer mode: play this one as soon as you're doing what it waits for, whatever the bond or the hour. Returns what
## it's up to and what it needs of you, in words.
func ask_for(id: String) -> String:
	var t := trick(id)
	if t.is_empty():
		return ""
	_asked = id
	_again = 0
	_on = ""
	_look_in = 0.0
	var how := "Stand still"
	match String(t["when"]):
		"walk": how = "Walk along"
		"near": how = "Walk straight up to it"
	if (t.get("needs", []) as Array).has("hide"):
		how += ", with a tree " + ("ahead of you" if String(t["when"]) == "walk" else "near")
	if (t.get("needs", []) as Array).has("them"):
		how += ", with wild animals near"
	return "Next: it %s. %s." % [String(t["says"]), how]


## ...the next in the list after the last one asked for, or `after`.
func ask_for_next(after: String = "") -> String:
	var ids: Array = book()["by_id"].keys()
	return ask_for(String(ids[(ids.find(after if after != "" else _asked if _asked != "" else last_one()) + 1) % ids.size()]))


func snapshot() -> Dictionary:
	var liked: Array = []
	var dropped: Array = []
	for id in _known:
		if likes(id):
			liked.append("%s %d/%d" % [id, yeses(id), times(id)])
		elif given_up(id):
			dropped.append(id)
	return { "now": now(), "step": _run.doing() if _run != null else "", "watching": _on, "warmth": _warmth, "came": _came,
		"wish": _wish, "asked": _asked, "gap": _gap, "again": _again, "liked": liked, "dropped": dropped,
		"tried": _known.size(), "favourite": favourite() }


func save() -> Dictionary:
	var of := {}
	for id in _known:
		var k: Dictionary = _known[id]
		of[id] = { "e": snappedf(float(k["e"]), 0.001), "n": int(k["n"]), "y": int(k["y"]) }
		if int(k["d"]) > 0:
			of[id]["d"] = int(k["d"])
		if float(k["until"]) > _played:
			of[id]["until"] = roundf(float(k["until"]))
	return { "of": of, "played": roundf(_played) }


func load(data: Variant) -> void:
	_known = {}
	_played = 0.0
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if d.get("played") is float or d.get("played") is int:
		_played = maxf(0.0, float(d["played"]))
	if d.get("of") is Dictionary:
		for id in d["of"]:
			var k: Variant = d["of"][id]
			if not (k is Dictionary) or _known.size() >= 40 or not (k.get("e") is float or k.get("e") is int):
				continue
			var until: Variant = k.get("until", 0.0)
			_known[String(id)] = {
				"e": clampf(float(k["e"]), 0.0, 1.0), "n": maxi(0, int(k.get("n", 0))), "y": maxi(0, int(k.get("y", 0))), "d": maxi(0, int(k.get("d", 0))),
				"until": float(until) if until is float or until is int else 0.0,
			}
