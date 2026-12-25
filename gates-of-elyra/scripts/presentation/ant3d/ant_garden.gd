class_name AntGarden
extends Node3D
## Thimblewick as an ant sees it, in real 3D (docs/worlds/thimblewick.md). The flat world goes on underneath exactly as it always does
## (walking, the companion's mind, its errand through the fence, seats, taps, the HUD); this only draws it, in place of the inside view's
## painted ground and standing pictures. PerspectiveView makes one when a world's `view` block says "solid": true, and stays in charge of
## the camera (ViewProjection), so what you tap is what you see.
##
## Godot note: a game window can show 3D and 2D at once. The 3D nodes here (Node3D, Camera3D) are drawn first, and everything 2D (the
## emotes, the prompts, the HUD) goes over the top.
##
## Kept light for phones: no engine lights or shadows (light.gdshaderinc); plants of a kind drawn together a patch at a time (MultiMesh:
## one mesh drawn many times in one go); the garden made a little at a time round you and let go behind you (`_jobs`); nothing worked out
## each frame but what moves.

const HERE := "res://assets/ant3d/"
const PX := 32.0                       # game px to one of the models' units
const TO_SUN := Vector3(-0.50, 0.66, -0.52)
const SUN_WIDE := 32.0                 # units across the picture of what the sun sees round here
const BODY_WIDE := 6.0
const DEEP := 60.0
const NEAR := 0.06
const REACH := 27.0                    # units you can see plants from
const MAKE := 34.0                     # ...made from, and let go past
const LET_GO := 46.0
const FEW_MS := 3                      # a frame, on making more of it
const PEOPLE := 8                      # how many others are drawn at once, nearest first
const OFF := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(9, 9, 0))      # (a place no shadow map covers)
const GREAT := { "watering_can": 78.0, "coiled_hose": 60.0, "tipped_pot": 60.0, "seed_packet": 52.0, "cotton_reel": 48.0, "teacup": 78.0, "portal": 60.0 }
const TURNED := { "watering_can": 0.0, "coiled_hose": 0.0, "tipped_pot": 0.0, "seed_packet": 0.0, "tw_teaspoon": 0.0, "tw_hanky": 0.0, "teacup": 0.0 }      # (the rest lie any way)

var peeking := 0.0                     # 0 your own view .. 1 down at a hole in the fence
var cup_view := 0.0                    # ..and 1 looking down into the tea

var _view: PerspectiveView
var _world: Node
var _scenery: Node2D
var _spec: Dictionary
var _land: AntLand
var _cam: Camera3D
var _sun_vp: SubViewport
var _sun_cam: Camera3D
var _body_vp: SubViewport
var _body_cam: Camera3D
var _mats: Array[ShaderMaterial] = []              # everything the light falls on
var _live := {}                                    # ...and those of them close enough to you to be told where you are each frame
var _always: Array[ShaderMaterial] = []            # ...some are always
var _near_things := {}
var _paints := {}
var _shaders := {}
var _plants: ShaderMaterial
var _great: ShaderMaterial
var _woods: Array[ShaderMaterial] = []
var _rail: ShaderMaterial
var _ground: MeshInstance3D
var _ground_mat: ShaderMaterial
var _motes: ShaderMaterial
var _sky: MeshInstance3D
var _kinds := {}
var _picket: ArrayMesh
var _snapped: ArrayMesh
var _stones: Array[ArrayMesh] = []
var _drop: SphereMesh
var _made := {}                                    # patch -> Node3D
var _jobs: Array = []                              # [how far, what to do]
var _meshes := {}                                  # a thing's kind -> its pieces
var _things := {}                                  # WorldArt's index -> { node, mats, at }
var _loose := {}                                   # a scenery node standing for something small -> its 3D self
var _beings := {}                                  # a scenery node -> { being, what, held, ... }
var _hidden: Array = []                            # [canvas item, the layer it was on]
var _count := -1
var _slow := 0.0
var _sun_at := Vector3.INF
var _sun_wait := 0.0
var _between := Vector4.ONE * 1e5
var _shade := Vector4.ZERO
var _fetch: FetchDirector
var _tw: Node
var _cup_at := Vector2.INF
var _tea: ShaderMaterial
var _life: AntLife
var _flies: AntFlies
var _carried: Node3D
var _trail_mat: ShaderMaterial
var _trail: MeshInstance3D
var _trail_pts: Array = []
var _smell := 0.0
var _beyond := false                               # it has got well past the fence (so, near it again, it is on its way back)
var _hole := Vector2.ZERO
var _eye: CanvasLayer
var _was := {}                                     # the window's own settings, to give back
var _sharp := 1.0
var _half := 0.0
var _behind := 0
var _tried := 0
var _fps_was := 0.0
var _magnet := false
var _cup_low := 1.0


# ------------------------------------------------------------------------------------------------ building it

## `cfg`: the world's `view` block: "trails" (more little paths, for the ground alone), "eye" (the lenses), "sharp" (how fine a picture
## to start with).
func setup(view: PerspectiveView, world: Node, scenery: Node2D, spec: Dictionary, cfg: Dictionary) -> void:
	_view = view
	_world = world
	_scenery = scenery
	_spec = spec
	name = "AntGarden"
	add_to_group("ant_garden")
	process_priority = 110                         # after PerspectiveView
	var vp := world.get_viewport()
	_was = { "msaa": vp.msaa_3d, "scale": vp.scaling_3d_scale, "lod": vp.mesh_lod_threshold }
	vp.mesh_lod_threshold = 2.0
	_sharp = float(cfg.get("sharp", 0.85))
	_dots(2.0)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.scaling_3d_scale = _sharp
	for d in world.find_children("*", "", true, false):
		if d is FetchDirector:
			_fetch = d
		elif "_tea_now" in d and "_leaves" in d:
			_tw = d
	_land = AntLand.new(spec, cfg)
	_cam = Camera3D.new()
	_cam.cull_mask = 1
	_cam.environment = _plain(Color(0.24, 0.56, 0.60))
	add_child(_cam)
	_cam.make_current()
	_sun_vp = _sun_view(2048, 2, SUN_WIDE)
	_sun_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sun_cam = _sun_vp.get_child(0)
	_body_vp = _sun_view(512, 4, BODY_WIDE)
	_body_cam = _body_vp.get_child(0)
	_lay_ground()
	_sky_and_motes()
	_stuffs()
	_trail_of_scent()
	for l in spec.get("landmarks", []):
		_sunflower(WorldData.to_vec2(l["position"]))
	_life = AntLife.new()
	add_child(_life)
	_life.setup(self, _tw)
	_flies = AntFlies.new()
	add_child(_flies)
	_flies.setup(self, (view._life_cfg.get("butterflies", {}) as Dictionary).get("colors", []))
	var eye: Dictionary = cfg.get("eye", {})
	if float(eye.get("round_us", 0.0)) > 0.0:
		_eye = lenses(float(eye["round_us"]), WorldData.to_vec2(eye.get("clear", [185, 330])))
		world.add_child(_eye)
		var over := world.get_node_or_null("Vignette")
		if over != null:
			world.move_child(_eye, over.get_index())
	adopt()
	_look_about()
	_work(16.0)
	_shine()


## What an ant's eye is made of: a hive of round lenses over the finished picture, under the HUD. `how_many` go round the ring at its
## widest; `clear`: from how far off the middle they begin, and are whole.
static func lenses(how_many: float, clear: Vector2) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "AntEye"
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/ant_eye.gdshader")
	mat.set_shader_parameter("round_us", how_many)
	mat.set_shader_parameter("clear", clear)
	rect.material = mat
	layer.add_child(rect)
	return layer


## Give everything back as it was (the flat view, from the Developer menu).
func let_go() -> void:
	for h in _hidden:
		if is_instance_valid(h[0]):
			(h[0] as CanvasItem).visibility_layer = h[1]
	for n in _beings:
		if is_instance_valid(n):
			(n as Node).remove_meta("solid_body")
			(n as CanvasItem).queue_redraw()
	if _magnet:
		_view.set_magnet(false)
	if is_instance_valid(_eye):
		_eye.queue_free()
	queue_free()


## In a browser, draw no more than `most` dots to a point while you're here (0: as many as the screen has). A phone's screen has three, which
## is nine for every one, and all the pictures a 3D view needs are that big: a phone's browser closes a page that holds too much. The engine
## asks the page how many there are on every frame, so telling it otherwise is all it takes.
static func _dots(most: float) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""(() => {
		if (!window.elyraDots) {
			const own = Object.getOwnPropertyDescriptor(window, 'devicePixelRatio') || Object.getOwnPropertyDescriptor(Window.prototype, 'devicePixelRatio');
			const real = () => (own && own.get ? own.get.call(window) : 1) || 1;
			window.elyraDots = { most: 0 };
			Object.defineProperty(window, 'devicePixelRatio', { configurable: true, get: () => window.elyraDots.most ? Math.min(real(), window.elyraDots.most) : real() });
		}
		window.elyraDots.most = %s;
	})()""" % str(most), true)


func _exit_tree() -> void:
	_dots(0.0)
	var vp := get_viewport()
	vp.msaa_3d = _was["msaa"]
	vp.scaling_3d_scale = _was["scale"]
	vp.mesh_lod_threshold = _was["lod"]


static func _plain(c: Color) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = c
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	return e


static func _up(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x / PX, y, p.y / PX)


func _shader(which: String) -> Shader:
	if not _shaders.has(which):
		_shaders[which] = load(HERE + which + ".gdshader")
	return _shaders[which]


## A material the light falls on.
func _lit(which: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(which)
	m.set_shader_parameter("to_sun", TO_SUN.normalized())
	m.set_shader_parameter("sun_map", _sun_vp.get_texture())
	m.set_shader_parameter("body_map", _body_vp.get_texture())
	m.set_shader_parameter("sun_from", _from_sun(_sun_cam, SUN_WIDE))
	m.set_shader_parameter("body_from", OFF)
	_mats.append(m)
	return m


## ...and for what's always about you.
func stuff(which: String) -> ShaderMaterial:
	var m := _lit(which)
	_always.append(m)
	return m


## Skin, fur and cloth, one of each colour for everyone.
func paint(c: Color, shine := 0.0, puff := 0.0) -> ShaderMaterial:
	var key := "%s %.2f %.3f" % [c.to_html(), shine, puff]
	if not _paints.has(key):
		var m := stuff("thing")
		m.set_shader_parameter("colour", c)
		m.set_shader_parameter("shine", shine)
		m.set_shader_parameter("puff", puff)
		m.set_shader_parameter("soft", 1.0)
		_paints[key] = m
	return _paints[key]


func _put(mesh: Mesh, mat: Material, at := Vector3.ZERO, layers := 3, on: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)
	_seen_by(mi, layers)
	return mi


## `layers`: 1 what you see, 2 what the sun sees, 4 what it sees of whoever's walking about. What the sun sees is a second skin of the
## same shape, drawn with a shader that reads no picture (cast.gdshaderinc says why).
func _seen_by(mi: GeometryInstance3D, layers: int) -> void:
	mi.layers = layers & 1
	if layers & 6 == 0:
		return
	var twin: GeometryInstance3D
	if mi is MultiMeshInstance3D:
		twin = MultiMeshInstance3D.new()
		(twin as MultiMeshInstance3D).multimesh = (mi as MultiMeshInstance3D).multimesh
	else:
		twin = MeshInstance3D.new()
		(twin as MeshInstance3D).mesh = (mi as MeshInstance3D).mesh
	var plant := mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == _shader("plant")
	twin.material_override = AntBeing.cast(plant)
	twin.layers = layers & 6
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.visibility_range_end = mi.visibility_range_end        # (small stuff far from the sun's eye isn't worth a shadow)
	mi.add_child(twin)


func _many(mesh: Mesh, where: Array, mat: Material, layers: int, tints: Array, on: Node3D, far := REACH) -> void:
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far + AntLand.PATCH
	on.add_child(mi)
	_seen_by(mi, layers)


func _lay_ground() -> void:
	_ground_mat = stuff("ground")
	_ground_mat.set_shader_parameter("soil", load(HERE + "soil.png"))
	_ground_mat.set_shader_parameter("sand", load(HERE + "sand.png"))
	_ground_mat.set_shader_parameter("paths", ImageTexture.create_from_image(_land.paths_picture()))
	_ground_mat.set_shader_parameter("garden", _land.paths_rect())
	var p := PlaneMesh.new()
	p.size = Vector2(130, 130)
	_ground = _put(p, _ground_mat, Vector3.ZERO, 1)


func _sky_and_motes() -> void:
	var m := ShaderMaterial.new()
	m.shader = _shader("sky")
	m.set_shader_parameter("far_garden", load(HERE + "far.png"))
	m.set_shader_parameter("to_sun", TO_SUN.normalized())
	m.render_priority = -10
	var s := SphereMesh.new()
	s.radius = 90.0
	s.height = 180.0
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
	_many(q, where, _motes, 1, [], self, 1e6)
	(get_child(-1) as GeometryInstance3D).custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))


## What the patches are made of.
func _stuffs() -> void:
	_plants = stuff("plant")
	_kinds = AntPlants.all()
	const WIDE := 0.305
	const TALL := 5.5
	var pic := Rect2(0.5, 0.985, 0.44 / WIDE, 0.92 / TALL)
	for i in 3:
		var m := _lit("thing")
		m.set_shader_parameter("picture", load(HERE + "picket%d.png" % i))
		m.set_shader_parameter("has_picture", 1.0)
		m.set_shader_parameter("seen_from_afar", 0.35)
		_woods.append(m)
	_rail = _lit("thing")
	_rail.set_shader_parameter("colour", Color("#a9a6c4"))
	_rail.set_shader_parameter("seen_from_afar", 0.35)
	var h := WIDE * 0.5
	var whole := AntShapes.new()
	whole.plank(PackedVector2Array([Vector2(-h, -0.1), Vector2(h, -0.1), Vector2(h, 4.95), Vector2(0, TALL), Vector2(-h, 4.95)]), 0.10, pic)
	_picket = whole.mesh()
	# one that's snapped off short, still hanging from its rail: a way through for someone small
	var broken := AntShapes.new()
	broken.plank(PackedVector2Array([Vector2(-h, 0.60), Vector2(-h * 0.6, 0.50), Vector2(-h * 0.35, 0.66), Vector2(0.02, 0.47), Vector2(h * 0.4, 0.62), Vector2(h * 0.7, 0.52), Vector2(h, 0.70), Vector2(h, 4.95), Vector2(0, TALL), Vector2(-h, 4.95)]), 0.10, pic)
	_snapped = broken.mesh()
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 3:
		var s := AntShapes.new()
		s.ball(Vector3.ZERO, Vector3(1, 0.62, 0.8), Color.WHITE, 8, 6, 0.35, r)
		_stones.append(s.mesh())
	_drop = SphereMesh.new()
	_drop.radius = 1.0
	_drop.height = 1.8
	_drop.radial_segments = 16
	_drop.rings = 9


## One patch of it: what grows there, its stones and dew, and its stretch of the fence.
func _patch(key: Vector2i) -> void:
	if _made.has(key):
		return
	var on := Node3D.new()
	add_child(on)
	_made[key] = on
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) + 11
	var lots := {}
	for g in _land.grown(key):
		var kind: String = g[1]
		if not _kinds.has(kind):
			continue
		if not lots.has(kind):
			lots[kind] = [[], []]
		var size: float = g[2]
		var turn := r.randf() * TAU if kind in ["grass", "low", "clover"] else r.randf_range(-0.5, 0.5)      # (flowers look to the sun)
		lots[kind][0].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), _up(g[0])))
		var b := r.randf_range(0.80, 1.18)
		lots[kind][1].append(Color(b * r.randf_range(0.85, 1.12), b, b * r.randf_range(0.8, 1.3), 1.0))
	var heads_here := []
	for kind in lots:      # (one sort of each to a patch: fewer things to draw)
		var sorts: Array = _kinds[kind]
		var sort: Mesh = sorts[r.randi() % sorts.size()]
		if sort.has_meta("head"):
			var head: Array = sort.get_meta("head")
			for where: Transform3D in lots[kind][0]:
				heads_here.append([where.origin, where * (head[0] as Vector3), (where.basis * (head[1] as Vector3)).normalized()])
		_many(sort, lots[kind][0], _plants, 3, lots[kind][1], on, REACH if kind != "low" else 19.0)
	on.set_meta("heads", heads_here)
	var lying := []
	var tints := []
	for p in _land.pebbles(key):
		lying.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * p[1]), _up(p[0], p[1] * 0.2)))
		tints.append(Color([Color("#8f86b0"), Color("#b98f86"), Color("#7f97c0"), Color("#c9bda4"), Color("#5d5878")][r.randi() % 5]).srgb_to_linear())
	if not lying.is_empty():
		_many(_stones[r.randi() % 3], lying, _thing({}), 3, tints, on, 17.0)
	var drops := []
	var box := Vector2(key) * AntLand.PATCH * PX
	for i in 5:
		var at := box + Vector2(r.randf(), r.randf()) * AntLand.PATCH * PX
		if _land.off_path(at) > 26.0 and at.distance_to(_cup_at) > 190.0:
			var size := r.randf_range(0.04, 0.18)
			drops.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), _up(at, size * 0.8)))
	if not drops.is_empty():
		_many(_drop, drops, _thing({ "dew": true }), 1, [], on, 14.0)
	_fence(key, on, r)


## A plant was snipped, or has grown back (the shears): make its patch again.
func set_cut(at: Vector2, on: bool) -> void:
	if on == _land.cut.has(at.round()):
		return
	if on:
		_land.cut[at.round()] = true
	else:
		_land.cut.erase(at.round())
	var key := AntLand.patch_of(at)
	if _made.has(key):
		(_made[key] as Node).queue_free()
		_made.erase(key)


var _blooms: MultiMeshInstance3D = null


## The watering can's flowers (their places in the flat world), stood in the garden.
func set_blooms(at: Array) -> void:
	if _blooms != null:
		_blooms.queue_free()
		_blooms = null
	if at.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var mesh: Mesh = (_kinds["daisy"] as Array)[0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * 0.16), _up(at[i])))
		mm.set_instance_color(i, Color(1, 1, 1, 1))
	_blooms = MultiMeshInstance3D.new()
	_blooms.multimesh = mm
	_blooms.material_override = _plants
	_blooms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blooms)
	_seen_by(_blooms, 3)


## The flowers a butterfly could sit on within `far` of `at`: [its foot, the middle of its head, the way that faces].
func heads(at: Vector3, far: float) -> Array:
	var out := []
	for key: Vector2i in _made:
		if ((Vector2(key) + Vector2.ONE * 0.5) * AntLand.PATCH).distance_to(Vector2(at.x, at.z)) < far + AntLand.PATCH:
			for h: Array in (_made[key] as Node).get_meta("heads", []):
				if (h[0] as Vector3).distance_to(at) < far:
					out.append(h)
	return out


func _fence(key: Vector2i, on: Node3D, r: RandomNumberGenerator) -> void:
	var at: Array = _land.pickets(key)
	if at.is_empty():
		return
	var lots := [[], [], []]
	for p: Vector2 in at:
		lots[r.randi() % 3].append(Transform3D(Basis(Vector3.FORWARD, r.randf_range(-0.012, 0.012)) * Basis(Vector3.RIGHT, r.randf_range(-0.012, 0.012)), _up(p, r.randf_range(-0.16, 0.05))))
	for i in 3:
		if not lots[i].is_empty():
			_many(_picket, lots[i], _woods[i], 3, [], on, MAKE)
	var left := key.x * AntLand.PATCH
	for y in [1.45, 4.1]:
		var b := BoxMesh.new()
		b.size = Vector3(AntLand.PATCH, 0.32, 0.12)
		_put(b, _rail, Vector3(left + AntLand.PATCH * 0.5, y, (_land.fence_y - 4.0) / PX), 3, on)
	for g in _land.gaps:
		if AntLand.patch_of(g["at"]).x == key.x:
			_put(_snapped, _woods[1], _up(g["at"]), 3, on).rotation.z = 0.02


func _sunflower(at: Vector2) -> void:
	if _great == null:
		_great = _lit("plant")
		_great.set_shader_parameter("seen_from_afar", 1.0)
	var gold := int(absf(at.x)) % 4 < 2
	_put(AntPlants.sunflower(AntShapes.ink("#ffb81c" if gold else "#f0742a", 0.9), AntShapes.ink("#f59a10" if gold else "#c84a1c", 0.9)), _great, _up(at))


# ------------------------------------------------------------------------------------------------ the things lying about

## What a thing is painted with (AntThings says how).
func _thing(how: Dictionary) -> ShaderMaterial:
	if how.has("tea"):
		return _lit("tea")      # (each its own: it knows where its middle is)
	var key := "thing " + str(how)
	if not _paints.has(key):
		var m: ShaderMaterial
		if how.has("plant"):
			m = _lit("plant")
		elif how.has("dew"):
			m = _lit("dew")
		elif how.has("swirl"):
			m = ShaderMaterial.new()
			m.shader = _shader("swirl")
		else:
			m = _lit("thing")
			for k in ["shine", "soft", "threads", "thins", "glow"]:
				if how.has(k):
					m.set_shader_parameter(k, how[k])
			m.set_shader_parameter("seen_from_afar", how.get("afar", 0.0))
		_paints[key] = m
	return _paints[key]


## One of the things, at `at`. `pieces`: AntThings.make's.
func _thing_at(pieces: Array, at: Vector3, turn: float, far := REACH, layers := 3) -> Dictionary:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	add_child(node)
	var mats: Array[ShaderMaterial] = []
	for p in pieces:
		var how: Dictionary = p[1]
		var m := _thing(how)
		if how.has("tea"):
			m.set_shader_parameter("mid", at)
			m.set_shader_parameter("wide", how["wide"])
			m.set_shader_parameter("deep", how["deep"])
			m.set_shader_parameter("thin", how["thin"])
		var see_through: bool = how.has("dew") or how.has("tea") or how.has("swirl")
		var mi := _put(p[0], m, Vector3(0, how.get("up", 0.0), 0), 1 if see_through else layers, node)
		mi.scale = Vector3.ONE * float(how.get("size", 1.0))
		mi.visibility_range_end = far
		mats.append(m)
	return { "node": node, "mats": mats, "at": Vector2(at.x, at.z) * PX }


func _pieces(type: String) -> Array:
	if not _meshes.has(type):
		_meshes[type] = AntThings.make(type)
	return _meshes[type]


func _make_thing(i: int, type: String, at: Vector2) -> void:
	if _things.has(i) and _things[i] != null:
		return
	if type == "teacup":
		_things[i] = _cup(at)
		return
	if type == "red_thread":
		_things[i] = _thread()
		return
	var pieces := _pieces(type)
	if pieces.is_empty():
		_things[i] = {}
		return
	var turn := float(TURNED[type]) if TURNED.has(type) else fposmod(at.x * 0.37 + at.y * 0.73, TAU)
	_things[i] = _thing_at(pieces, _up(at), turn, GREAT.get(type, REACH))
	if type.begins_with("find_") or type == "thimble":
		(_things[i]["node"] as Node3D).rotation.y = 0.4


func _cup(at: Vector2) -> Dictionary:
	_cup_at = at
	var out := _thing_at(AntThings.cup(), _up(at), 0.0, GREAT["teacup"])
	_tea = stuff("tea")
	_tea.set_shader_parameter("mid", _up(at))
	_tea.set_shader_parameter("wide", 3.47)
	_put(AntThings.disc(3.5, 64), _tea, _up(at, AntLife.TEA_UP), 1).visibility_range_end = GREAT["teacup"]
	return out


## The red cotton, from the reel, through the fence and away under the grass beyond.
func _thread() -> Dictionary:
	var gap: Dictionary = _land.gaps.filter(func(g: Dictionary) -> bool: return g["id"] == "gap_thread")[0] if _land.gaps.any(func(g: Dictionary) -> bool: return g["id"] == "gap_thread") else {}
	if gap.is_empty():
		return {}
	var hole: Vector2 = gap["at"]
	var s := AntShapes.new()
	var pts := PackedVector3Array()
	var thick := PackedFloat32Array()
	var run := Curve2D.new()
	for p: Array in [[Vector2(-64, 92), Vector2(20, 14)], [Vector2(-32, 62), Vector2(14, -18)], [Vector2(-12, 60), Vector2(10, -14)], [Vector2(-2, 24), Vector2(2, -14)], [Vector2(1, -16), Vector2(4, -20)], [Vector2(40, -70), Vector2(16, -20)], [Vector2(76, -106), Vector2(8, -6)]]:
		run.add_point(hole + p[0], -p[1], p[1])
	var long := run.get_baked_length()
	var red := AntShapes.ink("#c4202c", 1.0)
	for i in 90:
		pts.append(_up(run.sample_baked(long * i / 89.0), 0.035 + 0.02 * sin(i * 0.9) + (0.5 if i == 0 else 0.0)))
		thick.append(0.026)
	s.tube(pts, thick, red, red, 5)
	var m := _thing({ "soft": 0.5 })
	var mi := _put(s.mesh(), m)
	mi.visibility_range_end = REACH
	return { "node": mi, "mats": [m], "at": hole }


# ------------------------------------------------------------------------------------------------ what's needed next

## Now and then: which patches and things there should be, and what is near enough to you to have your shadow fall on it.
func _look_about() -> void:
	var you: Vector2 = _world._player.position
	var here := you / PX
	_jobs.clear()
	var mid := AntLand.patch_of(you)
	var n := ceili(MAKE / AntLand.PATCH) + 1
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var key := mid + Vector2i(x, y)
			var far := ((Vector2(key) + Vector2(0.5, 0.5)) * AntLand.PATCH).distance_to(here)
			if far < MAKE and not _made.has(key) and _land.has_patch(key):
				_jobs.append([far, _patch.bind(key)])
	for key: Vector2i in _made.keys():
		if ((Vector2(key) + Vector2(0.5, 0.5)) * AntLand.PATCH).distance_to(here) > LET_GO:
			(_made[key] as Node).queue_free()
			_made.erase(key)
	var art: WorldArt = _world._world_art
	var all: Array = art._interactables
	_near_things.clear()
	for i in all.size():
		var e: Dictionary = all[i]
		var at: Vector2 = e["pos"]
		if art.is_interactable_gone(i):
			if _things.has(i):
				if not _things[i].is_empty():
					(_things[i]["node"] as Node).queue_free()
				_things.erase(i)
			continue
		var far := at.distance_to(you) / PX
		if not _things.has(i):
			if far < maxf(MAKE, GREAT.get(e["type"], 0.0)):
				_jobs.append([far, _make_thing.bind(i, String(e["type"]), at)])
		elif far < 9.0 and not _things[i].is_empty():
			for m: ShaderMaterial in _things[i]["mats"]:
				_near_things[m] = true
	if absf(you.y - _land.fence_y) < 7.0 * PX:
		for m in _woods:
			_near_things[m] = true
	_near_things[_thing({})] = true      # (the pebbles)
	var was := _live
	_live = _near_things.duplicate()
	for m in _always:
		_live[m] = true
	for m: ShaderMaterial in was:
		if not _live.has(m):
			m.set_shader_parameter("body_from", OFF)
			m.set_shader_parameter("between", Vector4.ONE * 1e5)
			m.set_shader_parameter("gloom", Vector4.ZERO)
	_jobs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Make more of it: everything nearer than `within` at once, or as much as a few ms allow.
func _work(within := 0.0) -> void:
	var t0 := Time.get_ticks_msec()
	while not _jobs.is_empty() and (_jobs[0][0] < within or (within == 0.0 and Time.get_ticks_msec() - t0 < FEW_MS)):
		(_jobs.pop_front()[1] as Callable).call()


# ------------------------------------------------------------------------------------------------ sunlight

func _sun_view(size: int, layer: int, wide: float) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(size, size)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.mesh_lod_threshold = 6.0                    # (a shadow needn't be so fine)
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
	_aim(cam, Vector3.ZERO, wide / size)
	return vp


## `step`: how wide one of its pixels is, so that moving it never makes the shadows' edges crawl.
func _aim(cam: Camera3D, at: Vector3, step: float) -> void:
	var b := Basis.looking_at(-TO_SUN.normalized(), Vector3.UP)
	at += b.x * (snappedf(at.dot(b.x), step) - at.dot(b.x)) + b.y * (snappedf(at.dot(b.y), step) - at.dot(b.y))
	cam.transform = Transform3D(b, at + TO_SUN.normalized() * DEEP * 0.5)


static func _from_sun(cam: Camera3D, wide: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(1.0 / wide, -1.0 / wide, -1.0 / DEEP)), Vector3(0.5, 0.5, 0)) * cam.transform.affine_inverse()


## What the sun can see round here, drawn again only when you've gone a good few steps.
func _shine() -> void:
	var p := _view.proj
	var want := _up(p.center + p.forward() * 5.0 * PX, 1.2)
	if _sun_at.is_finite() and want.distance_to(_sun_at) < 5.0:
		return
	_sun_at = want
	_aim(_sun_cam, want, SUN_WIDE / 2048.0)
	_sun_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var from := _from_sun(_sun_cam, SUN_WIDE)
	for m in _mats:
		m.set_shader_parameter("sun_from", from)


## The watering can going over (AntLife).
func shade(where: Vector4) -> void:
	if where != _shade:
		_shade = where
		for m: ShaderMaterial in _live:
			m.set_shader_parameter("gloom", where)


# ------------------------------------------------------------------------------------------------ who's about

## Goes through what stands in the flat scenery: who is drawn here instead, and what isn't drawn at all.
func adopt() -> void:
	_count = _scenery.get_child_count()
	for n in _scenery.get_children():
		if n is PlayerView or n is CompanionView or n is EncounterPal:
			if not _beings.has(n):
				n.set_meta("solid_body", true)
				_beings[n] = { "being": null, "what": "" }
				(n as CanvasItem).queue_redraw()
			continue
		if n is PortalView or n is HarvestDirector.PickupView or String(n.name) == "TwLost":
			if not _loose.has(n):
				_loose[n] = {}
		if n is CanvasItem and (n as CanvasItem).visibility_layer != 0:
			_hide(n)
	for n in _beings.keys():
		if not is_instance_valid(n) or (n as Node).get_parent() != _scenery:
			if _beings[n]["being"] != null:
				(_beings[n]["being"] as Node).queue_free()
			_beings.erase(n)
	for n in _loose.keys():
		if not is_instance_valid(n) or (n as Node).get_parent() != _scenery:
			if not _loose[n].is_empty():
				(_loose[n]["node"] as Node).queue_free()
			_loose.erase(n)


func _hide(n: CanvasItem) -> void:
	_hidden.append([n, n.visibility_layer])
	n.visibility_layer = 0


## Is this scenery node drawn here, not by the flat view? (Then its place on the screen needn't be worked out.)
static func mine(n: Node2D) -> bool:
	return not (n is PlayerView or n is CompanionView or n is EncounterPal)


func _look_of(n: Node2D) -> Array:
	if n is PlayerView:
		var look: Dictionary = (n as PlayerView).look()
		return ["person %d" % look.hash() if not look.is_empty() else "", "person", 0]
	if n is CompanionView:
		var kind: String = (n as CompanionView).current_form_species()
		return ["%s %d" % [kind, (n as CompanionView)._form_variant], kind, (n as CompanionView)._form_variant]
	var pal := n as EncounterPal
	return ["%s %d" % [pal.species_name(), pal.worn_variant()], pal.species_name(), pal.worn_variant()]


## Everyone near enough, as themselves.
func _people(delta: float, away: bool) -> void:
	var you: Vector2 = _world._player.position
	var order := _beings.keys()
	if order.size() > PEOPLE * 2:
		order.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.distance_squared_to(you) < b.position.distance_squared_to(you))
	var drawn := 0
	for n: Node2D in order:
		var b: Dictionary = _beings[n]
		var mine_: bool = n == _world._companion
		var shown: bool = (n.visible or (mine_ and away)) and drawn < PEOPLE * 2 + 2 and n.position.distance_to(you) < REACH * PX
		if not shown:
			if b["being"] != null:
				(b["being"] as Node3D).visible = false
			continue
		drawn += 1
		var what := _look_of(n)
		if b["what"] != what[0] and what[0] != "":
			_dress(n, b, what)
		var being: AntBeing = b["being"]
		if being != null:
			being.go(n.position, delta, _manner(n, being))
			if n is PlayerView:
				_hands(n, b, delta)


func _dress(n: Node2D, b: Dictionary, what: Array) -> void:
	var was: AntBeing = b["being"]
	if what[1] == "person":
		b["being"] = AntBeing.person((n as PlayerView).look(), paint)
	else:
		b["being"] = AntBeing.animal(what[1] if ResourceLoader.exists(HERE + what[1] + ".glb") else "rabbit", what[2], paint)
	b["what"] = what[0]
	b["held"] = ""
	if was != null:
		(b["being"] as AntBeing).take_after(was)
		was.queue_free()
	add_child(b["being"])
	for m in _always:
		_live[m] = true


## What the flat game says they're doing, put for AntBeing.go.
func _manner(n: Node2D, being: AntBeing) -> Dictionary:
	if n is PlayerView:
		var pv := n as PlayerView
		var how := { "face": pv.facing() }
		var i := pv.seat_index()
		if i >= 0 and PlayerView.seats != null and i < PlayerView.seats.size():
			var seat: Dictionary = PlayerView.seats.seat(i)
			how["pose"] = String(seat.get("pose", "sit"))
			how["face"] = seat.get("face", pv.facing())
			how["up"] = 0.17 if n.position.distance_to(_cup_at) < 200.0 else 0.07
		elif pv._holding:
			how["pose"] = "hold"
		return how
	if n is CompanionView:
		var c := n as CompanionView
		var how := { "size": 1.3, "face": c._look_dir, "up": c._perch_shown / PX }
		if _fetch != null and c == _world._companion and _fetch.trip() != null and _fetch.trip().is_controlled():
			# through the fence it's the trip that says where it goes, and its own mind is stopped: what that was last at means nothing
			how["face"] = Vector2.ZERO
			how["pose"] = _fetch.trip().doing
			return how
		var pose := c.rest_pose()
		if pose != "" and c._rest_pose != null:
			how["pose"] = pose
			how["face"] = c._rest_pose.facing
			if not RestPose.DOWN.has(pose):
				how["through"] = clampf(c._rest_pose.time / maxf(c._rest_pose.seconds(pose), 0.1), 0.0, 0.999)
		if being.species == "bird" and c.velocity.length() > 60.0:
			how["up"] = 0.55
		return how
	return { "size": 1.3, "face": (n as EncounterPal)._facing }


## What's in someone's hands.
func _hands(n: Node2D, b: Dictionary, delta: float) -> void:
	var what := ""
	var from: Node2D = null
	for c in n.get_children():
		if c is RodView and (c as RodView).is_held():
			what = "rod"
		elif c is AxeView and (c as AxeView).visible:
			what = "axe"
		elif c is LanternView and (c as LanternView).visible:
			what = "lantern"
		elif String(c.name).begins_with("TwCup"):
			what = "cup"
		else:
			continue
		from = c
		if not c is RodView and (c as CanvasItem).visibility_layer != 0:
			_hide(c)
		elif c is RodView and not c.has_meta("solid_body"):
			c.set_meta("solid_body", true)
	var being: AntBeing = b["being"]
	if b.get("held", "") != what:
		b["held"] = what
		being.hold(null)
		if what != "":
			var made := _thing_at(_held_pieces(what), Vector3.ZERO, 0.0, REACH, 5)
			(made["node"] as Node).get_parent().remove_child(made["node"])
			being.hold(made["node"])
		if b.has("line"):
			for k in ["line", "bobber"]:
				(b[k] as Node).queue_free()
				b.erase(k)
	var held := being.held()
	match what:
		"rod":
			_line(b, from as RodView, being, delta)
		"axe":
			held.rotation = Vector3(0.45 if not (from as AxeView).is_swinging() else lerpf(-0.9, 1.5, clampf((from as AxeView)._swing, 0.0, 1.0)), 0, 0)
		"lantern":
			held.rotation = Vector3(0.10 * sin(Time.get_ticks_msec() * 0.003), 0, 0.06 * sin(Time.get_ticks_msec() * 0.0021))
		"cup":
			held.position += Vector3(0.10, 0.02, 0.10).lerp(Vector3(0.19, 0.20, 0.10), from.lift)
			held.rotation = Vector3(-0.7 * from.lift, 0, 0)


func _held_pieces(what: String) -> Array:
	if not _meshes.has("held " + what):
		_meshes["held " + what] = AntThings.held(what)
	return _meshes["held " + what]


## The rod is slung across their back until they fish, as in the flat view; it leans out over the tea while its line is in,
## and its line runs down to the float.
func _line(b: Dictionary, rod: RodView, being: AntBeing, delta: float) -> void:
	var fishing := rod._phase in ["cast", "wait", "bite"]
	var held := being.held()
	var lean: float = lerpf(b.get("lean", -0.28), 0.75 if fishing else -0.28, 1.0 - exp(-9.0 * delta))
	var out := move_toward(b.get("out", 0.0), 1.0 if rod._in_hand() else 0.0, delta / 0.25)
	b["lean"] = lean
	b["out"] = out
	held.transform = being.on_back().interpolate_with(Transform3D(Basis(Vector3.RIGHT, lean), held.position), smoothstep(0.0, 1.0, out))
	if not b.has("line"):
		b["line"] = _put(ImmediateMesh.new(), _thing({ "soft": 1.0 }), Vector3.ZERO, 1)
		(b["line"] as MeshInstance3D).custom_aabb = AABB(Vector3(-500, -10, -500), Vector3(1000, 50, 1000))
		var made := _thing_at(_held_pieces("bobber"), Vector3.ZERO, 0.0)
		b["bobber"] = made["node"]
	var line: MeshInstance3D = b["line"]
	var bobber: Node3D = b["bobber"]
	line.visible = fishing
	bobber.visible = fishing
	if not fishing:
		return
	var tip := (being.transform * held.transform) * Vector3(0, 1.12, 0.06)
	var bob := _up(rod._bobber, AntLife.TEA_UP + 0.01)
	if rod._cast_t < 1.0:
		var e := ease(rod._cast_t, 0.6)
		bob = tip.lerp(bob, e) + Vector3.UP * 1.1 * sin(PI * e)
	else:
		bob.y += -0.06 + 0.05 * sin(rod._t * 26.0) if rod._phase == "bite" else 0.02 * sin(rod._t * 2.6)
	bobber.position = bob
	var m := line.mesh as ImmediateMesh
	m.clear_surfaces()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var across := (bob - tip).cross(_cam.position - tip).normalized() * 0.008
	for i in 9:
		var t := i / 8.0
		var at := tip.lerp(bob, t) - Vector3.UP * 0.9 * t * (1.0 - t) * (0.3 if rod._cast_t < 1.0 else 1.0)
		for side in [-1.0, 1.0]:
			m.surface_set_normal(Vector3.UP)
			m.surface_set_color(Color(0.8, 0.8, 0.8))
			m.surface_add_vertex(at + across * side)
	m.surface_end()


## The way home, the dandelion clocks lying about, and today's lost thing.
func _loose_things() -> void:
	for n: Node2D in _loose:
		var l: Dictionary = _loose[n]
		if l.is_empty():
			if n.position.distance_to(_world._player.position) > MAKE * PX:
				continue
			if n is PortalView:
				var spawn := WorldData.to_vec2(_spec["player_spawn"])
				var way := spawn - n.position
				l = _thing_at(_pieces("portal"), _up(n.position), atan2(way.x, way.y), GREAT["portal"])
				_thing({ "swirl": true }).set_shader_parameter("colour", (n as PortalView).color)
			elif n is HarvestDirector.PickupView:
				l = _thing_at([[AntPlants.clock(), { "plant": true, "size": 0.62 }]], _up(n.position, 0.12), 0.0)
				(l["node"] as Node3D).rotation = Vector3(0, fposmod(n.position.x, TAU), -1.15)
			else:
				var key := String((_tw._today as Dictionary).get("key", "")) if _tw != null else ""
				l = _thing_at(_pieces(key), _up(n.position), 0.4)
			_loose[n] = l
		var node: Node3D = l["node"]
		node.visible = n.visible
		if n is HarvestDirector.PickupView:
			node.scale = Vector3.ONE * maxf(n._alpha, 0.01)
			node.visible = n._alpha > 0.02


# ------------------------------------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if _scenery.get_child_count() != _count:
		adopt()
	_slow += delta
	if _slow > 0.3:
		_slow = 0.0
		_look_about()
	_work()
	_shine()
	var player: PlayerView = _world._player
	var pal: CompanionView = _world._companion
	var away: bool = _fetch != null and _fetch.trip() != null and _fetch.trip().is_hidden()
	_people(delta, away)
	_loose_things()
	_life.step(delta, player.position)
	if _tea != null and _tw != null:
		_tea.set_shader_parameter("turned", float(_tw._tea_now["angle"]))
		_tea.set_shader_parameter("stirred", (1.0 - clampf(float(_tw._tea_now["settle"]), 0.0, 1.0)) if _tw.since_stir() >= 0.0 else 0.0)
	var them: AntBeing = (_beings.get(pal, {}) as Dictionary).get("being")
	if them != null:
		_scent(them, pal.position, away, delta)
		_carry(them)
	var near := player.position.distance_to(pal.position) < 90.0
	var mid := pal.position if away or peeking > 0.4 else ((player.position + pal.position) * 0.5 if near else player.position)
	_aim(_body_cam, _up(mid, 0.4), BODY_WIDE / 512.0)
	var from := _from_sun(_body_cam, BODY_WIDE)
	_look_through(delta, away)
	var foot := _up(player.position)
	var seen := Vector4(_cam.position.x, _cam.position.z, foot.x, foot.z) if peeking < 0.05 else Vector4.ONE * 1e5
	if peeking > 0.5:      # (looking through the fence, what's just inside parts too)
		var on := _cam.position - _cam.basis.z * 3.0
		seen = Vector4(_cam.position.x, _cam.position.z, on.x, on.z)
	for m: ShaderMaterial in _live:
		m.set_shader_parameter("body_from", from)
		m.set_shader_parameter("between", seen)
	var about := PackedVector4Array()
	for n in _beings:
		var b: AntBeing = _beings[n]["being"]
		if b != null and b.visible and about.size() < 8:
			about.append(Vector4(b.position.x, 0, b.position.z, 0.62 if b.species == "person" else 0.45))
	var them_all := PackedVector3Array()
	for b in about:
		them_all.append(Vector3(b.x, 0, b.z))
	var ahead := -_cam.global_basis.z
	_flies.step(delta, foot, _cam.global_position, Vector3(ahead.x, 0, ahead.z).normalized(), them_all)
	var count := about.size()
	about.resize(8)
	for m in [_plants, _ground_mat]:
		m.set_shader_parameter("bodies", about)
		m.set_shader_parameter("about", count)
	_sky.position = _cam.position
	_ground.position = Vector3(snappedf(_cam.position.x, 4.0), 0, snappedf(_cam.position.z, 4.0))
	_motes.set_shader_parameter("around", _cam.position - _cam.basis.z * 3.0)
	_keep_up(delta)


## A device that can't keep up gets a slightly softer picture instead of a slower one; but not one that's slow for some other reason,
## where a softer picture doesn't help.
func _keep_up(delta: float) -> void:
	_half += delta
	if _half < 0.5 or _tried >= 5 or not _jobs.is_empty():
		return
	_half = 0.0
	var fps := Engine.get_frames_per_second()
	_behind = _behind + 1 if fps < 42.0 else 0
	if _behind < 5:
		return
	_behind = 0
	var vp := get_viewport()
	if _tried == 2 and fps < _fps_was + 3.0:
		vp.scaling_3d_scale = _sharp
		_tried = 5
		return
	if _tried == 0:
		_fps_was = fps
	_tried += 1
	vp.scaling_3d_scale = maxf(0.5, vp.scaling_3d_scale - 0.12)


# ------------------------------------------------------------------------------------------------ where you see it from

## The inside view has just settled where its camera stands (PerspectiveView._follow): this has the last word. With the fence at its
## back it comes up closer over your shoulder instead of standing among the pickets; sat at the cup, or with a line in it, it looks down into the tea.
func steer(p: ViewProjection, delta: float) -> void:
	var player: PlayerView = _world._player
	var near := player.position.distance_to(_cup_at) < 240.0
	var line := _line_in(player) if near else null
	var at_cup := near and (player.is_sitting() or line != null)
	if at_cup != _magnet:
		_magnet = at_cup
		if at_cup:
			_cup_low = 0.62 if line != null else 1.0      # (nearer to a float than to the whole cup)
			var on := line._bobber if line != null else _cup_at
			var in_ := (on - player.position).normalized()
			_view.set_magnet(true, player.position.lerp(_cup_at, 0.42 * _cup_low), atan2(in_.x, -in_.y), 150.0 * _cup_low)
		else:
			_view.set_magnet(false)
	cup_view = lerpf(cup_view, 1.0 if at_cup else 0.0, 1.0 - exp(-2.6 * delta))
	if cup_view > 0.002:
		p.height = lerpf(p.height, 170.0 * _cup_low, cup_view)
		p.pitch = lerpf(p.pitch, 0.80, cup_view)
		p.shift = lerpf(p.shift, 0.0, cup_view)
	var south := p.forward().y
	if south > 0.02 and p.center.y > _land.fence_y:
		var room := (p.center.y - _land.fence_y - 17.0) / south
		if room < p.back:
			var k := clampf(1.0 - room / p.back, 0.0, 0.72)
			p.back *= 1.0 - k
			p.height = lerpf(p.height, 78.0, k / 0.72)
			p.pitch = lerpf(p.pitch, 0.86, k / 0.72)
			p.shift = lerpf(p.shift, 0.0, k / 0.72)


## Their rod, while its line is in the water.
func _line_in(player: PlayerView) -> RodView:
	for c in player.get_children():
		if c is RodView:
			return c if (c as RodView)._phase != "" else null
	return null


## The camera stands where the inside view's does. While your companion is through the fence, and you're near and standing still, it
## crouches down at the hole and looks after it; take a step and it's yours again.
func _look_through(delta: float, away: bool) -> void:
	var p := _view.proj
	var player: PlayerView = _world._player
	var pal: Node2D = _world._companion
	var trip: FetchTrip = _fetch.trip() if _fetch != null else null
	var on := false
	if trip != null and trip.phase != FetchTrip.Phase.IDLE and trip.current_gap() >= 0:
		_hole = Vector2((trip.gaps()[trip.current_gap()]["mouth"] as Vector2).x, _land.fence_y)
		var off_ := pal.position.distance_to(_hole)
		_beyond = (_beyond or off_ > 85.0) if away else false
		on = (trip.phase == FetchTrip.Phase.SQUEEZE or (away and not (_beyond and off_ < 78.0))) and player.position.distance_to(_hole) < 330.0 and player.velocity.length() < 12.0
	peeking = move_toward(peeking, 1.0 if on else 0.0, delta / (0.9 if on else 0.6))
	var t := peeking * peeking * (3.0 - 2.0 * peeking)
	var view: Vector2 = _view._view_size() / _view.zoom()
	var eye := _up(p.center - p.forward() * p.back, p.height / PX)
	var hole := _up(_hole + Vector2(-2, 4), 0.24)
	var to := _up(pal.position) - hole
	var look := clampf(atan2(-to.x, -to.z) * 0.8, -0.60, 0.60)
	_cam.position = eye.lerp(hole, t) + Vector3(0.9, 0.75, 0) * sin(t * PI) if t > 0.0 else eye      # (round you, not through you)
	_cam.rotation = Vector3(-p.pitch * (1.0 - t), lerp_angle(-p.yaw, look, t), 0)
	var f := p.focal()
	var tall := lerpf(view.y / f, 1.05, t)
	_cam.set_frustum(tall * NEAR, Vector2(0, lerpf(p.shift / f, 0.10, t) * NEAR), NEAR, 100.0)


# ------------------------------------------------------------------------------------------------ your companion

func _trail_of_scent() -> void:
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


## Its scent. On itself it only shows where something stands in front of it (scent_through.gdshader).
func _scent(them: AntBeing, at: Vector2, away: bool, delta: float) -> void:
	_smell = move_toward(_smell, 1.0 if away else 0.0, delta * 1.6)
	for i in them.scent.size():
		them.scent[i].set_shader_parameter("strength", _smell * 0.7)
		them.ghosts[i].visible = _smell > 0.0
	if _trail_pts.is_empty() or (_trail_pts.back()[0] as Vector2).distance_to(at) > 5.0:
		if not _trail_pts.is_empty() and (_trail_pts.back()[0] as Vector2).distance_to(at) > 80.0:
			_trail_pts.clear()
		_trail_pts.append([at, 0.0])
	for p in _trail_pts:
		p[1] += delta
	while not _trail_pts.is_empty() and _trail_pts[0][1] > 5.0:
		_trail_pts.pop_front()
	_trail_mat.set_shader_parameter("strength", 0.10 + 0.16 * _smell)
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


## What it found, held in its mouth on the way back. (Set down, it's one of the world's things.)
func _carry(them: AntBeing) -> void:
	var item := ""
	if _fetch != null and is_instance_valid(_fetch._carry):
		if _fetch._carry.visibility_layer != 0:
			_hide(_fetch._carry)
		item = _fetch._carry.item
	if item == "" or (_carried != null and _carried.get_meta("item") != item):
		if _carried != null:
			_carried.queue_free()
			_carried = null
	if item != "" and _carried == null:
		var made := _thing_at(_pieces(item), Vector3.ZERO, 0.0, REACH, 5)
		_carried = made["node"]
		_carried.set_meta("item", item)
		for m in made["mats"]:
			if not _always.has(m):
				_always.append(m)
				_live[m] = true
	if _carried != null:
		_carried.position = them.position + Vector3(sin(them.facing()), 0, cos(them.facing())) * 0.36 + Vector3.UP * 0.14
