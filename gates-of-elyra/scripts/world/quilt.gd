class_name Quilt
extends RefCounted
## How high the duvet is, in a world whose ground is one (Dozewood): diamonds of stuffing, 72 px across and 48 down, stitched down along
## their edges. Pure: the shaders do the same sum (assets/pillow_quilt.gdshaderinc), and the picture of it is made from it (tools/softwood/ground.py).

const ACROSS := 72.0
const DOWN := 48.0
const RISE := 9.83       # px up the screen from a seam to the top of a diamond
const SUNK := 7.02       # how far under the ground's own line a seam is


## Px up the screen (less than nothing: down) from where the spot would be on flat ground.
static func up(p: Vector2) -> float:
	var a := p.x / ACROSS + p.y / DOWN
	var b := p.x / ACROSS - p.y / DOWN
	return RISE * sqrt(absf(sin(PI * a)) * absf(sin(PI * b))) - SUNK


## The same for something as wide as a pair of feet: it bridges a seam rather than drop into it.
static func under(p: Vector2, wide := 9.0) -> float:
	return (up(p) * 2.0 + up(p + Vector2(wide, 0)) + up(p - Vector2(wide, 0)) + up(p + Vector2(0, wide * 0.68)) + up(p - Vector2(0, wide * 0.68))) / 6.0
