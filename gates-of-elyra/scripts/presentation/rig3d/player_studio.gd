class_name PlayerStudio
extends Node
## Draws people from the player's 3D model, a pose at a time, into their sprite sheets (PlayerSheets decides whose and when;
## docs/player-3d-look-plan.md, step 3). There's one studio, used for everyone, and a second while there are panels to draw
## large pictures for (one person at a time, several times as finely: `fine`).
##
## One SHOT is one pose from every direction at once. The model stands on five places side by side in one long offscreen
## picture (a STRIP), each copy turned its own way. They share one skeleton, so the pose is worked out once. Then, all on the
## graphics chip:
##   1. the strip, at four times a sheet's size, as FACTS: which part each texel is, how far away, in shade or not
##      (rig3d_person_code)
##   2. the smooth styles: the facts painted (rig3d_person_paint). Pixel: voted down to pixels, and its eyes and mouth placed
##      (rig3d_person_vote, rig3d_person_stamp)
##   3. shrunk, or finished, straight into the player's own sheet (rig3d_person_shrink, rig3d_person_pixel)
##
## A LIT sheet ("lit" for a style: the Ruin, painted by light) has no shading of its own. Its top half is the person's plain
## colours and drawn face, in the proportions of their own style; its bottom half, which way each bit of them faces, seen by a
## second camera (_turn_vp). LitFigure lights them from those.
##
## A PAPER sheet ("paper" for a style: Lanternfold) is a jointed puppet: the same parts as flat cut pieces, pinned at the joints.
##
## A PILLOW sheet ("pillow": Dozewood) is a stuffed doll: the same person plumped up, every part a small cushion, and a second half like a
## lit sheet's for the world's lamps to light.
##
## An AGLOW sheet ("aglow": Nocthollow) is a lit sheet that also says which bits are skin, hair and cloth (assets/glow_actor.gdshader).
##
## A viewport (an offscreen picture) draws only when asked to. Godot draws the ones inside another first, and the rest in the
## order they were made; the strip is made before any sheet, so a whole shot is done within the frame that asked for it and
## nothing is ever read back to the CPU.

const K := 4                                              # strip texels a sheet pixel
const PLACES := 5
const PX_PER_UNIT := 32.0                                 # the Blender convention
const FPS := 24.0                                         # Blender's frame rate
const UNIT := 40.0 / 580.0 / PX_PER_UNIT                  # one of the units the player was measured in (580 to a 40 px cell), in the model's
const HEAD := Vector3(0.0, 284.7 * 1.06, 4.0) * UNIT      # the middle of the head at rest (elyra_player.py: HEAD)
const MODEL := "res://assets/rig3d/player.glb"
const FACES := "res://assets/rig3d/player_faces.png"      # the smooth styles' drawn faces (tests/bake_player_faces.gd)
const PALM := Vector3(0.0, 0.05, 0.0)                     # where a hand closes on something, along its own bone
const HEAD_TALL := 74.0                                   # from the middle of a head to its top, in those units
const FACE_US := 14.0                                     # degrees the drawn face is turned back toward us on a diagonal
const FACE_LIFT := 14.0                                   # and how much higher it sits, for being seen from above
const PARTS := 40                                         # the shaders' tables
const STAMPS := 6                                         # the model's own marks: two cheeks, the nose, the mouth, two eyes
const STAMP_INKS := 12                                    # how many colours they may use, and none
const ROBOT_FRONT := 94.0                                 # how far a robot's flat screens stand from the middle of its head
const EYE_SHAPES := 24                                    # the eyes' first shape: four stamps before them, six shapes each
const STAMP_CELL := 8                                     # room for one stamp's pixels, in the picture of them all

const SKIN := ["skin", "hand", "ear", "ear_in", "bare", "blush_l", "blush_r", "nose", "mouth", "eye_l", "eye_r", "dark", "mask"]
const HAIR := ["hair", "knot", "beard", "tuft"]

const LINE := Color("#33251f")
const INK := Color("#141014")
const DARK_TO := Color("#3b2647")
const LIGHT_TO := Color("#fff4d8")
const PAPER := Color("#b9ab96")
const CARD := Color("#2b1626")            # a paper puppet's backing
const PAPER_DARK := Color("#7a4a78")      # what black paper looks like with a lantern behind it
const PIN_UNDER := {"upper_arm": 0.03, "thigh": 0.10}      # how far along each limb its pin is

var _live: Dictionary                # data/rig3d/player.json, "sheets"
var _tones: Dictionary               # ...and "tones": the Pixel style's parts
var _hats: Dictionary                # ...and "hat_tall": how far each hat stands over a head
var _names: Array = []               # a part's number, less one -> its name; the stamps last
var _stamp_at := {}                  # per kind, per stamp: [its bone, its middle in that bone's own space], or null
var _fine := 0                       # sheet pixels a game pixel
var _places_n := PLACES
var _cell := Vector2i(64, 88)        # a sheet's picture, in its own pixels
var _elev := 0.0
var _figure: PlayerBody
var _from: Skeleton3D
var _anims: AnimationPlayer
var _places: Array[Node3D] = []      # each holds a copy of everything there is to wear
var _pieces: Array[MeshInstance3D] = []    # ...all of it: the body, and every choice of hair, ears and clothes (PlayerBody.worn)
var _coats: Array[ShaderMaterial] = []     # what every bit of it is drawn with
var _room := 0                       # how wide a picture they were last told, in cells
var _marks: Array[ShaderMaterial] = []     # the model's own eyes, mouth and blush
var _stances := {}                   # "run 3" -> PlayerBody.Stance
var _head_at: Vector3                # the middle of the head, in the head bone's own space
var _head_rest: Basis
var _code_vp: SubViewport
var _paint_vp: SubViewport
var _turn_vp: SubViewport            # which way they face, for a lit sheet: made for the first of them
var _vote_vp: SubViewport
var _stamp_vp: SubViewport
var _paint: ShaderMaterial
var _vote: ShaderMaterial
var _stamp: ShaderMaterial
var _inks: Array = []                # Pixel's stamps: the colours their letters stand for,
var _stamp_shapes := {}              # "round 0" -> its size and which it is, in
var _stamp_drawn: ImageTexture       # ...the picture of them all
var _rims := {}                      # ...and its glasses, by how wide the eye they go round is: [size and which it is, the eye's middle]
var _rim_row := 2                    # which of a rim's rows the bridge and the arm are on,
var _rim_arm := 6                    # ...and how long the arm is
var _sewn: Array = []                # which parts are sewn to which: everyone's, and a robot's, whose screen has a line round it
var _pixel_now := -1
var _stuffed := false                # plumped up, for a pillow sheet
var _told := false                   # ...and whether they say what they are made of ("aglow" sheets)
var _part_of := {}                   # each coat's part
var _dressed_for: Ink
var _bodied_for: Ink


## Everything about one look in one style that the shaders are told: worked out once a sheet.
class Ink extends RefCounted:
	var look := {}
	var style := {}
	var name := ""
	var pixel := false
	var lit := false
	var paper := false
	var pillow := false
	var aglow := false
	var head_k := 1.0
	var high_k := 1.0
	var fill := PackedVector4Array()
	var dark := PackedVector4Array()
	var line := PackedVector4Array()
	var shapes := PackedVector4Array()         # Pixel: per stamp, per width, open then shut: how wide, how tall, which one (0: none)
	var stamp_inks := PackedVector4Array()
	var rims := PackedVector4Array()           # Pixel: the rim round each of an eye's shapes: how wide, how tall, which one, and where
	var stamp := PackedVector4Array()          # Pixel: per part: how wide and tall it's stamped, on which part, and 1 if it is
	var takes := PackedFloat32Array()          # the smooth styles: per part, what may be drawn on it (PlayerFace.takes)
	var glow := Vector4(1, 1, 1, -1)

	## Is there a second half to its sheet, saying which way each bit of them faces?
	func two_halves() -> bool:
		return lit or pillow


# ------------------------------------------------------------------ a look's colours

static func _mix(a: Color, b: Color, t: float) -> Color:
	return Color(lerpf(a.r, b.r, t), lerpf(a.g, b.g, t), lerpf(a.b, b.b, t))


## A style's colours are a little muted (mixed with paper) or a little stronger (FaceCanvas, which draws the faces, has the same rule).
static func _toned(c: Color, mute: float) -> Color:
	if mute > 0.0:
		return _mix(c, PAPER, mute)
	var mean := (c.r + c.g + c.b) / 3.0
	return Color(c.r - (c.r - mean) * mute, c.g - (c.g - mean) * mute, c.b - (c.b - mean) * mute).clamp()


## What a part takes its colour from: a look's own, or one worked out from it (or white, for something it doesn't wear).
static func _colour(look: Dictionary, from: String) -> Color:
	match from:
		"ear_in":
			if look["kind"] == "robot":              # it has no ears: the slots in its case
				return _mix(Color(String(look["skin"])), DARK_TO, 0.35)
			return Color("#f2a6a0") if look["ear"] == "cat" else _mix(Color(String(look["skin"])), DARK_TO, 0.2)
		"band":
			return _mix(Color(String(look["top_color"])), DARK_TO, 0.15)
		"seam":
			return _mix(Color(String(look["top_color"])), DARK_TO, 0.45)
		"gold":
			return Color("#f2c65a")
		"mask":
			match look["kind"]:
				"critter":
					return _mix(Color(String(look["skin"])), LIGHT_TO, 0.55)
				"robot":
					return Color("#1d2c3a")
			return Color(String(look["spots"])) if look["spots"] != "" else _mix(Color(String(look["skin"])), DARK_TO, 0.25)
		"spike":
			return Color(String(look["spots"])) if look["spots"] != "" else _mix(Color(String(look["skin"])), DARK_TO, 0.3)
		"dark":
			return Color("#3a2a2a") if look["kind"] == "critter" else LINE
		"tuft":
			return _mix(Color(String(look["skin"])), LIGHT_TO, 0.6 if look["tail"] == "fluffy" else 0.3)
		"sleeve":      # under a cape, a poncho or a waistcoat the arms are the shirt's, which is the trim's colour
			return Color(String(look["accent" if look["top"] in PlayerBody.OVER_A_SHIRT else "top_color"]))
		"hat_fold":
			return _mix(Color(String(look["hat_color"])), DARK_TO, 0.2)
		"leaf":
			return Color("#6f9a4e")
	return Color.WHITE if String(look[from]) == "" else Color(String(look[from]))


static func _vec(c: Color, a := 1.0) -> Vector4:
	return Vector4(c.r, c.g, c.b, a)


## Pixel's colours, each from the look's own: a line's is its part's, deeper. {role: Color}
static func pixel_colours(look: Dictionary) -> Dictionary:
	var out := {"white": Color.WHITE, "mouth_in": Color("#8a3a3a"), "tongue": Color("#e8807a"), "eye": Color("#2a2030"), "outline": Color("#191419"), "screen": Color("#7ff0e0"), "shoes": Color(String(look["shoes"]))}
	var skin := Color(String(look["skin"]))
	out["skin"] = skin
	out["ear_in"] = _colour(look, "ear_in")
	out["accent"] = _colour(look, "accent")
	out["skin_line"] = Color(skin.r * 0.80, skin.g * 0.70, skin.b * 0.65)
	out["freckle"] = out["skin_line"]
	out["blush"] = _mix(skin, Color("#d96a50"), 0.35)
	out["mouth"] = Color(skin.r * 0.65, skin.g * 0.45, skin.b * 0.42)
	if look["kind"] == "critter":      # on its pale muzzle
		out["mouth"] = _mix(skin, DARK_TO, 0.55)
	for role in ["band", "gold", "glasses", "dark"]:
		out[role] = _colour(look, role)
	for role in ["hair", "top", "bottom", "scarf", "beard", "mask", "spike", "horns", "antennae", "tuft", "patch", "sleeve", "hat", "hat_fold", "leaf"]:
		var c := _colour(look, "belly_color" if role == "patch" else (role + "_color" if look.has(role + "_color") else role))
		out[role] = c
		var deep := c
		deep.v *= 0.70
		deep.s = minf(1.0, deep.s * 1.04)
		out[role + "_line"] = deep
	return out


func ink(look: Dictionary, style_name: String) -> Ink:
	var k := Ink.new()
	k.look = look
	k.aglow = style_name == "aglow"
	k.lit = style_name == "lit" or k.aglow
	k.paper = style_name == "paper"
	k.pillow = style_name == "pillow"
	if k.lit or k.paper:
		style_name = String(look.get("style", "soft"))
		if style_name == "pixel":
			style_name = "soft"
	elif k.pillow:
		style_name = "button"      # everyone the same kind of doll, with button eyes
	k.name = style_name
	k.style = PlayerStyles.style(style_name)
	k.pixel = style_name == "pixel"
	for a: PackedVector4Array in [k.fill, k.dark, k.line]:
		a.resize(PARTS)
	if k.pixel:
		_pixel_ink(k)
	else:
		_smooth_ink(k)
	if k.lit:      # the world's own light shades them
		k.style = k.style.duplicate()
		# only a fine seam where one part stands clear of another, in its own colour, deeper
		k.style["line"] = not k.aglow      # (nor that, where they shine)
		k.style["lw"] = 0.6
		k.style["tint"] = 0.5
		for i in _names.size():
			k.line[i + 1] = _vec(_mix(Color(k.fill[i + 1].x, k.fill[i + 1].y, k.fill[i + 1].z), DARK_TO, 0.5))
		k.style["pattern"] = ""
		k.style["sketch"] = false
		k.dark = k.fill
		k.glow = Vector4(1, 1, 1, -1)
	elif k.pillow:
		k.dark = k.fill
		k.glow = Vector4(1, 1, 1, -1)
	elif k.paper:      # flat pieces: no shade of their own, no lines, no strokes
		k.style = k.style.duplicate()
		k.style["line"] = false
		k.style["pattern"] = ""
		k.style["sketch"] = false
		for i in _names.size():      # (paper is never quite black: light comes through it)
			var c := Color(k.fill[i + 1].x, k.fill[i + 1].y, k.fill[i + 1].z)
			c.s = minf(1.0, c.s * 1.14)
			c.v = minf(1.0, c.v * 1.06)
			k.fill[i + 1] = _vec(_mix(c, PAPER_DARK, 0.42 * clampf(1.0 - c.get_luminance() / 0.32, 0.0, 1.0)), k.fill[i + 1].w)
		k.fill[0] = _vec(CARD)
		k.dark = k.fill
		k.glow = Vector4(1, 1, 1, -1)
	return k


func _pixel_ink(k: Ink) -> void:
	var c := pixel_colours(k.look)
	k.stamp.resize(PARTS)
	for i in _names.size():
		var t: Dictionary = _tones[_names[i]]
		k.fill[i + 1] = _vec(c[t["role"]], 1.0 if int(t.get("priority", 1)) <= 1 else 0.0)
		var own := 1.0 if t.get("self_lines", false) else 0.0
		if t.has("stamp"):
			var over: int = _names.find(PlayerFace.stamped_on(_names[i], k.look)) + 1
			own = over + 1.0      # what it may be drawn on (its part number, and one)
			k.stamp[i + 1] = Vector4(float(t["stamp"][0]), float(t["stamp"][1]), over, 1.0)
		k.line[i + 1] = _vec(c[t.get("line", "outline")], own)
	k.stamp_inks.resize(STAMP_INKS)
	for i in _inks.size():
		k.stamp_inks[i + 1] = _vec(c[_inks[i]])
	k.shapes.resize(STAMPS * PlayerFace.VARIANTS * 2)
	var worn := PlayerFace.stamps(k.look)
	for s in STAMPS:
		var mark: String = _names[_names.size() - STAMPS + s]
		for shut in 2:
			var name: String = PlayerFace.stamp_shut(worn[mark], mark) if shut == 1 else worn[mark]
			for v in PlayerFace.VARIANTS:
				var n := (s * 2 + shut) * PlayerFace.VARIANTS + v
				k.shapes[n] = _stamp_shapes.get("%s %d" % [name, v], Vector4.ZERO)
				if n >= EYE_SHAPES:
					k.rims.append(_rim_round(k.shapes[n]) if k.look["glasses"] != "" else Vector4.ZERO)


## The rim that goes round an eye drawn this big: its size, which one it is, and where it starts from the eye's own left top
## corner: right and down, eight more than it is (so never negative), sixteen times the one plus the other.
func _rim_round(eye: Vector4) -> Vector4:
	var rim: Array = _rims[int(eye.x)]
	var from: Vector2 = ((Vector2(eye.x, eye.y) - rim[1]) * 0.5 + Vector2(0.5, 0.5)).floor() + Vector2(8, 8)
	return Vector4(rim[0].x, rim[0].y, rim[0].z, from.x * 16.0 + from.y)


func _smooth_ink(k: Ink) -> void:
	k.head_k = float(k.style["headk"])
	k.high_k = float(k.style["hk"])
	var mute := float(k.style.get("mute", 0.0))
	var tint: Variant = k.style.get("tint")
	var plain := INK if float(k.style.get("lw", 1.0)) > 1.2 else LINE
	k.takes.resize(PARTS)
	for i in _names.size():
		if not _live["parts"].has(_names[i]):
			continue
		var p: Dictionary = _live["parts"][_names[i]]
		var raw := _colour(k.look, p["colour"])
		k.fill[i + 1] = _vec(_toned(raw, mute), float(p["step"]))
		k.dark[i + 1] = _vec(_toned(_mix(raw, DARK_TO, float(p["darker"])), mute))
		k.line[i + 1] = _vec(_mix(raw, DARK_TO, float(tint)) if tint != null else plain)
		k.takes[i + 1] = PlayerFace.takes(_names[i], k.look)
	k.glow = _vec(_toned(_mix(Color(String(k.look["hair_color"])), LIGHT_TO, 0.16), mute), _names.find("hair") + 1.0)


# ------------------------------------------------------------------ a shot

## Draws one shot of a sheet's plan. `quad` is the sheet's own (new_quad), in its own viewport; this puts it in place and
## asks for everything to be drawn this frame. Returns where their hands are in each of its pictures: their right, their
## left, picture by picture, in game pixels from between their feet. `turned`: a lit sheet's second quad.
func shoot(ink_: Ink, shot: Dictionary, quad: ColorRect, sheet_vp: SubViewport, turned: ColorRect = null) -> PackedVector2Array:
	if _bodied_for != ink_:
		_bodied_for = ink_
		_figure.set_look(ink_.look, ink_.head_k, ink_.high_k)
	_figure.take(_stance(shot["action"], shot["frame"]))
	_stand(shot)
	if _dressed_for != ink_:
		_dressed_for = ink_
		_wear(ink_)
	var wide: int = shot["wide"]
	var tall := float(_cell.y * K)
	var cut := PackedFloat32Array([tall, tall, tall, tall, tall])
	var cuts: Dictionary = (_live["place"].get(shot["action"], {}) as Dictionary).get("cut", {})
	var facings: PackedInt32Array = shot["facings"]
	for i in facings.size():
		var up: Variant = cuts.get(PlayerSheetPlan.ROWS[facings[i]])
		if up != null:
			cut[i] = tall - float(up) * _fine * K
	for m: ShaderMaterial in ([_vote, _stamp] if ink_.pixel else [_paint]):
		m.set_shader_parameter("wide", float(wide))
		m.set_shader_parameter("cut", cut)
	if ink_.pixel:
		_place_stamps(shot, ink_.look)
		_vote_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_stamp_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_paint.set_shader_parameter("side_on", float(facings.find(PlayerSheetPlan.RIGHT)))
		_place_faces(shot, ink_)
		if ink_.paper:
			_paint.set_shader_parameter("pins", _pins(shot))
		_paint_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_code_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var size := Vector2(shot["size"] * _cell)
	quad.position = Vector2(shot["at"] * _cell)
	quad.size = size
	(quad.material as ShaderMaterial).set_shader_parameter("size", size)
	if ink_.pixel:      # lying on their back the arm of the glasses would point up or down: left out
		(quad.material as ShaderMaterial).set_shader_parameter("arm", 0.0 if shot["action"] == "lie" else float(_rim_arm))
	if turned != null:
		_turn_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		turned.position = quad.position + Vector2(0, sheet_vp.size.y / 2)
		turned.size = size
		(turned.material as ShaderMaterial).set_shader_parameter("size", size)
	sheet_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return _hands(shot)


## A paper puppet's pins: its shoulders and hips in each picture (texels), how far away, and whether each is on our side.
func _pins(shot: Dictionary) -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(PLACES * 4)
	var shift := _shift(shot)
	var towards := Vector3(0, sin(_elev), cos(_elev))
	var at: Array[Vector3] = []
	for limb: String in ["upper_arm", "thigh"]:
		for side: String in ["R", "L"]:
			at.append(_figure.bone(limb + "." + side) * Vector3(0, PIN_UNDER[limb], 0))
	var facings: PackedInt32Array = shot["facings"]
	for i in facings.size():
		var turned := Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facings[i]]))
		var from := turned * _figure.bone("chest").origin
		for j in at.size():
			var p := turned * at[j]
			var on := _on(p + shift, shot["wide"])
			out[i * 4 + j] = Vector4(on.x, on.y, 0.0, 1.0 if (p - from).dot(towards) > -0.06 else 0.0)
	return out


func _hands(shot: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var shift := _shift(shot)
	var palms: Array[Vector3] = [_figure.bone("hand.R") * PALM, _figure.bone("hand.L") * PALM]
	for facing: int in shot["facings"]:
		var turned := Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facing]))
		for p in palms:
			out.append(_from_feet(turned * p + shift))
	return out


## How high the parts of whoever was drawn last are, standing, in game pixels over their feet: for whatever is held or
## floats over them. "sit": how much lower their head is in the seated picture.
func heights(look: Dictionary = {}) -> Dictionary:
	var _hat_tall := float(_hats.get(String(look.get("hat", "")), 0.0))
	_figure.take(_stance("idle", 0))
	var middle := _figure.bone("head") * _head_at
	var r: float = HEAD_TALL * UNIT * _figure.size_of("head") * PX_PER_UNIT
	var arm := _figure.bone("upper_arm.R").origin
	var stood := _from_feet(middle).y
	_figure.take(_stance("sit", 0))
	var sat := _from_feet(_figure.bone("head") * _head_at).y - stood
	_figure.take(_stance("idle", 0))
	return {"sit": sat, "top": -stood + r + _hat_tall * UNIT * _figure.size_of("head") * PX_PER_UNIT, "shoulder": -_from_feet(arm).y, "hand": -_from_feet(_figure.bone("hand.R") * PALM).y}


## Where a point of the model is drawn, in game pixels from where they stand.
func _from_feet(p: Vector3) -> Vector2:
	return Vector2(p.x, -p.dot(_up())) * PX_PER_UNIT - Vector2(0, PlayerSheetPlan.SOLE)


## The rectangle a sheet's shots are drawn through, in its own viewport.
func new_quad(ink_: Ink) -> ColorRect:
	var q := ColorRect.new()
	var m := ShaderMaterial.new()
	if ink_.pixel:
		m.shader = load("res://assets/rig3d_person_pixel.gdshader")
		m.set_shader_parameter("voted", _vote_vp.get_texture())
		m.set_shader_parameter("stamps", _stamp_vp.get_texture())
		m.set_shader_parameter("tone", ink_.fill)
		m.set_shader_parameter("line", ink_.line)
		m.set_shader_parameter("outline", _vec(pixel_colours(ink_.look)["outline"]))
		m.set_shader_parameter("first", float(_names.size() - STAMPS + 1))
		m.set_shader_parameter("shapes", ink_.shapes)
		m.set_shader_parameter("inks", ink_.stamp_inks)
		m.set_shader_parameter("rims", ink_.rims)
		m.set_shader_parameter("rim_row", float(_rim_row))
		m.set_shader_parameter("rim_ink", _vec(_colour(ink_.look, "glasses")))
		m.set_shader_parameter("drawn", _stamp_drawn)
		var near := PackedFloat32Array()
		near.resize(PARTS)
		for i in _names.size():
			near[i + 1] = float(_tones[_names[i]].get("line_step", 0.08))
		m.set_shader_parameter("near_step", near)
		m.set_shader_parameter("picture", Vector2(_cell))
	else:
		m.shader = load("res://assets/rig3d_person_shrink.gdshader")
		m.set_shader_parameter("painted", _paint_vp.get_texture())
		m.set_shader_parameter("cell", Vector2(_cell))
	q.material = m
	return q


## ...and the one a lit sheet's bottom half is drawn through.
func new_turned_quad() -> ColorRect:
	if _turn_vp == null:
		_turn_vp = SubViewport.new()
		_turn_vp.transparent_bg = true
		_turn_vp.msaa_3d = Viewport.MSAA_DISABLED
		_turn_vp.positional_shadow_atlas_size = 0
		_turn_vp.mesh_lod_threshold = 0.0            # (always the whole model: its simpler shapes are for the 3D garden)
		_turn_vp.gui_disable_input = true
		_turn_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_turn_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		_turn_vp.size = _code_vp.size
		var cam := _camera()
		cam.cull_mask = 3
		_turn_vp.add_child(cam)
		_paint.set_shader_parameter("turned", _turn_vp.get_texture())
		_code_vp.add_child(_turn_vp)      # (inside the strip's own viewport it sees the same people, and is drawn before it)
	var q := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/rig3d_person_shrink.gdshader")
	m.set_shader_parameter("painted", _turn_vp.get_texture())
	m.set_shader_parameter("cell", Vector2(_cell))
	q.material = m
	return q


func _stance(action: String, frame: int) -> PlayerBody.Stance:
	var key := "%s %d" % [action, frame]
	if not _stances.has(key):
		_from.reset_bone_poses()
		var a := _anims.get_animation(action)
		var t := frame / FPS
		for i in a.get_track_count():
			var bone := _from.find_bone(a.track_get_path(i).get_concatenated_subnames())
			match a.track_get_type(i):
				Animation.TYPE_POSITION_3D:
					_from.set_bone_pose_position(bone, a.position_track_interpolate(i, t))
				Animation.TYPE_ROTATION_3D:
					_from.set_bone_pose_rotation(bone, a.rotation_track_interpolate(i, t))
				Animation.TYPE_SCALE_3D:
					_from.set_bone_pose_scale(bone, a.scale_track_interpolate(i, t))
		_stances[key] = _figure.stance(action.begins_with("lie"))
	return _stances[key]


## Turns each copy of the model its own way and stands it in its place in the strip; the ones not needed step out.
func _stand(shot: Dictionary) -> void:
	var facings: PackedInt32Array = shot["facings"]
	var wide: int = shot["wide"]
	var across := float(_cell.x) / _fine / PX_PER_UNIT
	var shift := _shift(shot)
	if _room != wide:
		_room = wide
		for m in _coats:
			m.set_shader_parameter("room", wide * across + absf(shift.x) * 2.0)
	for i in _places_n:
		_places[i].visible = i < facings.size()
		if i < facings.size():
			var x := ((i + 0.5) * wide - _places_n * 0.5) * across
			_places[i].transform = Transform3D(Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facings[i]])), Vector3(x, 0, 0) + shift)


## How far the model moves for its picture to sit where the game's seats expect it.
func _shift(shot: Dictionary) -> Vector3:
	var by: Array = (_live["place"].get(shot["action"], {}) as Dictionary).get("shift", [0, 0])
	return (Vector3.RIGHT * float(by[0]) - _up() * float(by[1])) / PX_PER_UNIT


func _up() -> Vector3:
	return Vector3(0, cos(_elev), -sin(_elev))


## Where a point of the model is in its own picture, in texels.
func _on(p: Vector3, wide: int) -> Vector2:
	var per := PX_PER_UNIT * _fine * K
	return Vector2(_cell.x * K * wide * 0.5 + p.x * per, (_cell.y - float(_live["foot"]) * _fine) * K - p.dot(_up()) * per)


## A direction in the picture: right, down, toward us; in texels.
func _dir(d: Vector3) -> Vector3:
	return Vector3(d.x, -d.dot(_up()), d.dot(Vector3(0, sin(_elev), cos(_elev)))) * PX_PER_UNIT * _fine * K


## Where to look for each eye, the mouth and each blush in each picture (the shader finds exactly where).
func _place_stamps(shot: Dictionary, look: Dictionary) -> void:
	var near := PackedVector4Array()
	near.resize(PLACES * STAMPS)
	var facings: PackedInt32Array = shot["facings"]
	var shift := _shift(shot)
	var marks: Array = _stamp_at[look["kind"]]
	for s in STAMPS:
		if marks[s] == null:
			continue
		var p: Vector3 = _figure.bone(marks[s][0]) * (marks[s][1] as Vector3)
		for i in facings.size():
			var at := _on(Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facings[i]])) * p + shift, shot["wide"])
			near[i * STAMPS + s] = Vector4(at.x, at.y, 16.0 if PlayerFace.stamped(_names[_names.size() - STAMPS + s], look, facings[i], shot["action"] == "lie") else 0.0, 0.0)
	_stamp.set_shader_parameter("near", near)


## Sets the drawn face on the head in each picture, turned and tipped with it (draw_face in tools/rig3d/styles.py).
func _place_faces(shot: Dictionary, ink_: Ink) -> void:
	var turn := PackedVector4Array()
	var at := PackedVector4Array()
	turn.resize(PLACES * PlayerFace.MOST)
	at.resize(PLACES * PlayerFace.MOST)
	at.fill(Vector4(0, 0, -1, -1))
	var facings: PackedInt32Array = shot["facings"]
	var head := _figure.bone("head")
	var axes := (head.basis * _head_rest.inverse()).orthonormalized()      # x their left, y up, z the way they look
	var sizes := PlayerBody.sizes(ink_.look, ink_.head_k)
	var per: float = 74.0 / 100.0 * UNIT * sizes.head      # one head unit, in the model's
	var middle := head * _head_at
	var shift := _shift(shot)
	var sheet_row := PlayerFace.STYLES.find(ink_.name) * 2
	var half := PlayerFace.TILE * 0.5
	for i in facings.size():
		var facing: int = facings[i]
		if facing > PlayerSheetPlan.RIGHT:
			continue
		var r := Basis(Vector3.UP, deg_to_rad(PlayerSheetPlan.TURN[facing]))
		var on := _on(r * middle + shift, shot["wide"])
		var left := _dir(r * axes.x * per * sizes.wide)
		var up := _dir(r * axes.y * per)
		var ahead := _dir(r * axes.z * per * sizes.wide)
		var front := ahead
		var beside := left
		if facing == 1:
			var back := deg_to_rad(FACE_US)
			var l := left * cos(back) + ahead * sin(back)
			ahead = ahead * cos(back) - left * sin(back)
			left = l
		var lift := deg_to_rad(FACE_LIFT)
		var up2 := up * cos(lift) - ahead * sin(lift)
		var ahead2 := ahead * cos(lift) + up * sin(lift)
		var n := i * PlayerFace.MOST
		for m: Array in PlayerFace.marks(ink_.look, facing, shot["lying"], ink_.style.get("nose", false)):
			var p := Vector3.ZERO
			var tx := ahead
			var ty := -up
			if m[4] == PlayerFace.FLAT:
				p = beside * m[2] - up * m[3] + front * ROBOT_FRONT
				tx = beside
			elif m[4] == PlayerFace.FLAT_SIDE:
				p = front * m[2] - up * m[3] + beside * ROBOT_FRONT * signf(beside.z)
			elif m[4] == PlayerFace.BALL:
				var z := sqrt(10000.0 - m[2] * m[2] - m[3] * m[3])
				p = left * m[2] - up2 * m[3] + ahead2 * z + ahead * m[5]
				if p.z < 0.0:
					n += 1
					continue
				tx = left - ahead2 * (m[2] / z)
				ty = -up2 - ahead2 * (m[3] / z)
			else:
				p = ahead * m[2] - up * m[3]
			# drawn for someone facing us: turned, it may get narrower but never wider
			var a := _no_wider(tx, left)
			var b := _no_wider(ty, left)
			var det := a.x * b.y - b.x * a.y
			if absf(det) > 0.0001:
				turn[n] = Vector4(b.y, -b.x, -a.y, a.x) / det
				var o := on + Vector2(p.x, p.y)
				at[n] = Vector4(half - (turn[n].x * o.x + turn[n].y * o.y), half - (turn[n].z * o.x + turn[n].w * o.y), m[0], m[1] + sheet_row)
			n += 1
	_paint.set_shader_parameter("face_turn", turn)
	_paint.set_shader_parameter("face_at", at)
	_paint.set_shader_parameter("face_lod", maxf(0.0, log(1.0 / (per * PX_PER_UNIT * _fine * K)) / log(2.0)))


static func _no_wider(t: Vector3, left: Vector3) -> Vector2:
	var v := Vector2(t.x, t.y)
	return v * minf(1.0, left.length() / maxf(v.length(), 0.0001))


## Tells the shaders about this look and style.
func _wear(k: Ink) -> void:
	if int(k.pixel) != _pixel_now:
		_pixel_now = int(k.pixel)
		for m in _marks:
			m.set_shader_parameter("hidden", 0.0 if k.pixel else 1.0)
	if k.pixel:
		_stamp.set_shader_parameter("shapes", k.shapes)
		_stamp.set_shader_parameter("stamp", k.stamp)
		_vote.set_shader_parameter("stamp", k.stamp)
		return
	var st := k.style
	var skin := Color(String(k.look["skin"]))
	var mute := float(st.get("mute", 0.0))
	_paint.set_shader_parameter("face_inks", PackedVector4Array([_vec(_toned(_mix(skin, DARK_TO, 0.4), mute)), _vec(_toned(_mix(skin, DARK_TO, 0.45), mute)),
			_vec(_toned(_colour(k.look, "glasses"), mute))]))
	_paint.set_shader_parameter("paper", 1.0 if k.paper else 0.0)
	_paint.set_shader_parameter("pillow", 1.0 if k.pillow else 0.0)
	if k.pillow != _stuffed:
		_stuffed = k.pillow
		for m in _coats:
			m.set_shader_parameter("puff", float(_live["stuffing"].get(_part_of[m], _live["stuffing"]["all"])) if k.pillow else 0.0)
	if k.aglow != _told:
		_told = k.aglow
		for m in _coats:
			var part := String(_part_of[m])
			m.set_shader_parameter("made_of", -1.0 if not k.aglow else 0.0 if part in SKIN else 0.5 if part in HAIR else 1.0)
	_paint.set_shader_parameter("takes", k.takes)
	_paint.set_shader_parameter("sewn", _sewn[1 if k.look["kind"] == "robot" else 0])
	_paint.set_shader_parameter("fill", k.fill)
	_paint.set_shader_parameter("dark", k.dark)
	_paint.set_shader_parameter("ink", k.line)
	_paint.set_shader_parameter("glow", k.glow)
	_paint.set_shader_parameter("weight", float(st.get("lw", 1.0)) if st.get("line", false) else 0.0)
	_paint.set_shader_parameter("tinted", 1.0 if st.get("tint") != null else 0.0)
	_paint.set_shader_parameter("sketch", 1.0 if st.get("sketch", false) else 0.0)
	var pattern := String(st.get("pattern", ""))
	_paint.set_shader_parameter("dots", 1.0 if pattern == "dots" else 0.0)
	_paint.set_shader_parameter("pattern_ink", Vector4.ZERO if pattern == "" else (_vec(DARK_TO, 0.38) if pattern == "hatch" else _vec(INK, 0.55)))


# ------------------------------------------------------------------ building it

func _init(places := PLACES, fine := PlayerSheetPlan.DENSITY) -> void:
	name = "PlayerStudio"
	_places_n = places
	var kind := WorldData.load_json("res://data/rig3d/player.json")
	_live = kind["sheets"]
	_tones = kind["tones"]
	_hats = kind["hat_tall"]
	_elev = deg_to_rad(float(kind["elevation"]))
	for stamps in [false, true]:
		for part in _tones:
			if (_tones[part] as Dictionary).has("stamp") == stamps:
				_names.append(part)
	_code_vp = SubViewport.new()
	_code_vp.own_world_3d = true
	_code_vp.transparent_bg = true
	_code_vp.msaa_3d = Viewport.MSAA_DISABLED
	_code_vp.positional_shadow_atlas_size = 0
	_code_vp.mesh_lod_threshold = 0.0            # (always the whole model: its simpler shapes are for the 3D garden)
	_paint_vp = _flat(Vector2i.ONE)
	_vote_vp = _flat(Vector2i.ONE)
	_stamp_vp = _flat(Vector2i(PLACES, STAMPS))
	_read_stamps(kind["stamps"], kind["rims"])
	for vp: SubViewport in [_code_vp, _paint_vp, _vote_vp, _stamp_vp]:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		vp.gui_disable_input = true
	_model()
	_paint = _pass("rig3d_person_paint", _paint_vp)
	_vote = _pass("rig3d_person_vote", _vote_vp)
	_stamp = _pass("rig3d_person_stamp", _stamp_vp)
	_tables()
	_set_fine(fine)
	_aim()
	# one inside the next: Godot draws the innermost first
	_vote_vp.add_child(_code_vp)
	_stamp_vp.add_child(_vote_vp)
	_paint_vp.add_child(_stamp_vp)
	add_child(_paint_vp)


## How finely it draws: sheet pixels a game pixel. The lines are as thick on a person however finely they're drawn.
func _set_fine(fine: int) -> void:
	_fine = fine
	_cell = Vector2i(int(_live["cell"][0]), int(_live["cell"][1])) * fine
	var strip := Vector2i(_cell.x * _places_n, _cell.y)
	_code_vp.size = strip * K
	_paint_vp.size = strip * K
	_vote_vp.size = strip
	for vp: SubViewport in [_paint_vp, _vote_vp, _stamp_vp]:
		var q := vp.get_child(0) as ColorRect
		q.size = vp.size
		(q.material as ShaderMaterial).set_shader_parameter("cell", Vector2(_cell * K))
	_paint.set_shader_parameter("pen", float(fine) / PlayerSheetPlan.DENSITY)


static func _flat(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	return vp


func _pass(shader: String, vp: SubViewport) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/%s.gdshader" % shader)
	m.set_shader_parameter("code", _code_vp.get_texture())
	var q := ColorRect.new()
	q.material = m
	vp.add_child(q)
	return m


func _aim() -> void:
	_code_vp.add_child(_camera())


func _camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.cull_mask = 1
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.1
	cam.far = 100.0
	var tall := float(_cell.y) / _fine / PX_PER_UNIT
	cam.size = tall
	var fwd := Vector3(0, -sin(_elev), -cos(_elev))
	var centre := _up() * (tall * 0.5 - float(_live["foot"]) / PX_PER_UNIT)
	cam.look_at_from_position(centre - fwd * 20.0, centre, Vector3.UP)
	return cam


## The model, five times over, on one skeleton.
func _model() -> void:
	var scene := (load(MODEL) as PackedScene).instantiate() as Node3D
	_from = scene.find_children("*", "Skeleton3D", true, false)[0]
	_anims = scene.find_children("*", "AnimationPlayer", true, false)[0]
	_anims.get_parent().remove_child(_anims)      # read by hand (_stance), never played
	_anims.owner = null
	add_child(_anims)
	_figure = PlayerBody.new(scene)
	_head_rest = _figure.flat.get_bone_rest(_from.find_bone("head")).basis
	_head_at = _figure.flat.get_bone_rest(_from.find_bone("head")).affine_inverse() * HEAD
	_code_vp.add_child(scene)
	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	for i in _places_n:
		_places.append(Node3D.new())
		_code_vp.add_child(_places[i])
	for mi: MeshInstance3D in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))      # always drawn: no working out if it's in view
		_dress(mi)
		for i in _places_n:
			var copy := mi if i == 0 else mi.duplicate() as MeshInstance3D
			if i == 0:
				mi.get_parent().remove_child(mi)
				mi.owner = null
			_places[i].add_child(copy)
			copy.skeleton = NodePath("../../" + String(_code_vp.get_path_to(_figure.flat)))
			_pieces.append(copy)
	_figure.follow(_pieces)


func _dress(mi: MeshInstance3D) -> void:
	var shader: Shader = load("res://assets/rig3d_person_code.gdshader")
	var stamps := _names.slice(-STAMPS)
	var kind := String(mi.name).trim_prefix("kind_")
	if mi.name.begins_with("kind_"):
		var none := []
		none.resize(STAMPS)
		_stamp_at[kind] = none
	for i in mi.mesh.get_surface_count():
		var part := mi.mesh.surface_get_material(i).resource_name.trim_prefix("region.")
		var m := ShaderMaterial.new()
		m.shader = shader
		_coats.append(m)
		_part_of[m] = part
		# Which part it is, as the colour it writes (rig3d_person_code): twice its number, and one more in shade. The model's own
		# marks are never in shade, so they take one each at the top, which leaves room for more parts below them.
		var number := _names.find(part) + 1
		var first := _names.size() - STAMPS + 1
		m.set_shader_parameter("part", float(number * 2 if number < first else number + first))
		var p: Dictionary = _live["parts"].get(part, {})
		var tilt := deg_to_rad(float(p.get("tilt", 15.0)))
		m.set_shader_parameter("shade_from", float(p.get("shade_from", 2.0)))
		m.set_shader_parameter("light_far", Vector2(cos(tilt), sin(tilt)))
		m.set_shader_parameter("shines", 1.0 if part == "hair" else 0.0)
		m.set_shader_parameter("limb", 1.0 if p.get("limb", false) else 0.0)
		if part in stamps:
			_marks.append(m)
			if not _stamp_at.has(kind):      # a beard's own mouth: where the head's is
				mi.set_surface_override_material(i, m)
				continue
			var bone := {"eye_l": "eye.L", "eye_r": "eye.R"}.get(part, "head") as String
			var box: AABB = RenderingServer.mesh_get_surface(mi.mesh.get_rid(), i).get("aabb", AABB())
			_stamp_at[kind][stamps.find(part)] = [bone, _figure.flat.get_bone_rest(_from.find_bone(bone)).affine_inverse() * box.get_center()]
		mi.set_surface_override_material(i, m)


## Pixel's eyes, mouths, cheeks and glasses, from their rows of letters to one small picture: each pixel says which ink, over 255.
func _read_stamps(all: Dictionary, rims: Dictionary) -> void:
	var letters := {}
	for l in all["inks"]:
		_inks.append(all["inks"][l])
		letters[l] = _inks.size()
	var img := Image.create(STAMP_CELL * PlayerFace.VARIANTS, STAMP_CELL * (all.size() + rims.size()), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	var n := 0
	for name in all:
		if all[name] is Array:
			for v in PlayerFace.VARIANTS:
				_stamp_shapes["%s %d" % [name, v]] = _draw_stamp(img, all[name][mini(v, all[name].size() - 1)], v, n, letters)
			n += 1
	_rim_row = int(rims["row"])
	_rim_arm = int(rims["arm"])
	for wide in rims:
		if rims[wide] is Dictionary:
			var eye: Array = rims[wide]["eye"]
			_rims[int(wide)] = [_draw_stamp(img, rims[wide]["rows"], 0, n, letters), Vector2(eye[0], eye[1])]
			n += 1
	_stamp_drawn = ImageTexture.create_from_image(img)


## One stamp, drawn in that picture. Returns how wide and tall it is, and which one (from 1).
static func _draw_stamp(img: Image, rows: Array, across: int, down: int, letters: Dictionary) -> Vector4:
	for y in rows.size():
		for x in String(rows[y]).length():
			img.set_pixel(across * STAMP_CELL + x, down * STAMP_CELL + y, Color8(letters.get(rows[y][x], 0), 0, 0))
	return Vector4(String(rows[0]).length(), rows.size(), down + 1, 0)


## What the shaders need to know once.
func _tables() -> void:
	var votes := PackedFloat32Array()
	votes.resize(PARTS)
	for i in _names.size():
		votes[i + 1] = float(_tones[_names[i]].get("priority", 1))
	_vote.set_shader_parameter("votes", votes)
	for m: ShaderMaterial in [_paint, _vote, _stamp]:
		m.set_shader_parameter("first_mark", _names.size() - STAMPS + 1)
	assert((_names.size() - STAMPS) * 2 + 1 + STAMPS <= 63 and _names.size() < PARTS, "too many parts for the shaders")
	_stamp.set_shader_parameter("first", float(_names.size() - STAMPS + 1))
	_stamp.set_shader_parameter("voted", _vote_vp.get_texture())
	_paint.set_shader_parameter("faces", load(FACES))
	_paint.set_shader_parameter("face_tile", float(PlayerFace.TILE))
	_paint.set_shader_parameter("face_tinted", Vector3(PlayerFace.FRECKLES, PlayerFace.NOSE, PlayerFace.GLASSES))
	_paint.set_shader_parameter("mouths", Vector2(PlayerFace.MOUTH, PlayerFace.BLUSH))
	var sewn := PackedVector4Array()
	sewn.resize(PARTS)
	sewn.fill(Vector4(-1, 0, -1, 0))
	for part in _live["parts"]:
		var to: Array = _live["parts"][part].get("sewn", [])
		for j in mini(to.size(), 2):
			sewn[_names.find(part) + 1][j * 2] = _names.find(to[j][0]) + 1.0
			sewn[_names.find(part) + 1][j * 2 + 1] = to[j][1]
	_sewn = [sewn, sewn.duplicate()]
	_sewn[1][_names.find("mask") + 1] = Vector4(-1, 0, -1, 0)
