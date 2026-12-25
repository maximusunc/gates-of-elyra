class_name PlayRules
extends RefCounted
## THE THINGS TO PLAY WITH TOGETHER (docs/shops-kit.md): the pure rules under the instruments, the ball, the bubbles, the
## sky lantern, the picnic blanket and the friend compass. No nodes. Numbers that are an item's own come from its `attrs`.

## Every instrument is in Ab major pentatonic (Ab Bb C Eb F), Dozewood's chimes' key, so anything played together is right.
const SCALE := [8, 10, 0, 3, 5]
## A friend's note is heard this long after it was played: enough for the network, so a phrase keeps its rhythm.
const LEAD_MS := 260
## A companion doing any of these is under an order (or something of its own that play mustn't cut short).
const ORDERS := ["come", "pet", "seek", "visit", "guide", "settle", "lead"]
## How long a lantern climbs, how high it gets (world px) and how small it looks by the end.
const LANTERN_RISE := 150.0
const LANTERN_FAR := 0.5


static func in_key(midi: int) -> bool:
	return SCALE.has(posmod(midi, 12))


## How long to wait before sounding a note that was played at `sent_ms` (both on the server's clock).
static func note_wait_ms(sent_ms: int, now_ms: int) -> int:
	return clampi(sent_ms + LEAD_MS - now_ms, 0, LEAD_MS * 2)


static func is_free(behavior: String, pending: String) -> bool:
	return pending == "" and not ORDERS.has(behavior)


## Where a ball comes down: where you tapped, if that's in reach, else that way as far as you can throw; with no tap,
## the way you're facing.
static func landing(from: Vector2, facing: Vector2, tap: Variant, throw: float, reach: float) -> Vector2:
	if tap is Vector2:
		var d: Vector2 = tap - from
		return tap if d.length() <= reach else from + d.normalized() * reach
	var f := facing.normalized() if facing.length() > 0.01 else Vector2(0, 1)
	return from + f * throw


## A thrown ball's height (px) `u` of the way (0..1) through its flight, then a small bounce and a smaller one.
static func ball_height(u: float) -> float:
	if u < 1.0:
		return 34.0 * sin(PI * clampf(u, 0.0, 1.0))
	if u < 1.3:
		return 9.0 * sin(PI * (u - 1.0) / 0.3)
	if u < 1.45:
		return 3.0 * sin(PI * (u - 1.3) / 0.15)
	return 0.0


## A lantern `t` seconds after it was let go (of `seen` seconds): { drift (over the ground), height, size, alpha }. `seed_v`
## gives each its own sway, so several at once don't move as one.
static func lantern(t: float, seen: float, seed_v: int) -> Dictionary:
	var u := clampf(t / maxf(seen, 1.0), 0.0, 1.0)
	var s := float(posmod(seed_v, 628)) / 100.0
	var wind := Vector2(52.0, -14.0).rotated(sin(s) * 0.5)
	return {
		"drift": wind * u + Vector2(sin(t * 0.5 + s) * 6.0 * minf(t / 4.0, 1.0), 0.0),
		# slow off the hand, then steady
		"height": LANTERN_RISE * (u * 0.8 + u * u * (1.0 - u) * 0.8),
		"size": lerpf(1.0, LANTERN_FAR, u),
		"alpha": clampf((1.0 - u) / 0.15, 0.0, 1.0),
	}


## Bubble `i` of puff `seed_v`: { at (from the pipe), r, life }. `t` is seconds since it left.
static func bubble(seed_v: int, i: int, t: float, dir: Vector2) -> Dictionary:
	var h := hash("%d:%d" % [seed_v, i])
	var a := float(h % 1000) / 1000.0
	var b := float((h / 1000) % 1000) / 1000.0
	var life := 3.5 + 3.0 * a
	var wind := Vector2(13.0 + 8.0 * b, -5.0 - 6.0 * a)
	var out := dir.normalized() * 34.0 * (1.0 - exp(-t * 2.0)) * (0.5 + b)
	var wob := Vector2(sin(t * 1.7 + a * 6.0) * 4.0, sin(t * 2.3 + b * 6.0) * 3.0)
	return { "at": out + wind * t + wob * minf(t, 1.0), "r": 2.4 + 2.6 * b, "life": life }


## The four places round a blanket of `size` at `at`: two along each long side, facing in.
static func blanket_seats(at: Vector2, size: Vector2) -> Array:
	var out: Array = []
	for i in 4:
		var side := -1.0 if i < 2 else 1.0
		var across := -1.0 if i % 2 == 0 else 1.0
		var p := at + Vector2(across * size.x * 0.25, side * size.y * 0.25)
		out.append({ "at": p, "face": Vector2(-across, 0), "off": at + Vector2(across * size.x * 0.25, side * (size.y * 0.5 + 14.0)) })
	return out


## Whether two blankets of `size` would lie on one another.
static func blankets_overlap(a: Vector2, b: Vector2, size: Vector2) -> bool:
	return absf(a.x - b.x) < size.x and absf(a.y - b.y) < size.y


## The friend the compass points at: `picked` while they're here, else the nearest of `here` ([{ id, pos }]); "" for none.
static func compass_friend(here: Array, me: Vector2, picked: String) -> String:
	var best := ""
	var best_d := INF
	for f in here:
		if String(f["id"]) == picked:
			return picked
		var d := me.distance_squared_to(f["pos"])
		if d < best_d:
			best_d = d
			best = String(f["id"])
	return best


## The friend after `current` when they're taken nearest first (tap to change).
static func compass_next(here: Array, me: Vector2, current: String) -> String:
	if here.is_empty():
		return ""
	var sorted := here.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return me.distance_squared_to(a["pos"]) < me.distance_squared_to(b["pos"]))
	var k := -1
	for i in sorted.size():
		if String(sorted[i]["id"]) == current:
			k = i
	return String(sorted[(k + 1) % sorted.size()]["id"])


## The needle's angle (0 up, clockwise) toward `to`.
static func needle(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return 0.0 if d.length() < 0.01 else atan2(d.x, -d.y)
