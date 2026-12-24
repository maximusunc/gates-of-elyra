extends RefCounted
## What grows in the garden (Garden3D), a few of each kind. Sizes are in the model's units: you're about 0.85 tall.

const Shapes := preload("res://tools/antart/garden3d/shapes.gd")


static func all() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 41
	var out := { "grass": [], "clover": [], "daisy": [], "cosmos": [], "dandelion": [], "low": [] }
	for i in 4:
		out["grass"].append(_tuft(r, 5 + i % 2, 2.6, 5.4, 0.36))
	for i in 3:
		out["low"].append(_tuft(r, 4, 0.5, 1.5, 0.12))
		out["clover"].append(_clover(r))
	out["daisy"] = [_flower(r, 17, 0.62, 0.20, Shapes.ink("#f4f0ff", 0.75), 4.3), _flower(r, 19, 0.56, 0.17, Shapes.ink("#ffe9f6", 0.75), 3.3)]
	out["cosmos"] = [_flower(r, 8, 0.92, 0.66, Shapes.ink("#e14fb4", 0.9), 5.0), _flower(r, 8, 0.80, 0.60, Shapes.ink("#8b4be0", 0.9), 3.9)]
	out["dandelion"] = [_dandelion(r)]
	return out


static func _tuft(r: RandomNumberGenerator, blades: int, least: float, most: float, wide: float) -> ArrayMesh:
	var s := Shapes.new()
	var turn := r.randf() * TAU
	for i in blades:
		turn += TAU / blades + r.randf_range(-0.4, 0.4)
		var foot := Vector3(cos(turn), 0, sin(turn)) * wide * r.randf_range(0.2, 0.6)
		var green: Color = [Shapes.ink("#2f7d22", 0.75), Shapes.ink("#3f9226", 0.85), Shapes.ink("#267334", 0.7)][r.randi() % 3]
		s.blade(foot, turn, r.randf_range(least, most), wide * r.randf_range(0.75, 1.1), r.randf_range(0.12, 0.62), Shapes.ink("#3a7a38", 0.45), green)
	return s.mesh()


static func _clover(r: RandomNumberGenerator) -> ArrayMesh:
	var s := Shapes.new()
	for k in 2 + r.randi() % 2:
		var a := r.randf() * TAU
		var top := Vector3(cos(a) * 0.55, r.randf_range(1.5, 3.0), sin(a) * 0.55) * (1.0 if k == 0 else 0.72)
		s.stem(top, Vector3(-cos(a), 0, -sin(a)) * 0.10, 0.055, Shapes.ink("#2d5b2c", 0.1), Shapes.ink("#58a043", 0.3))
		var turn := r.randf() * TAU
		for i in 3:
			s.leaflet(top, turn + TAU * i / 3.0, r.randf_range(0.80, 1.05) * (1.0 if k == 0 else 0.8), 0.22, Shapes.ink("#2c8a2e", 0.95), Shapes.ink("#3f9f35", 1.0))
	return s.mesh()


static func _flower(r: RandomNumberGenerator, petals: int, long: float, wide: float, c: Color, tall: float) -> ArrayMesh:
	var s := Shapes.new()
	var top := Vector3(r.randf_range(-0.4, 0.4), tall, r.randf_range(-0.4, 0.4))
	s.stem(top, Vector3(0.16, 0, 0.10), 0.075, Shapes.ink("#27552b", 0.1), Shapes.ink("#5c9c3c", 0.3), 9)
	var face := Vector3(-0.42, 0.80, 0.42).normalized()
	s.dome(top - face * 0.10, -face, 0.17, 0.10, Shapes.ink("#4c8a35", 0.1), Shapes.PLAIN, 10, 3)
	s.petals(top, face, petals, long, wide, 0.30, c)
	s.dome(top + face * 0.01, face, 0.21, 0.13, Shapes.ink("#f2b321"))
	for k in 2:
		var a := r.randf() * TAU
		s.blade(top * (0.22 + 0.16 * k), a, 1.0, 0.24, 0.75, Shapes.ink("#2c6d2c", 0.5), Shapes.ink("#46963a", 0.85), 6)
	return s.mesh()


static func _dandelion(r: RandomNumberGenerator) -> ArrayMesh:
	var s := Shapes.new()
	var top := Vector3(0.25, 4.0, 0.1)
	s.stem(top, Vector3(-0.22, 0, 0.1), 0.085, Shapes.ink("#5b4a3c", 0.1), Shapes.ink("#7fae5a", 0.4), 9)
	s.ball(top, Vector3.ONE * 0.12, Shapes.ink("#8d7a55"), 8, 5)
	var white := Shapes.ink("#eef2ff", 0.9)
	for i in 80:
		var y := 1.0 - 2.0 * (i + 0.5) / 80.0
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
