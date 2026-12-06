class_name RuKeeping
extends RefCounted
## KEEPING THE SANCTUARY's small shared rules (docs/worlds/the-ruin.md): how a sconce burns down, which fire your
## companion fetches a flame from, whether a carving is lit enough to read and rub, how much the lit sconces ease a
## region's gloom, and how the Warden's post reads its lilies. No nodes, no clock of its own: state in, answer out.
## The server holds the same rules for what it judges (Server.Worlds.Ruin): `carving_lit` and `sconce_stage`.

enum Stage { COLD, LOW, LIT }


## A sconce with `left_ms` to burn: COLD when out, LOW in its last `low_ms`, else LIT.
static func sconce_stage(left_ms: int, low_ms: int) -> int:
	if left_ms <= 0:
		return Stage.COLD
	return Stage.LOW if left_ms <= low_ms else Stage.LIT


## The nearest burning fire to `from` within `range`: `fires` is [{ id, pos, burning }]. {} when there is none.
static func nearest_fire(from: Vector2, fires: Array, range_px: float, skip_id := "") -> Dictionary:
	var best := {}
	var best_d := range_px
	for f in fires:
		if not bool(f.get("burning", false)) or String(f.get("id", "")) == skip_id:
			continue
		var d := from.distance_to(f["pos"])
		if d <= best_d:
			best = f
			best_d = d
	return best


## Whether a carving is lit, from its `lit_by` list (any one is enough): "torch" and "day" always; "sconce:<id>" while
## that sconce burns; "ward:<id>" while that ward is open; "grove:<k>" while the grove's light rests at place k; "rite"
## while the Procession has lit it. `st` = { sconces: {id: true}, wards: {id: true}, grove: k or -1, rite: bool }.
static func carving_lit(lit_by: Array, st: Dictionary) -> bool:
	for raw in lit_by:
		var s := String(raw)
		if s == "torch" or s == "day":
			return true
		if s == "rite":
			if bool(st.get("rite", false)):
				return true
			continue
		var cut := s.find(":")
		if cut < 0:
			continue
		var kind := s.substr(0, cut)
		var arg := s.substr(cut + 1)
		match kind:
			"sconce":
				if (st.get("sconces", {}) as Dictionary).has(arg):
					return true
			"ward":
				if (st.get("wards", {}) as Dictionary).has(arg):
					return true
			"grove":
				if int(st.get("grove", -1)) == int(arg):
					return true
	return false


## How much a region's gloom eases for `lit` sconces burning in it: `per` each, never more than `cap`.
static func region_ease(lit: int, per: float, cap: float) -> float:
	return clampf(float(maxi(lit, 0)) * per, 0.0, cap)


## The lilies at the Warden's post, newest first ([{ name }]) read as one line: how many, then the last few names.
## `many` is a format with %d and %s; `one` a format with %s, for a single lily.
static func lilies_line(lilies: Array, many: String, one: String, names := 3) -> String:
	if lilies.is_empty():
		return ""
	var seen: Array = []
	for l in lilies:
		var n := String(l.get("name", ""))
		if n != "" and not seen.has(n):
			seen.append(n)
		if seen.size() >= names:
			break
	var who := ", ".join(seen)
	if lilies.size() == 1:
		return one % who
	return many % [lilies.size(), who]
