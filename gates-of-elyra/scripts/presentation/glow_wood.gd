class_name GlowWood
extends Node
## What grows on GlowGround's moss, and the air over it: the helper a world's own director runs where its spec asks for that ground (Nocthollow's new look).
##
##   * PLANTS: a square of ground at a time as it comes near the view (GlowPlanting says what grows there), one square a frame. Those whose feet are in the
##     same narrow strip of a square are ONE drawing (a MultiMesh: one mesh drawn at many places), and each strip sorts by where it stands like anything
##     else in the scenery, so people walk behind some leaves and in front of others. Their light goes into the ground's map as they're planted. Squares
##     left far behind are let go.
##   * THINGS: the spec's props that have a picture here ("pictures" in the props entity: a prop's type -> a plant's kind, or one of the things).
##   * EVERYBODY: each frame, where people and their companions are, and how still people have been (GlowCalm): friends count just as you do.
##   * MOTES of light adrift in the air.
##
## Cost: a strip is one draw call, about 80 of them in view; nothing is redrawn, the shaders move it all. Pure presentation.

const STRIP := 11.0
const KEEP := 2                       # squares past the view a square is kept for
const MOTES := 110
const UNDER := 64                     # how many people and animals get a shade under them
const FOLDS := { "moss": 0.0, "bits": 0.0, "lily": 0.0, "grass": 0.55, "reeds": 0.4, "caps": 0.8 }      # how much each shuts when somebody walks up (1: all the way)
const THINGS_FOLD := { "bell": 0.5, "shroom": 0.16 }
const TINTED := ["leafy", "frond", "grass", "cups", "fern", "caps", "moss", "bits", "reeds", "lily"]
const SPREAD := { "leafy": 30.0, "frond": 32.0, "grass": 22.0, "cups": 26.0, "fern": 34.0, "caps": 38.0, "moss": 42.0, "bits": 15.0, "reeds": 18.0, "lily": 46.0,
	"shroom": 88.0, "bell": 84.0, "elder": 130.0 }
const HOW_BRIGHT := { "leafy": 0.10, "frond": 0.09, "grass": 0.07, "cups": 0.14, "fern": 0.16, "caps": 0.26, "moss": 0.20, "bits": 0.05, "reeds": 0.05, "lily": 0.34,
	"shroom": 0.42, "bell": 0.5, "elder": 0.34 }
const LIGHT_OF := { "shroom_0": Color(0.14, 0.95, 0.93), "shroom_1": Color(0.79, 0.26, 1.0), "shroom_2": Color(0.18, 0.42, 1.0), "bell_0": Color(1.0, 0.62, 0.16),
	"bell_1": Color(0.9, 0.18, 0.7), "elder_0": Color(0.14, 0.71, 0.86) }

var kit: WorldKit
var _ground: GlowGround
var _calm := GlowCalm.new()
var _sheet: Dictionary = {}           # data/nh_glow.json
var _cell_of: Dictionary = {}         # a plant's picture -> its number in the shader's list
var _of_kind: Dictionary = {}         # kind -> how many pictures
var _squares: Dictionary = {}         # Vector2i -> [its strips]
var _lit: Dictionary = {}             # squares whose light is in the map (once is enough)
var _placed: Dictionary = {}          # square -> the spec's own plants there
var _tall: Array = []                 # things a person can be hidden by: [node, how wide, how high]
var _alive: Array = []
var _people: Array = []               # how still each person near is (GlowCalm)
var _look := 0.0
var _wings: Array = []                # the drifting lights a net catches (WingView): they hold their light by the same rule
var _quad: ArrayMesh
var _shade := ShaderMaterial.new()
var _motes: MultiMeshInstance2D
var _under: MultiMesh                  # the shade under everybody's feet


func setup(k: WorldKit, ground: GlowGround, data: Dictionary) -> void:
	name = "GlowWood"
	kit = k
	_ground = ground
	_sheet = WorldData.load_json("res://data/nh_glow.json")
	var cells := PackedVector4Array()
	var size := WorldData.to_vec2(_sheet["plants"]["size"])
	for n: String in _sheet["plants"]["at"]:
		var c: Array = _sheet["plants"]["at"][n]
		_cell_of[n] = cells.size()
		cells.append(Vector4(c[0] / size.x, c[1] / size.y, c[2] / size.x, c[3] / size.y))
	cells.resize(64)
	for n: String in _sheet["plants"]["at"].keys() + _sheet["things"]["at"].keys():
		_of_kind[n.get_slice("_", 0)] = int(_of_kind.get(n.get_slice("_", 0), 0)) + 1
	_ground.material_for("plant").set_shader_parameter("cells", cells)
	_quad = ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_VERTEX]
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_shade.shader = load("res://assets/glow_shade.gdshader")
	kit.scenery.get_parent().add_child(_ground.air())
	kit.scenery.get_parent().move_child(_ground.air(), kit.scenery.get_index() + 1)
	_place(data)
	_let_motes_go()
	_under = MultiMesh.new()
	_under.transform_format = MultiMesh.TRANSFORM_2D
	_under.use_colors = true
	_under.mesh = _quad
	_under.instance_count = UNDER
	_under.visible_instance_count = 0
	_under.custom_aabb = AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2))
	var shade := MultiMeshInstance2D.new()
	shade.name = "Under"
	shade.multimesh = _under
	shade.material = _shade
	shade.z_index = 0
	_ground.add_child(shade)
	_look_who()
	update(0.0)


## The spec's own plants and things, and what has to be kept clear.
func _place(data: Dictionary) -> void:
	var clear := _ground.planting.clear
	for q in data.get("understory_clear", []):
		clear.append([Vector2(q[0], q[1]), float(q[2]) if q.size() > 2 else 40.0])
	for q in data.get("portals", []):
		clear.append([WorldData.to_vec2(q["position"]), 46.0])
	var cfg := kit.style.entity("props")
	var pools: Array = []
	var feet: Array = []
	for p: Dictionary in data.get("props", []):
		var at := WorldData.to_vec2(p["position"])
		var n := String((cfg.get("pictures", {}) as Dictionary).get(String(p["type"]), ""))
		if n == "":
			continue
		var kind := n.get_slice("_", 0)
		var pick := WorldData.variant_at(at, int(_of_kind[kind]))
		clear.append([at, 34.0 if kind in ["shroom", "elder", "bench"] else 19.0])
		if kind in TINTED:
			var c := WorldData.to_color(p.get("color", [1, 1, 1]))
			var top := maxf(maxf(c.r, c.g), maxf(c.b, 0.01))
			c = Color(pow(c.r / top, 2.2), pow(c.g / top, 2.2), pow(c.b / top, 2.2))
			var sq := Vector2i((at / GlowPlanting.SIDE).floor())
			if not _placed.has(sq):
				_placed[sq] = []
			_placed[sq].append([kind, pick, at, c, float(p.get("size", 1.0)), 1.0, pick % 2 == 1])
			continue
		if not n.contains("_"):
			n = "%s_%d" % [n, pick]
		var s := thing(n, at)
		s.name = String(p.get("id", n))
		feet.append(["leafy", 0, at, Color.WHITE, { "elder": 1.6, "bench": 1.3, "bell": 0.7 }.get(kind, 0.85)])
		kit.scenery.add_child(s)
		if kind in ["shroom", "elder"]:
			_tall.append([s, 38.0 if kind == "shroom" else 62.0, 92.0 if kind == "shroom" else 140.0])
		if LIGHT_OF.has(n):
			pools.append([at + Vector2(16 if kind == "bell" else 0, 2), LIGHT_OF[n] * float(HOW_BRIGHT[kind]), SPREAD[kind]])
	_ground.add_light(pools)
	if not feet.is_empty():
		_ground.add_child(_shadows(feet, Vector2.ZERO))


## One of the things that keep their own colours, standing at `at`.
func thing(n: String, at: Vector2) -> Sprite2D:
	var c: Array = _sheet["things"]["at"][n]
	var s := Sprite2D.new()
	s.texture = load(GlowGround.ART + "things.png")
	s.region_enabled = true
	s.region_rect = Rect2(c[0], c[1], c[2], c[3])
	s.centered = false
	s.offset = -Vector2(c[4], c[5])
	s.scale = Vector2.ONE / float(c[6])
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = _ground.material_for("thing")
	s.self_modulate = Color(0.5, float(THINGS_FOLD.get(n.get_slice("_", 0), 0.0)), 1.0 if n.begins_with("elder") else 0.35)
	s.set_meta("understory", true)             # (cleared with the scenery on a rebuild)
	return s


func update(delta: float) -> void:
	var view := ViewCull.visible_world_rect(kit.scenery, 0.0)
	if not view.has_area():                    # (no camera yet, or no window)
		view = Rect2(kit.player.position - Vector2(240, 135), Vector2(480, 270))
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_who()
	_ground.follow(view)
	_grow(view)
	_tell(minf(delta, 0.1), view)
	for t: Array in _tall:                     # you can always see yourself
		var s: Sprite2D = t[0]
		var hides := false
		for who: Node2D in [kit.player, kit.companion]:
			var d := who.position - s.position
			hides = hides or (who.visible and d.y < -1.0 and d.y > -float(t[2]) and absf(d.x) < float(t[1]))
		s.self_modulate.a = move_toward(s.self_modulate.a, 0.42 if hides else 1.0, delta * 2.0)
	for w in _wings:
		if is_instance_valid(w):
			var k := lerpf(w.modulate.r, 0.10 + 0.90 * still_at(w.position), 1.0 - exp(-delta * 6.0))
			w.modulate = Color(k, k, k)
	_motes.position = view.position
	(_motes.material as ShaderMaterial).set_shader_parameter("view", Vector4(view.position.x, view.position.y, view.size.x, view.size.y))


## Plants the nearest square that's wanted and isn't there, and lets go of what's far behind.
func _grow(view: Rect2) -> void:
	var a := Vector2i((view.grow(70.0).position / GlowPlanting.SIDE).floor())
	var b := Vector2i((view.grow(70.0).end / GlowPlanting.SIDE).floor())
	var mid := view.get_center() / GlowPlanting.SIDE - Vector2(0.5, 0.5)
	var best := Vector2i.MAX
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var sq := Vector2i(x, y)
			if not _squares.has(sq) and (best == Vector2i.MAX or Vector2(sq).distance_squared_to(mid) < Vector2(best).distance_squared_to(mid)):
				best = sq
	if best == Vector2i.MAX:
		return
	for sq: Vector2i in _squares.keys():
		if sq.x < a.x - KEEP or sq.y < a.y - KEEP or sq.x > b.x + KEEP or sq.y > b.y + KEEP:
			for n: Node in _squares[sq]:
				n.queue_free()
			_squares.erase(sq)
	_plant(best)


func growing() -> bool:
	return _squares.is_empty()


func _plant(sq: Vector2i) -> void:
	var what := _ground.planting.square(sq)
	var plants: Array = what["plants"] + _placed.get(sq, [])
	var strips: Dictionary = {}
	for p: Array in plants:
		var k := floori(p[2].y / STRIP)
		if not strips.has(k):
			strips[k] = []
		strips[k].append(p)
	var made: Array = []
	if not plants.is_empty():
		var n := _shadows(plants, Vector2(sq) * GlowPlanting.SIDE)
		_ground.add_child(n)
		made.append(n)
	if not what["bits"].is_empty():
		var n := _strip(what["bits"], Vector2(sq) * GlowPlanting.SIDE)
		_ground.add_child(n)
		made.append(n)
	for k: int in strips:
		var ps: Array = strips[k]
		ps.sort_custom(func(p: Array, q: Array) -> bool: return p[2].y < q[2].y)
		var n := _strip(ps, Vector2(sq.x * GlowPlanting.SIDE, (k + 0.5) * STRIP))
		n.set_meta("understory", true)
		kit.scenery.add_child(n)
		made.append(n)
	_squares[sq] = made
	if not _lit.has(sq):
		_lit[sq] = true
		var pools: Array = []
		for p: Array in plants:
			pools.append([p[2] + Vector2(0, -3), (p[3] as Color) * float(HOW_BRIGHT[p[0]]) * float(p[5]), float(SPREAD[p[0]]) * float(p[4])])
		_ground.add_light(pools)


## The dark under a square's plants, one drawing.
func _shadows(plants: Array, at: Vector2) -> MultiMeshInstance2D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = _quad
	mm.instance_count = plants.size()
	for i in plants.size():
		var p: Array = plants[i]
		var r := float(SPREAD[p[0]]) * float(p[4]) * 0.62
		var thick := 0.0 if p[0] in ["reeds", "lily"] else 0.42 if p[0] == "grass" else 0.72
		mm.set_instance_transform_2d(i, Transform2D(Vector2(r * 2.0, 0), Vector2(0, r * 1.0), p[2] - at - Vector2(r, r * 0.45)))
		mm.set_instance_color(i, Color(1, 1, 1, thick))
	var m := MultiMeshInstance2D.new()
	m.multimesh = mm
	m.material = _shade
	m.position = at
	return m


## One strip's worth of plants: one drawing, whose own place is `at`.
func _strip(plants: Array, at: Vector2) -> MultiMeshInstance2D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = plants.size()
	for i in plants.size():
		var p: Array = plants[i]
		var n := "%s_%d" % [p[0], posmod(int(p[1]), int(_of_kind[p[0]]))]
		var c: Array = _sheet["plants"]["at"][n]
		var k := float(p[4]) / float(c[6])
		var w := float(c[2]) * k
		var h := float(c[3]) * k
		var foot := Vector2(float(c[4]), float(c[5])) * k
		# (its place is its FOOT, so the shader knows where it stands: the picture hangs from there by its custom numbers)
		mm.set_instance_transform_2d(i, Transform2D(Vector2(-w if p[6] else w, 0), Vector2(0, h), p[2] - at))
		mm.set_instance_color(i, Color(p[3].r, p[3].g, p[3].b, float(p[5]) * 0.5))
		mm.set_instance_custom_data(i, Color(float(_cell_of[n]), float(FOLDS.get(p[0], 1.0)), foot.x / w, foot.y / h))
	var m := MultiMeshInstance2D.new()
	m.multimesh = mm
	m.texture = load(GlowGround.ART + "plants.png")
	m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	m.material = _ground.material_for("plant")
	m.position = at
	return m


func _look_who() -> void:
	_alive.clear()
	_wings = kit.scenery.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Wing"))
	for n: Node2D in [kit.player, kit.companion] + kit.presence.drawn_nodes():
		if n != null:
			_alive.append(n)
			if n.material == null or n.material is CanvasItemMaterial:
				n.material = _ground.material_for("people" if n is PlayerView else "walks")


func _tell(delta: float, view: Rect2) -> void:
	var near := view.grow(260.0)
	var ids: Array = []
	var who: Array = []
	_people.clear()
	var shades := 0
	for n in _alive:                       # (somebody may have left since we last looked)
		if not is_instance_valid(n) or not n.visible or not near.has_point(n.position):
			continue
		var id: int = n.get_instance_id()
		ids.append(id)
		var p := _calm.walk(id, n.position, delta)
		var person := n is PlayerView
		if person:
			_people.append(p)
		who.append([n.position, p["near"], 1.0 if person else -1.0, p["quick"], p["slow"]])
		if shades < UNDER:
			var wide := 22.0 if person else 32.0
			_under.set_instance_transform_2d(shades, Transform2D(Vector2(wide, 0), Vector2(0, 9.0), n.position - Vector2(wide * 0.5, 4.5)))
			_under.set_instance_color(shades, Color(1, 1, 1, 0.85))
			shades += 1
	_under.visible_instance_count = shades
	_calm.keep(ids)
	_ground.set_people(who)


## How bright it is somewhere just now, 0..1.
func still_at(at: Vector2) -> float:
	return GlowCalm.level_at(at, _people)


## Somebody walking within `reach` of a place: { at, how near 0..1 }, or nothing. What lives here shies from them.
func who_stirs(at: Vector2, reach: float) -> Dictionary:
	var out: Dictionary = {}
	for p: Dictionary in _people:
		var near := 1.0 - (p["at"] as Vector2).distance_to(at) / reach
		if p["still"] < GlowCalm.WAIT and near > float(out.get("near", 0.0)):
			out = { "at": p["at"], "near": near }
	return out


func _let_motes_go() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = _quad
	mm.instance_count = MOTES
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in MOTES:
		mm.set_instance_transform_2d(i, Transform2D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf_range(0.35, 1.0), rng.randf()))
		var k := rng.randf()
		mm.set_instance_color(i, Color(0.35, 0.9, 1.0) if k < 0.5 else Color(0.6, 1.0, 0.75) if k < 0.75 else Color(0.85, 0.6, 1.0) if k < 0.92 else Color(1.0, 0.8, 0.5))
	mm.custom_aabb = AABB(Vector3(-50, -50, -1), Vector3(4000, 4000, 2))
	_motes = MultiMeshInstance2D.new()
	_motes.name = "Motes"
	_motes.multimesh = mm
	_motes.material = _ground.material_for("mote")
	kit.scenery.get_parent().add_child(_motes)
	kit.scenery.get_parent().move_child(_motes, kit.scenery.get_index() + 1)
