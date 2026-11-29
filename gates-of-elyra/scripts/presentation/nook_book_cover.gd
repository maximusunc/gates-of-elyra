class_name NookBookCover
extends Control
## A small drawn cover for one of the nook's storybooks (NookActivityPanel's shelf, NookReadingPanel's title): a cloth
## cover in the book's colour, a paler panel, and a simple emblem of what it is about (a boulder with one eye shut, a
## lamp, a flame, a crooked arch, a nightcap, a moon). Drawn once (a Control only redraws when asked).

var color := Color(0.5, 0.5, 0.6)
var emblem := ""


static func make(book: Dictionary, size := Vector2(30, 40)) -> NookBookCover:
	var c := NookBookCover.new()
	c.color = book.get("color", Color(0.5, 0.5, 0.6))
	c.emblem = String(book.get("emblem", ""))
	c.custom_minimum_size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	var s := size
	var r := Rect2(Vector2.ZERO, s)
	var k := minf(s.x / 30.0, s.y / 40.0)
	draw_rect(r, color.darkened(0.35))
	draw_rect(r.grow(-1.0 * k), color)
	draw_rect(Rect2(Vector2(0, 0), Vector2(3.0 * k, s.y)), color.darkened(0.2))          # the spine's fold
	var panel := Rect2(Vector2(6 * k, 7 * k), Vector2(s.x - 10 * k, s.y - 16 * k))
	draw_rect(panel, color.lightened(0.55))
	var c := panel.get_center()
	var ink := color.darkened(0.5)
	match emblem:
		"boulder":
			draw_set_transform(c + Vector2(0, 2) * k, 0.0, Vector2(1.0, 0.75))
			draw_circle(Vector2.ZERO, 7.0 * k, Color(0.58, 0.58, 0.62))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_rect(Rect2(c + Vector2(-7, -3) * k, Vector2(14, 3) * k), Color(0.36, 0.56, 0.36))
			draw_line(c + Vector2(-3, 2) * k, c + Vector2(0, 2) * k, ink, 1.0 * k)
			draw_circle(c + Vector2(3, 1.5) * k, 0.9 * k, ink)
		"lamp":
			draw_line(c + Vector2(0, -9) * k, c + Vector2(0, -5) * k, ink, 1.0 * k)
			draw_circle(c + Vector2(0, 1) * k, 7.0 * k, Color(1.0, 0.86, 0.5, 0.45))
			draw_set_transform(c + Vector2(0, 0) * k, 0.0, Vector2(0.8, 1.0))
			draw_circle(Vector2.ZERO, 5.0 * k, Color(0.98, 0.78, 0.40))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"flame":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8) * k, c + Vector2(5, 2) * k, c + Vector2(0, 6) * k,
				c + Vector2(-5, 2) * k]), Color(0.96, 0.52, 0.24))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3) * k, c + Vector2(2.5, 3) * k, c + Vector2(0, 5) * k,
				c + Vector2(-2.5, 3) * k]), Color(1.0, 0.86, 0.46))
			draw_line(c + Vector2(-6, 7) * k, c + Vector2(6, 7) * k, ink, 1.4 * k)
		"arch":
			var pts := PackedVector2Array()
			for i in 9:
				var a := PI + PI * float(i) / 8.0
				pts.append(c + Vector2(cos(a) * 7.0 + (float(i) / 8.0) * 2.0, sin(a) * 8.0 + 5.0 + (float(i) / 8.0) * 1.5) * k)
			draw_polyline(pts, ink, 2.0 * k, true)
		"nightcap":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 5) * k, c + Vector2(7, 5) * k, c + Vector2(5, -6) * k]),
				Color(0.42, 0.46, 0.82))
			draw_rect(Rect2(c + Vector2(-7.5, 4) * k, Vector2(15, 3) * k), Color(0.95, 0.93, 0.99))
			draw_circle(c + Vector2(5.5, -7) * k, 2.0 * k, Color(0.95, 0.93, 0.99))
		"moon":
			draw_circle(c, 7.0 * k, Color(0.95, 0.96, 1.0))
			draw_circle(c + Vector2(3.5, -2) * k, 6.0 * k, color.lightened(0.55))
		_:
			draw_circle(c, 4.0 * k, ink)
	# the title's place on the cover: two little stitched lines
	draw_line(Vector2(8 * k, s.y - 6 * k), Vector2(s.x - 5 * k, s.y - 6 * k), color.lightened(0.35), 1.0 * k)
