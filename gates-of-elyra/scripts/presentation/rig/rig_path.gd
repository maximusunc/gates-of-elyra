class_name RigPath
extends RefCounted
## A path for the character rig, kept as NUMBERS (never text while drawing): a flat list of
## absolute commands, each an opcode followed by its values.
##   MOVE x y | LINE x y | CUBIC c1x c1y c2x c2y x y | QUAD cx cy x y
##   ARC rx ry rotation_deg large sweep x y | CLOSE
## Static shapes come from data/rig/parts.json as SVG path text and are parsed once
## (parse() caches them); shapes that move with the sliders are built in code with the
## builder methods, which chain: RigPath.new().m(0, 0).l(10, 0).z()

enum { MOVE, LINE, CUBIC, QUAD, ARC, CLOSE }

var cmds := PackedFloat64Array()
var _px := 0.0   # the pen, for relative commands while building
var _py := 0.0
var _sx := 0.0   # where the current subpath started
var _sy := 0.0

static var _cache := {}
static var _tok: RegEx


func m(x: float, y: float) -> RigPath:
	cmds.append_array([MOVE, x, y])
	_px = x; _py = y; _sx = x; _sy = y
	return self


func l(x: float, y: float) -> RigPath:
	cmds.append_array([LINE, x, y])
	_px = x; _py = y
	return self


## Relative line, and the horizontal / vertical relative lines SVG calls h and v.
func rl(dx: float, dy: float) -> RigPath:
	return l(_px + dx, _py + dy)


func h(dx: float) -> RigPath:
	return l(_px + dx, _py)


func v(dy: float) -> RigPath:
	return l(_px, _py + dy)


func habs(x: float) -> RigPath:
	return l(x, _py)


func vabs(y: float) -> RigPath:
	return l(_px, y)


func c(x1: float, y1: float, x2: float, y2: float, x: float, y: float) -> RigPath:
	cmds.append_array([CUBIC, x1, y1, x2, y2, x, y])
	_px = x; _py = y
	return self


func q(x1: float, y1: float, x: float, y: float) -> RigPath:
	cmds.append_array([QUAD, x1, y1, x, y])
	_px = x; _py = y
	return self


func a(rx: float, ry: float, rot: float, large: bool, sweep: bool, x: float, y: float) -> RigPath:
	cmds.append_array([ARC, rx, ry, rot, 1.0 if large else 0.0, 1.0 if sweep else 0.0, x, y])
	_px = x; _py = y
	return self


func z() -> RigPath:
	cmds.append(CLOSE)
	_px = _sx; _py = _sy
	return self


## An ellipse, drawn as two half arcs (the same as the Python tool's E()).
func ellipse(cx: float, cy: float, rx: float, ry: float) -> RigPath:
	m(cx - rx, cy)
	a(rx, ry, 0.0, true, false, cx + rx, cy)
	a(rx, ry, 0.0, true, false, cx - rx, cy)
	return z()


static func oval(cx: float, cy: float, rx: float, ry: float) -> RigPath:
	return RigPath.new().ellipse(cx, cy, rx, ry)


## Parse SVG path text (M L H V C Q A Z, upper or lower case). Cached by text, so a shape
## from the data file is parsed once however often it is drawn.
static func parse(d: String) -> RigPath:
	if _cache.has(d):
		return _cache[d]
	if _tok == null:
		_tok = RegEx.new()
		_tok.compile("[MmLlHhVvCcQqAaZz]|-?(?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][-+]?\\d+)?")
	var t := PackedStringArray()
	for mt in _tok.search_all(d):
		t.append(mt.get_string())
	var p := RigPath.new()
	var cmd := ""
	var i := 0
	var n := t.size()
	while i < n:
		var tk := t[i]
		if tk.length() == 1 and "MmLlHhVvCcQqAaZz".contains(tk):
			cmd = tk
			i += 1
			if cmd == "Z" or cmd == "z":
				p.z()
			continue
		var rel := cmd == cmd.to_lower()
		var ox := p._px if rel else 0.0
		var oy := p._py if rel else 0.0
		match cmd.to_upper():
			"M":
				p.m(ox + t[i].to_float(), oy + t[i + 1].to_float())
				i += 2
				cmd = "l" if rel else "L"   # further pairs after a move are lines
			"L":
				p.l(ox + t[i].to_float(), oy + t[i + 1].to_float())
				i += 2
			"H":
				p.l((p._px if rel else 0.0) + t[i].to_float(), p._py)
				i += 1
			"V":
				p.l(p._px, (p._py if rel else 0.0) + t[i].to_float())
				i += 1
			"C":
				p.c(ox + t[i].to_float(), oy + t[i + 1].to_float(), ox + t[i + 2].to_float(), oy + t[i + 3].to_float(),
						ox + t[i + 4].to_float(), oy + t[i + 5].to_float())
				i += 6
			"Q":
				p.q(ox + t[i].to_float(), oy + t[i + 1].to_float(), ox + t[i + 2].to_float(), oy + t[i + 3].to_float())
				i += 4
			"A":
				p.a(t[i].to_float(), t[i + 1].to_float(), t[i + 2].to_float(), t[i + 3].to_float() != 0.0,
						t[i + 4].to_float() != 0.0, ox + t[i + 5].to_float(), oy + t[i + 6].to_float())
				i += 7
			_:
				i += 1
	_cache[d] = p
	return p
