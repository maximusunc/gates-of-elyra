class_name KeeperRounds
extends RefCounted
## WHEN A KEEPER STEPS OUT, and what they're doing (docs/bazaar-revamp-design.md, B-4): pure functions of the shared clock, so
## everyone sees the same and nothing is sent. The server's twin is `Server.KeeperRounds` (its rules and its spec block are
## written there); both are held to tests/world_fixtures/keeper_rounds_vectors.json. The server only asks whether a shop is shut; `scene`
## here is the rest: the sign going up, the walk, the stay, the walk back, the sign coming down.


## The trip shop `id`'s keeper is on at `ms`: { trip, elapsed_ms, total_ms, walk_ms, stay_ms }, or {} while they're in.
static func trip(rounds: Dictionary, id: String, ms: int) -> Dictionary:
	for t: Dictionary in rounds.get("terraces", []):
		var keepers: Array = t.get("keepers", [])
		for i in keepers.size():
			if String(keepers[i]["shop"]) != id:
				continue
			var slot := roundi(float(rounds.get("slot_s", 270.0)) * 1000.0)
			var slots := maxi(int(rounds.get("min_slots", 6)), keepers.size())
			var k := floori(float(ms) / float(slot))
			if posmod(k, slots) != i or _still(rounds, k * slot):
				return {}
			return _going(rounds, keepers[i], DayClock.mix(k, int(t.get("salt", 0))), ms - k * slot, slot)
	return {}


static func out(rounds: Dictionary, id: String, ms: int) -> bool:
	return not trip(rounds, id, ms).is_empty()


static func _going(rounds: Dictionary, keeper: Dictionary, h: int, into: int, slot: int) -> Dictionary:
	var trips: Array = keeper.get("trips", [])
	if trips.is_empty() or h % 4 == 0:
		return {}
	var which := (h >> 3) % trips.size()
	var t: Dictionary = trips[which]
	var walk := roundi(length_of(t["path"]) / maxf(float(rounds.get("speed", 46.0)), 1.0) * 1000.0)
	var sign_ms := roundi((float(rounds.get("sign_s", 3.6)) + float(rounds.get("unsign_s", 2.4))) * 1000.0)
	var between: Array = t.get("stay", [40, 120])
	var stay := roundi((float(between[0]) + float((h >> 7) % 1000) / 1000.0 * (float(between[1]) - float(between[0]))) * 1000.0)
	stay = maxi(0, mini(stay, slot - 5000 - sign_ms - 2 * walk))
	var total := sign_ms + 2 * walk + stay
	@warning_ignore("integer_division")
	var start := ((h >> 17) % 1000) * maxi(0, slot - 5000 - total) / 1000
	if into < start or into >= start + total:
		return {}
	return { "trip": which, "elapsed_ms": into - start, "total_ms": total, "walk_ms": walk, "stay_ms": stay }


static func _still(rounds: Dictionary, ms: int) -> bool:      # (market day; 0 is a Thursday, as in BzAlmanac)
	return int((rounds.get("still", {}) as Dictionary).get("weekday", -1)) == posmod(DayClock.day_of(ms), 7)


static func length_of(path: Array) -> float:
	var d := 0.0
	for i in range(1, path.size()):
		d += Vector2(path[i - 1][0], path[i - 1][1]).distance_to(Vector2(path[i][0], path[i][1]))
	return d


## What shop `id`'s keeper looks like at `ms`: { doing, along, face, moving, gone, sign, left_ms }.
##   doing   "in", "sign" (fetching the sign and setting it on the counter), "out", "there", "back", "unsign"
##   along   0 to 1 through "sign" / "unsign"
##   pos     where they stand (the first point of the path is their place in the shop); null while "in"
##   sign    how far up the sign is, 0 to 1
##   gone    px walked, for their legs
##   left_ms until they're back and open
static func scene(rounds: Dictionary, id: String, ms: int) -> Dictionary:
	var s := trip(rounds, id, ms)
	if s.is_empty():
		return { "doing": "in", "along": 0.0, "pos": null, "face": Vector2.DOWN, "moving": false, "gone": 0.0, "sign": 0.0, "left_ms": 0 }
	var t: Dictionary = {}
	for terrace: Dictionary in rounds["terraces"]:
		for k: Dictionary in terrace["keepers"]:
			if String(k["shop"]) == id:
				t = k["trips"][s["trip"]]
	var path: Array = t["path"]
	var up := float(rounds.get("sign_s", 3.6)) * 1000.0
	var e := float(s["elapsed_ms"])
	var left := int(s["total_ms"]) - int(s["elapsed_ms"])
	var home := Vector2(path[0][0], path[0][1])
	var speed := float(rounds.get("speed", 46.0)) / 1000.0
	var length := length_of(path)
	var sc := { "doing": "sign", "along": e / up, "pos": home, "face": Vector2.DOWN, "moving": false, "gone": 0.0, "sign": 1.0, "left_ms": left }
	if e < up:
		sc["sign"] = smoothstep(0.55, 0.8, e / up)      # (they turn, bend for it, then stand it on the counter)
		return sc
	e -= up
	if e < float(s["walk_ms"]):
		var p := _along(path, e * speed)
		sc.merge({ "doing": "out", "along": e / float(s["walk_ms"]), "pos": p[0], "face": p[1], "moving": true, "gone": e * speed }, true)
		return sc
	e -= float(s["walk_ms"])
	if e < float(s["stay_ms"]):
		var f: Array = t.get("face", [0, 1])
		sc.merge({ "doing": "there", "along": e / float(s["stay_ms"]), "pos": Vector2(path[-1][0], path[-1][1]), "face": Vector2(f[0], f[1]), "gone": length }, true)
		return sc
	e -= float(s["stay_ms"])
	if e < float(s["walk_ms"]):
		var p := _along(path, length - e * speed)
		sc.merge({ "doing": "back", "along": e / float(s["walk_ms"]), "pos": p[0], "face": -(p[1] as Vector2), "moving": true, "gone": length + e * speed }, true)
		return sc
	e -= float(s["walk_ms"])
	var down := clampf(e / maxf(float(rounds.get("unsign_s", 2.4)) * 1000.0, 1.0), 0.0, 1.0)
	sc.merge({ "doing": "unsign", "along": down, "sign": 1.0 - smoothstep(0.35, 0.6, down) }, true)
	return sc


## The point `d` px along `path`, and the way it's heading there.
static func _along(path: Array, d: float) -> Array:
	for i in range(1, path.size()):
		var a := Vector2(path[i - 1][0], path[i - 1][1])
		var b := Vector2(path[i][0], path[i][1])
		var l := a.distance_to(b)
		if d <= l or i == path.size() - 1:
			return [a.lerp(b, clampf(d / maxf(l, 0.001), 0.0, 1.0)), (b - a).normalized()]
		d -= l
	return [Vector2(path[0][0], path[0][1]), Vector2.DOWN]
