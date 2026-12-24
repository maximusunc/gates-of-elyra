extends Node3D
## Garden3D: Thimblewick in real 3D, being tried out (docs/world-mediums-design.md): one small spot of it, drawn live from where an ant would stand. The
## flat world goes on underneath exactly as it always does (walking, the companion's mind, its errand through the fence, taps, the HUD);
## this only draws it. The camera is the inside view's own (ViewProjection), so what you tap is what you see.
##
## Kept light for phones: no engine lights or shadows (light.gdshaderinc), plants of a kind drawn together a patch at a time (MultiMesh:
## one mesh drawn many times in one go), and nothing rebuilt as you walk.

const HERE := "res://tools/antart/garden3d/"
const ART := "res://assets/sprites/ant/"
const PX := 32.0                                   # game px to one of the models' units
const Shapes := preload("res://tools/antart/garden3d/shapes.gd")
const Plants := preload("res://tools/antart/garden3d/plants.gd")
const Being := preload("res://tools/antart/garden3d/being.gd")
const Spot := preload("res://tools/antart/garden3d/spot.gd")
const TO_SUN := Vector3(-0.50, 0.66, -0.52)
const PATCH := 7.0                                 # units, a patch of plants drawn together
const SUN_WIDE := 30.0
const BODY_WIDE := 6.0
const DEEP := 60.0

var peeking := 0.0                                 # 0 your own view .. 1 down at the hole in the fence

var _world: Node
var _cam: Camera3D
var _body_vp: SubViewport
var _body_cam: Camera3D
var _mats: Array[ShaderMaterial] = []              # everything the light falls on
var _plants: ShaderMaterial
var _motes: ShaderMaterial
var _sky: MeshInstance3D
var _you: Node3D
var _them: Node3D
var _coat := -1
var _look: Dictionary
var _fetch: FetchDirector
var _finds := {}                                   # where one lies -> what's drawn there
var _carried: MeshInstance3D
var _trail: MeshInstance3D
var _trail_mat: ShaderMaterial
var _trail_pts: Array = []
var _shaders := {}
var _smell := 0.0
var _beyond := false                               # it has got well past the fence (so, near it again, it is on its way back)
var _boxes := {}


# ------------------------------------------------------------------------------------------------ building it, a step at a time

func setup(world: Node, look: Dictionary) -> void:
	_world = world
	_look = look
	var v: PerspectiveView = world._perspective
	v._layer.visible = false                       # its own ground and sky, and the two pictures they're made from
	v._near.render_target_update_mode = SubViewport.UPDATE_DISABLED
	v._far.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world._scenery.visible = false
	world._world_art.visible = false
	for d in world.find_children("*", "", true, false):
		if d is FetchDirector:
			_fetch = d
	_cam = Camera3D.new()
	_cam.cull_mask = 1
	_cam.environment = _plain(Color(0.24, 0.56, 0.60))
	add_child(_cam)
	_cam.make_current()
	process_priority = 110                         # after PerspectiveView
	_ground()
	_sky_and_motes()
	follow(0.0)


static func _plain(c: Color) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = c
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	return e


func _shader(name: String) -> Shader:
	if not _shaders.has(name):
		_shaders[name] = load(HERE + name + ".gdshader")
	return _shaders[name]


func _lit(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(name)
	m.set_shader_parameter("to_sun", TO_SUN.normalized())
	m.set_shader_parameter("sun_on", 0.0)
	_mats.append(m)
	return m


func paint(c: Color, shine := 0.0) -> ShaderMaterial:
	var m := _lit("thing")
	m.set_shader_parameter("colour", c)
	m.set_shader_parameter("shine", shine)
	m.set_shader_parameter("soft", 1.0)
	return m


func _put(mesh: Mesh, mat: Material, at := Vector3.ZERO, layers := 3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.layers = layers      # 1 what you see, 2 what the sun sees
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _ground() -> void:
	var m := _lit("ground")
	m.set_shader_parameter("soil", load(ART + "soil.png"))
	m.set_shader_parameter("sand", load(ART + "sand.png"))
	var pts := PackedVector2Array()
	for p: Vector2 in Spot.PATH:
		pts.append(p / PX)
	m.set_shader_parameter("path", pts)
	var p := PlaneMesh.new()
	p.size = Vector2(90, 90)
	_put(p, m, _up(Spot.AREA.get_center()), 1)


func _sky_and_motes() -> void:
	var m := ShaderMaterial.new()
	m.shader = _shader("sky")
	m.set_shader_parameter("far_garden", load(ART + "far.png"))
	m.set_shader_parameter("to_sun", TO_SUN.normalized())
	m.render_priority = -10
	var s := SphereMesh.new()
	s.radius = 40.0
	s.height = 80.0
	s.radial_segments = 24
	s.rings = 12
	_sky = _put(s, m, Vector3.ZERO, 1)
	_motes = ShaderMaterial.new()
	_motes.shader = _shader("mote")
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var where := []
	for i in 70:
		where.append(Transform3D(Basis.IDENTITY, Vector3(r.randf_range(0, 9), r.randf_range(0, 3.6), r.randf_range(0, 9))))
	var many := _many(q, where, _motes, 1)
	many.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))


static func _up(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x / PX, y, p.y / PX)


func _many(mesh: Mesh, where: Array, mat: Material, layers := 3, tints: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tints.is_empty()
	mm.mesh = mesh
	mm.instance_count = where.size()
	for i in where.size():
		mm.set_instance_transform(i, where[i])
		if mm.use_colors:
			mm.set_instance_color(i, tints[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.layers = layers
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Everything that grows, where the spec's `trees` say, and small stuff between.
func plant(trees: Array) -> void:
	_plants = _lit("plant")
	var kinds: Dictionary = Plants.all()
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var patches := {}
	for t in trees:
		var kind := String(t[2])
		if kinds.has(kind):
			var size := r.randf_range(0.82, 1.18)
			_add(patches, r, kinds, kind, Vector2(t[0], t[1]), size)
			for i in (2 if kind == "grass" else 3):
				_add(patches, r, kinds, "low", Vector2(t[0], t[1]) + Vector2.from_angle(r.randf() * TAU) * r.randf_range(10, 24), r.randf_range(0.6, 1.1))
	# short grass along the feet of the fence, and thin on the edges of the path
	for i in 420:
		var p := Vector2(r.randf_range(Spot.AREA.position.x - 100, Spot.AREA.end.x + 100), Spot.GAP.y + [-11.0, 12.0][i % 2] + r.randf_range(-6, 6))
		if absf(p.x - Spot.GAP.x) > 15.0:
			_add(patches, r, kinds, "low", p, r.randf_range(0.3, 0.75))
	for i in 260:
		var at := Vector2(r.randf_range(Spot.AREA.position.x, Spot.AREA.end.x), r.randf_range(Spot.AREA.position.y, Spot.AREA.end.y))
		var d: float = Spot.off(at, Spot.PATH)
		if d > 31.0 and d < 60.0 and absf(at.y - Spot.GAP.y) > 16.0:
			_add(patches, r, kinds, "low", at, r.randf_range(0.25, 0.6))
	for key in patches:
		var one: Dictionary = patches[key]
		_many(kinds[one["kind"]][one["which"]], one["where"], _plants, 3, one["tints"])


func _add(patches: Dictionary, r: RandomNumberGenerator, kinds: Dictionary, kind: String, at: Vector2, size: float) -> void:
	var which := r.randi() % (kinds[kind] as Array).size()
	var key := "%s %d %d %d" % [kind, which, floori(at.x / PX / PATCH), floori(at.y / PX / PATCH)]
	if not patches.has(key):
		patches[key] = { "kind": kind, "which": which, "where": [], "tints": [] }
	var turn := r.randf() * TAU if kind in ["grass", "low", "clover"] else r.randf_range(-0.5, 0.5)      # (flowers look to the sun)
	patches[key]["where"].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, size, size)), _up(at)))
	var g := r.randf_range(0.80, 1.18)
	patches[key]["tints"].append(Color(g * r.randf_range(0.85, 1.12), g, g * r.randf_range(0.8, 1.3), 1.0))


## The fence, the reel of red cotton and its thread, pebbles and dew.
func build_things(trees: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	const WIDE := 0.305
	const TALL := 5.5
	var pic := Rect2(0.5, 0.985, 0.44 / WIDE, 0.92 / TALL)
	var woods: Array[ShaderMaterial] = []
	for i in 3:
		var m := _lit("thing")
		m.set_shader_parameter("picture", load(ART + "picket%d@3x.png" % i))
		m.set_shader_parameter("has_picture", 1.0)
		woods.append(m)
	var h := WIDE * 0.5
	var whole := Shapes.new()
	whole.plank(PackedVector2Array([Vector2(-h, -0.1), Vector2(h, -0.1), Vector2(h, 4.95), Vector2(0, TALL), Vector2(-h, 4.95)]), 0.10, pic)
	var plank := whole.mesh()
	var lots := {}
	for t in trees:
		if String(t[2]) == "picket":
			var i := r.randi() % 3
			var key := Vector2i(i, floori(float(t[0]) / PX / PATCH))
			if not lots.has(key):
				lots[key] = []
			lots[key].append(Transform3D(Basis(Vector3.FORWARD, r.randf_range(-0.012, 0.012)) * Basis(Vector3.RIGHT, r.randf_range(-0.012, 0.012)), _up(Vector2(t[0], t[1]), r.randf_range(-0.16, 0.05))))
	for key: Vector2i in lots:
		_many(plank, lots[key], woods[key.x])
	# the one that's snapped off short, still hanging from its rail: a way through for someone small
	var snapped := Shapes.new()
	snapped.plank(PackedVector2Array([Vector2(-h, 0.60), Vector2(-h * 0.6, 0.50), Vector2(-h * 0.35, 0.66), Vector2(0.02, 0.47), Vector2(h * 0.4, 0.62), Vector2(h * 0.7, 0.52), Vector2(h, 0.70), Vector2(h, 4.95), Vector2(0, TALL), Vector2(-h, 4.95)]), 0.10, pic)
	_put(snapped.mesh(), woods[1], _up(Spot.GAP)).rotation.z = 0.02
	var rail := _lit("thing")
	rail.set_shader_parameter("colour", Color("#a9a6c4"))
	for y in [1.45, 4.1]:
		var b := BoxMesh.new()
		b.size = Vector3(44, 0.32, 0.12)
		_put(b, rail, _up(Spot.GAP + Vector2(0, -4), y))
	# the reel
	var wood := Shapes.ink("#b98a55", 1.0)
	var red := Shapes.ink("#c4202c", 1.0)
	var end := Shapes.new()
	for y in [0.0, 1.45]:
		end.turned([[0.0, y, wood], [0.44, y, wood], [0.50, y + 0.04, wood], [0.50, y + 0.16, wood], [0.44, y + 0.2, wood], [0.44, y + 0.2, wood], [0.0, y + 0.2, wood]])
	_put(end.mesh(), _lit("thing"), _up(Spot.REEL))
	var wound := Shapes.new()
	wound.turned([[0.30, 0.19, red], [0.40, 0.22, red], [0.415, 0.8, red], [0.40, 1.42, red], [0.30, 1.46, red]], 28)
	var cotton := _lit("thing")
	cotton.set_shader_parameter("threads", 1.0)
	cotton.set_shader_parameter("soft", 0.5)
	_put(wound.mesh(), cotton, _up(Spot.REEL))
	var thread := Shapes.new()
	var pts := PackedVector3Array()
	var thick := PackedFloat32Array()
	var run := Curve2D.new()
	for p: Array in [[Vector2(566, -631), Vector2(20, 14)], [Vector2(598, -650), Vector2(14, -18)], [Vector2(622, -640), Vector2(10, -14)], [Vector2(634, -676), Vector2(2, -14)], [Vector2(637, -716), Vector2(4, -20)], [Vector2(676, -770), Vector2(16, -20)], [Vector2(712, -806), Vector2(8, -6)]]:
		run.add_point(p[0], -p[1], p[1])
	var long := run.get_baked_length()
	for i in 90:
		var p := run.sample_baked(long * i / 89.0)
		pts.append(_up(p, 0.035 + 0.02 * sin(i * 0.9) + (0.5 if i == 0 else 0.0)))
		thick.append(0.026)
	thread.tube(pts, thick, red, red, 5)
	var t := _lit("thing")
	t.set_shader_parameter("soft", 0.5)
	_put(thread.mesh(), t)
	# pebbles, most of them along the path
	var stones: Array[ArrayMesh] = []
	for i in 3:
		var s := Shapes.new()
		s.ball(Vector3.ZERO, Vector3(1, 0.62, 0.8), Color.WHITE, 8, 6, 0.35, r)
		stones.append(s.mesh())
	var lying := [[], [], []]
	var tints := [[], [], []]
	for i in 520:
		var k := r.randf_range(0, Spot.PATH.size() - 1.001)
		var at: Vector2 = (Spot.PATH[int(k)] as Vector2).lerp(Spot.PATH[int(k) + 1], fmod(k, 1.0)) + Vector2.from_angle(r.randf() * TAU) * (r.randf_range(24, 46) if i % 3 else r.randf_range(0, 60))
		var size := 0.03 + 0.17 * pow(r.randf(), 4.0)
		if Spot.off(at, Spot.PATH) < 20.0:
			size = minf(size, 0.05)
		if absf(at.y - Spot.GAP.y) < 12.0 and size > 0.06:
			continue
		lying[i % 3].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * size), _up(at, size * 0.2)))
		tints[i % 3].append(Color([Color("#8f86b0"), Color("#b98f86"), Color("#7f97c0"), Color("#c9bda4"), Color("#5d5878")][r.randi() % 5]).srgb_to_linear())
	for i in 3:
		_many(stones[i], lying[i], _lit("thing"), 3, tints[i])
	# dew, on the ground and along the path
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 11
	var drops := []
	for i in 46:
		var at := Vector2(r.randf_range(380, 860), r.randf_range(-690, -300))
		if Spot.off(at, Spot.PATH) > 26.0:
			var size := r.randf_range(0.05, 0.22)
			drops.append(Transform3D(Basis.IDENTITY.scaled(Vector3(size, size * 0.9, size)), _up(at, size * 0.8)))
	_many(ball, drops, _lit("dew"), 1)


## What the sun can see of all that, drawn once.
func cast_shadows() -> void:
	var vp := _sun_view(2048, 2, SUN_WIDE)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam: Camera3D = vp.get_child(0)
	_aim(cam, _up(Vector2(630, -580), 1.2))
	_body_vp = _sun_view(512, 4, BODY_WIDE)
	_body_cam = _body_vp.get_child(0)
	for m in _mats:
		m.set_shader_parameter("sun_map", vp.get_texture())
		m.set_shader_parameter("body_map", _body_vp.get_texture())
		m.set_shader_parameter("sun_from", _from_sun(cam, SUN_WIDE))
		m.set_shader_parameter("sun_on", 1.0)
	_aim(_body_cam, _up(Spot.START))


func _sun_view(size: int, layer: int, wide: float) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(size, size)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = wide
	cam.near = 0.05
	cam.far = DEEP
	cam.cull_mask = layer
	cam.environment = _plain(Color.WHITE)
	vp.add_child(cam)
	add_child(vp)
	return vp


func _aim(cam: Camera3D, at: Vector3) -> void:
	cam.global_transform = Transform3D(Basis.looking_at(-TO_SUN.normalized(), Vector3.UP), at + TO_SUN.normalized() * DEEP * 0.5)


func _from_sun(cam: Camera3D, wide: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(1.0 / wide, -1.0 / wide, -1.0 / DEEP)), Vector3(0.5, 0.5, 0)) * cam.global_transform.affine_inverse()


## You and your companion.
func enter() -> void:
	_you = Being.person(_look, paint)
	add_child(_you)
	_wear()
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	_trail.layers = 1
	_trail.custom_aabb = AABB(Vector3(-500, -10, -500), Vector3(1000, 20, 1000))
	_trail_mat = ShaderMaterial.new()
	_trail_mat.shader = _shader("scent")
	_trail_mat.set_shader_parameter("ribbon", 1.0)
	_trail_mat.render_priority = 4
	_trail.material_override = _trail_mat
	add_child(_trail)
	_light_up(_mats)
	follow(0.0)


## A material made after the shadows were cast needs telling of them.
func _light_up(which: Array[ShaderMaterial]) -> void:
	var known: ShaderMaterial = _mats[0]
	for m in which:
		for k in ["sun_map", "body_map", "sun_from", "sun_on"]:
			m.set_shader_parameter(k, known.get_shader_parameter(k))


func _wear() -> void:
	var c: CompanionView = _world._companion
	var kind: String = c.current_form_species()
	if not ResourceLoader.exists(HERE + kind + ".glb"):
		kind = "rabbit"
	if _them != null and _them.species == kind and _coat == c._form_variant:
		return
	if _them != null:
		_them.queue_free()
	_coat = c._form_variant
	var before := _mats.size()
	_them = Being.animal(kind, _coat, paint)
	add_child(_them)
	_light_up(_mats.slice(before))


# ------------------------------------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	follow(minf(delta, 0.1))


func follow(delta: float) -> void:
	var player: Node2D = _world._player
	var pal: Node2D = _world._companion
	var away: bool = _fetch != null and _fetch.trip() != null and _fetch.trip().is_hidden()
	if _you != null:
		_wear()
		_you.go(player.position, delta)
		_them.go(pal.position, delta, 1.3)
		_scent(pal.position, away, delta)
		_carry()
		var near := player.position.distance_to(pal.position) < 90.0
		var mid := pal.position if away or peeking > 0.4 else ((player.position + pal.position) * 0.5 if near else player.position)
		if _body_cam != null:
			_aim(_body_cam, _up(mid, 0.4))
			var from := _from_sun(_body_cam, BODY_WIDE)
			for m in _mats:
				m.set_shader_parameter("body_from", from)
	if _plants != null:
		var bodies := PackedVector4Array([_round(player.position, 0.62), _round(pal.position, 0.45)])
		_plants.set_shader_parameter("bodies", bodies)
		_mats[0].set_shader_parameter("bodies", bodies)      # (the ground's)
	_look_through(delta, away)
	_sky.position = _cam.position
	_motes.set_shader_parameter("around", _cam.position - _cam.basis.z * 3.0)


static func _round(p: Vector2, wide: float) -> Vector4:
	return Vector4(p.x / PX, 0, p.y / PX, wide)


## The camera stands where the inside view's does. While your companion is through the fence, and you're near and standing still, it
## crouches down at the hole and looks after it; take a step and it's yours again.
func _look_through(delta: float, away: bool) -> void:
	var v: PerspectiveView = _world._perspective
	var p := v.proj
	var player: Node2D = _world._player
	var pal: Node2D = _world._companion
	var phase: int = _fetch.trip().phase if _fetch != null and _fetch.trip() != null else FetchTrip.Phase.IDLE
	var off_ := pal.position.distance_to(Spot.GAP)
	_beyond = (_beyond or off_ > 85.0) if away else false
	var on: bool = (phase == FetchTrip.Phase.SQUEEZE or (away and not (_beyond and off_ < 78.0))) and player.position.distance_to(Spot.GAP) < 330.0 and (player.velocity as Vector2).length() < 12.0
	peeking = move_toward(peeking, 1.0 if on else 0.0, delta / (0.9 if on else 0.6))
	var t := peeking * peeking * (3.0 - 2.0 * peeking)
	var view: Vector2 = v._view_size() / v.zoom()
	var eye := _up(p.center - p.forward() * p.back, p.height / PX)
	var yaw := -p.yaw
	var hole := _up(Spot.GAP + Vector2(-4, 10), 0.24)
	var to := _up(pal.position) - hole
	var look := clampf(atan2(-to.x, -to.z) * 0.8, -0.60, 0.60)
	_cam.position = eye.lerp(hole, t) + Vector3(0.9, 0.75, 0) * sin(t * PI)      # (round you, not through you)
	_cam.rotation = Vector3(0, lerp_angle(yaw, look, t), 0)
	const NEAR := 0.06
	var f := p.focal()
	var tall := lerpf(view.y / f, 1.05, t)
	_cam.set_frustum(tall * NEAR, Vector2(0, lerpf(p.shift / f, 0.10, t) * NEAR), NEAR, 90.0)


## Its scent, strongest while it's out of sight.
func _scent(at: Vector2, away: bool, delta: float) -> void:
	_smell = move_toward(_smell, 1.0 if away else 0.0, delta * 1.6)
	for m in _them.scent:
		m.set_shader_parameter("strength", _smell * 0.32)
	if _trail_pts.is_empty() or (_trail_pts.back()[0] as Vector2).distance_to(at) > 5.0:
		_trail_pts.append([at, 0.0])
	for p in _trail_pts:
		p[1] += delta
	while not _trail_pts.is_empty() and _trail_pts[0][1] > 5.0:
		_trail_pts.pop_front()
	_trail_mat.set_shader_parameter("strength", 0.10 + 0.42 * _smell)
	var m: ImmediateMesh = _trail.mesh
	m.clear_surfaces()
	if _trail_pts.size() < 3:
		return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_pts.size():
		var here: Vector2 = _trail_pts[i][0]
		var way: Vector2 = ((_trail_pts[mini(i + 1, _trail_pts.size() - 1)][0] as Vector2) - (_trail_pts[maxi(i - 1, 0)][0] as Vector2)).normalized().orthogonal() * 2.6
		for side in [-1.0, 1.0]:
			m.surface_set_normal(Vector3.UP)
			m.surface_set_uv(Vector2(side * 0.5 + 0.5, clampf(1.0 - _trail_pts[i][1] / 5.0, 0.0, 1.0)))
			m.surface_set_uv2(Vector2(i, 0))
			m.surface_add_vertex(_up(here + way * side, 0.05))
	m.surface_end()


# ------------------------------------------------------------------------------------------------ what it finds

func _find_mesh(item: String) -> MeshInstance3D:
	var s := Shapes.new()
	var m := _lit("thing")
	match item:
		"thimble":
			var a := Shapes.ink("#c9d3e6", 1.0)
			var b := Shapes.ink("#8d9cbc", 1.0)
			var rings := [[0.25, 0.0, a], [0.255, 0.05, a], [0.235, 0.07, a], [0.235, 0.07, b]]
			for i in 9:
				rings.append([0.23 - 0.0055 * i, 0.09 + i * 0.030, a if i % 2 else b])
			rings.append_array([[0.165, 0.37, a], [0.09, 0.41, b], [0.0, 0.42, a]])
			s.turned(rings)
			m.set_shader_parameter("shine", 1.0)
		"button":
			var c := Shapes.ink("#4d7fd0", 1.0)
			s.turned([[0.26, 0.0, c], [0.29, 0.03, c], [0.28, 0.07, c], [0.20, 0.07, c], [0.19, 0.045, c], [0.0, 0.045, c]])
			m.set_shader_parameter("shine", 0.5)
		_:
			var r := RandomNumberGenerator.new()
			r.seed = 9
			s.ball(Vector3(0, 0.10, 0), Vector3(0.17, 0.12, 0.14), Shapes.ink("#a79c94", 1.0), 9, 7, 0.2, r)
	var known: Array[ShaderMaterial] = [m]
	_light_up(known)
	return _put(s.mesh(), m, Vector3.ZERO, 5)


## Held in its mouth on the way back, then lying where it was set down.
func _carry() -> void:
	var item := ""
	if _fetch != null and is_instance_valid(_fetch._carry):
		item = _fetch._carry.item
	if item != "" and _carried == null:
		_carried = _find_mesh(item)
		_carried.set_meta("item", item)
	if _carried != null:
		var ahead := Vector3(sin(_them.facing()), 0, cos(_them.facing()))
		if item != "":
			_carried.position = _them.position + ahead * 0.36 + Vector3.UP * 0.14
		else:
			_carried.position = _them.position + ahead * 0.42      # set down
			_carried = null
