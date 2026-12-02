class_name OddNights
extends RefCounted
## DOZEWOOD's ODD NIGHTS (docs/dozewood-replay-design.md, "5. Odd Nights"; issue #190): which UTC days are odd, and
## what kind. A pure function of the day, so everyone's wood is odd on the same night, with nothing stored or sent.
## The server has a twin (`Server.OddNights`) held to the same test vectors, so it can judge the Sleepwalker's gift.
##
##   * Exactly one day in every block of six is odd: the block's number is hashed (`mix`), the hash picks the day.
##   * The same hash picks the kind: "sleepwalker" (a vast gentle creature crosses the wood) or "upside_down" (the
##     lamps hang from the ground, the sky pools below, every dream picture is the wrong way up).
##
## Also the flight of A DREAM THAT STAYS (the lantern-whale a finished shared dream leaves over the wood): where it is,
## as a pure function of the time since it began, so every screen agrees.
##
## No node references: numbers in, strings and vectors out.

const MASK := 0xFFFFFFFF
const BLOCK := 6
const SLEEPWALKER := "sleepwalker"
const UPSIDE_DOWN := "upside_down"
const KINDS := [SLEEPWALKER, UPSIDE_DOWN]


## A small integer hash of a block number, 0..2^32-1 (the server's `mix/1` is the same).
static func mix(b: int) -> int:
	var x := (b * 0x27D4EB2F + 0x165667B1) & MASK
	x = x ^ (x >> 15)
	x = (x * 0x2C1B3C6D) & MASK
	x = x ^ (x >> 12)
	x = (x * 0x297A2D39) & MASK
	return x ^ (x >> 15)


## What kind of odd night UTC `day` is: SLEEPWALKER, UPSIDE_DOWN, or "" (an ordinary night). `force` (a kind) makes
## every day that kind (a dev/test override).
static func kind(day: int, force := "") -> String:
	if force in KINDS:
		return force
	# The world kit's general "one day in N" rule (DayClock), with Dozewood's numbers: the same vectors.
	var i := DayClock.occasional(day, BLOCK, KINDS.size(), 0)
	return "" if i < 0 else String(KINDS[i])


## THE LANTERN-WHALE: where it swims `age` s after a shared dream finished, of `life` s in all. It is high above the
## wood, so it swims across the SKY of the screen (as high clouds do): `pos` is in screen fractions (0..1, may run off
## either side), `dir` +1 swimming right / -1 left, `alpha` its fade in and out, `sway` the slow wave down its body.
## It crosses once every `cross` s, turning round for the way back, a little higher or lower each time.
static func whale_at(age: float, life: float, cross := 90.0) -> Dictionary:
	if age < 0.0 or age > life or life <= 0.0:
		return { "pos": Vector2(-1, -1), "dir": 1.0, "alpha": 0.0, "sway": 0.0 }
	var k := floori(age / cross)
	var f := (age - float(k) * cross) / cross
	var dir := 1.0 if k % 2 == 0 else -1.0
	var x := lerpf(-0.28, 1.28, f) if dir > 0.0 else lerpf(1.28, -0.28, f)
	var lane := float(mix(k + 977) % 1000) / 1000.0
	var y := 0.14 + 0.16 * lane + 0.025 * sin(age * 0.35)
	var alpha := smoothstep(0.0, 8.0, age) * (1.0 - smoothstep(life - 25.0, life, age))
	return { "pos": Vector2(x, y), "dir": dir, "alpha": alpha, "sway": age * 0.9 }
