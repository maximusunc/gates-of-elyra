class_name EbbAlmanac
extends RefCounted
## EBBMERE's small rules for living on the flats (docs/worlds/ebbmere.md), pure and tested (tests/test_ebb_almanac.gd).
## No nodes: numbers in, numbers out. Everything here is a function of the SHARED TIDE (TideClock: the same water on
## every screen) and the baked seabed's elevations, so what one player sees, everyone sees, with nothing sent. The
## world's own director (mechanics/worlds/ebbmere.gd) draws from them; the server hook (Server.Worlds.Ebbmere) has
## twins of the ones it judges (hash01, pool_rare, wash_in_s, bottle_spots, ebbing, at_waters_edge, bottle_valid), held to the same vectors.
##
##   * FOOTPRINTS: a print on the tide's sand stays until the water reaches it.
##   * SEA-SPARKLE: about one UTC day in `every` the wet sand lights where anyone steps (DayClock.occasional).
##   * SANDCASTLES: how long until the rising water reaches a castle's sand, and how far it has slumped.
##   * THE TIDE POOLS: what each high water leaves in every pool (hashed from the tide's cycle and the pool).
##   * THE LITTLE BOATS: how far the ebb has carried a boat set afloat at high water.
##   * THE LAMPLIGHTERS' BENCH: how far the view has drifted out to sea, and where the camera looks.
##   * MESSAGE BOTTLES: which strandline spots this tide's ebb leaves a bottle at, whether one lies on the sand, when
##     and where one can be sent out (the ebb, the water's edge), and whether a message is made of the authored lists.


# ------------------------------------------------------------------------------------------------ hashing
## Integer mix to 32 bits (multipliers small enough that no product leaves 63 bits). Elixir twin: Server.Worlds.Ebbmere.
static func _mix32(h: int) -> int:
	h = ((((h >> 16) ^ h) & 0xFFFFFFFF) * 0x45d9f3b) & 0xFFFFFFFF
	h = ((((h >> 16) ^ h) & 0xFFFFFFFF) * 0x45d9f3b) & 0xFFFFFFFF
	return ((h >> 16) ^ h) & 0xFFFFFFFF


## A stable 0..1 from three integers (FNV-1a over them, then mixed).
static func hash01(a: int, b: int, salt: int) -> float:
	var h := 2166136261
	for v in [a, b, salt]:
		h = ((h ^ (int(v) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
	return float(_mix32(h)) / 4294967296.0


# --------------------------------------------------------------------------------------------- footprints
## Whether a footprint at elevation `elev` is still there with the tide at `level`: the water takes it once it reaches it.
static func print_kept(elev: float, level: float) -> bool:
	return elev > level


## Whether sand at `elev` is the tide's (it holds a print until the water comes), not the dry dunes' (the wind fills it).
static func tide_sand(elev: float, high: float) -> bool:
	return elev < high


## Whether sand at elevation `elev` is wet with the tide at `level`: under the water, or within `band` above it.
static func on_wet_sand(elev: float, level: float, band: float) -> bool:
	return elev <= level + maxf(0.0, band)


## Whether UTC `day` is a sea-sparkle day, by the spec's `ebbmere.sparkle` block ({ every, salt }).
static func is_sparkle_day(day: int, cfg: Dictionary) -> bool:
	var every := int(cfg.get("every", 0))
	if every <= 0:
		return false
	return DayClock.occasional(day, every, 1, int(cfg.get("salt", 0))) >= 0


# -------------------------------------------------------------------------------------------- sandcastles
## Seconds until the tide next reaches elevation `elev` at `now_ms`: 0 when the water is on it now, -1 when it never
## will (it stands over the highest water). The rising water reaches it at the flood's crossing of that level.
static func wash_in_s(tide: Dictionary, elev: float, now_ms: int) -> float:
	var lo := float(tide.get("level_low", TideClock.DEFAULTS["level_low"]))
	var hi := float(tide.get("level_high", TideClock.DEFAULTS["level_high"]))
	var per := float(tide.get("period_s", TideClock.DEFAULTS["period_s"]))
	if elev >= hi:
		return -1.0
	if elev <= lo or TideClock.level(tide, now_ms) >= elev:
		return 0.0
	var c := 2.0 * (elev - lo) / (hi - lo) - 1.0
	var flood := 1.0 - acos(clampf(c, -1.0, 1.0)) / TAU
	var d := flood - TideClock.phase(tide, now_ms)
	if d < 0.0:
		d += 1.0
	return d * per


## How far a castle at `elev` has slumped with the water at `level` (0 standing .. 1 at the water's edge): the sea
## starts to lap at it `band` below its sand.
static func slump(elev: float, level: float, band: float) -> float:
	return smoothstep(elev - maxf(0.001, band), elev, level)


## Which of `designs` a castle is (from where it stands and the tide that will take it), and which `n_features` words it has.
static func castle_design(spot: int, wash_cycle: int, designs: int) -> int:
	return mini(designs - 1, int(hash01(wash_cycle, spot, 31) * float(maxi(1, designs))))


static func castle_features(spot: int, wash_cycle: int, n_features: int, count := 2) -> Array:
	var out: Array = []
	if n_features <= 0:
		return out
	var k := 0
	while out.size() < mini(count, n_features) and k < 12:
		var f := int(hash01(wash_cycle, spot, 32 + k) * float(n_features)) % n_features
		if not out.has(f):
			out.append(f)
		k += 1
	return out


# -------------------------------------------------------------------------------------------- tide pools
## Whether a pool is cut off from the sea (you can see in): the water is under its rim.
static func pool_cut_off(level: float, rim: float, margin: float) -> bool:
	return level < rim - margin


## Which rare thing (an index into `n_rare`) this tide left in `pool`, or -1. Server twin: Server.Worlds.Ebbmere.pool_rare.
static func pool_rare(cycle: int, pool: int, chance: float, n_rare: int) -> int:
	if n_rare <= 0 or hash01(cycle, pool, 11) >= chance:
		return -1
	return mini(n_rare - 1, int(hash01(cycle, pool, 12) * float(n_rare)))


## The common things this tide left in `pool`: up to `most` indices into `n_common` (sometimes none).
static func pool_commons(cycle: int, pool: int, n_common: int, most := 3) -> Array:
	var out: Array = []
	if n_common <= 0:
		return out
	var count := int(hash01(cycle, pool, 13) * float(most + 1))   # 0 .. most
	for k in count:
		out.append(int(hash01(cycle, pool, 20 + k) * float(n_common)) % n_common)
	return out


## Where the `k`th thing in a pool of radius `r` lies, from its middle (within the always-wet half of the pool).
static func pool_offset(cycle: int, pool: int, k: int, r: float) -> Vector2:
	var a := hash01(cycle, pool, 40 + k) * TAU
	var d := sqrt(hash01(cycle, pool, 60 + k)) * r * 0.45
	return Vector2(cos(a), sin(a) * 0.8) * d


# ------------------------------------------------------------------------------------------ little boats
## How far the ebb has carried a boat set afloat at `launch_ms` by `now_ms`: 0 riding at the slip, 1 out past the bars,
## over 1 gone. It rides at the slip while the water is still rising; once the tide turns it drifts as the level drops
## (fastest at half tide), and it is out to sea before the lowest water. `reach` stretches it (1.15 leaves the path
## a little before the lowest).
static func boat_progress(tide: Dictionary, launch_ms: int, now_ms: int, reach := 1.15) -> float:
	if now_ms <= launch_ms:
		return 0.0
	var lo := float(tide.get("level_low", TideClock.DEFAULTS["level_low"]))
	var hi := float(tide.get("level_high", TideClock.DEFAULTS["level_high"]))
	var c0 := TideClock.cycle(tide, launch_ms)
	var c1 := TideClock.cycle(tide, now_ms)
	if c1 > c0 + 1:
		return 2.0
	var p0 := TideClock.phase(tide, launch_ms)
	var p1 := TideClock.phase(tide, now_ms)
	# the ebb that carries it is over once the lowest water is past
	if p1 >= 0.5 and (c1 > c0 or p0 < 0.5):
		return 2.0
	var l0 := TideClock.level(tide, launch_ms)
	var l1 := TideClock.level(tide, now_ms)
	var peak := hi if c1 > c0 else maxf(l0, l1)
	return maxf(0.0, (peak - l1) / maxf(0.001, peak - lo) * reach)


## A point `s` (0..1) of the way along a polyline, and its heading.
static func along(path: PackedVector2Array, s: float) -> Dictionary:
	if path.size() < 2:
		return { "pos": path[0] if path.size() == 1 else Vector2.ZERO, "dir": Vector2.UP }
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var want := clampf(s, 0.0, 1.0) * total
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if want <= seg or i == path.size() - 2:
			var t := 0.0 if seg <= 0.0 else clampf(want / seg, 0.0, 1.0)
			return { "pos": path[i].lerp(path[i + 1], t), "dir": (path[i + 1] - path[i]).normalized() }
		want -= seg
	return { "pos": path[path.size() - 1], "dir": Vector2.UP }


# ----------------------------------------------------------------------------------- the lamplighters' bench
## The bench's view: `v` (0..1) eased toward 1 while `out` (sat on the bench with the evening come down), else
## toward 0, over about `secs` s. Snaps the last little bit, so it settles exactly at 0 and 1.
static func ease_view(v: float, out: bool, delta: float, secs: float) -> float:
	var target := 1.0 if out else 0.0
	var k := 1.0 - exp(-delta / maxf(0.01, secs))
	var n := lerpf(v, target, k)
	if absf(n - target) < 0.002:
		n = target
	return clampf(n, 0.0, 1.0)


## Where the camera looks, and its zoom, with the view `v` of the way out: from `home` (where you sit) toward
## `home + look`, and from zoom 1 toward `zoom`. Smoothstepped, so it leaves and arrives gently.
static func view_at(home: Vector2, look: Vector2, zoom: float, v: float) -> Dictionary:
	var e := smoothstep(0.0, 1.0, clampf(v, 0.0, 1.0))
	return { "center": home + look * e, "zoom": lerpf(1.0, zoom, e) }


## The lighthouse beam's bearing (radians) at `t` seconds, turning once every `period` s.
static func beam_angle(t: float, period: float) -> float:
	return fposmod(t / maxf(0.1, period), 1.0) * TAU


# ------------------------------------------------------------------------------------------- message bottles
## Which of `n` spots along the strandline this tide's ebb leaves a bottle at: `per_tide` of them, freshly picked every
## tide (sorted by a hash of the tide's cycle and the spot), in ascending order. Server twin: Server.Worlds.Ebbmere.
static func bottle_spots(cycle: int, n: int, per_tide: int) -> Array:
	var order: Array = []
	for i in maxi(0, n):
		order.append([hash01(cycle, i, 71), i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array = []
	for k in mini(maxi(0, per_tide), order.size()):
		out.append(int(order[k][1]))
	out.sort()
	return out


## Whether a bottle at elevation `elev` lies on the sand: the water has gone back down off it by `margin`.
static func bottle_ashore(elev: float, level: float, margin: float) -> bool:
	return level < elev - margin


## Whether the tide is going out at `phase` (0 high water .. 0.5 lowest): a bottle set on the water now is carried away.
static func ebbing(phase: float, from := 0.04, to := 0.46) -> bool:
	var p := fposmod(phase, 1.0)
	return p >= from and p <= to


## Whether sand at `elev` is the water's edge with the tide at `level`: no more than `below` under the water, and no
## more than `above` over it.
static func at_waters_edge(elev: float, level: float, below: float, above: float) -> bool:
	return elev >= level - below and elev <= level + above


## Whether a message is made of the authored lists: one whole-number choice per slot, each within its list (`sizes`),
## and a doodle within `n_doodles`. Nothing else can be written in a bottle.
static func bottle_valid(parts: Variant, doodle: Variant, sizes: Array, n_doodles: int) -> bool:
	if not (parts is Array) or (parts as Array).size() != sizes.size() or sizes.is_empty():
		return false
	for k in sizes.size():
		var v: Variant = parts[k]
		if not (v is int or (v is float and float(v) == floorf(float(v)))):
			return false
		if int(v) < 0 or int(v) >= int(sizes[k]):
			return false
	if not (doodle is int or (doodle is float and float(doodle) == floorf(float(doodle)))):
		return false
	return int(doodle) >= 0 and int(doodle) < n_doodles


## A message's words, from its choices and the authored lists (`slots`: one Array of phrases per slot); a choice the
## lists no longer have is left out.
static func bottle_words(parts: Array, slots: Array) -> Array:
	var out: Array = []
	for k in mini(parts.size(), slots.size()):
		var list: Array = slots[k]
		var i := int(parts[k])
		if i >= 0 and i < list.size():
			out.append(String(list[i]))
	return out
