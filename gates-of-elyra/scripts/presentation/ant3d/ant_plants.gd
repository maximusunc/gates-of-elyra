class_name AntPlants
extends RefCounted
## What grows in the garden (AntGarden), a few of each kind. Sizes are in the model's units: you're about 0.85 tall.


static func all() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 41
	var out := { "grass": [], "clover": [], "daisy": [], "cosmos": [], "dandelion": [], "low": [], "poppy": [], "foxglove": [], "bluebell": [] }
	for i in 4:
		out["grass"].append(_tuft(r, 5 + i % 2, 2.6, 5.4, 0.36, 8))
	for i in 3:
		out["low"].append(_tuft(r, 4, 0.5, 1.5, 0.12, 5))
		out["clover"].append(_clover(r))
	out["daisy"] = [_flower(r, 17, 0.62, 0.20, AntShapes.ink("#f4f0ff", 0.75), 4.3), _flower(r, 19, 0.56, 0.17, AntShapes.ink("#ffe9f6", 0.75), 3.3)]
	out["cosmos"] = [_flower(r, 8, 0.92, 0.66, AntShapes.ink("#e14fb4", 0.9), 5.0), _flower(r, 8, 0.80, 0.60, AntShapes.ink("#8b4be0", 0.9), 3.9)]
	out["dandelion"] = [_dandelion(r)]
	out["poppy"] = [_poppy(r, 4.4), _poppy(r, 3.4)]
	out["foxglove"] = [_foxglove(r, 6.6), _foxglove(r, 5.2)]
	out["bluebell"] = [_bluebell(r, 3.4), _bluebell(r, 2.7)]
	return out


## The great sunflowers: a landmark each, seen over everything.
static func sunflower(long: Color, low: Color) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var s := AntShapes.new()
	var top := Vector3(-0.8, 13.0, 0.9)
	s.stem(top, Vector3(0.35, 0, -0.2), 0.36, AntShapes.ink("#2d5a2c", 0.1), AntShapes.ink("#5f9a3c", 0.25), 14)
	var face := Vector3(-0.50, 0.42, 0.62).normalized()
	s.dome(top - face * 0.35, -face, 1.0, 0.7, AntShapes.ink("#4c8a35", 0.1), AntShapes.PLAIN, 14, 4)
	s.petals(top - face * 0.10, face, 21, 1.75, 0.66, 0.10, low, 1.25)
	s.petals(top, face, 19, 1.45, 0.60, 0.34, long, 1.20)
	s.dome(top + face * 0.02, face, 1.45, 0.42, AntShapes.ink("#5a2f14"), AntShapes.MIDDLE, 26, 7)
	for k in 7:
		var up := 0.12 + 0.105 * k
		var a := k * 2.4 + r.randf_range(-0.3, 0.3)
		var from := top * up + Vector3(0.35, 0, -0.2) * 4.0 * up * (1.0 - up)
		s.leaflet(from, a, 2.6 - k * 0.16, 0.35, AntShapes.ink("#2c7a2e", 0.9), AntShapes.ink("#4b9c38", 1.0))
	return s.mesh()


static func _poppy(r: RandomNumberGenerator, tall: float) -> ArrayMesh:
	var s := AntShapes.new()
	var top := Vector3(r.randf_range(-0.3, 0.3), tall, r.randf_range(-0.3, 0.3))
	s.stem(top, Vector3(-0.18, 0, 0.12), 0.055, AntShapes.ink("#2f5b33", 0.1), AntShapes.ink("#6a9a4a", 0.3), 9)
	var face := Vector3(-0.35, 0.86, 0.36).normalized()
	s.petals(top, face, 4, 0.86, 1.25, 0.62, AntShapes.ink("#e2281f", 1.0), 0.05)
	s.petals(top - face * 0.03, face, 4, 0.98, 1.20, 0.46, AntShapes.ink("#c81c1c", 1.0), 0.04)
	s.ball(top + face * 0.16, Vector3(0.15, 0.17, 0.15), AntShapes.ink("#2c3a24"), 9, 6)
	for i in 16:
		var a := TAU * i / 16.0
		var side := face.cross(Vector3.RIGHT).normalized().rotated(face, a)
		s.wire([top + face * 0.05, top + side * 0.20 + face * 0.18, top + side * 0.27 + face * 0.24], 0.012, AntShapes.ink("#1d1420"), 3)
	for k in 3:
		s.blade(top * (0.10 + 0.13 * k), r.randf() * TAU, 1.3, 0.22, 0.8, AntShapes.ink("#3a6d3c", 0.5), AntShapes.ink("#5a9650", 0.85), 6)
	return _with_head(s, top + face * 0.36, face)


## A bell hanging from `from`, its mouth toward `way`.
static func _bell(s: AntShapes, from: Vector3, way: Vector3, long: float, wide: float, c: Color, mouth: Color) -> void:
	var first := s.at.size()
	s.turned([[wide * 0.25, 0.0, c], [wide * 0.62, long * 0.18, c], [wide * 0.80, long * 0.72, c.lerp(mouth, 0.3)], [wide * 1.12, long, mouth]], 7)
	s.move(first, Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), from))


static func _foxglove(r: RandomNumberGenerator, tall: float) -> ArrayMesh:
	var s := AntShapes.new()
	var top := Vector3(r.randf_range(-0.35, 0.35), tall, r.randf_range(-0.35, 0.35))
	s.stem(top, Vector3(0.10, 0, 0.08), 0.10, AntShapes.ink("#2d5a30", 0.1), AntShapes.ink("#79a850", 0.3), 10)
	var n := 17
	for k in n:
		var t := float(k) / (n - 1)
		var at_ := top * lerpf(0.44, 0.97, t)
		var a := k * 2.39996
		var out := Vector3(cos(a), lerpf(-0.75, -0.15, t), sin(a))
		_bell(s, at_ + Vector3(cos(a), 0, sin(a)) * 0.07, out, lerpf(0.78, 0.22, t), lerpf(0.24, 0.08, t), AntShapes.ink("#a53bb4", 0.9).lerp(AntShapes.ink("#8fae5c", 0.8), smoothstep(0.75, 1.0, t)), AntShapes.ink("#eeb6ea", 1.0))
	for k in 5:
		s.leaflet(top * (0.03 + 0.05 * k), k * 2.4, 1.35 - 0.12 * k, 0.45, AntShapes.ink("#2f7336", 0.85), AntShapes.ink("#4c9444", 0.95))
	return s.mesh()


static func _bluebell(r: RandomNumberGenerator, tall: float) -> ArrayMesh:
	var s := AntShapes.new()
	var a := r.randf() * TAU
	var over := Vector3(cos(a), 0, sin(a))
	var pts := PackedVector3Array()
	var w := PackedFloat32Array()
	for i in 11:
		var t := i / 10.0
		pts.append(Vector3.UP * tall * sin(t * PI * 0.60) + over * tall * 0.42 * t * t)
		w.append(0.06 * (1.0 - 0.6 * t))
	s.tube(pts, w, AntShapes.ink("#2c5e3a", 0.1), AntShapes.ink("#5b6aa8", 0.3))
	for k in 8:
		var i := 4 + k * 6 / 7
		var side := over.cross(Vector3.UP) * (0.16 if k % 2 else -0.16)
		var from := pts[mini(i, 10)] + side * 0.5 + over * 0.05
		_bell(s, from, Vector3.DOWN + side * 1.6 + over * 0.3, 0.44 - 0.02 * k, 0.17, AntShapes.ink("#4a55d8", 0.95), AntShapes.ink("#93a4ff", 1.0))
	for k in 5:
		s.blade(Vector3.ZERO, a + 1.0 + k * 1.3, tall * r.randf_range(0.55, 0.85), 0.20, 0.55, AntShapes.ink("#2f6d3c", 0.5), AntShapes.ink("#3f8f42", 0.85), 7)
	return s.mesh()


## A dandelion's clock by itself, on the bit of stem it came away with: lying about, or in your hand.
static func clock() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	return _dandelion(r, Vector3(0.05, 1.0, 0.02), 44)


static func _tuft(r: RandomNumberGenerator, blades: int, least: float, most: float, wide: float, rows := 9) -> ArrayMesh:
	var s := AntShapes.new()
	var turn := r.randf() * TAU
	for i in blades:
		turn += TAU / blades + r.randf_range(-0.4, 0.4)
		var foot := Vector3(cos(turn), 0, sin(turn)) * wide * r.randf_range(0.2, 0.6)
		var green: Color = [AntShapes.ink("#2f7d22", 0.75), AntShapes.ink("#3f9226", 0.85), AntShapes.ink("#267334", 0.7)][r.randi() % 3]
		s.blade(foot, turn, r.randf_range(least, most), wide * r.randf_range(0.75, 1.1), r.randf_range(0.12, 0.62), AntShapes.ink("#3a7a38", 0.45), green, rows)
	return s.mesh()


static func _clover(r: RandomNumberGenerator) -> ArrayMesh:
	var s := AntShapes.new()
	for k in 2 + r.randi() % 2:
		var a := r.randf() * TAU
		var top := Vector3(cos(a) * 0.55, r.randf_range(1.5, 3.0), sin(a) * 0.55) * (1.0 if k == 0 else 0.72)
		s.stem(top, Vector3(-cos(a), 0, -sin(a)) * 0.10, 0.055, AntShapes.ink("#2d5b2c", 0.1), AntShapes.ink("#58a043", 0.3))
		var turn := r.randf() * TAU
		for i in 3:
			s.leaflet(top, turn + TAU * i / 3.0, r.randf_range(0.80, 1.05) * (1.0 if k == 0 else 0.8), 0.22, AntShapes.ink("#2c8a2e", 0.95), AntShapes.ink("#3f9f35", 1.0))
	return s.mesh()


# The flower remembers where a butterfly can sit on it (AntFlies).
static func _with_head(s: AntShapes, top: Vector3, face: Vector3) -> ArrayMesh:
	var m := s.mesh()
	m.set_meta("head", [top, face])
	return m


static func _flower(r: RandomNumberGenerator, petals: int, long: float, wide: float, c: Color, tall: float) -> ArrayMesh:
	var s := AntShapes.new()
	var top := Vector3(r.randf_range(-0.4, 0.4), tall, r.randf_range(-0.4, 0.4))
	s.stem(top, Vector3(0.16, 0, 0.10), 0.075, AntShapes.ink("#27552b", 0.1), AntShapes.ink("#5c9c3c", 0.3), 9)
	var face := Vector3(-0.42, 0.80, 0.42).normalized()
	s.dome(top - face * 0.10, -face, 0.17, 0.10, AntShapes.ink("#4c8a35", 0.1), AntShapes.PLAIN, 10, 3)
	s.petals(top, face, petals, long, wide, 0.30, c)
	s.dome(top + face * 0.01, face, 0.21, 0.13, AntShapes.ink("#f2b321"))
	for k in 2:
		var a := r.randf() * TAU
		s.blade(top * (0.22 + 0.16 * k), a, 1.0, 0.24, 0.75, AntShapes.ink("#2c6d2c", 0.5), AntShapes.ink("#46963a", 0.85), 6)
	return _with_head(s, top + face * 0.24, face)


static func _dandelion(r: RandomNumberGenerator, top := Vector3(0.25, 4.0, 0.1), seeds := 80) -> ArrayMesh:
	var s := AntShapes.new()
	s.stem(top, Vector3(-0.055, 0, 0.025) * top.y, 0.085, AntShapes.ink("#5b4a3c", 0.1), AntShapes.ink("#7fae5a", 0.4), 9)
	s.ball(top, Vector3.ONE * 0.12, AntShapes.ink("#8d7a55"), 8, 5)
	var white := AntShapes.ink("#eef2ff", 0.9)
	for i in seeds:
		var y := 1.0 - 2.0 * (i + 0.5) / seeds
		var g := i * 2.39996
		var out := Vector3(cos(g) * sqrt(1.0 - y * y), y, sin(g) * sqrt(1.0 - y * y))
		var a := out.cross(Vector3.UP if absf(y) < 0.9 else Vector3.RIGHT).normalized()
		var b := out.cross(a)
		var end := top + out * 0.62
		var f := s.vertex(top + out * 0.1 - a * 0.008, white)
		s.vertex(top + out * 0.1 + a * 0.008, white)
		s.vertex(end, white)
		s.order.append_array([f, f + 1, f + 2])
		for k in 6:
			var t := TAU * k / 6.0 + r.randf() * 0.3
			var way := (a * cos(t) + b * sin(t)) * 0.20 + out * 0.07
			var side := way.cross(out).normalized() * 0.011
			f = s.vertex(end - side, white)
			s.vertex(end + side, white)
			s.vertex(end + way, white)
			s.order.append_array([f, f + 1, f + 2])
	return s.mesh()
