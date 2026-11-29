class_name EmoteGlyphs
extends RefCounted
## Tiny procedural emote glyphs drawn in the same flat-vector language as the actors —
## no font assets, no sprite sheets, no locale dependency. These are the rare, earned
## little symbols that float up over the companion at a meaningful beat (a deepening bond),
## the diegetic way the player reads "something just happened between us."
##
## Pure presentation: handed a canvas, a kind, a position and a fade/scale, it draws. It
## decides nothing about WHEN to appear — CompanionView spawns and animates them.

const HEART_COLOR := Color(0.95, 0.45, 0.57)
const SPARKLE_COLOR := Color(1.0, 0.93, 0.62)
const ALERT_COLOR := Color(1.0, 0.85, 0.35)
const WAVE_COLOR := Color(1.0, 0.92, 0.80)
const YAWN_COLOR := Color(0.88, 0.90, 1.0)
const HUM_COLOR := Color(0.86, 0.78, 1.0)
const _SHADE := Color(0.20, 0.16, 0.32)


## Draw one glyph centered at `pos` (in the canvas item's local space), faded by `alpha`
## (0..1) and sized by `scale` (1.0 = base). Unknown kinds draw nothing.
static func draw(ci: CanvasItem, kind: String, pos: Vector2, alpha: float, scale: float) -> void:
	match kind:
		"love":
			_draw_heart(ci, pos, scale, Color(HEART_COLOR.r, HEART_COLOR.g, HEART_COLOR.b, alpha))
		"delight":
			_draw_sparkle(ci, pos, scale, Color(SPARKLE_COLOR.r, SPARKLE_COLOR.g, SPARKLE_COLOR.b, alpha))
		"alert":
			_draw_exclamation(ci, pos, scale, Color(ALERT_COLOR.r, ALERT_COLOR.g, ALERT_COLOR.b, alpha))
		# The sitting-together GESTURES (Dozewood's Hollow Fire): GestureFx animates them over an avatar.
		"wave":
			_draw_hand(ci, pos, scale, Color(WAVE_COLOR, alpha))
		"yawn":
			_draw_z(ci, pos, scale, Color(YAWN_COLOR, alpha))
		"hum":
			_draw_note(ci, pos, scale, Color(HUM_COLOR, alpha))


# A heart from two lobe circles over a downward triangle — reads clearly even at a few px.
static func _draw_heart(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var r := 2.4 * s
	ci.draw_circle(c + Vector2(-r * 0.62, -r * 0.30), r, col)
	ci.draw_circle(c + Vector2(r * 0.62, -r * 0.30), r, col)
	var pts := PackedVector2Array([
		c + Vector2(-r * 1.5, 0.0),
		c + Vector2(r * 1.5, 0.0),
		c + Vector2(0.0, r * 1.95),
	])
	ci.draw_colored_polygon(pts, col)


# A four-point sparkle from two crossed slim diamonds (kept for the optional "delight" beat).
static func _draw_sparkle(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var r := 3.0 * s
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -r), c + Vector2(r * 0.28, 0.0), c + Vector2(0.0, r), c + Vector2(-r * 0.28, 0.0),
	]), col)
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r, 0.0), c + Vector2(0.0, r * 0.28), c + Vector2(r, 0.0), c + Vector2(0.0, -r * 0.28),
	]), col)


# An exclamation mark — a tapered upright bar over a round dot — the unmistakable "I'm onto
# something!" tell that floats over the companion while it points at a hidden salamander. The bar
# is slightly wider at the top so it reads as a "!" and not just a dash even at a few pixels.
static func _draw_exclamation(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var h := 5.2 * s   # bar height
	var w := 1.5 * s   # bar half-width at the top
	var top := c + Vector2(0.0, -h)
	ci.draw_colored_polygon(PackedVector2Array([
		top + Vector2(-w, 0.0), top + Vector2(w, 0.0),
		c + Vector2(w * 0.45, 0.0), c + Vector2(-w * 0.45, 0.0),
	]), col)
	ci.draw_circle(c + Vector2(0.0, 1.7 * s), 1.25 * s, col)


# A raised open hand (a wave): a round palm, four fingers and a thumb, with a soft dark edge so it reads over
# moss or sky. The caller rocks it.
static func _draw_hand(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var shade := Color(_SHADE, col.a * 0.75)
	for pass_i in 2:
		var o := Vector2(0.6, 0.6) * s if pass_i == 0 else Vector2.ZERO
		var k := shade if pass_i == 0 else col
		var w := (1.9 if pass_i == 0 else 1.3) * s
		ci.draw_circle(c + o + Vector2(0, 1.2 * s), 2.3 * s + (0.5 * s if pass_i == 0 else 0.0), k)
		for f in 4:
			var x := (-1.8 + 1.2 * float(f)) * s
			var top := (-3.6 - (0.5 if f == 1 or f == 2 else 0.0)) * s
			ci.draw_line(c + o + Vector2(x, 0.4 * s), c + o + Vector2(x, top), k, w, true)
		ci.draw_line(c + o + Vector2(2.0 * s, 1.6 * s), c + o + Vector2(3.6 * s, 0.0), k, w, true)


# A "z" (a yawn): top bar, diagonal, bottom bar, the same flat language as Dozewood's sleepy z's.
static func _draw_z(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var r := 2.4 * s
	var pts := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(-r, r), c + Vector2(r, r)])
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(0.8, 0.8) * s)
	ci.draw_polyline(sh, Color(_SHADE, col.a * 0.7), 1.8 * s, true)
	ci.draw_polyline(pts, col, 1.3 * s, true)


# A music note (a hum): an eighth note, a filled oval head, a stem and a little flag.
static func _draw_note(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var head := c + Vector2(-1.0, 2.6) * s
	var stem_x := head.x + 1.6 * s
	ci.draw_circle(head + Vector2(0.6, 0.6) * s, 1.9 * s, Color(_SHADE, col.a * 0.7))
	ci.draw_circle(head, 1.7 * s, col)
	ci.draw_line(Vector2(stem_x, head.y), Vector2(stem_x, c.y - 3.6 * s), col, 1.1 * s, true)
	ci.draw_line(Vector2(stem_x, c.y - 3.6 * s), Vector2(stem_x + 2.2 * s, c.y - 1.6 * s), col, 1.1 * s, true)
