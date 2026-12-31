class_name GlowCreature
extends RefCounted
## One of Nocthollow's own creatures as it's drawn in the glowing look (GlowWood keeps them): its server-moved self is still a PalView, which says where it is,
## which way it's going and when it's been touched; this is its body. It shines by the same rule as everything there: while somebody walks by it draws into
## itself and puts its light out (and the server has it make off), and its light comes up again once they're still. Touched, it blazes for a moment.
##
## Cost: worked out only while it's in view; its body is one or two pictures. Pure presentation.

const KINDS := { "lumejelly": "jelly", "glimmerhop": "hop", "stiltwhisk": "whisk", "driftray": "ray", "lanternsnail": "snail" }
const HUE := { "jelly": Color(1.0, 0.25, 0.8), "hop": Color(1.0, 0.55, 0.16), "whisk": Color(0.12, 0.75, 1.0), "ray": Color(0.10, 0.55, 1.0), "snail": Color(0.75, 0.75, 0.45) }
const FLOATS := { "jelly": 9.0, "ray": 24.0 }          # px over the moss
const BEATS := { "jelly": 6.0, "ray": 7.0 }            # pictures a second, always
const STRIDE := 6.5                                    # px a step of a walking one's picture
const SHY := 125.0                                     # somebody walking this near sends it dark (the server's `shy.reach`)
const POOL := { "ray": 64.0, "whisk": 60.0 }

var pal: PalView
var kind := ""
var _wood: GlowWood
var _body: Sprite2D
var _shut: Sprite2D           # with its eyes closed
var _hue := Color.WHITE
var _size := Vector2.ONE
var _faces := 1.0
var _was := Vector2.ZERO
var _gone := 0.0
var _pace := 0.0
var _t := 0.0
var _lit := 0.0
var _drawn_in := 0.0
var _picture := -1


func _init(wood: GlowWood, p: PalView) -> void:
	_wood = wood
	pal = p
	kind = KINDS[p.species_name()]
	pal.bare = true
	pal.queue_redraw()
	pal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_t = GlowPlanting.shuffled(p.position) * 40.0
	_was = p.position
	var sort: String = GlowGround.TURNS.keys()[p.coat() % 3]
	var c: Color = HUE[kind]
	_hue = Color.from_hsv(fposmod(c.h + float(GlowGround.TURNS[sort]) / TAU, 1.0), c.s, c.v)
	_body = wood.creature_part("%s_0" % kind, sort)
	_size = _body.scale
	pal.add_child(_body)
	if kind == "hop":
		_shut = wood.creature_part("hop_1", sort)
		pal.add_child(_shut)


## view: what can be seen, and a bit.
func step(delta: float, view: Rect2) -> void:
	_t += delta
	var at := pal.position
	if not view.has_point(at) or not pal.visible:
		_was = at
		return
	var moved := at - _was
	_was = at
	_gone += moved.length()
	_pace = lerpf(_pace, moved.length() / maxf(delta, 0.001), 1.0 - exp(-delta * 5.0))
	if absf(moved.x) > 0.05 * delta * 60.0:
		_faces = signf(moved.x)
	var scared := not _wood.who_stirs(at, SHY).is_empty()
	var want := 0.0 if scared else 0.05 + 0.90 * _wood.still_at(at)
	_lit = lerpf(_lit, want, 1.0 - exp(-delta * (1.3 if want > _lit else 9.0)))
	_drawn_in = lerpf(_drawn_in, 1.0 if scared else 0.0, 1.0 - exp(-delta * (11.0 if scared else 1.6)))
	var ablaze := pal.pulsing()
	var up := float(FLOATS.get(kind, 0.0))
	if up > 0.0:
		up += 3.5 * sin(_t * 1.1)
	elif kind == "hop":
		up = (absf(sin(_gone * 0.13)) * minf(_pace / 20.0, 1.0) + ablaze * absf(sin(ablaze * TAU))) * 7.0
	match kind:
		"jelly", "ray":
			_show(int(_t * float(BEATS[kind])) % 6)
		"whisk":
			_show(0 if _pace < 4.0 else 1 + int(_gone / STRIDE) % 6)
	_body.position.y = -up
	_body.scale = Vector2(_size.x * _faces, _size.y) * Vector2(1.0 - 0.10 * _drawn_in, 1.0 - (0.34 if kind in ["hop", "snail"] else 0.16) * _drawn_in)
	var own := Color(_lit * 0.62, 0.0, 0.35 if kind == "jelly" else 0.0)
	if ablaze > 0.0:
		own.r = 1.0 + 0.7 * ablaze
	_body.self_modulate = own
	if _shut != null:
		var blink := fposmod(_t, 3.4) < 0.14 or (_drawn_in > 0.5 and ablaze <= 0.0)
		_shut.visible = blink
		_body.visible = not blink
		_shut.position = _body.position
		_shut.scale = _body.scale
		_shut.self_modulate = own
	_wood.glint(at, _hue * (0.34 * _lit + 0.5 * ablaze), float(POOL.get(kind, 46.0)))


func _show(n: int) -> void:
	if n != _picture:
		_picture = n
		_wood.picture_of(_body, "%s_%d" % [kind, n])
