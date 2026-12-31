class_name HousePieces
extends RefCounted
## The furniture you buy or make for YOUR HOUSE, drawn (Server.Furnish; the fixtures and the carpenter's plain set are
## drawn by HouseFurniture). The same hand: the game's oblique view (a top face, then the front
## below it), warm wood, one highlight along the top. Standing pieces have their feet at (0, 0) and are `w` wide;
## rugs are drawn flat into a rect; wall pieces and window dressing are drawn on the back wall (HouseBackWall),
## `wall_h` tall with its foot at y 0. Plain static drawing: no nodes, no state.

## Which kinds move (lamps flicker, wings flutter): the rest are baked once.
const LIVE := ["lamp_brass", "lamp_paper", "lamp_gem", "lamp_shell", "glass_garden"]

const INK := Color(0.20, 0.14, 0.10)
const OAK := Color(0.68, 0.48, 0.26)
const WALNUT := Color(0.42, 0.26, 0.17)
const BRASS := Color(0.86, 0.68, 0.30)
const LEAF := Color(0.32, 0.56, 0.30)
const CREAM := Color(0.96, 0.92, 0.82)


static func draw(ci: CanvasItem, kind: String, w: float, face: String, t: float, wings: Array = []) -> void:
	match kind:
		"bed_oak": _bed_oak(ci, w)
		"bed_painted": _bed_painted(ci, w)
		"bed_canopy": _bed_canopy(ci, w)
		"bed_feather": _bed_feather(ci, w)
		"couch_moss": _couch_moss(ci, w)
		"armchairs_wing": _wing_chair(ci, w, face)
		"table_round": _table_round(ci, w)
		"chairs_painted": _chair_painted(ci, face)
		"coffee_table_tile": _coffee_tile(ci, w)
		"bookshelf_tall": _bookshelf_tall(ci, w)
		"wardrobe_carved": _wardrobe_carved(ci, w)
		"nightstands_drum": _drum(ci, w)
		"vase_tall": _vase_tall(ci)
		"vase_painted": _vase_painted(ci)
		"pot_tree": _pot_tree(ci)
		"mended_pot": _mended_pot(ci)
		"tea_set": _tea_set(ci)
		"lamp_brass": _lamp_brass(ci, t)
		"lamp_paper": _lamp_paper(ci, t)
		"lamp_gem": _lamp_gem(ci, t)
		"lamp_shell": _lamp_bottles(ci, t)
		"planter_tulips": _tulips(ci, w)
		"planter_sunflowers": _sunflowers(ci, w)
		"herb_barrel": _herb_barrel(ci)
		"birdbath": _birdbath(ci)
		"glass_garden": _glass_garden(ci, w, t, wings)


# ── little helpers ────────────────────────────────────────────────────────────────────────────────────────

static func _r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(x, y, w, h), c)


static func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


static func _poly(ci: CanvasItem, pts: Array, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), col)


static func _shadow(ci: CanvasItem, width: float, alpha := 0.18) -> void:
	_oval(ci, Vector2(0, 1), width * 0.56, width * 0.19, Color(0, 0, 0, alpha))


## A flower head: petals round a middle.
static func _bloom(ci: CanvasItem, p: Vector2, petal: Color, r := 2.2, heart := Color(1.0, 0.86, 0.36)) -> void:
	for d in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		ci.draw_circle(p + d * r * 0.7, r * 0.65, petal)
	ci.draw_circle(p, r * 0.5, heart)


## Warm light pooled round a lamp's foot and round its shade.
static func _glow(ci: CanvasItem, at: Vector2, c: Color, pulse: float, radius := 36.0) -> void:
	SoftGlow.draw(ci, Vector2(0, -2), radius, Color(c.r, c.g, c.b, 0.26 * pulse), 0.5)
	SoftGlow.draw(ci, at, 18.0, Color(c.r, c.g, c.b, 0.55 * pulse), 0.8)


# ── beds: headboard against the back wall, the quilt toward you ───────────────────────────────────────────

const BED_LEN := 76.0


static func _bed_body(ci: CanvasItem, w: float, quilt: Color, sheet: Color) -> void:
	var hw := w * 0.5
	_r(ci, -hw + 2, -2, w, 4, Color(0, 0, 0, 0.16))
	_r(ci, -hw, -BED_LEN, w, BED_LEN - 6, Color(0.96, 0.94, 0.90))
	_r(ci, -hw, -BED_LEN + 22, w, BED_LEN - 28, quilt)
	_r(ci, -hw, -BED_LEN + 22, w, 3, sheet)
	_r(ci, -hw, -BED_LEN + 25, w, 1, quilt.darkened(0.3))
	_r(ci, -hw, -BED_LEN + 22, 2, BED_LEN - 28, quilt.lightened(0.18))
	_r(ci, hw - 3, -BED_LEN + 22, 3, BED_LEN - 28, quilt.darkened(0.22))
	for side in [-hw + 5.0, 3.0]:
		_r(ci, side, -BED_LEN + 5, hw - 8, 12, Color(1, 1, 1))
		_r(ci, side, -BED_LEN + 15, hw - 8, 2, Color(0.82, 0.82, 0.86))


static func _bed_oak(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	var top := -BED_LEN - 20.0
	# the headboard: a panelled board between two carved posts
	_r(ci, -hw, top + 4, w, 22, OAK.darkened(0.12))
	_r(ci, -hw + 6, top + 7, w - 12, 14, OAK)
	_r(ci, -hw + 6, top + 7, w - 12, 1, OAK.lightened(0.3))
	for k in 3:   # carved diamonds
		var c := Vector2(-hw + 17 + k * (w - 34) * 0.5, top + 14)
		_poly(ci, [c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)], OAK.darkened(0.25))
		_poly(ci, [c + Vector2(0, -2.5), c + Vector2(2.5, 0), c + Vector2(0, 2.5), c + Vector2(-2.5, 0)], OAK.lightened(0.22))
	_bed_body(ci, w, Color(0.38, 0.55, 0.30), CREAM)
	# a quilt of green squares
	var greens := [Color(0.50, 0.68, 0.36), Color(0.30, 0.46, 0.26), Color(0.62, 0.72, 0.44), Color(0.40, 0.58, 0.34)]
	var row := 0
	var y := -BED_LEN + 27.0
	while y < -10.0:
		for k in 6:
			var x := -hw + 2.0 + k * 10.0
			_r(ci, x, y, 9, minf(9.0, -8.0 - y), greens[(k * 3 + row * 2 + k / 2) % 4])
			_r(ci, x, y, 9, 1, Color(1, 1, 1, 0.22))
		y += 10.0
		row += 1
	# the footboard, and four posts with round knobs
	_r(ci, -hw, -9, w, 9, OAK)
	_r(ci, -hw, -9, w, 2, OAK.lightened(0.3))
	_r(ci, -hw + 8, -6, w - 16, 3, OAK.darkened(0.18))
	for p in [[-hw - 2.0, top, 30.0], [hw - 4.0, top, 30.0], [-hw - 2.0, -16.0, 16.0], [hw - 4.0, -16.0, 16.0]]:
		_r(ci, p[0], p[1], 6, p[2], OAK.darkened(0.08))
		_r(ci, p[0], p[1], 2, p[2], OAK.lightened(0.22))
		_r(ci, p[0] - 1, p[1] + 3, 8, 2, OAK.darkened(0.3))
		ci.draw_circle(Vector2(p[0] + 3, p[1] - 2), 4.0, OAK)
		ci.draw_circle(Vector2(p[0] + 2, p[1] - 3), 1.5, OAK.lightened(0.45))


static func _bed_painted(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	var teal := Color(0.26, 0.62, 0.62)
	var top := -BED_LEN - 16.0
	# an arched headboard
	var arch: Array = [Vector2(-hw - 1, top + 22)]
	for i in 13:
		var k := float(i) / 12.0
		arch.append(Vector2(lerpf(-hw - 1, hw + 1, k), top + 2 - sin(k * PI) * 13.0))
	arch.append(Vector2(hw + 1, top + 22))
	_poly(ci, arch, teal)
	for i in range(1, 13):
		ci.draw_line(arch[i], arch[i + 1], teal.lightened(0.45), 2.0)
	# three birds along the rail, and a flowering sprig between them
	ci.draw_line(Vector2(-hw + 6, top + 9), Vector2(hw - 6, top + 9), Color(0.94, 0.90, 0.72), 1.0)
	for b in [[-18.0, 1.0], [0.0, -1.0], [18.0, -1.0]]:
		var p := Vector2(b[0], top + 5.0 - (4.0 if b[0] == 0.0 else 0.0))
		var s: float = b[1]
		_oval(ci, p, 5, 3.2, Color(0.98, 0.96, 0.90))
		ci.draw_circle(p + Vector2(4 * s, -2.5), 2.6, Color(0.98, 0.96, 0.90))
		_oval(ci, p + Vector2(1 * s, 1), 2.8, 2.0, Color(0.93, 0.55, 0.30))
		_poly(ci, [p + Vector2(-4 * s, -1), p + Vector2(-10 * s, -4), p + Vector2(-8 * s, 1)], Color(0.30, 0.36, 0.60))
		_poly(ci, [p + Vector2(6 * s, -3), p + Vector2(9 * s, -2), p + Vector2(6 * s, -1)], Color(0.95, 0.74, 0.30))
		ci.draw_circle(p + Vector2(5 * s, -3), 0.7, INK)
	for x in [-9.0, 9.0]:
		_bloom(ci, Vector2(x, top + 11), Color(0.95, 0.52, 0.55), 2.0)
	_bed_body(ci, w, Color(0.95, 0.91, 0.80), Color(0.26, 0.62, 0.62))
	var row := 0
	var y := -BED_LEN + 30.0
	while y < -12.0:
		var x := -hw + (7.0 if row % 2 == 0 else 13.0)
		while x < hw - 5.0:
			_bloom(ci, Vector2(x, y), Color(0.86, 0.36, 0.34) if (row + int(x)) % 2 == 0 else Color(0.28, 0.52, 0.66), 2.0)
			x += 13.0
		y += 9.0
		row += 1
	_r(ci, -hw, -11, w, 3, Color(0.86, 0.36, 0.34))
	_r(ci, -hw, -8, w, 8, teal)
	_r(ci, -hw, -8, w, 2, teal.lightened(0.35))
	for x in [-14.0, 0.0, 14.0]:
		_bloom(ci, Vector2(x, -3), CREAM, 1.8)
	for x in [-hw - 2.0, hw - 2.0]:
		_r(ci, x, -13, 4, 13, teal.darkened(0.2))
		ci.draw_circle(Vector2(x + 2, -14), 2.5, Color(0.93, 0.55, 0.30))


## All pillow, like the wood its feathers come from: a low padded headboard, a mattress that bulges over its frame, a duvet blown up
## into diamonds, and two enormous pillows.
static func _bed_feather(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	var lilac := Color(0.64, 0.56, 0.86)
	var cord := Color(0.93, 0.90, 1.0)
	var top := -BED_LEN - 14.0
	_oval(ci, Vector2(0, -2), hw + 6, 6, Color(0, 0, 0, 0.16))
	# the headboard: five fat tubes side by side, each corded
	for k in 5:
		var x := lerpf(-hw + 6, hw - 6, k / 4.0)
		var up := 5.0 * (1.0 - absf(k - 2.0) / 2.0)
		_oval(ci, Vector2(x, top + 13 - up * 0.5), 8.6, 15 + up * 0.5, cord)
		_oval(ci, Vector2(x, top + 13 - up * 0.5), 7.6, 14 + up * 0.5, lilac.darkened(0.16))
		_oval(ci, Vector2(x - 1.5, top + 9 - up), 4.6, 8, lilac)
		_oval(ci, Vector2(x - 2.5, top + 5 - up), 2.0, 3.2, lilac.lightened(0.35))
	# the frame, what there is of it, and the mattress over it
	_r(ci, -hw, -12, w, 12, Color(0.45, 0.33, 0.31))
	_r(ci, -hw, -3, w, 3, Color(0.36, 0.26, 0.25))
	_padded(ci, Rect2(-hw - 3, -BED_LEN + 2, w + 6, BED_LEN - 8), 8, Color(0.86, 0.82, 0.90))
	_padded(ci, Rect2(-hw - 2, -BED_LEN + 2, w + 4, BED_LEN - 11), 8, Color(0.98, 0.96, 0.94))
	# the duvet, hanging over the sides and the end
	_padded(ci, Rect2(-hw - 5, -BED_LEN + 21, w + 10, BED_LEN - 25), 9, cord)
	_padded(ci, Rect2(-hw - 4, -BED_LEN + 22, w + 8, BED_LEN - 27), 8, lilac.darkened(0.22))
	var row := 0
	var y := -BED_LEN + 29.0
	while y < -8.0:
		var n := 4 if row % 2 == 0 else 3
		for k in n:
			var c := Vector2((k - (n - 1) * 0.5) * 16.5, y)
			_poly(ci, [c + Vector2(0, -8.2), c + Vector2(8, 0), c + Vector2(0, 8.2 if y < -14.0 else 5.0), c + Vector2(-8, 0)], lilac.darkened(0.06))
			_oval(ci, c + Vector2(-0.5, -0.7), 5.2, 4.8, lilac.lightened(0.08))
			_oval(ci, c + Vector2(-1.6, -2.2), 2.6, 2.0, lilac.lightened(0.34))
		if row % 2 == 1:
			for k in 4:
				_oval(ci, Vector2((k - 1.5) * 16.5, y), 1.4, 1.2, cord)
		y += 8.2
		row += 1
	_padded(ci, Rect2(-hw - 5, -BED_LEN + 20, w + 10, 7), 3, Color(0.97, 0.94, 1.0))      # its turned-down edge
	# two pillows, each as fat as a loaf
	for side: float in [-1.0, 1.0]:
		var at := Vector2(side * hw * 0.48, -BED_LEN + 11)
		_oval(ci, at + Vector2(0, 2), hw * 0.50, 10, Color(0.78, 0.74, 0.86))
		_oval(ci, at, hw * 0.50, 9.5, Color(1.0, 0.98, 0.95))
		_oval(ci, at + Vector2(0, 1.5), hw * 0.30, 4.0, Color(0.92, 0.89, 0.93))
		_oval(ci, at + Vector2(-hw * 0.12, -4), hw * 0.24, 2.4, Color(1, 1, 1))
	# a feather or two that got away
	for f in [[Vector2(hw + 3, -5), 0.5], [Vector2(-6, -BED_LEN + 22), -0.7]]:
		ci.draw_set_transform(f[0], f[1])
		_oval(ci, Vector2.ZERO, 4.0, 1.5, Color(1, 1, 1))
		_r(ci, -5, -0.3, 9, 0.6, Color(0.76, 0.72, 0.84))
		ci.draw_set_transform(Vector2.ZERO)


## A rect with its corners rounded off by `r`.
static func _padded(ci: CanvasItem, b: Rect2, r: float, col: Color) -> void:
	var pts: Array = []
	for q in 4:
		var c := Vector2(b.end.x - r if q in [0, 3] else b.position.x + r, b.end.y - r if q < 2 else b.position.y + r)
		for i in 6:
			pts.append(c + Vector2.from_angle((q + i / 5.0) * PI * 0.5) * r)
	_poly(ci, pts, col)


static func _bed_canopy(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	var plum := Color(0.52, 0.24, 0.46)
	var gold := Color(0.92, 0.74, 0.34)
	var roof := -BED_LEN - 30.0
	# the back of it: a dark headboard, and a plum cloth hung behind
	_r(ci, -hw + 2, roof + 8, w - 4, BED_LEN * 0.5, plum.darkened(0.3))
	for k in 6:
		_r(ci, -hw + 8 + k * 10, roof + 8, 3, BED_LEN * 0.5, plum.darkened(0.42))
	_r(ci, -hw, -BED_LEN - 14, w, 18, WALNUT)
	_r(ci, -hw, -BED_LEN - 14, w, 2, gold)
	_bed_body(ci, w, plum, CREAM)
	for k in 3:   # gold stitched diamonds down the quilt
		for j in 3:
			var c := Vector2(-20 + j * 20, -BED_LEN + 33 + k * 13)
			_poly(ci, [c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)], plum.lightened(0.18))
			ci.draw_circle(c, 1.2, gold)
	_r(ci, -hw, -13, w, 2, gold)
	_r(ci, -hw, -9, w, 9, WALNUT)
	_r(ci, -hw, -9, w, 2, WALNUT.lightened(0.25))
	# the drapes, drawn back and tied
	for s in [-1.0, 1.0]:
		var x: float = s * (hw + 1)
		_poly(ci, [Vector2(x, roof + 10), Vector2(x - s * 13, roof + 10), Vector2(x - s * 3, -BED_LEN - 4), Vector2(x - s * 9, -BED_LEN + 20), Vector2(x, -BED_LEN + 20)], plum)
		ci.draw_line(Vector2(x - s * 8, roof + 10), Vector2(x - s * 2, -BED_LEN - 4), plum.lightened(0.2), 1.0)
		_r(ci, x - 3.0, -BED_LEN - 6, 6, 3, gold)
	# four posts, the front pair short of the roof so you can see who sleeps
	for p in [[-hw - 2.0, roof + 6, BED_LEN + 40], [hw - 2.0, roof + 6, BED_LEN + 40], [-hw - 3.0, -38.0, 38.0], [hw - 2.0, -38.0, 38.0]]:
		_r(ci, p[0], p[1], 5, p[2], WALNUT)
		_r(ci, p[0], p[1], 1, p[2], WALNUT.lightened(0.3))
		ci.draw_circle(Vector2(p[0] + 2.5, p[1] - 2), 3.0, gold)
	# the canopy's own roof
	_r(ci, -hw - 6, roof - 6, w + 12, 12, plum)
	_r(ci, -hw - 6, roof - 6, w + 12, 3, plum.lightened(0.25))
	_r(ci, -hw - 6, roof + 4, w + 12, 2, gold)
	var x := -hw - 6.0
	while x < hw + 4.0:
		_oval(ci, Vector2(x + 5, roof + 7), 5, 4, plum.darkened(0.08))
		ci.draw_circle(Vector2(x + 5, roof + 11), 1.2, gold)
		x += 10.0


# ── sitting ──────────────────────────────────────────────────────────────────────────────────────────────

static func _couch_moss(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	var moss := Color(0.40, 0.55, 0.24)
	_shadow(ci, w + 6, 0.22)
	for k in 4:   # plump cushions, peeking over the back
		_oval(ci, Vector2(-hw + 12 + k * (w - 24) / 3.0, -23), 10, 8, moss.lightened(0.2))
		_oval(ci, Vector2(-hw + 11 + k * (w - 24) / 3.0, -25), 6, 4, moss.lightened(0.32))
	_r(ci, -hw + 4, -22, w - 8, 20, moss)
	for k in 5:   # its round, soft top
		_oval(ci, Vector2(-hw + 8 + k * (w - 16) / 4.0, -21), 8, 4, moss.lightened(0.06))
	_r(ci, -hw + 6, -5, w - 12, 4, moss.darkened(0.25))
	for k in 34:   # mossy tufts
		var p := Vector2(-hw + 7 + fposmod(k * 17.0, w - 14), -18 + fposmod(k * 7.0, 13.0))
		_r(ci, p.x, p.y, 2, 1, moss.lightened(0.3) if k % 3 == 0 else moss.darkened(0.2))
	for s in [-1.0, 1.0]:   # fat rolled arms
		var x: float = s * (hw - 2)
		_r(ci, x - 6, -18, 12, 17, moss.darkened(0.1))
		_oval(ci, Vector2(x, -18), 8, 6, moss.lightened(0.08))
		_oval(ci, Vector2(x - 1, -20), 4, 2.5, moss.lightened(0.28))
		ci.draw_circle(Vector2(x, -9), 3.5, moss.darkened(0.2))
	# a small knitted cushion and a daisy that got in
	_oval(ci, Vector2(-12, -22), 7, 6, CREAM)
	for k in 3:
		ci.draw_line(Vector2(-16 + k * 4, -26), Vector2(-16 + k * 4, -18), Color(0.85, 0.76, 0.56), 1.0)
	_bloom(ci, Vector2(16, -13), Color(1, 1, 1), 2.4)
	_bloom(ci, Vector2(21, -8), Color(1, 1, 1), 1.8)
	_r(ci, -hw + 2, -2, 4, 3, WALNUT)
	_r(ci, hw - 6, -2, 4, 3, WALNUT)


static func _wing_chair(ci: CanvasItem, w: float, face: String) -> void:
	var s := 1.0 if face == "e" else -1.0
	var ochre := Color(0.80, 0.49, 0.20)
	var hw := w * 0.5
	_shadow(ci, w + 4, 0.2)
	for x in [-hw + 1.0, hw - 4.0]:
		_r(ci, x, -5, 3, 5, WALNUT)
	_r(ci, -hw, -13, w, 9, ochre.darkened(0.16))
	_r(ci, -hw, -17, w, 6, ochre)
	var bx := -s * (hw - 3.0)   # the back stands on the far side from where it faces
	_r(ci, bx - 4, -34, 8, 28, ochre.darkened(0.05))
	_oval(ci, Vector2(bx, -34), 5, 5, ochre.darkened(0.05))
	# the wing, curving forward
	_poly(ci, [Vector2(bx, -39), Vector2(bx + s * 9, -36), Vector2(bx + s * 11, -29), Vector2(bx + s * 6, -22), Vector2(bx, -22)], ochre)
	ci.draw_line(Vector2(bx, -38), Vector2(bx + s * 9, -35), ochre.lightened(0.35), 1.5)
	ci.draw_line(Vector2(bx + s * 9, -35), Vector2(bx + s * 10, -28), ochre.lightened(0.2), 1.0)
	for p in [Vector2(0, -32), Vector2(0, -26), Vector2(3, -29)]:   # buttons
		ci.draw_circle(Vector2(bx + p.x * s, p.y), 1.0, ochre.darkened(0.4))
	_r(ci, -hw, -20, w, 4, ochre.lightened(0.14))   # the near arm, rolled
	ci.draw_circle(Vector2(s * (hw - 1), -18), 3.0, ochre.lightened(0.1))
	ci.draw_circle(Vector2(s * (hw - 1), -18), 1.2, BRASS)
	_r(ci, -4, -19, 8, 4, Color(0.30, 0.45, 0.55))


static func _chair_painted(ci: CanvasItem, face: String) -> void:
	var c: Color = { "s": Color(0.82, 0.30, 0.26), "n": Color(0.24, 0.48, 0.72), "e": Color(0.36, 0.60, 0.34), "w": Color(0.90, 0.68, 0.20) }.get(face, BRASS)
	_shadow(ci, 14.0, 0.16)
	_r(ci, -6, -8, 2, 8, c.darkened(0.25))
	_r(ci, 4, -8, 2, 8, c.darkened(0.25))
	_r(ci, -4, -4, 8, 1, c.darkened(0.25))
	var seat := func() -> void:
		_oval(ci, Vector2(0, -9), 7, 3.5, c.darkened(0.1))
		_oval(ci, Vector2(0, -10), 7, 3.0, c.lightened(0.18))
	var back := func(toward: bool) -> void:
		for x in [-6.0, 4.0]:
			_r(ci, x, -23, 2, 14, c)
		for x in [-3.0, 0.0, 2.0]:
			_r(ci, x, -21, 1, 11, c)
		_oval(ci, Vector2(0, -23), 7.5, 3.5, c)
		_r(ci, -5, -25, 10, 1, c.lightened(0.4))
		if toward:
			_bloom(ci, Vector2(0, -23), CREAM, 1.8)
	if face == "s":
		back.call(false)
		seat.call()
		_bloom(ci, Vector2(0, -23), CREAM, 1.8)
	elif face == "n":
		seat.call()
		back.call(true)
	else:
		var s := 1.0 if face == "e" else -1.0
		seat.call()
		_r(ci, -s * 6 - 1, -23, 3, 15, c)
		_r(ci, -s * 6 - 1, -23, 1, 15, c.lightened(0.3))
		ci.draw_circle(Vector2(-s * 6 + 0.5, -23), 2.5, c)
		_r(ci, -s * 4 - 2, -19, 4, 2, c.darkened(0.15))


# ── tables ───────────────────────────────────────────────────────────────────────────────────────────────

static func _table_round(ci: CanvasItem, w: float) -> void:
	var wood := Color(0.72, 0.47, 0.25)
	_shadow(ci, w - 8, 0.2)
	for s in [-1.0, 0.0, 1.0]:
		ci.draw_line(Vector2(0, -8), Vector2(s * 14, -1.0 + absf(s) * -1.0), wood.darkened(0.3), 3.0)
	_r(ci, -4, -15, 8, 11, wood.darkened(0.18))
	_r(ci, -4, -15, 2, 11, wood.lightened(0.12))
	_oval(ci, Vector2(0, -17), w * 0.5, 11, wood.darkened(0.25))
	_oval(ci, Vector2(0, -20), w * 0.5, 11, wood)
	_oval(ci, Vector2(0, -20), w * 0.5 - 3, 8.5, wood.lightened(0.12))
	ci.draw_arc(Vector2(-2, -20), 9.0, 0.3, 2.6, 8, wood.darkened(0.06), 1.0)
	# a bowl of oranges
	_oval(ci, Vector2(0, -20), 9, 4, Color(0.24, 0.46, 0.66))
	for p in [Vector2(-4, -23), Vector2(3, -23), Vector2(0, -26)]:
		ci.draw_circle(p, 3.2, Color(0.94, 0.58, 0.16))
		ci.draw_circle(p + Vector2(-1, -1), 1.0, Color(1.0, 0.82, 0.48))
	_r(ci, -9, -21, 18, 3, Color(0.34, 0.58, 0.78))
	_r(ci, -1, -30, 2, 2, LEAF)


static func _coffee_tile(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	_shadow(ci, w, 0.14)
	for x in [-hw + 1.0, hw - 4.0]:
		_r(ci, x, -7, 3, 7, WALNUT)
	_r(ci, -hw, -17, w, 12, WALNUT.darkened(0.05))
	_r(ci, -hw, -6, w, 2, WALNUT.lightened(0.15))
	var blues := [Color(0.20, 0.42, 0.66), Color(0.36, 0.62, 0.78)]
	var k := 0
	var x := -hw + 2.0
	while x < hw - 2.0:
		for row in 2:
			_r(ci, x, -16.0 + row * 5.0, minf(4.0, hw - 2.0 - x), 4, blues[(k + row) % 2])
		x += 5.0
		k += 1
	_poly(ci, [Vector2(0, -16), Vector2(2.5, -13), Vector2(8, -11), Vector2(2.5, -9.5), Vector2(0, -6.5), Vector2(-2.5, -9.5), Vector2(-8, -11), Vector2(-2.5, -13)], CREAM)
	ci.draw_circle(Vector2(0, -11), 1.6, Color(0.92, 0.70, 0.30))


# ── storage ──────────────────────────────────────────────────────────────────────────────────────────────

static func _bookshelf_tall(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5 + 1.0
	var tall := 68.0
	_shadow(ci, w, 0.16)
	_r(ci, -hw, -tall, hw * 2, tall, WALNUT)
	_r(ci, -hw + 2, -tall + 3, hw * 2 - 4, tall - 6, WALNUT.darkened(0.4))
	_r(ci, -hw - 2, -tall - 3, hw * 2 + 4, 4, WALNUT.lightened(0.2))
	var cols := [Color(0.72, 0.30, 0.28), Color(0.28, 0.46, 0.64), Color(0.90, 0.74, 0.34), Color(0.38, 0.58, 0.36), Color(0.60, 0.36, 0.58), Color(0.92, 0.88, 0.76)]
	for shelf in 5:
		var sy := -tall + 3.0 + float(shelf + 1) * 12.0
		_r(ci, -hw + 2, sy, hw * 2 - 4, 2, WALNUT.lightened(0.08))
		var bx := -hw + 3.0
		var k := shelf * 2
		while bx < hw - 4.0:
			var bw := 2.0 + float((k * 7) % 3)
			var bh := 8.0 + float((k * 5) % 3)
			if (k + shelf) % 9 == 4:   # one leaning
				ci.draw_line(Vector2(bx, sy), Vector2(bx + 4, sy - 8), cols[k % 6], 2.0)
				bw = 4.0
			else:
				_r(ci, bx, sy - bh, bw, bh, cols[k % 6])
				_r(ci, bx, sy - bh + 2, bw, 1, BRASS)
			bx += bw + 0.5
			k += 1
	# a trailing plant on top
	_r(ci, 3, -tall - 9, 8, 6, Color(0.74, 0.42, 0.30))
	for p in [Vector2(4, -11), Vector2(8, -12), Vector2(11, -9), Vector2(13, -5), Vector2(14, -1), Vector2(14, 3), Vector2(6, -10)]:
		ci.draw_circle(Vector2(p.x, -tall + p.y), 2.2, LEAF if int(p.x) % 2 == 0 else LEAF.lightened(0.2))


static func _wardrobe_carved(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	var tall := 58.0
	var wood := Color(0.54, 0.30, 0.20)
	_shadow(ci, w, 0.16)
	for x in [-hw, hw - 5.0]:
		_oval(ci, Vector2(x + 2.5, -2), 3.5, 2.5, wood.darkened(0.35))
	_r(ci, -hw, -tall, w, tall - 3, wood)
	_oval(ci, Vector2(0, -tall), hw, 9, wood)
	_oval(ci, Vector2(0, -tall - 1), hw - 4, 6, wood.lightened(0.14))
	ci.draw_circle(Vector2(0, -tall - 4), 3.0, Color(0.80, 0.24, 0.24))   # a pomegranate at the crown
	_poly(ci, [Vector2(-1.5, -tall - 7), Vector2(0, -tall - 5), Vector2(1.5, -tall - 7)], BRASS)
	for s in [-1.0, 1.0]:
		_poly(ci, [Vector2(s * 3, -tall - 3), Vector2(s * 11, -tall - 4), Vector2(s * 8, -tall)], LEAF)
	_r(ci, -hw, -tall, w, 2, wood.lightened(0.3))
	for s in [-1.0, 1.0]:   # two doors, a vine climbing each
		var x0: float = -hw + 2.0 if s < 0 else 1.0
		_r(ci, x0, -tall + 4, hw - 3, tall - 11, wood.lightened(0.1))
		_r(ci, x0, -tall + 4, hw - 3, 1, wood.lightened(0.35))
		_r(ci, x0 + 2, -tall + 6, hw - 7, tall - 15, wood.darkened(0.08))
		var cx: float = x0 + (hw - 3) * 0.5
		var prev := Vector2(cx, -9)
		for i in range(1, 9):
			var p := Vector2(cx + sin(i * 1.4) * 3.5 * s, -9.0 - i * 5.0)
			ci.draw_line(prev, p, Color(0.62, 0.62, 0.30), 1.0)
			_oval(ci, p + Vector2(3.0 if i % 2 == 0 else -3.0, 0), 2.6, 1.6, LEAF.lightened(0.08))
			prev = p
		for y in [-19.0, -38.0]:
			ci.draw_circle(Vector2(cx - s * 2.5, y), 2.8, Color(0.82, 0.26, 0.24))
			ci.draw_circle(Vector2(cx - s * 2.5 - 1, y - 1), 0.9, Color(1.0, 0.60, 0.50))
		ci.draw_arc(Vector2(s * 3.0, -28), 2.0, 0, TAU, 10, BRASS, 1.0)
	_r(ci, -hw - 1, -5, w + 2, 3, wood.darkened(0.3))


static func _drum(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	var red := Color(0.70, 0.30, 0.20)
	_shadow(ci, w, 0.16)
	_oval(ci, Vector2(0, -3), hw, 4, red.darkened(0.3))
	_r(ci, -hw, -14, w, 11, red)
	_r(ci, -hw, -14, 3, 11, red.lightened(0.22))
	_r(ci, hw - 3, -14, 3, 11, red.darkened(0.2))
	var x := -hw + 1.0
	while x < hw - 4.0:   # the lacing
		ci.draw_line(Vector2(x, -13), Vector2(x + 2.5, -4), Color(0.96, 0.82, 0.50), 1.0)
		ci.draw_line(Vector2(x + 2.5, -4), Vector2(x + 5, -13), Color(0.96, 0.82, 0.50), 1.0)
		x += 5.0
	_oval(ci, Vector2(0, -14), hw, 4.5, WALNUT)
	_oval(ci, Vector2(0, -15), hw - 1.5, 3.2, Color(0.93, 0.83, 0.62))
	_oval(ci, Vector2(0, -16), 3.5, 1.5, BRASS)
	_r(ci, -1.5, -23, 3, 7, CREAM)
	ci.draw_circle(Vector2(0, -25), 1.6, Color(1.0, 0.72, 0.30))
	ci.draw_circle(Vector2(0, -25), 0.8, Color(1.0, 0.94, 0.66))
	SoftGlow.draw(ci, Vector2(0, -24), 9.0, Color(1.0, 0.84, 0.48, 0.3), 0.6)


# ── pots, plants and pretty things ───────────────────────────────────────────────────────────────────────

static func _vase_tall(ci: CanvasItem) -> void:
	var clay := Color(0.78, 0.44, 0.25)
	_shadow(ci, 14.0, 0.16)
	for r in [[-3.0, -48.0], [1.0, -54.0], [5.0, -44.0]]:   # three reeds
		ci.draw_line(Vector2(r[0] * 0.3, -22), Vector2(r[0] * 1.6, r[1]), Color(0.54, 0.60, 0.30), 1.0)
		_oval(ci, Vector2(r[0] * 1.6, r[1]), 1.8, 4.5, Color(0.50, 0.30, 0.18))
		_r(ci, r[0] * 1.6 - 0.5, r[1] - 7, 1, 3, Color(0.70, 0.56, 0.32))
	ci.draw_line(Vector2(-1, -22), Vector2(-11, -38), LEAF, 1.5)
	_oval(ci, Vector2(0, -3), 4.5, 3, clay.darkened(0.25))
	_oval(ci, Vector2(0, -12), 7.5, 10, clay)
	_oval(ci, Vector2(-3, -14), 2.0, 6, clay.lightened(0.28))
	_r(ci, -3, -26, 6, 6, clay)
	_oval(ci, Vector2(0, -26), 4.5, 2, clay.lightened(0.2))
	_r(ci, -7, -13, 14, 2, Color(0.35, 0.22, 0.16))
	for k in 4:
		ci.draw_circle(Vector2(-5 + k * 3.4, -9), 1.0, CREAM)


static func _vase_painted(ci: CanvasItem) -> void:
	var blue := Color(0.24, 0.42, 0.72)
	_shadow(ci, 16.0, 0.16)
	for f in [[-8.0, -30.0, Color(0.94, 0.44, 0.52)], [7.0, -32.0, Color(0.98, 0.80, 0.28)], [-1.0, -37.0, Color(0.88, 0.28, 0.24)], [10.0, -24.0, Color(0.72, 0.52, 0.90)], [-10.0, -23.0, Color(1, 1, 1)]]:
		ci.draw_line(Vector2(0, -15), Vector2(f[0], f[1]), LEAF, 1.0)
		_bloom(ci, Vector2(f[0], f[1]), f[2], 3.0)
	for p in [Vector2(-5, -20), Vector2(4, -22), Vector2(0, -27)]:
		_oval(ci, p, 3.5, 2.0, LEAF.lightened(0.1))
	_oval(ci, Vector2(0, -2), 4, 2.5, blue.darkened(0.3))
	_oval(ci, Vector2(0, -9), 8.5, 8, blue)
	_r(ci, -4, -20, 8, 6, blue)
	_oval(ci, Vector2(0, -19), 5.5, 2.2, blue.lightened(0.25))
	_r(ci, -8, -11, 16, 4, CREAM)
	for k in 4:
		_poly(ci, [Vector2(-7 + k * 4.2, -9), Vector2(-5 + k * 4.2, -11), Vector2(-3 + k * 4.2, -9), Vector2(-5 + k * 4.2, -7)], blue)
	_oval(ci, Vector2(-4, -13), 1.5, 2.5, Color(1, 1, 1, 0.45))


static func _pot_tree(ci: CanvasItem) -> void:
	var glaze := Color(0.20, 0.54, 0.52)
	_shadow(ci, 18.0, 0.18)
	_poly(ci, [Vector2(-8, -12), Vector2(8, -12), Vector2(6, 0), Vector2(-6, 0)], glaze)
	_r(ci, -9, -14, 18, 3, glaze.lightened(0.2))
	_r(ci, -5, -9, 2, 7, glaze.lightened(0.35))
	_oval(ci, Vector2(0, -13), 7, 1.8, Color(0.34, 0.22, 0.14))
	_r(ci, -1.5, -25, 3, 12, Color(0.46, 0.30, 0.18))
	for p in [[-7.0, -28.0, 7.0], [7.0, -29.0, 7.0], [0.0, -35.0, 9.0], [0.0, -27.0, 8.0]]:
		ci.draw_circle(Vector2(p[0], p[1]), p[2], LEAF.darkened(0.12))
	for p in [[-6.0, -31.0, 4.5], [5.0, -33.0, 4.5], [-1.0, -39.0, 4.5], [1.0, -28.0, 4.0]]:
		ci.draw_circle(Vector2(p[0], p[1]), p[2], LEAF.lightened(0.14))
	for p in [Vector2(-9, -27), Vector2(8, -26), Vector2(2, -34), Vector2(-4, -36), Vector2(-1, -24)]:
		ci.draw_circle(p, 2.4, Color(0.96, 0.56, 0.14))
		ci.draw_circle(p + Vector2(-0.7, -0.7), 0.8, Color(1.0, 0.84, 0.50))


static func _mended_pot(ci: CanvasItem) -> void:
	var brown := Color(0.44, 0.30, 0.26)
	var gold := Color(1.0, 0.82, 0.34)
	_shadow(ci, 20.0, 0.18)
	ci.draw_line(Vector2(0, -17), Vector2(5, -32), Color(0.36, 0.24, 0.18), 1.2)
	ci.draw_line(Vector2(3, -26), Vector2(-4, -33), Color(0.36, 0.24, 0.18), 1.0)
	for p in [Vector2(5, -32), Vector2(-4, -33), Vector2(4, -27), Vector2(1, -30)]:
		_bloom(ci, p, Color(0.98, 0.78, 0.82), 2.2, Color(0.86, 0.40, 0.50))
	_oval(ci, Vector2(0, -2), 6, 2.5, brown.darkened(0.3))
	_oval(ci, Vector2(0, -9), 10.5, 8.5, brown)
	_oval(ci, Vector2(-5, -11), 2.5, 3.5, brown.lightened(0.2))
	_oval(ci, Vector2(0, -17), 6.5, 2.5, brown.lightened(0.14))
	_oval(ci, Vector2(0, -17), 4.5, 1.4, brown.darkened(0.45))
	for crack in [[Vector2(-4, -16), Vector2(-2, -11), Vector2(-6, -7), Vector2(-4, -2)], [Vector2(-2, -11), Vector2(4, -9), Vector2(5, -4)],
			[Vector2(4, -9), Vector2(10, -11)], [Vector2(3, -16), Vector2(4, -9)]]:
		ci.draw_polyline(PackedVector2Array(crack), gold, 1.2)


static func _tea_set(ci: CanvasItem) -> void:
	var white := Color(0.95, 0.93, 0.88)
	var band := Color(0.30, 0.50, 0.72)
	_oval(ci, Vector2(0, -1), 14, 4, Color(0.45, 0.28, 0.16))
	_oval(ci, Vector2(0, -2), 13, 3.2, Color(0.72, 0.52, 0.28))
	_oval(ci, Vector2(-2, -7), 5.5, 5, white)   # the pot
	_r(ci, -7, -8, 11, 2, band)
	_oval(ci, Vector2(-2, -12), 3, 1.2, white)
	ci.draw_circle(Vector2(-2, -13.5), 1.2, band)
	ci.draw_line(Vector2(3, -6), Vector2(7, -11), white, 2.0)
	ci.draw_arc(Vector2(-8, -7), 2.8, 1.4, 4.9, 8, white, 1.3)
	for p in [Vector2(-10, -1), Vector2(-3, 0), Vector2(5, 0), Vector2(10, -3)]:   # four cups
		_r(ci, p.x - 2, p.y - 4, 4, 3, white)
		_r(ci, p.x - 2, p.y - 3, 4, 1, band)
		_oval(ci, p + Vector2(0, -4), 2, 0.8, Color(0.60, 0.42, 0.22))
	_poly(ci, [Vector2(10, -7), Vector2(12, -7), Vector2(11, -5)], Color(0.55, 0.36, 0.22))   # one chipped
	ci.draw_polyline(PackedVector2Array([Vector2(3, -15), Vector2(5, -18), Vector2(4, -21)]), Color(1, 1, 1, 0.45), 1.0)


# ── lamps ────────────────────────────────────────────────────────────────────────────────────────────────

static func _lamp_brass(ci: CanvasItem, t: float) -> void:
	var on := 0.85 + 0.15 * sin(t * 1.7)
	_glow(ci, Vector2(0, -31), Color(1.0, 0.72, 0.32), on, 40.0)
	_shadow(ci, 12.0, 0.14)
	_oval(ci, Vector2(0, -2), 6, 2.5, BRASS.darkened(0.3))
	_r(ci, -1, -22, 2, 20, BRASS.darkened(0.15))
	ci.draw_circle(Vector2(0, -11), 2.2, BRASS)
	_oval(ci, Vector2(0, -31), 8.5, 10, BRASS)
	_oval(ci, Vector2(-3, -33), 2.5, 6, BRASS.lightened(0.3))
	_poly(ci, [Vector2(-5, -39), Vector2(5, -39), Vector2(0, -47)], BRASS.darkened(0.1))
	ci.draw_circle(Vector2(0, -48), 1.5, BRASS.lightened(0.3))
	_r(ci, -7, -23, 14, 2, BRASS.darkened(0.3))
	for p in [Vector2(-5, -31), Vector2(0, -36), Vector2(0, -27), Vector2(5, -31), Vector2(-3, -26), Vector2(3, -26), Vector2(3, -36), Vector2(-3, -36), Vector2(0, -31.5)]:
		_r(ci, p.x - 0.8, p.y - 0.8, 1.6, 1.6, Color(1.0, 0.95, 0.70, on))
	# the little stars it throws about
	var stars := [Vector2(-18, -40), Vector2(16, -46), Vector2(-14, -18), Vector2(19, -24), Vector2(-22, -28), Vector2(12, -58), Vector2(-9, -54), Vector2(22, -4), Vector2(-19, 2)]
	for i in stars.size():
		var tw := 0.45 + 0.4 * sin(t * 1.9 + i * 2.3)
		var p: Vector2 = stars[i]
		var c := Color(1.0, 0.88, 0.50, tw)
		_r(ci, p.x - 2, p.y - 0.5, 4, 1, c)
		_r(ci, p.x - 0.5, p.y - 2, 1, 4, c)


static func _lamp_paper(ci: CanvasItem, t: float) -> void:
	var on := 0.9 + 0.1 * sin(t * 1.1)
	_glow(ci, Vector2(0, -24), Color(1.0, 0.90, 0.68), on, 42.0)
	_shadow(ci, 16.0, 0.14)
	for x in [-7.0, 7.0, 0.0]:
		ci.draw_line(Vector2(x, 0), Vector2(x * 0.35, -14), WALNUT, 1.5)
	_oval(ci, Vector2(0, -26), 12, 13, Color(0.96, 0.88, 0.70))
	_oval(ci, Vector2(0, -26), 8, 10, Color(1.0, 0.95, 0.80, on))
	_oval(ci, Vector2(0, -26), 3.5, 5, Color(1.0, 0.98, 0.90, on))
	for y in [-34.0, -30.0, -26.0, -22.0, -18.0]:
		var rx := 12.0 * sqrt(maxf(0.0, 1.0 - pow((y + 26.0) / 13.0, 2)))
		ci.draw_line(Vector2(-rx, y), Vector2(rx, y), Color(0.80, 0.66, 0.46, 0.55), 1.0)
	_r(ci, -4, -40, 8, 2, WALNUT)
	_r(ci, -4, -14, 8, 2, WALNUT)


static func _lamp_gem(ci: CanvasItem, t: float) -> void:
	var on := 0.85 + 0.15 * sin(t * 1.4)
	var cols := [Color(0.66, 0.40, 0.86), Color(0.24, 0.72, 0.70), Color(0.96, 0.68, 0.24), Color(0.90, 0.34, 0.50), Color(0.34, 0.54, 0.90), Color(0.56, 0.78, 0.36)]
	for i in 6:   # coloured light round the floor
		var a := TAU * i / 6.0 + 0.3
		SoftGlow.draw(ci, Vector2(cos(a) * 17.0, -2.0 + sin(a) * 7.0), 10.0, Color(cols[i].r, cols[i].g, cols[i].b, 0.22 * on), 0.5)
	SoftGlow.draw(ci, Vector2(0, -30), 16.0, Color(0.90, 0.70, 1.0, 0.30 * on), 0.6)
	_shadow(ci, 12.0, 0.14)
	_oval(ci, Vector2(0, -2), 6.5, 2.5, Color(0.24, 0.20, 0.26))
	_r(ci, -1, -21, 2, 19, Color(0.24, 0.20, 0.26))
	var pts := [Vector2(0, -44), Vector2(-8, -38), Vector2(0, -36), Vector2(8, -38), Vector2(-11, -28), Vector2(-4, -29), Vector2(5, -27), Vector2(11, -29), Vector2(-5, -20), Vector2(5, -20)]
	var faces := [[0, 1, 2], [0, 2, 3], [1, 4, 5], [1, 5, 2], [2, 5, 6], [2, 6, 3], [3, 6, 7], [4, 8, 5], [5, 8, 9], [5, 9, 6], [6, 9, 7]]
	for i in faces.size():
		var f: Array = faces[i]
		var c: Color = cols[i % 6].lightened(0.12 + 0.16 * sin(t * 1.3 + i * 1.9))
		_poly(ci, [pts[f[0]], pts[f[1]], pts[f[2]]], c)
		ci.draw_polyline(PackedVector2Array([pts[f[0]], pts[f[1]], pts[f[2]], pts[f[0]]]), Color(0.22, 0.18, 0.24), 0.8)
	ci.draw_circle(Vector2(-4, -36), 1.0, Color(1, 1, 1, on))
	ci.draw_circle(Vector2(0, -46), 1.8, BRASS)


static func _lamp_bottles(ci: CanvasItem, t: float) -> void:
	SoftGlow.draw(ci, Vector2(0, -2), 34.0, Color(0.80, 1.0, 0.78, 0.14), 0.5)
	_shadow(ci, 24.0, 0.18)
	_oval(ci, Vector2(0, -2), 13, 4, WALNUT)
	_oval(ci, Vector2(0, -3), 12, 3, WALNUT.lightened(0.2))
	var bottles := [[-7.0, 16.0, 4.0, Color(0.30, 0.68, 0.50)], [2.0, 24.0, 4.5, Color(0.30, 0.54, 0.82)], [9.0, 12.0, 4.0, Color(0.86, 0.58, 0.20)]]
	for i in bottles.size():
		var b: Array = bottles[i]
		var x: float = b[0]
		var h: float = b[1]
		var hw: float = b[2]
		var c: Color = b[3]
		var flick := 0.8 + 0.2 * sin(t * 7.0 + i * 2.1) * sin(t * 4.3 + i)
		SoftGlow.draw(ci, Vector2(x, -3 - h * 0.45), 11.0, Color(1.0, 0.76, 0.36, 0.34 * flick), 0.8)
		_oval(ci, Vector2(x, -4), hw, 2, c.darkened(0.2))
		_r(ci, x - hw, -4 - h * 0.7, hw * 2, h * 0.7, Color(c, 0.75))
		_oval(ci, Vector2(x, -4 - h * 0.7), hw, 3, Color(c, 0.75))
		_r(ci, x - 1.5, -4 - h - 3, 3, h * 0.3 + 2, Color(c, 0.85))
		_r(ci, x - 2, -4 - h - 4, 4, 2, c.lightened(0.3))
		_r(ci, x - hw + 1, -4 - h * 0.6, 1, h * 0.5, Color(1, 1, 1, 0.55))
		_poly(ci, [Vector2(x - 2, -6), Vector2(x + 2, -6), Vector2(x + 0.5 * sin(t * 9.0 + i), -6 - 6.0 * flick)], Color(1.0, 0.68, 0.24))
		ci.draw_circle(Vector2(x, -7), 1.1, Color(1.0, 0.95, 0.72))


# ── the garden, by the door ──────────────────────────────────────────────────────────────────────────────

static func _box_planter(ci: CanvasItem, w: float) -> void:
	var hw := w * 0.5
	_shadow(ci, w + 2, 0.2)
	_r(ci, -hw, -10, w, 10, Color(0.56, 0.37, 0.22))
	for x in [-hw + 6.0, 0.0, hw - 6.0]:
		_r(ci, x, -10, 1, 10, Color(0.40, 0.25, 0.14))
	_r(ci, -hw - 1, -12, w + 2, 3, Color(0.70, 0.50, 0.30))
	_oval(ci, Vector2(0, -11), hw - 2, 2, Color(0.30, 0.20, 0.14))


static func _tulips(ci: CanvasItem, w: float) -> void:
	_box_planter(ci, w)
	var cols := [Color(0.90, 0.28, 0.30), Color(0.97, 0.76, 0.22), Color(0.95, 0.50, 0.66), Color(0.90, 0.28, 0.30), Color(0.97, 0.76, 0.22)]
	for i in 5:
		var x := -9.0 + i * 4.5
		var h := 24.0 if i % 2 == 0 else 29.0
		ci.draw_line(Vector2(x, -11), Vector2(x, -h), LEAF, 1.2)
		_poly(ci, [Vector2(x, -11), Vector2(x - 4, -21), Vector2(x - 1, -15)], LEAF.lightened(0.15))
		var c: Color = cols[i]
		_oval(ci, Vector2(x, -h - 1), 3.0, 3.2, c)
		_poly(ci, [Vector2(x - 3, -h - 2), Vector2(x - 2, -h - 7), Vector2(x, -h - 3), Vector2(x + 2, -h - 7), Vector2(x + 3, -h - 2)], c)
		ci.draw_line(Vector2(x - 1.5, -h - 3), Vector2(x - 1.5, -h), c.lightened(0.35), 1.0)


static func _sunflowers(ci: CanvasItem, w: float) -> void:
	_box_planter(ci, w - 2)
	for f in [[-6.0, -34.0, 6.0], [7.0, -30.0, 5.0], [1.0, -47.0, 7.5]]:
		var top := Vector2(f[0], f[1])
		ci.draw_line(Vector2(f[0] * 0.5, -11), top, LEAF.darkened(0.1), 2.0)
		_oval(ci, Vector2(f[0] * 0.5 + 4, (f[1] - 11) * 0.5), 4.5, 2.5, LEAF)
		_oval(ci, Vector2(f[0] * 0.5 - 4, (f[1] - 11) * 0.5 + 5), 4.5, 2.5, LEAF.lightened(0.12))
		var r: float = f[2]
		for k in 10:
			var a := TAU * k / 10.0
			_oval(ci, top + Vector2(cos(a), sin(a)) * r, 2.6, 2.6, Color(0.98, 0.76, 0.14) if k % 2 == 0 else Color(1.0, 0.86, 0.28))
		ci.draw_circle(top, r * 0.72, Color(0.42, 0.24, 0.12))
		ci.draw_circle(top + Vector2(-1, -1), r * 0.34, Color(0.56, 0.34, 0.16))


static func _herb_barrel(ci: CanvasItem) -> void:
	var wood := Color(0.58, 0.38, 0.22)
	_shadow(ci, 24.0, 0.2)
	_poly(ci, [Vector2(-10, -15), Vector2(10, -15), Vector2(11, -8), Vector2(9, 0), Vector2(-9, 0), Vector2(-11, -8)], wood)
	for x in [-5.0, 0.0, 5.0]:
		_r(ci, x, -15, 1, 15, wood.darkened(0.3))
	for y in [-13.0, -5.0]:
		_r(ci, -11, y, 22, 2, Color(0.36, 0.38, 0.40))
	_oval(ci, Vector2(0, -15), 10, 3, Color(0.30, 0.20, 0.14))
	for p in [[-7.0, -20.0, 5.0], [-3.0, -24.0, 4.5]]:   # sage
		ci.draw_circle(Vector2(p[0], p[1]), p[2], Color(0.56, 0.66, 0.52))
		ci.draw_circle(Vector2(p[0] - 1, p[1] - 2), p[2] * 0.45, Color(0.72, 0.80, 0.66))
	for p in [[6.0, -20.0, 5.0], [3.0, -23.0, 4.0]]:   # mint
		ci.draw_circle(Vector2(p[0], p[1]), p[2], Color(0.30, 0.60, 0.30))
		ci.draw_circle(Vector2(p[0] - 1, p[1] - 2), p[2] * 0.45, Color(0.52, 0.80, 0.40))
	for s in [[0.0, -34.0], [8.0, -29.0], [-6.0, -30.0]]:   # something unknown
		ci.draw_line(Vector2(s[0] * 0.4, -20), Vector2(s[0], s[1]), LEAF.darkened(0.1), 1.0)
		for k in 3:
			ci.draw_circle(Vector2(s[0] + (0.8 if k == 1 else -0.4), s[1] + k * 2.4), 1.5, Color(0.66, 0.46, 0.86))


static func _birdbath(ci: CanvasItem) -> void:
	var stone := Color(0.72, 0.71, 0.66)
	_shadow(ci, 24.0, 0.2)
	_oval(ci, Vector2(0, -2), 8, 3, stone.darkened(0.25))
	_poly(ci, [Vector2(-4, -20), Vector2(4, -20), Vector2(3, -12), Vector2(6, -3), Vector2(-6, -3), Vector2(-3, -12)], stone)
	_r(ci, -3, -18, 2, 14, stone.lightened(0.2))
	_oval(ci, Vector2(0, -20), 12, 5.5, stone.darkened(0.2))
	_oval(ci, Vector2(0, -23), 13, 5.5, stone)
	_oval(ci, Vector2(0, -23), 10, 3.8, Color(0.44, 0.66, 0.80))
	ci.draw_arc(Vector2(-3, -23), 3.5, 3.4, 5.6, 6, Color(1, 1, 1, 0.75), 1.0)
	ci.draw_arc(Vector2(4, -22), 2.0, 0.2, 2.6, 6, Color(1, 1, 1, 0.6), 1.0)
	_r(ci, -9, -7, 4, 2, LEAF)   # a bit of moss
	_oval(ci, Vector2(10, -29), 4, 3, Color(0.48, 0.34, 0.26))   # someone's visiting
	ci.draw_circle(Vector2(7.5, -32), 2.5, Color(0.48, 0.34, 0.26))
	_oval(ci, Vector2(9, -28), 2.5, 2, Color(0.94, 0.56, 0.32))
	_poly(ci, [Vector2(5.5, -32.5), Vector2(3, -31.5), Vector2(5.5, -30.8)], Color(0.95, 0.74, 0.30))
	_poly(ci, [Vector2(13, -30), Vector2(18, -33), Vector2(14, -28)], Color(0.36, 0.26, 0.22))
	ci.draw_circle(Vector2(7, -32.5), 0.7, INK)


## The glass garden: moss and flowers under a dome, and whatever winged things live in it.
static func _glass_garden(ci: CanvasItem, w: float, t: float, wings: Array) -> void:
	var hw := w * 0.5
	_shadow(ci, w + 4, 0.2)
	for x in [-hw + 2.0, hw - 5.0]:
		_r(ci, x, -5, 3, 5, WALNUT.darkened(0.2))
	_r(ci, -hw - 1, -11, w + 2, 7, WALNUT)
	_r(ci, -hw - 1, -11, w + 2, 2, BRASS)
	var dome: Array = [Vector2(-hw, -11), Vector2(-hw, -28)]
	for i in 13:
		var a := PI + PI * i / 12.0
		dome.append(Vector2(cos(a) * hw, -28.0 + sin(a) * 19.0))
	dome.append(Vector2(hw, -11))
	_poly(ci, dome, Color(0.70, 0.92, 0.86, 0.20))
	for p in [[-10.0, -13.0, 7.0], [0.0, -15.0, 9.0], [11.0, -13.0, 6.0]]:   # moss
		_oval(ci, Vector2(p[0], p[1]), p[2], p[2] * 0.6, Color(0.30, 0.54, 0.26))
		_oval(ci, Vector2(p[0] - 2, p[1] - 2), p[2] * 0.5, p[2] * 0.28, Color(0.52, 0.74, 0.34))
	for f in [[-11.0, -23.0, Color(0.95, 0.55, 0.66)], [-3.0, -20.0, Color(1, 1, 1)], [8.0, -25.0, Color(0.98, 0.82, 0.30)], [12.0, -18.0, Color(0.66, 0.60, 0.95)]]:
		ci.draw_line(Vector2(f[0], -14), Vector2(f[0], f[1]), LEAF, 1.0)
		_bloom(ci, Vector2(f[0], f[1]), f[2], 2.4)
	ci.draw_line(Vector2(4, -17), Vector2(3, -30), Color(0.40, 0.62, 0.32), 1.0)   # a fern frond
	for k in 4:
		ci.draw_line(Vector2(3.4, -20 - k * 3), Vector2(-1.0 + k, -23 - k * 3), Color(0.40, 0.62, 0.32), 1.0)
		ci.draw_line(Vector2(3.4, -20 - k * 3), Vector2(8.0 - k, -23 - k * 3), Color(0.40, 0.62, 0.32), 1.0)
	for i in wings.size():
		var f: Dictionary = wings[i]
		var c := WorldData.to_color(f.get("color", [0.8, 0.8, 0.9]))
		var ph := t * (0.55 + 0.13 * i) + i * 2.2
		var p := Vector2(sin(ph) * (hw - 8.0), -31.0 - i * 4.0 + 4.0 * sin(ph * 2.3))
		var flap := 0.35 + 0.65 * absf(sin(t * (9.0 + i) + i))
		SoftGlow.draw(ci, p, 7.0, Color(c.r, c.g, c.b, 0.35), 0.9)
		for s in [-1.0, 1.0]:
			_poly(ci, [p, p + Vector2(s * 5.5 * flap, -4), p + Vector2(s * 4.5 * flap, 0.5)], c.lightened(0.15))
			_poly(ci, [p, p + Vector2(s * 3.5 * flap, 1), p + Vector2(s * 2.0 * flap, 4)], c.darkened(0.1))
		_r(ci, p.x - 0.5, p.y - 2, 1, 4, INK)
	# the glass itself
	for i in range(1, dome.size() - 1):
		ci.draw_line(dome[i], dome[i + 1], Color(0.90, 0.98, 1.0, 0.75), 1.2)
	ci.draw_line(dome[0], dome[1], Color(0.90, 0.98, 1.0, 0.75), 1.2)
	ci.draw_arc(Vector2(-4, -28), hw - 9.0, PI * 1.08, PI * 1.38, 8, Color(1, 1, 1, 0.7), 1.5)
	ci.draw_circle(Vector2(0, -48.5), 2.5, BRASS)


# ── rugs, flat on the floor ──────────────────────────────────────────────────────────────────────────────

static func _fringe(ci: CanvasItem, r: Rect2, c: Color) -> void:
	var x := r.position.x + 2.0
	while x < r.end.x - 1.0:
		_r(ci, x, r.position.y - 3, 1, 2, c)
		_r(ci, x, r.end.y + 1, 1, 2, c)
		x += 4.0


## A bought rug laid into `r` (the plain one is WorldArt's, as it always was).
static func draw_rug(ci: CanvasItem, r: Rect2, style: String) -> void:
	var mid := r.get_center()
	match style:
		"rug_sun":
			var red := Color(0.66, 0.24, 0.18)
			var gold := Color(0.95, 0.72, 0.24)
			ci.draw_rect(r.grow(1.0), red.darkened(0.35))
			ci.draw_rect(r, red)
			ci.draw_rect(r.grow(-3.0), gold, false, 2.0)
			ci.draw_rect(r.grow(-7.0), Color(0.80, 0.36, 0.20), false, 1.0)
			var rx := r.size.x * 0.34
			var ry := r.size.y * 0.38
			for i in 12:
				var a := TAU * i / 12.0
				_poly(ci, [mid + Vector2(cos(a - 0.16) * rx * 0.55, sin(a - 0.16) * ry * 0.55), mid + Vector2(cos(a) * rx, sin(a) * ry),
					mid + Vector2(cos(a + 0.16) * rx * 0.55, sin(a + 0.16) * ry * 0.55)], gold)
			_oval(ci, mid, rx * 0.56, ry * 0.56, gold)
			_oval(ci, mid, rx * 0.34, ry * 0.34, Color(1.0, 0.86, 0.46))
			for cx in [r.position.x + 9.0, r.end.x - 9.0]:
				for cy in [r.position.y + 9.0, r.end.y - 9.0]:
					_poly(ci, [Vector2(cx, cy - 3), Vector2(cx + 3, cy), Vector2(cx, cy + 3), Vector2(cx - 3, cy)], gold)
			_fringe(ci, r, gold)
		"rug_river":
			var deep := Color(0.18, 0.32, 0.56)
			ci.draw_rect(r.grow(1.0), deep.darkened(0.35))
			ci.draw_rect(r, deep)
			var bands := [Color(0.30, 0.54, 0.76), Color(0.56, 0.76, 0.86), Color(0.24, 0.44, 0.68), Color(0.44, 0.68, 0.82)]
			var row := 0
			var y := r.position.y + 7.0
			while y < r.end.y - 4.0:
				var pts := PackedVector2Array()
				var x := r.position.x + 1.0
				while x <= r.end.x - 1.0:
					pts.append(Vector2(x, y + sin(x * 0.13 + row * 1.7) * 3.0))
					x += 4.0
				ci.draw_polyline(pts, bands[row % 4], 2.5)
				y += 7.0
				row += 1
			for f in [Vector2(-22, -8), Vector2(18, 10)]:
				_oval(ci, mid + f, 5, 2.4, Color(0.96, 0.90, 0.76))
				_poly(ci, [mid + f + Vector2(-4, 0), mid + f + Vector2(-9, -3), mid + f + Vector2(-9, 3)], Color(0.96, 0.90, 0.76))
			ci.draw_rect(r.grow(-2.0), Color(0.84, 0.92, 0.94), false, 1.0)
			_fringe(ci, r, Color(0.84, 0.92, 0.94))
		"rug_meadow":
			var green := Color(0.40, 0.58, 0.28)
			ci.draw_rect(r.grow(1.0), green.darkened(0.35))
			ci.draw_rect(r, CREAM)
			ci.draw_rect(r.grow(-4.0), green)
			var petals := [Color(0.96, 0.52, 0.56), Color(1, 1, 1), Color(0.98, 0.82, 0.28), Color(0.64, 0.56, 0.92)]
			var k := 0
			var y := r.position.y + 10.0
			while y < r.end.y - 6.0:
				var x := r.position.x + (10.0 if (k / 3) % 2 == 0 else 16.0)
				while x < r.end.x - 8.0:
					_r(ci, x - 4, y + 2, 3, 1, green.darkened(0.3))
					_bloom(ci, Vector2(x + fposmod(k * 5.0, 4.0) - 2.0, y), petals[k % 4], 2.6)
					_r(ci, x + 6, y + 4, 1, 2, green.lightened(0.25))
					x += 14.0
					k += 1
				y += 11.0
			for x in range(int(r.position.x) + 3, int(r.end.x) - 2, 8):
				ci.draw_circle(Vector2(x, r.position.y + 2), 1.2, petals[(x / 8) % 4])
				ci.draw_circle(Vector2(x, r.end.y - 2), 1.2, petals[(x / 8 + 2) % 4])
			_fringe(ci, r, CREAM)
		"rug_stars":
			var night := Color(0.16, 0.17, 0.38)
			ci.draw_rect(r.grow(1.0), night.darkened(0.4))
			ci.draw_rect(r, night)
			ci.draw_rect(r.grow(-4.0), Color(0.34, 0.34, 0.62), false, 1.0)
			for i in 26:   # every star a separate knot
				var p := r.position + Vector2(7.0 + fposmod(i * 29.0, r.size.x - 14.0), 7.0 + fposmod(i * 17.0 + i / 4 * 5.0, r.size.y - 14.0))
				var c := Color(1.0, 0.92, 0.62) if i % 3 == 0 else Color(0.86, 0.90, 1.0)
				if i % 5 == 0:
					_r(ci, p.x - 2.5, p.y - 0.5, 5, 1, c)
					_r(ci, p.x - 0.5, p.y - 2.5, 1, 5, c)
				else:
					_r(ci, p.x - 0.5, p.y - 0.5, 1.6, 1.6, c)
			ci.draw_circle(mid, 9.0, Color(0.98, 0.90, 0.60))
			ci.draw_circle(mid + Vector2(4, -3), 8.0, night)
			_fringe(ci, r, Color(0.62, 0.64, 0.90))


# ── on the back wall ─────────────────────────────────────────────────────────────────────────────────────

## A wall piece bought for a spot between x0 and x1 (the carpenter's plain painting is HouseBackWall's).
static func draw_wall(ci: CanvasItem, key: String, x0: float, x1: float, wall_h: float) -> void:
	var mid := (x0 + x1) * 0.5
	match key:
		"wall_hanging":
			var hw := maxf((x1 - x0) * 0.5 + 4.0, 15.0)
			var top := -wall_h + 9.0
			var h := 34.0
			_r(ci, mid - hw - 3, top - 2, hw * 2 + 6, 2, WALNUT)
			for s in [-1.0, 1.0]:
				ci.draw_circle(Vector2(mid + s * (hw + 3), top - 1), 2.0, BRASS)
			_r(ci, mid - hw, top, hw * 2, h, Color(0.72, 0.30, 0.22))
			_r(ci, mid - hw + 2, top + 3, hw * 2 - 4, h - 8, Color(0.96, 0.78, 0.48))
			ci.draw_circle(Vector2(mid + hw * 0.45, top + 9), 4.0, Color(0.88, 0.40, 0.20))
			_oval(ci, Vector2(mid - hw * 0.3, top + h - 8), hw * 0.65, 4, Color(0.86, 0.58, 0.30))
			_oval(ci, Vector2(mid + hw * 0.4, top + h - 7), hw * 0.55, 3, Color(0.80, 0.50, 0.26))
			for k in 3:   # the caravan
				var p := Vector2(mid - hw + 7 + k * (hw * 2 - 14) * 0.5, top + h - 13 - (1 if k == 1 else 0))
				var c := Color(0.36, 0.20, 0.18)
				_oval(ci, p, 3.6, 2.2, c)
				ci.draw_circle(p + Vector2(-0.5, -2.2), 1.7, c)
				ci.draw_line(p + Vector2(3, 0), p + Vector2(5, -4), c, 1.2)
				_r(ci, p.x + 4, p.y - 5.5, 3, 2, c)
				for lx in [-2.5, -0.5, 1.5, 3.0]:
					_r(ci, p.x + lx, p.y + 1, 1, 4, c)
			var x := mid - hw + 1.0
			while x < mid + hw - 1.0:
				_poly(ci, [Vector2(x, top + 3), Vector2(x + 2, top + 5.5), Vector2(x + 4, top + 3)], Color(0.24, 0.40, 0.58))
				_r(ci, x + 1, top + h, 1, 4, Color(0.96, 0.82, 0.50))
				x += 4.0
		"mirror_round":
			var c := Vector2(mid, -wall_h + 25.0)
			ci.draw_line(c + Vector2(0, -17), c + Vector2(-6, -11), BRASS.darkened(0.3), 1.0)
			ci.draw_line(c + Vector2(0, -17), c + Vector2(6, -11), BRASS.darkened(0.3), 1.0)
			ci.draw_circle(c, 13.5, BRASS.darkened(0.3))
			ci.draw_circle(c, 12.5, BRASS)
			for k in 12:
				var a := TAU * k / 12.0
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * 11.5, 1.1, BRASS.lightened(0.35))
			ci.draw_circle(c, 10.0, Color(0.70, 0.84, 0.90))
			_oval(ci, c + Vector2(0, 4), 8.5, 5, Color(0.80, 0.70, 0.62))   # the room, the other way round
			ci.draw_circle(c + Vector2(1, 1), 2.5, Color(0.56, 0.36, 0.28))
			_oval(ci, c + Vector2(1, 6), 3.5, 3, Color(0.36, 0.52, 0.66))
			ci.draw_line(c + Vector2(-7, -1), c + Vector2(-1, -7), Color(1, 1, 1, 0.85), 2.0)
			ci.draw_line(c + Vector2(-5, 3), c + Vector2(-3, 1), Color(1, 1, 1, 0.7), 1.0)


static func _window_rect(x0: float, x1: float, wall_h: float) -> Rect2:
	return Rect2(x0, -wall_h + 12.0, x1 - x0, 26.0)


## What dresses a window: curtains, or coloured glass set into it (and the light that falls from it).
static func draw_dressing(ci: CanvasItem, key: String, x0: float, x1: float, wall_h: float) -> void:
	var r := _window_rect(x0, x1, wall_h)
	var mid := r.get_center().x
	match key:
		"home_curtains":
			for s in [-1.0, 1.0]:
				var x: float = r.position.x - 3 if s < 0 else r.end.x + 3
				_poly(ci, [Vector2(x, r.position.y - 3), Vector2(x - s * 10, r.position.y - 3), Vector2(x - s * 5, r.end.y + 2)], Color(0.90, 0.56, 0.52))
			ci.draw_circle(Vector2(x1 - 6, r.end.y), 3.0, Color(0.42, 0.62, 0.36))
			_r(ci, x1 - 8, r.end.y, 4, 3, Color(0.72, 0.42, 0.30))
		"curtains_blue":
			var blue := Color(0.25, 0.44, 0.72)
			for s in [-1.0, 1.0]:
				var x: float = r.position.x - 6 if s < 0 else r.end.x + 6
				_poly(ci, [Vector2(x, r.position.y - 4), Vector2(x - s * 15, r.position.y - 4), Vector2(x - s * 5, r.get_center().y + 4),
					Vector2(x - s * 10, r.end.y + 12), Vector2(x, r.end.y + 12)], blue)
				ci.draw_line(Vector2(x - s * 9, r.position.y - 4), Vector2(x - s * 3, r.get_center().y + 3), blue.lightened(0.25), 1.5)
				ci.draw_line(Vector2(x - s * 3, r.get_center().y + 6), Vector2(x - s * 5, r.end.y + 11), blue.darkened(0.2), 1.5)
				_r(ci, x - 4 if s > 0 else x - 2, r.get_center().y + 2, 6, 3, Color(0.96, 0.92, 0.80))
			_r(ci, r.position.x - 9, r.position.y - 8, r.size.x + 18, 3, BRASS)
			var vx := r.position.x - 7.0
			while vx < r.end.x + 4.0:
				_oval(ci, Vector2(vx + 4, r.position.y - 3), 4.5, 3.5, blue.lightened(0.12))
				vx += 8.0
		"curtains_rust":
			var rust := Color(0.74, 0.35, 0.18)
			_r(ci, r.position.x - 9, r.position.y - 7, r.size.x + 18, 3, WALNUT)
			for s in [-1.0, 1.0]:
				var x0c: float = r.position.x - 7 if s < 0 else r.end.x - 4
				_r(ci, x0c, r.position.y - 5, 11, r.size.y + 17, rust)
				for k in 3:
					_r(ci, x0c + 1 + k * 4, r.position.y - 5, 1, r.size.y + 17, rust.darkened(0.22))
				for y in [r.end.y - 2.0, r.end.y + 4.0]:
					_r(ci, x0c, y, 11, 2, Color(0.96, 0.76, 0.34))
				for k in 4:
					_r(ci, x0c + 1 + k * 3, r.end.y + 12, 1, 3, Color(0.96, 0.76, 0.34))
			# half drawn across the top, like an evening
			_poly(ci, [Vector2(r.position.x + 2, r.position.y - 5), Vector2(r.end.x - 2, r.position.y - 5), Vector2(r.end.x - 6, r.position.y + 5),
				Vector2(mid, r.position.y + 1), Vector2(r.position.x + 6, r.position.y + 5)], rust.lightened(0.1))
		"glass_rose":
			var lead := Color(0.22, 0.16, 0.20)
			ci.draw_rect(r.grow(1.0), lead)
			var cols := [Color(0.92, 0.30, 0.42), Color(0.98, 0.74, 0.26), Color(0.96, 0.52, 0.56), Color(0.80, 0.20, 0.30)]
			for i in 4:
				_r(ci, r.position.x + 1 + (i % 2) * (r.size.x - 9), r.position.y + 1 + (i / 2) * (r.size.y - 9), 7, 7, cols[(i + 1) % 4])
			var c := r.get_center()
			var rx := minf(r.size.x * 0.5 - 3.0, 15.0)
			for k in 8:
				var a0 := TAU * k / 8.0
				var a1 := TAU * (k + 1) / 8.0
				_poly(ci, [c, c + Vector2(cos(a0) * rx, sin(a0) * 11.5), c + Vector2(cos(a1) * rx, sin(a1) * 11.5)], cols[k % 2 * 2 + k % 2])
				ci.draw_line(c, c + Vector2(cos(a0) * rx, sin(a0) * 11.5), lead, 1.0)
			for k in 6:
				var a := TAU * k / 6.0
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * 4.5, 3.0, Color(0.98, 0.66, 0.68))
				ci.draw_arc(c + Vector2(cos(a), sin(a)) * 4.5, 3.0, 0, TAU, 10, lead, 0.7)
			ci.draw_circle(c, 2.8, Color(1.0, 0.86, 0.40))
			ci.draw_line(r.position + Vector2(2, 9), r.position + Vector2(8, 2), Color(1, 1, 1, 0.6), 1.0)
		"glass_sea":
			var lead := Color(0.12, 0.22, 0.26)
			ci.draw_rect(r.grow(1.0), lead)
			_r(ci, r.position.x, r.position.y, r.size.x, r.size.y, Color(0.66, 0.90, 0.88))
			ci.draw_circle(r.position + Vector2(r.size.x * 0.72, 7), 4.0, Color(0.99, 0.92, 0.60))
			var seas := [Color(0.36, 0.76, 0.70), Color(0.20, 0.58, 0.66), Color(0.14, 0.42, 0.56)]
			for i in 3:
				var y := r.position.y + 10.0 + i * 5.0
				var pts: Array = [Vector2(r.position.x, r.end.y)]
				var n := 16
				for k in n + 1:
					var x := r.position.x + r.size.x * k / n
					pts.append(Vector2(x, y + sin(k * 0.9 + i * 2.0) * 2.5))
				pts.append(Vector2(r.end.x, r.end.y))
				_poly(ci, pts, seas[i])
				ci.draw_polyline(PackedVector2Array(pts.slice(1, n + 2)), lead, 1.0)
			for x in [r.position.x + r.size.x * 0.33, r.position.x + r.size.x * 0.66]:
				ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(lead, 0.8), 1.0)
			ci.draw_line(r.position + Vector2(2, 9), r.position + Vector2(8, 2), Color(1, 1, 1, 0.6), 1.0)


## The coloured light a stained window lays on the floor, from the wall's foot into the room.
static func draw_window_light(ci: CanvasItem, key: String, x0: float, x1: float) -> void:
	var cols: Array = []
	match key:
		"glass_rose":
			cols = [Color(1.0, 0.34, 0.42), Color(1.0, 0.78, 0.30), Color(1.0, 0.44, 0.50)]
		"glass_sea":
			cols = [Color(0.30, 0.90, 0.74), Color(0.36, 0.70, 0.96), Color(0.40, 0.96, 0.86)]
		_:
			return
	var w := (x1 - x0) / 3.0
	for i in 3:
		for layer in 3:   # soft edged: three sheets, each a little smaller
			var k := float(layer) * 2.5
			var a := x0 + w * i + k
			var b := x0 + w * (i + 1) - k
			var c: Color = cols[i]
			_poly(ci, [Vector2(a + 4, 2 + k), Vector2(b + 4, 2 + k), Vector2(b + 13, 40 - k * 3), Vector2(a + 13, 40 - k * 3)], Color(c.r, c.g, c.b, 0.085))
