class_name AntFlies
extends Node3D
## The garden's butterflies (AntGarden). They go from flower to flower just ahead of you: a burst of beats, a short glide on wings held
## still, down onto a daisy, a cosmos or a poppy, and there they sit, slowly opening and closing, until they've had enough or somebody
## comes close. All of them are one drawing; the wings are bent by its shader (butterfly.gdshader), told here how far up they are.

const MANY := 6
const FAR := 19.0                       # units from you: any further and it's let go, to come from somewhere else
const SHY := 2.1                        # so near its flower and it's off
const SPEED := 2.5
const SPAN := 1.0

enum { FLYING, LANDING, SITTING }

class Fly:
	var at := Vector3.INF
	var going := Vector3.ZERO           # its velocity
	var to := Vector3.ZERO
	var doing := FLYING
	var flower: Array = []              # [foot, head, the way it faces]
	var hold := 0.0                     # how much its flower has it, 0..1
	var facing := 0.0
	var bank := 0.0
	var beat := 0.0                     # where in the beat it is, in turns
	var pace := 4.0                     # beats a second
	var beats := 4                      # left in this burst
	var glide := 0.0                    # seconds of gliding left
	var still := 0.0                    # 0 beating .. 1 wings held out
	var time := 0.0                     # since it began what it's doing
	var stay := 8.0
	var wing := 0.5
	var hind := 0.5
	var trail := 0.0
	var size := 1.0
	var grown := 0.0

var flies: Array[Fly] = []
var _garden: Node3D             # the AntGarden (not named here, so a test can have one of these by itself)
var _mm: MultiMesh
var _mat: ShaderMaterial
var _r := RandomNumberGenerator.new()
var _perches := PackedVector4Array()
var _sort: Array[float] = []


func setup(garden: Node3D, colours: Array) -> void:
	_garden = garden
	_r.seed = 21
	_mat = garden.stuff("butterfly")
	_perches.resize(8)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = shape()
	_mm.instance_count = MANY
	for i in MANY:
		var c := WorldData.to_color(colours[i % colours.size()]) if not colours.is_empty() else Color.ORANGE
		_mm.set_instance_color(i, Color.from_hsv(c.h, minf(c.s * 1.25, 1.0), c.v).srgb_to_linear())
		_sort.append(1.0 if c.s < 0.2 else (2.0 if c.h > 0.45 and c.h < 0.75 else 0.0))
		var f := Fly.new()
		f.size = _r.randf_range(0.85, 1.12)
		f.pace = _r.randf_range(3.6, 4.6)
		f.beat = _r.randf()
		flies.append(f)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = _mat
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	add_child(mi)


## `eye`: where it's all seen from; `ahead`: the way that looks. `about`: everyone who might come too close.
func step(delta: float, you: Vector3, eye: Vector3, ahead: Vector3, about: PackedVector3Array) -> void:
	for i in flies.size():
		var f := flies[i]
		f.time += delta
		if not f.at.is_finite() or Vector2(f.at.x - you.x, f.at.z - you.z).length() > FAR:
			_come(f, you, ahead)
		if f.doing == SITTING:
			_sit(f, delta, eye, you, about)
		else:
			_go(f, delta, you, eye, ahead, about)
		f.grown = minf(1.0, f.grown + delta * 1.5)
		_mm.set_instance_transform(i, _stance(f))
		_mm.set_instance_custom_data(i, Color(f.wing, f.hind, f.trail, _sort[i]))
		_perches[i] = Vector4(f.flower[0].x, f.flower[0].z, f.flower[1].y, f.hold) if not f.flower.is_empty() else Vector4.ZERO
	_mat.set_shader_parameter("perches", _perches)


# From somewhere off in the haze.
func _come(f: Fly, you: Vector3, ahead: Vector3) -> void:
	var a := atan2(ahead.x, ahead.z) + _r.randf_range(-1.3, 1.3)
	f.at = you + Vector3(sin(a), 0, cos(a)) * _r.randf_range(9.0, 14.0)
	f.at.y = _r.randf_range(3.0, 6.0)
	f.grown = 0.0
	f.hold = 0.0
	f.going = Vector3.ZERO
	_choose(f, you, ahead, true)


# Where next: mostly a flower nobody's on, somewhere ahead of you; or just a turn about in the air.
func _choose(f: Fly, you: Vector3, ahead: Vector3, flower: bool) -> void:
	f.doing = FLYING
	f.time = 0.0
	f.flower = []
	var by := you + ahead * 6.0
	if flower:
		var best := INF
		for h: Array in _garden.heads(you, 12.0):
			var foot: Vector3 = h[0]
			var near := foot.distance_to(you)
			if near < SHY + 1.2 or foot.distance_to(f.at) < 1.5 or flies.any(func(o: Fly) -> bool: return not o.flower.is_empty() and o.flower[0] == foot):
				continue
			var worth := foot.distance_to(by) + _r.randf() * 7.0
			if worth < best:
				best = worth
				f.flower = h
	if f.flower.is_empty():
		f.to = by + Vector3(_r.randf_range(-6, 6), 0, _r.randf_range(-6, 6))
		f.to.y = _r.randf_range(2.2, 5.2)
	else:
		f.to = f.flower[1]


func _shied(f: Fly, eye: Vector3, you: Vector3, about: PackedVector3Array) -> bool:
	var foot: Vector3 = f.flower[0]
	for p in about:
		if Vector2(p.x - foot.x, p.z - foot.z).length() < SHY:
			return true
	# (or its flower is about to be parted from in front of the eye)
	var on := Geometry2D.get_closest_point_to_segment(Vector2(foot.x, foot.z), Vector2(eye.x, eye.z), Vector2(you.x, you.z))
	return on.distance_to(Vector2(foot.x, foot.z)) < 1.7


func _go(f: Fly, delta: float, you: Vector3, eye: Vector3, ahead: Vector3, about: PackedVector3Array) -> void:
	if not f.flower.is_empty() and _shied(f, eye, you, about):
		_choose(f, you, ahead, false)
	var way := f.to - f.at
	var left := way.length()
	if f.flower.is_empty():
		if left < 0.8 or f.time > 7.0:
			_choose(f, you, ahead, true)
	elif f.doing == FLYING and left < 1.6:
		f.doing = LANDING
	var speed := SPEED * (clampf(left / 1.6, 0.22, 1.0) if f.doing == LANDING else 1.0)
	var want := way / maxf(left, 0.01) * speed
	if f.doing == FLYING:
		# never straight: it tumbles about on the air, and comes over a flower from above
		var k := f.time * 2.1 + f.pace * 9.0
		want += Vector3(1.3 * sin(k), 0.8 * sin(k * 1.7) + (0.7 if not f.flower.is_empty() and f.at.y < f.to.y + 0.9 else 0.0), 1.3 * cos(k * 0.83))
		# not in your face, nor between the eye and you
		var on := Geometry3D.get_closest_point_to_segment(f.at, eye, you + Vector3.UP * 0.6)
		var clear := f.at - on
		want += clear.normalized() * 5.0 * smoothstep(2.6, 0.8, clear.length())
	f.going = f.going.lerp(want, 1.0 - exp(-(7.0 if f.doing == LANDING else 2.6) * delta))
	f.at += f.going * delta
	f.at.y = maxf(f.at.y, 0.7)
	f.hold = smoothstep(1.4, 0.1, left) if f.doing == LANDING else maxf(0.0, f.hold - delta * 2.0)
	var flat := Vector2(f.going.x, f.going.z)
	if flat.length() > 0.3 and f.doing == FLYING:
		var turn := wrapf(atan2(flat.x, flat.y) - f.facing, -PI, PI)
		f.facing += turn * (1.0 - exp(-4.0 * delta))
		f.bank = lerpf(f.bank, clampf(-turn * 0.7, -0.5, 0.5), 1.0 - exp(-5.0 * delta))
	else:
		f.bank = lerpf(f.bank, 0.0, 1.0 - exp(-6.0 * delta))
	_beat(f, delta)
	if f.doing == LANDING and left < 0.07:
		f.doing = SITTING
		f.time = 0.0
		f.stay = _r.randf_range(6.0, 13.0)
		f.at = f.to
		f.going = Vector3.ZERO
		f.hold = 1.0


# Both wings of a pair go up and down together, down quicker than up. A few beats, then a glide with them held a little raised.
func _beat(f: Fly, delta: float) -> void:
	if f.glide > 0.0 and f.doing == FLYING:
		f.glide -= delta
		f.still = minf(1.0, f.still + delta * 7.0)
	else:
		f.still = maxf(0.0, f.still - delta * 9.0)
		var was := f.beat
		f.beat = fposmod(f.beat + delta * f.pace, 1.0)
		if f.beat < was:
			f.beats -= 1
			if f.beats <= 0:
				f.beats = _r.randi_range(3, 8)
				f.glide = _r.randf_range(0.25, 0.7)
	f.wing = lerpf(lift_at(f.beat), 0.30, f.still)
	f.hind = lerpf(lift_at(f.beat - 0.06) * 0.88, 0.22, f.still)
	if f.hold > 0.0:      # (coming down on a flower it beats above its petals, not through them)
		f.wing = lerpf(f.wing, maxf(f.wing, 0.35), f.hold)
		f.hind = lerpf(f.hind, maxf(f.hind, 0.35), f.hold)
	# the tips trail behind the way the wing is going
	f.trail = lerpf((lift_at(f.beat + 0.02) - lift_at(f.beat - 0.02)) * 1.6, 0.0, f.still)


## How far up its wings are, in radians, `t` (in turns) through a beat: from nearly shut over its back to well below, and back.
static func lift_at(t: float) -> float:
	t = fposmod(t, 1.0)
	var k := t / 0.42 * 0.5 if t < 0.42 else 0.5 + (t - 0.42) / 0.58 * 0.5
	return 0.42 + 0.92 * cos(k * TAU)


func _sit(f: Fly, delta: float, eye: Vector3, you: Vector3, about: PackedVector3Array) -> void:
	# open and shut, slowly, shut for longer the longer it's there
	var k := 0.5 + 0.5 * sin(f.time * 1.7 + f.pace)
	var up := lerpf(0.34, 1.42, smoothstep(0.12, 0.80, k))
	f.wing = lerpf(f.wing, up, 1.0 - exp(-7.0 * delta))
	f.hind = lerpf(f.hind, up * 0.92, 1.0 - exp(-6.0 * delta))
	f.trail = lerpf(f.trail, 0.0, 1.0 - exp(-8.0 * delta))
	f.still = 0.0
	if f.time > f.stay or _shied(f, eye, you, about):
		var from := f.at - you
		f.doing = FLYING
		f.beat = 0.0
		f.beats = 7
		f.glide = 0.0
		f.going = Vector3(from.x, 0, from.z).normalized() * 1.2 + Vector3.UP * 2.6
		_choose(f, you, (f.at - eye) * Vector3(1, 0, 1) / maxf(Vector2(f.at.x - eye.x, f.at.z - eye.z).length(), 0.1), _r.randf() < 0.5)


# Where it is and how it holds itself. Its body goes up as its wings come down, and hangs a little from them.
func _stance(f: Fly) -> Transform3D:
	var flying := 1.0 - f.hold
	var bob := (0.10 * (0.42 - f.wing) * (1.0 - f.still)) * flying
	var b := Basis(Vector3.UP, f.facing) * Basis(Vector3.BACK, f.bank) * Basis(Vector3.RIGHT, -0.30 * flying - 0.10 * (f.wing - 0.4) * flying)
	if f.hold > 0.0 and not f.flower.is_empty():
		var face: Vector3 = f.flower[2]
		b = b.slerp(Basis(Quaternion(Vector3.UP, face)) * Basis(Vector3.UP, f.facing), f.hold)
	return Transform3D(b.scaled(Vector3.ONE * f.size * SPAN * smoothstep(0.0, 1.0, f.grown)), f.at + Vector3.UP * bob)


# ------------------------------------------------------------------------------------------------ what one looks like

# Round the edge of a wing from the front, as (out from the body, forward).
const FORE := [Vector2(0.20, 0.27), Vector2(0.45, 0.50), Vector2(0.66, 0.62), Vector2(0.77, 0.58), Vector2(0.76, 0.42), Vector2(0.68, 0.24), Vector2(0.60, 0.09), Vector2(0.38, 0.0), Vector2(0.14, -0.05)]
const HIND := [Vector2(0.16, 0.05), Vector2(0.40, 0.08), Vector2(0.57, 0.0), Vector2(0.62, -0.17), Vector2(0.55, -0.34), Vector2(0.43, -0.47), Vector2(0.29, -0.53), Vector2(0.16, -0.45), Vector2(0.07, -0.26)]
const ROUND := 29
const OUT := 6

static func shape() -> ArrayMesh:
	var s := AntShapes.new()
	var dark := AntShapes.ink("#4a3830")
	var fur := AntShapes.ink("#8a6a50")
	s.ball(Vector3(0, 0.0, -0.17), Vector3(0.036, 0.036, 0.19), dark, 7, 6)
	s.ball(Vector3(0, 0.012, 0.06), Vector3(0.056, 0.060, 0.10), fur, 8, 6)
	s.ball(Vector3(0, 0.022, 0.18), Vector3(0.042, 0.042, 0.046), dark, 7, 5)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * 0.034, 0.030, 0.196), Vector3.ONE * 0.020, AntShapes.ink("#0c080a"), 5, 4)
		s.wire([Vector3(side * 0.015, 0.05, 0.20), Vector3(side * 0.07, 0.13, 0.33), Vector3(side * 0.14, 0.17, 0.44)], 0.006, dark, 3)
		s.ball(Vector3(side * 0.145, 0.172, 0.452), Vector3.ONE * 0.017, dark, 5, 4)
		for k in 2:
			s.wire([Vector3(side * 0.03, -0.02, 0.09 - 0.08 * k), Vector3(side * 0.09, -0.03, 0.11 - 0.10 * k), Vector3(side * 0.11, -0.10, 0.12 - 0.12 * k)], 0.006, dark, 3)
		_wing(s, side, FORE, Vector2(0.02, 0.10), 0.012, 1.0)
		_wing(s, side, HIND, Vector2(0.02, 0.0), 0.0, 2.0)
	return s.mesh()


static func _wing(s: AntShapes, side: float, edge: Array, root: Vector2, up: float, kind: float) -> void:
	var first := s.at.size()
	for r in OUT:
		var out := pow(float(r) / (OUT - 1), 0.85)
		for k in ROUND:
			var t := k / (ROUND - 1.0)
			var x := t * (edge.size() - 1)
			var i := mini(int(x), edge.size() - 2)
			var p: Vector2 = (edge[i] as Vector2).cubic_interpolate(edge[i + 1], edge[maxi(i - 1, 0)], edge[mini(i + 2, edge.size() - 1)], x - i)
			p = root.lerp(p * (1.0 + 0.012 * cos(t * 7.0 * TAU)), out)
			s.vertex(Vector3(side * p.x, up, p.y), Color.WHITE, Vector2(t, out))
	s.grid(first, ROUND, OUT)
	for i in range(first, s.at.size()):
		s.kind[i] = Vector2(kind, side)
