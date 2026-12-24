class_name LitFigure
extends Node2D
## Someone drawn in 3D-baked form in a world painted by light (LitHalls, docs/world-mediums-design.md): a child of a player's or a
## companion's own node that draws their body in place of their pixel sheet, lit by the room, with their reflection in its water.
## Whatever else their node draws or holds (an emote, a lantern) goes on over it.
##
## A sheet (tools/ruin3d/figures.py) has no colours in it, only which PART each bit is, so an animal's coat and everyone's own clothes
## are a handful of colours handed to the shader. The companion's pose comes from PalSprite (it asks `lit_body` instead of drawing).
##
## A PERSON is the players' own 3D model: a "lit" sheet of their look (PlayerSheets, PlayerStudio) holds their plain colours and which
## way each bit of them faces, laid out picture for picture as the sheet they'd otherwise be drawn from, so it shows whatever they're
## doing there: running, sitting, fishing. Presentation only.

const DIR := "res://assets/ruin_light/"
const PERSON := 1.3                    # how much larger than elsewhere a person is drawn here (the companions are too)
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
var _too: LitRoom                      # in a doorway: the other room whose light is on it
var _body: Sprite2D
var _mirror: Sprite2D
var _coat := ""
var _look := {}
var _size := ""
var _sheet: PlayerSheets.Sheet = null      # a person's
var _coming: PlayerSheets.Sheet = null     # ...and their next, until it has something to show
var _shown: Array = []
var _drawn := -1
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


## In a doorway: `much` of the light on it is this next room's.
func lit_too(r: LitRoom, much: float) -> void:
	if r == null or much <= 0.0:
		if _too != null:
			_too = null
			mat.set_shader_parameter("also", 0.0)
		return
	r.light_too(mat, (get_parent() as Node2D).position, much, r != _too)
	_too = r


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


func _process(_delta: float) -> void:
	var p := get_parent() as PlayerView
	if p == null:
		return
	var size := p.sheet_size()
	if size != "" and (p.look() != _look or size != _size):
		_look = p.look()
		_size = size
		PlayerSheets.release(_coming)
		_coming = PlayerSheets.acquire(_look, "lit", size, p.is_local())
	if _coming != null and _coming.done > 0 and (_sheet == null or _coming.whole()):
		PlayerSheets.release(_sheet)
		_sheet = _coming
		_coming = null
		_put_on()
	var pose := p.reflection_pose()
	if _sheet != null and (pose["shown"] != _shown or _sheet.done != _drawn) and not (pose["shown"] as Array).is_empty():
		_shown = pose["shown"]
		_drawn = _sheet.done
		_show_person(_shown, pose["sit"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		PlayerSheets.release(_coming)
		PlayerSheets.release(_sheet)
		_coming = null
		_sheet = null


## A person's new sheet.
func _put_on() -> void:
	who = "you"
	_drawn = -1
	var k := PERSON / _sheet.plan.density
	for s: Sprite2D in [_body, _mirror]:
		s.texture = _sheet.texture
		s.region_enabled = true
		s.region_filter_clip_enabled = true
		s.scale = Vector2(k, k if s == _body else -k)
	mat.set_shader_parameter("dressed", 1.0)


## One picture of it (SpriteActor.pick), as SpriteActor._draw_player would put it, only larger.
func _show_person(shown: Array, sit: Dictionary) -> void:
	var plan := _sheet.plan
	var col: int = shown[0]
	var wide: int = shown[3]
	var action: String = shown[4]
	if not _sheet.shows(col):      # not this picture yet: they stand
		col = 0
		wide = 1
		action = "idle"
	var cell := Vector2(plan.cell * plan.density)
	var region := Rect2(Vector2(col, shown[1]) * cell, Vector2(cell.x * wide, cell.y))
	var top := (plan.foot - PlayerSheetPlan.SOLE) * plan.density - cell.y
	var lift := 0.0
	if not sit.is_empty():
		var clip := float(sit.get("pose_clip", 0))
		var drop := PlayerSheetPlan.SOLE
		if action == "sit":
			drop = SpriteActor.SIT_DROP
			clip += 3.0 if clip > 0.0 else 0.0
		region.size.y -= minf(clip * plan.density, cell.y - 1.0)
		top += drop * plan.density
		lift = -float(sit.get("pose_lift", 0.0))
	for s: Sprite2D in [_body, _mirror]:
		s.region_rect = region
		s.offset = Vector2(-region.size.x * 0.5, top)
		s.flip_h = shown[2]
	_body.position = Vector2(0, lift)
	_mirror.position = Vector2(0, -lift)
	mat.set_shader_parameter("flip", -1.0 if shown[2] else 1.0)
