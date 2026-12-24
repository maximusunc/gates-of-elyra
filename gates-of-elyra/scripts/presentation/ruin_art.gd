class_name RuinArt
extends RefCounted
## The Ruin's wards and its story in stone, drawn from one baked sheet (tools/pixelart/ruin_halls.py's pieces_atlas,
## `ru_pieces.png` + `data/ru_pieces.json`), for WorldArt's flat pass. The world is buried halls seen from above at
## a slant (the stone ground, ru_stone.gdshader): a wall's top is drawn WALL_H above where it stands, and its south
## face hangs below that. So a ward door in a wall is drawn the same way: CLOSED, its carved top sits WALL_H up,
## level with the wall tops either side (it reads as a block filling the way); OPEN, it has sunk flush into the
## passage's floor. A thing on a wall (a relief, a torch, a choked arch) hangs on the north wall's face, its prop
## point just south of the floor line. Flames, glows and the carried mote stay procedural: they move.
##
## Only the look lives here; every state (open, lit, held) is the interactable's own, set by RuinController.

const WALL_H := 48.0
## A wall-hung thing's prop point is this far south of its wall's floor line (tools/gen_ruin_world.py's on_wall).
const ON_WALL := 12.0

var _tex: Texture2D = null
var _dense := 1.0               # the sheet's texels a game px (HiArt); the index is in game px
var _frames: Dictionary = {}    # name -> Rect2 in the sheet
var _reliefs: Dictionary = {}   # prop id -> relief kind
const _TYPES := { "slab": true, "nook": true, "plate": true, "wedge": true, "mural": true, "carving": true,
	"torch": true, "ember": true, "brazier": true, "warden_lantern": true, "pool": true }


static func load_for(style: ArtStyle) -> RuinArt:
	var cfg := style.entity("ruin_art")
	if cfg.is_empty():
		return null
	var path := String(cfg.get("pieces", ""))
	var index_path := String(cfg.get("index", ""))
	if not ResourceLoader.exists(path) or not FileAccess.file_exists(index_path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(index_path))
	if not (parsed is Dictionary):
		return null
	var art := RuinArt.new()
	art._tex = load(path)
	art._dense = 1.0 / HiArt.scale_of(path)
	for name in parsed.get("frames", {}):
		var r: Array = parsed["frames"][name]
		art._frames[name] = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	art._reliefs = parsed.get("reliefs", {})
	return art


## Whether this type is the Ruin's to draw (WorldArt then draws no generic contact shadow under it).
func handles(type: String) -> bool:
	return _TYPES.has(type)


## Draw one interactable; false if it isn't one of ours (WorldArt falls back to its own drawing).
func draw(ca: CanvasItem, it: Dictionary, time: float) -> bool:
	var t := String(it["type"])
	if not _TYPES.has(t) or bool(it.get("upright", false)):
		return false
	var p: Vector2 = it["pos"]
	var on := bool(it.get("opened", false))
	var rect: Rect2 = it.get("crect", Rect2())
	match t:
		"slab":
			if rect.size == Vector2.ZERO:
				return false
			var look := String(it.get("look", "threshold"))
			if on:
				_frame(ca, "door_%s_open" % look, rect.position)
			else:
				_frame(ca, "door_%s" % look, rect.position - Vector2(0, WALL_H))
		"nook":
			if rect.size == Vector2.ZERO:
				# a gap that only looks like a way: a choked arch in a wall's face
				_frame_foot(ca, "nook_face", p + Vector2(0, -4))
			elif on:
				_frame(ca, "nook_open", rect.position)
			else:
				_frame(ca, "nook", rect.position - Vector2(0, WALL_H))
		"plate":
			if on:
				var breathe := 0.8 + 0.2 * sin(time * 2.4)
				for k in 3:
					ca.draw_circle(p, (26.0 - float(k) * 7.0) * breathe, Color(1.0, 0.86, 0.5, 0.09))
			_frame_centre(ca, "plate_held" if on else "plate", p)
		"wedge":
			_frame_foot(ca, "wedge", p + Vector2(0, 4))
		"pool":
			_frame_centre(ca, "pool", p)
			for k in 2:   # slow rings, as if something dripped from the roof
				var f := fposmod(time * 0.12 + float(k) * 0.5 + p.x * 0.01, 1.0)
				ca.draw_arc(p + Vector2(18, -10), 6.0 + 40.0 * f, 0.0, TAU, 32, Color(0.75, 0.85, 0.82, 0.16 * (1.0 - f)), 1.0)
		"mural", "carving":
			var kind := String(_reliefs.get(String(it.get("id", "")), "pair_walk"))
			# a mural waits in the dark until the Cistern's fire reveals it; a carving is always to be seen
			var shade := Color(1, 1, 1) if (t == "carving" or on) else Color(0.42, 0.42, 0.46)
			_frame_foot(ca, "relief_" + kind, p + Vector2(0, -ON_WALL - 6), shade)
			if t == "carving" or on:
				var glint := Color(0.95, 0.9, 0.72, 0.08 + 0.05 * sin(time * 1.3 + p.x))
				var r := _frames.get("relief_" + kind, Rect2()) as Rect2
				ca.draw_rect(Rect2(p + Vector2(-r.size.x * 0.5, -ON_WALL - 6 - r.size.y), Vector2(r.size.x, 2)), glint)
		"torch":
			var foot := p + Vector2(0, -ON_WALL - 6)
			var head := foot + Vector2(0, -22)
			if not bool(it.get("cold", false)):
				var flick := 0.72 + 0.18 * sin(time * 11.0 + p.x) + 0.10 * sin(time * 23.0 + p.y)
				for k in (3 if _dense == 1.0 else 0):   # (engraved, the light is the dark's lines wiped away: MistVeil)
					ca.draw_circle(head, (46.0 - float(k) * 13.0) * flick, Color(1.0, 0.7, 0.4, 0.07))
			_frame_foot(ca, "torch", foot)
			if not bool(it.get("cold", false)):
				_flame(ca, head + Vector2(0, -1), time, p.x, 1.0)
		"ember":
			_frame_foot(ca, "ember_lit" if on else "ember", p + Vector2(0, 6))
			var bp := p + Vector2(0, -2)
			if on:
				var breathe := 0.78 + 0.22 * sin(time * 3.0)
				for k in 3:
					ca.draw_circle(bp, (16.0 - float(k) * 5.0) * breathe, Color(1.0, 0.6, 0.3, 0.1))
				# the mote over it, and its light, are RuinController's EmberGlow (bright through the chamber's dark)
			else:
				ca.draw_circle(bp + Vector2(-1, 0), 1.6, Color(0.6, 0.22, 0.14, 0.6 + 0.2 * sin(time * 1.5)))
		"brazier":
			var foot := p + Vector2(0, 8)
			_frame_foot(ca, "brazier_lit" if on else "brazier", foot)
			if on:
				var fp := foot + Vector2(0, -22)
				var breathe := 0.8 + 0.2 * sin(time * 2.0)
				for k in 3:
					ca.draw_circle(fp + Vector2(0, -6), (44.0 - float(k) * 12.0) * breathe, Color(1.0, 0.78, 0.4, 0.07))
				_flame(ca, fp + Vector2(-5, 0), time, 0.0, 1.2)
				_flame(ca, fp + Vector2(4, 0), time, 2.0, 1.5)
				_flame(ca, fp + Vector2(0, 1), time, 4.0, 1.0)
		"warden_lantern":
			var foot := p + Vector2(0, 8)
			_frame_foot(ca, "lantern_lit" if on else "lantern", foot)
			if on:
				var g := foot + Vector2(-6, -33)
				var breathe := 0.85 + 0.15 * sin(time * 2.6)
				for k in 3:
					ca.draw_circle(g, (30.0 - float(k) * 9.0) * breathe, Color(1.0, 0.82, 0.48, 0.08))
		_:
			return false
	return true


func _frame(ca: CanvasItem, name: String, top_left: Vector2, mod := Color(1, 1, 1)) -> void:
	var r: Rect2 = _frames.get(name, Rect2())
	if r.size != Vector2.ZERO:
		ca.draw_texture_rect_region(_tex, Rect2(top_left.round(), r.size), Rect2(r.position * _dense, r.size * _dense), mod)


## A sprite whose feet are 4 px above its bottom edge, stood with its feet at `foot`.
func _frame_foot(ca: CanvasItem, name: String, foot: Vector2, mod := Color(1, 1, 1)) -> void:
	var r: Rect2 = _frames.get(name, Rect2())
	if r.size != Vector2.ZERO:
		_frame(ca, name, foot - Vector2(r.size.x * 0.5, r.size.y - 4), mod)


func _frame_centre(ca: CanvasItem, name: String, centre: Vector2) -> void:
	var r: Rect2 = _frames.get(name, Rect2())
	if r.size != Vector2.ZERO:
		_frame(ca, name, centre - r.size * 0.5)


## A small flame: two tongues and a white heart, flickering from out-of-phase sines.
func _flame(ca: CanvasItem, base: Vector2, time: float, seed: float, size: float) -> void:
	var flick := 0.8 + 0.12 * sin(time * 11.0 + seed * 3.1) + 0.08 * sin(time * 23.0 + seed)
	var f := sin(time * 9.0 + seed) * 1.4 * size
	var h := (12.0 + 3.0 * flick) * size
	if _dense > 1.0:
		_etched_flame(ca, base, f, h, size)
		return
	ca.draw_colored_polygon(PackedVector2Array([base + Vector2(-4, 0) * size, base + Vector2(4, 0) * size, base + Vector2(f, -h)]), Color(1.0, 0.6, 0.24))
	ca.draw_colored_polygon(PackedVector2Array([base + Vector2(-2, 0) * size, base + Vector2(2, 0) * size, base + Vector2(f * 0.5, -h * 0.62)]), Color(1.0, 0.86, 0.5))
	ca.draw_circle(base + Vector2(0, -1), 1.8 * size, Color(1, 0.96, 0.82))


## The same flame, engraved: a leaf of bare yellow paper in a contour, a second inside it, and short rays cut round it.
func _etched_flame(ca: CanvasItem, base: Vector2, lean: float, h: float, size: float) -> void:
	const INK := Color(0.13, 0.09, 0.075)
	for i in 9:
		var a := -PI * 0.5 + (float(i) - 4.0) * 0.42
		var d := Vector2(cos(a), sin(a))
		var from := base + Vector2(0, -h * 0.45) + d * (h * 0.78 + (1.5 if i % 2 == 1 else 0.0))
		ca.draw_line(from, from + d * (4.6 if i % 2 == 0 else 2.6) * size, Color(INK, 0.7), 0.45, true)
	for k in 2:
		var s := size * (1.0 if k == 0 else 0.5)
		var hh := h * (1.0 if k == 0 else 0.55)
		var pts := PackedVector2Array()
		for i in 17:   # up one side to the tip and down the other
			var t := float(i) / 16.0
			var up := 1.0 - absf(t * 2.0 - 1.0)
			var side := -1.0 if t < 0.5 else 1.0
			var wide := 4.4 * s * sin(PI * clampf(0.16 + 0.84 * up, 0.0, 1.0)) * (1.0 - 0.25 * up)
			pts.append(base + Vector2(side * wide + lean * up * up * (1.0 if k == 0 else 0.6), -hh * up))
		ca.draw_colored_polygon(pts, Color(0.98, 0.72, 0.30) if k == 0 else Color(1.0, 0.94, 0.70))
		pts.append(pts[0])
		ca.draw_polyline(pts, INK if k == 0 else Color(0.62, 0.30, 0.12), 0.7 if k == 0 else 0.4, true)
