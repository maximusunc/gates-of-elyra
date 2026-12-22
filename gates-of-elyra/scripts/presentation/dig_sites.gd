class_name DigSites
extends Node2D
## What is on the sand at EBBMERE's buried spots, drawn flat on the flats (a child of WorldArt, above the
## water layer): the little ring of bubbles that tells you something is under there (and, when your companion's
## shape can dig it, a soft pulse in the form's colour, the same cue the Vale's diggable mounds use); the hole
## once it has been dug and what came out of it; a crab running for the sea; and the spray of sand while a dig
## is under way. Pure presentation. The TideDirector owns every decision and hands this node what to show
## each frame (`signs`, `holes`) and the one-off effects (`spray`, `crab`, `flash`).

const CELL := Vector2(24, 18)     # (digging@3x.png: hole, shell, sea-glass, sand-dollar, two of a crab, a dimple, thrown sand)
const FINDS := { "shell": 1, "glass": 2, "dollar": 3 }

var _tex: Texture2D
var signs: Array = []      # { pos: Vector2, color: Color, pulse: bool }
var holes: Array = []      # { pos, kind: "shell"|"crab"|"glass"|"dollar", name, age }
var _crabs: Array = []     # { pos, dir, age }
var _sprays: Array = []    # { pos, vel, age }
var _flashes: Array = []   # { pos, age }
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_tex = load("res://assets/sprites/wash/digging@3x.png")


func _cell(i: int, at: Vector2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(_tex, Rect2(at - CELL * 0.5, CELL), Rect2(Vector2(i * CELL.x, 0) * 3.0, CELL * 3.0), tint)


func _process(delta: float) -> void:
	_time += delta
	var any := not signs.is_empty() or not holes.is_empty() or not _crabs.is_empty() or not _sprays.is_empty() or not _flashes.is_empty()
	for c in _crabs:
		c["age"] = float(c["age"]) + delta
		c["pos"] = (c["pos"] as Vector2) + (c["dir"] as Vector2) * 46.0 * delta
	_crabs = _crabs.filter(func(c: Dictionary) -> bool: return float(c["age"]) < 3.2)
	for s in _sprays:
		s["age"] = float(s["age"]) + delta
		s["vel"] = (s["vel"] as Vector2) + Vector2(0.0, 120.0) * delta
		s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
	_sprays = _sprays.filter(func(s: Dictionary) -> bool: return float(s["age"]) < 0.7)
	for f in _flashes:
		f["age"] = float(f["age"]) + delta
	_flashes = _flashes.filter(func(f: Dictionary) -> bool: return float(f["age"]) < 0.8)
	if any:
		queue_redraw()


func add_crab(pos: Vector2, dir: Vector2) -> void:
	_crabs.append({ "pos": pos, "dir": dir.normalized() if dir.length() > 0.01 else Vector2.UP, "age": 0.0 })


func add_spray(pos: Vector2, n: int = 3) -> void:
	for _i in n:
		_sprays.append({ "pos": pos + Vector2(randf_range(-4.0, 4.0), -2.0), "vel": Vector2(randf_range(-34.0, 34.0), randf_range(-70.0, -34.0)), "age": 0.0 })


## A brief ring where a tap landed on a spot that cannot be dug in this shape.
func flash(pos: Vector2) -> void:
	_flashes.append({ "pos": pos, "age": 0.0 })


func _draw() -> void:
	for h in holes:
		_draw_hole(h)
	for s in signs:
		_draw_sign(s)
	for c in _crabs:
		_draw_crab(c)
	for p in _sprays:
		var a := 1.0 - float(p["age"]) / 0.7
		_cell(7, p["pos"], Color(1, 1, 1, a))
	for f in _flashes:
		var t := float(f["age"]) / 0.8
		draw_set_transform(f["pos"], 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 8.0 + t * 12.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.7 * (1.0 - t)), 1.2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sign(s: Dictionary) -> void:
	var p: Vector2 = s["pos"]
	var col: Color = s["color"]
	# a dark dimple with a ring of small bubbles that rise and pop, each on its own beat
	_cell(6, p)
	for i in 5:
		var ph := fposmod(_time * 0.9 + float(i) * 0.37 + p.x * 0.013, 1.0)
		var ang := float(i) / 5.0 * TAU + p.y * 0.02
		var q := p + Vector2(cos(ang) * 5.0, sin(ang) * 2.5 - ph * 7.0)
		var r := 1.3 + 0.9 * (1.0 - ph)
		draw_circle(q, r, Color(1.0, 1.0, 0.98, 0.85 * (1.0 - ph * ph)), true, -1.0, true)
		draw_arc(q, r, 0.4, 4.4, 10, Color(0.42, 0.52, 0.74, 0.8 * (1.0 - ph * ph)), 0.5, true)
	if bool(s.get("pulse", false)):
		var k := 0.5 + 0.5 * sin(_time * 3.0 + p.x * 0.05)
		draw_set_transform(p, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 10.0 + k * 3.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.5 + 0.3 * k), 1.4, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hole(h: Dictionary) -> void:
	var p: Vector2 = h["pos"]
	_cell(0, p)
	var kind := String(h.get("kind", "shell"))
	if FINDS.has(kind):
		_cell(FINDS[kind], p + Vector2(15, 5))


func _draw_crab(c: Dictionary) -> void:
	_cell(4 + int(float(c["age"]) * 9.0) % 2, c["pos"])
