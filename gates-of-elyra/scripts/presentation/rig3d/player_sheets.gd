class_name PlayerSheets
extends Node
## The sprite sheets live-drawn players are shown from (docs/player-3d-look-plan.md, step 3): made from the 3D model by
## PlayerStudio, laid out by PlayerSheetPlan. NOT IN THE GAME YET: RigSheets still draws everyone.
##
## One sheet per look, style and size, shared by everyone who looks the same, and kept a while after nobody does. They are
## made one shot (a pose, from every direction) a frame, whoever they're for: first everyone's standing pose, so a crowd is
## there quickly, then each one's run, walk and the rest. A sheet is one picture on the graphics chip; nothing is read back.
##
## A Node under the scene tree's root (one, made on first use), because viewports only draw there.

const KEEP_SPARE := 8              # sheets nobody uses any more, kept in case they come back

static var every := 1              # frames between shots (1: one every frame)
static var _node: PlayerSheets = null
static var _sheets := {}           # key -> Sheet
static var _spare: Array[String] = []

var studio: PlayerStudio
var _first: Array = []             # [Sheet, shot] waiting: everyone's standing pose
var _rest: Array = []              # ...and everything else
var _wait := 0


## One look's sheet. Hold it with acquire()/release(); `changed` fires as more of it is there to be shown.
class Sheet extends RefCounted:
	signal changed
	var key := ""
	var plan: PlayerSheetPlan
	var texture: Texture2D
	var users := 0
	var done := 0                  # shots drawn
	var _ink: PlayerStudio.Ink
	var _vp: SubViewport
	var _quad: ColorRect
	var _has := {}                 # action -> all its pictures are drawn
	var _dead := false

	## Is this action ready to be shown? (Until it is, show them standing.)
	func has(action: String) -> bool:
		return _has.has(action)

	func whole() -> bool:
		return done >= plan.shots.size()


## The sheet for this look and style. `size`: "full" (your own), "others", "crowd". `first`: ahead of everyone else's. The
## caller holds it: release() it when done.
static func acquire(look: Dictionary, style := "", size := "others", first := false) -> Sheet:
	var clean := PlayerLook.clean(look)
	if style == "":
		style = String(clean.get("style", "soft"))
	var key := "%s|%s|%s" % [size, style, JSON.stringify(clean, "", true)]
	var s: Sheet = _sheets.get(key)
	if s == null:
		s = Sheet.new()
		s.key = key
		s.plan = PlayerSheetPlan.of(size)
		_sheets[key] = s
		_instance()._start(s, clean, style, first)
	elif s.users == 0:
		_spare.erase(key)
	s.users += 1
	return s


static func release(s: Sheet) -> void:
	if s == null or s.users <= 0:
		return
	s.users -= 1
	if s.users > 0:
		return
	_spare.append(s.key)
	while _spare.size() > KEEP_SPARE:
		_drop(_sheets[_spare.pop_front()])


## Lets go of every sheet nobody holds.
static func forget_spares() -> void:
	while not _spare.is_empty():
		_drop(_sheets[_spare.pop_front()])


static func _drop(s: Sheet) -> void:
	s._dead = true
	_sheets.erase(s.key)
	s.texture = null
	if is_instance_valid(s._vp):
		s._vp.queue_free()


## Is anything still being drawn?
static func busy() -> bool:
	return _node != null and not (_node._first.is_empty() and _node._rest.is_empty())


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
	process_priority = -100      # before the things that draw this frame


func _start(s: Sheet, look: Dictionary, style: String, first: bool) -> void:
	s._ink = studio.ink(look, style)
	s._vp = PlayerStudio._flat(s.plan.pixels())
	s._vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE      # then never: shots are added to what's there
	s._vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s._vp.gui_disable_input = true
	s._quad = studio.new_quad(s._ink)
	s._vp.add_child(s._quad)
	add_child(s._vp)
	s.texture = s._vp.get_texture()
	var mine := []
	for shot in s.plan.shots:
		mine.append([s, shot])
	if first:
		_first.push_front(mine.pop_front())
		_rest = mine + _rest
	else:
		_first.append(mine.pop_front())
		_rest.append_array(mine)


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait <= 0 and next():
		_wait = every


## Draws the next shot. False when there's nothing to draw.
func next() -> bool:
	while busy():
		var job: Array = (_first if not _first.is_empty() else _rest).pop_front()
		var s: Sheet = job[0]
		if s._dead:
			continue
		var shot: Dictionary = job[1]
		studio.shoot(s._ink, s.plan, shot, s._quad, s._vp)
		s.done += 1
		if shot["last"] or s.done == 1:      # standing still shows one picture of "idle", and it comes first
			s._has[shot["action"]] = true
			s.changed.emit()
		if s.whole():
			_finish(s)
		return true
	return false


## The sheet is done: what drew it goes, once it has been drawn.
func _finish(s: Sheet) -> void:
	await RenderingServer.frame_post_draw
	if is_instance_valid(s._quad):
		s._quad.queue_free()
	s._quad = null
	s._ink = null
