class_name EbbAlmanac
extends RefCounted
## EBBMERE's small rules for living on the flats (docs/worlds/ebbmere.md), pure and tested (tests/test_ebb_almanac.gd).
## No nodes: numbers in, numbers out. The world's own director (mechanics/worlds/ebbmere.gd) draws from them.
##
##   * SEA-SPARKLE: about one UTC day in `every` (exactly one in each block, which one hashed by `salt`: the world
##     kit's DayClock.occasional) the wet sand lights where anyone steps. The same on every screen; never announced.
##   * THE NOTE IN TODAY'S BOTTLE: the notes come round in turn, one a UTC day, the same for everyone, so a note is
##     read again only once every note has been.
##   * WET SAND: whether a place is under the water or in the glossy band just behind it, from its seabed elevation
##     and the tide's level (TideField / TideClock).
##   * THE LAMPLIGHTERS' BENCH: how far the view has drifted out to sea (0 home .. 1 out), easing toward where it
##     should be, and where the camera looks from there.


## Whether UTC `day` is a sea-sparkle day, by the spec's `ebbmere.sparkle` block ({ every, salt }).
static func is_sparkle_day(day: int, cfg: Dictionary) -> bool:
	var every := int(cfg.get("every", 0))
	if every <= 0:
		return false
	return DayClock.occasional(day, every, 1, int(cfg.get("salt", 0))) >= 0


## Which of `count` notes is in the bottle on UTC `day` (-1 when there are none).
static func note_index(day: int, count: int, salt := 0) -> int:
	if count <= 0:
		return -1
	return posmod(day + salt, count)


## Whether sand at elevation `elev` is wet with the tide at `level`: under the water, or within `band` above it.
static func on_wet_sand(elev: float, level: float, band: float) -> bool:
	return elev <= level + maxf(0.0, band)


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
