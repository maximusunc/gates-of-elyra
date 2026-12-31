class_name PlayerSheets
extends Node
## The sprite sheets live-drawn players are shown from (docs/player-3d-look-plan.md, step 3): made from the 3D model by
## PlayerStudio, laid out by PlayerSheetPlan, drawn by SpriteActor.
##
## One sheet per look, style and size, shared by everyone who looks the same, and kept a while after nobody does. They are
## made one shot (a pose, from every direction) a frame, whoever they're for: first everyone's standing pose, so a crowd is
## there quickly, then each one's run, walk and the rest. A sheet is one picture on the graphics chip; nothing is read back.
##
## STILLS (acquire_still) are one standing picture, facing us, for a panel (the creator screen's preview and its tiles),
## drawn as finely as they'll be shown, ahead of everyone's sheets. One that nobody holds by the time its turn comes is
## never drawn: dragging a slider asks for many, and only the last matters.
##
## The people the game itself dresses (the Bazaar's, the carpenter, the bartenders) are drawn ahead of time into PNGs
## (tests/bake_npc_sheets.gd) and loaded, so walking into the Bazaar draws nothing.
##
## A Node under the scene tree's root (one, made on first use), because viewports only draw there.

const KEEP_SPARE := 8              # sheets nobody uses any more, kept in case they come back
const SPARE_STILL_BYTES := 6 * 1024 * 1024      # ...and stills, up to this much graphics memory: going back to a tab is then free
const PANEL_REST := 8.0            # seconds after the last panel has gone that its studio is let go
const BAKED_DIR := "res://assets/sprites/rig_baked/"
const BAKED_LIST := "res://data/rig_people.json"

static var every := 1              # frames between shots (1: one every frame)
static var _node: PlayerSheets = null
static var _sheets := {}           # key -> Sheet
static var _spare: Array[String] = []
static var _spare_stills: Array[String] = []
static var _people := {}           # what BAKED_LIST says: a sheet's file -> its anchors and hands
static var use_baked := true       # off while baking them

var studio: PlayerStudio
var _panel_studios := {}           # how fine -> PlayerStudio: they draw the finer stills, while there are any (and, as "3 full", a finer world's whole sheets)
var _panel_rest := 0.0
var _stills: Array = []            # [Sheet, shot] waiting, before anyone's sheets
var _first: Array = []             # [Sheet, shot] waiting: everyone's standing pose
var _rest: Array = []              # ...and everything else
var _asked_at := -1                # the frame the last shot was drawn at the end of
var _undrawn := DisplayServer.get_name() == "headless"      # a test: nothing is ever drawn, and nobody looks
var _wait := 0


## One look's sheet. Hold it with acquire()/release(); `changed` fires as more of it is there to be shown.
class Sheet extends RefCounted:
	signal changed
	var key := ""
	var plan: PlayerSheetPlan
	var texture: Texture2D
	var users := 0
	var done := 0                  # shots drawn
	var smooth := true             # not Pixel: shown filtered
	var still := false
	## How high the shoulder, the hand and the top of the head are over the feet, standing, in game pixels. Known once
	## there's something to show.
	var anchors := {}
	var _ink: PlayerStudio.Ink
	var _vp: SubViewport
	var _quad: ColorRect
	var _turned: ColorRect         # a lit sheet's other half (PlayerStudio)
	var _has := {}                 # action -> all its pictures are drawn
	var _hands: PackedVector2Array = []         # per column, per row: their right hand, their left (Vector2.INF: not known)
	var _dead := false
	var _asked_at := -1

	## Is this action ready to be shown? (Until it is, show them standing.)
	func has(action: String) -> bool:
		return _has.has(action)

	## Is this column of the sheet drawn yet?
	func shows(col: int) -> bool:
		if col == 0 or whole():
			return done > 0
		for action: String in _has:
			var from := plan.column(action)
			if col >= from and col < from + plan.count(action):
				return action != "idle"
		return false

	func whole() -> bool:
		return done >= plan.shots.size()

	## How many shots are certainly in the texture by now: the newest is only drawn at the end of its frame.
	func drawn() -> int:
		return done if Engine.get_frames_drawn() > _asked_at else done - 1

	## What SpriteActor needs to draw this sheet, for as much as there is of it.
	func cfg() -> Dictionary:
		var gaits := []
		var rules := PlayerSheetPlan.rules()
		for action: String in ["walk", "run"]:
			if _has.has(action):
				var g: Dictionary = (rules["gaits"][action] as Dictionary).duplicate()
				g["col"] = plan.column(action)
				g["frames"] = plan.count(action)
				gaits.append(g)
		var cell := plan.cell * plan.density
		return {
			"plan": plan, "sheet": self, "frame": [cell.x, cell.y], "scale": 1.0 / plan.density, "density": plan.density,
			"below": plan.foot - PlayerSheetPlan.SOLE, "neck": float(anchors.get("shoulder", 14.0)),      # (above it is the face: ScratchLook keeps it clean)
			"has": _has.duplicate(), "gaits": gaits, "idle_cols": plan.count("idle") if whole() else 1, "breath": float(rules["breath"]),
			"crisp": not smooth,
		}

	## Where a hand is in one picture, in game pixels from between the feet (x to the right of the picture, y down).
	func hand(col: int, row: int, left := false) -> Vector2:
		for c in [col, 0]:
			var i: int = (c * plan.rows.size() + row) * 2 + int(left)
			if i >= 0 and i < _hands.size() and _hands[i] != Vector2.INF:
				return _hands[i]
		return Vector2(4.0 if left else -4.0, -8.0)


## The sheet for this look and style. `size`: "full" (your own), "others", "crowd". `first`: ahead of everyone else's. The
## caller holds it: release() it when done. `style` "lit": in no style, to be lit by the world (PlayerStudio, LitFigure).
static func acquire(look: Dictionary, style := "", size := "others", first := false) -> Sheet:
	var clean := PlayerLook.drawable(look)
	if style == "":
		style = String(clean.get("style", "soft"))
	var key := "%s|%s|%s" % [size, style, _said(clean)]
	var s: Sheet = _sheets.get(key)
	if s == null:
		s = _new_sheet(key, PlayerSheetPlan.for_style(size, style), style)
		if not (size == "people" and use_baked and _baked(s)):
			_instance()._start(s, clean, style, first)
	elif s.users == 0:
		_spare.erase(key)
	s.users += 1
	return s


## One standing picture of this look, facing us, `fine` pixels a game pixel (Pixel has only its own size, to be shown crisp).
## `first`: ahead of the other stills. Hold it like a sheet.
static func acquire_still(look: Dictionary, style := "", fine := 4, first := false) -> Sheet:
	var clean := PlayerLook.drawable(look)
	if style == "":
		style = String(clean.get("style", "soft"))
	if style == "pixel":
		fine = PlayerSheetPlan.DENSITY
	var key := "still%d|%s|%s" % [fine, style, _said(clean)]
	var s: Sheet = _sheets.get(key)
	if s == null:
		s = _new_sheet(key, PlayerSheetPlan.of("still", fine), style)
		s.still = true
		_instance()._start(s, clean, style, first)
	elif s.users == 0:
		_spare_stills.erase(key)
	s.users += 1
	return s


## A look as a sheet's key says it. No hat is left unsaid, so the sheets of the game's own people (baked before there were hats)
## are still found.
static func _said(look: Dictionary) -> String:
	if String(look.get("hat", "")) == "":
		look = look.duplicate()
		look.erase("hat")
		look.erase("hat_color")
	return JSON.stringify(look, "", true)


static func _new_sheet(key: String, plan: PlayerSheetPlan, style: String) -> Sheet:
	var s := Sheet.new()
	s.key = key
	s.plan = plan
	s.smooth = style != "pixel"
	_sheets[key] = s
	return s


## Gets everything slow about the first people out of the way while a loading screen is up: the model is loaded, and one
## picture drawn each way (Pixel's, and the smooth styles'), which is when the graphics chip's programs are made.
static func warm() -> void:
	for style: String in ["soft", "pixel"]:
		var s := acquire_still(PlayerLook.starter(), style, PlayerSheetPlan.DENSITY)
		if s.done > 0:
			release(s)
		else:
			s.changed.connect(func() -> void: release(s), CONNECT_ONE_SHOT)


## The PNG a sheet of the game's own people is kept in.
static func baked_file(key: String) -> String:
	return key.sha256_text().substr(0, 16) + ".png"


static func _baked(s: Sheet) -> bool:
	if _people.is_empty():
		_people = WorldData.load_json(BAKED_LIST)
	var file := baked_file(s.key)
	if not _people.has(file) or not ResourceLoader.exists(BAKED_DIR + file):
		return false
	s.texture = load(BAKED_DIR + file)
	s.anchors = _people[file]["anchors"]
	for h in _people[file]["hands"]:
		s._hands.append(Vector2(h[0], h[1]))
	s.done = s.plan.shots.size()
	for shot in s.plan.shots:
		s._has[shot["action"]] = true
	return true


static func release(s: Sheet) -> void:
	if s == null or s.users <= 0:
		return
	s.users -= 1
	if s.users > 0 or s._dead:
		return
	if s.still:
		_spare_stills.append(s.key)
		var bytes := 0
		for key in _spare_stills:
			bytes += (_sheets[key] as Sheet).plan.bytes()
		while bytes > SPARE_STILL_BYTES and _spare_stills.size() > 1:
			var old: Sheet = _sheets[_spare_stills.pop_front()]
			bytes -= old.plan.bytes()
			_drop(old)
		return
	_spare.append(s.key)
	while _spare.size() > KEEP_SPARE:
		_drop(_sheets[_spare.pop_front()])


## Lets go of every sheet nobody holds.
static func forget_spares() -> void:
	for spare: Array[String] in [_spare, _spare_stills]:
		while not spare.is_empty():
			_drop(_sheets[spare.pop_front()])


static func _drop(s: Sheet) -> void:
	s._dead = true
	_sheets.erase(s.key)
	s.texture = null
	if is_instance_valid(s._vp):
		s._vp.queue_free()


## Is anything still being drawn?
static func busy() -> bool:
	return _node != null and not (_node._stills.is_empty() and _node._first.is_empty() and _node._rest.is_empty())


## How many sheets there are, held or spare.
static func count() -> int:
	return _sheets.size()


static func _instance() -> PlayerSheets:
	if _node == null or not is_instance_valid(_node):
		_node = PlayerSheets.new()
		_node.name = "PlayerSheets"
		_node.studio = PlayerStudio.new()
		_node.add_child(_node.studio)      # before any sheet: it's drawn first
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:                   # (there's none yet in a unit test)
			tree.root.add_child.call_deferred(_node)
	return _node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # behind the gate and the welcome card too, which pause the world
	process_priority = -100      # before the things that draw this frame


func _start(s: Sheet, look: Dictionary, style: String, first: bool) -> void:
	s.set_meta("look", [look, style])
	if s.still:
		if first:
			_stills.push_front([s, s.plan.shots[0]])
		else:
			_stills.append([s, s.plan.shots[0]])
		return
	_open(s, _studio_for(s))
	var mine := []
	for shot in s.plan.shots:
		mine.append([s, shot])
	if first:
		_first.push_front(mine.pop_front())
		_rest = mine + _rest
	else:
		_first.append(mine.pop_front())
		_rest.append_array(mine)


## What a sheet needs to be drawn: its colours worked out, and a picture to draw into. (A still's wait until its turn comes.)
func _open(s: Sheet, by: PlayerStudio) -> void:
	var of: Array = s.get_meta("look")
	s.remove_meta("look")
	s._ink = by.ink(of[0], of[1])
	s._vp = PlayerStudio._flat(s.plan.pixels() * (Vector2i(1, 2) if s._ink.two_halves() else Vector2i.ONE))
	s._vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE      # then never: shots are added to what's there
	s._vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s._vp.gui_disable_input = true
	s._quad = by.new_quad(s._ink)
	s._vp.add_child(s._quad)
	if s._ink.two_halves():
		s._turned = by.new_turned_quad()
		s._vp.add_child(s._turned)
	add_child(s._vp)
	s.texture = s._vp.get_texture()
	s._hands.resize(s.plan.columns * s.plan.rows.size() * 2)
	s._hands.fill(Vector2.INF)


## Who draws this sheet: a finer still has a studio of its own, made when first asked for, and so do the finer sheets of a world
## that shows people more finely (PlayerSheetPlan.for_style).
func _studio_for(s: Sheet) -> PlayerStudio:
	if s.plan.density == PlayerSheetPlan.DENSITY:
		return studio
	var which: Variant = s.plan.density if s.still else "%d full" % s.plan.density
	if not _panel_studios.has(which):
		var made := PlayerStudio.new(1 if s.still else PlayerStudio.PLACES, s.plan.density)
		_panel_studios[which] = made
		add_child(made)
		move_child(made, 0)
	return _panel_studios[which]


func _process(delta: float) -> void:
	_wait -= 1
	if _wait <= 0 and next():
		_wait = every
	if not _panel_studios.is_empty():
		_panel_rest += delta
		if _panel_rest > PANEL_REST and not _any_panel():
			for made: PlayerStudio in _panel_studios.values():
				made.queue_free()
			_panel_studios = {}


func _any_panel() -> bool:
	_panel_rest = 0.0
	for s: Sheet in _sheets.values():
		if (s.still and s.users > 0) or (not s.still and s.plan.density != PlayerSheetPlan.DENSITY and not s.whole()):
			return true
	return false


## Draws the next shot. False when there's nothing to draw, or the last one hasn't been: a minimised window runs the game
## without drawing it, and a shot asked for then would be lost.
func next() -> bool:
	var frame := Engine.get_frames_drawn()
	if frame == _asked_at and not _undrawn:
		return false
	while busy():
		var queue := _stills if not _stills.is_empty() else (_first if not _first.is_empty() else _rest)
		var job: Array = queue.pop_front()
		var s: Sheet = job[0]
		if s._dead:
			continue
		if s.still and s.users == 0:      # nobody wants it any more
			_spare_stills.erase(s.key)
			_drop(s)
			continue
		var by := _studio_for(s)
		if s._ink == null:
			_open(s, by)
		var shot: Dictionary = job[1]
		var hands := by.shoot(s._ink, shot, s._quad, s._vp, s._turned)
		if s.done == 0:
			s.anchors = by.heights(s._ink.look)
		if not shot["lying"]:
			var from: int = shot["at"].x * s.plan.rows.size() * 2
			for i in hands.size():
				s._hands[from + i] = hands[i]
		s.done += 1
		s._asked_at = frame
		_asked_at = frame
		if s.whole():
			_finish(s)
		if shot["last"] or s.done == 1:      # standing still shows one picture of "idle", and it comes first
			s._has[shot["action"]] = true
			s.changed.emit()
		return true
	return false


## The sheet is done: what drew it goes, once it has been drawn.
func _finish(s: Sheet) -> void:
	await RenderingServer.frame_post_draw
	if is_instance_valid(s._quad):
		s._quad.queue_free()
	if is_instance_valid(s._turned):
		s._turned.queue_free()
	s._quad = null
	s._turned = null
	s._ink = null
