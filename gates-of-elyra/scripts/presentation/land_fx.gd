class_name LandFx
extends RefCounted
## The small things the net, the hammer and the spade leave in the world: a puff of chips or soil, the ring of a tap, a hole
## that fills itself back in, a pale scar on a worked rock, and their two little sounds. Each node draws only while it moves
## (the scar and the hole hardly at all) and takes itself away when it's done.


## A sound at a place, following the Sound slider (as Dozewood's chimes do).
static func sound(parent: Node2D, stream: String, at: Vector2, db: float, pitch := 1.0) -> void:
	# (by path, so a headless test can name this class before the autoloads exist)
	var music := parent.get_node_or_null("/root/Music")
	var level: float = db + (float(music.sound_offset_db()) if music != null else 0.0)
	if level <= -60.0 or not ResourceLoader.exists(stream):
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = load(stream)
	p.position = at
	p.volume_db = level
	p.pitch_scale = pitch
	p.max_distance = 600.0
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.play()


## Chips of stone, or crumbs of soil, thrown up and falling.
static func puff(parent: Node2D, at: Vector2, colour: Color, n: int, lift: float) -> void:
	var f := Puff.new()
	f.position = at
	f.colour = colour
	for i in n:
		f.bits.append([Vector2(randf_range(-26.0, 26.0), randf_range(-lift, -lift * 0.4)), randf_range(1.0, 2.4)])
	parent.add_child(f)


static func ring(parent: Node2D, ground: Vector2, up: Vector2, seconds: float, bright: bool) -> void:
	var r := Ring.new()
	r.position = ground
	r.up = up - ground
	r.seconds = seconds
	r.bright = bright
	parent.add_child(r)


static func hole(parent: Node2D, at: Vector2, seconds: float) -> void:
	var h := Hole.new()
	h.position = at + Vector2(0, -6)   # (sorted a little behind, so whoever dug it stands over it)
	h.seconds = seconds
	parent.add_child(h)


class Puff extends Node2D:
	var colour := Color.GRAY
	var bits: Array = []      # [velocity, size]
	var age := 0.0

	func _init() -> void:
		set_meta("no_shadow", true)

	func _process(delta: float) -> void:
		age += delta
		if age > 0.6:
			queue_free()
		else:
			queue_redraw()

	func _draw() -> void:
		for b in bits:
			var v: Vector2 = b[0]
			var p := v * age + Vector2(0, 160.0 * age * age)
			var s: float = b[1]
			draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(colour, 1.0 - age / 0.6))


class Ring extends Node2D:
	var up := Vector2.ZERO
	var seconds := 0.9
	var bright := false
	var age := 0.0

	func _init() -> void:
		set_meta("no_shadow", true)

	func _process(delta: float) -> void:
		age += delta
		if age >= seconds:
			queue_free()
		else:
			queue_redraw()

	func _draw() -> void:
		var k := age / seconds
		var c := Color(1.0, 0.93, 0.66) if bright else Color(0.93, 0.95, 1.0)
		draw_arc(up, 3.0 + 14.0 * ease(k, 0.55), 0.0, TAU, 28, Color(0.1, 0.1, 0.15, 0.35 * (1.0 - k)), 2.4)
		draw_arc(up, 3.0 + 14.0 * ease(k, 0.55), 0.0, TAU, 28, Color(c, 0.95 * (1.0 - k)), 1.2)


class Hole extends Node2D:
	var seconds := 60.0
	var age := 0.0
	var _drawn := 0.0

	func _init() -> void:
		set_meta("no_shadow", true)

	func _process(delta: float) -> void:
		age += delta
		if age >= seconds:
			queue_free()
		elif age - _drawn > 1.0:     # it fills so slowly that once a second is plenty
			_drawn = age
			queue_redraw()

	func _draw() -> void:
		var a := clampf((seconds - age) / (seconds * 0.5), 0.0, 1.0)
		var at := Vector2(0, 6)
		draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 8.0, Color(0.55, 0.39, 0.27, 0.9 * a))
		draw_circle(Vector2(0, -0.5), 5.5, Color(0.2, 0.13, 0.12, 0.9 * a))
		draw_set_transform(Vector2.ZERO)
		for p in [Vector2(-9, 1), Vector2(8, 3), Vector2(6, -4), Vector2(-6, 5), Vector2(11, 0)]:
			draw_rect(Rect2(at + p - Vector2(1, 1), Vector2(2.5, 2)), Color(0.62, 0.45, 0.3, a))


class Scar extends Node2D:
	var lift := 9.0

	func _init() -> void:
		set_meta("no_shadow", true)

	func _draw() -> void:
		var pale := Color(0.96, 0.94, 0.88, 0.85)
		var dark := Color(0.16, 0.13, 0.17, 0.6)
		var o := Vector2(0, -lift)
		for line in [[Vector2(-4, -3), Vector2(-1, 0), Vector2(-2, 4)], [Vector2(-1, 0), Vector2(4, 1)], [Vector2(2, -4), Vector2(1, -1)]]:
			var pts := PackedVector2Array()
			for p: Vector2 in line:
				pts.append(o + p)
			draw_polyline(Transform2D(0.0, Vector2(0.8, 0.8)) * pts, dark, 1.0)
			draw_polyline(pts, pale, 1.0)
		for p in [Vector2(-7, lift - 1), Vector2(6, lift + 1), Vector2(9, lift - 2)]:
			draw_rect(Rect2(o + p, Vector2(2, 1.5)), pale)
