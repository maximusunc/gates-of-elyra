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
##
## A player's sheet (PlayerSheets) is itself still being drawn when they appear, a pose at a time, so it's redrawn the same
## way: each pose as it comes, a few a frame, and whoever wears it stands until the picture they need is there. Clickton's
## bricks are a medium of this kind too, for players (`brick`, at one texel a game px; an animal's are BrickLook's).

const OUT_PX := 3
const TEXELS_A_FRAME := 200000   # how much of players' sheets to redraw a frame, about (a pose is 63,000)
const MAX_SIDE := 4096
const KEEP_SPARE := 4
const TIDY_EVERY := 3.0

static var _node: ScratchLook = null
## A medium's name (what OtherworldLook marks an actor with) -> the shader that redraws a sheet in it.
const MEDIUMS := { "scratch": "res://assets/scratch_actor.gdshader", "ink": "res://assets/ink_actor.gdshader",
	"wood": "res://assets/wood_actor.gdshader", "glass": "res://assets/glass_actor.gdshader",
	"wash": "res://assets/wash_actor.gdshader", "grit": "res://assets/grit_actor.gdshader",
	"thread": "res://assets/thread_actor.gdshader", "etch": "res://assets/etch_actor.gdshader",
	"line": "res://assets/line_actor.gdshader", "paper": "res://assets/paper_actor.gdshader", "oil": "res://assets/oil_actor.gdshader" }
const BRICKS := "res://assets/brick_actor.gdshader"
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
	# a player's sheet:
	var sheet: PlayerSheets.Sheet = null
	var out_px := OUT_PX
	var shots := 0                        # how many of its poses are redrawn
	var columns := {}                     # column -> true: redrawn
	var lying: Pen = null                 # the picture two cells wide has a pen that knows it is


## Draws one row of cells at a time (or a few poses of a player's sheet).
class Pen extends Node2D:
	var strips: Array[Rect2] = []
	func _draw() -> void:
		for s in strips:
			draw_rect(s, Color.WHITE)


## What this actor should draw in place of `tex` and its `cfg` (the drawers' keys: frame, scale, feet...): [texture, cfg],
## or [] to draw them as they are (an unmarked actor, or not ready yet). For a player's sheet, a third: whether column `col`
## is there yet.
static func redrawn(ci: CanvasItem, tex: Texture2D, cfg: Dictionary, col := 0) -> Array:
	var bricks := cfg.has("plan") and ci.has_meta("brick_cell")
	if tex == null or not (bricks or ci.has_meta("redrawn_in")):
		return []
	var medium := "brick" if bricks else String(ci.get_meta("redrawn_in"))
	if medium == "pillow":      # nothing to redraw: an animal has a sheet of its own sewn ready, a person's is made from their model
		return [] if cfg.has("plan") else PillowPals.sheet(tex, cfg)
	if medium == "glow" or medium == "clay":      # (the same: what colour each dot of them is and which way it faces; the ground's own shader lights them)
		return [] if cfg.has("plan") else GlowPals.sheet(tex, cfg)
	var key := "%s:%d" % [medium, tex.get_instance_id()]
	var e: Entry = _entries.get(key)
	if e == null:
		e = _instance()._begin(tex, cfg, medium, key)
	var me := ci.get_instance_id()
	if not e.users.has(me):
		e.users[me] = true
	ci.set_meta("redrawn_pose" if cfg.has("pose") else "redrawn_sheet", key)   # (a companion sitting down keeps the one it walks in)
	if not e.ready:
		return []
	var k := e.out_px / e.px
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
	return [e.texture, c] if e.sheet == null else [e.texture, c, e.columns.has(col)]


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
	e.sheet = cfg.get("sheet")
	if medium == "brick":
		e.out_px = 1
	var k := e.out_px / e.px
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
	mat.shader = load(BRICKS if medium == "brick" else MEDIUMS[medium])
	var atlas := tex as AtlasTexture
	mat.set_shader_parameter("src", atlas.atlas if atlas != null else tex)
	mat.set_shader_parameter("src_origin", atlas.region.position if atlas != null else Vector2.ZERO)
	mat.set_shader_parameter("src_cell", cell)
	mat.set_shader_parameter("px", e.px)
	mat.set_shader_parameter("out_px", float(e.out_px))
	if cfg.has("density") and e.sheet == null:   # an animal's sheet is drawn to its last texel (an ear, an eye): soften no further than that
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
	if e.sheet != null and e.sheet.plan.count("lie") > 0:
		var at := e.sheet.plan.column("lie")
		e.lying = Pen.new()
		e.lying.material = mat.duplicate()
		(e.lying.material as ShaderMaterial).set_shader_parameter("src_cell", cell * Vector2(2, 1))
		(e.lying.material as ShaderMaterial).set_shader_parameter("src_origin", Vector2(at * cell.x, 0))
		(e.lying.material as ShaderMaterial).set_shader_parameter("neck", -1.0)
		e.lying.position = Vector2(PalSprite.cell_at({ "wrap": e.wrap, "wrap_rows": e.rows }, at, 0)) * cell * k
		e.vp.add_child(e.lying)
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
	if e.sheet != null:
		_go_on_with_players()
		return
	if e.vp == null:   # freed while waiting
		_queue.pop_front()
		return
	if e.row < e.rows:
		var h := float(e.vp.size.y) / float(e.rows * e.pens.size())
		for b in e.pens.size():
			e.pens[b].strips = [Rect2(-e.pens[b].position.x, h * e.row, e.vp.size.x, h)]
			e.pens[b].queue_redraw()
		e.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		e.row += 1
		return
	# the last row was drawn at the end of the frame before: it's whole
	_queue.pop_front()
	e.ready = true
	_put_down(e)
	_tell(e)


func _put_down(e: Entry) -> void:
	for pen in e.pens + ([e.lying] if e.lying != null else []):
		pen.queue_free()
	e.pens = []
	e.lying = null


func _tell(e: Entry) -> void:
	for id in e.users:
		var n := instance_from_id(id) as CanvasItem
		if n != null:
			n.queue_redraw()


## Players' sheets: every one that has poses we haven't redrawn gets some, those with nothing to show first, up to about
## TEXELS_A_FRAME. The sheets' own standing poses come first, so a crowd is there quickly.
func _go_on_with_players() -> void:
	var left := TEXELS_A_FRAME
	var begun := {}      # (once a frame each: a second go would wipe out the first's strips before they're drawn)
	for fresh in [true, false]:
		for e: Entry in _queue.duplicate():
			if left <= 0:
				return
			if e.sheet == null or (e.shots == 0) != fresh or begun.has(e):
				continue
			if e.vp == null or e.sheet._dead or e.shots >= e.sheet.plan.shots.size():
				_queue.erase(e)
				if e.vp != null and e.shots >= e.sheet.plan.shots.size():
					_last_strips(e)
				continue
			begun[e] = true
			left -= _some_poses(e, left if not fresh else 1)


## Redraws the next of a sheet's poses that are drawn, about `texels` of them. Returns how many texels that was.
func _some_poses(e: Entry, texels: int) -> int:
	for pen: Pen in e.pens + ([e.lying] if e.lying != null else []):
		pen.strips.clear()
		pen.queue_redraw()
	var plan := e.sheet.plan
	var cell := Vector2(plan.cell) * e.out_px
	var spent := 0
	var told := false
	while spent < texels and e.shots < e.sheet.drawn():
		var shot: Dictionary = plan.shots[e.shots]
		var at: Vector2i = shot["at"]
		var size := Vector2(shot["size"]) * cell
		if shot["wide"] == 2:
			e.lying.strips = [Rect2(Vector2.ZERO, size)]
		else:
			e.pens[at.x / e.wrap if e.wrap > 0 else 0].strips.append(Rect2(Vector2(at) * cell, size))
		e.shots += 1
		spent += int(size.x * size.y)
		if shot["last"] or e.shots == 1:
			told = true
			for c in maxi(1, plan.count(shot["action"])) if shot["last"] else 1:
				e.columns[plan.column(shot["action"]) + c] = true
	if spent > 0:
		e.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if told:      # (this is drawn before whoever is shown from it, later this same frame)
		e.ready = true
		_tell(e)
	return spent


## All of it has been redrawn: what drew it goes.
func _last_strips(e: Entry) -> void:
	_put_down(e)


## Let go of sheets nobody is drawing: past the few spares, oldest first.
func _tidy_up(dt: float) -> void:
	var spare: Array = []
	for key in _entries:
		var e: Entry = _entries[key]
		for id in e.users.keys():
			var n := instance_from_id(id) as Node
			if n == null or (String(n.get_meta("redrawn_sheet", "")) != key and String(n.get_meta("redrawn_pose", "")) != key):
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
