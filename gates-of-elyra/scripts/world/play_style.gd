class_name PlayStyle
extends RefCounted
## HOW YOU PLAY, OVER THE LONG RUN (L-13, docs/companion-design.md, "Its own animal"): what the companion's own animal
## leans toward. Pure: plain facts in, "which animal, and by how much" out.
##
## It is about your style and never your mood, so every number is an average over many hours of play (`half_life`): an
## afternoon of doing something else hardly moves it, and a game left open counts for nothing. How you seem just now is
## PlayerModel's business, not this one's.
##
## Five ways people play, each set against what's usual, so that it's how you DIFFER that counts (measured any other way,
## nearly everyone comes out the same animal):
##   settle   the share of your time stood still or sat down
##   potter   the share spent going over the same ground
##   roam     the share spent on new ground
##   look     things you look into, an hour
##   pack     company, an hour: pets, calls, "Go look", going along when it asks; and time spent near other people
##
## Each animal goes with one of them (`animals`). How well an animal fits is how far you stand out that way, surer the
## more hours it has to go on, plus a little for the one it was born as and for a shape you keep asking for. It becomes
## another only once that one has fitted clearly better (`margin`) for hours on end (`hold_for`), and only while you still
## play that way (`_late`, the last few evenings), so one odd day never tips it. Never in its first few hours, and never
## twice in quick succession.

const PARTS := ["settle", "potter", "roam", "look", "pack"]
const HOUR := 3600.0

var _cfg: Dictionary = {}
var _long: Dictionary = {}       # part -> hours (settle, potter, roam) or times (look, pack), and "hours" they're out of; old ones faded
var _late: Dictionary = {}       # the same, fading much sooner: how you've played lately
var _total := 0.0                # all the hours, never faded
var _since := 0.0                # hours since it last became another animal
var _ahead := 0.0                # hours for which another has fitted it clearly better
var _toward := ""                # which one that is
var _unasked := 0.0              # hours counted since becomes() was last asked
var _asked: Dictionary = {}      # species -> times you asked for that shape, old ones faded

# This visit, and the ten minutes being counted: not saved.
var _bucket: Dictionary = {}
var _bucket_t := 0.0
var _clock := 0.0
var _idle := 0.0
var _busy := false
var _cell := Vector2i(1 << 30, 0)
var _seen_cells: Dictionary = {} # cell -> when you were last in it
var _new_left := 0.0
var _looked: Dictionary = {}     # thing -> when you last looked into it
var _asked_at: Dictionary = {}


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


func enabled() -> bool:
	return bool(_cfg.get("enabled", false))


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _part(table: String, key: String, fallback: float) -> float:
	var d: Variant = _cfg.get(table, {})
	return float((d as Dictionary).get(key, fallback)) if d is Dictionary else fallback


# ---- Counting -----------------------------------------------------------------------------------

## You have come into a world: all of it is new ground.
func arrive() -> void:
	_seen_cells = {}
	_looked = {}
	_cell = Vector2i(1 << 30, 0)
	_new_left = 0.0
	_idle = 0.0


## A couple of times a second. facts: { pos, speed (px/s), busy (sat down, or fishing), company (someone is near) }.
func count(dt: float, facts: Dictionary) -> void:
	if not enabled() or dt <= 0.0:
		return
	_clock += dt
	var moving := float(facts["speed"]) > _n("still_speed", 12.0)
	var busy := bool(facts.get("busy", false))
	if moving or busy != _busy:
		_idle = 0.0
	_busy = busy
	_idle += dt
	var at: Vector2 = facts["pos"]
	var cell := Vector2i((at / _n("cell", 320.0)).floor())
	if cell != _cell:
		_cell = cell
		if _clock - float(_seen_cells.get(cell, -INF)) > _n("new_after", 900.0):
			_new_left = _n("new_for", 8.0)
	_seen_cells[cell] = _clock
	if _idle > _n("idle_most", 180.0):
		return   # nobody is playing just now
	var h := dt / HOUR
	if not moving:
		_add("settle", h)
	elif _new_left > 0.0:
		_new_left -= dt
		_add("roam", h)
	else:
		_add("potter", h)
	if bool(facts.get("company", false)):
		_add("pack", _part("pack", "company_hour", 20.0) * h)
	_bucket_t += h
	if _bucket_t >= 1.0 / 6.0:
		_fold()


## You looked into something (the same thing again within a few minutes counts once).
func looked(id: String) -> void:
	if not enabled():
		return
	_idle = 0.0
	if _clock - float(_looked.get(id, -INF)) > _n("look_again", 300.0):
		_add("look", 1.0)
	_looked[id] = _clock


## You did something with your companion: "pet", "come" (a Call), "seek" (Go look), or "came" (you went along with it).
## Tapping away at the same one counts once.
func together(what: String) -> void:
	if not enabled():
		return
	_idle = 0.0
	if _clock - float(_looked.get("+" + what, -INF)) > _n("together_again", 20.0):
		_add("pack", _part("pack", what, 0.0))
		_looked["+" + what] = _clock


## You asked it for a shape. Asking again and again for the same one is asking it to be that.
func asked(species: String) -> void:
	if not enabled() or _clock - float(_asked_at.get(species, -INF)) < _n("ask_again", 600.0):
		return
	_asked_at[species] = _clock
	_asked[species] = float(_asked.get(species, 0.0)) + 1.0


func _add(part: String, amount: float) -> void:
	_bucket[part] = float(_bucket.get(part, 0.0)) + amount


# Ten minutes of play join the long average, and what was there fades by as much. However many things you look into or
# pets you give in them, they count for a few times the usual at most, so that a frenzy isn't remembered for weeks.
func _fold() -> void:
	_bucket["hours"] = _bucket_t
	for p in ["look", "pack"]:
		_bucket[p] = minf(float(_bucket.get(p, 0.0)), _n("frenzy", 5.0) * _part("usual", p, 1.0) * _bucket_t)
	var keep := pow(0.5, _bucket_t / maxf(_n("half_life", 20.0), 0.01))
	var keep_late := pow(0.5, _bucket_t / maxf(_n("late_half_life", 3.0), 0.01))
	for p in PARTS + ["hours"]:
		_long[p] = float(_long.get(p, 0.0)) * keep + float(_bucket.get(p, 0.0))
		_late[p] = float(_late.get(p, 0.0)) * keep_late + float(_bucket.get(p, 0.0))
	for sp in _asked:
		_asked[sp] = float(_asked[sp]) * keep
	_total += _bucket_t
	_since += _bucket_t
	_unasked += _bucket_t
	_bucket = {}
	_bucket_t = 0.0


## What can be told of how you've played from what an older companion remembers, for one that never kept count: seconds
## of play and how far you walked in them, things looked into, pets, and how many worlds it has seen with you (the only
## hint there is of new ground from old). A game left open isn't play: at most `recall_still` times as long as you walked.
func recall(seconds: float, distance: float, looks: float, pets: float, worlds: int) -> void:
	if not enabled() or _total > 0.0 or seconds <= 0.0:
		return
	var walked := distance / _n("walk_speed", 118.0) / HOUR
	var spent := minf(seconds / HOUR, walked * _n("recall_still", 8.0))
	if spent <= 0.0:
		return
	walked = minf(walked, spent)
	var usual_new := _part("usual", "roam", 0.1) / maxf(_part("usual", "roam", 0.1) + _part("usual", "potter", 0.13), 0.01)
	var new_share := clampf(usual_new * lerpf(0.6, 1.4, clampf(worlds / maxf(_n("recall_worlds", 12.0), 1.0), 0.0, 1.0)), 0.0, 1.0)
	var weight := minf(spent, _n("recall_most", 10.0)) / spent
	_long = {
		"hours": spent * weight,
		"settle": (spent - walked) * weight,
		"roam": walked * new_share * weight,
		"potter": walked * (1.0 - new_share) * weight,
		"look": looks * weight,
		"pack": pets * _part("pack", "pet", 1.0) * weight,
	}
	_total = spent


# ---- What it comes to ---------------------------------------------------------------------------

## The hours it has to go on, in all.
func hours() -> float:
	return _total + _bucket_t


## Whether it has seen enough of how you play to go by it at all.
func knows_you() -> bool:
	return enabled() and hours() >= _n("first_after", 8.0)


## One of the five as it is: a share of your time (settle, potter, roam), or times an hour (look, pack). `lately`: over
## the last few evenings, not the long run.
func measure(part: String, lately := false) -> float:
	var of := _late if lately else _long
	var h := float(of.get("hours", 0.0))
	return float(of.get(part, 0.0)) / h if h > 0.0 else 0.0


## How far you stand out in one of the five: 0 is usual, 1 is more than most people, -1 less. Nearer 0 while there's
## little to go on.
func stands_out(part: String, lately := false) -> float:
	var h := float((_late if lately else _long).get("hours", 0.0))
	if h <= 0.0:
		return 0.0
	var usual := _part("usual", part, 0.5)
	var spread := maxf(_part("spread", part, 1.0), 0.01)
	var z := 0.0
	if part == "look" or part == "pack":
		# Times an hour differ by how many TIMES more, not by how many more.
		var some := maxf(usual * 0.25, 0.01)
		z = log((measure(part, lately) + some) / (usual + some)) / spread
	else:
		z = (measure(part, lately) - usual) / spread
	return clampf(z, -3.0, 3.0) * h / (h + _n("slow_start", 3.0))


## How well each of these animals fits how you play: { species: fit }. `born`: the one it was born as.
func fits(born: String, animals: Array, lately := false) -> Dictionary:
	var out := {}
	var table: Variant = _cfg.get("animals", {})
	for sp in animals:
		var fit := _n("born_pull", 0.25) if sp == born else 0.0
		var goes_with: Variant = (table as Dictionary).get(sp, {}) if table is Dictionary else {}
		if goes_with is Dictionary:
			for part in goes_with:
				fit += float(goes_with[part]) * stands_out(String(part), lately)
		out[sp] = fit + minf(_n("asked_pull", 0.1) * float(_asked.get(sp, 0.0)), _n("asked_most", 0.8))
	return out


## The animal that fits best: { species, by (how much better than `now`), why (the way you play that it goes with, "born"
## or "asked") }. {} when there are none to choose from.
func best(born: String, now: String, animals: Array) -> Dictionary:
	var f := fits(born, animals)
	var top := ""
	for sp in f:
		if top == "" or float(f[sp]) > float(f[top]):
			top = sp
	if top == "":
		return {}
	return { "species": top, "by": float(f[top]) - float(f.get(now, -3.0)), "why": why(top, born) }


## What it is about how you play that this animal goes with, for the words: one of the five, "asked", or "born".
func why(species: String, born: String) -> String:
	var most := _n("born_pull", 0.25) if species == born else 0.0
	var out := "born"
	var goes_with: Dictionary = (_cfg.get("animals", {}) as Dictionary).get(species, {})
	for part in goes_with:
		var s := float(goes_with[part]) * stands_out(String(part))
		if s > most:
			most = s
			out = String(part)
	if minf(_n("asked_pull", 0.1) * float(_asked.get(species, 0.0)), _n("asked_most", 0.8)) > most:
		out = "asked"
	return out


## Asked now and then: the animal it has become, or "" to stay as it is. `changed`: whether it has ever become another.
func becomes(born: String, now: String, animals: Array, changed: bool) -> String:
	if not enabled() or now == "":
		return ""
	var b := best(born, now, animals)
	if b.is_empty():
		return ""
	var h := _unasked
	_unasked = 0.0
	var ahead := String(b["species"]) != now and float(b["by"]) >= _n("margin", 0.6)
	if ahead:
		var late := fits(born, animals, true)
		ahead = float(late[b["species"]]) > float(late.get(now, -3.0))
	if ahead:
		_ahead += h
		_toward = String(b["species"])
	else:
		_ahead = maxf(0.0, _ahead - 2.0 * h)
		return ""
	if _ahead < _n("hold_for", 5.0) or not knows_you() or (changed and _since < _n("again_after", 12.0)):
		return ""
	return String(b["species"])


## The animal it is on its way to being, if it is on its way to any ("" when not).
func leaning() -> String:
	return _toward if enabled() and _ahead >= _n("lean_after", 1.0) else ""


## It has become another animal: it is that for a good while now.
func became() -> void:
	_since = 0.0
	_ahead = 0.0
	_toward = ""


# ---- Saving, and showing ------------------------------------------------------------------------

func save() -> Dictionary:
	_bucket["hours"] = _bucket_t
	var both: Array = [{}, {}]
	for p in PARTS + ["hours"]:
		both[0][p] = snappedf(float(_long.get(p, 0.0)) + float(_bucket.get(p, 0.0)), 0.0001)
		both[1][p] = snappedf(float(_late.get(p, 0.0)) + float(_bucket.get(p, 0.0)), 0.0001)
	var asked_for := {}
	for sp in _asked:
		if float(_asked[sp]) >= 0.05:
			asked_for[sp] = snappedf(float(_asked[sp]), 0.01)
	return {
		"long": both[0], "late": both[1], "total": snappedf(_total + _bucket_t, 0.0001),
		"since": snappedf(_since + _bucket_t, 0.0001), "ahead": snappedf(_ahead, 0.0001), "unasked": snappedf(_unasked + _bucket_t, 0.0001),
		"toward": _toward, "asked": asked_for,
	}


func load(data: Variant) -> void:
	_long = {}
	_late = {}
	_asked = {}
	_total = 0.0
	_since = 0.0
	_ahead = 0.0
	_unasked = 0.0
	_toward = ""
	_bucket = {}
	_bucket_t = 0.0
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	_total = _number(d, "total")
	_since = _number(d, "since")
	_ahead = _number(d, "ahead")
	_unasked = _number(d, "unasked")
	_toward = String(d["toward"]) if d.get("toward") is String else ""
	for p in PARTS + ["hours"]:
		if d.get("long") is Dictionary:
			_long[p] = _number(d["long"], p)
		if d.get("late") is Dictionary:
			_late[p] = _number(d["late"], p)
	if d.get("asked") is Dictionary:
		for sp in d["asked"]:
			if _asked.size() < 24:
				_asked[String(sp)] = _number(d["asked"], sp)


static func _number(d: Dictionary, key: Variant) -> float:
	var v: Variant = d.get(key)
	return maxf(0.0, float(v)) if v is float or v is int else 0.0


func snapshot(born: String, now: String, animals: Array) -> Dictionary:
	var m := {}
	for p in PARTS:
		m[p] = [measure(p), stands_out(p)]
	return { "hours": hours(), "parts": m, "best": best(born, now, animals), "margin": _n("margin", 0.6),
		"ahead": _ahead, "hold_for": _n("hold_for", 5.0), "since": _since }
