extends Node2D
## One of Nocthollow's own creatures, for trying the shore out (demo.gd): it potters about where it lives, its light dim while people walk by, and when
## it has been still for a while it comes a little nearer. In the finished world the server moves them (ambient pals); this only stands in for that.

const PACE := { "hop": 26.0, "snail": 5.0, "jelly": 9.0, "whisk": 14.0, "ray": 16.0 }
const SIZE := { "hop": 0.62, "snail": 0.66, "jelly": 0.70, "whisk": 0.95, "ray": 0.80 }
const HUE := { "hop_0": Color(1.0, 0.55, 0.16), "hop_2": Color(0.15, 1.0, 0.7), "snail_0": Color(0.75, 0.75, 0.45), "jelly_0": Color(1.0, 0.25, 0.8), "jelly_1": Color(0.15, 0.8, 1.0),
	"whisk_0": Color(0.12, 0.75, 1.0), "ray_0": Color(0.10, 0.55, 1.0) }

var wood: GlowWood
var kind := ""
var home := Vector2.ZERO
var ask := Callable()            # (where) -> whether it may be there
var _name := ""
var _body: Sprite2D
var _shut: Sprite2D
var _pool: Sprite2D
var _to := Vector2.ZERO
var _rest := 0.0
var _t := 0.0
var _lit := 0.3
var _rng := RandomNumberGenerator.new()


func begin(w: GlowWood, n: String, at: Vector2, may: Callable) -> void:
	wood = w
	_name = n
	kind = n.get_slice("_", 0)
	home = at
	ask = may
	_rng.seed = hash(n) + int(at.x)
	_t = _rng.randf() * 9.0
	_rest = _rng.randf_range(1.0, 5.0)
	_to = at
	_pool = Sprite2D.new()
	_pool.texture = _soft()
	_pool.scale = Vector2(1.0, 0.75) * (1.15 if kind in ["ray", "whisk"] else 0.85)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_pool.material = add
	add_child(_pool)
	_body = w.thing(n, Vector2.ZERO)
	_body.scale *= 1.0
	add_child(_body)
	if kind == "hop":
		_shut = w.thing("hop_%d" % (int(n.get_slice("_", 1)) + 1), Vector2.ZERO)
		add_child(_shut)
	position = at


static func _soft() -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = 96
	g.height = 96
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	g.gradient.colors = PackedColorArray([Color(0.30, 0.30, 0.30), Color(0.17, 0.17, 0.17), Color(0.04, 0.04, 0.04), Color.BLACK])
	return g


func step(delta: float, you: Vector2) -> void:
	_t += delta
	var still := wood.still_at(position)
	_lit = lerpf(_lit, 0.32 + 0.63 * still, 1.0 - exp(-delta * 1.5))
	var gone := position.distance_to(_to)
	if gone > 1.5:
		var d := (_to - position) / gone
		position += d * minf(PACE[kind] * delta, gone)
		if absf(d.x) > 0.2 and kind in ["snail", "whisk"]:
			_body.scale.x = absf(_body.scale.x) * signf(d.x)
	else:
		_rest -= delta
		if _rest <= 0.0:
			_rest = _rng.randf_range(3.0, 9.0)
			var p := home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(8.0, 34.0) * Vector2(1.0, 0.7)
			var off := position.distance_to(you)
			if still > 0.55 and off < 190.0:                      # it's quiet: nearer, but never right up to you
				p = you + (position - you).normalized().rotated(_rng.randf_range(-0.5, 0.5)) * maxf(46.0, off - _rng.randf_range(20.0, 50.0))
				_rest = _rng.randf_range(2.0, 4.0)
			if ask.call(p, kind):
				_to = p
	var up := 0.0
	if kind == "hop" and gone > 1.5:
		up = absf(sin(_t * 5.0)) * 6.0
	elif kind in ["jelly", "ray"]:
		up = 9.0 + 3.5 * sin(_t * 1.1) + (15.0 if kind == "ray" else 0.0)
	_body.position.y = -up
	var own := Color(_lit * 0.62, 0.0, 0.35 if kind == "jelly" else 0.0)
	_body.self_modulate = own
	if _shut != null:
		var blink := fposmod(_t, 3.4) < 0.14
		_shut.visible = blink
		_body.visible = not blink
		_shut.position.y = -up
		_shut.self_modulate = own
	var c: Color = HUE[_name]
	_pool.self_modulate = Color(c.r, c.g, c.b) * (_lit * 1.25)
