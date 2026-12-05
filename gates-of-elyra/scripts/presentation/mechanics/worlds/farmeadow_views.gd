extends RefCounted
## FARMEADOW's own drawing (docs/worlds/farmeadow.md), used by its director (farmeadow.gd).
##
## KiteView: a kite post on Kite Hill, and the kite flying from it while one is up. It is a TreeView marked as a
## landmark (`is_great`), so the perspective view keeps drawing it far past its usual draw distance: from the road a
## long way off you can see kites over the hill and know somebody is up there. The kite itself is drawn from the post:
## the director hands it the ground point under the kite and its height (HzMeadow.kite_pose, down the shared wind), and
## it works out where those land on screen relative to the post (PerspectiveView's projection), so the kite stands up
## in the sky the right size for its own distance, with the line sagging down to the post. A far kite is drawn a little
## bigger than it truly is, so it still reads as a speck of colour with a tail rather than vanishing.
## Cost: redrawn only when the director moves it (about 12 times a second, and only while a kite is up).


class KiteView extends TreeView:
	var up := false
	var ground := Vector2.ZERO        # the point on the ground under the kite (world)
	var height := 120.0
	var tilt := 0.0
	var colors: Array = [Color(0.86, 0.29, 0.25), Color(0.96, 0.78, 0.33)]
	var flutter := 0.0                # the tail's wave, advanced by the director

	const KITE := 15.0                # world units across
	const MIN_SCREEN := 0.32          # a kite is never drawn smaller than this scale (so a far one stays a speck)

	func set_pose(g: Vector2, h: float, t: float, wave: float) -> void:
		ground = g
		height = h
		tilt = t
		flutter = wave
		queue_redraw()

	func _draw() -> void:
		if tex != null:
			_blit(tex, 0.0, 6.0)
		if not up:
			return
		var post_top := Vector2(0, -22)
		var k := 1.0
		var at := ground - position - Vector2(0, height * 0.55)   # top-down: the height simply leans up the screen
		var pv := PerspectiveView.active
		if pv != null:
			var pp := pv.proj.project(position)
			var pg := pv.proj.project(ground)
			if pp.z <= 0.0 or pg.z <= 0.0:
				return
			k = pg.z / pp.z
			at = (Vector2(pg.x, pg.y) - Vector2(pp.x, pp.y)) / pp.z - Vector2(0, height * k)
			k *= maxf(1.0, MIN_SCREEN / pg.z)   # a far kite: drawn a touch bigger, so it reads
		var size := KITE * k
		# the line: a soft sag from the post's reel up to the kite's bridle
		var mid := (post_top + at) * 0.5 + Vector2(0, (at - post_top).length() * 0.12)
		var pts := PackedVector2Array()
		for i in 9:
			var u := float(i) / 8.0
			pts.append(post_top.lerp(mid, u).lerp(mid.lerp(at, u), u))
		draw_polyline(pts, Color(0.95, 0.93, 0.86, 0.75), maxf(0.5, 0.6 * minf(k, 1.5)))
		# the kite: a diamond, two colours in quarters, cross-sticks, tilted by the sway
		var up_v := Vector2(0, -1).rotated(tilt)
		var rt := Vector2(1, 0).rotated(tilt)
		var top := at + up_v * size * 0.62
		var bot := at - up_v * size * 0.62
		var l := at - rt * size * 0.42 + up_v * size * 0.12
		var r := at + rt * size * 0.42 + up_v * size * 0.12
		var c := at + up_v * size * 0.12
		var c0: Color = colors[0]
		var c1: Color = colors[1]
		draw_colored_polygon(PackedVector2Array([top, r, c]), c1)
		draw_colored_polygon(PackedVector2Array([top, c, l]), c0)
		draw_colored_polygon(PackedVector2Array([c, r, bot]), c0.darkened(0.12))
		draw_colored_polygon(PackedVector2Array([c, bot, l]), c1.darkened(0.12))
		var ink := Color(0.32, 0.22, 0.16, 0.9)
		var w := maxf(0.5, 0.45 * minf(k, 1.5))
		draw_polyline(PackedVector2Array([top, r, bot, l, top]), ink, w)
		draw_line(top, bot, ink, w)
		draw_line(l, r, ink, w)
		# the tail: a wavy string with bows, trailing down and back from the bottom tip
		var tail_dir := (-up_v * 0.8 + rt * 0.35).normalized()
		var side := Vector2(-tail_dir.y, tail_dir.x)
		var prev := bot
		for i in 6:
			var u := float(i + 1)
			var p := bot + tail_dir * u * size * 0.34 + side * sin(flutter + u * 1.3) * size * 0.12
			draw_line(prev, p, Color(0.95, 0.93, 0.86, 0.85), w)
			if i % 2 == 1:
				var bc: Color = colors[(i / 2) % 2]
				draw_colored_polygon(PackedVector2Array([p, p + side * size * 0.13 + tail_dir * size * 0.05,
					p - side * size * 0.13 + tail_dir * size * 0.05]), bc)
			prev = p
