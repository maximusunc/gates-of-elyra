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
