extends RefCounted
## OHMSTEAD's living views (docs/worlds/ohmstead.md), drawn for its world director (mechanics/worlds/ohmstead.gd).
## Everything is line art, like the rest of the machine. Each view redraws only while something on it moves and it is
## on screen.
##   * CurrentView: the current between everyone standing on one bright line, and closed loops.
##   * LinesView: the Lines Out, a patch panel with one line per world running east out of Ohmstead.
##   * DraftView: the Draft's frame, today's picture on its little screen, and a kept picture lifting away.
##   * ClockPulse: the pulse climbing the clock's beam before each breath.

const PERSON := Color(1.0, 0.55, 0.90)
const COMPANION := Color(1.0, 0.71, 0.28)
const CYAN := Color(0.37, 0.95, 1.0)
const WHITE := Color(0.93, 0.98, 1.0)


## The current between people (and companions) standing on one bright line.
class CurrentView extends Node2D:
	var links: Array = []       # [{ from_pos, to_pos, from_col, to_col }]
	var loops: Array = []       # [Rect2]
	var breath := Vector3(0, 0, -1)
	var _t := 0.0
	var _acc := 0.0

	func set_state(new_links: Array, new_loops: Array) -> void:
		links = new_links
		loops = new_loops
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		_acc += delta
		if links.is_empty() and loops.is_empty():
			return
		if _acc < 1.0 / 20.0:
			return
		_acc = 0.0
		queue_redraw()

	func _draw() -> void:
		for r in loops:
			var rect: Rect2 = r
			# a closed loop: a faint warm glow inside, brighter toward its edge (drawn after the links, on top)
			var k := 0.5 + 0.5 * sin(_t * 2.0)
			for g in 3:
				var inner := rect.grow(-6.0 - 10.0 * float(g))
				if inner.size.x > 0.0 and inner.size.y > 0.0:
					draw_rect(inner, Color(1.0, 0.78, 0.92, 0.025 + 0.01 * k), false, 10.0)
		for l in links:
			var a: Vector2 = l["from_pos"]
			var b: Vector2 = l["to_pos"]
			var ca: Color = l["from_col"]
			var cb: Color = l["to_col"]
			var flare := 0.0
			if breath.z >= 0.0:
				var bd := a.lerp(b, 0.5).distance_to(Vector2(breath.x, breath.y)) - breath.z
				flare = exp(-(bd * bd) / 6400.0)
			var steps := 8
			for i in steps:
				var t0 := float(i) / float(steps)
				var t1 := float(i + 1) / float(steps)
				var c := ca.lerp(cb, (t0 + t1) * 0.5)
				c.a = 0.75 + 0.25 * flare
				draw_line(a.lerp(b, t0), a.lerp(b, t1), Color(c.r, c.g, c.b, 0.18 + 0.2 * flare), 5.0)
				draw_line(a.lerp(b, t0), a.lerp(b, t1), c, 1.5 + flare)
			# charge running both ways along it
			var length := a.distance_to(b)
			if length < 1.0:
				continue
			var n := maxi(1, int(length / 48.0))
			for k in n:
				var f := fposmod(_t * 46.0 / length + float(k) / float(n), 1.0)
				draw_rect(Rect2(a.lerp(b, f) - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 1, 1, 0.9))
				var g := 1.0 - fposmod(_t * 31.0 / length + (float(k) + 0.5) / float(n), 1.0)
				draw_rect(Rect2(a.lerp(b, g) - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.6))
		for r in loops:
			var rect: Rect2 = r
			draw_rect(rect, Color(WHITE.r, WHITE.g, WHITE.b, 0.8), false, 2.0)


## The Lines Out: a patch panel at the east end of the Bus, a line per world running east out of the world, a packet
## out along each for every person there now; a line with sparks in it burns brighter; a sent spark runs out.
class LinesView extends Node2D:
	var panel := Vector2.ZERO
	var spacing := 24.0
	var count := 22
	var edge := 1600.0
	var speed := 70.0
	var packet_max := 6
	var slots: Array = []         # [{ slug, name, accent: Color, players }]
	var bright: Dictionary = {}   # slug -> 0..1
	var _flights: Array = []      # [{ slot, t }]
	var _font: Font = null

	func setup(p: Vector2, sp: float, n: int, e: float, spd: float, pmax: int) -> void:
		panel = p
		spacing = sp
		count = n
		edge = e
		speed = spd
		packet_max = pmax
		_font = UiFonts.pixel()
		queue_redraw()

	func rect() -> Rect2:
		return Rect2(panel.x - 110.0, panel.y - 24.0, edge - panel.x + 120.0, spacing * float(count) + 48.0)

	func plug(i: int) -> Vector2:
		return panel + Vector2(0.0, float(i) * spacing)

	## A spark sent down slot `i`: it runs out along the line.
	func fly(i: int) -> void:
		_flights.append({ "slot": i, "t": 0.0 })

	func _process(delta: float) -> void:
		for f in _flights:
			f["t"] = float(f["t"]) + delta
		_flights = _flights.filter(func(f) -> bool: return float(f["t"]) < 3.2)
		var vis := ViewCull.visible_world_rect(self, 20.0)
		if not vis.has_area() or vis.intersects(rect()):
			queue_redraw()

	func _draw() -> void:
		var t := float(Net.server_unix_ms()) / 1000.0
		var length := edge - panel.x - 8.0
		# the panel: a tall bracket of light with a socket for every line
		var top := panel + Vector2(0, -16)
		var bottom := plug(count - 1) + Vector2(0, 16)
		draw_rect(Rect2(top + Vector2(-7, 0), Vector2(14, bottom.y - top.y)), Color(0.03, 0.02, 0.08, 0.9))
		draw_rect(Rect2(top + Vector2(-7, 0), Vector2(14, bottom.y - top.y)), Color(CYAN.r, CYAN.g, CYAN.b, 0.8), false, 1.0)
		for i in count:
			var p := plug(i)
			if i >= slots.size():
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(CYAN.r, CYAN.g, CYAN.b, 0.25), false, 1.0)
				continue
			var s: Dictionary = slots[i]
			var col: Color = s["accent"]
			var b := float(bright.get(String(s["slug"]), 0.0))
			var start := p + Vector2(8, 0)
			var end := Vector2(edge, p.y)
			# the line itself: faint at rest, burning with sparks in it
			if b > 0.0:
				draw_line(start, end, Color(col.r, col.g, col.b, 0.10 + 0.22 * b), 6.0)
			draw_line(start, end, Color(col.r, col.g, col.b, 0.42 + 0.5 * b), 1.0 + b)
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), col)
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.9))
			# a packet out for every person there now
			for d in OhMachine.packets(int(s["players"]), t, length, speed, packet_max, i):
				var x := start.x + float(d)
				var fade := clampf((edge - x) / 40.0, 0.0, 1.0)
				draw_rect(Rect2(Vector2(x - 2, p.y - 1), Vector2(4, 2)), Color(1, 1, 1, 0.9 * fade))
			if _font != null:
				var label := String(s["name"]).to_upper()
				var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
				draw_string(_font, p + Vector2(-12.0 - w, 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(col.r, col.g, col.b, 0.85))
		for f in _flights:
			var i := int(f["slot"])
			if i < 0 or i >= slots.size():
				continue
			var k := float(f["t"]) / 3.2
			var p := plug(i) + Vector2(8 + (edge - panel.x - 8.0) * (k * k * 0.6 + k * 0.4), 0)
			var col: Color = slots[i]["accent"]
			draw_circle(p, 7.0 * (1.0 - k) + 2.0, Color(col.r, col.g, col.b, 0.25))
			ItemIcon.draw_spark(self, p, 0.6, Color(1.0, 0.96, 0.82), 1.0 - k * 0.6)


## The Draft's frame and today's picture on the terminal's little screen; a kept picture lifting off the floor.
class DraftView extends Node2D:
	var origin := Vector2.ZERO
	var cell := 32.0
	var cols := 12
	var rows := 8
	var screen := Vector2.ZERO          # where today's picture is shown
	var picture: Array = []             # rows of "X" / "."
	var _kept: Array = []               # [Vector2i] cells lifting away
	var _kept_t := -1.0
	var _font: Font = null

	func setup(o: Vector2, c: float, nc: int, nr: int, scr: Vector2) -> void:
		origin = o
		cell = c
		cols = nc
		rows = nr
		screen = scr
		_font = UiFonts.pixel()
		set_process(false)
		queue_redraw()

	func set_picture(p: Array) -> void:
		picture = p
		queue_redraw()

	## The machine took a picture off the floor: its cells lift and fade.
	func lift(cells: Array) -> void:
		_kept = cells
		_kept_t = 0.0
		set_process(true)

	func lifting() -> bool:
		return _kept_t >= 0.0

	func _process(delta: float) -> void:
		_kept_t += delta
		if _kept_t > 2.2:
			_kept_t = -1.0
			_kept = []
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(origin, Vector2(cols, rows) * cell)
		draw_rect(r.grow(3.0), Color(WHITE.r, WHITE.g, WHITE.b, 0.55), false, 1.0)
		for c in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			var cc: Vector2 = c
			draw_rect(Rect2(cc - Vector2(5, 5), Vector2(10, 10)), Color(WHITE.r, WHITE.g, WHITE.b, 0.8), false, 1.0)
		if _font != null:
			draw_string(_font, r.position + Vector2(0, -8), "THE DRAFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(WHITE.r, WHITE.g, WHITE.b, 0.7))
		# today's picture on the terminal's screen
		if not picture.is_empty():
			var h := picture.size()
			var w := String(picture[0]).length()
			var px := 4.0
			var box := Rect2(screen - Vector2(w * px * 0.5 + 3, h * px + 6), Vector2(w * px + 6, h * px + 6))
			draw_rect(box, Color(0.03, 0.02, 0.08, 0.92))
			draw_rect(box, Color(CYAN.r, CYAN.g, CYAN.b, 0.8), false, 1.0)
			for y in h:
				var line := String(picture[y])
				for x in w:
					var q := Rect2(box.position + Vector2(3 + x * px, 3 + y * px), Vector2(px - 1, px - 1))
					if line[x] == "X":
						draw_rect(q, PERSON)
					else:
						draw_rect(q, Color(CYAN.r, CYAN.g, CYAN.b, 0.12))
		# a kept picture: white, lifting away
		if _kept_t >= 0.0:
			var k := _kept_t / 2.2
			var flash := 1.0 - k
			for c in _kept:
				var ci: Vector2i = c
				var q := Rect2(origin + Vector2(ci) * cell + Vector2(2, 2 - 26.0 * k * k), Vector2(cell - 4, cell - 4))
				var fill := PERSON.lerp(Color(1, 1, 1), 0.35 + 0.5 * flash)
				draw_rect(q, Color(fill.r, fill.g, fill.b, 0.8 * flash))
				draw_rect(q.grow(2.0), Color(PERSON.r, PERSON.g, PERSON.b, 0.6 * flash), false, 1.0)


## The pulse that climbs the clock's beam before each breath.
class ClockPulse extends Node2D:
	var base := Vector2.ZERO
	var height := 150.0
	var rise := 1.6
	var age := -1.0           # seconds into the breath while the pulse climbs (-1: none)

	func set_age(a: float) -> void:
		var was := age
		age = a if a >= 0.0 and a < rise + 0.4 else -1.0
		if age >= 0.0 or was >= 0.0:
			queue_redraw()

	func _draw() -> void:
		if age < 0.0:
			return
		var k := clampf(age / rise, 0.0, 1.0)
		var top := base + Vector2(0, -height)
		var fade := 1.0 - clampf((age - rise) / 0.4, 0.0, 1.0)
		draw_line(base, top, Color(CYAN.r, CYAN.g, CYAN.b, 0.35 * fade), 1.0)
		var p := base.lerp(top, k * k)
		draw_circle(p, 5.0, Color(1, 1, 1, 0.25 * fade))
		draw_circle(p, 2.0, Color(1, 1, 1, 0.95 * fade))
