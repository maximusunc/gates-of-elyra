extends RefCounted
## The Ruin's own views for KEEPING THE SANCTUARY (docs/worlds/the-ruin.md), used by its director (the-ruin.gd). Each
## changes only when what it shows changes; the few that animate (a lit sconce's flicker and its moths, the procession's
## glow) do so only near you or while something is happening.

const SCONCE_TEX := "res://assets/sprites/ru_sconce.png"
const LILY_TEX := "res://assets/sprites/ru_lily.png"
const FLAME_TEX := "res://assets/sprites/items/ru_flame.png"

## Small shared helpers (a soft glow, additive light, sprites standing on their feet).
class Fx:
	static var _glow: Texture2D

	## One soft round glow, shared by every light here (drawn additive, so it warms what it falls on).
	static func glow_texture() -> Texture2D:
		if _glow == null:
			var g := Gradient.new()
			g.set_color(0, Color(1.0, 0.86, 0.6, 1.0))
			g.set_color(1, Color(1.0, 0.6, 0.3, 0.0))
			g.add_point(0.35, Color(1.0, 0.74, 0.42, 0.55))
			var t := GradientTexture2D.new()
			t.gradient = g
			t.fill = GradientTexture2D.FILL_RADIAL
			t.fill_from = Vector2(0.5, 0.5)
			t.fill_to = Vector2(1.0, 0.5)
			t.width = 128
			t.height = 128
			_glow = t
		return _glow


	static func additive() -> CanvasItemMaterial:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		return m


	## A glow sprite of radius `r` px.
	static func make_glow(r: float, color: Color) -> Sprite2D:
		var s := Sprite2D.new()
		s.texture = Fx.glow_texture()
		s.material = Fx.additive()
		s.scale = Vector2.ONE * (r * 2.0 / 128.0)
		s.modulate = color
		return s


	## A sprite from a horizontal atlas of `frames`, standing with its foot at its position.
	static func atlas_sprite(path: String, frames: int) -> Sprite2D:
		var s := Sprite2D.new()
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			s.texture = tex
			s.hframes = frames
			s.centered = false
			s.offset = Vector2(-tex.get_width() / float(frames) * 0.5, -tex.get_height())
		return s


	## A single sprite standing with its foot at its position.
	static func foot_sprite(path: String) -> Sprite2D:
		var s := Sprite2D.new()
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			s.texture = tex
			s.centered = false
			s.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())
		return s


## A WALL SCONCE: the iron bracket (y-sorted with everyone), and while it burns a warm pool of light over everything
## round it, a glint on the water if it has one, and a couple of moths. Cold: just the bracket and ash.
class SconceView extends Node2D:
	var _sprite: Sprite2D
	var _light: Sprite2D
	var _glint: Sprite2D
	var _moths: MothDots
	var stage := -1
	var _t := 0.0

	func setup(glint: Variant) -> void:
		_sprite = Fx.atlas_sprite(SCONCE_TEX, 3)
		_sprite.position = Vector2(0, 10)
		add_child(_sprite)
		_light = Fx.make_glow(96.0, Color(1, 0.8, 0.55, 0.9))
		_light.position = Vector2(0, -4)
		_light.z_as_relative = false
		_light.z_index = 3
		add_child(_light)
		if glint is Vector2:
			_glint = Fx.make_glow(18.0, Color(1, 0.86, 0.6, 0.7))
			_glint.scale = Vector2(18.0 * 2.0 / 128.0 * 1.8, 18.0 * 2.0 / 128.0 * 0.5)
			_glint.position = (glint as Vector2) - position
			_glint.z_as_relative = false
			_glint.z_index = 3
			add_child(_glint)
		_moths = MothDots.new()
		_moths.position = Vector2(0, -6)
		_moths.z_as_relative = false
		_moths.z_index = 4
		add_child(_moths)
		set_stage(RuKeeping.Stage.COLD)

	func set_stage(st: int) -> void:
		if st == stage:
			return
		stage = st
		if _sprite.texture != null:
			_sprite.frame = 0 if st == RuKeeping.Stage.COLD else (1 if st == RuKeeping.Stage.LOW else 2)
		var lit := st != RuKeeping.Stage.COLD
		_light.visible = lit
		_moths.visible = lit
		if _glint != null:
			_glint.visible = lit
		var r := 96.0 if st == RuKeeping.Stage.LIT else 64.0
		_light.scale = Vector2.ONE * (r * 2.0 / 128.0)
		_light.modulate.a = 0.9 if st == RuKeeping.Stage.LIT else 0.6

	## A flicker and the moths' circling, called only for lit sconces near you, a few times a second.
	func animate(dt: float) -> void:
		if stage == RuKeeping.Stage.COLD:
			return
		_t += dt
		var base := 0.9 if stage == RuKeeping.Stage.LIT else 0.6
		_light.modulate.a = base * (0.9 + 0.1 * sin(_t * 7.3) * sin(_t * 3.1 + 1.0))
		if _glint != null:
			_glint.modulate.a = 0.45 + 0.3 * absf(sin(_t * 2.3))
		_moths.t = _t
		_moths.queue_redraw()


## Two moths round a flame: a few pixels, drawn only when told.
class MothDots extends Node2D:
	var t := 0.0

	func _draw() -> void:
		for i in 2:
			var a := t * (2.1 + i * 0.7) + i * 2.4
			var p := Vector2(cos(a) * (9.0 + i * 4.0), sin(a * 1.3) * (6.0 + i * 2.0) - 6.0)
			var wing := 1.0 if int(t * 12.0 + i) % 2 == 0 else 0.0
			draw_rect(Rect2(p - Vector2(1, 0), Vector2(2, 1)), Color(0.86, 0.82, 0.72, 0.9))
			draw_rect(Rect2(p + Vector2(-1, -1 - wing), Vector2(1, 1)), Color(0.92, 0.9, 0.84, 0.8))
			draw_rect(Rect2(p + Vector2(1, -1 - wing), Vector2(1, 1)), Color(0.92, 0.9, 0.84, 0.8))


## The mote of flame your companion carries from a fire to a sconce, lighting its way.
class FlameMote extends Node2D:
	var _t := 0.0
	var _flame: Sprite2D
	var _light: Sprite2D

	func _ready() -> void:
		z_as_relative = false
		z_index = 4
		_light = Fx.make_glow(56.0, Color(1, 0.8, 0.5, 0.75))
		_light.material = Fx.additive()
		add_child(_light)
		_flame = Sprite2D.new()
		if ResourceLoader.exists(FLAME_TEX):
			_flame.texture = load(FLAME_TEX)
		_flame.scale = Vector2(0.55, 0.55)
		add_child(_flame)

	func bob(dt: float) -> void:
		_t += dt
		_flame.position = Vector2(sin(_t * 3.0) * 1.5, sin(_t * 5.0) * 1.2)
		_light.modulate.a = 0.65 + 0.1 * sin(_t * 9.0)


## THE PROCESSION's flagstones: two lanes of worn paired stones down the colonnade, on the floor under everyone, that
## glow where a pair walks them. Redrawn only while something glows.
class FlagstoneView extends Node2D:
	const STONE_TEX := "res://assets/sprites/ru_proc_stone.png"
	var cfg: Dictionary = {}
	var glow: PackedFloat32Array = PackedFloat32Array()   # per stone: lane 0 then lane 1
	var warm := Color(1.0, 0.78, 0.46)

	func setup(c: Dictionary) -> void:
		cfg = c
		glow.resize(RuProcession.stone_count(cfg) * 2)
		glow.fill(0.0)
		queue_redraw()

	func lit(i: int, lane: int, v: float) -> void:
		if i < 0 or lane < 0 or lane > 1:
			return
		var k := i * 2 + lane
		if k < glow.size() and glow[k] < v:
			glow[k] = v

	## Let every glow die down by `amount`; true while any still glows (worth another redraw).
	func fade(amount: float) -> bool:
		var any := false
		for k in glow.size():
			if glow[k] > 0.0:
				glow[k] = maxf(0.0, glow[k] - amount)
				any = true
		return any

	var _tex: Texture2D = null

	func _draw() -> void:
		if _tex == null and ResourceLoader.exists(STONE_TEX):
			_tex = load(STONE_TEX)
		var n := RuProcession.stone_count(cfg)
		for i in n:
			for lane in 2:
				var c := RuProcession.stone_pos(i, lane, cfg)
				var r := Rect2((c - Vector2(15, 11)).round(), Vector2(30, 22))
				if _tex != null:
					draw_texture_rect(_tex, r, false)
				else:
					draw_rect(r, Color(0.56, 0.55, 0.5, 0.55))
				var g := glow[i * 2 + lane]
				if g > 0.0:
					draw_rect(r.grow(-2), Color(warm.r, warm.g, warm.b, 0.55 * g))
					draw_rect(r.grow(2), Color(warm.r, warm.g, warm.b, 0.18 * g), false, 2.0)


## THE LIGHT IN THE GROVE: a slanting shaft of daylight down through the broken roof, and the bright patch it lays on
## the ground. Drawn once; the director only moves it.
class ShaftView extends Node2D:
	var patch := 34.0

	func _ready() -> void:
		material = Fx.additive()
		z_as_relative = false
		z_index = 3

	func _draw() -> void:
		var top := Vector2(-150, -330)
		var col := Color(0.9, 0.94, 0.78)
		var pts := PackedVector2Array([top + Vector2(-26, 0), top + Vector2(26, 0), Vector2(patch, 0), Vector2(-patch, 0)])
		var cols := PackedColorArray([Color(col, 0.0), Color(col, 0.0), Color(col, 0.22), Color(col, 0.22)])
		draw_polygon(pts, cols)
		var inner := PackedVector2Array([top + Vector2(-10, 0), top + Vector2(10, 0), Vector2(patch * 0.5, 0), Vector2(-patch * 0.5, 0)])
		draw_polygon(inner, PackedColorArray([Color(col, 0.0), Color(col, 0.0), Color(col, 0.18), Color(col, 0.18)]))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, patch * 1.25, Color(col, 0.18))
		draw_circle(Vector2.ZERO, patch, Color(col, 0.3))
		draw_circle(Vector2.ZERO, patch * 0.6, Color(col, 0.22))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A GROVE-LILY: closed, half open, open, or (on your own screen, once you've picked it) just its stem.
class LilyView extends Node2D:
	var _sprite: Sprite2D
	var frame := -1

	func _ready() -> void:
		_sprite = Fx.atlas_sprite(LILY_TEX, 4)
		add_child(_sprite)
		show_frame(0)

	func show_frame(f: int) -> void:
		if f == frame or _sprite == null or _sprite.texture == null:
			return
		frame = f
		_sprite.frame = f


## The lilies laid at the foot of the last Warden's lantern, a little fan of them (newest in front). Redrawn only
## when the server says the count changed.
class LaidLilies extends Node2D:
	var count := 0
	var _tex: Texture2D

	func _ready() -> void:
		if ResourceLoader.exists(LILY_TEX):
			_tex = load(LILY_TEX)

	func set_count(n: int) -> void:
		if n == count:
			return
		count = n
		queue_redraw()

	func _draw() -> void:
		if _tex == null:
			return
		var fw := _tex.get_width() / 4.0
		var src := Rect2(fw * 2.0, 0, fw, _tex.get_height())
		for i in count:
			var side := -1.0 if i % 2 == 0 else 1.0
			var x := side * (4.0 + float(i / 2) * 7.0) if i > 0 else 0.0
			var y := -float(i / 2) * 1.5
			draw_texture_rect_region(_tex, Rect2(Vector2(x - fw * 0.5, y - _tex.get_height() + 4.0), Vector2(fw, _tex.get_height())), src)


## Two fresh marks on the Wardens' tally stone, bright for the visit you scored them in.
class FreshMarks extends Node2D:
	func _draw() -> void:
		var c := Color(0.96, 0.92, 0.8)
		for x in [-6.0, -3.0]:
			draw_line(Vector2(x, -12), Vector2(x, -6), c, 1.0)
		draw_rect(Rect2(Vector2(-9, -14), Vector2(10, 10)), Color(1, 0.9, 0.6, 0.12))


## The small warm bloom at the end of the Procession: a wash that swells and fades (on your own screen).
static func bloom(host: Node, strength := 0.22) -> void:
	if host == null or not host.is_inside_tree():
		return
	var layer := CanvasLayer.new()
	layer.layer = 79
	var rect := ColorRect.new()
	rect.color = Color(1.0, 0.86, 0.58, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	host.add_child(layer)
	var tw := layer.create_tween()
	tw.tween_property(rect, "color:a", strength, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(rect, "color:a", 0.0, 2.4).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(layer.queue_free)
