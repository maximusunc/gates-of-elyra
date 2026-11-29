class_name TeaAlmanac
extends RefCounted
## DROWSE-TEA (Dozewood, issue #182) as pure logic: which tea the kettle brews today, and what a cup does for how
## long. No nodes, nothing drawn: numbers and dictionaries in, answers out.
##
##   * The day's FLAVOUR is a pure function of the UTC day (the same DreamAlmanac.day_of), so everyone's kettle
##     brews the same tea on the same day, and the same kettle is never quite the same two days running. It is only
##     a name and a colour: a cup is a cup whichever day it was brewed.
##   * A sip makes your companion DROWSY for a while: until `until_ms` (server clock) DreamGate fills `fill_scale`
##     times as long (0.5: twice as fast). `drowse_scale` is the whole rule, so the DozeDirector asks it each frame.


## The flavour of `day` (a UTC day number) from a list of { name, color } (any length; {} for none).
static func flavour(day: int, flavours: Array) -> Dictionary:
	if flavours.is_empty():
		return {}
	var f: Variant = flavours[posmod(day, flavours.size())]
	return f if f is Dictionary else {}


## The flavour's name, or `fallback` ("drowse-tea") when there's none.
static func flavour_name(day: int, flavours: Array, fallback := "drowse-tea") -> String:
	var name := String(flavour(day, flavours).get("name", ""))
	return name if name != "" else fallback


## The flavour's colour ([r, g, b]), or a warm tea-brown.
static func flavour_color(day: int, flavours: Array) -> Color:
	var c: Variant = flavour(day, flavours).get("color", null)
	if c is Array and (c as Array).size() >= 3:
		return Color(float(c[0]), float(c[1]), float(c[2]))
	return Color(0.84, 0.66, 0.46)


## When a sip at `now_ms` stops working: `drowsy_seconds` later, or later still if an earlier cup outlasts it (cups
## never shorten one another).
static func drowsy_until(now_ms: int, prev_until_ms: int, drowsy_seconds: float) -> int:
	return maxi(prev_until_ms, now_ms + int(maxf(0.0, drowsy_seconds) * 1000.0))


## The multiplier on how long your companion takes to drift off: `scale` while a cup is working, else 1. A scale
## outside (0, 1] is clamped, so tea only ever helps and never stops the nap altogether.
static func drowse_scale(now_ms: int, until_ms: int, scale: float) -> float:
	if now_ms >= until_ms:
		return 1.0
	return clampf(scale, 0.1, 1.0)


## Whether a cup is working at `now_ms`.
static func drowsy(now_ms: int, until_ms: int) -> bool:
	return now_ms < until_ms
