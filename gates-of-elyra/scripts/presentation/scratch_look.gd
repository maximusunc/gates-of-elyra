class_name ScratchLook
extends Node
## THE WORLD REDRAWS YOU, in its own medium (Underroot: scratchboard; Steamhollow: ink wash). A world whose actor_look
## carries a `scratch` or `ink` block marks every player, companion and creature node with a `redrawn_in` meta
## (OtherworldLook.apply); the sheet drawers (SpriteActor, PalSprite) then ask here for that version of whatever sheet
## they were about to draw. The shape, the
## pose, the clothes and their colours stay the sheet's own: only how it is drawn changes.
##
## Each sheet is redrawn ONCE, on the GPU, a row of cells a frame, into a viewport of its own at 3 texels a game px
## (the medium's shader, MEDIUMS), and is never read back. Until it's ready (a few frames) the sheet is drawn as it
## is; then everyone who asked for it is told to redraw. A redrawn sheet nobody is wearing any more (you left the world,
## or your companion took another shape) is kept a while as a spare, then freed. Pure presentation.

const OUT_PX := 3
const MAX_SIDE := 4096
const KEEP_SPARE := 4
const TIDY_EVERY := 3.0

static var _node: ScratchLook = null
## A medium's name (what OtherworldLook marks an actor with) -> the shader that redraws a sheet in it.
const MEDIUMS := { "scratch": "res://assets/scratch_actor.gdshader", "ink": "res://assets/ink_actor.gdshader",
	"wood": "res://assets/wood_actor.gdshader", "glass": "res://assets/glass_actor.gdshader",
	"wash": "res://assets/wash_actor.gdshader", "grit": "res://assets/grit_actor.gdshader",
	"thread": "res://assets/thread_actor.gdshader", "etch": "res://assets/etch_actor.gdshader" }
static var _entries: Dictionary = {}      # "<medium>:<the sheet's instance id>" -> Entry
var _queue: Array = []
var _wait := 0
var _tidy := 0.0
var _drawn_at := -1


class Entry extends RefCounted:
	var source: Texture2D                 # held, so its id can't be given to another
	var ready := false
	var texture: Texture2D = null
	var px := 1.0                         # the sheet's own texels a game px
	var rows := 1
	var wrap := 0                         # columns to a band, where the sheet was too wide for one (layout)
	var row := 0
	var vp: SubViewport = null
	var pens: Array[Pen] = []             # one a band
	var users: Dictionary = {}            # instance id -> true
	var idle := 0.0


## Draws one row of cells at a time.
class Pen extends Node2D:
	var strip := Rect2()
	func _draw() -> void:
		draw_rect(strip, Color.WHITE)


## What this actor should draw in place of `tex` and its `cfg` (the drawers' keys: frame, scale, feet...): [texture, cfg],
## or [] to draw them as they are (an unmarked actor, or not ready yet).
static func redrawn(ci: CanvasItem, tex: Texture2D, cfg: Dictionary) -> Array:
	if tex == null or not ci.has_meta("redrawn_in"):
		return []
	var medium := String(ci.get_meta("redrawn_in"))
	var key := "%s:%d" % [medium, tex.get_instance_id()]
	var e: Entry = _entries.get(key)
	if e == null:
		e = _instance()._begin(tex, cfg, medium, key)
	var me := ci.get_instance_id()
	if not e.users.has(me):
		e.users[me] = true
	ci.set_meta("redrawn_sheet", key)
	if not e.ready:
		return []
	var k := OUT_PX / e.px
	var c := cfg.duplicate()
	var f: Array = cfg.get("frame", [32, 32])
	c["frame"] = [roundi(float(f[0]) * k), roundi(float(f[1]) * k)]
	c["scale"] = float(cfg.get("scale", 1.0)) / k
	if cfg.has("feet"):
		var feet: Array = []
		for v in cfg["feet"]:
			feet.append(float(v) * k)
		c["feet"] = feet
	if e.wrap > 0:
		c["wrap"] = e.wrap
		c["wrap_rows"] = e.rows
	return [e.texture, c]


## How a sheet of `cells` (columns, rows) is laid out redrawn, each cell `cell` texels: { size, wrap }. One too wide for a
## phone's textures (the wolf's and the cat's: 32 and 40 columns) goes on in a second band under the first, `wrap` columns
## to a band (0: it fits as it is). PalSprite.cell_at finds a cell in it.
static func layout(cells: Vector2i, cell: Vector2) -> Dictionary:
	var fit := maxi(1, floori(MAX_SIDE / maxf(cell.x, 1.0)))
	if cells.x <= fit:
		return { "size": Vector2i((Vector2(cells) * cell).round()), "wrap": 0 }
	var bands := ceili(float(cells.x) / fit)
	var wrap := ceili(float(cells.x) / bands)
	return { "size": Vector2i((Vector2(wrap, cells.y * bands) * cell).round()), "wrap": wrap }


## Whether anything is still being redrawn, and how many sheets are held (tests, screenshots).
static func busy() -> bool:
	return _node != null and is_instance_valid(_node) and not _node._queue.is_empty()


static func count() -> int:
	return _entries.size()


static func _instance() -> ScratchLook:
	if _node == null or not is_instance_valid(_node):
		_entries.clear()
		_node = ScratchLook.new()
		_node.name = "ScratchLook"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_node)
	return _node


func _begin(tex: Texture2D, cfg: Dictionary, medium: String, key: String) -> Entry:
	var e := Entry.new()
	e.source = tex
	_entries[key] = e
	var frame: Array = cfg.get("frame", [32, 32])
	var cell := Vector2(float(frame[0]), float(frame[1]))
	# (an animal baked from a 3D rig says how dense its sheet is; a player's smooth sheet is told by its bigger cell)
	e.px = float(cfg["density"]) if cfg.has("density") else (1.0 if cell.x <= 40.0 else 2.0)
	var k := OUT_PX / e.px
	var cells := Vector2i((tex.get_size() / cell).floor())
	var plan := layout(cells, cell * k)
	var size: Vector2i = plan["size"]
	if size.x <= 0 or size.y <= 0 or size.x > MAX_SIDE or size.y > MAX_SIDE:
		return e   # never ready: drawn as it is
	e.rows = cells.y
	e.wrap = plan["wrap"]
	e.vp = SubViewport.new()
	e.vp.size = size
	e.vp.transparent_bg = true
	e.vp.disable_3d = true
	e.vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	e.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var mat := ShaderMaterial.new()
	mat.shader = load(MEDIUMS[medium])
	var atlas := tex as AtlasTexture
	mat.set_shader_parameter("src", atlas.atlas if atlas != null else tex)
	mat.set_shader_parameter("src_origin", atlas.region.position if atlas != null else Vector2.ZERO)
	mat.set_shader_parameter("src_cell", cell)
	mat.set_shader_parameter("px", e.px)
	mat.set_shader_parameter("out_px", float(OUT_PX))
	if cfg.has("density"):   # an animal's sheet is drawn to its last texel (an ear, an eye): soften no further than that
		mat.set_shader_parameter("fine", 1.0 / e.px)
	if cfg.has("neck"):   # a person: how high the shoulders are over the feet
		mat.set_shader_parameter("neck", cell.y / e.px - float(cfg.get("below", 8.0)) - float(cfg["neck"]))
	# The shader works out which cell it's in from where a pen draws in its OWN space, so a second band is the same sheet
	# drawn on, by a pen that has been moved.
	for b in (1 if e.wrap == 0 else ceili(float(cells.x) / e.wrap)):
		var pen := Pen.new()
		pen.position = Vector2(-b * e.wrap * cell.x, b * e.rows * cell.y) * k
		pen.material = mat
		e.vp.add_child(pen)
		e.pens.append(pen)
	add_child(e.vp)
	e.texture = e.vp.get_texture()
	_queue.append(e)
	return e


func _process(delta: float) -> void:
	_tidy += delta
	if _tidy >= TIDY_EVERY:
		_tidy_up(_tidy)
		_tidy = 0.0
	if _queue.is_empty():
		return
	# Go on only once the last row has really been drawn: a minimised window goes on running without drawing anything.
	var drawn := Engine.get_frames_drawn()
	if drawn == _drawn_at and DisplayServer.get_name() != "headless":
		return
	_drawn_at = drawn
	var e: Entry = _queue[0]
	if e.vp == null:   # freed while waiting
		_queue.pop_front()
		return
	if e.row < e.rows:
		var h := float(e.vp.size.y) / float(e.rows * e.pens.size())
		for b in e.pens.size():
			e.pens[b].strip = Rect2(-e.pens[b].position.x, h * e.row, e.vp.size.x, h)
			e.pens[b].queue_redraw()
		e.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		e.row += 1
		return
	# the last row was drawn at the end of the frame before: it's whole
	_queue.pop_front()
	e.ready = true
	for pen in e.pens:
		pen.queue_free()
	e.pens = []
	for id in e.users:
		var n := instance_from_id(id) as CanvasItem
		if n != null:
			n.queue_redraw()


## Let go of sheets nobody is drawing: past the few spares, oldest first.
func _tidy_up(dt: float) -> void:
	var spare: Array = []
	for key in _entries:
		var e: Entry = _entries[key]
		for id in e.users.keys():
			var n := instance_from_id(id) as Node
			if n == null or String(n.get_meta("redrawn_sheet", "")) != key:
				e.users.erase(id)
		if not e.users.is_empty():
			e.idle = 0.0
			continue
		e.idle += dt
		spare.append(key)
	spare.sort_custom(func(a: String, b: String) -> bool: return _entries[a].idle > _entries[b].idle)
	while spare.size() > KEEP_SPARE:
		_free(spare.pop_front())


func _free(key: String) -> void:
	var e: Entry = _entries[key]
	_entries.erase(key)
	if e.vp != null:
		e.vp.queue_free()
		e.vp = null
