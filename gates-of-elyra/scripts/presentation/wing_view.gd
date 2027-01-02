extends Node2D
## ONE WINGED THING the net is for (mechanics/items/net.gd places it): standing on its spot on the ground, drawn a little way
## above it with a small shadow. A butterfly, a moth, a dragonfly or a drifting light; in Glyphfall a letter that came loose,
## in Ohmstead a little square of light. A few draws each, redrawn only while the director calls `advance` (near the view).

const LOOK := {
	"wing_blue": [Color(0.42, 0.65, 0.92), Color(0.86, 0.95, 1.0)],
	"wing_moth": [Color(0.76, 0.65, 0.50), Color(0.45, 0.34, 0.28)],
	"wing_dragonfly": [Color(0.72, 0.95, 0.90), Color(0.24, 0.66, 0.55)],
	"wing_light": [Color(1.0, 0.92, 0.60), Color(1.0, 1.0, 0.90)],
	"wing_moonlace": [Color(0.84, 0.86, 1.0), Color(1.0, 1.0, 1.0)],
	"wing_sungold": [Color(1.0, 0.76, 0.22), Color(1.0, 0.97, 0.78)],
	"wing_glasswing": [Color(0.75, 0.95, 0.92, 0.55), Color(0.95, 1.0, 1.0)],
	"loose_letter": [Color(0.86, 0.91, 0.58), Color(0.86, 0.91, 0.58)],
	"spark": [Color(0.55, 0.96, 1.0), Color(1.0, 0.97, 0.84)],
}
const INK := Color(0.14, 0.10, 0.18, 0.85)

var kind := "wing_blue"
var settled := false
var fade := 1.0
var glowing := false          # in a world where everything shines by itself (GlowWood says so): wings and body of light
var pictures: Texture2D = null      # its world's own butterfly, three pictures in a row (open, half, shut), undyed (ClayThings)
var painted := false         # a world in oils paints it (OilLoft)
var _t := 0.0
var _letter := "e"


func _init() -> void:
	set_meta("no_shadow", true)      # it draws its own (the perspective view would add one)


func become(k: String, slot: int) -> void:
	kind = k
	_t = slot * 0.73
	_letter = "etaoinshrdlu"[slot % 12]
	queue_redraw()


func advance(delta: float) -> void:
	_t += delta
	modulate.a = fade
	queue_redraw()


func _draw() -> void:
	var c: Array = LOOK.get(kind, LOOK["wing_blue"])
	var up := 4.0 if settled else 14.0 + sin(_t * 3.1) * 2.5
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 2.6 if settled else 2.0, Color(0, 0, 0, 0.22))
	draw_set_transform(Vector2(0, -up))
	# wings: quick in the air, a slow opening and closing while it rests
	var open := 0.62 + 0.38 * sin(_t * 1.7) if settled else 0.25 + 0.75 * absf(sin(_t * 11.0))
	if pictures != null and kind not in ["wing_dragonfly", "wing_light"]:
		var cell := Vector2.ONE * pictures.get_height()
		var size := cell * HiArt.scale_of(pictures.resource_path)
		draw_texture_rect_region(pictures, Rect2(-size * 0.5, size), Rect2(Vector2(cell.x * clampi(int((1.0 - open) * 3.0), 0, 2), 0), cell), c[0])
		draw_set_transform(Vector2.ZERO)
		return
	if painted:
		OilKites.draw_fly(self, Vector2(0, -up), open, c[0])
		draw_set_transform(Vector2.ZERO)
		return
	if glowing:
		_draw_glowing(c, open, Vector2(0, -up))
		return
	match kind:
		"loose_letter":
			var font := ThemeDB.fallback_font
			var tip := 0.0 if settled else sin(_t * 2.3) * 0.35
			draw_set_transform(Vector2(0, -up), tip)
			draw_string_outline(font, Vector2(-4, 4), _letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, INK)
			draw_string(font, Vector2(-4, 4), _letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c[0])
		"spark":
			var s := 2.0 + 0.6 * sin(_t * 5.0)
			draw_rect(Rect2(-s - 2.0, -s - 2.0, s * 2.0 + 4.0, s * 2.0 + 4.0), Color(c[0], 0.18))
			draw_rect(Rect2(-s, -s, s * 2.0, s * 2.0), c[0], false, 1.0)
			draw_rect(Rect2(-1.0, -1.0, 2.0, 2.0), c[1])
		"wing_light":
			var r := 2.2 + 0.5 * sin(_t * 4.0)
			draw_circle(Vector2.ZERO, r + 4.5, Color(c[0], 0.14))
			draw_circle(Vector2.ZERO, r + 2.0, Color(c[0], 0.3))
			draw_circle(Vector2.ZERO, r, c[1])
		"wing_dragonfly":
			var beat := 0.0 if settled else sin(_t * 38.0) * 1.6
			for side in [-1.0, 1.0]:
				draw_line(Vector2(0, -1), Vector2(side * 7.0, -3.5 + beat), c[0], 1.8)
				draw_line(Vector2(0, 1), Vector2(side * 6.0, 2.0 - beat), Color(c[0], 0.8), 1.6)
			draw_line(Vector2(0, -3), Vector2(0, 6), c[1], 1.8)
			draw_circle(Vector2(0, -3), 1.5, c[1])
		_:
			if kind == "wing_moonlace" or kind == "wing_sungold":
				draw_circle(Vector2.ZERO, 8.0, Color(c[0], 0.2 + 0.08 * sin(_t * 3.0)))
			var moth := kind == "wing_moth"
			for side: float in [-1.0, 1.0]:
				var w := side * open
				var top := PackedVector2Array([Vector2(0, -1), Vector2(6.5 * w, -5.5 if not moth else -3.0), Vector2(7.0 * w, -1.0 if not moth else 3.0), Vector2(0, 1)])
				var low := PackedVector2Array([Vector2(0, 0), Vector2(5.0 * w, 1.5), Vector2(3.5 * w, 4.5), Vector2(0, 2)])
				draw_colored_polygon(top, c[0])
				draw_colored_polygon(low, (c[0] as Color).darkened(0.16))
				var edge := top.duplicate()
				edge.append(top[0])
				draw_polyline(edge, INK if (c[0] as Color).a > 0.9 else Color(c[1], 0.9), 0.6)
				draw_circle(Vector2(4.4 * w, -2.4), 0.9, c[1])
			draw_line(Vector2(0, -3), Vector2(0, 3.5), INK, 1.4)
	draw_set_transform(Vector2.ZERO)


## Four soft wings, and a body that's a short string of lights.
func _draw_glowing(c: Array, open: float, at: Vector2) -> void:
	var wide := 1.0 if kind == "wing_dragonfly" else open
	var c0: Color = c[0]
	var flick := 0.0 if settled or kind != "wing_dragonfly" else sin(_t * 38.0) * 0.12
	SoftGlow.draw(self, at, 15.0, Color(c0, 0.22), 1.0)
	for side: float in [-1.0, 1.0]:
		for k in 2:
			var a := (-0.42 + flick if k == 0 else 0.42 - flick) * side
			draw_set_transform(at, a, Vector2(maxf(0.15, wide), 1.0))
			var slim := 0.24 if kind == "wing_dragonfly" else 0.62
			SoftGlow.draw(self, Vector2(side * (4.6 - k * 0.8), 0), 5.6 - k, Color(c0, 0.75), slim)
			SoftGlow.draw(self, Vector2(side * (4.6 - k * 0.8), 0), 3.4 - k * 0.6, Color((c[1] as Color).lerp(Color.WHITE, 0.3), 0.6), slim)
	draw_set_transform(at)
	for i in 4:
		SoftGlow.draw(self, Vector2(0, -2.6 + i * (2.4 if kind == "wing_dragonfly" else 1.5)), 2.4 - i * 0.3, Color((c[1] as Color).lerp(Color.WHITE, 0.55), 1.0), 1.0)
	draw_set_transform(Vector2.ZERO)
