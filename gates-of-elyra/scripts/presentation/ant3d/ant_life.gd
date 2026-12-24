class_name AntLife
extends Node3D
## The small lively things in the garden (AntGarden): butterflies overhead, the ants carrying the picnic home, tea leaves going round,
## dandelion seeds on the wind, and the watering can's rain, each drop as big as your head. What they do is worked out by the world's own
## director (mechanics/worlds/thimblewick.gd) and only read here; the butterflies are their own.

const PX := 32.0
const TEA_UP := 0.56

var _garden: AntGarden
var _tw: Node                        # the world's director, or null
var _flies: MultiMesh
var _wander: Array = []              # [at, toward, how fast]
var _ants: MultiMesh
var _crumbs: MultiMesh
var _leaves: MultiMesh
var _seeds: MultiMesh
var _drops: MultiMesh
var _crowns: MultiMesh
var _t := 0.0
var _r := RandomNumberGenerator.new()


func setup(garden: AntGarden, tw: Node, colours: Array) -> void:
	_garden = garden
	_tw = tw
	_r.seed = 21
	var small := garden.stuff("small")
	_flies = _many(_butterfly(), small, 6)
	for i in 6:
		_wander.append([Vector3(INF, 0, 0), Vector3.ZERO, _r.randf_range(0.9, 1.5)])
		_flies.set_instance_color(i, Color(WorldData.to_color(colours[i % colours.size()]) if not colours.is_empty() else Color.WHITE).srgb_to_linear())
		_flies.set_instance_custom_data(i, Color(_r.randf_range(13, 19), _r.randf() * TAU, 1.0, 0))
	_flies.visible_instance_count = 6
	if tw == null:
		return
	_ants = _many(_ant(), small, 40)
	var s := AntShapes.new()
	s.ball(Vector3(0, 0.42, 0.10), Vector3(0.15, 0.12, 0.13), AntShapes.ink("#eec070"), 7, 5, 0.4, _r)
	_crumbs = _many(s.mesh(), small, 40)
	_leaves = _many(_leaf(), small, 64)
	_seeds = _many(_seed(), small, 120)
	var wet := garden.stuff("wet")
	var d := AntShapes.new()
	d.turned([[0.0, -0.17, Color.WHITE], [0.10, -0.13, Color.WHITE], [0.15, -0.02, Color.WHITE], [0.12, 0.10, Color.WHITE], [0.04, 0.26, Color.WHITE], [0.0, 0.36, Color.WHITE]], 10)
	_drops = _many(d.mesh(), wet, 110)
	var c := AntShapes.new()
	c.turned([[0.10, 0.0, Color.WHITE], [0.26, 0.10, Color.WHITE], [0.36, 0.30, Color.WHITE], [0.42, 0.34, Color.WHITE]], 14)
	_crowns = _many(c.mesh(), wet, 60)


func _many(mesh: Mesh, mat: Material, most: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true      # (with custom data and no colours, this renderer draws them all black)
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = most
	for i in most:
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(9.0, i * 1.7, 1.0, 0))
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	add_child(mi)
	return mm


func step(delta: float, you: Vector2) -> void:
	_t += delta
	_fly(delta, Vector3(you.x / PX, 0, you.y / PX))
	if _tw == null or not is_instance_valid(_tw):
		return
	if _tw._ants != null:
		var ants: Array = _tw._ants.ants
		var carrying := 0
		_ants.visible_instance_count = mini(ants.size(), 40)
		for i in _ants.visible_instance_count:
			var way: Vector2 = ants[i]["dir"]
			var where := Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), _at(ants[i]["pos"], 0.06))
			_ants.set_instance_transform(i, where)
			if ants[i]["carrying"]:
				_crumbs.set_instance_transform(carrying, where)
				carrying += 1
		_crumbs.visible_instance_count = carrying
	if _tw._leaves != null:
		var pts: Array = _tw._leaves.pts
		_leaves.visible_instance_count = mini(pts.size(), 64) if not pts.is_empty() and (pts[0] as Vector2).distance_to(you) < 700.0 else 0
		for i in _leaves.visible_instance_count:
			_leaves.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -float(_tw._leaves.rot) - i * 1.9), _at(pts[i], TEA_UP + 0.012 + 0.0004 * i)))
	if _tw._seeds != null:
		var seeds: Array = _tw._seeds.seeds
		var n := 0
		for s in seeds:
			if n < 120 and float(s["alpha"]) > 0.05:
				var size := 0.55 * float(s["alpha"])
				_seeds.set_instance_transform(n, Transform3D(Basis(Vector3.UP, n * 2.4).rotated(Vector3.FORWARD, 0.25 * sin(_t * 1.3 + n)).scaled(Vector3.ONE * size), _at(s["pos"], float(s["lift"]) / PX + 0.35)))
				n += 1
		_seeds.visible_instance_count = n
	_rain()


func _rain() -> void:
	var rain: Node2D = _tw._rain
	var up := 0
	var down := 0
	if rain != null and rain.visible:
		for set_ in [[rain.drops, 9.0, 1.0], [rain.drips, 1.9, 0.6]]:
			for d in set_[0]:
				var h := float(d["h"])
				if h > 0.0:
					if up < 110:
						_drops.set_instance_transform(up, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * set_[2]), _at(d["pos"], h * set_[1] + 0.2)))
						_drops.set_instance_custom_data(up, Color(0, 0, 0, 0))
						up += 1
				elif down < 60:
					var k := clampf(float(d["splash"]), 0.0, 1.0)
					_crown(down, d["pos"], k, set_[2])
					down += 1
		if rain.wet_at != Vector2.INF and down < 60:
			_crown(down, rain.wet_at, fposmod(_t * 1.7, 1.0), 0.8)
			down += 1
	_drops.visible_instance_count = up
	_crowns.visible_instance_count = down
	var shade := Vector4.ZERO
	if rain != null and rain.visible and rain.shadow >= 0.0:
		var bed: Rect2 = rain.bed
		shade = Vector4((bed.position.x + bed.size.x * rain.shadow) / PX, bed.get_center().y / PX, 9.0, 0.72)
	_garden.shade(shade)


func _crown(i: int, at: Vector2, k: float, size: float) -> void:
	_crowns.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.6 + 1.5 * k, 0.5 + 1.9 * sin(k * PI), 0.6 + 1.5 * k) * size), _at(at, 0.0)))
	_crowns.set_instance_custom_data(i, Color(maxf(k, 0.02), 0, 0, 0))


## Six of them, always somewhere just ahead of you, from flower to flower.
func _fly(delta: float, you: Vector3) -> void:
	for i in _wander.size():
		var w: Array = _wander[i]
		var at: Vector3 = w[0]
		if not at.is_finite() or Vector2(at.x - you.x, at.z - you.z).length() > 17.0:
			var a := _r.randf() * TAU
			at = you + Vector3(cos(a) * 9.0, _r.randf_range(2.0, 4.5), sin(a) * 9.0)
			w[1] = at
		if at.distance_to(w[1]) < 0.5:
			w[1] = you + Vector3(_r.randf_range(-8, 8), _r.randf_range(1.6, 4.8), _r.randf_range(-8, 8))
		var way: Vector3 = (w[1] as Vector3) - at
		at += (way.normalized() + Vector3(0.7 * sin(_t * 1.9 + i * 2.0), 0.8 * sin(_t * 3.1 + i), 0.7 * cos(_t * 1.6 + i))) * float(w[2]) * delta
		w[0] = at
		_flies.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(way.x, way.z) + 0.4 * sin(_t * 1.9 + i)) * Basis(Vector3.RIGHT, -0.3), at))


static func _at(p: Vector2, up: float) -> Vector3:
	return Vector3(p.x / PX, up, p.y / PX)


# ------------------------------------------------------------------------------------------------ what they look like

static func _moves(s: AntShapes, first: int, what: float, way: float) -> void:
	for i in range(first, s.at.size()):
		s.kind[i] = Vector2(what, way)


static func _butterfly() -> ArrayMesh:
	var s := AntShapes.new()
	var dark := AntShapes.ink("#3a2c2a")
	s.ball(Vector3.ZERO, Vector3(0.045, 0.045, 0.22), dark, 7, 5)
	for side in [-1.0, 1.0]:
		s.wire([Vector3(0, 0.02, 0.2), Vector3(side * 0.05, 0.10, 0.32), Vector3(side * 0.09, 0.13, 0.42)], 0.007, dark, 3)
		var first := s.at.size()
		for wing in [[0.16, 0.42, 0.10, 0.0], [-0.13, 0.32, -0.16, -0.01]]:
			var mid := s.vertex(Vector3(side * 0.02, wing[3], wing[0] * 0.5), Color(0.8, 0.8, 0.8, 0.9))
			for k in 11:
				var a := TAU * k / 10.0
				s.vertex(Vector3(side * (wing[1] * 0.52 + cos(a) * wing[1] * 0.50), wing[3], wing[0] + wing[2] * 0.5 + sin(a) * wing[1] * 0.46), Color(1, 1, 1, 0.9) if k % 3 else Color(0.35, 0.28, 0.3, 0.7))
			for k in 10:
				s.order.append_array([mid, mid + 1 + k, mid + 2 + k])
		_moves(s, first, 1.0, side)
	return s.mesh()


static func _ant() -> ArrayMesh:
	var s := AntShapes.new()
	var c := AntShapes.ink("#a04a2a")
	var dark := AntShapes.ink("#6a2c22")
	s.ball(Vector3(0, 0.20, -0.26), Vector3(0.12, 0.11, 0.17), dark, 9, 7)
	s.ball(Vector3(0, 0.20, -0.02), Vector3(0.065, 0.07, 0.12), c, 8, 6)
	s.ball(Vector3(0, 0.24, 0.18), Vector3(0.10, 0.09, 0.10), c, 9, 7)
	for side in [-1.0, 1.0]:
		s.ball(Vector3(side * 0.075, 0.27, 0.23), Vector3.ONE * 0.025, AntShapes.ink("#0a0608"), 5, 4)
		s.wire([Vector3(side * 0.04, 0.30, 0.25), Vector3(side * 0.10, 0.40, 0.32), Vector3(side * 0.13, 0.36, 0.44)], 0.010, dark, 4)
		for k in 3:
			var z := 0.05 - 0.09 * k
			var first := s.at.size()
			s.wire([Vector3(side * 0.05, 0.18, z), Vector3(side * 0.17, 0.25, z + 0.05 - 0.05 * k), Vector3(side * 0.24, 0.0, z + 0.12 - 0.12 * k)], 0.014, dark, 4)
			_moves(s, first, 2.0, PI * float((k + (1 if side > 0.0 else 0)) % 2))
			for i in range(first, s.at.size()):
				s.uv[i] = Vector2(0, clampf(s.at[i].y / 0.2, 0.0, 1.0))
	return s.mesh()


static func _leaf() -> ArrayMesh:
	var s := AntShapes.new()
	var first := s.at.size()
	s.turned([[0.15, 0.0, AntShapes.ink("#f0d9a8")], [0.0, 0.0, AntShapes.ink("#f0d9a8")]], 12)
	s.move(first, Transform3D.IDENTITY)
	var c := AntShapes.ink("#4f5a26")
	var mid := s.vertex(Vector3(0, 0.02, 0), AntShapes.ink("#9a9a4c"))
	for k in 9:
		var a := TAU * k / 8.0
		s.vertex(Vector3(sin(a) * 0.055, 0.012, cos(a) * 0.13), c)
	for k in 8:
		s.order.append_array([mid, mid + 2 + k, mid + 1 + k])
	return s.mesh()


static func _seed() -> ArrayMesh:
	var s := AntShapes.new()
	s.ball(Vector3(0, -0.42, 0), Vector3(0.035, 0.09, 0.035), AntShapes.ink("#6d4c2c"), 6, 5)
	s.wire([Vector3(0, -0.36, 0), Vector3.ZERO], 0.010, AntShapes.ink("#d8ccb0"), 3)
	for k in 14:
		var a := TAU * k / 14.0
		var up := 0.18 + 0.12 * (k % 2)
		s.wire([Vector3.ZERO, Vector3(cos(a) * 0.17, up * 0.8, sin(a) * 0.17), Vector3(cos(a) * 0.30, up, sin(a) * 0.30)], 0.006, AntShapes.ink("#fbf6ff", 0.8), 3)
	return s.mesh()
