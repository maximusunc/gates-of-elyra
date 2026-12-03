class_name SkyAir
extends Node2D
## What hangs in the air of a sky-island world, drawn ABOVE the scenery, the actors and everything else on the
## ground (a child of SkyLayer with a high z_index): the windmill's turning sails, kites on their long lines, and
## the PICTURE in the high clouds, which only shows when your companion has flown high enough to see it
## (SkyDirector feeds `set_picture`). Cheap by construction: a few dozen sprites and lines, each skipped when
## the camera cannot see it, and the picture draws nothing at all while it is invisible.

var _sky: Dictionary = {}
var _layer: SkyLayer = null
var _windmills: Array = []
var _kites: Array = []
var _puffs: Array = []
var _hi_tex: Array = []
var _picture := 0.0
var _picture_alpha := 0.95
var _time := 0.0
var _glow := 0.0                # a gentle brightening of the picture while the bird looks right at it
# Living in Loftreach (docs/worlds/loftreach.md), set by its world director; without one, the sky is as it was:
var _wind := Vector2.RIGHT      # which way the kites stream (a world direction)
var _kite_up: Dictionary = {}   # stake prop id -> 0 (folded on the grass) .. 1 (all the way out), for kites with a `stake`
var _day_puffs: Array = []      # today's picture in the high clouds: [[dx, dy, variant, scale]] round `_day_at`
var _day_at := Vector2.ZERO
var _puff_tex: Texture2D = null


func _ready() -> void:
	z_index = 20
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func build(sky: Dictionary, layer: SkyLayer) -> void:
	_sky = sky
	_layer = layer
	_windmills = sky.get("windmills", [])
	_kites = sky.get("kites", [])
	var pic: Dictionary = sky.get("picture", {})
	_puffs = pic.get("puffs", [])
	_picture_alpha = float(pic.get("alpha", 0.95))
	_hi_tex.clear()
	for n in (sky.get("hiclouds", {}) as Dictionary).get("textures", []):
		var path := "res://assets/sprites/%s.png" % String(n)
		if ResourceLoader.exists(path):
			_hi_tex.append(ResourceLoader.load(path))
	queue_redraw()


## 0 .. 1: how much of the picture in the high clouds shows (SkyView.picture_at).
func set_picture(v: float) -> void:
	_picture = clampf(v, 0.0, 1.0)


func picture() -> float:
	return _picture


## The wind the kites fly in (Loftreach's director: the usual way, or the way it has turned today).
func set_wind(dir: Vector2) -> void:
	if dir.length() > 0.0:
		_wind = dir.normalized()


## How far the kite tied to stake `stake` is let out (0 folded on the grass .. 1 all the way up).
func set_kite_up(stake: String, up: float) -> void:
	_kite_up[stake] = clampf(up, 0.0, 1.0)


## Today's picture in the high clouds, drawn with the same rule as the arrow (only while the picture shows), in
## round puffs of `tex` laid round `center`.
func set_day_picture(puffs: Array, center: Vector2, tex: Texture2D) -> void:
	_day_puffs = puffs
	_day_at = center
	_puff_tex = tex


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var vis := ViewCull.visible_world_rect(self, 140.0)
	var cull := vis.has_area()
	for w in _windmills:
		_draw_sails(w, vis, cull)
	for k in _kites:
		_draw_kite(k, vis, cull)
	if _picture > 0.01 and not _hi_tex.is_empty():
		_draw_picture(vis, cull)
	if _picture > 0.01 and _puff_tex != null and not _day_puffs.is_empty():
		_draw_day_picture(vis, cull)


func _draw_sails(w: Dictionary, vis: Rect2, cull: bool) -> void:
	var hub := WorldData.to_vec2(w["hub"])
	var blade := float(w.get("blade", 54.0))
	if cull and not vis.grow(blade).has_point(hub):
		return
	var spin := _time * float(w.get("speed", 0.5)) * TAU * 0.35
	for i in 4:
		var ang := spin + float(i) * PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		var side := dir.orthogonal()
		var inner := hub + dir * 7.0
		var outer := hub + dir * blade
		# the stock, then the lattice sail on its trailing side
		draw_line(hub, outer, Color(0.34, 0.24, 0.16), 2.0)
		var sail := PackedVector2Array([inner + side * 1.0, outer + side * 1.0, outer + side * 13.0, inner + side * 11.0])
		draw_colored_polygon(sail, Color(0.97, 0.94, 0.84, 0.96))
		draw_polyline(PackedVector2Array([inner + side * 1.0, outer + side * 1.0, outer + side * 13.0, inner + side * 11.0, inner + side * 1.0]), Color(0.36, 0.26, 0.18), 1.0)
		for k in 1:
			draw_line(hub + dir * (blade * 0.5) + side * 1.0, hub + dir * (blade * 0.5) + side * 12.0, Color(0.5, 0.4, 0.3, 0.8), 1.0)
	draw_circle(hub, 3.0, Color(0.30, 0.32, 0.38))
	draw_circle(hub + Vector2(-0.8, -0.8), 1.2, Color(0.7, 0.74, 0.82))


func _draw_kite(k: Dictionary, vis: Rect2, cull: bool) -> void:
	var anchor := WorldData.to_vec2(k["anchor"])
	var length := float(k.get("len", 160.0))
	var ph := float(k.get("phase", 0.0))
	var t := _time * 0.9 + ph
	var col := WorldData.to_color(k.get("color", [0.96, 0.36, 0.3]))
	var size := float(k.get("size", 14.0))
	# a kite on a stake flies only while someone has let it out (Loftreach's kites); folded, it lies by its stake
	var let_out := 1.0
	if k.has("stake"):
		let_out = float(_kite_up.get(String(k["stake"]), 0.0))
		if let_out < 0.04:
			if not cull or vis.grow(30.0).has_point(anchor):
				_draw_folded_kite(anchor, col, size)
			return
	# the way the wind goes (up and to the right, the way everything here leans), with its swing and bob
	var tip := LrSky.kite_tip(anchor, length, _wind, let_out, _time, ph)
	if cull and not vis.grow(60.0).intersects(Rect2(anchor, Vector2.ZERO).expand(tip).grow(30.0)):
		return
	# the line: a sagging curve down to the stake
	var pts := PackedVector2Array()
	for i in 9:
		var f := float(i) / 8.0
		var p := anchor.lerp(tip, f)
		p += Vector2(sin(t + f * 3.0) * 4.0 * f, 14.0 * sin(PI * f) * (1.0 - f))
		pts.append(p)
	draw_polyline(pts, Color(1, 1, 1, 0.55), 1.0, true)
	var tilt := 0.35 + 0.18 * sin(t * 1.3)
	var up := Vector2(sin(tilt), -cos(tilt))
	var right := up.orthogonal()
	var diamond := PackedVector2Array([tip + up * size * 1.25, tip + right * size * 0.8, tip - up * size * 0.95, tip - right * size * 0.8])
	draw_colored_polygon(diamond, col)
	var dark := PackedVector2Array([tip + up * size * 1.25, tip - up * size * 0.95, tip - right * size * 0.8])
	draw_colored_polygon(dark, col.darkened(0.22))
	draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), col.darkened(0.45), 1.0, true)
	draw_line(tip + up * size * 1.25, tip - up * size * 0.95, Color(1, 1, 1, 0.5), 1.0)
	draw_line(tip - right * size * 0.8, tip + right * size * 0.8, Color(1, 1, 1, 0.5), 1.0)
	# the tail: little bows on a wavy string
	var base := tip - up * size * 0.95
	var prev := base
	for i in 1 + int(size / 3.5):
		var f := float(i)
		var q := base + Vector2(sin(t * 1.6 - f * 0.9) * 6.0, f * 6.5)
		draw_line(prev, q, Color(1, 1, 1, 0.6), 1.0)
		draw_rect(Rect2(q + Vector2(-2.0, -1.0), Vector2(4.0, 2.0)), col.lightened(0.15 * f))
		prev = q


## A kite nobody has let out: folded on the grass beside its stake, its tail in a little curl.
func _draw_folded_kite(anchor: Vector2, col: Color, size: float) -> void:
	var c := anchor + Vector2(9.0, 7.0)
	var s := size * 0.55
	var kite := PackedVector2Array([c + Vector2(-s * 1.1, -s * 0.15), c + Vector2(0.0, -s * 0.45), c + Vector2(s * 0.9, 0.0), c + Vector2(0.0, s * 0.35)])
	draw_colored_polygon(kite, col.darkened(0.08))
	draw_colored_polygon(PackedVector2Array([kite[0], kite[2], kite[3]]), col.darkened(0.3))
	draw_polyline(PackedVector2Array([kite[0], kite[1], kite[2], kite[3], kite[0]]), col.darkened(0.5), 1.0)
	var prev := kite[2]
	for i in 4:
		var q := kite[2] + Vector2(3.0 + float(i) * 3.0, sin(float(i) * 1.8) * 2.0 + 1.0)
		draw_line(prev, q, Color(1, 1, 1, 0.55), 1.0)
		prev = q
	draw_rect(Rect2(prev + Vector2(-1.0, -1.0), Vector2(3.0, 2.0)), col.lightened(0.2))


## Today's picture (Loftreach's director): round puffs, bobbing like the arrow's, with the same soft halo.
func _draw_day_picture(vis: Rect2, cull: bool) -> void:
	var a := _picture * _picture_alpha
	var tsz := _puff_tex.get_size()
	for p in _day_puffs:
		var pos := _day_at + Vector2(float(p[0]), float(p[1]))
		var size := tsz * float(p[3])
		var bob := Vector2(sin(_time * 0.5 + pos.x * 0.01) * 2.0, cos(_time * 0.4 + pos.y * 0.01) * 1.5)
		var r := Rect2(pos - size * 0.5 + bob, size)
		if cull and not vis.intersects(r):
			continue
		SoftGlow.draw(self, pos + bob, size.x * 0.6, Color(1, 1, 1, 0.10 * a), 0.55)
		draw_texture_rect(_puff_tex, r, false, Color(1, 1, 1, a))


func _draw_picture(vis: Rect2, cull: bool) -> void:
	var a := _picture * _picture_alpha
	for p in _puffs:
		var pos := Vector2(float(p[0]), float(p[1]))
		var tex: Texture2D = _hi_tex[int(p[2]) % _hi_tex.size()]
		var sc := float(p[3]) * 1.35
		var size := tex.get_size() * sc
		var bob := Vector2(sin(_time * 0.5 + pos.x * 0.01) * 3.0, cos(_time * 0.4 + pos.y * 0.01) * 2.0)
		var r := Rect2(pos - size * 0.5 + bob, size)
		if cull and not vis.intersects(r):
			continue
		# a soft halo so the picture reads against any island or cloud beneath it
		SoftGlow.draw(self, pos + bob, size.x * 0.55, Color(1, 1, 1, 0.16 * a), 0.55)
		draw_texture_rect(tex, r, false, Color(1, 1, 1, a))
