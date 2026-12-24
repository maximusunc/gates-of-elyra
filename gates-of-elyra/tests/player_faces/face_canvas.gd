class_name FaceCanvas
extends RefCounted
## Collects the shapes of a face's drawing, in drawing order, and applies the STYLE's treatment (data/rig/styles.json) as they
## come in: muted or punchier colours, outlines (or none), a sketchy second line. Everything is in head units (the head's
## middle is 0,0 and its radius 100), and colours are hex strings until they're on a finished shape.

const LINE := "#33251f"
const DARK_TO := "#3b2647"

var style: Dictionary
var shapes: Array[FaceShape] = []


func _init(style_: Dictionary) -> void:
	style = style_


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


static func _full(c: String) -> bool:
	return c.begins_with("#") and c.length() == 7


## The style's colour treatment: muted toward paper (Storybook) or pushed away from grey. (A short "#fff" is left alone.)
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


# ------------------------------------------------------------ adding shapes

func _add(path: FacePath, xf := Transform2D.IDENTITY) -> FaceShape:
	var s := FaceShape.new()
	s.path = path
	s.xf = xf
	shapes.append(s)
	return s


## A filled shape with the style's outline. `inside` (path, colour): something drawn on it, and only on it.
func shape(path: FacePath, fill: String, lw: float, inside: FacePath = null, inside_fill := "") -> void:
	_add(path).set_fill(tone(fill))
	if inside != null:
		var s := _add(inside)
		s.set_fill(inside_fill)
		s.clip = path
	if not style.get("line", false):
		return
	var tint = style.get("tint")
	var lc := LINE
	if tint != null and _full(fill):
		lc = mix(fill, DARK_TO, tint)
	elif float(style.get("lw", 1.0)) > 1.2:
		lc = "#141014"
	if style.get("sketch", false):
		_add(path, Transform2D(0.0, Vector2(1.6, 1.2))).set_stroke(lc, lw * 0.45, 0.45)
	_add(path).set_stroke(lc, lw * float(style.get("lw", 1.0)))


## A line in the style's own colour for a face's lines (or the given colour): brows, mouths, glasses.
func stroke(path: FacePath, color := LINE, width := 3.5) -> void:
	_add(path).set_stroke(str(style.get("feature", LINE)) if color == LINE else tone(color), width)


## A plain filled shape with no outline: pupils, blush, freckles.
func blob(path: FacePath, fill: String, opacity := 1.0) -> void:
	_add(path).set_fill(tone(fill), opacity)
