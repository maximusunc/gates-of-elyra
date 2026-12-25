class_name AntThings
extends RefCounted
## The things lying about in the garden (AntGarden), as an ant finds them: every one a small thing off a real table or washing line, in
## the model's units (you're about 0.85 tall). `make` gives a thing's pieces: [mesh, how it's painted] each. How it's painted: "shine",
## "soft", "threads", "afar", "thins" (thing.gdshader), or "tea" / "dew" / "swirl" / "plant" for one with its own shader.



static func _ink(hex: String, through := 0.0) -> Color:
	return AntShapes.ink(hex, through)


static func make(type: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(type)
	match type:
		"flagstone": return _flagstone(r)
		"clothes_peg": return _peg()
		"lost_button": return _button(1.15, 0.17, "#efe4da", "#c4202c")
		"watering_can": return _can()
		"coiled_hose": return _hose()
		"tipped_pot": return _pot(r)
		"snail_shell": return _snail()
		"seed_packet": return _packet(r)
		"bottle_cap": return _cap("#d3222b", 0.62, Color("#35707e"), Color("#bfe6e2"))
		"tw_cordial_cap": return _cap("#2c8a4c", 0.60, Color("#a8861c"), Color("#f2dc78"))
		"tw_teaspoon": return _spoon()
		"tw_hanky": return _hanky()
		"tw_crumb": return _crumb(r)
		"tw_anthill": return _anthill(r)
		"cotton_reel": return _reel()
		"portal": return _portal(r)
		"dewdrop": return _dew(0.34)
	return lying(type)


## Something small enough to be carried: what your companion finds, or what came over the fence.
static func lying(item: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var s := AntShapes.new()
	match item.trim_prefix("find_").trim_prefix("tw_"):
		"thimble":
			var a := _ink("#c9d3e6")
			var b := _ink("#8d9cbc")
			var rings := [[0.25, 0.0, a], [0.255, 0.05, a], [0.235, 0.07, a], [0.235, 0.07, b]]
			for i in 9:
				rings.append([0.23 - 0.0055 * i, 0.09 + i * 0.030, a if i % 2 else b])
			rings.append_array([[0.165, 0.37, a], [0.09, 0.41, b], [0.0, 0.42, a]])
			s.turned(rings)
			return [[s.mesh(), { "shine": 1.0 }]]
		"button":
			return _button(0.28, 0.07, "#4d7fd0", "")
		"pebble":
			s.ball(Vector3(0, 0.10, 0), Vector3(0.17, 0.12, 0.14), _ink("#a79c94"), 9, 7, 0.2, r)
			return [[s.mesh(), {}]]
		"acorn":
			var nut := _ink("#b8803a")
			var cup := _ink("#6d4a2c")
			s.turned([[0.0, 0.0, nut], [0.08, 0.03, nut], [0.135, 0.12, nut], [0.14, 0.22, nut], [0.15, 0.22, cup], [0.17, 0.25, cup], [0.14, 0.33, cup], [0.05, 0.37, cup], [0.02, 0.37, cup], [0.02, 0.44, cup], [0.0, 0.44, cup]], 14)
			s.move(0, Transform3D(Basis(Vector3.BACK, 1.25), Vector3(0.18, 0.14, 0)))
			return [[s.mesh(), { "shine": 0.4 }]]
		"feather":
			var white := _ink("#dfe8f6", 0.8)
			var blue := _ink("#6d9bd0", 0.8)
			for i in 26:
				var t := i / 25.0
				var from := Vector3(lerpf(-0.5, 0.5, t), 0.05 + 0.16 * t * t, 0)
				for side in [-1.0, 1.0]:
					var out := Vector3(0.12, 0.02, side * 0.17 * sin(minf(t * 1.25 + 0.12, 1.0) * PI * 0.86))
					var f := s.vertex(from, white)
					s.vertex(from + Vector3(0.05, 0, 0), white)
					s.vertex(from + out, blue.lerp(white, t))
					s.vertex(from + out + Vector3(0.045, 0, 0), blue.lerp(white, t))
					s.grid(f, 2, 2)
			s.wire([Vector3(-0.68, 0.03, 0), Vector3(-0.2, 0.08, 0), Vector3(0.45, 0.2, 0)], 0.012, white, 4)
			return [[s.mesh(), { "plant": true }]]
		"bead":
			var g := _ink("#27a08c")
			s.turned([[0.05, 0.0, g], [0.13, 0.02, g], [0.18, 0.10, g], [0.18, 0.17, g], [0.13, 0.25, g], [0.05, 0.27, g], [0.045, 0.27, _ink("#0c2a2a")], [0.0, 0.2, _ink("#0c2a2a")]], 16)
			return [[s.mesh(), { "shine": 1.0 }]]
		"sequin":
			var gold := _ink("#e6a92a")
			s.turned([[0.0, 0.0, gold], [0.30, 0.02, gold], [0.31, 0.04, gold], [0.05, 0.03, gold], [0.045, 0.03, _ink("#2a1c0a")], [0.0, 0.03, _ink("#2a1c0a")]], 18)
			s.move(0, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.14, 0)))
			return [[s.mesh(), { "shine": 1.0 }]]
		"needle":
			var steel := _ink("#c3ccdc")
			s.tube(PackedVector3Array([Vector3(-0.85, 0.03, 0), Vector3(-0.5, 0.05, 0), Vector3(0.5, 0.06, 0), Vector3(0.62, 0.06, 0)]), PackedFloat32Array([0.002, 0.025, 0.030, 0.026]), steel, steel, 7)
			var eye := []
			for i in 13:
				eye.append(Vector3(0.74 + cos(TAU * i / 12.0) * 0.13, 0.06, sin(TAU * i / 12.0) * 0.045))
			s.wire(eye, 0.014, steel, 5)
			s.wire([Vector3(0.80, 0.02, 0.10), Vector3(0.78, 0.09, 0.0), Vector3(0.86, 0.04, -0.14), Vector3(1.0, 0.02, -0.10), Vector3(1.05, 0.02, 0.06)], 0.018, _ink("#c4202c"), 5)
			return [[s.mesh(), { "shine": 1.0 }]]
		"safety_pin":
			var steel := _ink("#c3ccdc")
			var loop := [Vector3(0.42, 0.04, -0.09), Vector3(-0.42, 0.04, -0.09)]
			for i in 9:
				var a := -PI * 0.5 - i * PI / 5.0
				loop.append(Vector3(-0.46 + cos(a) * 0.09, 0.04 + i * 0.008, sin(a) * 0.09))
			loop.append(Vector3(0.42, 0.05, 0.09))
			s.wire(loop, 0.022, steel, 6)
			s.box(Vector3(0.48, 0.06, 0), Vector3(0.20, 0.09, 0.26), steel)
			return [[s.mesh(), { "shine": 1.0 }]]
		"marble":
			s.ball(Vector3(0, 0.26, 0), Vector3.ONE * 0.10, _ink("#ff8a2a"), 9, 7)
			for k in 3:
				var twist := []
				for i in 9:
					var t := i / 8.0 * 2.0 - 1.0
					twist.append(Vector3(cos(t * 2.0 + k * 2.1) * 0.14 * sqrt(1.0 - t * t), 0.26 + t * 0.20, sin(t * 2.0 + k * 2.1) * 0.14 * sqrt(1.0 - t * t)))
				s.wire(twist, 0.03, _ink("#ff8a2a"), 5)
			var glass := AntShapes.new()
			glass.ball(Vector3(0, 0.26, 0), Vector3.ONE * 0.26, _ink("#58b4c8"), 18, 12)
			return [[s.mesh(), {}], [glass.mesh(), { "dew": true }]]
		"doll_cup":
			return [[doll_cup(), { "shine": 0.7 }]]
		"brass_key":
			var brass := _ink("#cf9a2c")
			var bow := []
			for i in 13:
				bow.append(Vector3(-0.42 + cos(TAU * i / 12.0) * 0.16, 0.05, sin(TAU * i / 12.0) * 0.18))
			s.wire(bow, 0.040, brass, 6)
			s.wire([Vector3(-0.26, 0.05, 0), Vector3(0.52, 0.05, 0)], 0.036, brass, 7)
			s.box(Vector3(0.44, 0.05, 0.10), Vector3(0.07, 0.05, 0.18), brass)
			s.box(Vector3(0.30, 0.05, 0.08), Vector3(0.07, 0.05, 0.13), brass)
			return [[s.mesh(), { "shine": 1.0 }]]
		"ribbon":
			var pink := _ink("#ee6fa8", 0.8)
			var first := s.at.size()
			for i in 40:
				var t := i / 39.0
				var a := t * TAU * 2.6
				var mid := Vector3(lerpf(-0.55, 0.55, t), 0.16 + 0.13 * sin(a), 0.13 * cos(a))
				s.vertex(mid - Vector3(0.07, 0, 0), pink)
				s.vertex(mid + Vector3(0.07, 0, 0), pink)
			s.grid(first, 2, 40)
			return [[s.mesh(), { "plant": true }]]
	return []


static func doll_cup() -> ArrayMesh:
	var s := AntShapes.new()
	var china := _ink("#f4eef2")
	var pink := _ink("#e87aa6")
	s.turned([[0.0, 0.0, china], [0.09, 0.0, china], [0.10, 0.03, china], [0.16, 0.10, china], [0.18, 0.16, china], [0.182, 0.16, pink], [0.188, 0.20, pink], [0.19, 0.20, china], [0.20, 0.27, china], [0.185, 0.27, china], [0.17, 0.22, china], [0.17, 0.22, _ink("#c9a02c")], [0.0, 0.22, _ink("#c9a02c")]], 16)
	s.wire([Vector3(0.18, 0.22, 0), Vector3(0.27, 0.22, 0), Vector3(0.28, 0.14, 0), Vector3(0.20, 0.08, 0), Vector3(0.14, 0.08, 0)], 0.018, china, 5)
	return s.mesh()


static func _flagstone(r: RandomNumberGenerator) -> Array:
	var s := AntShapes.new()
	var c := _ink("#8d8a90")
	var first := s.at.size()
	var out := []
	for i in 14:
		out.append(r.randf_range(0.78, 1.05))
	for ring in [[1.0, -0.05], [0.99, 0.04], [0.90, 0.07], [0.45, 0.075], [0.0, 0.08]]:
		for i in 15:
			var a := TAU * i / 14.0
			var k: float = out[i % 14] * ring[0]
			s.vertex(Vector3(cos(a) * k * 0.95, ring[1], sin(a) * k * 0.80), c * r.randf_range(0.86, 1.08))
	s.grid(first, 15, 5, true)
	return [[s.mesh(), {}]]


static func _peg() -> Array:
	var s := AntShapes.new()
	for side in [-1.0, 1.0]:
		var c := _ink("#c79a60") if side > 0.0 else _ink("#b98a50")
		var first := s.at.size()
		var pts := PackedVector3Array()
		var w := PackedFloat32Array()
		for i in 9:
			var x := -1.45 + 2.9 * i / 8.0
			pts.append(Vector3(x, 0.17, side * (0.11 + 0.07 * smoothstep(0.0, 1.4, x) + (0.035 if i == 0 or i == 1 else 0.0))))
			w.append(0.14 if i > 0 and i < 8 else 0.10)
		s.tube(pts, w, c, c, 6)
		s.move(first, Transform3D.IDENTITY)
	var steel := AntShapes.new()
	var coil := []
	for i in 33:
		var a := TAU * i / 8.0
		coil.append(Vector3(0.25 + cos(a) * 0.12, 0.19 + sin(a) * 0.17, -0.27 + 0.54 * i / 32.0))
	steel.wire(coil, 0.030, _ink("#aeb6c6"), 6)
	return [[s.mesh(), {}], [steel.mesh(), { "shine": 1.0 }]]


static func _button(wide: float, thick: float, colour: String, thread: String) -> Array:
	var s := AntShapes.new()
	var c := _ink(colour)
	var dark := _ink("#3a2a2c")
	s.turned([[wide * 0.90, 0.0, c], [wide, thick * 0.4, c], [wide * 0.96, thick, c], [wide * 0.76, thick, c], [wide * 0.70, thick * 0.66, c], [0.0, thick * 0.66, c]], 28)
	var holes := []
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		var at := Vector3(cos(a) * wide * 0.24, thick * 0.67, sin(a) * wide * 0.24)
		holes.append(at)
		var first := s.at.size()
		s.turned([[wide * 0.10, 0.003, dark], [0.0, 0.004, dark]], 10)
		s.move(first, Transform3D(Basis.IDENTITY, at))
	var out := [[s.mesh(), { "shine": 0.5 }]]
	if thread != "":
		var t := AntShapes.new()
		for pair in [[0, 2], [1, 3]]:
			var a: Vector3 = holes[pair[0]]
			var b: Vector3 = holes[pair[1]]
			t.wire([a, a.lerp(b, 0.2) + Vector3.UP * 0.05, a.lerp(b, 0.8) + Vector3.UP * 0.06, b], wide * 0.045, _ink(thread), 6)
		t.wire([holes[0], (holes[0] as Vector3) * 2.0 + Vector3.UP * 0.12, (holes[0] as Vector3) * 3.9 + Vector3.UP * 0.02, (holes[0] as Vector3) * 5.4 + Vector3(0.4, -0.06, 0), (holes[0] as Vector3) * 5.8 + Vector3(0.9, -0.07, -0.4)], wide * 0.04, _ink(thread), 6)
		out.append([t.mesh(), { "soft": 0.5 }])
	return out


## Copper, green where the wet gets.
static func _can() -> Array:
	var s := AntShapes.new()
	var a := _ink("#b5673a")
	var b := _ink("#8a7a4a")
	var g := _ink("#5f9a86")
	s.turned([[0.0, 0.0, g], [1.62, 0.0, g], [1.68, 0.12, g], [1.62, 0.24, b], [1.60, 0.9, a], [1.54, 2.2, a], [1.60, 2.28, g], [1.60, 2.40, g], [1.50, 2.46, a], [1.36, 2.62, a], [1.30, 2.95, a], [1.36, 3.05, g], [1.28, 3.05, g], [1.20, 2.6, _ink("#3a2a1e")], [0.0, 2.4, _ink("#1c1a1e")]], 30)
	# the spout, up and out to the west, and its rose
	s.tube(PackedVector3Array([Vector3(-1.45, 0.55, 0), Vector3(-2.1, 1.1, 0), Vector3(-2.9, 2.3, 0), Vector3(-3.5, 3.5, 0)]), PackedFloat32Array([0.40, 0.34, 0.26, 0.22]), a, b, 12)
	var first := s.at.size()
	s.turned([[0.22, 0.0, b], [0.62, 0.42, a], [0.66, 0.50, g], [0.60, 0.56, a], [0.0, 0.66, a]], 18)
	for i in 19:
		var t := i * 2.4
		var d := 0.12 * sqrt(float(i))
		var f := s.at.size()
		s.turned([[0.035, 0.0, _ink("#1c1a1e")], [0.0, 0.01, _ink("#1c1a1e")]], 6)
		s.move(f, Transform3D(Basis.IDENTITY, Vector3(cos(t) * d, 0.675 - d * 0.14, sin(t) * d)))
	s.move(first, Transform3D(Basis(Vector3.BACK, 0.75), Vector3(-3.4, 3.35, 0)))
	s.wire([Vector3(-2.7, 2.05, 0), Vector3(-1.4, 2.35, 0)], 0.07, b)
	var over := []
	for i in 13:
		var t := PI * i / 12.0
		over.append(Vector3(cos(t) * 1.28, 2.95 + sin(t) * 1.35, 0))
	s.wire(over, 0.12, b, 8)
	s.wire([Vector3(1.50, 2.2, 0), Vector3(2.4, 2.25, 0), Vector3(2.65, 1.6, 0), Vector3(2.3, 0.8, 0), Vector3(1.55, 0.55, 0)], 0.12, b, 8)
	return [[s.mesh(), { "shine": 0.55, "afar": 0.5, "thins": 1.3 }]]


static func _hose() -> Array:
	var s := AntShapes.new()
	var g := _ink("#2c8a4c")
	var pts := []
	var turns := 5.6
	for i in 150:
		var t := i / 149.0 * turns
		var layer := floorf(t / 1.9)
		var k := fmod(t, 1.9) / 1.9
		var rad := lerpf(2.25, 1.45, k) if int(layer) % 2 == 0 else lerpf(1.45, 2.1, k)
		pts.append(Vector3(cos(t * TAU) * rad, 0.27 + layer * 0.5 + 0.05 * sin(t * 9.0), sin(t * TAU) * rad))
	var last: Vector3 = pts.back()
	pts.append_array([last + Vector3(0.5, -0.1, 0.55), last + Vector3(1.1, -0.75, 1.0), Vector3(2.9, 0.27, 1.9), Vector3(3.5, 0.27, 2.2)])
	s.wire(pts, 0.27, g, 9)
	var stripe := []
	for p: Vector3 in pts:
		stripe.append(p + Vector3(p.x, 0, p.z).normalized() * 0.20 + Vector3.UP * 0.20)
	s.wire(stripe, 0.045, _ink("#e8d23a"), 4)
	var brass := AntShapes.new()
	var c := _ink("#d6a23a")
	brass.turned([[0.29, 0.0, c], [0.33, 0.04, c], [0.33, 0.30, c], [0.24, 0.36, c], [0.20, 0.62, c], [0.15, 1.0, c], [0.19, 1.03, c], [0.19, 1.12, c], [0.11, 1.12, c], [0.10, 1.0, _ink("#1c1a1e")], [0.0, 1.0, _ink("#1c1a1e")]], 16)
	brass.move(0, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0.6, 0.0, 0.3).normalized())), Vector3(3.4, 0.27, 2.15)))
	return [[s.mesh(), { "shine": 0.5, "thins": 1.2 }], [brass.mesh(), { "shine": 1.0 }]]


## On its side, its mouth to the south-west: a cave.
static func _pot(r: RandomNumberGenerator) -> Array:
	var s := AntShapes.new()
	var c := _ink("#c8683c")
	var pale := _ink("#d88a5c")
	var dark := _ink("#6a3420")
	s.turned([[0.0, 0.0, c], [0.95, 0.0, c], [1.0, 0.06, c], [1.30, 1.9, c], [1.44, 1.94, pale], [1.50, 2.6, pale], [1.36, 2.62, pale], [1.24, 2.0, dark], [0.90, 0.2, dark], [0.0, 0.18, dark]], 28)
	s.move(0, Transform3D(Basis(Vector3.UP, -0.95) * Basis(Vector3.RIGHT, PI * 0.5 - 0.04), Vector3(1.1, 1.40, -0.75)))
	var earth := AntShapes.new()
	earth.dome(Vector3(-1.1, -0.05, 0.9), Vector3.UP, 1.5, 0.42, _ink("#4a3222"), AntShapes.PLAIN, 14, 5)
	for i in 26:
		var a := r.randf() * TAU
		var d := r.randf_range(0.3, 2.1)
		earth.ball(Vector3(-1.1 + cos(a) * d, 0.38 * maxf(0.0, 1.0 - d / 1.5), 0.9 + sin(a) * d), Vector3.ONE * r.randf_range(0.05, 0.16), _ink("#5a3c28"), 6, 5, 0.4, r)
	return [[s.mesh(), { "thins": 1.2 }], [earth.mesh(), {}]]


static func _snail() -> Array:
	var s := AntShapes.new()
	for side in [0]:
		var pts := PackedVector3Array()
		var w := PackedFloat32Array()
		var cols := []
		const N := 62
		for i in N:
			var t := float(i) / (N - 1)
			var a := t * TAU * 2.7 + 0.35
			var far := 0.03 + 0.60 * pow(t, 1.7)
			pts.append(Vector3(cos(a) * far, 0.86 + sin(a) * far, 0.22 * (1.0 - t)))
			w.append(0.05 + 0.40 * pow(t, 1.5))
			cols.append(_ink("#7a4c28") if (i / 3) % 3 == 0 else _ink("#e2b878"))
		var first := s.at.size()
		s.tube(pts, w, Color.WHITE, Color.WHITE, 12)
		for i in N:
			for k in 13:
				s.colours[first + i * 13 + k] = cols[i]
		s.dome(pts[N - 1], (pts[N - 1] - pts[N - 2]).normalized() * -1.0, w[N - 1] * 0.98, -0.05, _ink("#24161a"), AntShapes.PLAIN, 12, 3)
	return [[s.mesh(), { "shine": 0.5, "thins": 0.8 }]]


static func _packet(r: RandomNumberGenerator) -> Array:
	var s := AntShapes.new()
	var paper := _ink("#efe6cc")
	s.box(Vector3(0, 1.35, 0), Vector3(1.9, 2.7, 0.14), paper)
	s.box(Vector3(0, 2.42, 0.075), Vector3(1.6, 0.26, 0.012), _ink("#d2553c"))
	s.box(Vector3(0, 2.66, 0.02), Vector3(1.94, 0.10, 0.18), _ink("#d8ccb0"))
	var stem := _ink("#4f8a3c")
	s.box(Vector3(0, 0.72, 0.075), Vector3(0.07, 0.95, 0.012), stem)
	s.dome(Vector3(-0.22, 0.62, 0.07), Vector3.BACK, 0.20, 0.02, stem, AntShapes.PLAIN, 8, 2)
	s.dome(Vector3(0.24, 0.86, 0.07), Vector3.BACK, 0.18, 0.02, stem, AntShapes.PLAIN, 8, 2)
	for k in 9:
		var a := TAU * k / 9.0
		s.dome(Vector3(cos(a) * 0.36, 1.52 + sin(a) * 0.36, 0.07), Vector3.BACK, 0.17, 0.02, _ink("#d8463c"), AntShapes.PLAIN, 9, 2)
	s.dome(Vector3(0, 1.52, 0.075), Vector3.BACK, 0.25, 0.04, _ink("#f0b830"), AntShapes.PLAIN, 12, 3)
	s.move(0, Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 0, 0.1)))
	var stone := AntShapes.new()
	stone.ball(Vector3(0.1, 0.45, -0.85), Vector3(0.95, 0.75, 0.6), _ink("#7f7a88"), 11, 8, 0.16, r)
	return [[s.mesh(), { "thins": 0.8 }], [stone.mesh(), {}]]


static func _cap(colour: String, wide: float, deep: Color, thin: Color) -> Array:
	var s := AntShapes.new()
	var c := _ink(colour)
	var tin := _ink("#c9ced8")
	s.fluted([[wide * 0.86, 0.0, c, 0.0], [wide * 0.90, 0.05, c, 0.0], [wide * 0.95, 0.20, c, 0.03], [wide * 1.02, 0.34, c, 0.05], [wide * 0.98, 0.35, tin, 0.05], [wide * 0.90, 0.22, tin, 0.02], [wide * 0.86, 0.05, tin, 0.0]], 21)
	return [[s.mesh(), { "shine": 0.7 }], [disc(wide * 0.92), { "tea": true, "wide": wide * 0.92, "deep": deep, "thin": thin, "up": 0.25 }]]


static func disc(wide: float, around := 40) -> ArrayMesh:
	var s := AntShapes.new()
	s.turned([[wide, 0.0, Color.WHITE], [0.0, 0.0, Color.WHITE]], around)
	return s.mesh()


## Lying across the saucer, east to west, its bowl to the west.
static func _spoon() -> Array:
	var s := AntShapes.new()
	var c := _ink("#8f9bb4")
	var first := s.at.size()
	const N := 26
	for i in N:
		var t := float(i) / (N - 1)
		var x := lerpf(-2.35, 2.35, t)
		var half := 0.62 * sqrt(maxf(0.0, 1.0 - pow((x + 1.65) / 0.72, 2.0))) if x < -1.05 else lerpf(0.13, 0.17, smoothstep(-1.0, 0.8, x)) + 0.12 * smoothstep(1.2, 2.1, x)
		if t == 0.0 or t == 1.0:
			half = 0.02
		half = maxf(half, 0.02 if x < -2.2 else 0.12) if t > 0.0 and t < 1.0 else half
		var lift := 0.16 + 0.20 * smoothstep(-1.2, -0.4, x) + 0.05 * smoothstep(1.0, 2.35, x)
		for j in 7:
			var u := j / 3.0 - 1.0
			var dip := 0.24 * (1.0 - u * u) * smoothstep(0.72, 0.0, absf(x + 1.65))
			s.vertex(Vector3(x, lift - dip + 0.04 * (1.0 - u * u) * (1.0 if x > -1.0 else 0.0), u * half), c)
	s.grid(first, 7, N, true)
	var under := s.at.size()
	for i in range(first, under):
		s.vertex(s.at[i] - Vector3(0, 0.06, 0), c)
	s.grid(under, 7, N)
	return [[s.mesh(), { "shine": 1.0 }]]


static func _hanky() -> Array:
	var s := AntShapes.new()
	var white := _ink("#e9edf8")
	var blue := _ink("#5f86d2")
	var line := _ink("#a9c0ee")
	const W := 41
	const H := 27
	var first := s.at.size()
	for j in H:
		for i in W:
			var u := i / (W - 1.0)
			var v := j / (H - 1.0)
			var edge := minf(minf(u, 1.0 - u) * 4.25, minf(v, 1.0 - v) * 2.7)
			var c := blue if edge < 0.17 else (line if edge > 0.26 and edge < 0.36 else white)
			var fold := maxf(smoothstep(0.03, 0.0, absf(u - 0.5)), smoothstep(0.045, 0.0, absf(v - 0.5)))
			var y := 0.05 + 0.035 * sin(u * 11.0 + v * 4.0) * sin(v * 9.0 + 1.0) + 0.045 * fold
			var x := (u - 0.5) * 4.25 + 0.05 * sin(v * 7.0)
			var z := (v - 0.5) * 2.7 + 0.05 * sin(u * 8.0)
			if u > 0.86 and v < 0.24:       # one corner turned over
				var k := (u - 0.86) / 0.14 + (0.24 - v) / 0.24 - 0.9
				if k > 0.0:
					y += 0.28 * sin(minf(k, 1.1) * PI * 0.8)
					x -= 0.55 * k
					z += 0.40 * k
			s.vertex(Vector3(x, y, z), c)
	s.grid(first, W, H)
	for k in 5:
		var a := TAU * k / 5.0
		s.dome(Vector3(-1.62 + cos(a) * 0.12, 0.085, 0.86 + sin(a) * 0.12), Vector3.UP, 0.085, 0.03, blue, AntShapes.PLAIN, 8, 3)
	s.dome(Vector3(-1.62, 0.10, 0.86), Vector3.UP, 0.05, 0.03, _ink("#f0c03a"), AntShapes.PLAIN, 7, 3)
	return [[s.mesh(), { "soft": 0.4 }]]


static func _crumb(r: RandomNumberGenerator) -> Array:
	var s := AntShapes.new()
	s.ball(Vector3(0, 0.34, 0), Vector3(0.52, 0.42, 0.44), _ink("#e6b45c"), 13, 10, 0.42, r)
	s.ball(Vector3(0.10, 0.58, 0.02), Vector3(0.36, 0.16, 0.32), _ink("#b06a2c"), 11, 7, 0.4, r)
	for i in 14:
		var a := r.randf() * TAU
		var d := r.randf_range(0.5, 1.0)
		s.ball(Vector3(cos(a) * d, 0.06, sin(a) * d), Vector3.ONE * r.randf_range(0.03, 0.09), _ink("#eec070"), 6, 5, 0.4, r)
	return [[s.mesh(), { "soft": 0.3 }]]


static func _anthill(r: RandomNumberGenerator) -> Array:
	var s := AntShapes.new()
	var c := _ink("#8a6242")
	s.turned([[1.0, -0.03, c], [0.72, 0.12, c], [0.42, 0.32, c], [0.24, 0.42, c], [0.17, 0.40, _ink("#3a261a")], [0.12, 0.2, _ink("#120c0a")], [0.0, 0.18, _ink("#120c0a")]], 18)
	for i in 150:
		var a := r.randf() * TAU
		var d := r.randf_range(0.22, 1.15)
		s.ball(Vector3(cos(a) * d, 0.46 * maxf(0.0, 1.0 - d * 0.98), sin(a) * d), Vector3.ONE * r.randf_range(0.02, 0.05), _ink("#a67a54") * r.randf_range(0.7, 1.15), 5, 4)
	return [[s.mesh(), {}]]


static func _reel() -> Array:
	var wood := _ink("#b98a55")
	var red := _ink("#c4202c")
	var end := AntShapes.new()
	for y in [0.0, 1.45]:
		end.turned([[0.0, y, wood], [0.44, y, wood], [0.50, y + 0.04, wood], [0.50, y + 0.16, wood], [0.44, y + 0.2, wood], [0.44, y + 0.2, wood], [0.0, y + 0.2, wood]])
	var wound := AntShapes.new()
	wound.turned([[0.30, 0.19, red], [0.40, 0.22, red], [0.415, 0.8, red], [0.40, 1.42, red], [0.30, 1.46, red]], 28)
	return [[end.mesh(), { "thins": 0.7 }], [wound.mesh(), { "threads": 1.0, "soft": 0.5, "thins": 0.7 }]]


## The way home: a ring of round stones, moss on them, with the light turning in it.
## The way home: a ring of stones standing on its own feet, a mossy step across the bottom of it, more of them tumbled about.
static func _portal(r: RandomNumberGenerator) -> Array:
	var s := AntShapes.new()
	var grey := func(i: int) -> Color: return _ink(["#8f8a98", "#a39a94", "#7d8494"][i % 3])
	for i in 17:
		var a := -0.62 * PI + 1.24 * PI * i / 16.0 + PI * 0.5
		var at := Vector3(cos(a) * 1.02, 1.12 + sin(a) * 1.42, 0)
		s.ball(at, Vector3(0.23, 0.21, 0.24) * r.randf_range(0.9, 1.15), grey.call(i), 9, 7, 0.2, r)
		if i % 2 == 0:
			s.ball(at + Vector3(cos(a) * 0.08, 0.10, 0.03), Vector3(0.20, 0.13, 0.22), _ink("#5b9a3a"), 8, 6, 0.3, r)
	for side in [-1.0, 1.0]:                        # its feet, set in the ground, wider as they go down
		for k in 2:
			s.ball(Vector3(side * (1.02 + 0.05 * k), 0.38 - 0.27 * k, 0.02), Vector3(0.29 + 0.07 * k, 0.24, 0.30 + 0.06 * k), grey.call(k + 1), 10, 7, 0.16, r)
		s.ball(Vector3(side * 1.36, 0.06, 0.24), Vector3(0.20, 0.15, 0.19), grey.call(2), 8, 6, 0.2, r)
		s.ball(Vector3(side * 1.20, 0.27, -0.10), Vector3(0.24, 0.11, 0.24), _ink("#5b9a3a"), 8, 6, 0.3, r)
		s.ball(Vector3(side * 0.74, 0.02, 0.46), Vector3(0.12, 0.09, 0.13), grey.call(0), 8, 6, 0.2, r)
	for i in 5:                                     # the step
		s.ball(Vector3(-0.72 + 0.36 * i, 0.03, 0.02 + 0.03 * (i % 2)), Vector3(0.24, 0.13, 0.31), grey.call(i), 9, 6, 0.14, r)
	var q := QuadMesh.new()
	q.size = Vector2(1.9, 2.55)
	q.center_offset = Vector3(0, 1.32, 0)
	return [[s.mesh(), { "thins": 1.5 }], [q, { "swirl": true }]]


static func _dew(wide: float) -> Array:
	var ball := SphereMesh.new()
	ball.radius = wide
	ball.height = wide * 1.8
	ball.radial_segments = 20
	ball.rings = 11
	return [[ball, { "dew": true, "up": wide * 0.8 }]]


## The forgotten cup, sunk in the lawn to its brim, and the saucer it stands in. Three pieces and its tea (AntGarden lays that itself).
static func cup() -> Array:
	var s := AntShapes.new()
	var china := _ink("#f1f1f6")
	var gold := _ink("#d9a63c")
	var blue := _ink("#6d95dc")
	s.turned([[3.92, 0.06, china], [3.86, 0.30, china], [3.80, 0.52, china], [3.80, 0.52, blue], [3.76, 0.62, blue], [3.76, 0.62, china], [3.72, 0.74, china], [3.72, 0.74, gold], [3.68, 0.80, gold], [3.60, 0.81, gold], [3.56, 0.76, gold], [3.56, 0.76, china], [3.48, 0.55, china], [3.42, 0.1, _ink("#d8cdbc")]], 72)
	# the saucer round it, dished a little, its own gold edge
	s.turned([[5.42, -0.05, china], [5.40, 0.16, gold], [5.32, 0.20, gold], [5.32, 0.20, china], [5.05, 0.15, china], [5.02, 0.15, blue], [4.93, 0.135, blue], [4.93, 0.135, china], [4.4, 0.09, china], [3.85, 0.08, china]], 72)
	# the handle, in the east, a great china arch
	var pts := []
	for i in 17:
		var t := PI * i / 16.0
		pts.append(Vector3(4.55 - cos(t) * 0.85, 0.15 + sin(t) * 1.65, 0))
	s.wire(pts, 0.19, china, 10)
	var line := []
	for p: Vector3 in pts:
		line.append(p + Vector3((p.x - 4.55) * 0.16, 0.16 * smoothstep(0.2, 1.0, p.y), 0))
	s.wire(line, 0.055, gold, 6)
	return [[s.mesh(), { "shine": 0.9 }]]


## A rod, a lantern, an axe, a cup: in the hand of whoever has it. The grip is at the origin, up is up.
static func held(what: String) -> Array:
	var s := AntShapes.new()
	match what:
		"rod":
			var cane := _ink("#8a6034")
			s.tube(PackedVector3Array([Vector3(0, -0.16, 0), Vector3(0, 0.14, 0)]), PackedFloat32Array([0.026, 0.022]), _ink("#4a3020"), _ink("#4a3020"), 7)
			s.tube(PackedVector3Array([Vector3(0, 0.12, 0), Vector3(0, 0.6, 0.01), Vector3(0, 1.12, 0.06)]), PackedFloat32Array([0.017, 0.012, 0.005]), cane, cane, 6)
			s.ball(Vector3(0, 0.12, 0.035), Vector3(0.03, 0.03, 0.022), _ink("#c3ccdc"), 8, 6)
			return [[s.mesh(), { "shine": 0.3 }]]
		"axe":
			s.tube(PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0, 0.34, 0)]), PackedFloat32Array([0.022, 0.018]), _ink("#8a6034"), _ink("#8a6034"), 7)
			s.box(Vector3(0, 0.30, 0.04), Vector3(0.05, 0.10, 0.16), _ink("#9aa4b8"))
			s.box(Vector3(0, 0.30, 0.13), Vector3(0.018, 0.17, 0.06), _ink("#dfe6f2"))
			return [[s.mesh(), { "shine": 0.7 }]]
		"lantern":
			var iron := _ink("#c08a3e")
			s.wire([Vector3(-0.065, -0.10, 0), Vector3(-0.04, -0.01, 0), Vector3(0, 0.01, 0), Vector3(0.04, -0.01, 0), Vector3(0.065, -0.10, 0)], 0.008, iron, 5)
			s.turned([[0.0, -0.12, iron], [0.09, -0.12, iron], [0.03, -0.075, iron], [0.0, -0.07, iron]].duplicate(), 10)
			s.turned([[0.0, -0.32, iron], [0.085, -0.32, iron], [0.09, -0.29, iron], [0.07, -0.28, iron], [0.0, -0.28, iron]], 10)
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				s.wire([Vector3(cos(a) * 0.075, -0.29, sin(a) * 0.075), Vector3(cos(a) * 0.075, -0.12, sin(a) * 0.075)], 0.007, iron, 4)
			var glow := AntShapes.new()
			glow.ball(Vector3(0, -0.20, 0), Vector3(0.045, 0.055, 0.045), Color(1.0, 0.72, 0.26), 9, 7)
			return [[s.mesh(), { "shine": 0.4 }], [glow.mesh(), { "glow": 1.0 }]]
		"cup":
			return [[doll_cup(), { "shine": 0.7, "size": 0.62 }]]
		"bobber":
			s.ball(Vector3.ZERO, Vector3.ONE * 0.085, _ink("#e8e2d8"), 10, 7)
			s.dome(Vector3.ZERO, Vector3.UP, 0.088, 0.088, _ink("#d3382c"), AntShapes.PLAIN, 10, 4)
			return [[s.mesh(), { "shine": 0.6 }]]
	return []
