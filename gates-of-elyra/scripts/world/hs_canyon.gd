class_name HsCanyon
extends RefCounted
## HOLLOWSONG's small pure rules for living in the canyon (docs/worlds/hollowsong.md). No nodes, no clock of their own:
## everything is handed in, so the world's director (mechanics/worlds/hollowsong.gd) stays presentation and these are
## tested headless (tests/test_hs_canyon.gd).
##
##   * the LONG ECHO: about one UTC day in `every`, never announced, everything comes back twice (DayClock.occasional);
##   * WHAT THE CANYON KEPT answering a call: a sound made within `hear` of today's spot gets a small bright answer from
##     the ground there, late (there and back at the sound's speed, plus a beat), fainter the further off;
##   * the ANSWERING WALL: how many different voices hummed at its ledges within a few seconds (two or more: as one);
##   * the WIND-HARPS all singing at once (the canyon's chord), from the kit's lamp state;
##   * the VOICES the canyon gives back while you lie on the sunset slabs: what you heard this visit, oldest first,
##     then the old voices it has always kept;
##   * SWIFTS: where each bird of a flock is at a moment of the shared clock (the same on every screen);
##   * which way something is, in words ("north-east").

const LATE := 0.6          # s: what the canyon kept answers a beat after a wall would


## Whether today is a Long Echo day. `rule`: { every, salt }.
static func long_echo(day: int, rule: Dictionary) -> bool:
	var every := int(rule.get("every", 0))
	if every <= 1:
		return false
	return DayClock.occasional(day, every, 1, int(rule.get("salt", 0))) >= 0


## A call made at `source` near today's kept spot: { delay (s), strength (0..1) }, or {} when it's out of hearing.
static func kept_answer(source: Vector2, spot: Vector2, hear: float, speed: float) -> Dictionary:
	var d := source.distance_to(spot)
	if hear <= 0.0 or d > hear:
		return {}
	return { "delay": 2.0 * d / maxf(1.0, speed) + LATE, "strength": clampf(1.0 - 0.6 * d / hear, 0.0, 1.0) }


## Whether every one of `ids` is singing at `now` (`until`: id -> ms it falls quiet).
static func all_singing(until: Dictionary, ids: Array, now: int) -> bool:
	if ids.is_empty():
		return false
	for id in ids:
		if int(until.get(id, 0)) <= now:
			return false
	return true


## THE ANSWERING WALL: hums heard at its ledges (`hums` of { by, t }), the newest last. Drops the ones older than
## `window` s before `now`, then returns how many DIFFERENT voices are still in it: two or more and the wall gives them
## back together, as one.
static func together(hums: Array, now: float, window: float) -> int:
	while not hums.is_empty() and now - float((hums[0] as Dictionary).get("t", 0.0)) > window:
		hums.pop_front()
	var by := {}
	for h in hums:
		by[String((h as Dictionary).get("by", ""))] = true
	return by.size()


## Remember a voice the canyon heard (`log` of { pos, kind }), keeping the newest `keep`. Returns the log.
static func remember(log: Array, pos: Vector2, kind: String, keep: int) -> Array:
	log.append({ "pos": pos, "kind": kind })
	while log.size() > maxi(1, keep):
		log.pop_front()
	return log


## The `n`th voice the canyon gives back (0 first): this visit's, oldest first, then the old voices in turn, round and
## round. { pos, kind, old }, or {} when there's nothing at all.
static func recall(log: Array, old: Array, n: int) -> Dictionary:
	var total := log.size() + old.size()
	if total == 0 or n < 0:
		return {}
	var i := n % total
	if i < log.size():
		var v: Dictionary = log[i]
		return { "pos": v["pos"], "kind": String(v.get("kind", "")), "old": false }
	return { "pos": old[i - log.size()], "kind": "old", "old": true }


## Where swift `i` of a flock is at `t` s on the shared clock. `flock`: { center, radius [rx, ry], count, period }.
## Each bird loops a figure of eight round the centre, spaced through the loop, wobbling a little on its own.
static func swift_at(flock: Dictionary, i: int, t: float) -> Vector2:
	var c: Vector2 = WorldData.to_vec2(flock.get("center", [0, 0]))
	var r: Array = flock.get("radius", [150, 60])
	var n := maxi(1, int(flock.get("count", 5)))
	var period := maxf(1.0, float(flock.get("period", 20.0)))
	var ph := fposmod(t / period, 1.0) * TAU + float(i) * TAU / float(n) * 0.31
	var wob := sin(t * (1.3 + 0.17 * float(i)) + float(i) * 2.1) * 0.12
	return c + Vector2(float(r[0]) * sin(ph + wob), float(r[1]) * sin(2.0 * ph) * 0.8)


## Which way `to` lies from `from`, in words.
static func compass(from: Vector2, to: Vector2) -> String:
	var d := to - from
	if d.length() < 1.0:
		return ""
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var k := int(round(d.angle() / (TAU / 8.0)))
	return names[posmod(k, 8)]
