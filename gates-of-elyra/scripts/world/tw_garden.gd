class_name TwGarden
extends RefCounted
## THIMBLEWICK's pure rules for living in the garden (docs/worlds/thimblewick.md). The garden belongs to a house you
## never see, and its everyday things keep arriving; everything here is a pure function of the day, the shared clock or
## a stir's age, so every screen agrees with nothing sent. No nodes: the world director (mechanics/worlds/thimblewick.gd)
## feeds it numbers and draws the answers.
##
##   * OVER THE FENCE: which of the ordinary gaps something from the house came over today, and what it is
##     (`lost_today`). The server's twin is Server.Worlds.Thimblewick.lost_today/2, held to the same vectors.
##   * THE TEASPOON AND THE LEAVES: how far the tea has gone round and how settled the leaves are `since` seconds after
##     the last stir (`tea_state`), where each leaf lies (`leaf_positions`), and the words for a way (`compass`).
##   * THE WATERING: which bed the gardener is watering at a moment, and how far along (`shower_at`); whether a spot is
##     under a clover leaf (`sheltered`); where each great drop is (`drop_at`).
##   * WISHES: where each seed of a blown dandelion clock has drifted to (`seed_at`).
##   * THE HOUSE: which of its far-off everyday sounds (if any) is heard in a slot of the shared clock (`house_at`).
##   * THE PICNIC: what the leaves in the picnickers' cups make together today (`picnic_reading`), and where each ant
##     carrying crumbs off the handkerchief is (`ant_at`).


# ---------------------------------------------------------------------------------------------- over the fence
## Today's lost thing for a `lost` block ({ gaps, things, salt_gap, salt_thing }): { gap (its id), gap_index, thing
## (index), key }, or {} when the block is empty. Each gap comes up once in a cycle of its count, each thing once in a
## cycle of theirs (DayClock.shuffle), so the pairing wanders.
static func lost_today(day: int, cfg: Dictionary) -> Dictionary:
	var gaps: Array = cfg.get("gaps", [])
	var things: Array = cfg.get("things", [])
	if gaps.is_empty() or things.is_empty():
		return {}
	var g: int = DayClock.shuffle(day, gaps.size(), 1, int(cfg.get("salt_gap", 0)))[0]
	var t: int = DayClock.shuffle(day, things.size(), 1, int(cfg.get("salt_thing", 0)))[0]
	return { "gap": String(gaps[g]), "gap_index": g, "thing": t, "key": String((things[t] as Dictionary).get("key", "")) }


# ------------------------------------------------------------------------------------------- the teaspoon and the leaves
## The tea `since` seconds after the last stir (negative: not stirred lately): { angle (radians the tea has gone round),
## settle (0 loose .. 1 the leaves lie in the picture) }. The tea spins fast and slows (`spin` rad/s easing out over
## `spin_seconds`); the leaves settle between `settle_from` and `settle_to`, hold, and loosen over the last `loosen`
## seconds before `warm_seconds` (when the stir has worn off for everyone).
static func tea_state(since: float, cfg: Dictionary) -> Dictionary:
	var warm := float(cfg.get("warm_seconds", 150.0))
	if since < 0.0 or since >= warm:
		return { "angle": 0.0, "settle": 0.0 }
	var s := maxf(0.1, float(cfg.get("spin_seconds", 9.0)))
	var angle := float(cfg.get("spin", 2.6)) * s * (1.0 - exp(-since / s))
	var a := float(cfg.get("settle_from", 11.0))
	var b := float(cfg.get("settle_to", 26.0))
	var loosen := float(cfg.get("loosen", 30.0))
	var settle := smoothstep(a, maxf(a + 0.01, b), since) * (1.0 - smoothstep(warm - loosen, warm, since))
	return { "angle": angle, "settle": settle }


## Where `n` leaves rest when they're loose: a scatter over the unit disc, the same every time.
static func leaf_homes(n: int) -> Array:
	var out: Array = []
	for i in n:
		var r := sqrt(_unit(i, 11)) * 0.9 + 0.05
		var a := _unit(i, 23) * TAU
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


## Where today's picture sits in the cup: nudged from the middle toward today's gap.
static func picture_center(center: Vector2, toward: Vector2, offset: float) -> Vector2:
	var d := toward - center
	return center + (d.normalized() * offset if d.length() > 0.5 else Vector2.ZERO)


## Every leaf's place: loose (its home, carried round by the tea, `idle` seconds of slow drift) blended toward the
## picture by `settle`. The first picture.size() leaves make the picture (each a grid cell of `cell` px from `pic`);
## the rest drift to the cup's edge as it settles. `radius` is the tea's.
static func leaf_positions(homes: Array, picture: Array, idle: float, angle: float, settle: float, center: Vector2,
		radius: float, pic: Vector2, cell: float) -> Array:
	var out: Array = []
	var e := settle * settle * (3.0 - 2.0 * settle)
	for i in homes.size():
		var h: Vector2 = homes[i]
		var wob := sin(idle * 0.11 + float(i) * 1.7) * 0.18
		var loose := center + h.rotated(angle + wob) * radius
		var target: Vector2
		if i < picture.size():
			var p: Array = picture[i]
			target = pic + Vector2(float(p[0]), float(p[1])) * cell
		else:
			target = center + h.normalized().rotated(angle + wob) * radius * 0.96
		out.append(loose.lerp(target, e))
	return out


## The way from `from` to `to` in plain words ("north", "north-east", ...; y grows southward).
static func compass(from: Vector2, to: Vector2) -> String:
	var d := to - from
	if d.length() < 1.0:
		return "here"
	var a := fposmod(atan2(-d.y, d.x), TAU)   # 0 = east, counter-clockwise, north up
	var names := ["east", "north-east", "north", "north-west", "west", "south-west", "south", "south-east"]
	return names[int(round(a / (TAU / 8.0))) % 8]


# -------------------------------------------------------------------------------------------------- the watering
## The watering at `unix_ms` for a `shower` block ({ period_s, start_s, shadow_s, rain_s, drip_s, salt, beds }):
## { phase: "dry" | "shadow" | "rain" | "drip", bed (index into beds, -1 if none), t (seconds into the phase), cycle,
## next_s (seconds until the next shadow begins) }. One bed a cycle, picked from the cycle number, so everyone sees the
## same rain at the same moment.
static func shower_at(unix_ms: int, cfg: Dictionary) -> Dictionary:
	var beds: Array = cfg.get("beds", [])
	var period := maxi(60, int(cfg.get("period_s", 600))) * 1000
	var cycle := floori(float(unix_ms) / float(period)) if unix_ms < 0 else unix_ms / period
	var u := float(unix_ms - cycle * period) / 1000.0
	var shadow := float(cfg.get("shadow_s", 7.0))
	var rain := float(cfg.get("rain_s", 40.0))
	var drip := float(cfg.get("drip_s", 30.0))
	var start := float(cfg.get("start_s", 150.0))
	var bed: int = DayClock.shuffle(cycle, beds.size(), 1, int(cfg.get("salt", 0)))[0] if not beds.is_empty() else -1
	var out := { "phase": "dry", "bed": bed, "t": 0.0, "cycle": cycle, "next_s": 0.0 }
	var s0 := start - shadow
	if u < s0:
		out["t"] = u
		out["next_s"] = s0 - u
	elif u < start:
		out["phase"] = "shadow"
		out["t"] = u - s0
	elif u < start + rain:
		out["phase"] = "rain"
		out["t"] = u - start
	elif u < start + rain + drip:
		out["phase"] = "drip"
		out["t"] = u - start - rain
	else:
		out["t"] = u - start - rain - drip
		out["next_s"] = float(period) / 1000.0 - u + s0
	if beds.is_empty():
		out["phase"] = "dry"
	return out


## Whether `pos` lies inside a bed's `rect` ([x, y, w, h]).
static func in_bed(pos: Vector2, rect: Array) -> bool:
	return rect.size() >= 4 and pos.x >= float(rect[0]) and pos.y >= float(rect[1]) \
		and pos.x < float(rect[0]) + float(rect[2]) and pos.y < float(rect[1]) + float(rect[3])


## Whether `pos` stands under a clover leaf: within `r` of one of `spots` (each clover's foot).
static func sheltered(pos: Vector2, spots: Array, r: float) -> bool:
	var r2 := r * r
	for s in spots:
		if pos.distance_squared_to(s) <= r2:
			return true
	return false


## Great drop `i` of a watering at `t` seconds into the rain over `rect`: { pos (where it lands), h (0..1 still to
## fall), splash (0..1 after it lands) }. Each drop falls for `fall` seconds, then splashes, then falls again
## somewhere else.
static func drop_at(i: int, t: float, rect: Array, fall: float) -> Dictionary:
	var life := fall * 1.5
	var tt := t + _unit(i, 5) * life
	var round_i := int(floor(tt / life))
	var u := fmod(tt, life) / life
	var x := float(rect[0]) + _unit(i * 131 + round_i, 7) * float(rect[2])
	var y := float(rect[1]) + _unit(i * 131 + round_i, 13) * float(rect[3])
	var fall_u := u * 1.5
	return { "pos": Vector2(x, y), "h": clampf(1.0 - fall_u, 0.0, 1.0), "splash": clampf((fall_u - 1.0) * 2.0, 0.0, 1.0) }


# ------------------------------------------------------------------------------------------------------- wishes
## Seed `i` of a clock blown at `origin`, `t` seconds later, for a `wishes` block ({ wind, speed, drift_s }):
## { pos, lift (px above its shadow), alpha }. The seeds spread from the mouth, lift, and sail away downwind,
## swaying, fading toward the end.
static func seed_at(origin: Vector2, i: int, t: float, cfg: Dictionary) -> Dictionary:
	var wind := WorldData.to_vec2(cfg.get("wind", [1.0, -0.3])).normalized()
	var drift := float(cfg.get("drift_s", 16.0))
	var spread := (_unit(i, 3) - 0.5) * 1.3
	var speed := float(cfg.get("speed", 24.0)) * (0.6 + _unit(i, 9) * 0.8)
	var burst := minf(t, 1.0) * 14.0 * (0.5 + _unit(i, 17))
	var dir := wind.rotated(spread)
	var pos := origin + dir * (burst + speed * t) + Vector2(sin(t * 1.3 + float(i)) * 6.0, 0.0)
	var lift := 10.0 + minf(t, 3.0) * 12.0 * (0.6 + _unit(i, 21)) + sin(t * 0.9 + float(i) * 0.7) * 4.0
	var alpha := 1.0 - smoothstep(drift * 0.65, drift, t)
	return { "pos": pos, "lift": lift, "alpha": alpha }


# ------------------------------------------------------------------------------------------------- the house
## The house's everyday sounds (a door, the clock, crockery, somebody whistling) for a `house` block ({ period_s,
## chance, salt, kinds }): at most one in every `period_s` slot of the shared clock, so everyone in the garden hears the
## same door shut at the same moment with nothing sent. { slot, kind (0..kinds-1, or -1: a quiet slot), start_ms (when
## the sound begins, unix ms) }.
static func house_at(unix_ms: int, cfg: Dictionary) -> Dictionary:
	var period := maxi(10, int(cfg.get("period_s", 80))) * 1000
	var slot := floori(float(unix_ms) / float(period)) if unix_ms < 0 else unix_ms / period
	var kinds := int(cfg.get("kinds", 4))
	var salt := int(cfg.get("salt", 0))
	var kind := -1
	if kinds > 0 and _unit(slot, salt) < float(cfg.get("chance", 0.5)):
		kind = DayClock.mix(slot, salt + 1) % kinds
	var start := slot * period + int(_unit(slot, salt + 2) * float(period - mini(period / 2, 10000)))
	return { "slot": slot, "kind": kind, "start_ms": start }


# ------------------------------------------------------------------------------------------------- the picnic
## What the leaves at the bottom of the picnickers' cups make together, for the sorted-or-not `ids` of everyone sat at
## the picnic on UTC `day`: an index into `n` authored readings, or -1 when there's only one of you (tea leaves like
## company). The same on every screen, because it's only the day and who is sat there.
static func picnic_reading(day: int, ids: Array, n: int, salt := 0) -> int:
	if ids.size() < 2 or n <= 0:
		return -1
	var sorted := ids.duplicate()
	sorted.sort()
	var h := fnv(",".join(PackedStringArray(sorted)))
	return DayClock.mix(day ^ h, salt) % n


## FNV-1a over a string's UTF-8 bytes (31 bits, so it stays positive): the same on every screen.
static func fnv(text: String) -> int:
	var h := 0x811C9DC5
	for b in text.to_utf8_buffer():
		h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
	return h & 0x7FFFFFFF


## Ant `i` of a line of `n` going between `from` (a crumb) and `to` (the nest) at `t` seconds, at `speed` px/s:
## { pos, carrying (bringing a crumb home), dir }. Each ant walks out empty, picks up a crumb and walks home with it,
## evenly spaced along the line and wiggling a little side to side.
static func ant_at(i: int, t: float, n: int, from: Vector2, to: Vector2, speed: float) -> Dictionary:
	var length := maxf(1.0, from.distance_to(to))
	var lap := 2.0 * length / maxf(1.0, speed)
	var u := fposmod(t / lap + float(i) / float(maxi(1, n)), 1.0)
	var going_home := u >= 0.5
	var k := (u - 0.5) * 2.0 if going_home else u * 2.0
	var a := to if not going_home else from
	var b := from if not going_home else to
	var dir := (b - a) / length
	var side := Vector2(-dir.y, dir.x) * sin(t * 9.0 + float(i) * 2.3) * 1.2 + Vector2(-dir.y, dir.x) * (1.5 if going_home else -1.5)
	return { "pos": a.lerp(b, k) + side, "carrying": going_home, "dir": dir }


static func _unit(i: int, salt: int) -> float:
	return float(DayClock.mix(i, salt) % 100003) / 100003.0
