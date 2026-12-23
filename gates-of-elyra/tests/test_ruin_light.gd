class_name TestRuinLight
## The test Gallery's rules (ruin_light/gallery_room.gd): the room's units and the screen agree, nobody ends up inside a pillar, and a
## companion sent across the room gets there.

const Room := preload("res://ruin_light/gallery_room.gd")


static func run_all() -> int:
	var fails := 0
	print("TestRuinLight")
	fails += _check("a place on the floor goes to the screen and back", Room.to_room(Room.to_px(Vector2(3.2, -4.1))).distance_to(Vector2(3.2, -4.1)) < 0.001)
	fails += _check("higher up is higher on the screen", Room.to_px(Vector2.ZERO, 1.0).y < Room.to_px(Vector2.ZERO).y)
	fails += _check("every post says how far to keep off", Room.POSTS.size() == Room.KEEP.size())
	fails += _check("open floor moves nobody", Room.settle(Vector2(1.0, -5.0)) == Vector2(1.0, -5.0))
	var clear := true
	for i in 400:
		var p := Room.settle(Vector2(lerpf(-14, 14, float(i % 20) / 19.0), lerpf(-14, 8, float(i / 20) / 19.0)))
		clear = clear and p.x >= Room.MIN.x and p.x <= Room.MAX.x and p.y >= Room.MIN.y and p.y <= Room.MAX.y
		for k in [0, 1, 2, 3, 4]:
			clear = clear and p.distance_to(Vector2(Room.POSTS[k].x, Room.POSTS[k].y)) > Room.KEEP[k]
	fails += _check("wherever you try to stand, you're in the room and clear of the pillars", clear)
	var ends := [Vector2(-9.5, -9.5), Vector2(10.5, 3.6), Vector2(-9.8, 1.0), Vector2(9.8, -9.5), Vector2(0.9, 3.9), Vector2(0.9, -3.0), Vector2(6.7, -9.6), Vector2(6.7, 3.8)]
	var lost := 0
	for a: Vector2 in ends:
		for b: Vector2 in ends:
			var p := a
			for n in 600:
				p = Room.steer(p, b, 4.5 / 60.0)
			if p.distance_to(b) > 0.35:
				lost += 1
				print("    lost from ", a, " to ", b, " at ", p)
	fails += _check("a companion sent across the room gets there", lost == 0)
	return fails


static func _check(what: String, ok: bool) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	return 0 if ok else 1
