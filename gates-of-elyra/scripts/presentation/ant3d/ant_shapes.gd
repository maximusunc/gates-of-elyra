class_name AntShapes
extends RefCounted
## Builds the garden's meshes (AntGarden) from curves: leaves, stems, petals, pickets. One of these is one mesh being built; a vertex's
## colour is what it's made of (alpha: how much light comes through), UV2.x which leaf's pattern (plant.gdshader).

enum { PLAIN, GRASS, CLOVER, PETAL, MIDDLE, DOWN }

var at := PackedVector3Array()
var uv := PackedVector2Array()
var kind := PackedVector2Array()
var colours := PackedColorArray()
var order := PackedInt32Array()


func vertex(p: Vector3, c: Color, t := Vector2.ZERO, pattern := PLAIN) -> int:
	at.append(p)
	colours.append(c)
	uv.append(t)
	kind.append(Vector2(pattern, 0))
	return at.size() - 1


## Everything added since `first` (an `at.size()` from before), moved as `how` says.
func move(first: int, how: Transform3D) -> void:
	for i in range(first, at.size()):
		at[i] = how * at[i]


## Joins up a grid of vertices just added: `across` to a row, `rows` of them.
func grid(first: int, across: int, rows: int, turned_over := false) -> void:
	for r in rows - 1:
		for i in across - 1:
			var a := first + r * across + i
			if turned_over:
				order.append_array([a, a + across, a + 1, a + 1, a + across, a + across + 1])
			else:
				order.append_array([a, a + 1, a + across, a + 1, a + across + 1, a + across])


## Each vertex faces the way its triangles do, on average. `apart`: every face keeps its own (call `split` first).
func mesh() -> ArrayMesh:
	var n := PackedVector3Array()
	n.resize(at.size())
	for i in range(0, order.size(), 3):
		var a := order[i]
		var b := order[i + 1]
		var c := order[i + 2]
		var f := (at[c] - at[a]).cross(at[b] - at[a])
		n[a] += f
		n[b] += f
		n[c] += f
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 1e-14 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = kind
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = order
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func ink(hex: String, through := 0.0) -> Color:
	var c := Color(hex).srgb_to_linear()
	c.a = through
	return c


## One blade of grass, folded along its middle, leaning over the way `turn` points.
func blade(foot: Vector3, turn: float, tall: float, wide: float, lean: float, low: Color, top: Color, rows := 9) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var side := Vector3(-sin(turn), 0, cos(turn))
	var first := at.size()
	for r in rows:
		var t := float(r) / (rows - 1)
		var mid := foot + out * tall * lean * t * t + Vector3.UP * tall * (t - lean * 0.45 * t * t * t)
		var w := wide * 0.5 * minf(1.0, 0.55 + t * 2.0) * pow(1.0 - t * 0.985, 0.62)
		var c := low.lerp(top, t)
		var twist := side.rotated(Vector3.UP, t * 0.5)
		for i in 3:
			var u := i - 1.0
			vertex(mid + twist * u * w + out * absf(u) * w * -0.42, c, Vector2(i * 0.5, t), GRASS)
	grid(first, 3, rows)


func tube(pts: PackedVector3Array, thick: PackedFloat32Array, c: Color, top: Color, sides := 5) -> void:
	var first := at.size()
	for r in pts.size():
		var along := (pts[mini(r + 1, pts.size() - 1)] - pts[maxi(r - 1, 0)]).normalized()
		var a := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
		var b := along.cross(a)
		for i in sides + 1:
			var t := TAU * i / sides
			vertex(pts[r] + (a * cos(t) + b * sin(t)) * thick[r], c.lerp(top, float(r) / (pts.size() - 1)), Vector2(float(i) / sides, float(r) / (pts.size() - 1)))
	grid(first, sides + 1, pts.size())


## A stem from the ground to `top`, a little bowed. Returns the way it points at the end.
func stem(top: Vector3, bow: Vector3, thick: float, low: Color, high: Color, rows := 7) -> Vector3:
	var pts := PackedVector3Array()
	var w := PackedFloat32Array()
	for r in rows:
		var t := float(r) / (rows - 1)
		pts.append(top * t + bow * 4.0 * t * (1.0 - t))
		w.append(thick * (1.0 - 0.45 * t))
	tube(pts, w, low, high)
	return (pts[rows - 1] - pts[rows - 2]).normalized()


## A leaflet of clover: a heart, drooping from where it's joined, cupped along its middle.
func leaflet(from: Vector3, turn: float, long: float, tilt: float, c: Color, edge: Color) -> void:
	var out := Vector3(cos(turn), tilt, sin(turn)).normalized()
	var side := Vector3(-sin(turn), 0, cos(turn))
	var up := side.cross(out).normalized() * -1.0
	if up.y < 0.0:
		up = -up
	var first := at.size()
	const ACROSS := 7
	const ROWS := 5
	for r in ROWS:
		var v := float(r) / (ROWS - 1)
		for i in ACROSS:
			var u := i / (ACROSS - 1.0) * 2.0 - 1.0
			var w := 0.60 * pow(sin(minf(v * 0.80 + 0.04, 0.5) * PI), 0.9) * (1.0 - 0.18 * smoothstep(0.75, 1.0, v))
			var reach := v * (1.0 - v * v * (0.20 * pow(1.0 - absf(u), 1.6) + 0.34 * pow(absf(u), 3.0)))
			var lift := 0.16 * absf(u) * w - 0.30 * v * v
			vertex(from + out * long * reach + side * u * w * long + up * lift * long, c.lerp(edge, v * 0.6), Vector2(u * 0.5 + 0.5, v), CLOVER)
	grid(first, ACROSS, ROWS)


## A ring of petals round `mid`, facing `face`.
func petals(mid: Vector3, face: Vector3, count: int, long: float, wide: float, cup: float, c: Color, start := 0.12) -> void:
	var a := face.cross(Vector3.RIGHT).normalized()
	var b := face.cross(a)
	for k in count:
		var t := TAU * k / count + (k % 3) * 0.03
		var out := a * cos(t) + b * sin(t)
		var side := face.cross(out)
		var first := at.size()
		for r in 6:
			var v := r / 5.0
			var w := wide * (0.40 + 0.60 * sin(minf(v * 1.15, 1.0) * PI * 0.62)) * (0.62 if r == 5 else 1.0)
			var p := mid + out * (start + long * v) + face * (cup * long * (v * v - 0.35 * v) - 0.02 * (k % 2))
			for i in 3:
				vertex(p + side * (i - 1.0) * w * 0.5 + face * (0.06 * long if i != 1 else 0.0), c, Vector2(i * 0.5, v), PETAL)
		grid(first, 3, 6)


func dome(mid: Vector3, face: Vector3, wide: float, tall: float, c: Color, pattern := MIDDLE, around := 14, rows := 5) -> void:
	var a := face.cross(Vector3.RIGHT if absf(face.x) < 0.9 else Vector3.UP).normalized()
	var b := face.cross(a)
	var first := at.size()
	for r in rows:
		var t := r / (rows - 1.0) * PI * 0.5
		for i in around + 1:
			var g := TAU * i / around
			vertex(mid + (a * cos(g) + b * sin(g)) * wide * cos(t) + face * tall * sin(t), c, Vector2(i / float(around), r / (rows - 1.0)), pattern)
	grid(first, around + 1, rows)


func ball(mid: Vector3, r: Vector3, c: Color, around := 10, rows := 7, rough := 0.0, rng: RandomNumberGenerator = null) -> void:
	var first := at.size()
	for j in rows:
		var t := PI * j / (rows - 1.0)
		for i in around + 1:
			var g := TAU * (i % around) / around
			var k := 1.0
			if rough > 0.0 and j > 0 and j < rows - 1:
				k += rough * (rng.randf() - 0.5) if i < around else 0.0
			if i == around:
				var same := at[first + j * (around + 1)]
				vertex(same, c, Vector2(1, t / PI))
			else:
				vertex(mid + Vector3(sin(t) * cos(g), cos(t), sin(t) * sin(g)) * r * k, c, Vector2(i / float(around), t / PI))
	grid(first, around + 1, rows, true)


## Turned on a lathe: [radius, height, colour] from the bottom up. A ring given twice makes a hard edge.
func turned(rings: Array, around := 22) -> void:
	var first := at.size()
	for ring in rings:
		for i in around + 1:
			var g := TAU * i / around
			vertex(Vector3(cos(g) * ring[0], ring[1], sin(g) * ring[0]), ring[2], Vector2(i / float(around), ring[1]))
	grid(first, around + 1, rings.size())


## Like `turned`, but its edge goes in and out `flutes` times, more the further up `rings` say (a fourth number): a bottle cap.
func fluted(rings: Array, flutes: int) -> void:
	var first := at.size()
	var around := flutes * 4
	for ring in rings:
		for i in around + 1:
			var g := TAU * i / around
			var r: float = ring[0] + ring[3] * cos(g * flutes)
			vertex(Vector3(cos(g) * r, ring[1], sin(g) * r), ring[2])
	grid(first, around + 1, rings.size())


## A round tube along a line of points, all one thickness.
func wire(pts: Array, thick: float, c: Color, sides := 6) -> void:
	var w := PackedFloat32Array()
	w.resize(pts.size())
	w.fill(thick)
	tube(PackedVector3Array(pts), w, c, c, sides)


func box(mid: Vector3, size: Vector3, c: Color) -> void:
	for face in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var a: Vector3 = Vector3(face.z, face.x, face.y)
		var b: Vector3 = (face as Vector3).cross(a)
		var first := at.size()
		for v in [-1, 1]:
			for u in [-1, 1]:
				vertex(mid + (face + a * u + b * v) * size * 0.5, c, Vector2(u, v))
		grid(first, 2, 2)


## A plank standing up: a flat shape (seen from the front, going round) with a thickness. `picture`: what part of the picture is on it.
func plank(outline: PackedVector2Array, thick: float, picture: Rect2, c := Color.WHITE) -> void:
	var tris := Geometry2D.triangulate_polygon(outline)
	for back in 2:
		var first := at.size()
		for p in outline:
			vertex(Vector3(p.x, p.y, thick * (0.5 - back)), c, picture.position + Vector2(p.x, -p.y) * picture.size)
		for i in range(0, tris.size(), 3):
			var t := [first + tris[i], first + tris[i + 1], first + tris[i + 2]]
			var n := (at[t[2]] - at[t[0]]).cross(at[t[1]] - at[t[0]]).z
			if (n > 0.0) != (back == 0):
				t = [t[0], t[2], t[1]]
			order.append_array(t)
	var mid := Vector2.ZERO
	for p in outline:
		mid += p / outline.size()
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		var first := at.size()
		var side := c * Color(0.8, 0.8, 0.86)
		for v: Array in [[p, 0.5], [q, 0.5], [p, -0.5], [q, -0.5]]:
			vertex(Vector3(v[0].x, v[0].y, thick * v[1]), side, picture.position + Vector2(v[0].x * 0.9, -v[0].y) * picture.size)
		var out := (p + q) * 0.5 - mid
		var t := [first, first + 1, first + 2]
		var n := (at[t[2]] - at[t[0]]).cross(at[t[1]] - at[t[0]])
		if Vector2(n.x, n.y).dot(out) > 0.0:
			order.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
		else:
			order.append_array([first, first + 2, first + 1, first + 1, first + 2, first + 3])
