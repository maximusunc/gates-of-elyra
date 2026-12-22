class_name RigSheets
extends Node
## Builds the SPRITE SHEET a player is drawn from, from their look (PlayerLook) and style, with the rig
## (RigPerson + RigPainter): the same layout as every character sheet in the game (SpriteActor), so seats,
## shadows, reflections and the worlds that restyle visitors all work on it unchanged.
##
##   rows: front (down), side (facing right; mirrored for left), back (up)
##   cols: 0-7 the walk, 8 standing, 9 sitting, 10 lying (row 0 across the screen; row 2 upright, eyes shut)
##
## Smooth styles are drawn at twice the game's size and shown at half (`scale` 0.5, linear filtering), so
## they stay smooth on a big screen; Pixel is drawn at game size, hard-edged, then outlined.
##
## Built for speed (the web build runs GDScript several times slower than desktop, with no threads):
## - ONE sheet per look and style, shared by everyone who looks the same, kept while anyone uses it and a
##   few more after (`KEEP_SPARE`), so a friend walking out and back in costs nothing.
## - Built a few poses a frame within a time budget, never all at once. Every waiting sheet gets its three
##   standing poses before any sheet gets its walk, so a crowd appears quickly and fills in.
## - Drawn by the GPU into an offscreen viewport (smooth styles at twice the size, so they're smoothed when shown at half), then copied once through a
##   finishing shader into a plain viewport that keeps the picture. Nothing is read back to the CPU. Once a
##   sheet is whole, the poses' triangles and the drawing viewport are freed:
##   a sheet in use costs one plain texture.
## - STILLS (acquire_still): one standing pose, facing you, at a chosen resolution, for the creator screen's big
##   preview and its little pictures. Built the same way, ahead of the crowd's walks; a still nobody holds any more
##   is dropped before it's built (dragging a slider asks for many, and only the last matters).
## - Looks the game itself dresses people in (the Bazaar's crowd, the carpenter) are baked ahead into PNGs
##   (tests/bake_npc_sheets.gd, BAKED_DIR) and loaded, never built.
##
## A Node: it lives under the scene tree's root (one, made on first use), because viewports only draw there.

const COLS := 12
const ROWS := 3
const CELL := 40               # a cell in game pixels
const SMOOTH_SCALE := 2        # smooth styles are drawn at this many texels a game pixel
const FOOT := 3                # game pixels of cell below the feet (the sprite's origin)
const BUDGET_USEC := 3000      # CPU per frame spent building poses (at least one pose a frame)
const KEEP_SPARE := 12         # sheets nobody uses any more, kept in case they come back (each ~0.85 MB of VRAM)
const SPARE_STILL_BYTES := 6 * 1024 * 1024  # stills nobody uses, kept up to this much VRAM (a tile's ~0.1 MB, the big
                                             # preview's up to 1.6 MB), so flicking between tabs costs nothing
const RIG_H := 580.0           # the rig's canvas height (and the lying canvas' width)
const RIG_FEET := 40.0         # the rig's feet stand this far above its canvas' bottom
## Where sitting and lying sit in the cell, in game pixels, matched to the old wardrobe sheets that every seat's
## `pose_lift` was tuned against: a seated figure 3 px lower than standing; a lying one with its middle 3.5 px left
## of the cell's centre and 8.5 px above the feet' line.
const SIT_DROP := 3.0
const LIE_SHIFT := Vector2(-7.25, 7.5)
const BAKED_DIR := "res://assets/sprites/rig_baked/"

## Off while baking (so the bake builds rather than loads).
static var use_baked := true

## [row, col, view, phase, pose]: the order poses are built in (each in two steps: shapes, then triangles). Standing first (one per facing), then the
## side walk (the walk seen most), the front and back walks, sitting, lying, holding.
static var ORDER: Array = _order()
## A still's one pose: standing, facing you.
const STILL_ORDER := [[0, 0, 0, -1.0, ""]]

static var _node: RigSheets = null
static var _sheets: Dictionary = {}        # key -> Sheet
static var _spare: Array[String] = []      # keys of sheets nobody holds, oldest first
static var _spare_stills: Array[String] = []
var _queue_first: Array = []               # [Sheet, pose index] for standing poses
var _queue_rest: Array = []                # [Sheet, pose index] for everything else

## Built poses are drawn through this material: it draws the patterned styles' hatching and dots per pixel.
static var _bake_material: ShaderMaterial = null
static var _outline_material: ShaderMaterial = null
static var _unpremul_material: ShaderMaterial = null


## One look's sheet. `texture` and `cfg` are what SpriteActor draws; `changed` fires as more of it is ready
## (the standing poses, then everything), so whoever draws it can refresh. Hold it with acquire()/release().
class Sheet extends RefCounted:
	signal changed
	var key := ""
	var look: Dictionary = {}
	var style := "soft"
	var smooth := true
	var texture: Texture2D = null
	## standing: the three standing poses are drawn (walking shows the standing pose); complete: all of it.
	var standing := false
	var complete := false
	var users := 0
	## A still (acquire_still): one standing pose, facing you, in a one-cell texture.
	var still := false
	## Texels per game pixel (2 for a smooth style's sheet, 1 for Pixel; a still's own choice).
	var px := 2
	var poses: Array = []
	## The figure's anchors in game pixels above the feet (RigPerson.anchors): hand, shoulder, top, sit.
	var anchors: Dictionary = {}
	var _vp: SubViewport = null          # the poses are drawn here (freed once the sheet is whole)
	var _out_vp: SubViewport = null      # the finished copy: the sheet itself
	var _root: Node2D = null
	var _items: Array[RID] = []
	var _done := 0                       # poses built so far
	var _dead := false                   # freed (its jobs still waiting are skipped)
	var _st: Dictionary = {}

	## What SpriteActor needs to draw this sheet, for what is built so far.
	func cfg() -> Dictionary:
		var k := px
		var c := {
			"frame": [CELL * k, CELL * k], "scale": 1.0 / k, "below": FOOT,
			"fps": 10.0, "walk_frames": 8, "idle_frame": 8,
			"dirs": {"down": 0, "side": 1, "up": 2},
			"neck": float(anchors.get("shoulder", 10.0)),   # (above it is the face: ScratchLook keeps it clean)
		}
		if complete:
			c["sit_frame"] = 9
			c["lie_frame"] = 10
			# (a sheet baked before the holding pose has 11 columns: it simply holds nothing up)
			if texture == null or texture.get_width() >= CELL * px * COLS:
				c["hold_frame"] = 11
		else:
			c["still"] = true   # no walk yet: show the standing pose while moving
		return c


## The sheet for this look and style, made (and queued to build) if nobody has it yet. The caller holds it:
## call release() when done with it. `first` puts it ahead of everyone else's (the local player's own).
static func acquire(look: Dictionary, style: String = "", first := false) -> Sheet:
	var clean := PlayerLook.clean(look)
	if style == "":
		style = String(clean.get("style", "soft"))
	var key := style + "|" + JSON.stringify(clean, "", true)
	var s: Sheet = _sheets.get(key)
	if s == null:
		s = Sheet.new()
		s.key = key
		s.look = clean
		s.style = style
		s.smooth = style != "pixel"
		s.px = SMOOTH_SCALE if s.smooth else 1
		s.poses = ORDER
		var a := RigPerson.anchors(clean, style)
		for k in a:
			s.anchors[k] = float(a[k]) * CELL / RIG_H
		_sheets[key] = s
		var baked := baked_path(key)
		if use_baked and ResourceLoader.exists(baked):
			s.texture = load(baked)
			s.standing = true
			s.complete = true
		else:
			s._st = RigParts.style(style)
			_instance()._start(s, first)
	elif s.users == 0:
		_spare.erase(key)
	s.users += 1
	return s


## A STILL of this look: one standing pose facing you, drawn at `px` texels a game pixel (smooth styles; Pixel is
## always drawn at 1, to be shown crisp), in a texture one cell (40 game px) square, the feet FOOT px above its
## bottom. Built ahead of everyone's walks; `first` ahead of the other stills too (the big preview). Hold it like a
## sheet: release() it when done.
static func acquire_still(look: Dictionary, style: String = "", px := 4, first := false) -> Sheet:
	var clean := PlayerLook.clean(look)
	if style == "":
		style = String(clean.get("style", "soft"))
	var smooth := style != "pixel"
	var k := px if smooth else 1
	var key := "still%d|%s|%s" % [k, style, JSON.stringify(clean, "", true)]
	var s: Sheet = _sheets.get(key)
	if s == null:
		s = Sheet.new()
		s.key = key
		s.look = clean
		s.style = style
		s.smooth = smooth
		s.still = true
		s.px = k
		s.poses = STILL_ORDER
		_sheets[key] = s
		s._st = RigParts.style(style)
		_instance()._start(s, first)
	elif s.users == 0:
		_spare_stills.erase(key)
	s.users += 1
	return s


## Where a sheet baked ahead for this key lives.
static func baked_path(key: String) -> String:
	return BAKED_DIR + key.sha256_text().substr(0, 16) + ".png"


## Let go of a sheet. Kept a while as a spare (someone may come back with that look), then freed.
static func release(s: Sheet) -> void:
	if s == null or s.users <= 0:
		return
	s.users -= 1
	if s.users > 0:
		return
	if s.still:
		_spare_stills.append(s.key)
		var bytes := 0
		for k in _spare_stills:
			bytes += _bytes(_sheets.get(k))
		while bytes > SPARE_STILL_BYTES and not _spare_stills.is_empty():
			var old: Sheet = _sheets.get(_spare_stills.pop_front())
			bytes -= _bytes(old)
			if old != null and old.users == 0:
				_instance()._free(old)
		return
	_spare.append(s.key)
	while _spare.size() > KEEP_SPARE:
		var old: Sheet = _sheets.get(_spare.pop_front())
		if old != null and old.users == 0:
			_instance()._free(old)


## About how much VRAM a still holds (its one finished cell; nothing before it's built).
static func _bytes(s: Sheet) -> int:
	if s == null or s._vp == null and s._out_vp == null:
		return 0
	var side := CELL * s.px
	return side * side * 4


## How many sheets are being built or held (for tests and the debug readout).
static func count() -> int:
	return _sheets.size()


## Whether anything is still being built.
static func busy() -> bool:
	return _node != null and (not _node._queue_first.is_empty() or not _node._queue_rest.is_empty())


## Build everything queued now, ignoring the frame budget (tests, and tools that bake sheets ahead).
static func finish_all() -> void:
	if _node != null:
		while busy():
			_node._step()


static func _instance() -> RigSheets:
	if _node == null or not is_instance_valid(_node):
		_node = RigSheets.new()
		_node.name = "RigSheets"
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child.call_deferred(_node)
	return _node


static func _order() -> Array:
	var o: Array = []
	for row in ROWS:
		o.append([row, 8, row, -1.0, ""])
	for i in 8:
		o.append([1, i, 1, i / 8.0, ""])
	for row in [0, 2]:
		for i in 8:
			o.append([row, i, row, i / 8.0, ""])
	for row in ROWS:
		o.append([row, 9, row, -1.0, "sit"])
	o.append([0, 10, 1, 0.0, "lie"])
	o.append([1, 10, 1, 0.0, "lie"])
	o.append([2, 10, 0, -1.0, "lie"])
	for row in ROWS:
		o.append([row, 11, row, -1.0, "hold"])
	return o


# ------------------------------------------------------------ building

func _ready() -> void:
	process_priority = -100   # build before the things that draw this frame


## Queue a sheet's poses. Its viewports are made when its first pose is built (_open), so a still that is dropped
## unbuilt (a slider moved on) never costs a GPU texture.
func _start(s: Sheet, first: bool) -> void:
	if s.still:
		if first:
			_queue_first.push_front([s, 0])
		else:
			_queue_first.append([s, 0])
		return
	for i in ORDER.size():
		var job := [s, i]
		if i < ROWS:
			if first:
				_queue_first.insert(i, job)
			else:
				_queue_first.append(job)
		elif first:
			_queue_rest.insert(i - ROWS, job)
		else:
			_queue_rest.append(job)


func _open(s: Sheet) -> void:
	var k := s.px
	var size := Vector2i(CELL * k * COLS, CELL * k * ROWS)
	if s.still:
		size = Vector2i(CELL * k, CELL * k)
	s._vp = _viewport(size)
	s._root = Node2D.new()
	s._vp.add_child(s._root)
	add_child(s._vp)
	# The poses are drawn into one viewport, then copied through a finishing shader into the sheet: the
	# outline for Pixel, taking the coverage back out for the smooth styles.
	s._out_vp = _viewport(size)
	var copy := Sprite2D.new()
	copy.centered = false
	copy.texture = s._vp.get_texture()
	copy.material = _outline() if not s.smooth else _unpremul()
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s._out_vp.add_child(copy)
	add_child(s._out_vp)
	s.texture = s._out_vp.get_texture()


static func _viewport(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	return vp


func _process(_delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	while busy():
		_step()
		if Time.get_ticks_usec() - t0 >= BUDGET_USEC:
			break


## Build the next pose, and draw the sheet when a stage of it is complete.
func _step() -> void:
	var q := _queue_first if not _queue_first.is_empty() else _queue_rest
	var job: Array = q[0]
	var s: Sheet = job[0]
	if s._dead:   # freed while waiting
		q.pop_front()
		return
	if s.still and s.users == 0 and s._done == 0:
		# Nobody wants this still any more (a slider moved on): drop it unbuilt.
		q.pop_front()
		_spare_stills.erase(s.key)
		_free(s)
		return
	# Each pose is two steps, its shapes then its triangles, so the smallest piece of work a frame can be
	# handed is half a pose (on the web build a whole one can be several milliseconds).
	if job.size() < 3:
		if s._vp == null:
			_open(s)
		job.append(_shapes(s, s.poses[job[1]]))
		return
	q.pop_front()
	_paint(s, s.poses[job[1]], job[2])
	s._done += 1
	if s._done == mini(ROWS, s.poses.size()) or s._done == s.poses.size():
		_draw(s)


## A pose's shapes (RigPerson).
func _shapes(s: Sheet, pose: Array) -> RigCanvas:
	if pose[2] == 1:
		return RigPerson.side(s.look, s.style, pose[3], pose[4])
	return RigPerson.front(s.look, s.style, pose[3], pose[2] == 2, pose[4])


## A pose's triangles (RigPainter), placed in its cell and handed to the GPU.
func _paint(s: Sheet, pose: Array, canvas: RigCanvas) -> void:
	var k := s.px
	var cell := float(CELL * k)
	var sc := cell / RIG_H
	# feet on a whole texel, FOOT game pixels above the cell's bottom
	var feet := (RIG_H - RIG_FEET) * sc
	var dy := (cell - FOOT * k) - feet
	var w := canvas.w
	var dx := 0.0
	if pose[4] == "lie" and pose[2] == 1:
		# lying across: drawn on a square canvas, then set where the old sheets lay, which every seat is tuned to
		w = RIG_H
		dy = LIE_SHIFT.y * k
		dx = LIE_SHIFT.x * k
	elif pose[4] == "sit":
		dy += SIT_DROP * k
	var at := Vector2(pose[1] * cell + (cell - w * sc) / 2.0 + dx, pose[0] * cell + dy)
	var p := RigPainter.new()
	p.seg_px = 0.75 * k if s.smooth else 1.0   # curves about as smooth on screen at any resolution
	p.min_stroke = 1.0
	p.pattern_min_px = 3.0
	p.paint(canvas, Transform2D(0.0, Vector2(sc, sc), 0.0, at))
	if p.indices.is_empty():
		return
	var rid := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(rid, s._root.get_canvas_item())
	RenderingServer.canvas_item_set_material(rid, _bake().get_rid())
	RenderingServer.canvas_item_add_triangle_array(rid, p.indices, p.points, p.colors, p.uvs)
	s._items.append(rid)


## Draw what's built into the sheet: the poses this frame, the finished copy the next, then tell whoever
## uses it. Once the sheet is whole, the poses' triangles and the drawing viewport go.
func _draw(s: Sheet) -> void:
	var whole := s._done >= s.poses.size()
	s._vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await get_tree().process_frame
	if s._out_vp == null:   # freed meanwhile
		return
	s._out_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if whole:
		s.complete = true
		# A new texture object for the finished sheet, so anything that cached the half-built one by
		# object (BrickLook) builds again from the whole.
		var tex := AtlasTexture.new()
		tex.atlas = s._out_vp.get_texture()
		tex.region = Rect2(Vector2.ZERO, Vector2(s._out_vp.size))
		s.texture = tex
	s.standing = true
	s.changed.emit()
	if whole:
		await RenderingServer.frame_post_draw
		if s._vp == null:
			return
		_free_items(s)
		(s._out_vp.get_child(0) as Sprite2D).texture = null
		s._vp.queue_free()
		s._vp = null
		s._root = null


static func _free_items(s: Sheet) -> void:
	for rid in s._items:
		RenderingServer.free_rid(rid)
	s._items.clear()


func _free(s: Sheet) -> void:
	s._dead = true
	_sheets.erase(s.key)
	_free_items(s)
	for vp in [s._vp, s._out_vp]:
		if vp != null and is_instance_valid(vp):
			vp.queue_free()
	s._vp = null
	s._out_vp = null
	s._root = null
	s.texture = null


static func _bake() -> ShaderMaterial:
	if _bake_material == null:
		_bake_material = ShaderMaterial.new()
		_bake_material.shader = load("res://assets/rig_bake.gdshader")
	return _bake_material


static func _outline() -> ShaderMaterial:
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = load("res://assets/rig_pixel_outline.gdshader")
	return _outline_material


static func _unpremul() -> ShaderMaterial:
	if _unpremul_material == null:
		_unpremul_material = ShaderMaterial.new()
		_unpremul_material.shader = load("res://assets/rig_unpremul.gdshader")
	return _unpremul_material
