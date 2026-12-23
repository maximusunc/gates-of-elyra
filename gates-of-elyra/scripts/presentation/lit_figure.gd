class_name LitFigure
extends Node2D
## Someone drawn in 3D-baked form in a world painted by light (LitHalls, docs/world-mediums-design.md): a child of a player's or a
## companion's own node that draws their body in place of their pixel sheet, lit by the room, with their reflection in its water.
## Whatever else their node draws or holds (an emote, a lantern) goes on over it.
##
## A sheet (tools/ruin3d/figures.py) has no colours in it, only which PART each bit is, so an animal's coat and everyone's own clothes
## are a handful of colours handed to the shader. The person is a stand-in until the players' own rig can be drawn this way.
## The companion's pose comes from PalSprite (it asks `lit_body` instead of drawing); a player's is worked out here. Presentation only.

const DIR := "res://assets/ruin_light/"
const STRIDE := 1.55                   # how far one stride of the person carries them, in units
const TURN := 12.0
## Things lying about to be picked up that have a sheet of their own, and their parts' colours.
## And the pieces of the Ruin that move or change as you play (its doors, plates, the lantern, lilies), in its own stone.
const STONE := { "stone": "#748179", "dark": "#8a988e", "pale": "#8b978b", "root": "#5a4a38" }
const THINGS := { "ru_charcoal": { "coal": "#3b3a3c", "wood": "#b08a58", "ash": "#8f918a" }, "door_threshold": STONE, "door_cistern": STONE,
	"door_hall": STONE, "nook": { "stone": "#64724f", "dark": "#66734f", "pale": "#8b978b", "root": "#5a4a38" }, "plate": STONE, "wedge": { "stone": "#98a59a", "pale": "#a8b3a6" }, "lantern": { "stone": "#748179", "iron": "#5a5f5c", "glass": "#e8c488" },
	"portal": { "stone": "#748179", "dark": "#66734f", "pale": "#98a59a", "leaf": "#4f6f3c" },
	"lily": { "leaf": "#5f8a48", "petal": "#eef0dc", "gold": "#e2b84a" } }

static var _sheets: Dictionary = {}    # what figures.json says of each
static var _coats: Dictionary = {}

var who := ""                          # the sheet it wears now
var mat: ShaderMaterial
var room: LitRoom
var _body: Sprite2D
var _mirror: Sprite2D
var _stride := 0.0
var _was := Vector2.INF
var _face := Vector2.DOWN
var _coat := ""
var _look := {}
var _ghost := 0.0
var _rows := 5


static func has(sheet: String) -> bool:
	if _sheets.is_empty() and FileAccess.file_exists(DIR + "figures.json"):
		_sheets = JSON.parse_string(FileAccess.get_file_as_string(DIR + "figures.json"))
	return _sheets.has(sheet)


## Draw `actor` this way from now on (then `stand_in` a room).
static func dress(actor: Node2D) -> LitFigure:
	var f := LitFigure.new()
	f.name = "LitFigure"
	f.show_behind_parent = true
	f.mat = ShaderMaterial.new()
	f.mat.shader = load(DIR + "figure.gdshader")
	f._mirror = f._sprite(-2)
	f._body = f._sprite(0)
	actor.add_child(f)
	actor.move_child(f, 0)
	actor.set_meta("lit_body", f)
	actor.queue_redraw()
	return f


## Lie there as `sheet` (one of THINGS).
func lie(sheet: String) -> void:
	_wear(sheet)
	_paint(THINGS[sheet])
	_show(0, 0, false, Vector2.ZERO)
	set_process(false)


## In this room's light from now on.
func stand_in(r: LitRoom) -> void:
	if room != r:
		room = r
		r.light(mat)
	mat.set_shader_parameter("at", LitRoom.units((get_parent() as Node2D).position, r.centre))


func relight() -> void:
	room.share(mat)


func fade(a: float) -> void:
	_body.modulate.a = a
	_mirror.modulate.a = a


## How much of it still shows through whatever hides it.
func show_through(a: float) -> void:
	if a != _ghost:
		_ghost = a
		mat.set_shader_parameter("ghost", a)


## A piece: this picture of it, gone down this many px into the floor; `tall`: a block this high, seen from above.
func be(frame: int, sink: float, tall: float) -> void:
	_show(frame, 0, false, Vector2(0, sink))
	_mirror.visible = false
	mat.set_shader_parameter("sunk", sink)
	mat.set_shader_parameter("tall", tall)


## Back to their own sheet.
func undress() -> void:
	var a := get_parent() as Node2D
	if a != null:
		a.remove_meta("lit_body")
		a.queue_redraw()
	queue_free()


func _sprite(z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.z_index = z
	s.centered = false
	s.material = mat
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(s)
	return s


func _wear(sheet: String) -> void:
	if who == sheet:
		return
	who = sheet
	var d: Dictionary = _sheets[sheet]
	_rows = int(d.get("rows", 5))
	var bands := ceili(float(d["cols"]) / float(d["wrap"]))
	var tex: Texture2D = load(DIR + "figure_%s.webp" % sheet)
	var k := float(d["cell"][1]) * LitRoom.UNIT / (tex.get_height() / (float(_rows) * bands))
	for s: Sprite2D in [_body, _mirror]:
		s.texture = tex
		s.hframes = mini(int(d["wrap"]), int(d["cols"]))
		s.vframes = _rows * bands
		s.offset = Vector2(-float(d["cell"][0]) * 0.5, -(float(d["cell"][1]) - float(d["foot"]))) * LitRoom.UNIT / k
		s.scale = Vector2(k, k if s == _body else -k)
	mat.set_shader_parameter("part", load(DIR + "figure_%s_part.webp" % sheet))


func _paint(colours: Dictionary) -> void:
	var p := PackedVector3Array([Vector3.ZERO])
	for part in _sheets[who]["parts"]:
		var c := Color(str(colours.get(part, "#808080"))).srgb_to_linear()
		p.append(Vector3(c.r, c.g, c.b))
	while p.size() < 10:
		p.append(Vector3.ZERO)
	mat.set_shader_parameter("palette", p)


## The colours of an animal's coat (data/rig3d, the ones its pixel sheets are baked in).
static func coat(species: String, variant: int) -> Dictionary:
	if not _coats.has(species):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/rig3d/%s.json" % species))
		_coats[species] = d["variants"] if d is Dictionary else []
	var all: Array = _coats[species]
	return all[clampi(variant, 0, all.size() - 1)] if not all.is_empty() else {}


## A person's own colours, for the stand-in's parts.
static func clothes(look: Dictionary) -> Dictionary:
	var skin := Color(str(look.get("skin", "#e8b090")))
	return { "skin": skin.to_html(false), "hair": look.get("hair_color", "#7a4b2c"), "top": look.get("top_color", "#cf4a2c"),
		"bottom": look.get("bottom_color", "#46658c"), "shoes": look.get("shoes", "#6a452c"), "accent": look.get("accent", "#caa040"),
		"eye": "#191419", "white": "#ffffff", "cheek": skin.lerp(Color("#d8604c"), 0.35).to_html(false) }


## Which row of a sheet a facing is, and whether it is turned over: rows go from facing you round by the right to facing away.
static func row_of(face: Vector2) -> Array:
	var a := absf(rad_to_deg(Vector2(absf(face.x), face.y).angle() - PI * 0.5))
	var row := clampi(roundi(a / 45.0), 0, 4)
	return [row, face.x < -0.05 and row > 0 and row < 4]


## A pal sheet's column (8 of a gait, 16 of standing about, then its other gaits) in ours, which keeps every other standing one.
static func column_of(col: int) -> int:
	if col < 8:
		return col
	return 8 + (col - 8) / 2 if col < 24 else col - 8


func _show(col: int, row: int, flip: bool, lift: Vector2, stretch := 1.0) -> void:
	var d: Dictionary = _sheets[who]
	col = clampi(col, 0, int(d["cols"]) - 1)
	var wrap := int(d["wrap"])
	var at := Vector2i(col % wrap, row + _rows * (col / wrap))
	for s: Sprite2D in [_body, _mirror]:
		s.frame_coords = at
		s.flip_h = flip
	_body.position = lift
	_mirror.position = Vector2(lift.x, -lift.y)
	_body.scale.y = _body.scale.x * stretch
	_mirror.scale.y = -_body.scale.y
	mat.set_shader_parameter("flip", -1.0 if flip else 1.0)


## PalSprite, drawing a companion: this pose, in place of its sheet's.
func pose_animal(col: int, row: int, flip: bool, lift: Vector2, squash: float) -> void:
	var c := get_parent() as CompanionView
	var form := c.companion_form_payload()
	var species := String(form.get("species", ""))
	if not has(species):
		return
	_wear(species)
	var key := "%s:%d" % [species, int(form.get("variant", 0))]
	if key != _coat:
		_coat = key
		_paint(coat(species, int(form.get("variant", 0))))
	_show(column_of(col), row, flip, lift, 1.0 + squash)


func _process(delta: float) -> void:
	var a := get_parent() as Node2D
	var p := a as PlayerView
	if p == null:
		return
	_wear("you")
	if p.look() != _look:
		_look = p.look()
		_paint(clothes(_look))
	if _was != Vector2.INF:
		_stride = fposmod(_stride + minf(a.position.distance_to(_was), 12.0) / (STRIDE * LitRoom.UNIT), 1.0)
	_was = a.position
	var f := p.facing()
	if f.length() > 0.01:
		_face = Vector2.from_angle(rotate_toward(_face.angle(), f.angle(), TURN * delta))
	var r := row_of(_face)
	_show(0 if p.velocity.length() < SpriteActor.MOVE_GATE else 1 + int(_stride * 8.0) % 8, r[0], r[1], Vector2.ZERO)
