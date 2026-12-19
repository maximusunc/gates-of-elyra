class_name PlazaGround
extends Node2D
## Lingerlong's ground: a marble plaza floating in a pastel sky (assets/plaza_floor.gdshader over one quad). A
## world asks for it with a "ground" entity whose render is "plaza"; WorldArt then puts this node under
## everything in place of its own floor, the way it does GridGround for Ohmstead.
##
## The geometry comes from the spec's `plaza` block (the floors, each with its second tile colour, and the pool);
## the colours, the sky's stops and the three textures from the art direction's ground entity. This node's job
## is to hand the shader its inputs and keep the few that change:
##   * the clock (one float a frame) and where the camera is looking (only when it moved), so the sky can stay
##     put on the screen while the clouds slide a little and the sun slides most of the way;
##   * EVENING: 1 while you are on (or near) the evening terrace, 0 in the plaza, eased over about 1.5 s and
##     written only while it is changing;
##   * A HELD EVENING (hold_evening): a level the world's own director asks for on your screen only (Lingerlong's
##     sunset at the pool's edge, docs/worlds/lingerlong.md); while it is above the terrace's own evening it is
##     shown exactly as given (the director eases it).
##   * WADING RINGS: when someone takes a step in the pool, a ring is written into a small buffer (no prints on
##     the marble, which is far too polished to keep them).
##   * WADING: whoever stands in the pool is drawn in it up to how deep it is there (PlazaRealm.wade_depth): their
##     material's `wade` (assets/otherworld_actor.gdshader) eased as they walk down the steps and back up, and a ring
##     round their legs on the water (`waders`). A companion sits a little higher in it (it is smaller, and should
##     look like it wades, not swims); a bird on the wing is out of it.
## Pure presentation: nothing here is networked or collided with (PlazaRealm fences the plaza).

const MAX_FLOORS := 8
const MAX_RIPPLES := 10
const MAX_WADERS := 12
const WADE_EASE := 28.0          # px a second the waterline moves as someone walks down or up the steps
const COMPANION_WADE := 0.55     # how deep a companion goes, against a person
const PERSON_FEET := 0.5         # where a person's feet are drawn, below its position (the rig's sheets)
const ANIMAL_FEET := 3.0         # and an animal's (the pal sheets leave a little room under the paws)
const MARGIN := 1400.0          # how far past the bounds the quad reaches, so the sky outside is ours too
const EVENING_EASE := 1.5       # seconds from afternoon to evening

## a floor's "style" -> the shader's floor_style number
const STYLES := {"marble": 0, "wood": 1, "pavers": 2}

var _rect := Rect2()
var _mat: ShaderMaterial
var _time := 0.0
var _walkers: Callable
var _watch: Node2D = null
var _spacing := 22.0
var _ripples: Array[Vector4] = []
var _next := 0
var _last: Dictionary = {}      # instance_id -> the feet's last ripple position
var _pool := Rect2()
var _evening_rect := Rect2()
var _evening_from_y := -INF
var _evening := 0.0
var _held := 0.0                # an evening asked for from outside (0 = none), already eased by whoever asks
var _view_center := Vector2(INF, INF)
var _step_clock := 0.0
var _plaza: Dictionary = {}
var _wade := {}                 # instance_id -> { n: Node2D, cur: px under the water now, to: px it is going to }
var _waders: Array[Vector4] = []
const STEP_EVERY := 0.1         # how often the wading feet are looked at (a step takes a quarter second or more)


## True if the art direction asks for the plaza ground.
static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "plaza"


func build(bounds: Rect2, style: ArtStyle, plaza: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/plaza_floor.gdshader")

	var rects: Array[Vector4] = []
	var tiles: Array[Color] = []
	var firsts: Array[Color] = []
	var styles := PackedFloat32Array()
	var parapets := PackedFloat32Array()
	for f in plaza.get("floors", []):
		if rects.size() >= MAX_FLOORS:
			push_warning("PlazaGround: only the first %d floors are drawn" % MAX_FLOORS)
			break
		var r := PlazaRealm.rect_of(f.get("rect", []))
		rects.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
		tiles.append(WorldData.to_color(f.get("tile_b", [0.95, 0.79, 0.83])))
		# a floor's own first colour (otherwise the shared tile_a: alpha 0 says "none")
		firsts.append(WorldData.to_color(f["tile_a"]) if f.has("tile_a") else Color(0, 0, 0, 0))
		styles.append(float(STYLES.get(String(f.get("style", "marble")), 0)))
		parapets.append(float(f.get("parapet", 0.0)))
	var count := rects.size()
	while rects.size() < MAX_FLOORS:
		rects.append(Vector4(0, 0, -1, -1))
		tiles.append(Color.WHITE)
		firsts.append(Color(0, 0, 0, 0))
		styles.append(0.0)
		parapets.append(0.0)
	_mat.set_shader_parameter("floors", rects)
	_mat.set_shader_parameter("floor_parapet", parapets)
	_mat.set_shader_parameter("floor_b", tiles)
	_mat.set_shader_parameter("floor_a", firsts)
	_mat.set_shader_parameter("floor_style", styles)
	# rugs on the wooden floors
	var rugs: Array[Vector4] = []
	var fields: Array[Color] = []
	var trims: Array[Color] = []
	for r in plaza.get("rugs", []):
		if rugs.size() >= MAX_FLOORS:
			break
		var rr := PlazaRealm.rect_of(r.get("rect", []))
		rugs.append(Vector4(rr.position.x, rr.position.y, rr.end.x, rr.end.y))
		fields.append(WorldData.to_color(r.get("field", [0.5, 0.2, 0.25])))
		trims.append(WorldData.to_color(r.get("trim", [0.9, 0.7, 0.4])))
	var rug_count := rugs.size()
	while rugs.size() < MAX_FLOORS:
		rugs.append(Vector4(0, 0, -1, -1))
		fields.append(Color.WHITE)
		trims.append(Color.WHITE)
	_mat.set_shader_parameter("rugs", rugs)
	_mat.set_shader_parameter("rug_field", fields)
	_mat.set_shader_parameter("rug_trim", trims)
	_mat.set_shader_parameter("rug_count", rug_count)
	# the baked light map (the spec's plaza.light: { map, rect })
	var light: Dictionary = plaza.get("light", {})
	var lpath := String(light.get("map", ""))
	var lrect := PlazaRealm.rect_of(light.get("rect", []))
	var lok := lpath != "" and ResourceLoader.exists(lpath) and lrect.has_area()
	if lok:
		_mat.set_shader_parameter("light_tex", load(lpath))
		_mat.set_shader_parameter("light_rect", Vector4(lrect.position.x, lrect.position.y, lrect.end.x, lrect.end.y))
	_mat.set_shader_parameter("has_light", 1.0 if lok else 0.0)
	for key in ["plank_w", "plank_l"]:
		if plaza.has(key):
			_mat.set_shader_parameter(key, float(plaza[key]))
	_mat.set_shader_parameter("floor_count", count)
	_pool = PlazaRealm.rect_of((plaza.get("pool", {}) as Dictionary).get("rect", []))
	_mat.set_shader_parameter("pool", Vector4(_pool.position.x, _pool.position.y, _pool.end.x, _pool.end.y) if _pool.has_area() else Vector4.ZERO)
	var pool_cfg: Dictionary = plaza.get("pool", {})
	_mat.set_shader_parameter("pool_ramp", float(pool_cfg.get("ramp", 56.0)))
	_mat.set_shader_parameter("pool_infinity", 1.0 if String(pool_cfg.get("infinity", "")) == "north" else 0.0)
	_plaza = plaza
	_wade.clear()
	_waders.clear()
	for i in MAX_WADERS:
		_waders.append(Vector4.ZERO)
	_mat.set_shader_parameter("waders", _waders)
	_mat.set_shader_parameter("tile", float(plaza.get("tile", 40.0)))

	for key in ["tile_a", "vein", "grout", "rim_lit", "rim_shade"]:
		if cfg.has(key):
			_mat.set_shader_parameter(key, WorldData.to_color(cfg[key]))
	var renames := { "sun": "sun_color", "sun_evening": "sun_evening", "water_deep": "water_deep", "water_shallow": "water_shallow", "cloud": "cloud_color" }
	for key in renames:
		if cfg.has(key):
			_mat.set_shader_parameter(renames[key], WorldData.to_color(cfg[key]))
	for key in ["thickness", "sun_radius", "horizon_fade", "stars", "sun_strength"]:
		if cfg.has(key):
			_mat.set_shader_parameter(key, float(cfg[key]))
	if cfg.has("sun_at"):
		_mat.set_shader_parameter("sun_at", WorldData.to_vec2(cfg["sun_at"]))
	_mat.set_shader_parameter("sky", _stops(cfg.get("sky", []), ["#8fb8e8", "#c9b6f0", "#f7b7d2", "#ffd3a8", "#fff0c9"]))
	_mat.set_shader_parameter("evening_sky", _stops(cfg.get("evening_sky", []), ["#2b2a5c", "#2b2a5c", "#6a4c93", "#e07a9a", "#ffb482"]))
	# The three textures; a missing one is skipped by the shader (a flat slab, plain water, a cloudless sky).
	for pair in [["marble", "marble_tex", "has_marble"], ["caustics", "caustics_tex", "has_caustics"], ["clouds", "clouds_tex", "has_clouds"],
			["wood", "wood_tex", "has_wood"]]:
		var path := String(cfg.get(pair[0], ""))
		var ok := path != "" and ResourceLoader.exists(path)
		if ok:
			_mat.set_shader_parameter(pair[1], load(path))
		_mat.set_shader_parameter(pair[2], 1.0 if ok else 0.0)

	var ev: Dictionary = plaza.get("evening", {})
	_evening_rect = PlazaRealm.rect_of(ev.get("rect", []))
	_evening_from_y = float(ev.get("from_y", -INF))
	_spacing = maxf(8.0, float(cfg.get("ripple_spacing", 22.0)))
	_ripples.clear()
	for i in MAX_RIPPLES:
		_ripples.append(Vector4(0, 0, -1000.0, 0))
	_mat.set_shader_parameter("ripples", _ripples)
	_evening = 0.0
	_mat.set_shader_parameter("evening", 0.0)
	material = _mat
	queue_redraw()


static func _stops(list: Array, fallback: Array) -> Array[Color]:
	var out: Array[Color] = []
	for i in 5:
		if i < list.size():
			out.append(WorldData.to_color(list[i]))
		else:
			out.append(Color(String(fallback[i])))
	return out


## Whose footsteps ring the water: a Callable returning the actors present (the same one GlowTrail is handed).
func set_walkers(walkers: Callable) -> void:
	_walkers = walkers


## Whose place decides the evening: the local player (only your own screen goes to evening on the terrace).
func set_watch(node: Node2D) -> void:
	_watch = node


## Whether `p` is somewhere the evening has come (the terrace and the sky round it).
func is_evening_at(p: Vector2) -> bool:
	return p.y < _evening_from_y or (_evening_rect.has_area() and _evening_rect.has_point(p))


func evening() -> float:
	return _evening


## Hold the evening at `level` (0..1) on this screen, whatever the place (0 lets go). Eased by the caller.
func hold_evening(level: float) -> void:
	_held = clampf(level, 0.0, 1.0)


## Snap the evening straight to where the watched player stands (an arrival, not a walk: no easing).
func settle_evening() -> void:
	if _watch != null and is_instance_valid(_watch):
		_evening = 1.0 if is_evening_at(_watch.position) else 0.0
		if _mat != null:
			_mat.set_shader_parameter("evening", _evening)


## A ring on the water at `pos`, now.
func add_ripple(pos: Vector2, strength := 1.0) -> void:
	_ripples[_next] = Vector4(pos.x, pos.y, _time, strength)
	_next = (_next + 1) % MAX_RIPPLES
	if _mat != null:
		_mat.set_shader_parameter("ripples", _ripples)


func _process(delta: float) -> void:
	if _mat == null:
		return
	_time += delta
	_mat.set_shader_parameter("now", _time)
	var vis := ViewCull.visible_world_rect(self, 0.0)
	if vis.has_area():
		var c := vis.get_center()
		if c.distance_squared_to(_view_center) > 0.01:
			_view_center = c
			_mat.set_shader_parameter("view_center", c)
	if _watch != null and is_instance_valid(_watch):
		var target := 1.0 if is_evening_at(_watch.position) else 0.0
		if _held > 0.0 and _held > target:
			if not is_equal_approx(_evening, _held):
				_evening = _held
				_mat.set_shader_parameter("evening", _held)
		elif not is_equal_approx(_evening, target):
			_evening = move_toward(_evening, target, delta / EVENING_EASE)
			var eased := _evening * _evening * (3.0 - 2.0 * _evening)
			_mat.set_shader_parameter("evening", eased)
	# (In a crowd every actor present is one walker, so they are looked at ten times a second, not every frame.)
	_step_clock += delta
	if _step_clock >= STEP_EVERY and _walkers.is_valid() and _pool.has_area():
		_step_clock = 0.0
		_ring_steps()
	if not _wade.is_empty():
		_ease_wading(delta)


## Who is in the water and how deep (ten times a second, from _ring_steps): the depth they are going to.
func _note_wader(n: Node2D, feet: Vector2) -> void:
	var depth := PlazaRealm.wade_depth(_plaza, feet)
	if n is CompanionView:
		depth = 0.0 if (n as CompanionView).is_airborne() else depth * COMPANION_WADE
	var id := n.get_instance_id()
	if depth <= 0.0 and not _wade.has(id):
		return
	if not _wade.has(id):
		_wade[id] = { "n": n, "cur": 0.0, "to": depth }
	else:
		_wade[id]["to"] = depth


## Every frame, only for those in (or just out of) the water: ease each waterline, and write it and the rings
## round the legs only when they changed.
func _ease_wading(delta: float) -> void:
	var rings_changed := false
	var slot := 0
	for id in _wade.keys():
		var w: Dictionary = _wade[id]
		var n: Node2D = w["n"]
		if not is_instance_valid(n):
			_wade.erase(id)
			rings_changed = true
			continue
		var cur := move_toward(float(w["cur"]), float(w["to"]), WADE_EASE * delta)
		var mat := n.material as ShaderMaterial
		var feet := ANIMAL_FEET if n is CompanionView else PERSON_FEET
		if not is_equal_approx(cur, float(w["cur"])) and mat != null and mat.shader == OtherworldLook.SHADER:
			mat.set_shader_parameter("wade", cur)
			mat.set_shader_parameter("wade_foot", feet)
		w["cur"] = cur
		if cur <= 0.0 and float(w["to"]) <= 0.0:
			_wade.erase(id)
			rings_changed = true
			continue
		if slot < MAX_WADERS:
			var half := 9.0 if n is CompanionView else 6.5
			var ring := Vector4(n.position.x, n.position.y + feet - cur * 0.85, half, clampf(cur / 4.0, 0.0, 1.0))
			if ring != _waders[slot]:
				_waders[slot] = ring
				rings_changed = true
			slot += 1
	for i in range(slot, MAX_WADERS):
		if _waders[i] != Vector4.ZERO:
			_waders[i] = Vector4.ZERO
			rings_changed = true
	if rings_changed:
		_mat.set_shader_parameter("waders", _waders)


## A step in the pool rings the water. Only actors standing in the pool are looked at past the first test.
func _ring_steps() -> void:
	var seen := {}
	for w in _walkers.call():
		if not is_instance_valid(w):
			continue
		var n := w as Node2D
		if n == null or not n.is_visible_in_tree():
			continue
		var feet := n.position + Vector2(0, 2)
		_note_wader(n, n.position + Vector2(0, ANIMAL_FEET if n is CompanionView else PERSON_FEET))
		if not _pool.has_point(feet):
			continue
		var id := n.get_instance_id()
		seen[id] = true
		if not _last.has(id):
			_last[id] = feet
			add_ripple(feet, 0.7)
			continue
		var step: Vector2 = feet - _last[id]
		var len := step.length()
		if len < _spacing:
			continue
		_last[id] = feet
		if len > _spacing * 6.0:
			continue   # a world-hop arrival or a puppet's first packet, not a step
		add_ripple(feet, 0.55 if n is CompanionView else 1.0)
	if _last.size() > seen.size():
		for id in _last.keys():
			if not seen.has(id):
				_last.erase(id)


func _draw() -> void:
	if _rect.has_area():
		draw_rect(_rect, Color.WHITE)
