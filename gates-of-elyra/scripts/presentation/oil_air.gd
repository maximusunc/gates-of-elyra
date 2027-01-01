class_name OilAir
extends SkyAir
## What hangs in the air of Loftreach, painted in oils: the mill's sails, kites on their strings, and the pictures the high clouds make. Painted afresh twelve times a
## second, like everything that's alive there (OilGround).

const TICK := 12.0

var _ground: OilGround
var _n := -1


func _ready() -> void:
	z_index = 20
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func build(sky: Dictionary, layer: SkyLayer) -> void:
	_ground = (layer as OilSky)._ground
	super.build(sky, layer)
	_hi_tex = [_ground.picture("puff_0"), _ground.picture("puff_1")]


func _process(delta: float) -> void:
	_time += delta
	if int(_time * TICK) != _n:
		_n = int(_time * TICK)
		queue_redraw()


func _draw_sails(w: Dictionary, vis: Rect2, cull: bool) -> void:
	var hub := WorldData.to_vec2(w["hub"])
	if cull and not vis.grow(60.0).has_point(hub):
		return
	var tex := _ground.picture("sail")
	for i in 4:
		draw_set_transform(hub, _time * float(w.get("speed", 0.5)) * TAU * 0.35 + i * PI * 0.5, Vector2.ONE / OilGround.PX)
		draw_texture(tex, -_ground.foot("sail"))
	draw_set_transform(hub, 0.0, Vector2.ONE)
	draw_circle(Vector2.ZERO, 3.6, Color(0.42, 0.28, 0.24), true, -1.0, true)
	draw_circle(Vector2(-0.9, -0.9), 1.6, Color(0.86, 0.66, 0.50), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_kite(k: Dictionary, vis: Rect2, cull: bool) -> void:
	var anchor := WorldData.to_vec2(k["anchor"])
	var phase := float(k.get("phase", 0.0))
	var size := float(k.get("size", 14.0)) * 1.15
	var c := WorldData.to_color(k.get("color", [0.96, 0.36, 0.3]))
	var light := c.lerp(Color(1.0, 0.95, 0.80), 0.72)
	var up := 1.0
	if k.has("stake"):
		up = float(_kite_up.get(String(k["stake"]), 0.0))
		if up < 0.04:                    # (it lies by its stake, under everyone: OilLoft)
			return
	var tip := LrSky.kite_tip(anchor, float(k.get("len", 160.0)), _wind, up, _time, phase)
	if cull and not vis.grow(60.0).intersects(Rect2(anchor, Vector2.ZERO).expand(tip).grow(30.0)):
		return
	OilKites.draw_line(self, anchor - Vector2(0, 12 if k.has("stake") else 0), tip, _time * 0.9 + phase, 15.0)
	OilKites.draw_kite(self, tip, size, { "shape": "diamond", "main": c, "accent": light, "tail": "bows" }, _time * 0.9 + phase)


## All the puffs of a picture ([texture, where, how big]): their own shade first, so that they stand off the clouds below, then themselves.
func _paint(puffs: Array, vis: Rect2, cull: bool) -> void:
	var a := _picture * _picture_alpha
	for shade: bool in [true, false]:
		for p: Array in puffs:
			var size: Vector2 = p[2]
			var at: Vector2 = p[1] + Vector2(sin(_time * 0.5 + p[1].x * 0.01) * 3.0, cos(_time * 0.4 + p[1].y * 0.01) * 2.0) - size * 0.5
			if cull and not vis.intersects(Rect2(at, size)):
				continue
			if shade:
				at += size * Vector2(0.05, 0.22)
			draw_texture_rect(p[0], Rect2(at, size), false, Color(0.40, 0.46, 0.82, 0.30 * a) if shade else Color(1, 1, 1, a))


func _draw_picture(vis: Rect2, cull: bool) -> void:
	_paint(_puffs.map(func(p: Array) -> Array:
		var which := int(p[2]) % 2
		var tex: Texture2D = _hi_tex[which]
		return [tex, Vector2(p[0], p[1]), tex.get_size() * ([120.0, 168.0][which] * 1.5 / tex.get_width()) * float(p[3])]), vis, cull)


func _draw_day_picture(vis: Rect2, cull: bool) -> void:
	_paint(_day_puffs.map(func(p: Array) -> Array:
		return [_puff_tex, _day_at + Vector2(p[0], p[1]), _puff_tex.get_size() * (46.0 / _puff_tex.get_width()) * float(p[3])]), vis, cull)
