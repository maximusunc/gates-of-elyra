class_name RigCanvas
extends RefCounted
## Collects the character rig's shapes for one pose, in drawing order, and applies the
## STYLE's treatment as they come in: muted or punchier colours, outlines (or none), cel
## shading clipped to its shape, a sketchy second line, pencil or halftone patterns.
## The rig works in a canvas of w x h units (300 x 580 front and back, 340 x 580 in profile)
## with the feet on y = h - 40; RigPainter scales that to the sheet's cell.
##
## Colours are hex strings while the rig works (as in the Python tool), turned into Color
## only on the finished shapes.

const LINE := "#33251f"
const DARK_TO := "#3b2647"
const LIGHT_TO := "#fff4d8"

var w := 300.0
var h := 580.0
var style: Dictionary
var shapes: Array[RigShape] = []
var _g := Transform2D.IDENTITY
var _stack: Array[Transform2D] = []


func _init(style_: Dictionary, w_: float = 300.0, h_: float = 580.0) -> void:
	style = style_
	w = w_
	h = h_


# ------------------------------------------------------------ colours

static func _hx(s: String) -> Array:
	var t := s.trim_prefix("#")
	return [t.substr(0, 2).hex_to_int(), t.substr(2, 2).hex_to_int(), t.substr(4, 2).hex_to_int()]


static func _hex(r: float, g: float, b: float) -> String:
	return "#%02x%02x%02x" % [clampi(roundi(r), 0, 255), clampi(roundi(g), 0, 255), clampi(roundi(b), 0, 255)]


static func mix(a: String, b: String, t: float) -> String:
	var x := _hx(a)
	var y := _hx(b)
	return _hex(x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t)


static func dark(c: String, t: float = 0.22) -> String:
	return mix(c, DARK_TO, t)


static func light(c: String, t: float = 0.25) -> String:
	return mix(c, LIGHT_TO, t)


static func _full(c: String) -> bool:
	return c.begins_with("#") and c.length() == 7


## The style's colour treatment: muted toward paper (Storybook) or pushed away from grey.
func tone(c: String) -> String:
	if not _full(c):
		return c
	var mu: float = style.get("mute", 0.0)
	if mu > 0.0:
		return mix(c, "#b9ab96", mu)
	if mu < 0.0:
		var v := _hx(c)
		var avg: float = (v[0] + v[1] + v[2]) / 3.0
		var k := -mu
		return _hex(v[0] + (v[0] - avg) * k, v[1] + (v[1] - avg) * k, v[2] + (v[2] - avg) * k)
	return c


# ------------------------------------------------------------ groups

## Everything added until pop() is moved by xf (inside any group already open).
func push(xf: Transform2D) -> void:
	_stack.append(_g)
	_g = _g * xf


func pop() -> void:
	_g = _stack.pop_back()


static func rotate_about(deg: float, cx: float, cy: float) -> Transform2D:
	return Transform2D(0.0, Vector2(cx, cy)) * Transform2D(deg_to_rad(deg), Vector2.ZERO) * Transform2D(0.0, Vector2(-cx, -cy))


# ------------------------------------------------------------ adding shapes

func _add(path: RigPath, xf: Transform2D) -> RigShape:
	var s := RigShape.new()
	s.path = path
	s.xf = _g * xf
	shapes.append(s)
	return s


## A filled shape with the style's outline and shading. shade (in the same space as the
## shape) is drawn in sfill, clipped to the shape; extra shapes (made with raw()/raw_line())
## are clipped to it too.
func shape(path: RigPath, fill: String, shade: RigPath = null, sfill: String = "", line: bool = true,
		lw: float = 3.5, extra: Array = [], xf: Transform2D = Transform2D.IDENTITY) -> void:
	var raw_fill := fill
	var s := _add(path, xf)
	s.set_fill(tone(fill))
	if not style.get("shade", true):
		shade = null
	if sfill != "":
		sfill = tone(sfill)
	if shade != null or not extra.is_empty():
		var inner: Array[RigShape] = []
		var pat: String = str(style.get("pattern", "")) if style.get("pattern") != null else ""
		if shade != null:
			if pat == "":
				var sh := _add(shade, xf)
				sh.set_fill(sfill)
				inner.append(sh)
			else:
				var sh := _add(shade, xf)
				sh.set_fill(tone(raw_fill))
				inner.append(sh)
				var pt := _add(shade, xf)
				pt.pattern = pat
				inner.append(pt)
		for e in extra:
			var es: RigShape = e
			es.xf = _g * es.xf
			shapes.append(es)
			inner.append(es)
		for ins in inner:
			ins.clip = path
			ins.clip_xf = _g * xf
	if line and style.get("line", false):
		var tint = style.get("tint")
		var lc: String
		if tint != null and _full(raw_fill):
			lc = dark(raw_fill, tint)
		else:
			lc = "#141014" if float(style.get("lw", 1.0)) > 1.2 else LINE
		if style.get("sketch", false):
			var sk := _add(path, Transform2D(0.0, Vector2(1.6, 1.2)) * xf)
			sk.set_stroke(lc, lw * 0.45, false)
			sk.opacity = 0.45
			sk.apply_opacity()
		var ln := _add(path, xf)
		ln.set_stroke(lc, lw * float(style.get("lw", 1.0)), false)


## A line in the feature colour (or the given colour): brows, mouths, glasses. In the pixel
## style lines are much thicker and scale with the head, so they survive at game size.
func stroke(path: RigPath, color: String = LINE, width: float = 3.5, xf: Transform2D = Transform2D.IDENTITY,
		op: float = 1.0) -> void:
	color = str(style.get("feature", LINE)) if color == LINE else tone(color)
	var scales := false
	if style.get("pixel", false):
		width *= 2.4
		scales = true
	var s := _add(path, xf)
	s.set_stroke(color, width, scales)
	s.opacity = op
	s.apply_opacity()


## A plain filled shape with no outline or shading: pupils, blush, freckles.
func blob(path: RigPath, fill: String, xf: Transform2D = Transform2D.IDENTITY, op: float = 1.0) -> void:
	var s := _add(path, xf)
	s.set_fill(tone(fill))
	s.opacity = op
	s.apply_opacity()


## Add a shape made with raw() / raw_line() directly, as it is (no style treatment).
func put(s: RigShape) -> void:
	s.xf = _g * s.xf
	shapes.append(s)


## For shape()'s extra list: a fill in the colour given (not toned), in its own space.
static func raw(path: RigPath, fill: String, xf: Transform2D = Transform2D.IDENTITY, op: float = 1.0) -> RigShape:
	var s := RigShape.new()
	s.path = path
	s.xf = xf
	s.set_fill(fill)
	s.opacity = op
	s.apply_opacity()
	return s


## For shape()'s extra list: a line in the colour given, width in canvas units.
static func raw_line(path: RigPath, color: String, width: float, xf: Transform2D = Transform2D.IDENTITY) -> RigShape:
	var s := RigShape.new()
	s.path = path
	s.xf = xf
	s.set_stroke(color, width, true)
	return s
