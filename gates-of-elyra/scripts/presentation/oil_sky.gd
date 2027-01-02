class_name OilSky
extends SkyLayer
## Loftreach's sky and bridges where the world is painted in oils. OilGround paints the clouds and the land; this hangs the rope bridges, each one painted picture that
## gives under every foot on it and can unspool (assets/oil_bridge), and passes on the wind, the clouds parting and who is standing where. Its near rope is drawn
## again in the scenery, over whoever is on it. In the air: OilAir.

const FINE := 2.0            # texels a game px in a bridge's picture (its foot is given in OilGround.PX's, like everyone's)
const CELLS := 14
const NEAR := 7              # pieces of the near rope
const FEET := 8

var _ground: OilGround
var _painted: Dictionary = {}        # id -> { deck, mat, far (the posts and the frayed ends), rope: [], fed }
var _base := Vector2.ZERO


func build_in(ground: OilGround, sky: Dictionary, bounds: Rect2) -> void:
	_ground = ground
	_sky = sky
	_bounds = bounds
	_drift = WorldData.to_vec2((sky.get("clouds", {}) as Dictionary).get("drift", [9.0, -3.0]))
	_base = _drift
	_build_bridges()
	for b in _bridges:
		_hang(b)
	_air = OilAir.new()
	_air.name = "SkyAir"
	add_child(_air)
	_air.build(sky, self)


func _ready() -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _hang(b: Dictionary) -> void:
	var n := "bridge_" + String(b["id"])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/oil_bridge.gdshader")
	mat.set_shader_parameter("a", b["a"])
	mat.set_shader_parameter("u", b["u"])
	mat.set_shader_parameter("len", b["length"])
	var deck := MeshInstance2D.new()
	deck.name = n
	deck.texture = _ground.picture(n)
	deck.material = mat
	deck.position = ((b["a"] as Vector2) + (b["b"] as Vector2)) * 0.5
	deck.mesh = _sheet(deck.texture.get_size() * OilGround.PX / FINE, _ground.foot(n))
	add_child(deck)
	var p := { "deck": deck, "mat": mat, "rope": [], "fed": 0, "ends": [] }
	if b["hidden"]:
		for side in [-1.0, 1.0]:
			var f := _ground.stand("fray", (b["a"] as Vector2) + (b["n"] as Vector2) * 33.0 * side)
			add_child(f)
			(p["ends"] as Array).append(f)
	_painted[String(b["id"])] = p
	_unspool(b)


## The picture on a grid, so that it can bend.
func _sheet(size: Vector2, foot: Vector2) -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in CELLS + 1:
		for x in CELLS + 1:
			var q := Vector2(x, y) / CELLS
			v.append((q * size - foot) / OilGround.PX)
			uv.append(q)
			if x < CELLS and y < CELLS:
				var i := y * (CELLS + 1) + x
				idx.append_array([i, i + 1, i + CELLS + 2, i, i + CELLS + 2, i + CELLS + 1])
	var white := PackedColorArray()
	white.resize(v.size())
	white.fill(Color.WHITE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = white
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## The rope nearest you, again, in pieces that sort by where each one hangs: it passes over whoever is on the bridge. (Once the scenery is up.)
func rope(scenery: Node2D) -> void:
	for b in _bridges:
		var p: Dictionary = _painted[String(b["id"])]
		var n: Vector2 = b["n"]
		if n.y < 0.0:
			n = -n
		if n.y < 0.35:                 # (it runs up and down the picture: both its ropes are at your sides)
			continue
		var deck: MeshInstance2D = p["deck"]
		var foot := _ground.foot(deck.name)
		for i in NEAR:
			var ends := [i / float(NEAR), (i + 1.0) / NEAR].map(func(k: float) -> Vector2: return (b["a"] as Vector2).lerp(b["b"], k) + n * 33.0)
			var at: Vector2 = ((ends[0] + ends[1]) * 0.5 + Vector2(0, 1)) as Vector2
			var poly := Polygon2D.new()
			poly.position = at
			var pts := PackedVector2Array([ends[0] + Vector2(0, -25), ends[1] + Vector2(0, -25), ends[1] + Vector2(0, -7), ends[0] + Vector2(0, -7)])
			var uv := PackedVector2Array()
			for k in 4:
				uv.append((pts[k] - deck.position) * FINE + foot * FINE / OilGround.PX)
				pts[k] -= at
			poly.polygon = pts
			poly.uv = uv
			poly.texture = deck.texture
			poly.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			poly.material = p["mat"]
			poly.set_meta("understory", true)
			scenery.add_child(poly)
			(p["rope"] as Array).append(poly)
		_unspool(b)


func set_bridge_reveal(id: String, t: float) -> void:
	super.set_bridge_reveal(id, t)
	for b in _bridges:
		if String(b["id"]) == id:
			_unspool(b)


func _unspool(b: Dictionary) -> void:
	var p: Dictionary = _painted[String(b["id"])]
	var k: float = b["reveal"]
	p["mat"].set_shader_parameter("front", 1e6 if k >= 0.999 else float(b["length"]) * k - (0.0 if k > 0.0 else 1.0))
	for f: Node2D in p["ends"]:
		f.visible = k < 0.02
	for r: Node2D in p["rope"]:
		r.visible = k > 0.0


func set_below(tex: Texture2D, anchor: Vector2, parallax: float, amount: float, radius: float, alpha := 0.92) -> void:
	super.set_below(tex, anchor, parallax, amount, radius, alpha)
	var view := ViewCull.visible_world_rect(self, 0.0)
	_ground.part(tex, LrSky.below_center(anchor, view.get_center() if view.has_area() else anchor, parallax), radius, _below_amount)


func _process(delta: float) -> void:
	_time += delta
	if _drift_to != Vector2.ZERO and not _drift.is_equal_approx(_drift_to):
		_drift = _drift.lerp(_drift_to, 1.0 - exp(-0.25 * delta))
	_ground.drift += (_drift - _base) * delta             # (the paint itself runs the usual way)
	for b in _bridges:
		var p: Dictionary = _painted[String(b["id"])]
		var feet := _feet_on(b)
		if not feet.is_empty() or p["fed"] > 0:
			p["fed"] = mini(feet.size(), FEET)
			feet.resize(FEET)
			p["mat"].set_shader_parameter("feet", feet)
			p["mat"].set_shader_parameter("feet_n", p["fed"])
			p["mat"].set_shader_parameter("depth", float(_give.get("depth", 0.0)))
			p["mat"].set_shader_parameter("sigma", float(_give.get("sigma", 46.0)))
		for f: Node2D in p["ends"]:
			if f.visible:
				f.skew = 0.10 * sin(_time * 1.9 + f.position.y)
		if b["hidden"] and b["reveal"] > 0.0 and b["reveal"] < 1.0:
			queue_redraw()


## A glimmer where a bridge is coming out of the haze.
func _draw() -> void:
	for b in _bridges:
		if b["hidden"] and b["reveal"] > 0.0 and b["reveal"] < 1.0:
			var tip := (b["a"] as Vector2) + (b["u"] as Vector2) * float(b["length"]) * float(b["reveal"])
			for k in 9:
				var a := _time * 2.4 + k * 0.70
				var q := tip + Vector2(cos(a) * 16.0, sin(a * 1.3) * 32.0 - 6.0)
				draw_line(q, q + Vector2.from_angle(a + 1.0) * 6.0, Color(1.0, 0.97, 0.80, 0.9), 1.6, true)
