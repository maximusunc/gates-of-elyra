class_name NightWatchView
extends CanvasLayer
## DOZEWOOD's NIGHT WATCH, drawn (Your Nook, "Nook cottages, as built"; "Changes, 2026-11-30 (second pass)"): lying in
## your cottage's hammock and watching the night, the view goes first person, looking up. A layer over the world (under
## the HUD), only on your own screen:
##   * the EYELIDS: one shader quad (assets/dz_eyelids.gdshader) closing over the view and opening again, soft and a
##     little warm at their edges (light through the lids), a faint haze while the sky is still out of focus. Hidden
##     once the eyes are open and the sky is sharp;
##   * the SKY: one shader quad (assets/dz_night_sky.gdshader): stars, a milky band, the moon, slow clouds, a little out
##     of focus at first, and now and then a SHOOTING STAR (a streak with a fading tail, from two uniforms);
##   * a few TREES' dark crowns framing its edges, each on its trunk rising from the edge of the view, a faint moonlit rim
##     on the crowns (NookWatch.frame_trees, through the look-up camera);
##   * FIREFLIES drifting and blinking close over you;
##   * on an odd night, what's out: the lantern-whale swimming over (a LanternWhaleView of its own, on the same clock),
##     or the Sleepwalker's vast shape passing over the treetops, dark against the sky.
## NookActivityDirector drives it (`show_view` each frame while watching or while the eyes close or open). Cost: the sky
## and the lids are a quad each; the trees are drawn once a look (the camera never moves) and then sway by a transform;
## the fireflies are a dozen small dots; a shooting star is two uniforms a frame while it crosses (under a second).
## While the sky is up the world under it isn't drawn (the director hides it).

const FIREFLY := Color(0.88, 1.0, 0.62)

var _root: Node2D
var _sky: ColorRect
var _mat: ShaderMaterial
var _lids: ColorRect
var _lid_mat: ShaderMaterial
var _lid_last := Vector2(-1, -1)   # (lid, blur) last set on the lids
var _star_on := false
var _trees: Node2D
var _flies: Node2D
var _walker: Sprite2D
var _whale: LanternWhaleView = null
var _cfg: Dictionary = {}
var _sil: Array = []           # the framing trees' silhouettes, on the screen, from the view's middle
var _leaf := Color(0.03, 0.04, 0.08)
var _rim := Color(0.22, 0.20, 0.38)
var _moon_dir := Vector2(0.24, -0.22)
var _n_flies := 14
var _t := 0.0
var _size := Vector2(640, 360)


## Build it from the spec's `hangout.nooks.activities.watch.sky` (colours, the moon, how many fireflies).
func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	layer = 1
	name = "NightWatch"
	_leaf = _col("leaf", _leaf)
	_rim = _col("rim", _rim)
	var ma: Variant = cfg.get("moon_at", [0.24, -0.22])
	_moon_dir = Vector2(float(ma[0]), float(ma[1])) if ma is Array and (ma as Array).size() >= 2 else _moon_dir
	_n_flies = clampi(int(cfg.get("fireflies", 14)), 0, 40)
	_root = Node2D.new()
	_root.name = "Root"
	add_child(_root)
	_sky = ColorRect.new()
	_sky.name = "Sky"
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/dz_night_sky.gdshader")
	for k in ["top", "edge", "band", "moon", "cloud"]:
		if cfg.get(k) is Array:
			_mat.set_shader_parameter(k, _col(k, Color.WHITE))
	_mat.set_shader_parameter("moon_at", _moon_dir)
	_sky.material = _mat
	_root.add_child(_sky)
	_walker = Sprite2D.new()
	_walker.name = "Sleepwalker"
	_walker.visible = false
	_walker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_walker)
	_trees = Node2D.new()
	_trees.name = "Trees"
	_trees.draw.connect(_draw_trees)
	_root.add_child(_trees)
	_flies = Node2D.new()
	_flies.name = "Fireflies"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flies.material = add
	_flies.draw.connect(_draw_flies)
	_root.add_child(_flies)
	_lids = ColorRect.new()
	_lids.name = "Eyelids"
	_lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lid_mat = ShaderMaterial.new()
	_lid_mat.shader = load("res://assets/dz_eyelids.gdshader")
	if cfg.get("top") is Array:
		_lid_mat.set_shader_parameter("haze", _col("top", Color.WHITE).lerp(Color(0.6, 0.56, 0.8), 0.4))
	_lids.material = _lid_mat
	_lids.visible = false
	add_child(_lids)
	visible = false


func _col(key: String, fallback: Color) -> Color:
	var v: Variant = _cfg.get(key)
	return WorldData.to_color(v) if v is Array else fallback


## The view now: the sky up (`sky_on`) or the wood still under the lids; the lids `lid` shut (0 open .. 1 shut); the sky
## `blur` out of focus (1 .. 0); a shooting star crossing (`star`: NookWatch.star, or {}).
func show_view(sky_on: bool, lid: float, blur: float, star: Dictionary) -> void:
	visible = sky_on or lid > 0.0
	if not visible:
		return
	var size := half_size() * 2.0
	if size != _size or _sky.size != size:
		_size = size
		_sky.size = _size
		_lids.size = _size
		_mat.set_shader_parameter("aspect", _size.x / maxf(1.0, _size.y))
		_lid_mat.set_shader_parameter("aspect", _size.x / maxf(1.0, _size.y))
		_trees.position = _size * 0.5
		_flies.position = _size * 0.5
	_root.visible = sky_on
	if sky_on:
		_set_star(star)
	var lb := Vector2(lid, blur if sky_on else 0.0)
	_lids.visible = lb.x > 0.0 or lb.y > 0.0
	if _lids.visible and lb != _lid_last:
		_lid_mat.set_shader_parameter("lid", lb.x)
		_lid_mat.set_shader_parameter("soft", lb.y)
		_mat.set_shader_parameter("soft", lb.y)
	if not _lids.visible and _lid_last.y > 0.0:
		_mat.set_shader_parameter("soft", 0.0)
	_lid_last = lb if _lids.visible else Vector2.ZERO


## The few trees framing the view (NookWatch.frame_trees), once a look: the camera doesn't move after.
func set_trees(sil: Array) -> void:
	_sil = sil
	_trees.queue_redraw()


## A shooting star crossing now ({ from, dir, tail, t }) or not ({}): a few uniforms while it crosses, one when it's gone.
func _set_star(star: Dictionary) -> void:
	if star.is_empty():
		if _star_on:
			_star_on = false
			_mat.set_shader_parameter("star_t", -1.0)
		return
	_star_on = true
	var from: Vector2 = star["from"]
	var dir: Vector2 = star["dir"]
	_mat.set_shader_parameter("star_line", Vector4(from.x, from.y, dir.x, dir.y))
	_mat.set_shader_parameter("star_tail", float(star.get("tail", 0.32)))
	_mat.set_shader_parameter("star_t", float(star["t"]))


## Whether a shooting star is in the sky now (tests).
func star_showing() -> bool:
	return _star_on


## Half the view's size (the trees are laid out from its middle).
func half_size() -> Vector2:
	return (get_viewport().get_visible_rect().size if is_inside_tree() else _size) * 0.5


## Every frame while it shows: the treetops sway a little, the fireflies drift and blink.
func tick(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_trees.rotation = sin(_t * 0.37) * 0.006
	_trees.scale = Vector2.ONE * (1.0 + 0.004 * sin(_t * 0.23))
	_flies.queue_redraw()


## The Sleepwalker passing over the treetops (or not, `at` null): `proj` puts its head `up` units high over its feet at
## `at`; it is drawn as a vast dark shape from its sheet (`tex`, `region`), leaning in over you like the trees.
func show_walker(proj: ViewProjection, at: Variant, up: float, tex: Texture2D, region: Rect2) -> void:
	if at == null or tex == null:
		_walker.visible = false
		return
	var c := proj.project3(at as Vector2, up)
	if c.z <= 0.0:
		_walker.visible = false
		return
	var pos := _size * 0.5 + Vector2(c.x, c.y)
	_walker.visible = true
	_walker.texture = tex
	_walker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if Sewn.scale_of(tex) == 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	_walker.region_enabled = true
	_walker.region_rect = region
	_walker.position = pos
	var out := Vector2(c.x, c.y)
	_walker.rotation = (out.angle() + PI * 0.5) if out.length() > 1.0 else 0.0
	_walker.scale = Vector2.ONE * clampf(c.z * 1.4, 0.3, 3.0) * Sewn.scale_of(tex)
	_walker.modulate = Color(_leaf.lerp(_rim, 0.5), 0.92)


## The lantern-whale swims over (from `start_ms` to `until_ms` on the shared clock, crossing as the world's does), or
## `until_ms` 0: not tonight.
func show_whale(start_ms: int, until_ms: int, cross: float) -> void:
	if until_ms <= 0:
		if _whale != null:
			_whale.stop()
		return
	if _whale == null:
		_whale = LanternWhaleView.new()
		_whale.name = "Whale"
		_root.add_child(_whale)
		_root.move_child(_whale, _trees.get_index())   # (high over the treetops: behind their crowns)
		_whale.z_index = 0
	_whale.cross = cross
	_whale.swim(start_ms, until_ms)


func whale() -> LanternWhaleView:
	return _whale


func _draw_trees() -> void:
	var trunk := _leaf.lerp(_rim, 0.18)
	var outlines: Array = []
	for s in _sil:
		var c: Vector2 = s["crown"]
		var r := float(s["r"])
		var shape := Transform2D(0.0, Vector2(r, r), 0.0, c) * NookWatch.crown_outline(int(s["seed"]))
		outlines.append(shape)
		var a: Vector2 = s["from"]
		var b: Vector2 = s["to"]
		if a.distance_to(b) <= 0.5:
			continue
		var side := (b - a).orthogonal().normalized()
		var w0 := float(s["w_from"]) * 0.5
		var w1 := float(s["w_to"]) * 0.5
		var quad := PackedVector2Array([a + side * w0, b + side * w1, b - side * w1, a - side * w0])
		var alpha := float(s["a"])
		if alpha >= 1.0:
			_trees.draw_colored_polygon(quad, trunk)
		else:
			# see-through: only the part outside its own crown, so the two don't double up
			for part in Geometry2D.clip_polygons(quad, shape):
				if not Geometry2D.is_polygon_clockwise(part):
					_trees.draw_colored_polygon(part, Color(trunk, alpha))
	# the crowns (laid out by the tree's own seed, so they hold still through the tilt): a faint rim lit from the moon's
	# side, then the dark leaves over it; a crown fading in or out is just its leaves, evenly see-through
	var to_moon := _moon_dir.normalized()
	for i in _sil.size():
		var s: Dictionary = _sil[i]
		if float(s["a"]) >= 1.0:
			var off := to_moon * maxf(1.0, float(s["r"]) * 0.05)
			_trees.draw_colored_polygon(Transform2D(0.0, off) * (outlines[i] as PackedVector2Array), _rim)
	for i in _sil.size():
		_trees.draw_colored_polygon(outlines[i], Color(_leaf, float(_sil[i]["a"])))


func _draw_flies() -> void:
	var half := _size * 0.5
	for i in _n_flies:
		var fi := float(i)
		var p := Vector2(sin(_t * (0.11 + 0.013 * fi) + fi * 1.7) * half.x * 0.85, cos(_t * (0.09 + 0.011 * fi) + fi * 2.3) * half.y * 0.8)
		var blink := pow(maxf(0.0, sin(_t * (0.7 + 0.05 * fi) + fi * 1.3)), 3.0)
		if blink < 0.02:
			continue
		var r := 1.6 + 0.6 * float(i % 3)
		_flies.draw_circle(p, r * 3.2, Color(FIREFLY, 0.10 * blink))
		_flies.draw_circle(p, r * 1.8, Color(FIREFLY, 0.18 * blink))
		_flies.draw_circle(p, r, Color(FIREFLY, 0.9 * blink))
