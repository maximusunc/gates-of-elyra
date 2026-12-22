class_name CompanionWays
extends RefCounted
## WAYS OF ITS OWN (L-12, docs/companion-design.md): the handful of small habits that make this companion this one and
## no other. It turns round twice before it lies down; it says hello to lamps; it always walks at your left hand. Pure:
## what is happening in, what (if anything) its habits do about it out.
##
## It is BORN with one from each list in data/ways.json (how it walks, how it lies down, what it does at a certain
## moment, something growing and something made that it can't pass), picked by the temperament it was born with, once,
## and saved. It GROWS a few more, over many hours, from what the two of you do together: fish a lot and it takes to
## lying down when you cast.
##
## A habit is only worth having if you come to know it, so each is done nearly every time its moment comes round, looks
## the same each time, and for the first couple of times ends with a look at you. And it is never in the way: any order
## ends it, it never starts while something else is going on, and it lets go when you walk off.
##
## Three ways in. WayAction asks `consider` and plays `act` (moments, and things it can't pass). The brain asks `walk`
## where to be while it follows you. RestAction asks `lie_spot` and `settle` before it lies down.

const FAMILIES := ["walk", "lie", "moment", "wild", "made"]
const BOOK := "res://data/ways.json"
## How long a moment waits for the companion to be free, or for you to stand still, before it has passed.
const WAITS := { "stop": 1.6, "set_off": 1.0, "arrive": 15.0, "pet": 3.5, "sit": 8.0, "cast": 4.0, "catch": 5.0,
	"reunion": 8.0, "examine": 7.0 }
## The moments it answers even with its ear to something (it listens for your float while you fish).
const WHILE_LISTENING := ["cast", "catch"]

static var _book: Dictionary = {}

var _cfg: Dictionary = {}
var _has: Array = []            # ids, in the order it got them
var _counts: Dictionary = {}    # what the two of you do together -> how much, since a habit last grew from it
var _played := 0.0              # seconds together
var _grown := 0
var _shy: Dictionary = {}       # id -> times it will still end with a look at you
var _hand := 1.0                # which way round it goes, always
var _by_family: Dictionary = {} # family -> [way], worked out from _has
var _new_way := ""              # the one that has just grown (take_grown)

# What you are doing.
var _walked := 0.0
var _stood := 0.0
var _heading := Vector2.DOWN    # the way you're going, or last went
var _slow_heading := Vector2.DOWN
var _stood_at := Vector2.ZERO
var _event := ""
var _event_left := 0.0
var _event_pos := Vector2.ZERO
var _door: Variant = null

# What it is doing about it.
var _run: WayRunner = null
var _run_thing: Dictionary = {}
var _run_from := {}             # facts fixed as the habit began: stood, door, water
var _unheard := 0.0             # seconds it has been running with something else in charge
var _walk_on := 0.0             # seconds you have been walking off while it circles you
var _ended := false
var _playing := 0.0             # a moment after something else last played one of its habits (flourish, settle)
var _gap := 4.0                 # until the next habit of any kind
var _thing_gap := 8.0
var _gaps: Dictionary = {}      # id -> seconds
var _done: Array = []           # things done lately: [{ kind, pos, id, left }]
var _look_in := 0.0
var _shown: Dictionary = {}     # id -> times, this session (the debug readout, tests)
var _settled_ago := 999.0       # since it last lay down with its habit

# Its way of walking.
var _walk_t := 0.0
var _side := 1.0
var _side_now := 1.0            # ...as it crosses over behind you
var _beat := 6.0                # until the next hop, glance, stop or run
var _beat_left := 0.0           # ...and how long the one it's having goes on

var things: WayThings = null


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


## data/ways.json, read once: its lists, its kinds, and every way by its id (with its family).
static func book() -> Dictionary:
	if _book.is_empty():
		var raw := WorldData.load_json(BOOK)
		var by_id := {}
		for fam in FAMILIES:
			for w in raw.get(fam, []):
				w["family"] = fam
				by_id[String(w["id"])] = w
		_book = { "kinds": raw.get("kinds", {}), "by_id": by_id, "lists": raw }
	return _book


static func way(id: String) -> Dictionary:
	return book()["by_id"].get(id, {})


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _between(key: String, low: float, high: float, roll: float) -> float:
	var r: Variant = _cfg.get(key, [low, high])
	return lerpf(float(r[0]), float(r[1]), roll) if r is Array and (r as Array).size() >= 2 else lerpf(low, high, roll)


func enabled() -> bool:
	return bool(_cfg.get("enabled", false)) and not _has.is_empty()


# ---- Which it has -------------------------------------------------------------------------------

## The ones it was born with, found the first time anyone asks (an old save finds the ones it always had). One from each
## list the config's `born` names; a list added later gives an old companion its one too. True when anything was added.
func find(birth: Dictionary) -> bool:
	if not bool(_cfg.get("enabled", false)):
		return false
	var mark := ""
	var keys: Array = birth.keys()
	keys.sort()
	for k in keys:
		mark += "%s%d|" % [k, roundi(float(birth[k]) * 10000.0)]
	if _has.is_empty():
		_hand = 1.0 if hash(mark + "hand") % 2 == 0 else -1.0
		_side = _hand
	var added := false
	for fam in _cfg.get("born", FAMILIES):
		if not _of(fam).is_empty():
			continue
		var pool: Array = []
		for w in book()["lists"].get(fam, []):
			if bool(w.get("born", true)):
				pool.append(String(w["id"]))
		if not pool.is_empty():
			var dice := RandomNumberGenerator.new()
			dice.seed = hash(mark + String(fam))   # so one list's pick says nothing about another's
			_add(pool[dice.randi() % pool.size()])
			added = true
	return added


func _add(id: String) -> void:
	_has.append(id)
	_shy[id] = int(_n("show_off", 2.0))
	_sort_out()


func _sort_out() -> void:
	_by_family = {}
	var kinds: Array = []
	for id in _has:
		var w := way(id)
		if w.is_empty():
			continue   # one that has been taken out of the book
		var fam := String(w["family"])
		if not _by_family.has(fam):
			_by_family[fam] = []
		_by_family[fam].append(w)
		for k in w.get("of", []):
			if not kinds.has(k):
				kinds.append(k)
	if things != null and (kinds.size() != things.watching().size() or kinds != things.watching()):
		things.watch(kinds)


func _of(family: String) -> Array:
	return _by_family.get(family, [])


func ids() -> Array:
	return _has.duplicate()


## Every habit it has, as a plain sentence each ("It says hello to lamps."), for the debug readout.
func sentences() -> Array:
	var out: Array = []
	for id in _has:
		if not way(id).is_empty():
			out.append("It %s." % String(way(id)["says"]))
	return out


## The world it's in: what stands about there.
func set_things(t: WayThings) -> void:
	things = t
	_sort_out()


## Swap what it has (tests, and trying them out).
func set_ways(list: Array) -> void:
	_has = []
	for id in list:
		_add(String(id))
	stop()


# ---- What happens -------------------------------------------------------------------------------

## You have come into a world; `door` is where you came in, when known.
func arrive() -> void:
	stop()
	_done = []
	_door = null
	_walked = 0.0
	_stood = 0.0
	_thing_gap = _n("first_thing", 6.0)
	tell("arrive")


## Something it might have a habit about: sit, cast, catch, pet, examine, reunion, arrive (stop and set_off it sees itself).
func tell(on: String, pos: Variant = null) -> void:
	if not enabled() or _moment_for(on).is_empty():
		return
	_event = on
	_event_left = float(WAITS.get(on, 2.0))
	_event_pos = pos if pos is Vector2 else Vector2.ZERO


## What the two of you do together, counted: what a new habit may grow from. "kind:lamp"-style keys are things you look into.
func note(subject: String, amount: float = 1.0) -> void:
	if bool(_cfg.get("enabled", false)) and subject != "":
		_counts[subject] = float(_counts.get(subject, 0.0)) + amount


## The moment waiting for its habit ("" when none).
func waiting() -> String:
	return _event


func _moment_for(on: String) -> Dictionary:
	for w in _of("moment"):
		if String(w["on"]) == on:
			return w
	return {}


## Each frame: how you are moving, and the time. f: the facts consider() takes. `scale` speeds up growing (Developer mode).
func watch(dt: float, f: Dictionary, scale: float = 1.0) -> void:
	_gap = maxf(0.0, _gap - dt)
	_playing = maxf(0.0, _playing - dt)
	_thing_gap = maxf(0.0, _thing_gap - dt)
	_settled_ago += dt
	for id in _gaps:
		_gaps[id] = maxf(0.0, float(_gaps[id]) - dt)
	for i in range(_done.size() - 1, -1, -1):
		_done[i]["left"] = float(_done[i]["left"]) - dt
		if float(_done[i]["left"]) <= 0.0:
			_done.remove_at(i)
	_played += dt * scale
	if _event != "":
		_event_left -= dt
		if _event_left <= 0.0:
			_event = ""

	var v: Vector2 = f["player_velocity"]
	var speed := v.length()
	if speed > _n("walk_from", 20.0):
		_heading = v / speed
		_slow_heading = _slow_heading.slerp(_heading, 1.0 - exp(-dt / _n("turn_time", 0.35))) if _slow_heading.dot(_heading) > -0.95 \
			else _slow_heading.rotated(6.0 * dt * _hand)
		_walked += dt
		if _stood >= _n("stood_min", 1.6) and _walked >= 0.12:
			_stood = 0.0
			tell("set_off")
		elif _walked >= 0.12:
			_stood = 0.0
	else:
		if _stood == 0.0:
			_stood_at = f["player_pos"]
		_stood += dt
		_walk_t = 0.0
		_beat_left = 0.0
		if _stood >= _n("stop_after", 0.3) and _walked > 0.0:
			if _walked >= _n("walked_min", 1.2):
				tell("stop")
			_walked = 0.0
		if _stood >= _n("stood_min", 1.6):
			_stood_at = f["player_pos"]


## What it could be doing about it now. True when a habit has begun (act() plays it).
## f: companion_pos, player_pos, player_velocity, dist, paces, free (nothing else is going on), listening (it has its ear
## to something), hurried, creatures [{ id, pos }], door (where you came in, when known), roll, roll_b.
func consider(dt: float, f: Dictionary, liking: Callable = Callable()) -> bool:
	if _run != null:
		return true
	if not bool(f["free"]) or bool(f.get("hurried", false)):
		return false
	var listening := bool(f.get("listening", false))
	if listening and not WHILE_LISTENING.has(_event):
		return false
	var roll := float(f["roll"])
	var speed := (f["player_velocity"] as Vector2).length()
	if _event != "" and float(f["dist"]) <= _n("with_you", 260.0):
		var m := _moment_for(_event)
		if not m.is_empty() and float(_gaps.get(String(m["id"]), 0.0)) <= 0.0 and (_gap <= 0.0 or _event != "stop"):
			var r := _runner(m, roll)
			if not r.needs_you_still() or speed < 12.0:
				var on := _event
				_event = ""
				var g: Array = m.get("gap", [2.0, 4.0])
				_gaps[String(m["id"])] = lerpf(float(g[0]), float(g[1]), float(f["roll_b"])) * _easing(m) / _likes(m, liking)
				if roll < _n("chance", 0.92):
					_begin(r, { "pos": _event_pos } if on == "examine" else {}, f)
					return true
			else:
				return false   # it waits for you to stand still, while the moment lasts
	# Something it can't pass.
	_look_in -= dt
	if _look_in > 0.0 or _gap > 0.0 or _thing_gap > 0.0 or listening:
		return false
	_look_in = _n("look_every", 0.5)
	var hit := _something(f, speed)
	if hit.is_empty():
		return false
	var w: Dictionary = hit["way"]
	_thing_gap = _between("thing_gap_walking" if speed > 20.0 else "thing_gap", 25.0, 50.0, float(f["roll_b"])) / _likes(w, liking)
	_done.append({ "kind": hit["kind"], "pos": hit["pos"], "id": hit.get("id", ""), "left": _between("thing_again", 180.0, 300.0, roll) })
	_begin(_runner(w, roll), hit, f)
	return true


# Nearly every time at first, so you come to know it by it; then, the more often you've seen it today, the longer until
# the next, so you don't tire of it.
func _easing(w: Dictionary) -> float:
	var over := float(_shown.get(String(w["id"]), 0)) - _n("ease_after", 8.0)
	return clampf(1.0 + over / maxf(_n("ease_over", 12.0), 1.0), 1.0, _n("ease_most", 3.0))


func _likes(w: Dictionary, liking: Callable) -> float:
	return maxf(0.2, float(liking.call("way:" + String(w["id"])))) if liking.is_valid() else 1.0


# The nearest thing it has a habit about and hasn't lately seen to: { way, kind, pos, id? }.
func _something(f: Dictionary, speed: float) -> Dictionary:
	var at: Vector2 = f["companion_pos"]
	var you: Vector2 = f["player_pos"]
	var reach := _n("reach", 110.0)
	var with_you := _n("with_you_walking", 150.0) if speed > 20.0 else _n("with_you", 260.0)
	var ways := _of("wild") + _of("made")
	var found: Array = things.near(at, reach) if things != null else []
	var creatures := false
	for w in ways:
		creatures = creatures or (w["of"] as Array).has("creature")
	if creatures:
		for c in f.get("creatures", []):
			var d := at.distance_to(c["pos"])
			if d <= reach:
				found.append({ "kind": "creature", "pos": c["pos"], "d": d, "id": String(c["id"]) })
	for t in found:
		var pos: Vector2 = t["pos"]
		if pos.distance_to(you) > with_you or _seen_to(t):
			continue
		for w in ways:
			if (w["of"] as Array).has(t["kind"]):
				t["way"] = w
				return t
	return {}


# Whether it has seen to this one lately, or one like it close by.
func _seen_to(t: Dictionary) -> bool:
	var same := _n("thing_same", 150.0)
	for d in _done:
		if d["kind"] != t["kind"]:
			continue
		if String(t.get("id", "")) != "":
			if d["id"] == t["id"]:
				return true
		elif (d["pos"] as Vector2).distance_squared_to(t["pos"]) < same * same:
			return true
	return false


func _runner(w: Dictionary, roll: float, steps: Variant = null) -> WayRunner:
	var list: Array = steps if steps is Array else w.get("steps", [])
	var more: Array = []
	if int(_shy.get(String(w["id"]), 0)) > 0 and not list.is_empty() and String(list.back()["do"]) != "lie":
		# It is new to this one, or you are: it looks round to see that you saw. (Lying there it's looking at you anyway.)
		more = [{ "do": "look", "at": "you", "for": 1.1 }]
	return WayRunner.new(w, list, _hand, roll, more)


func _count(id: String) -> void:
	_shown[id] = int(_shown.get(id, 0)) + 1
	if int(_shy.get(id, 0)) > 0:
		_shy[id] = int(_shy[id]) - 1


func _begin(r: WayRunner, thing: Dictionary, f: Dictionary) -> void:
	_run = r
	_run_thing = thing
	_unheard = 0.0
	_walk_on = 0.0
	_count(r.id())
	_run_from = { "stood": _stood_at }
	if f.get("door") is Vector2:
		_run_from["door"] = f["door"]
	if things != null and String(r.way.get("about", "")) == "fish":
		var edge: Variant = things.water_near(f["player_pos"], 110.0)
		if edge is Vector2:
			_run_from["water"] = edge


func running() -> bool:
	return _run != null


## It's at one of its habits, or you have only just sat down and it has one about that: whatever would hold its body
## still (settling it beside your seat) waits a moment.
func engaged() -> bool:
	return _run != null or _playing > 0.0 or _event == "sit"


## The one it's doing ("" when none).
func now() -> String:
	return _run.id() if _run != null else ""


func stop() -> void:
	if _run != null:
		_ended = true
		_gap = maxf(_gap, _n("gap", 8.0))
	_run = null


## True once, after a habit has ended.
func just_ended() -> bool:
	var e := _ended
	_ended = false
	return e


## Called each frame while one is running: false when it should be let go of (you have gone, or walked off mid-circle).
## `heard`: whether it really had the body last frame.
func holds(dt: float, f: Dictionary, heard: bool) -> bool:
	if _run == null:
		return false
	var speed := (f["player_velocity"] as Vector2).length()
	_unheard = 0.0 if heard else _unheard + dt
	var on := String(_run.way.get("on", ""))
	# You've walked on: whatever was for while you stood there is over.
	var staying := _run.needs_you_still() or on == "stop" or on == "sit" or on == "cast" or on == "examine"
	_walk_on = _walk_on + dt if staying and speed > 30.0 else 0.0
	if _unheard > 0.4 or _walk_on > 0.2 or float(f["dist"]) > _n("leash", 300.0) or _run.total > _n("max_time", 16.0) \
			or (bool(f.get("hurried", false)) and _run.total > 1.0):
		stop()
		return false
	return true


## One frame of the habit it's doing: an intent, or {} when it's over.
func act(dt: float, f: Dictionary) -> Dictionary:
	if _run == null:
		return {}
	var out := _run.step(dt, _facts(f, _run_thing, _run_from))
	if out.is_empty():
		stop()
	return out


func _facts(f: Dictionary, thing: Dictionary, fixed: Dictionary) -> Dictionary:
	var g := f.duplicate(false)
	g["heading"] = _heading
	g.merge(fixed, true)
	if not thing.is_empty():
		var pos: Vector2 = thing["pos"]
		if String(thing.get("id", "")) != "":
			for c in f.get("creatures", []):
				if String(c["id"]) == String(thing["id"]):
					pos = c["pos"]   # it may have moved
		g["thing"] = pos
	return g


## A runner for when it has come to you, or null: its habit about being called, or, when what brought it is that you sat
## down, the one about that. ComeAction plays it.
func flourish(f: Dictionary) -> WayRunner:
	var on := "called"
	if _event == "sit":
		on = "sit"
		_event = ""
	var m := _moment_for(on)
	if not enabled() or m.is_empty():
		return null
	var r := _runner(m, float(f["roll"]))
	if r.needs_you_still() and (f["player_velocity"] as Vector2).length() > 12.0:
		return null
	_count(r.id())
	return r


## One frame of a runner got from flourish() or settle(): its intent, or {} when it's over.
func play(r: WayRunner, dt: float, f: Dictionary) -> Dictionary:
	var out := r.step(dt, _facts(f, {}, {}))
	_playing = 0.0 if out.is_empty() else 0.2
	if String(out.get("behavior", "")) == "at_rest" and String(r.way.get("family", "")) != "lie":
		_settled_ago = 0.0   # it has flopped down as it is: it needn't lie down all over again
	return out


# ---- How it walks with you ----------------------------------------------------------------------

## Where it is while it follows you: { move_target, desired_speed, look_at?, reactions? }, or {} to follow as any
## companion does. f: companion_pos, player_pos, player_velocity, dist, follow_point, walk_speed, top_speed, side (the
## perspective view's, 0 from above), roll.
func walk(dt: float, f: Dictionary) -> Dictionary:
	var list := _of("walk")
	if list.is_empty():
		return {}
	var w: Dictionary = list[0]
	var pv: Vector2 = f["player_velocity"]
	var speed := pv.length()
	if speed < _n("walk_from", 20.0) or float(f["dist"]) > _n("walk_reach", 230.0):
		_walk_t = 0.0
		_beat_left = 0.0
		return {}
	if _walk_t == 0.0:
		_beat = maxf(_beat, 2.0)
		_count(String(w["id"]))
	_walk_t += dt
	var roll := float(f["roll"])
	var you: Vector2 = f["player_pos"]
	var at: Vector2 = f["companion_pos"]
	var out := {}
	_beat -= dt
	_beat_left = maxf(0.0, _beat_left - dt)

	# The plain ones: something it does every so often while it follows as usual.
	if w.has("hop"):
		if _beat <= 0.0:
			_beat = _pick(w["hop"], roll)
			return { "reactions": ["hop"] }
		return {}
	if w.has("stop"):
		if _beat_left > 0.0:
			return { "move_target": at, "desired_speed": 0.0, "look_at": at - _heading * 120.0 }
		if _beat <= 0.0 and float(f["dist"]) < 120.0:
			_beat = _pick(w["stop"], roll)
			_beat_left = float(w.get("stop_for", 1.4))
			return { "move_target": at, "desired_speed": 0.0, "look_at": at - _heading * 120.0, "reactions": ["perk"] }
		return {}
	if w.has("run"):
		var on := float(w.get("run_off", 150.0))
		if _beat_left > 0.0:
			var spot := you + _slow_heading * on
			var ahead := (at - you).dot(_slow_heading)
			if ahead >= on * 0.8 or _beat_left < 1.0:
				# There: it waits, looking back, until you come up with it.
				_beat_left = minf(_beat_left, 2.2)
				return { "move_target": at, "desired_speed": 0.0, "look_at": you }
			return _keep(at, spot, pv, f, float(f["top_speed"]))
		if _beat <= 0.0 and float(f["dist"]) < 130.0:
			_beat = _pick(w["run"], roll)
			_beat_left = 5.0
			out["reactions"] = ["perk"]
			return out
		return {}

	# The ones with a place of their own beside you.
	var angle := float(w.get("angle", 180.0))
	if w.has("swap") and _beat <= 0.0:
		_beat = _pick(w["swap"], roll)
		_side = -_side
	if w.has("swap"):
		_side_now = move_toward(_side_now, _side, dt / 1.2)
		angle = 180.0 - (180.0 - angle) * _side_now   # it crosses over behind you
	if w.has("swing"):
		angle += float(w["swing"]) * sin(TAU * _walk_t / float(w.get("every", 4.0)))
	if float(f.get("side", 0.0)) != 0.0 and absf(angle) > 120.0:
		return {}   # seen from behind you, it would be behind the camera
	var spot2 := you + _slow_heading.rotated(deg_to_rad(angle)) * float(w.get("off", 36.0)) \
		+ _slow_heading * 7.0 * sin(_walk_t * 1.3) * sin(_walk_t * 0.53)   # not as if on a rail: it drops back a step, and makes it up
	out = _keep(at, spot2, pv, f, float(f["top_speed"]))
	if w.has("glance"):
		if _beat <= 0.0:
			_beat = _pick(w["glance"], roll)
			_beat_left = 0.8
		if _beat_left > 0.0:
			out["look_at"] = you
	return out


# Keep a place that moves with you: your own pace, and as much more as it is out of its place.
func _keep(at: Vector2, spot: Vector2, pv: Vector2, f: Dictionary, top: float) -> Dictionary:
	spot = WayRunner.round_you(at, spot, f["player_pos"], _hand)
	var want := (pv + (spot - at) * _n("walk_gain", 2.2)).limit_length(top)
	return { "move_target": at + want * 0.7, "desired_speed": want.length() }


static func _pick(range: Variant, roll: float) -> float:
	return lerpf(float(range[0]), float(range[1]), roll)


# ---- How it lies down ---------------------------------------------------------------------------

## Where it lies down: { pos }, or {} for anywhere near you.
func lie_spot(f: Dictionary) -> Dictionary:
	var list := _of("lie")
	if list.is_empty() or not (list[0] as Dictionary).has("spot"):
		return {}
	var w: Dictionary = list[0]
	var you: Vector2 = f["player_pos"]
	var at: Vector2 = f["companion_pos"]
	var off := float(w.get("off", 46.0))
	var near_side := 1.0 if at.x >= you.x else -1.0
	var pos := you
	match String(w["spot"]):
		"you": pos = you + Vector2(near_side * off, 5.0)
		"left": pos = you + Vector2(-off, 5.0)
		"right": pos = you + Vector2(off, 5.0)
		"feet": pos = you + Vector2(0.0, off)
		"off":
			var d := at - you
			pos = you + (d.normalized() if d.length() > 4.0 else Vector2(near_side, 0.4).normalized()) * off
		"thing":
			var found: Array = things.near(you, float(w.get("reach", 130.0)), w.get("of", [])) if things != null else []
			if found.is_empty():
				return {}
			var t: Vector2 = found[0]["pos"]
			var d2 := you - t
			pos = t + (d2.normalized() if d2.length() > 1.0 else Vector2.DOWN) * off
	return { "pos": pos }


## What it does before it lies down: a runner to play(), or null (nothing, or it was only just lying here).
func settle(roll: float) -> WayRunner:
	var list := _of("lie")
	if list.is_empty() or not (list[0] as Dictionary).has("first") or _settled_ago < _n("settle_again", 20.0):
		return null
	return _runner(list[0], roll, list[0]["first"])


## It has lain down (this frame, and each frame it goes on lying there).
func lying(first: bool) -> void:
	_settled_ago = 0.0
	if first and not _of("lie").is_empty():
		_count(String(_of("lie")[0]["id"]))


func is_lying() -> bool:
	return _settled_ago <= 0.3


## Which way it looks as it lies there, when that is a habit too: "away" (its back to you), "you", or "".
func lies_facing() -> String:
	return String(_of("lie")[0].get("look", "")) if enabled() and not _of("lie").is_empty() else ""


# ---- Growing new ones ---------------------------------------------------------------------------

## Whether a new habit has come to it, from what the two of you do most: called now and then, at a quiet moment. Returns
## its id, or "".
func grow(roll: float) -> String:
	var hours: Array = _cfg.get("grow_hours", [])
	if not bool(_cfg.get("enabled", false)) or _has.is_empty() or _grown >= hours.size() \
			or _played < float(hours[_grown]) * 3600.0:
		return ""
	var best := ""
	var most := _n("grow_need", 10.0)
	for subject in _counts:
		if float(_counts[subject]) >= most and not _ways_about(subject).is_empty():
			most = float(_counts[subject])
			best = subject
	if best == "":
		return ""
	var pool := _ways_about(best)
	var id := String(pool[mini(int(roll * pool.size()), pool.size() - 1)]["id"])
	_grown += 1
	_counts[best] = 0.0
	_add(id)
	_new_way = id
	return id


# The habits that could grow from one thing you do, leaving out any subject it already has a habit about.
func _ways_about(subject: String) -> Array:
	var out: Array = []
	var kind := subject.trim_prefix("kind:") if subject.begins_with("kind:") else ""
	for id in _has:
		var w := way(id)
		if (kind != "" and (w.get("of", []) as Array).has(kind)) or (kind == "" and String(w.get("about", "")) == subject):
			return out
	for id in book()["by_id"]:
		var w: Dictionary = book()["by_id"][id]
		if (kind != "" and (w.get("of", []) as Array).has(kind) and String(w["family"]) != "lie") \
				or (kind == "" and String(w.get("about", "")) == subject):
			out.append(w)
	return out


func hours_together() -> float:
	return _played / 3600.0


# ---- Saving, and showing ------------------------------------------------------------------------

func save() -> Dictionary:
	var c := {}
	for k in _counts:
		if float(_counts[k]) > 0.0:
			c[k] = snappedf(float(_counts[k]), 0.1)
	var shy := {}
	for k in _shy:
		if int(_shy[k]) > 0:
			shy[k] = int(_shy[k])
	return { "has": _has.duplicate(), "hand": _hand, "counts": c, "played": roundf(_played), "grown": _grown, "new": shy }


func load(data: Variant) -> void:
	_has = []
	_shy = {}
	_counts = {}
	_played = 0.0
	_grown = 0
	_by_family = {}
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if d.get("has") is Array:
		for id in d["has"]:
			if id is String and _has.size() < 24 and not _has.has(id):
				_has.append(id)
	if d.get("hand") is float or d.get("hand") is int:
		_hand = -1.0 if float(d["hand"]) < 0.0 else 1.0
	_side = _hand
	if d.get("counts") is Dictionary:
		for k in d["counts"]:
			if (d["counts"][k] is float or d["counts"][k] is int) and _counts.size() < 40:
				_counts[String(k)] = maxf(0.0, float(d["counts"][k]))
	if d.get("played") is float or d.get("played") is int:
		_played = maxf(0.0, float(d["played"]))
	if d.get("grown") is float or d.get("grown") is int:
		_grown = maxi(0, int(d["grown"]))
	if d.get("new") is Dictionary:
		for k in d["new"]:
			if d["new"][k] is float or d["new"][k] is int:
				_shy[String(k)] = clampi(int(d["new"][k]), 0, 9)
	_sort_out()


func snapshot() -> Dictionary:
	return {
		"has": _has.duplicate(), "says": sentences(), "now": now(), "step": _run.doing() if _run != null else "",
		"shown": _shown.duplicate(), "hours": snappedf(hours_together(), 0.1), "grown": _grown,
		"gap": _gap, "thing_gap": _thing_gap, "event": _event,
	}
