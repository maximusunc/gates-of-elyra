class_name DhSnowman
extends RefCounted
## A SNOWMAN TO BUILD in DRIFTHALLOW (docs/worlds/drifthallow.md, "The owner's three yeses"): its pure rules, state in,
## state out. The twin of the server's Server.Worlds.DhSnowman, held to the same vectors (tests/test_dh_snowman.gd and
## server/test/drifthallow_living_test.exs), so both sides agree on what a step does and when a snowman goes.
##
## A snowman stands at one of the world's authored patches. Anyone near it adds the next of its STEPS (roll a snowball,
## roll it bigger, lift the middle on, add a head, give it a face). After each step it stands for a while (`idle_s`
## while it is unfinished, `stand_s` once it has its face), and in the last `fade_s` of that it slumps softly back into
## the snow until it is gone and the patch is untouched again. A slumping snowman can be patted back into shape (a
## finished one) or carried on with (an unfinished one), which gives it its full time again.
##
## The server keeps, per patch, how many steps it has and how long it has left (`left_ms`); everything else is a
## function of those two.

const STEPS := 5


## How long a snowman with `steps` stands after its last step (ms), slumping included.
static func life_ms(steps: int, cfg: Dictionary) -> int:
	if steps <= 0:
		return 0
	var key := "stand_s" if steps >= STEPS else "idle_s"
	return int(round(float(cfg.get(key, 1500.0 if steps >= STEPS else 600.0)) * 1000.0))


## How far it has slumped back into the snow with `left_ms` to go: 0 standing, rising to 1 as it goes.
static func slump(left_ms: int, cfg: Dictionary) -> float:
	if left_ms <= 0:
		return 1.0
	var fade := maxf(1.0, float(cfg.get("fade_s", 240.0)) * 1000.0)
	return clampf(1.0 - float(left_ms) / fade, 0.0, 1.0)


## What a touch does now: "step" (add the next step: also the first, on an untouched patch), "pat" (a finished one,
## slumping: back into shape) or "none" (a finished one, standing: it just wants looking at).
static func action(steps: int, left_ms: int, cfg: Dictionary) -> String:
	if steps <= 0 or left_ms <= 0 or steps < STEPS:
		return "step"
	return "pat" if slump(left_ms, cfg) > 0.0 else "none"


## What is drawn: the number of steps, or 0 (an untouched patch) once it has gone.
static func stage(steps: int, left_ms: int) -> int:
	return clampi(steps, 0, STEPS) if left_ms > 0 else 0


## What a companion of `form` gives the snowman as it's finished (the topper's name): the spec's `toppers` map, else a
## pine sprig.
static func topper(form: String, cfg: Dictionary) -> String:
	return String((cfg.get("toppers", {}) as Dictionary).get(form, "sprig"))
