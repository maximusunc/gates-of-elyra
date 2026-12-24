class_name FaceShape
extends RefCounted
## One shape of a face's drawing: a path, where it sits (xf: path space -> canvas), and how it is painted. Plain data;
## FacePainter turns a list of these into triangles.

var path: FacePath
var xf := Transform2D.IDENTITY
var filled := false
var fill := Color.BLACK
var stroked := false
var stroke := Color.BLACK
var width := 0.0
var clip: FacePath = null             # drawn only inside this shape...
var clip_xf := Transform2D.IDENTITY   # ...placed here


func set_fill(hex: String, opacity := 1.0) -> void:
	filled = true
	fill = Color.html(hex)
	fill.a *= opacity


func set_stroke(hex: String, w: float, opacity := 1.0) -> void:
	stroked = true
	stroke = Color.html(hex)
	stroke.a *= opacity
	width = w
