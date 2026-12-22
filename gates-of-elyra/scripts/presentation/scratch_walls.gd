class_name ScratchWalls
extends Node2D
## Underroot's tunnel walls in scratchboard: braided roots run along every `hedge` of the spec, with a boss of roots
## coiled where walls meet or end. Three pictures (tools/gen_underroot.py): a strip for the walls that run across the
## screen, one for those that run up it (each repeats, pinned to the world, so they join wherever two runs abut), and a
## few bosses side by side. A world asks for it with "strips" in its hedge entity, in place of the leafy tile.
##
## Drawn ONCE: this is its own node under WorldArt's drawing (which repaints every frame), so the walls cost the GPU a
## few hundred still quads and the CPU nothing. Pure presentation: the collision is the hedges', untouched.

const SCALE := 1.0 / 3.0    # "@3x" art
const LIFT := 14.0          # how far a wall's top stands above its foot (WorldArt.HEDGE_HEIGHT)

var _runs: Array = []       # [{ a, b, t }] as WorldArt keeps them
var _h: Texture2D
var _v: Texture2D
var _knots: Texture2D
var _knot_n := 3
var _knot_foot := 41.0      # world px from a boss's top to the wall's corner point


static func wanted(style: ArtStyle) -> bool:
	return style.entity("hedge").has("strips")


func build(style: ArtStyle, hedges: Array) -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var cfg: Dictionary = style.entity("hedge")["strips"]
	_h = SpriteSlot.resolve(cfg, "across")
	_v = SpriteSlot.resolve(cfg, "up")
	_knots = SpriteSlot.resolve(cfg, "knots")
	_knot_n = maxi(1, int(cfg.get("knot_count", 3)))
	_knot_foot = float(cfg.get("knot_foot", 41.0))
	_runs = hedges
	queue_redraw()


func _draw() -> void:
	var nodes := {}   # Vector2i -> true: every wall end, once
	for pass_h in [false, true]:   # the runs up the screen first, then those across, in front of them
		for h in _runs:
			var a: Vector2 = h["a"]
			var b: Vector2 = h["b"]
			nodes[Vector2i(a.round())] = true
			nodes[Vector2i(b.round())] = true
			var across := absf(a.y - b.y) < 0.5
			if across != pass_h:
				continue
			if across:
				_strip(_h, Rect2(minf(a.x, b.x), a.y - LIFT * 0.5 - _h.get_height() * SCALE * 0.5, absf(b.x - a.x), _h.get_height() * SCALE), true)
			else:
				_strip(_v, Rect2(a.x - _v.get_width() * SCALE * 0.5, minf(a.y, b.y) - LIFT, _v.get_width() * SCALE, absf(b.y - a.y) + LIFT), false)
	if _knots == null:
		return
	var at: Array = nodes.keys()
	at.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return p.y < q.y)
	var kw := _knots.get_width() / _knot_n
	var size := Vector2(kw, _knots.get_height())
	for p in at:
		var k := posmod(p.x * 7 + p.y * 13, _knot_n)
		var flip := posmod(p.x * 5 + p.y * 3, 2) == 1
		var dest := Rect2(Vector2(p) - Vector2(size.x * SCALE * 0.5, _knot_foot), size * SCALE)
		if flip:
			draw_set_transform(Vector2(2.0 * p.x, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(_knots, dest, Rect2(Vector2(k * kw, 0), size))
		if flip:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One run: the strip repeats along it, pinned to the world.
func _strip(tex: Texture2D, r: Rect2, across: bool) -> void:
	if tex == null or not r.has_area():
		return
	var span := Vector2(tex.get_size()) * SCALE
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(Vector2(p.x / span.x, (p.y - r.position.y) / span.y) if across else Vector2((p.x - r.position.x) / span.x, p.y / span.y))
	draw_colored_polygon(pts, Color.WHITE, uvs, tex)
