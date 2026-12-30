class_name GlowWood
extends Node
## What grows on GlowGround's moss, and the air over it: the helper a world's own director runs where its spec asks for that ground (Nocthollow's new look).
##
##   * PLANTS: a square of ground at a time as it comes near the view (GlowPlanting says what grows there), one square a frame. Those whose feet are in the
##     same narrow strip of a square are ONE drawing (a MultiMesh: one mesh drawn at many places), and each strip sorts by where it stands like anything
##     else in the scenery, so people walk behind some leaves and in front of others. Their light goes into the ground's map as they're planted. Squares
##     left far behind are let go.
##   * THINGS: the spec's props that have a picture here ("pictures" in the props entity: a prop's type -> a plant's kind, or one of the things), and its
##     trees, whose kinds name a "picture" of their own (they are TreeViews still, so an axe and the shears know them).
##   * WHAT'S TOUCHED: a prop that WorldArt says is flaring, or warm, blazes up here, whoever is walking about beside it.
##   * CREATURES: the planet's own (GlowCreature), drawn here where the server says they are.
##   * EVERYBODY: each frame, where people and their companions are, and how still people have been (GlowCalm): friends count just as you do.
##   * MOTES of light adrift in the air.
##
## Cost: a strip is one draw call, about 80 of them in view; nothing is redrawn, the shaders move it all. Pure presentation.

const STRIP := 11.0
const KEEP := 2                       # squares past the view a square is kept for
const MOTES := 110
const UNDER := 64                     # how many people and animals get a shade under them
const GLINTS := 72                    # soft pools of light under what comes, goes or flares
const BEAT := 1.0 / 15.0              # how often what's been touched is looked at
const FOLDS := { "moss": 0.0, "bits": 0.0, "lily": 0.0, "shard": 0.0, "grass": 0.55, "reeds": 0.4, "caps": 0.8, "puff": 0.45, "stars": 0.7 }      # how much each shuts when somebody walks up (1: all the way)
const THINGS_FOLD := { "bell": 0.5, "shroom": 0.16, "stalk": 0.35 }
const SWAYS := { "elder": 1.0, "crystal": 0.0, "moonstone": 0.0, "vent": 0.0, "bench": 0.0, "star": 0.0, "pearl": 0.0, "stalk": 0.8, "bell": 0.5 }      # (0.35 otherwise)
const TALL := { "shroom": [38.0, 92.0], "elder": [62.0, 140.0] }      # how wide and high somebody can be hidden behind one
const FEET := { "elder": 1.6, "bench": 1.3, "vent": 1.2, "moonstone": 0.9, "bell": 0.7, "stalk": 0.5, "star": 0.5, "pearl": 0.4 }      # how wide its shade is (0.85)
const ROOM := { "shroom": 34.0, "elder": 40.0, "bench": 34.0, "vent": 38.0, "moonstone": 26.0, "crystal": 30.0, "bloom": 24.0 }      # how far round it nothing grows (19)
const GOLD := Color(1.0, 0.58, 0.14)
const WARM_IS_GOLD := ["bloom"]       # what turns gold when it's warm; anything else just blazes
const TINTED := ["leafy", "frond", "grass", "cups", "fern", "caps", "moss", "bits", "reeds", "lily", "shard", "puff", "bloom", "stars", "fan"]
const SPREAD := { "leafy": 30.0, "frond": 32.0, "grass": 22.0, "cups": 26.0, "fern": 34.0, "caps": 38.0, "moss": 42.0, "bits": 15.0, "reeds": 18.0, "lily": 46.0,
	"shard": 40.0, "puff": 34.0, "bloom": 42.0, "stars": 26.0, "fan": 30.0, "crystal": 78.0, "stalk": 62.0, "moonstone": 46.0, "vent": 72.0, "star": 60.0, "pearl": 60.0,
	"shroom": 88.0, "bell": 84.0, "elder": 130.0 }
const HOW_BRIGHT := { "leafy": 0.10, "frond": 0.09, "grass": 0.07, "cups": 0.14, "fern": 0.16, "caps": 0.26, "moss": 0.20, "bits": 0.05, "reeds": 0.05, "lily": 0.34,
	"shard": 0.17, "puff": 0.14, "bloom": 0.26, "stars": 0.10, "fan": 0.09, "crystal": 0.34, "stalk": 0.34, "moonstone": 0.20, "vent": 0.36, "star": 0.0, "pearl": 0.0,
	"shroom": 0.42, "bell": 0.5, "elder": 0.34 }
const LIGHT_OF := { "shroom_0": Color(0.14, 0.95, 0.93), "shroom_1": Color(0.79, 0.26, 1.0), "shroom_2": Color(0.18, 0.42, 1.0), "bell_0": Color(1.0, 0.62, 0.16),
	"bell_1": Color(0.9, 0.18, 0.7), "elder_0": Color(0.14, 0.71, 0.86), "elder_1": Color(0.14, 0.71, 0.86),
	"crystal_0": Color(0.16, 0.55, 1.0), "crystal_1": Color(0.55, 0.28, 1.0), "crystal_2": Color(0.10, 0.90, 0.85), "stalk_0": Color(0.30, 0.95, 0.55), "stalk_1": Color(0.80, 0.24, 0.90),
	"moonstone_0": Color(0.12, 0.65, 0.95), "moonstone_1": Color(0.12, 0.65, 0.95), "vent_0": Color(0.12, 0.95, 0.85), "vent_1": Color(1.0, 0.55, 0.18),
	"star_0": Color(1.0, 0.66, 0.24), "pearl_0": Color(0.45, 0.75, 1.0) }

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
var _glints: MultiMesh                 # the soft pools of light under what comes, goes or flares
var _lit_now := 0
var _pictures: Dictionary = {}         # prop type -> plant's kind or thing
var _touchy: Array = []                # props that may be touched: { i: WorldArt's number, at, kind, colour, lit: how much it blazes, warm, node, strip, n, own }
var _late: Array = []                  # things that turned up since: [WorldArt's number, node]
var _known := 0                        # how many of WorldArt's props we've seen
var _beat := 0.0
var _creatures: Array = []             # GlowCreature
var _dressed: Dictionary = {}          # PalView's id -> true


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
	_glints = _lots(GLINTS, "glow_pool", "Glints")
	_place(data)
	_known = kit.world_art.interactable_count()
	_let_motes_go()
	_under = _lots(UNDER, "glow_shade", "Under")
	_look_who()
	update(0.0)


## One drawing on the moss of up to `n` soft shapes that come and go.
func _lots(n: int, shader: String, called: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = _quad
	mm.instance_count = n
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2))
	var node := MultiMeshInstance2D.new()
	node.name = called
	node.multimesh = mm
	node.material = ShaderMaterial.new()
	node.material.shader = load("res://assets/%s.gdshader" % shader)
	_ground.add_child(node)
	return mm


## The spec's own plants, things and trees, and what has to be kept clear.
func _place(data: Dictionary) -> void:
	var grows := _ground.planting
	for q in data.get("understory_clear", []):
		grows.keep_clear(Vector2(q[0], q[1]), float(q[2]) if q.size() > 2 else 40.0)
	var pools: Array = []
	for q in data.get("portals", []):
		grows.keep_clear(WorldData.to_vec2(q["position"]), 62.0)
		pools.append([WorldData.to_vec2(q["position"]) + Vector2(0, 6), WorldData.to_color(q["color"]) * 0.42, 96.0])
	var cfg := kit.style.entity("props")
	var feet: Array = []
	_pictures = cfg.get("pictures", {})
	var props: Array = data.get("props", [])
	for i in props.size():
		var p: Dictionary = props[i]
		var at := WorldData.to_vec2(p["position"])
		var n := String(_pictures.get(String(p["type"]), ""))
		if n == "":
			continue
		var kind := n.get_slice("_", 0)
		var pick := WorldData.variant_at(at, int(_of_kind[kind]))
		grows.keep_clear(at, float(ROOM.get(kind, 19.0)))
		var touchy := {}
		if bool(p.get("interactive", false)) or bool(p.get("flare", false)) or kind == "lily":
			touchy = { "i": i, "at": at, "kind": kind, "lit": 0.0, "warm": 0.0, "node": null, "strip": null, "n": 0, "own": Color.WHITE }
			_touchy.append(touchy)
		if kind in TINTED:
			var c := WorldData.to_color(p.get("color", [1, 1, 1]))
			var top := maxf(maxf(c.r, c.g), maxf(c.b, 0.01))
			c = Color(pow(c.r / top, 2.2), pow(c.g / top, 2.2), pow(c.b / top, 2.2))
			var sq := Vector2i((at / GlowPlanting.SIDE).floor())
			if not _placed.has(sq):
				_placed[sq] = []
			_placed[sq].append([kind, pick, at, c, float(p.get("size", 1.0)), 1.0, pick % 2 == 1, touchy])
			if not touchy.is_empty():
				touchy["colour"] = c
			continue
		if not n.contains("_"):
			n = "%s_%d" % [n, pick]
		var s := thing(n, at)
		s.name = String(p.get("id", n))
		if not touchy.is_empty():
			touchy["node"] = s
			touchy["colour"] = LIGHT_OF.get(n, Color(0.3, 0.8, 1.0))
		feet.append(["leafy", 0, at, Color.WHITE, FEET.get(kind, 0.85)])
		kit.scenery.add_child(s)
		if TALL.has(kind):
			_tall.append([s, TALL[kind][0], TALL[kind][1]])
		_shine(pools, n, at, 1.0)
	for t in kit.scenery.get_children():
		if t is TreeView and t.picture != "" and not t.is_queued_for_deletion():
			var way := _dress(t)
			var kind: String = t.picture.get_slice("_", 0)
			grows.keep_clear(t.position, float(ROOM.get(kind, 19.0)))
			feet.append(["leafy", 0, t.position, Color.WHITE, FEET.get(kind, 0.85)])
			_shine(pools, t.picture, t.position, way)
	_ground.add_light(pools)
	if not feet.is_empty():
		_ground.add_child(_shadows(feet, Vector2.ZERO))


## A thing's light on the moss round it. way: which way round it is.
static func _shine(pools: Array, n: String, at: Vector2, way: float) -> void:
	var kind := n.get_slice("_", 0)
	if LIGHT_OF.has(n) and float(HOW_BRIGHT[kind]) > 0.0:
		pools.append([at + Vector2(16.0 * way if kind == "bell" else 0.0, 2.0), LIGHT_OF[n] * float(HOW_BRIGHT[kind]), SPREAD[kind]])


## A tree of this world's in its picture: a mushroom, a spire... Returns which way round it is. It's never drawn again unless something happens to it: the
## shader sways it.
func _dress(tree: TreeView) -> float:
	var kind := tree.picture.get_slice("_", 0)
	var c: Array = _sheet["things"]["at"][tree.picture]
	var px := float(c[6])
	tree.tex = _cutout(c, 1.0)
	tree.stump_tex = _cutout(c, 0.2)
	tree.tex_scale = 1.0 / px
	tree.foot = (float(c[3]) - float(c[5])) / px
	tree.shadow_r = 0.0
	tree.glow_radius = 0.0
	tree.sway_gain = 0.0
	tree.see_through = TALL.has(kind)
	tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tree.material = _ground.material_for("thing")
	tree.self_modulate = Color(0.5, float(THINGS_FOLD.get(kind, 0.0)), float(SWAYS.get(kind, 0.35)))
	var own := GlowPlanting.shuffled(tree.position)
	var way := -1.0 if own > 0.5 else 1.0
	tree.scale = Vector2(way, 1.0) * lerpf(0.92, 1.12, fposmod(own * 7.0, 1.0))
	tree.queue_redraw()
	return way


## A thing's picture, with its foot in the middle of it: the lowest `share` of it.
func _cutout(c: Array, share: float) -> AtlasTexture:
	var high := roundf(float(c[3]) * share)
	var half := maxf(float(c[4]), float(c[2]) - float(c[4]))
	var t := AtlasTexture.new()
	t.atlas = load(GlowGround.ART + "things.png")
	t.region = Rect2(c[0], c[1] + float(c[3]) - high, c[2], high)
	t.margin = Rect2(half - float(c[4]), 0, half * 2.0 - float(c[2]), 0)
	return t


## One of the things that keep their own colours, standing at `at`.
func thing(n: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(GlowGround.ART + "things.png")
	s.region_enabled = true
	s.centered = false
	picture_of(s, n)
	s.scale = Vector2.ONE / float(_sheet["things"]["at"][n][6])
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = _ground.material_for("thing")
	s.self_modulate = Color(0.5, float(THINGS_FOLD.get(n.get_slice("_", 0), 0.0)), float(SWAYS.get(n.get_slice("_", 0), 0.35)))
	s.set_meta("understory", true)             # (cleared with the scenery on a rebuild)
	return s


func picture_of(s: Sprite2D, n: String) -> void:
	var c: Array = _sheet["things"]["at"][n]
	s.region_rect = Rect2(c[0], c[1], c[2], c[3])
	s.offset = -Vector2(c[4], c[5])


## A creature's body, in one of its three colours (GlowGround.TURNS).
func creature_part(n: String, sort: String) -> Sprite2D:
	var s := thing(n, Vector2.ZERO)
	s.material = _ground.material_for(sort)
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
	_lit_now = 0
	_beat += delta
	if _beat >= BEAT:
		_see_whats_touched(_beat)
		_beat = 0.0
	var wide := view.grow(60.0)
	for t: Dictionary in _touchy:
		if t["lit"] > 0.0 and wide.has_point(t["at"]):
			glint(t["at"], _own_light(t) * 0.55 * float(t["lit"]), 58.0)
	for c: GlowCreature in _creatures:
		if is_instance_valid(c.pal):
			c.step(delta, wide)
	for l: Array in _late:
		if l[1].visible and wide.has_point(l[1].position):
			glint(l[1].position, LIGHT_OF.get(l[2], Color.WHITE) * 0.34, 46.0)
	_glints.visible_instance_count = _lit_now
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
			for p: Array in _placed.get(sq, []):
				if not p[7].is_empty():
					p[7]["strip"] = null
	_plant(best)


## A soft pool of light on the moss, for this frame.
func glint(at: Vector2, c: Color, r: float) -> void:
	if _lit_now < GLINTS:
		_glints.set_instance_transform_2d(_lit_now, Transform2D(Vector2(r * 2.0, 0), Vector2(0, r * 1.5), at - Vector2(r, r * 0.75)))
		_glints.set_instance_color(_lit_now, c)
		_lit_now += 1


static func _own_light(t: Dictionary) -> Color:
	return (t["colour"] as Color).lerp(GOLD, float(t["warm"])) if t["kind"] in WARM_IS_GOLD else t["colour"]


## What WorldArt says of each prop that may be touched: just touched (it blazes, and dies down), or warm for a while; and whatever has turned up since (the
## world's secret), or been taken.
func _see_whats_touched(dt: float) -> void:
	var art := kit.world_art
	for t: Dictionary in _touchy:
		var warm := move_toward(float(t["warm"]), art.prop_warmth(t["i"]), dt * 1.5)
		var lit := maxf(art.prop_flare(t["i"]) * 1.1, warm * 0.8)
		if lit == t["lit"] and warm == t["warm"]:
			continue
		t["lit"] = lit
		t["warm"] = warm
		_show_lit(t)
	if art.interactable_count() != _known:
		for i in range(_known, art.interactable_count()):
			var n := String(_pictures.get(art.interactable_type(i), ""))
			if _sheet["things"]["at"].has(n):
				var s := thing(n, art.interactable_position(i))
				kit.scenery.add_child(s)
				_late.append([i, s, n])
		_known = art.interactable_count()
	for l: Array in _late:
		if is_instance_valid(l[1]):
			l[1].visible = not art.is_interactable_gone(l[0])


func _show_lit(t: Dictionary) -> void:
	var lit: float = t["lit"]
	if t["node"] != null:
		t["node"].self_modulate.r = 0.5 if lit <= 0.0 else 1.0 + lit * 0.7
	elif t["strip"] != null:
		var c := _own_light(t)
		c.a = (t["own"] as Color).a if lit <= 0.0 else 1.0 + lit
		(t["strip"] as MultiMesh).set_instance_color(t["n"], c)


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
		if p.size() > 7 and not p[7].is_empty():     # (one that may be touched: remember which it is)
			p[7]["strip"] = mm
			p[7]["n"] = i
			p[7]["own"] = Color(p[3].r, p[3].g, p[3].b, float(p[5]) * 0.5)
			if p[7]["lit"] > 0.0:
				_show_lit(p[7])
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
	for n in kit.scenery.get_children():
		if "glowing" in n and not n.glowing:
			n.glowing = true
		if n is PalView and not _dressed.has(n.get_instance_id()):
			_dressed[n.get_instance_id()] = true
			if GlowCreature.KINDS.has(n.species_name()):
				_creatures.append(GlowCreature.new(self, n))
	_creatures = _creatures.filter(func(c: GlowCreature) -> bool: return is_instance_valid(c.pal))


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
