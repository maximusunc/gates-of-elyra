class_name BubbleGaze
extends RefCounted
## BOBBLEDOWN's BUBBLE-GAZING (docs/worlds/bobbledown.md): lie back on a dreaming pillow in the Pillow Dunes, and after a
## few seconds the Fizzwell's bubbles drift over you, each with a faint picture in it of what it is going to become (a
## gumdrop, a puff-tree, a bobbling...), and now and then one with your own companion in it. Only on your own screen.
##
## The pure half: how strongly it's showing (`level`, 0..1: it waits `after` s of lying still, comes up over `fade_in`
## s and goes down over `fade_out` s when you get up), when the next bubble is due, and what each one holds. No nodes.

const COMPANION := -1      # picture(): the companion's own animal

var after := 4.0
var fade_in := 5.0
var fade_out := 3.0
var every := 2.6           # s between bubbles at full strength
var max_bubbles := 7
var companion_every := 5   # every this-many-th bubble holds your companion

var level := 0.0
var _lain := 0.0
var _due := 0.0
var _count := 0            # bubbles started this lie-down


func _init(cfg: Dictionary = {}) -> void:
	after = float(cfg.get("after", after))
	fade_in = maxf(0.1, float(cfg.get("fade_in", fade_in)))
	fade_out = maxf(0.1, float(cfg.get("fade_out", fade_out)))
	every = maxf(0.3, float(cfg.get("every", every)))
	max_bubbles = int(cfg.get("max", max_bubbles))


## Advance `dt` s, lying (on a pillow) or not. Returns the level.
func step(lying: bool, dt: float) -> float:
	if lying:
		_lain += dt
		if _lain > after:
			level = minf(1.0, level + dt / fade_in)
	else:
		_lain = 0.0
		level = maxf(0.0, level - dt / fade_out)
		if level <= 0.0:
			_count = 0
			_due = 0.0
	return level


## Whether a new bubble should start now, given how many are drifting (`drifting`). Call once a frame after `step`.
func spawn_due(dt: float, drifting: int) -> bool:
	if level < 0.25 or _lain <= after or drifting >= max_bubbles:
		return false
	_due -= dt * level
	if _due > 0.0:
		return false
	_due = every
	_count += 1
	return true


## How many bubbles have started since you lay down.
func count() -> int:
	return _count


## What the n-th bubble (1-based) holds, out of `pictures` pictures: an index, or COMPANION. Spread so the same picture
## doesn't come twice running.
static func picture(n: int, pictures: int, comp_every: int = 5) -> int:
	if comp_every > 0 and n % comp_every == 3 % comp_every:
		return COMPANION
	if pictures <= 0:
		return COMPANION
	# count only the bubbles without the companion in them, so every picture comes round in turn
	var m := n
	if comp_every > 0:
		var r := 3 % comp_every
		m -= (n / comp_every) if r == 0 else ((n - r) / comp_every + 1 if n >= r else 0)
	var stride := 5 if pictures % 5 != 0 else 1
	return (m * stride) % pictures
