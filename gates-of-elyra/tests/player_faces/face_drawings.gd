class_name FaceDrawings
extends RefCounted
## THE PLAYERS' FACES in the smooth styles, as drawings: every eye, mouth and the rest a look may ask for (PlayerFace says
## which column is which). Not part of the running game: tests/bake_player_faces.gd draws them into
## assets/rig3d/player_faces.png, and the game sets those on the 3D model's head. To change a face, or add one, draw it here
## and bake again. (Pixel's faces are stamps, in data/rig3d/player.json.)
##
## In head units: the head's middle is 0,0 and its radius 100, x to our right and y down. A face from the side looks right.

const LINES_BOLDER := 1.8
const EYES_BIGGER := 1.35
const IRIS := "#2a2030"
const SCREEN := "#7ff0e0"         # what a robot's face is lit in


## Draws one of PlayerFace's columns, from the front or the side, and returns its middle.
static func draw(one: FaceCanvas, side: bool, col: int) -> Vector2:
	var middle := _draw(one, side, col)
	_bolder(one, col)
	return middle


static func _draw(one: FaceCanvas, side: bool, col: int) -> Vector2:
	if col < PlayerFace.MOUTH:
		var eyes: String = PlayerFace.EYES[col / 2]
		var high := PlayerFace.eye_middle(eyes)
		if side:
			if eyes == "screen" and col % 2 == 0:
				one.blob(FacePath.oval(0.0, 0.0, 9.0, 12.0), SCREEN)
			elif eyes == "screen_shut" and col % 2 == 0:
				one.stroke(FacePath.parse("M-8,0 L8,0"), SCREEN, 4.0)
			if eyes.begins_with("screen"):
				return Vector2.ZERO
			if col % 2 == 0:
				_side_eye(one, drawn_as(one.style, eyes))
			return Vector2(0, high - 4.0)
		var s := 1.0 if col % 2 == 0 else -1.0             # their left eye is on our right
		_eye(one, drawn_as(one.style, eyes), s)
		return Vector2(38.0 * s, high)
	if col < PlayerFace.BLUSH:
		var mouth: String = PlayerFace.MOUTHS[col - PlayerFace.MOUTH]
		if mouth.begins_with("dino"):                      # along its snout
			if side:
				one.stroke(FacePath.parse("M-28,1 Q2,9 28,-9"))
				if mouth == "dino_fang":
					one.shape(FacePath.parse("M2,5 L6,15 L10,4 Z"), "#fff", 2.0)
			return Vector2.ZERO
		if not side:
			_mouth(one, mouth)
			return Vector2(0, 46)
		if mouth == "screen":
			one.stroke(FacePath.parse("M-10,-2 Q0,6 10,-2"), SCREEN, 4.0)
			return Vector2.ZERO
		_side_mouth(one, mouth)
		return Vector2(0, 50)
	if col == PlayerFace.BLUSH:
		one.blob(FacePath.oval(0, 0, 16 if side else 18, 9 if side else 10), "#ef8f7e", 0.45)
	elif col >= PlayerFace.GLASSES:                        # their black takes the look's colour; the glass is a little white
		if col == PlayerFace.GLASSES + 2:
			if not side:
				one.stroke(FacePath.parse("M20,-2 L-20,-4"), "#000000")
		elif not side:
			var s := 1.0 if col == PlayerFace.GLASSES else -1.0
			one.blob(FacePath.oval(5.0 * s, 0, 24, 22), "#fff", 0.18)
			one.stroke(FacePath.oval(5.0 * s, 0, 24, 22), "#000000")
			one.stroke(FacePath.parse("M%f,-4 Q%f,-6 %f,-7" % [-19.0 * s, -26.0 * s, -33.0 * s]), "#000000")
		elif col == PlayerFace.GLASSES:
			one.blob(FacePath.oval(0, 0, 16, 20), "#fff", 0.18)
			one.stroke(FacePath.oval(0, 0, 16, 20), "#000000")
		else:
			one.stroke(FacePath.parse("M28,2 L-28,-2"), "#000000")
	elif col < PlayerFace.NOSE:                            # a cheek's freckles, and the nose: only their shape matters
		var out := 1.0 if col == PlayerFace.FRECKLES else -1.0
		for f: Vector2 in ([Vector2(-6, -6), Vector2(4, 2), Vector2(-10, 4)] if side else [Vector2(2, -6), Vector2(-8, 2), Vector2(8, 4)]):
			if not side or out > 0.0:
				one.blob(FacePath.oval(f.x * (1.0 if side else out), f.y, 2.6, 2.6), "#000000", 0.8)
	elif col == PlayerFace.NOSTRILS:
		for x: float in ([0.0] if side else [-12.0, 12.0]):
			one.blob(FacePath.oval(x, 0.0, 4.0, 3.0), "#000000")
	elif not side:
		one.stroke(FacePath.parse("M2,24 Q8,34 0,36"), "#000000", 3.0)
		return Vector2(3, 30)
	return Vector2.ZERO


## Which drawing a style uses for the eyes a look asks for (Inked's round eyes are comic ones).
static func drawn_as(style: Dictionary, eyes: String) -> String:
	return (style.get("eyes", {}) as Dictionary).get(eyes, eyes)


## An eye from the front; s: 1 their left (on our right), -1 their right.
static func _eye(p: FaceCanvas, eyes: String, s: float) -> void:
	var x := s * 38.0
	match eyes:
		"round":
			p.blob(FacePath.oval(x, 12.0, 13.0, 17.0), IRIS)
			p.blob(FacePath.oval(x + 4.0, 5.0, 5.0, 5.0), "#fff")
			p.blob(FacePath.oval(x - 4.0, 19.0, 2.4, 2.4), "#fff", 0.8)
			p.stroke(FacePath.new().m(x - 14.0, 2.0).q(x, -10.0, x + 14.0, 0.0), FaceCanvas.LINE, 4.0)
		"dot":
			p.blob(FacePath.oval(x, 14.0, 8.0, 10.0), IRIS)
			p.blob(FacePath.oval(x + 3.0, 10.0, 2.8, 3.2), "#fff")
		"calm":
			p.blob(FacePath.oval(x, 14.0, 6.0, 8.0), IRIS)
			p.blob(FacePath.oval(x + 2.0, 11.0, 2.0, 2.4), "#fff")
			p.stroke(FacePath.new().m(x - 10.0, 2.0).q(x, -4.0, x + 10.0, 2.0), FaceCanvas.LINE, 3.0)
		"happy":
			p.stroke(FacePath.new().m(x - 12.0, 16.0).q(x, 4.0, x + 12.0, 16.0), FaceCanvas.LINE, 4.5)
		"big":
			p.blob(FacePath.new().m(x - s * 30.0, 0.0).c(x - s * 30.0, -26.0, x + s * 20.0, -30.0, x + s * 28.0, -4.0)
					.c(x + s * 32.0, 20.0, x, 34.0, x - s * 16.0, 28.0)
					.c(x - s * 28.0, 22.0, x - s * 30.0, 12.0, x - s * 30.0, 0.0).z(), IRIS)
			p.blob(FacePath.oval(x + s * 4.0, -8.0, 8.0, 7.0), "#fff")
			p.blob(FacePath.oval(x - s * 10.0, 16.0, 3.0, 3.0), "#fff", 0.8)
		"comic":
			p.shape(FacePath.oval(x, 10.0, 17.0, 21.0), "#ffffff", 3.0)
			p.blob(FacePath.oval(x + s * 3.0, 14.0, 9.0, 12.0), IRIS)
			p.blob(FacePath.oval(x + s * 3.0 + 3.0, 9.0, 3.0, 3.5), "#fff")
		"screen":
			p.blob(FacePath.oval(x, 8.0, 12.0, 14.0), SCREEN)
			p.blob(FacePath.oval(x, 8.0, 7.0, 9.0), "#e6fffb")
		"shut":      # asleep (lying down): a closed lid
			p.stroke(FacePath.new().m(x - 12.0, 14.0).q(x, 22.0, x + 12.0, 14.0), FaceCanvas.LINE, 4.0)
		"screen_shut":
			p.stroke(FacePath.new().m(x - 10.0, 10.0).l(x + 10.0, 10.0), SCREEN, 4.0)


## The one eye you see from the side.
static func _side_eye(p: FaceCanvas, eyes: String) -> void:
	match eyes:
		"round":
			p.blob(FacePath.oval(0.0, 8.0, 9.0, 16.0), IRIS)
			p.blob(FacePath.oval(3.0, 1.0, 4.0, 5.0), "#fff")
			p.stroke(FacePath.parse("M-10,-4 Q2,-12 12,-4"), FaceCanvas.LINE, 4.0)
		"dot":
			p.blob(FacePath.oval(0.0, 10.0, 6.0, 9.0), IRIS)
			p.blob(FacePath.oval(2.0, 6.0, 2.4, 3.0), "#fff")
		"calm":
			p.blob(FacePath.oval(0.0, 10.0, 4.5, 7.0), IRIS)
			p.stroke(FacePath.parse("M-8,0 Q0,-5 8,0"), FaceCanvas.LINE, 3.0)
		"happy":
			p.stroke(FacePath.parse("M-9,12 Q0,2 9,12"), FaceCanvas.LINE, 4.5)
		"big":
			p.blob(FacePath.parse("M-14,0 C-14,-26 20,-30 22,-4 C24,20 0,34 -8,26 C-14,20 -14,10 -14,0 Z"), IRIS)
			p.blob(FacePath.oval(6.0, -8.0, 6.0, 6.0), "#fff")
		"comic":
			p.shape(FacePath.oval(0.0, 6.0, 12.0, 19.0), "#fff", 3.0)
			p.blob(FacePath.oval(4.0, 10.0, 7.0, 11.0), IRIS)
		"shut":
			p.stroke(FacePath.parse("M-9,8 Q0,15 9,8"), FaceCanvas.LINE, 4.0)


static func _mouth(p: FaceCanvas, mouth: String) -> void:
	match mouth:
		"smile":
			p.stroke(FacePath.parse("M-12,46 Q0,56 12,46"))
		"open":
			p.shape(FacePath.parse("M-14,44 Q0,46 14,44 Q12,64 0,64 Q-12,64 -14,44 Z"), "#8a3a3a", 3.0,
					FacePath.parse("M-8,58 Q0,52 8,58 Q0,66 -8,58 Z"), "#e8807a")
		"cat":
			p.stroke(FacePath.parse("M-16,46 Q-8,54 0,46 Q8,54 16,46"))
		"flat":
			p.stroke(FacePath.parse("M-10,50 L10,50"))
		"fang":
			p.stroke(FacePath.parse("M-18,44 Q0,58 18,44"))
			p.shape(FacePath.parse("M6,48 L10,58 L14,46 Z"), "#fff", 2.0)
		"screen":
			p.stroke(FacePath.parse("M-16,46 Q0,56 16,46"), SCREEN, 4.0)


static func _side_mouth(p: FaceCanvas, mouth: String) -> void:
	if mouth == "open":
		p.shape(FacePath.parse("M-8,48 Q4,48 12,46 Q8,64 0,62 Q-6,60 -8,48 Z"), "#8a3a3a", 3.0)
	elif mouth == "flat":
		p.stroke(FacePath.parse("M-6,52 L8,52"))
	else:
		p.stroke(FacePath.parse("M-8,50 Q0,58 10,48"))
		if mouth == "fang":
			p.shape(FacePath.parse("M0,53 L3,62 L6,52 Z"), "#fff", 2.0)


## The game shows a face about thirty pixels across, and a smile's line is half a pixel wide there: shrunk smoothly it would
## all but fade away. So lines on their own (mouths, shut eyes, brows) are drawn thicker than written above, and the small
## eyes bigger. The outline of something filled in stays as it is.
static func _bolder(one: FaceCanvas, col: int) -> void:
	var solid := {}
	for s in one.shapes:
		if s.filled:
			solid[s.path] = true
	for s in one.shapes:
		if s.stroked and not solid.has(s.path):
			s.width *= LINES_BOLDER
	if col < PlayerFace.MOUTH and drawn_as(one.style, PlayerFace.EYES[col / 2]) in ["dot", "calm"]:
		var fills := one.shapes.filter(func(x: FaceShape) -> bool: return x.filled)
		var sum := Vector2.ZERO
		for s: FaceShape in fills:
			sum += s.xf * _middle(s)
		var mid: Vector2 = sum / maxi(fills.size(), 1)
		for s: FaceShape in fills:
			s.xf = Transform2D(0.0, Vector2.ONE * EYES_BIGGER, 0.0, mid * (1.0 - EYES_BIGGER)) * s.xf


static func _middle(s: FaceShape) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for sub in FacePainter.new().flatten(s.path, Transform2D.IDENTITY):
		for q in sub[0]:
			sum += q
			n += 1
	return sum / maxi(n, 1)
