class_name UpsideSky
extends Node2D
## DOZEWOOD's UPSIDE-DOWN NIGHT (Odd Nights, issue #190): the sky pools below. Over each pond a deep night-sky lies in the
## water (darkest in the middle, paler toward the shore), with small stars twinkling in it, a thin moon in the biggest,
## and a faint pale haze on the moss round the edge, as if the sky had spilled a little. Pure presentation, set up once
## from the ponds' shore rings (WorldArt.pond_rings) and a colour block; a child of WorldArt, so it lies on the ground
## under everyone. Redrawn a few times a second while any pond is on screen.

const REDRAW := 1.0 / 8.0

var _seams: Array = []   # where a sewn wood's ponds run into each other, its cord rounds the corner off: rings that do the same
var _ponds: Array = []   # [{ ring: PackedVector2Array, c: Vector2, r: float, stars: [Vector2, phase] }]
var _deep := Color(0.10, 0.10, 0.30)
var _pale := Color(0.46, 0.44, 0.78)
var _star := Color(0.95, 0.94, 1.0)
var _alpha := 0.62
var _time := 0.0
var _acc := 0.0
var _moon := -1


func setup(rings: Array, cfg: Dictionary) -> void:
	_deep = WorldData.to_color(cfg.get("deep", [0.10, 0.10, 0.30]))
	_pale = WorldData.to_color(cfg.get("pale", [0.46, 0.44, 0.78]))
	_star = WorldData.to_color(cfg.get("stars", [0.95, 0.94, 1.0]))
	_alpha = float(cfg.get("alpha", 0.62))
	_ponds = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 190
	var biggest := 0.0
	_seams = _rounded(rings) if Sewn.on() else []
	for ring in rings:
		var pts: PackedVector2Array = ring
		if pts.size() < 3:
			continue
		var c := Vector2.ZERO
		for p in pts:
			c += p
		c /= float(pts.size())
		var r := 0.0
		for p in pts:
			r += p.distance_to(c)
		r /= float(pts.size())
		var stars: Array = []
		for k in int(clampf(r / 5.0, 8, 44)):
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r * 0.78
			stars.append([c + Vector2(cos(a), sin(a) * 0.9) * d, rng.randf() * TAU, rng.randf_range(0.6, 1.4)])
		if r > biggest:
			biggest = r
			_moon = _ponds.size()
		_ponds.append({ "ring": pts, "c": c, "r": r, "stars": stars })
	visible = not _ponds.is_empty()
	set_process(visible)
	queue_redraw()


## The ponds that touch as one ring, its inner corners filled in.
static func _rounded(rings: Array) -> Array:
	var out: Array = rings.duplicate()
	var i := 0
	while i < out.size():
		var j := i + 1
		while j < out.size():
			var both := Geometry2D.merge_polygons(out[i], out[j])
			if both.size() == 1:
				out[i] = both[0]
				out.remove_at(j)
				j = i + 1
			else:
				j += 1
		i += 1
	var closed: Array = []
	for ring in out:
		for big in Geometry2D.offset_polygon(ring, 26.0, Geometry2D.JOIN_ROUND):
			closed.append_array(Geometry2D.offset_polygon(big, -26.0, Geometry2D.JOIN_ROUND).filter(func(r: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(r)))
	return closed


func pond_count() -> int:
	return _ponds.size()


func _process(delta: float) -> void:
	_time += delta
	_acc += delta
	if _acc < REDRAW:
		return
	_acc = 0.0
	queue_redraw()


func _draw() -> void:
	var vis := ViewCull.visible_world_rect(self, 60.0)
	var cull := vis.has_area()
	for pd in _ponds:   # a pale haze spilled on the moss round the edge
		if cull and not vis.grow(float(pd["r"])).has_point(pd["c"]):
			continue
		SoftGlow.draw(self, pd["c"], float(pd["r"]) * 1.35, Color(_pale.r, _pale.g, _pale.b, 0.16 * _alpha), 0.8)
	for ring in _seams:
		draw_colored_polygon(ring, Color(_deep.r, _deep.g, _deep.b, 1.0))
	for pd in _ponds:   # then the sky in the water
		if cull and not vis.grow(float(pd["r"])).has_point(pd["c"]):
			continue
		# opaque, so where two ponds overlap there's no seam; the paler glow toward the near shore is a horizon
		draw_colored_polygon(pd["ring"], Color(_deep.r, _deep.g, _deep.b, 1.0))
	for i in _ponds.size():
		var pd: Dictionary = _ponds[i]
		var c: Vector2 = pd["c"]
		var r: float = pd["r"]
		if cull and not vis.grow(r).has_point(c):
			continue
		SoftGlow.draw(self, c + Vector2(0, r * 0.4), r * 0.75, Color(_pale.r, _pale.g, _pale.b, 0.34 * _alpha), 0.45)
		for s in pd["stars"]:
			var tw := 0.5 + 0.5 * sin(_time * float(s[2]) + float(s[1]))
			var sp: Vector2 = s[0]
			draw_circle(sp, 0.9 + 0.8 * tw, Color(_star.r, _star.g, _star.b, 0.45 + 0.55 * tw))
			if tw > 0.7:
				var arm := 2.0 + 2.0 * tw
				draw_line(sp + Vector2(-arm, 0), sp + Vector2(arm, 0), Color(_star.r, _star.g, _star.b, 0.6 * tw), 1.0)
				draw_line(sp + Vector2(0, -arm), sp + Vector2(0, arm), Color(_star.r, _star.g, _star.b, 0.6 * tw), 1.0)
		if i == _moon:   # a thin moon lying in the biggest pond, the wrong way up
			var mc := c + Vector2(r * 0.28, -r * 0.18)
			SoftGlow.draw(self, mc, 26.0, Color(0.92, 0.92, 1.0, 0.35 * _alpha))
			draw_circle(mc, 9.0, Color(0.95, 0.95, 1.0, 0.9 * _alpha), true, -1.0, true)
			draw_circle(mc + Vector2(0, -4), 8.0, Color(_deep.r, _deep.g, _deep.b, 0.95), true, -1.0, true)
