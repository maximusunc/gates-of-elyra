class_name FacePath
extends RefCounted
## A path of a face's drawing (FaceDrawings), kept as NUMBERS: a flat list of commands, each an opcode and its values.
##   MOVE x y | LINE x y | CUBIC c1x c1y c2x c2y x y | QUAD cx cy x y
##   ARC rx ry rotation_deg large sweep x y | CLOSE
## Written as SVG path text (parse), or built with the methods, which chain: FacePath.new().m(0, 0).l(10, 0).z()

enum { MOVE, LINE, CUBIC, QUAD, ARC, CLOSE }

var cmds := PackedFloat64Array()

static var _cache := {}
static var _tok: RegEx


func m(x: float, y: float) -> FacePath:
	cmds.append_array([MOVE, x, y])
	return self


func l(x: float, y: float) -> FacePath:
	cmds.append_array([LINE, x, y])
	return self


func c(x1: float, y1: float, x2: float, y2: float, x: float, y: float) -> FacePath:
	cmds.append_array([CUBIC, x1, y1, x2, y2, x, y])
	return self


func q(x1: float, y1: float, x: float, y: float) -> FacePath:
	cmds.append_array([QUAD, x1, y1, x, y])
	return self


func a(rx: float, ry: float, rot: float, large: bool, sweep: bool, x: float, y: float) -> FacePath:
	cmds.append_array([ARC, rx, ry, rot, 1.0 if large else 0.0, 1.0 if sweep else 0.0, x, y])
	return self


func z() -> FacePath:
	cmds.append(CLOSE)
	return self


func ellipse(cx: float, cy: float, rx: float, ry: float) -> FacePath:
	m(cx - rx, cy)
	a(rx, ry, 0.0, true, false, cx + rx, cy)
	a(rx, ry, 0.0, true, false, cx - rx, cy)
	return z()


static func oval(cx: float, cy: float, rx: float, ry: float) -> FacePath:
	return FacePath.new().ellipse(cx, cy, rx, ry)


## Parse SVG path text: M L C Q Z, all in capitals (measured from the middle, not from the last point). Cached by text.
static func parse(d: String) -> FacePath:
	if _cache.has(d):
		return _cache[d]
	if _tok == null:
		_tok = RegEx.new()
		_tok.compile("[MLCQZ]|-?(?:\\d+\\.?\\d*|\\.\\d+)")
	var t: Array[String] = []
	for found in _tok.search_all(d):
		t.append(found.get_string())
	var p := FacePath.new()
	var i := 0
	while i < t.size():
		var n: Array[float] = []
		for v in t.slice(i + 1, i + 7):
			n.append(v.to_float())
		match t[i]:
			"M":
				p.m(n[0], n[1])
				i += 3
			"L":
				p.l(n[0], n[1])
				i += 3
			"C":
				p.c(n[0], n[1], n[2], n[3], n[4], n[5])
				i += 7
			"Q":
				p.q(n[0], n[1], n[2], n[3])
				i += 5
			"Z":
				p.z()
				i += 1
			_:
				push_error("FacePath: can't read %s in %s" % [t[i], d])
				return p
	_cache[d] = p
	return p
