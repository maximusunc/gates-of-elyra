class_name NookActivities
extends RefCounted
## YOUR NOOK's activities (Dozewood, docs/dozewood-replay-design.md, "Nook activities, as built"): the pure half.
## Sitting in your OWN nook (on its cushion, its bench or in its hammock), you can settle in and do something quiet:
## read a storybook, and more as they are built. The spec's `hangout.nooks.activities` block lists them (`kinds`: [{
## key, name, blurb, seats? }]; `seats` the nook seats it can be done on, default all).
##
## What you are doing is relayed to friends in your identity as one short string (`activity`): the kind, then up to
## two details, ":"-separated ("read:lamp_round"). `valid` is the same rule the server applies (Server.NookActivities)
## before it relays one. No node references.

const KINDS := ["read", "knit", "whittle", "watch"]
const MAX_LEN := 40
const MAX_PART := 16

var _kinds: Array = []          # [{ key, name, blurb, seats: [seat kind] }]
var _lines: Dictionary = {}
# MAKING THINGS (knitting): kind -> { seconds, pieces: [{ key, name, label }], colors: [{ key, name, color: Color }] }
var _crafts: Dictionary = {}
var _spots: Array = []          # where things on show stand in a nook (Vector2, from its middle)
var _show: Dictionary = {}      # the spec's `show` block (atlas, frames...)


static func from_spec(cfg: Dictionary) -> NookActivities:
	var out := NookActivities.new()
	for k in cfg.get("kinds", []):
		if not (k is Dictionary):
			continue
		var key := String((k as Dictionary).get("key", ""))
		if not (key in KINDS) or out.has(key):
			continue
		var seats: Array = []
		for s in (k as Dictionary).get("seats", NookRules.SEAT_KINDS):
			if String(s) in NookRules.SEAT_KINDS:
				seats.append(String(s))
		out._kinds.append({ "key": key, "name": String(k.get("name", key)), "blurb": String(k.get("blurb", "")),
			"seats": seats })
	var lines: Variant = cfg.get("lines", {})
	out._lines = lines if lines is Dictionary else {}
	var knit: Variant = cfg.get("knit", {})
	if knit is Dictionary and out.has("knit"):
		var pieces := _entries((knit as Dictionary).get("pieces", []))
		var colors := _entries((knit as Dictionary).get("colors", []))
		for c in colors:
			c["color"] = WorldData.to_color(c["raw"].get("rgb", [0.8, 0.8, 0.8]))
		if not pieces.is_empty() and not colors.is_empty():
			out._crafts["knit"] = { "seconds": maxf(1.0, float(knit.get("seconds", 180))), "pieces": pieces, "colors": colors }
	var wh: Variant = cfg.get("whittle", {})
	if wh is Dictionary and out.has("whittle"):
		var subjects := _entries((wh as Dictionary).get("subjects", []))
		for e in subjects:
			e["companion"] = bool(e["raw"].get("companion", false))
		if not subjects.is_empty():
			out._crafts["whittle"] = { "seconds": maxf(1.0, float(wh.get("seconds", 180))), "pieces": subjects }
	var show: Variant = cfg.get("show", {})
	if show is Dictionary:
		out._show = show
		for a in (show as Dictionary).get("at", []):
			if a is Array and (a as Array).size() >= 2 and out._spots.size() < int(show.get("spots", 0)):
				out._spots.append(Vector2(float(a[0]), float(a[1])))
	return out


## [{ key, name, label, raw }] from a spec list of { key, name?, label? } (keys a relayed part may hold; once each).
static func _entries(list: Variant) -> Array:
	var out: Array = []
	var seen := {}
	if not (list is Array):
		return out
	for e in list:
		if not (e is Dictionary):
			continue
		var key := String((e as Dictionary).get("key", ""))
		if key == "" or seen.has(key) or not valid("read:" + key):
			continue
		seen[key] = true
		out.append({ "key": key, "name": String(e.get("name", key)), "label": String(e.get("label", "%s")), "raw": e })
	return out


func size() -> int:
	return _kinds.size()


func has(key: String) -> bool:
	for k in _kinds:
		if k["key"] == key:
			return true
	return false


## Every activity, in order: [{ key, name, blurb, seats }].
func kinds() -> Array:
	return _kinds


## The activities that can be done sitting on a nook seat of kind `seat` (hammock, bench, cushion).
func offered(seat: String) -> Array:
	return _kinds.filter(func(k: Dictionary) -> bool: return seat in k["seats"])


func line(key: String) -> String:
	return String(_lines.get(key, ""))


## Which of our nook's seats (`ours`: { kind: seat index }) we sit on (`sat`: our seat index, or -1): its kind, or "".
static func settled_on(ours: Dictionary, sat: int) -> String:
	if sat < 0:
		return ""
	for kind in ours:
		if int(ours[kind]) == sat:
			return String(kind)
	return ""


# ── making things ──

## Whether this world can make things of `kind` ("knit").
func can_make(kind: String) -> bool:
	return _crafts.has(kind)


## How long a piece of `kind` takes, in seconds.
func seconds(kind: String) -> float:
	return float((_crafts.get(kind, {}) as Dictionary).get("seconds", 0.0))


## The pieces `kind` can make: [{ key, name, label }].
func pieces(kind: String) -> Array:
	return (_crafts.get(kind, {}) as Dictionary).get("pieces", [])


## The colours knitting has: [{ key, name, color }].
func colors() -> Array:
	return (_crafts.get("knit", {}) as Dictionary).get("colors", [])


## What can be whittled: [{ key, name, label, companion }] (`companion`: an animal your companion can wear).
func subjects() -> Array:
	return pieces("whittle")


## The subject your companion is wearing right now (`species`, e.g. "fox"), as { key, name, label }, or {}.
func companion_subject(species: String) -> Dictionary:
	var e := _find(subjects(), species)
	return e if not e.is_empty() and bool(e.get("companion", false)) else {}


## A carving's key: "whittle:<subject>".
static func carve_key(subject: String) -> String:
	return encode("whittle", [subject])


## A piece's key: "knit:<piece>:<colour>".
static func knit_key(piece: String, color: String) -> String:
	return encode("knit", [piece, color])


## Whether `key` is a piece this world can make.
func makes(key: String) -> bool:
	var d := decode(key)
	if d.is_empty() or not can_make(String(d["kind"])):
		return false
	var parts: Array = d["parts"]
	if String(d["kind"]) == "knit":
		return parts.size() == 2 and _find(pieces("knit"), String(parts[0])) != {} and _find(colors(), String(parts[1])) != {}
	if String(d["kind"]) == "whittle":
		return parts.size() == 1 and _find(subjects(), String(parts[0])) != {}
	return false


## A made thing in words: "a moss scarf".
func label(key: String) -> String:
	var d := decode(key)
	if d.is_empty():
		return ""
	var parts: Array = d["parts"]
	if String(d["kind"]) == "knit" and parts.size() == 2:
		var p := _find(pieces("knit"), String(parts[0]))
		var c := _find(colors(), String(parts[1]))
		if p.is_empty() or c.is_empty():
			return ""
		var l := String(p["label"])
		return l % String(c["name"]) if l.contains("%s") else l
	if String(d["kind"]) == "whittle" and parts.size() == 1:
		return String(_find(subjects(), String(parts[0])).get("label", ""))
	return ""


## A made thing's short name, for a pill: its words without the "a" ("Moss scarf", "Little clay throw", "River mittens").
func short_label(key: String) -> String:
	var l := label(key)
	if String(NookActivities.decode(key).get("kind", "")) == "whittle":
		var n := String(_find(subjects(), String(NookActivities.decode(key)["parts"][0])).get("name", "")).to_lower()
		if n.begins_with("the "):
			n = n.substr(4)
		return ("Carved " + n) if n != "" else ""
	for lead in ["a pair of ", "an ", "a "]:
		if l.begins_with(lead):
			l = l.substr(lead.length())
			break
	return l.left(1).to_upper() + l.substr(1)


## What the progress bar over the item bar says while we make piece `key`, `fraction` of the way through a piece that
## takes `need_ms` of sitting: its short name and roughly how long is left ("Moss scarf, about 2 min to go").
func progress_words(key: String, fraction: float, need_ms: float) -> String:
	var n := short_label(key)
	var left := left_words(maxf(0.0, (1.0 - clampf(fraction, 0.0, 1.0)) * need_ms / 1000.0))
	return ("%s, %s" % [n, left]) if n != "" else left.left(1).to_upper() + left.substr(1)


## The longest thing the progress bar can say about piece `key` (so the bar can be laid out once, wide enough for all of
## it, and not change size as the minutes count down).
func progress_widest(key: String) -> String:
	var widest := ""
	for left_s in [600.0, 60.0, 10.0, 0.0]:
		var w := progress_words(key, 1.0 - left_s / 600.0, 600000.0)
		if w.length() > widest.length():
			widest = w
	return widest


## Roughly how long is left, `left_s` seconds, in words: whole minutes while there are a couple or more ("about 3 min to
## go"), then "about a minute to go", "nearly done" in the last half-minute, and "finishing off" once it's all in (while
## the server is asked to finish it). The spec's lines can reword each (`left_min` with a %d, `left_one`, `left_soon`,
## `left_done`).
func left_words(left_s: float) -> String:
	if left_s <= 0.0:
		return _line_or("left_done", "finishing off")
	if left_s <= 30.0:
		return _line_or("left_soon", "nearly done")
	if left_s <= 90.0:
		return _line_or("left_one", "about a minute to go")
	var m := _line_or("left_min", "about %d min to go")
	return m % maxi(2, roundi(left_s / 60.0)) if m.contains("%d") else m


func _line_or(key: String, fallback: String) -> String:
	var l := line(key)
	return l if l != "" else fallback


## The colour a made thing is drawn in (its yarn), or white.
func tint(key: String) -> Color:
	var d := decode(key)
	var parts: Array = d.get("parts", [])
	if String(d.get("kind", "")) == "knit" and parts.size() == 2:
		var c := _find(colors(), String(parts[1]))
		if not c.is_empty():
			return c["color"]
	return Color.WHITE


## The made-things atlas frame a made thing stands as ("scarf", ...), or "".
static func frame_of(key: String) -> String:
	var d := decode(key)
	var parts: Array = d.get("parts", [])
	if String(d.get("kind", "")) == "knit" and parts.size() == 2:
		return String(parts[0])
	if String(d.get("kind", "")) == "whittle" and parts.size() == 1:
		return "carve_" + String(parts[0])
	return ""


## How far through a piece is (0..1): `done_ms` from the server, plus `running_s` since we last heard.
static func fraction(done_ms: float, need_ms: float, running_s: float) -> float:
	if need_ms <= 0.0:
		return 0.0
	return clampf((done_ms + running_s * 1000.0) / need_ms, 0.0, 1.0)


# ── on show ──

## How many things can be on show in a nook.
func spots() -> int:
	return _spots.size()


## Where on-show spot `i` stands, from the nook's middle.
func spot(i: int) -> Vector2:
	return _spots[i] if i >= 0 and i < _spots.size() else Vector2.ZERO


## The spec's `show` block (the atlas and its frames).
func show_cfg() -> Dictionary:
	return _show


## `keys` to put on show, checked as the server will (Server.NookActivities.show): things in `made`, once each, as
## many as there are spots. The list, or null if it isn't allowed.
func check_show(made: Dictionary, keys: Array) -> Variant:
	if keys.size() > spots():
		return null
	var seen := {}
	for k in keys:
		if not (k is String) or seen.has(k) or int(made.get(k, 0)) <= 0:
			return null
		seen[k] = true
	return keys.duplicate()


## Toggle `key` in `show` (on if it isn't, as long as there's room; off if it is): the new list.
func toggle_show(show: Array, key: String) -> Array:
	var out := show.duplicate()
	if key in out:
		out.erase(key)
	elif out.size() < spots():
		out.append(key)
	return out


static func _find(list: Array, key: String) -> Dictionary:
	for e in list:
		if String(e["key"]) == key:
			return e
	return {}


# ── the relayed string ──

## "kind" or "kind:a" or "kind:a:b".
static func encode(kind: String, parts: Array = []) -> String:
	var bits := [kind]
	for p in parts:
		if String(p) != "":
			bits.append(String(p))
	return ":".join(bits)


## { kind, parts: [String] } from a relayed string, or {} if it isn't a valid one.
static func decode(s: String) -> Dictionary:
	if not valid(s):
		return {}
	var bits := s.split(":")
	return { "kind": bits[0], "parts": Array(bits.slice(1)) }


## Whether `s` is a well-formed activity: a known kind, then at most two parts of [a-z0-9_] (1..16 each), 40 bytes at
## most. The same rule as Server.NookActivities.activity/1.
static func valid(s: String) -> bool:
	if s == "" or s.length() > MAX_LEN:
		return false
	var bits := s.split(":")
	if bits.size() > 3 or not (bits[0] in KINDS):
		return false
	for i in range(1, bits.size()):
		var p: String = bits[i]
		if p.length() < 1 or p.length() > MAX_PART:
			return false
		for ch in p:
			if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
				return false
	return true
