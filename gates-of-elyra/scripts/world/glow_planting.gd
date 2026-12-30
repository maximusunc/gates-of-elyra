class_name GlowPlanting
extends RefCounted
## What grows where in the glowing Nocthollow, worked out a square of ground at a time as somebody comes near it (GlowWood), since the whole world holds some
## 25,000 plants. The same square always comes out the same, on every screen, and squares meet without a seam: each spot's plant hangs only on where it is.
##
## It grows everywhere but in the water, on the ways people walk, and close round what's already there. A plant is [kind (GlowWood's KINDS), which of its
## pictures, where, colour, size, how bright, mirrored].
##
## A world's regions each say what GROWS there (the spec's `regions[].grows`: { mix: { kind: share }, hues: [colours], cover, bright, small: how low it keeps }),
## and run into one another raggedly, over about WANDER px. Outside them all, or with none, it's the usual mix. Pure.

const SIDE := 256.0
const ACROSS := 22.0          # one plant to a spot this wide and deep, shoved about a little
const DOWN := 16.5
const COVER := 0.9            # about a tenth of the spots are left bare, so there's room between them
const WANDER := 90.0          # how raggedly one region's plants run into the next's
const USUAL := { "leafy": 0.30, "frond": 0.28, "grass": 0.30, "cups": 0.12 }
const BITS := 46              # clumps of tiny night flowers in the moss, a square

const TEAL := Color(0.10, 1.0, 0.72)
const PINK := Color(1.0, 0.16, 0.62)
const BLUE := Color(0.18, 0.42, 1.0)
const GOLD := Color(1.0, 0.62, 0.16)
const VIOLET := Color(0.52, 0.26, 1.0)

var ponds: Array = []         # [centre, radius]
var ways: Array = []          # chains of points people walk along
var _hues: Array[Color] = []
var _regions: Array = []      # { box, upto: [[kind, share so far]], hues, cover, bright, small }
var _usual: Dictionary = {}
var _clear: Dictionary = {}   # Vector2i -> [[where, how far round it nothing grows]], for every square it reaches near to
var _steps: Dictionary = {}   # Vector2i -> [[from, to]], the ways' lengths, the same


## Nothing grows this near to `at`.
func keep_clear(at: Vector2, how_far: float) -> void:
	_note(_clear, Rect2(at, Vector2.ZERO).grow(how_far), [at, how_far])


func set_ways(chains: Array) -> void:
	ways = chains
	_steps.clear()
	for w: Array in ways:
		for i in w.size() - 1:
			_note(_steps, Rect2(w[i], Vector2.ZERO).expand(w[i + 1]).grow(1.0), [w[i], w[i + 1]])


## Write something down for every square within 120 px of where it is.
static func _note(by_square: Dictionary, box: Rect2, what: Array) -> void:
	var wide := box.grow(120.0)
	for y in range(floori(wide.position.y / SIDE), floori(wide.end.y / SIDE) + 1):
		for x in range(floori(wide.position.x / SIDE), floori(wide.end.x / SIDE) + 1):
			var sq := Vector2i(x, y)
			if not by_square.has(sq):
				by_square[sq] = []
			by_square[sq].append(what)


func set_regions(list: Array) -> void:
	_regions.clear()
	for r: Dictionary in list:
		if r.has("grows"):
			var a := Vector2(r["min"][0], r["min"][1])
			_regions.append(_read(r["grows"], Rect2(a, Vector2(r["max"][0], r["max"][1]) - a)))


func _read(g: Dictionary, box: Rect2) -> Dictionary:
	var mix: Dictionary = g.get("mix", USUAL)
	var upto: Array = []
	var sum := 0.0
	for kind: String in mix:
		sum += float(mix[kind])
		upto.append([kind, sum])
	for u: Array in upto:
		u[1] /= sum
	var hues: Array[Color] = []
	for c: Array in g.get("hues", []):
		hues.append(Color(c[0], c[1], c[2]))
	return { "box": box, "upto": upto, "hues": _hues if hues.is_empty() else hues, "cover": float(g.get("cover", COVER)), "bright": float(g.get("bright", 1.0)),
		"small": float(g.get("small", 1.0)) }


## What a spot is like: the region it's in, or near enough to.
func _like(p: Vector2, near: Array) -> Dictionary:
	if near.is_empty():
		return _usual
	var q := p + Vector2(sin(p.y * 0.021 + 1.3) + 0.6 * sin(p.y * 0.057 + p.x * 0.013), sin(p.x * 0.019) + 0.6 * sin(p.x * 0.051 - p.y * 0.017 + 2.0)) * WANDER * 0.6
	for r: Dictionary in near:
		if (r["box"] as Rect2).has_point(q):
			return r
	return _usual


func _init() -> void:
	_hues = [_mix(TEAL, 0.55, BLUE, 0.45), _mix(VIOLET, 0.8, BLUE, 0.3), _mix(TEAL, 0.9, TEAL, 0.0), _mix(PINK, 0.6, VIOLET, 0.5), _mix(BLUE, 0.8, TEAL, 0.25)]
	_usual = _read({}, Rect2())


static func _mix(a: Color, ka: float, b: Color, kb: float) -> Color:
	return Color(a.r * ka + b.r * kb, a.g * ka + b.g * kb, a.b * ka + b.b * kb)


## How far from the water's edge a place is, px: below 0 it's in it. Ponds that touch run together. (assets/glow_map.gdshader is its twin.)
func shore(p: Vector2, near: Array = ponds) -> float:
	var d := 1e6
	for q: Array in near:
		var e := p.distance_to(q[0]) - float(q[1])
		var h := clampf(0.5 + 0.5 * (e - d) / 46.0, 0.0, 1.0)
		d = lerpf(e, d, h) - 46.0 * h * (1.0 - h)
	return d + 7.0 * sin(p.x * 0.031 + p.y * 0.017) + 4.0 * sin(p.x * 0.083 - p.y * 0.05 + 1.3)


## A number of its own for a place, 0..1.
static func shuffled(at: Vector2) -> float:
	return fposmod(sin(floorf(at.x) * 12.99 + floorf(at.y) * 78.23) * 437.58, 1.0)


static func way_off(p: Vector2, segments: Array) -> float:
	var best := 1e6
	for s: Array in segments:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])))
	return best


## What grows in square `at`: { plants (stand up), bits (lie in the moss) }.
func square(at: Vector2i) -> Dictionary:
	var box := Rect2(Vector2(at) * SIDE, Vector2.ONE * SIDE)
	var wide := box.grow(120.0)
	var water: Array = ponds.filter(func(q: Array) -> bool: return wide.grow(60.0 + float(q[1])).has_point(q[0]))
	var segments: Array = _steps.get(at, [])
	var about: Array = _clear.get(at, [])
	var near: Array = _regions.filter(func(r: Dictionary) -> bool: return (r["box"] as Rect2).intersects(wide))
	var plants: Array = []
	var rng := RandomNumberGenerator.new()
	for j in range(ceili(box.position.y / DOWN), ceili(box.end.y / DOWN)):
		var shift := 0.25 if posmod(j, 2) == 0 else -0.25
		for i in range(ceili(box.position.x / ACROSS - shift), ceili(box.end.x / ACROSS - shift)):
			rng.seed = hash(Vector2i(i, j))
			var p := Vector2((i + shift) * ACROSS + rng.randf_range(-6.0, 6.0), j * DOWN + rng.randf_range(-4.0, 4.0))
			var d := shore(p, water) if not water.is_empty() else 1e6
			if d < 13.0:
				if d > -12.0 and d < 1.0 and sin(p.x * 0.045) + 0.5 * sin(p.x * 0.021 + 2.0) > -0.1 and rng.randf() < 0.55:
					plants.append(["reeds", rng.randi(), p, TEAL if rng.randf() < 0.75 else BLUE, rng.randf_range(0.75, 1.1), rng.randf_range(1.3, 1.9), rng.randf() < 0.5])
				continue
			var like := _like(p, near)
			if rng.randf() > float(like["cover"]):
				continue
			var off := way_off(p, segments)
			if off < 26.0:
				continue
			var blocked := false
			for q: Array in about:
				var v := p - (q[0] as Vector2)
				v.y /= 0.8
				if v.length_squared() < float(q[1]) * float(q[1]):
					blocked = true
					break
			if blocked:
				continue
			var hues: Array[Color] = like["hues"]
			var c := hues[posmod(int(hues.size() * (0.5 + 0.48 * sin(p.x * 0.0125 + p.y * 0.009 + 1.0) * cos(p.y * 0.016 - p.x * 0.004) + rng.randf_range(-0.14, 0.14))), hues.size())]
			var small := lerpf(0.62, 1.0, smoothstep(40.0, 72.0, off)) if not segments.is_empty() else 1.0       # (low beside the way, so nobody's lost behind them)
			var clump := 0.5 + 0.5 * sin(p.x * 0.019 + 2.0 * sin(p.y * 0.013)) * sin(p.y * 0.027 + 1.5 * sin(p.x * 0.011 + 1.0))
			var bright := float(like["bright"]) * rng.randf_range(0.65, 1.1) * lerpf(0.35, 1.25, clump)                                # (deep shade between the clumps)
			var k := rng.randf()
			var kind := ""
			for u: Array in like["upto"]:
				kind = u[0]
				if k < float(u[1]):
					break
			small *= float(like["small"])
			plants.append([kind, rng.randi(), p, c, small * rng.randf_range(0.85, 1.12), bright, rng.randf() < 0.5])
	var bits: Array = []
	rng.seed = hash(at) ^ 0x61
	for _i in BITS:
		var p := box.position + Vector2(rng.randf(), rng.randf()) * SIDE
		if not water.is_empty() and shore(p, water) < 14.0:
			continue
		var like := _like(p, near)
		var c: Color = like["hues"][rng.randi() % like["hues"].size()] if not is_same(like, _usual) and rng.randf() < 0.7 else [TEAL, TEAL, PINK, VIOLET, GOLD, BLUE][posmod(int((sin(p.x * 0.012) + cos(p.y * 0.017) + 2.0 + rng.randf() * 2.0) * 1.2), 6)]
		bits.append(["bits", rng.randi(), p, c, rng.randf_range(0.8, 1.2), rng.randf_range(0.5, 1.1), rng.randf() < 0.5])
	return { "plants": plants, "bits": bits }
