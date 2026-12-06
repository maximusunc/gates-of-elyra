class_name RbRiver
extends RefCounted
## THE RIVERBANK's small pure rules for LIVING BY THE RIVER (docs/worlds/riverbank.md): state in, state out, no nodes,
## so they are tested (tests/test_rb_river.gd) and, where the server must agree, held to the same vectors as their
## Elixir twin (Server.Worlds.Riverbank, server/test/riverbank_living_test.exs).
##
##   * THE CURRENT: every `period_s` the river brings something down from upstream (the east end) and carries it
##     west to the Wash below the landing. What it is, which line of water it rides and how fast are hashed from its
##     slot number (DayClock.mix), and where it is, is a pure function of the shared clock, so everyone sees the same
##     leaf, the same ducks, the same branch in the same place with nothing sent. The server uses the same rule to
##     judge a catch (floater, floater_pos, washed).
##   * THE WASH: what nobody caught comes ashore at the Wash and lies there `life_s`, then the river takes it back.
##     Consecutive things land on consecutive spots, so with `spots * period_s >= life_s` two never share one.
##   * STICK RACES at the Brook Bridge: a stick dropped off the bridge goes down the brook, catches on a stone now and
##     then, comes out at the mouth and joins the current (stick_at, exit_s). The server only stamps when and a seed.
##   * THE WARM STONE: the sun walks down the river, one sunning stone to the next (warm_stone), and the salamanders
##     that aren't hiding today come up to bask on whichever is warm, if nobody walks up on them (basking_out).


# ------------------------------------------------------------------------------------------------- the current
## The slot's floater for a `current` block: { slot, kind (index into kinds), key, t0 (launch, unix ms), lane (y),
## speed (px/s), travel_ms, t_arr (unix ms it reaches `to_x`), spot (its place at the Wash) }.
static func floater(slot: int, cfg: Dictionary) -> Dictionary:
	var salt := int(cfg.get("salt", 0))
	var kinds: Array = cfg.get("kinds", [])
	var weights := kind_weights(slot * period_ms(cfg), cfg)
	var total := 0
	for w in weights:
		total += int(w)
	var kind := -1
	if total > 0:
		var r := DayClock.mix(slot, salt) % total
		for i in weights.size():
			r -= int(weights[i])
			if r < 0:
				kind = i
				break
	var lanes: Array = cfg.get("lanes", [50, 140])
	var speeds: Array = cfg.get("speed", [10.0, 14.0])
	var lane := float(lanes[0]) + float(DayClock.mix(slot, salt + 1) % 1001) / 1000.0 * (float(lanes[1]) - float(lanes[0]))
	var speed := float(speeds[0]) + float(DayClock.mix(slot, salt + 2) % 1001) / 1000.0 * (float(speeds[1]) - float(speeds[0]))
	speed = maxf(speed, 0.5)
	var t0 := slot * period_ms(cfg)
	var travel := roundi((float(cfg.get("from_x", 2700)) - float(cfg.get("to_x", 60))) * 1000.0 / speed)
	var spots: Array = (cfg.get("wash", {}) as Dictionary).get("spots", [])
	return {
		"slot": slot, "kind": kind, "key": String((kinds[kind] as Dictionary).get("key", "")) if kind >= 0 else "",
		"t0": t0, "lane": lane, "speed": speed, "travel_ms": travel, "t_arr": t0 + travel,
		"spot": posmod(slot, spots.size()) if not spots.is_empty() else -1,
	}


## The weights of the kinds for something launched at `unix_ms`: each kind's own `weight`, except on a WINDFALL day
## (about one UTC day in `windfall.every`, never announced; DayClock.occasional), when `windfall.weights` overrides some.
static func kind_weights(unix_ms: int, cfg: Dictionary) -> Array:
	var kinds: Array = cfg.get("kinds", [])
	var over: Dictionary = {}
	if is_windfall(DayClock.day_of(unix_ms), cfg):
		over = (cfg.get("windfall", {}) as Dictionary).get("weights", {})
	var out: Array = []
	for k in kinds:
		var key := String((k as Dictionary).get("key", ""))
		out.append(maxi(0, int(over.get(key, (k as Dictionary).get("weight", 1)))))
	return out


## Whether UTC `day` is a windfall day: an orchard somewhere upstream has let go of its apples.
static func is_windfall(day: int, cfg: Dictionary) -> bool:
	var wf: Dictionary = cfg.get("windfall", {})
	if wf.is_empty():
		return false
	return DayClock.occasional(day, int(wf.get("every", 6)), 1, int(wf.get("salt", 0))) == 0


static func period_ms(cfg: Dictionary) -> int:
	return maxi(1, int(cfg.get("period_s", 40))) * 1000


## The longest a floater can be on the water (the slowest speed), ms.
static func max_travel_ms(cfg: Dictionary) -> int:
	var speeds: Array = cfg.get("speed", [10.0, 14.0])
	return roundi((float(cfg.get("from_x", 2700)) - float(cfg.get("to_x", 60))) * 1000.0 / maxf(float(speeds[0]), 0.5))


## Where a floater is at `unix_ms` (on the line it rides, no sway), or Vector2.INF while it isn't on the river.
static func floater_pos(f: Dictionary, unix_ms: int, cfg: Dictionary) -> Vector2:
	var t0 := int(f["t0"])
	if unix_ms < t0 or unix_ms >= int(f["t_arr"]):
		return Vector2.INF
	var x := float(cfg.get("from_x", 2700)) - float(f["speed"]) * float(unix_ms - t0) / 1000.0
	return Vector2(x, float(f["lane"]))


## Every slot whose floater is on the river at `unix_ms`, oldest first.
static func live_slots(unix_ms: int, cfg: Dictionary) -> Array:
	var p := period_ms(cfg)
	var out: Array = []
	for s in range(DayClock._floor_div(unix_ms - max_travel_ms(cfg), p), DayClock._floor_div(unix_ms, p) + 1):
		var f := floater(s, cfg)
		if unix_ms >= int(f["t0"]) and unix_ms < int(f["t_arr"]):
			out.append(s)
	return out


## Whether a kind can be caught (it has an `item`).
static func catchable(f: Dictionary, cfg: Dictionary) -> bool:
	var kinds: Array = cfg.get("kinds", [])
	var k := int(f.get("kind", -1))
	return k >= 0 and k < kinds.size() and String((kinds[k] as Dictionary).get("item", "")) != ""


## Whether slot `f`'s floater lies washed up at the Wash at `unix_ms` (it arrived, and the river hasn't taken it back).
static func washed(f: Dictionary, unix_ms: int, cfg: Dictionary) -> bool:
	var life := maxi(1, int((cfg.get("wash", {}) as Dictionary).get("life_s", 360))) * 1000
	return catchable(f, cfg) and int(f["spot"]) >= 0 and unix_ms >= int(f["t_arr"]) and unix_ms < int(f["t_arr"]) + life


## Every slot lying washed up at `unix_ms`, oldest first.
static func washed_slots(unix_ms: int, cfg: Dictionary) -> Array:
	var p := period_ms(cfg)
	var life := maxi(1, int((cfg.get("wash", {}) as Dictionary).get("life_s", 360))) * 1000
	var out: Array = []
	for s in range(DayClock._floor_div(unix_ms - max_travel_ms(cfg) - life, p), DayClock._floor_div(unix_ms, p) + 1):
		if washed(floater(s, cfg), unix_ms, cfg):
			out.append(s)
	return out


## A small sideways sway for drawing (never judged): a floater bobs a few px off its line as it turns in the current.
static func sway(f: Dictionary, unix_ms: int, amount: float) -> float:
	var ph := float(DayClock.mix(int(f["slot"]), 5) % 628) / 100.0
	return amount * sin(float(unix_ms - int(f["t0"])) / 1000.0 * 0.7 + ph)


# ------------------------------------------------------------------------------------------------ stick races
## A stick's run, from the server's `seed`, for a `brook` block: { speed (px/s), snags [{ d (px along), s (seconds) }] }.
## A stick catches on a stone up to twice on the way down, for a moment or for a while.
static func stick_run(seed: int, cfg: Dictionary) -> Dictionary:
	var base := float(cfg.get("speed", 20.0))
	var speed := base * (0.82 + 0.36 * float(DayClock.mix(seed, 11) % 1001) / 1000.0)
	var length := float(cfg.get("length", 100.0))
	var snags: Array = []
	var n := DayClock.mix(seed, 12) % 3
	for i in n:
		var d := length * (0.2 + 0.6 * float(DayClock.mix(seed, 13 + i) % 1001) / 1000.0)
		var s := 0.4 + 1.8 * float(DayClock.mix(seed, 17 + i) % 1001) / 1000.0
		snags.append({ "d": d, "s": s })
	snags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	return { "speed": speed, "snags": snags, "length": length }


## How far down the brook (px) a stick is `t` seconds after it was dropped (it waits out each snag).
static func stick_dist(run: Dictionary, t: float) -> float:
	var speed := float(run["speed"])
	var d := 0.0
	var left := maxf(t, 0.0)
	for sn in run["snags"]:
		var to := float(sn["d"])
		var need := (to - d) / speed
		if left <= need:
			return d + left * speed
		left -= need
		d = to
		if left <= float(sn["s"]):
			return d
		left -= float(sn["s"])
	return d + left * speed


## When (seconds after the drop) a stick comes out at the brook's mouth.
static func exit_s(run: Dictionary) -> float:
	var t := float(run["length"]) / float(run["speed"])
	for sn in run["snags"]:
		t += float(sn["s"])
	return t


## Of sticks [{ by, at (unix ms), seed }] dropped together (each within `window_s` of the one before), which comes out
## first: the index into `sticks`, or -1 for none. Ties go to the earlier drop.
static func race_winner(sticks: Array, cfg: Dictionary) -> int:
	var best := -1
	var best_t := INF
	for i in sticks.size():
		var s: Dictionary = sticks[i]
		var t := float(int(s["at"])) / 1000.0 + exit_s(stick_run(int(s["seed"]), cfg))
		if t < best_t:
			best_t = t
			best = i
	return best


## Split sticks [{ at, ... }] (in drop order) into races: a stick dropped within `window_s` of the previous one joins
## its race. Returns an array of arrays of indices.
static func races(sticks: Array, window_s: float) -> Array:
	var out: Array = []
	var cur: Array = []
	var last := -1
	for i in sticks.size():
		var at := int((sticks[i] as Dictionary)["at"])
		if not cur.is_empty() and float(at - last) / 1000.0 > window_s:
			out.append(cur)
			cur = []
		cur.append(i)
		last = at
	if not cur.is_empty():
		out.append(cur)
	return out


## The point `d` px along a polyline (clamped to its ends), and the polyline's length.
static func along(pts: Array, d: float) -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	var left := maxf(d, 0.0)
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var seg := a.distance_to(b)
		if left <= seg and seg > 0.0:
			return a.lerp(b, left / seg)
		left -= seg
	return pts[pts.size() - 1]


static func length(pts: Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()):
		n += (pts[i - 1] as Vector2).distance_to(pts[i])
	return n


# ------------------------------------------------------------------------------------------------- the warm stone
## Which of `n` sunning stones the sun is on at `unix_ms` (stones listed upstream first: the sun walks downstream with
## the water, one stone every `stone_s`).
static func warm_stone(unix_ms: int, cfg: Dictionary) -> int:
	var n := (cfg.get("stones", []) as Array).size()
	if n == 0:
		return -1
	var step := maxi(1, int(cfg.get("stone_s", 180))) * 1000
	return posmod(DayClock._floor_div(unix_ms + int(cfg.get("offset_s", 0)) * 1000, step), n)


## How many salamanders come up to bask on this turn of the sun (count [lo, hi]), the same on every screen.
static func basking_count(unix_ms: int, cfg: Dictionary) -> int:
	var step := maxi(1, int(cfg.get("stone_s", 180))) * 1000
	var turn := DayClock._floor_div(unix_ms + int(cfg.get("offset_s", 0)) * 1000, step)
	var c: Array = cfg.get("count", [2, 4])
	var lo := int(c[0])
	var hi := maxi(lo, int(c[1]))
	return lo + DayClock.mix(turn, int(cfg.get("salt", 7))) % (hi - lo + 1)


## How many of `count` basking salamanders are out, `since` seconds after the last time somebody walked up on the stone:
## none for `return_s`, then one more every `every_s`.
static func basking_out(since: float, count: int, cfg: Dictionary) -> int:
	var back := float(cfg.get("return_s", 10.0))
	if since < back:
		return 0
	var every := maxf(0.1, float(cfg.get("every_s", 2.5)))
	return mini(count, 1 + int(floor((since - back) / every)))
