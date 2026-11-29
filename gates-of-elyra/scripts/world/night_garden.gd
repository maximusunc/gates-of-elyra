class_name NightGarden
extends RefCounted
## THE NIGHT GARDEN (Dozewood, docs/dozewood-replay-design.md, "Third pass", D; issue #184): what is growing in a
## world's shared bed, and how far along each planting is. Pure: no nodes, no clock of its own (every call is handed
## `now`, unix ms on the server's clock: Net.server_unix_ms()), so it can be tested headless.
##
## The server is the authority (Server.GardenBed): a planting appears here only when the server says so (`restore`,
## from the join's whole bed, or `add`, from a planting's delta). Its stage is then a pure function of when it was
## planted (`stage`), the same on every screen, so nothing is sent as it grows. The fractions match Server.Garden's.

enum { EMPTY, SPROUT, LEAFY, BUD, OPEN, WILTED }

const SPROUT_UNTIL := 0.25   # of grow_ms
const LEAFY_UNTIL := 0.6
const DAY_MS := 86400000

var grow_ms := 3600000
var open_ms := 72000000
var wilt_ms := 3600000

var _spots: Array = []        # Vector2 per spot, in spec order
var _plots: Dictionary = {}   # spot -> { spot, kind, at, by, name }


## The bed from a spec's `hangout.garden` block (`spots`: [[x, y], ...]).
static func from_spec(cfg: Dictionary) -> NightGarden:
	var g := NightGarden.new()
	for s in cfg.get("spots", []):
		if s is Array and (s as Array).size() >= 2:
			g._spots.append(WorldData.to_vec2(s))
	return g


func size() -> int:
	return _spots.size()


func position_of(spot: int) -> Vector2:
	return _spots[spot] if spot >= 0 and spot < _spots.size() else Vector2.ZERO


## How long each stage takes (ms), as the server said.
func set_timing(grow: int, open: int, wilt: int) -> void:
	grow_ms = maxi(1, grow)
	open_ms = maxi(1, open)
	wilt_ms = maxi(1, wilt)


## The whole bed, as the server sent it on joining: exactly these plantings ([{ spot, kind, at, by, name }]).
func restore(plots: Array) -> void:
	_plots.clear()
	for p in plots:
		add(p)


## One planting (from the server's delta). False for a spot this bed doesn't have.
func add(p: Variant) -> bool:
	if not (p is Dictionary):
		return false
	var d := p as Dictionary
	var spot := int(d.get("spot", -1))
	if spot < 0 or spot >= _spots.size():
		return false
	_plots[spot] = {
		"spot": spot, "kind": String(d.get("kind", "")), "at": int(d.get("at", 0)),
		"by": String(d.get("by", "")), "name": String(d.get("name", "")),
	}
	return true


## The planting in `spot` (empty if none: a wilted-away one still shows here until `forget_gone`).
func plot(spot: int) -> Dictionary:
	return _plots.get(spot, {})


## How far along the planting in `spot` is at `now`: EMPTY, SPROUT, LEAFY, BUD, OPEN or WILTED.
func stage(spot: int, now: int) -> int:
	if not _plots.has(spot):
		return EMPTY
	return stage_at(int(_plots[spot]["at"]), now)


## The stage of a planting made at `at`, at `now` (one from a little in the future, clock skew, is a sprout).
func stage_at(at: int, now: int) -> int:
	var age := now - at
	if age < int(grow_ms * SPROUT_UNTIL):
		return SPROUT
	if age < int(grow_ms * LEAFY_UNTIL):
		return LEAFY
	if age < grow_ms:
		return BUD
	if age < grow_ms + open_ms:
		return OPEN
	if age < grow_ms + open_ms + wilt_ms:
		return WILTED
	return EMPTY


func is_free(spot: int, now: int) -> bool:
	return stage(spot, now) == EMPTY


## When the planting in `spot` opens (unix ms), or 0 for none.
func opens_at(spot: int) -> int:
	return int(_plots[spot]["at"]) + grow_ms if _plots.has(spot) else 0


## How long until the planting in `spot` opens (ms; 0 if it has, or there's none).
func until_open(spot: int, now: int) -> int:
	return maxi(0, opens_at(spot) - now) if _plots.has(spot) else 0


## Whether `user` has planted in this bed today (UTC): one seed each a day, like the server's rule.
func planted_today(user: String, now: int) -> bool:
	if user == "":
		return false
	var today := floori(float(now) / DAY_MS)
	for p in _plots.values():
		if String(p["by"]) == user and floori(float(int(p["at"])) / DAY_MS) == today:
			return true
	return false


## Forget the plantings that have wilted away by `now`; returns their spots (so a view can clear them).
func forget_gone(now: int) -> Array:
	var out: Array = []
	for spot in _plots.keys():
		if stage(spot, now) == EMPTY:
			out.append(spot)
	for spot in out:
		_plots.erase(spot)
	return out


## The nearest spot within `reach` of `pos` (any stage), or -1.
func nearest(pos: Vector2, reach: float) -> int:
	return _nearest(pos, reach, -1, 0)


## The nearest FREE spot within `reach` of `pos`, or -1.
func nearest_free(pos: Vector2, reach: float, now: int) -> int:
	return _nearest(pos, reach, EMPTY, now)


## The spots whose flower opened within `window_ms` before `now` (newest first), for a companion to sniff.
func newly_open(now: int, window_ms: int) -> Array:
	var out: Array = []
	for spot in _plots.keys():
		var opened := opens_at(spot)
		if stage(spot, now) == OPEN and now - opened <= window_ms:
			out.append(spot)
	out.sort_custom(func(a: int, b: int) -> bool: return opens_at(a) > opens_at(b))
	return out


func _nearest(pos: Vector2, reach: float, want: int, now: int) -> int:
	var best := -1
	var best_d := reach * reach
	for i in _spots.size():
		if want == EMPTY and stage(i, now) != EMPTY:
			continue
		var d := pos.distance_squared_to(_spots[i])
		if d <= best_d:
			best = i
			best_d = d
	return best
