class_name RigShape
extends RefCounted
## One shape of a drawn pose: a path, where it sits (xf: path space -> rig canvas), and how
## it is painted. Plain data; RigPainter turns a list of these into triangles.

var path: RigPath
var xf := Transform2D.IDENTITY
var filled := false
var fill := Color.BLACK
var stroked := false
var stroke := Color.BLACK
var width := 0.0
var width_scales := false   # true: the line thickens with xf (pixel features); false: canvas units
var opacity := 1.0
var clip: RigPath = null    # drawn only inside this shape...
var clip_xf := Transform2D.IDENTITY   # ...placed here
var pattern := ""           # "hatch" or "dots": a pattern overlay (Storybook, Inked)


func set_fill(hex: String) -> void:
	filled = true
	fill = Color.html(hex)


func set_stroke(hex: String, w: float, scales: bool) -> void:
	stroked = true
	stroke = Color.html(hex)
	width = w
	width_scales = scales


func apply_opacity() -> void:
	fill.a *= opacity
	stroke.a *= opacity
