class_name GlowCalm
extends RefCounted
## How still it is where people are, and so how brightly Nocthollow glows there (the glowing look, docs/world-mediums-design.md). While somebody walks, the
## plants round them are dark; once they've stopped the light comes up over about five seconds, spreading outward from them, and goes out at once as they
## walk on. What they walk right up to also shuts and shrinks back (`fold_at`), and opens again behind them or once they are still. Everybody near counts, friends as much as you: somebody hurrying past dims what's round them, and people who go quiet together let the whole
## place bloom. It's worked out from where people are, which every screen already knows, so all screens agree and nothing is sent.
##
## Each person has two dials (0 walking, 1 long still): `near`, how it is at their feet, and `far`, the same `LAG` seconds later, for the light `REACH`
## away. A place's level is a blend of the two by how far off it is. The plants' shader does that sum itself (`level_at` is its twin, held to by the tests
## and used for whatever isn't drawn by it). Pure.

const WAIT := 0.5          # still this long before anything happens
const RISE := 4.5          # seconds to come up
const FALL := 0.5          # and to go out: at once, nearly
const LAG := 2.4           # how much later it reaches REACH away
const REACH := 350.0
const NEAR := 170.0        # how far a person counts (a bell-shaped falling off)
const FLAT := 0.72         # the ground is seen aslant: a step up the screen is further than it looks
const NOBODY := 0.04       # keeps a place nobody is near dim
const MOVING := 9.0        # px/s
const SHY := 60.0          # how near a person walks before a plant shuts (each has its own mind about it)
const SHY_PET := 26.0      # ...and an animal

var _people: Dictionary = {}      # id -> { at, still, near, far, quick, slow }


## Somebody (by any id) is at `at` now. dt: since they were last told of. Returns their dials and where the light under their feet trails to:
## { at, near, far, quick, slow }.
func walk(id: Variant, at: Vector2, dt: float) -> Dictionary:
	var p: Dictionary = _people.get(id, {})
	if p.is_empty() or (p["at"] as Vector2).distance_to(at) > 200.0:      # (new here, or carried somewhere by a doorway)
		p = { "at": at, "still": 0.0, "near": 0.0, "far": 0.0, "quick": at, "slow": at, "pace": 0.0 }
		_people[id] = p
	if dt <= 0.0:
		return p
	var pace: float = (p["at"] as Vector2).distance_to(at) / dt
	p["pace"] = lerpf(p["pace"], pace, 1.0 - exp(-dt * 8.0))              # (a friend is drawn in little steps)
	p["at"] = at
	if p["pace"] > MOVING:
		p["still"] = 0.0
		p["near"] = move_toward(p["near"], 0.0, dt / FALL)
		p["far"] = move_toward(p["far"], 0.0, dt / FALL)
	else:
		p["still"] += dt
		if p["still"] > WAIT:
			p["near"] = move_toward(p["near"], 1.0, dt / RISE)
		if p["still"] > WAIT + LAG:
			p["far"] = move_toward(p["far"], 1.0, dt / RISE)
	p["quick"] = (p["quick"] as Vector2).lerp(at, 1.0 - exp(-dt / 0.55))
	p["slow"] = (p["slow"] as Vector2).lerp(at, 1.0 - exp(-dt / 2.4))
	return p


## Forget everybody but these.
func keep(ids: Array) -> void:
	for id in _people.keys():
		if not ids.has(id):
			_people.erase(id)


func people() -> Array:
	return _people.values()


## How far shut a plant at `at` is, 0 open .. 1 shut. own: its own mind, 0..1 (how near it lets people come, how soon it trusts them again).
## (fold_at in assets/glow_light.gdshaderinc is its twin.)
static func fold_at(at: Vector2, who: Array, own: float, shy: float = SHY) -> float:
	var most := 0.0
	for p: Dictionary in who:
		var a := at - (p["at"] as Vector2)
		var b := (p["slow"] as Vector2) - (p["at"] as Vector2)
		a.y /= FLAT
		b.y /= FLAT
		var t := clampf(a.dot(b) / maxf(b.length_squared(), 0.01), 0.0, 1.0)
		var close := exp(-(a - b * t).length_squared() / (shy * shy)) * (1.0 - 0.8 * t)
		var trust := smoothstep(0.10 + 0.3 * own, 0.45 + 0.3 * own, p["near"])
		most = maxf(most, smoothstep(0.30 + 0.25 * own, 0.52 + 0.25 * own, close) * (1.0 - trust))
	return most


## How still it is at `at`, 0..1: everybody near, each counting for as much as they are near.
static func level_at(at: Vector2, who: Array) -> float:
	var sum := 0.0
	var all := NOBODY
	for p: Dictionary in who:
		var d := at - (p["at"] as Vector2)
		d.y /= FLAT
		var r := d.length()
		var w := exp(-r * r / (2.0 * NEAR * NEAR))
		sum += w * smoothstep(0.0, 1.0, lerpf(p["near"], p["far"], minf(r / REACH, 1.0)))
		all += w
	return sum / all
