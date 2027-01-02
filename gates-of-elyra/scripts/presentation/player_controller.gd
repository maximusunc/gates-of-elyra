class_name PlayerView
extends Node2D
## The player avatar: reads input, moves smoothly, and draws a simple placeholder
## figure. Movement is presentation/input concern, kept light. It exposes
## `velocity` so the companion's brain can anticipate where the player is heading.
##
## Input is intentionally forgiving: arrow keys (ui_* actions), WASD (physical keys
## so it works on any layout), and an optional on-screen joystick for touch.

@export var speed := 118.0
var pace := 1.0                       # how much quicker than usual just now (a spring in your step: EffectsLayer)
@export var accel := 11.0
@export var joystick_path: NodePath
# How fast a REMOTE puppet eases toward its latest received transform. Remote state lands ~20 Hz;
# we render at 60 fps by lerping toward the newest sample, so a friend's avatar glides, not steps.
const REMOTE_LERP_RATE := 14.0
# A remote update this far from where the puppet stands is a jump (the owner was set down somewhere else in
# the world), not a walk: the puppet is put there at once instead of sliding across the map.
const REMOTE_SNAP_DIST := 256.0

var velocity := Vector2.ZERO
var _joystick: Node = null
var _time := 0.0
var _facing := Vector2.DOWN  # eased toward the movement direction, held when still
var _style: ArtStyle
# The player's LOOK (PlayerLook: kind, style, sliders, features, clothes, colours) and the sheet it is drawn
# from (PlayerSheets: made from the 3D model a pose a frame, shared by everyone who looks the same).
# _avatar_layers is that sheet as the one drawable layer the drawing code takes ({tex, cfg}), empty until its
# standing pose is drawn; it's refreshed only when the sheet changes, never per frame. A new look, or a sheet of
# another size, waits as _coming until there's enough of it to change over without a gap.
var _look: Dictionary = {}
var _size := ""                      # which of the sheet sizes (PlayerSheetPlan)
var _sheet: PlayerSheets.Sheet = null
var _coming: PlayerSheets.Sheet = null
var _avatar_layers: Array = []
var _stride := StrideClock.new()     # their legs, by the ground they cover
var _steady := 0.0                   # a remote's speed, evened out: whether they walk or run
var _shown: Array = []               # the picture they're drawn with now (SpriteActor.pick)
var _shown_seat := -1
var _solids: Array = []
var _bounds := Rect2()
var _body_radius := 6.0
var _margin := 2.0
var _collide := false
# Networked PUPPET mode. A locally-controlled avatar (_is_local, the default) reads input and
# collides. A REMOTE puppet (set via set_remote() before it enters the tree) runs NEITHER: it's
# driven purely by transforms arriving over Net and smoothed toward here, never reads input, and
# never touches the local save — its look comes from the friend's identity packet (apply_look).
var _is_local := true
var _target_pos := Vector2.ZERO       # latest position received from the owner (remote only)
var _target_facing := Vector2.DOWN    # latest facing received from the owner (remote only)
# Whether this remote puppet is near the screen (PresenceDirector decides, a few times a second). Off it, the
# puppet does no work at all: it is placed straight at each update and its node stops processing.
var _remote_awake := true

# ── SITTING (Lingerlong; SeatLogic) ──
## This world's seats (null in a world without any). Shared by every avatar in it: set by the world when it's built.
static var seats: SeatLogic = null
## Fired when the local avatar gets up from a seat (a step on the stick, or stand_up()).
signal stood_up
var _seat := -1              # the seat this avatar is drawn sitting on (still, on its anchor), or -1
var _was_moving := true      # so the seat is looked up only when we stop (not every frame)
var _sitting := false        # LOCAL: sat down on purpose (held in place, no collision until we get up)
var _stand_to := Vector2.ZERO

## SLIPPERY GROUND (Drifthallow's skating): while set, the avatar glides instead of walking. { accel, speed, fps }:
## `accel` (low: speed builds slowly and carries on when you let go) and `speed` replace the walk's, and `fps` is the
## stride's frame rate (long slow pushes); coasting with the stick let go shows the standing pose. A world's own
## director sets it (for a friend's puppet too, for the pose) and clears it; empty is ordinary walking. (`fps` counts
## eight pictures to a stride.)
var glide: Dictionary = {}
var _coasting := false


## Mark this avatar a REMOTE puppet. MUST be called after instantiate() and before add_child(),
## so the flag is set before _ready runs (no input wiring, no local save load).
func set_remote() -> void:
	_is_local = false


func is_local() -> bool:
	return _is_local


## The local avatar's current facing, for the world to fold into its broadcast packet.
func facing() -> Vector2:
	return _facing


## The look this avatar is drawn with (empty before one is applied).
func look() -> Dictionary:
	return _look


## Draw this avatar with a look (the local player's from the server, a friend's from their identity, a
## townsperson's from the world spec). The look is cleaned (PlayerLook), so a malformed or hostile one
## can never break the avatar. The same look arriving again costs nothing: a friend re-sends their whole
## identity whenever anything in it changes (what they hold, their companion's shape).
## `style` is for the game's own people, who are all Soft: their sheets are drawn ahead of time (PlayerSheets) and hold only
## what they do.
func apply_look(look: Dictionary, style := "") -> void:
	var clean := PlayerLook.drawable(look)
	var size := "full" if _is_local else ("others" if _size == "" else _size)
	if style != "":
		clean["style"] = style
		size = "people"
	if _sheet != null and clean == _look and size == _size:
		return
	_look = clean
	_size = size
	_send_for_sheet()


## How much a remote puppet's sheet holds: "others", or "crowd" where many are drawn (CrowdBudget.sheet_size).
func set_sheet_size(size: String) -> void:
	if _is_local or size == _size or _size == "people":
		return
	_size = size
	if not _look.is_empty():
		_send_for_sheet()


## Have the sheet drawn in another style than the look's own: a world's (OtherworldLook).
func set_sheet_style(style: String) -> void:
	set_meta("sheet_style", style)
	if not _look.is_empty():
		_send_for_sheet()


func _send_for_sheet() -> void:
	_let_go(_coming)
	# The local player's own sheet is built ahead of everyone else's.
	# (a world of paper puppets has everyone's sheet drawn as one: OtherworldLook)
	_coming = PlayerSheets.acquire(_look, String(get_meta("sheet_style", "")), _size, _is_local)
	_coming.changed.connect(_refresh_avatar)
	_refresh_avatar()


func _let_go(s: PlayerSheets.Sheet) -> void:
	if s != null:
		if s.changed.is_connected(_refresh_avatar):
			s.changed.disconnect(_refresh_avatar)
		PlayerSheets.release(s)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_let_go(_sheet)
		_let_go(_coming)
		_sheet = null
		_coming = null


## Feed a remote puppet the owner's latest transform. We only STORE it here; _process eases the
## body toward it so motion stays smooth between the ~20 Hz samples. Pure presentation: this never
## moves a local avatar (the world only calls it on puppets).
func set_remote_state(pos: Vector2, face: Vector2) -> void:
	if face.length() > 0.01:
		_target_facing = face.normalized()
	var jump := position.distance_to(pos) > REMOTE_SNAP_DIST
	_target_pos = pos
	if jump or not _remote_awake:
		_settle_remote()
	elif position == pos:
		# Already there (just spawned on its spot): look the seat up now, not a frame later.
		_redraw_if_pose_changed()
	if _remote_awake:
		set_process(true)


## Wake this remote puppet (near the screen: it eases toward each update and animates) or put it to sleep
## (off screen: it is placed at each update and its node, and the things in its hands, stop processing).
func set_remote_awake(on: bool) -> void:
	if _is_local or on == _remote_awake:
		return
	_remote_awake = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		set_process(true)
	else:
		_settle_remote()


## Put a remote puppet exactly where its owner is, standing, facing their way.
func _settle_remote() -> void:
	position = _target_pos
	velocity = Vector2.ZERO
	_steady = 0.0
	_facing = _target_facing
	_redraw_if_pose_changed()


## Hand the avatar the world's barriers to collide against (trees, props, water, edge).
func set_solids(solids: Array, bounds: Rect2, body_radius: float, margin: float) -> void:
	_solids = solids
	_bounds = bounds
	_body_radius = body_radius
	_margin = margin
	_collide = true


func _ready() -> void:
	# Crisp pixel art: nearest-neighbour sampling on this node only, so the dropped-in
	# sprite stays sharp when the 640x360 view is scaled up — without touching how the
	# procedural world is filtered.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if joystick_path != NodePath(""):
		_joystick = get_node_or_null(joystick_path)
	# (No art style of its own: the rig draws the person. Loading one here cost every townsperson a parse of
	# art.json.) The look lives on the SERVER (Server.Look): the world applies ours once it's loaded, a friend's puppet
	# takes theirs from their identity, a townsperson theirs from the world. Nothing is built before that,
	# so no sheet is made for a default look that's about to be replaced.


## The sheet changed (its standing pose is drawn, or its run is, or there's a new look): take it up as the one drawable
## layer. Never per frame.
func _refresh_avatar() -> void:
	# Change over once the new one can show what they're doing: standing is enough for someone who stands.
	if _coming != null and _coming.done > 0 and (_sheet == null or _coming.whole() or (_sheet.whole() and _coming.has("run") and _seat < 0)):
		_let_go(_sheet)
		_sheet = _coming
		_coming = null
		if _sheet.whole():
			_sheet.changed.disconnect(_refresh_avatar)
	_avatar_layers = []
	if _sheet != null and _sheet.done > 0:
		var cfg := _sheet.cfg()
		_avatar_layers = [{ "tex": _sheet.texture, "cfg": cfg, "palette": "" }]
		# Every style is drawn at twice the size and shown at half: filtered (Pixel by a shader that keeps its pixels even).
		if has_meta("brick_cell"):
			texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		else:
			CrispPixels.dress(self, cfg)
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shown = []      # a new picture
	_redraw_if_pose_changed()


## Hand the avatar its shared art direction (palette + light). Called by the world.
func set_style(style: ArtStyle) -> void:
	_style = style


func _process(delta: float) -> void:
	_time += delta
	if not _is_local:
		_process_remote(delta)
		return
	var dir := _input_direction()
	if _sitting:
		# Held on the seat (its anchor is inside the furniture's collision) until a step gets us up.
		if dir.length() < 0.2:
			velocity = Vector2.ZERO
			return
		stand_up()
	var spd := speed
	var acc := accel
	if not glide.is_empty():
		spd = float(glide.get("speed", speed))
		acc = float(glide.get("accel", accel))
		_coasting = dir.length() < 0.2
	var desired := dir * spd * pace
	# Exponential smoothing -> snappy but not robotic. (1 - e^(-k*dt)) is a
	# framerate-independent lerp weight.
	velocity = velocity.lerp(desired, 1.0 - exp(-acc * delta))
	var before := position
	# Keep out of barriers; reconcile velocity to the real (possibly slid) displacement
	# so facing/walk-cycle reflect what actually happened, not the blocked intent.
	if _collide:
		position = Solids.walk(before, velocity * delta, _body_radius, _solids, _bounds, _margin)
		velocity = (position - before) / maxf(delta, 0.0001)
	else:
		position += velocity * delta
	# Face where we're heading; hold the last facing when standing still.
	if velocity.length() > 8.0:
		_facing = _facing.lerp(velocity.normalized(), 1.0 - exp(-8.0 * delta))
	_redraw_if_pose_changed()


## A REMOTE puppet: no input, no collision (its owner is authoritative over it). We just glide
## toward the latest received position, deriving velocity from that movement so the same
## walk-cycle/facing code lights up — and fall back to the owner's last reported facing when it's
## standing still. This is what turns ~20 Hz samples into smooth, alive motion on our screen.
## Once it has arrived and turned, it stops processing until the next update wakes it: a crowd standing
## about costs nothing a frame, and nothing relies on updates arriving at a steady rate.
func _process_remote(delta: float) -> void:
	var before := position
	position = position.lerp(_target_pos, 1.0 - exp(-REMOTE_LERP_RATE * delta))
	if position.distance_squared_to(_target_pos) < 0.01:
		position = _target_pos
	velocity = (position - before) / maxf(delta, 0.0001)
	_steady = lerpf(_steady, velocity.length(), 1.0 - exp(-6.0 * delta))
	var aim := velocity.normalized() if velocity.length() > 8.0 else _target_facing
	_facing = _facing.lerp(aim, 1.0 - exp(-8.0 * delta))
	if position == _target_pos and _facing.distance_squared_to(_target_facing) < 0.0001:
		_settle_remote()
		set_process(false)
		return
	_redraw_if_pose_changed()


## Repaint only when the picture would actually change: when their sheet has another one for the way they face, the
## step they're on, the breath they're at or the seat they've taken. Moving them is the node's position, which needs no
## repaint. So someone standing is painted once, and someone walking about ten times a second, not every frame: a crowd
## (the Bazaar's 78 people) costs next to nothing.
func _redraw_if_pose_changed() -> void:
	# Sitting is a pure function of where we are and whether we're still: looked up once as we stop.
	var moving := velocity.length() > SpriteActor.MOVE_GATE
	if moving:
		_seat = -1
	elif _was_moving:
		_seat = seats.seated(position, true) if seats != null else -1
	_was_moving = moving
	if _avatar_layers.is_empty():
		return   # nothing to draw yet (the sheet is still being built): a redraw comes when it's ready
	if not _shown.is_empty() and _seat == _shown_seat and StopMotion.posed(self):
		return   # (made of clay: they hold this pose for the rest of the picture)
	var shown := SpriteActor.pick(_pose(), _avatar_layers[0]["cfg"])
	if shown != _shown or _seat != _shown_seat:
		_shown = shown
		_shown_seat = _seat
		queue_redraw()


## How they look right now, as SpriteActor takes it.
func _pose() -> Dictionary:
	var pose := { "facing": _facing, "speed": velocity.length(), "time": _time, "stride": _stride, "sit": _seat_spec(), "hold": _holding }
	if not _is_local:
		pose["steady"] = _steady
	if not glide.is_empty():
		pose["glide"] = float(glide.get("fps", 8.0)) / 8.0
		if _coasting:
			pose["speed"] = 0.0
	return pose


func _seat_spec() -> Dictionary:
	return seats.seat(_seat) if _seat >= 0 and seats != null and _seat < seats.size() else {}


## LOCAL: sit down on a seat: set onto its anchor `at` (inside the furniture, so no collision while sat) and
## held there until a step on the stick (or stand_up) sets us down at `stand_to`, in front of it.
func sit(at: Vector2, stand_to: Vector2) -> void:
	position = at
	velocity = Vector2.ZERO
	_stand_to = stand_to
	_sitting = true
	refresh_seat()


## LOCAL: get up from the seat we're on (to the spot in front of it).
func stand_up() -> void:
	if not _sitting:
		return
	_sitting = false
	position = _stand_to
	_seat = -1
	_was_moving = true
	_redraw_if_pose_changed()
	stood_up.emit()


## How high one of the figure's anchors is above the feet, in game pixels, as a NEGATIVE y (up): "hand" (hanging at
## their side), "shoulder" or "top" (of the head). Sat on a seat in a sitting pose it comes down with them, and goes up as
## the seat lifts them. They follow tall and short looks. Before there's a picture: the starting look's numbers.
func anchor_y(name: String) -> float:
	var a: Dictionary = _sheet.anchors if _sheet != null else {}
	var y: float = a.get(name, {"hand": 8.0, "shoulder": 15.0, "top": 26.0}.get(name, 0.0))
	if String(_seat_spec().get("pose", "")) == "sit":
		y -= float(a.get("sit", 0.0)) + SpriteActor.SIT_DROP
	return -y * _larger() - _seat_lift()


## How much larger than their sheet they're drawn: a world painted by light draws everyone a little larger (LitFigure).
func _larger() -> float:
	return LitFigure.PERSON if has_meta("lit_body") else 1.0


## Where one of the figure's parts is drawn (CharacterAnchors): the feet stand on the origin; sat on a seat, the
## figure is lifted by the seat's pose_lift, and its hand, shoulder and head come down with the sitting pose.
func anchor(name: String) -> Vector2:
	match name:
		"ground":
			return Vector2.ZERO
		"feet":
			return Vector2(0, -_seat_lift())
		"middle":
			return Vector2(0, lerpf(-_seat_lift(), anchor_y("top"), 0.45))
		"hand":
			return hand()
	return Vector2(0, anchor_y(name))


## Where the hand they carry things in is in the picture they're drawn with now: their right, which is the near one from the
## side (someone facing left is drawn as facing right, mirrored, so there it stands in for their left).
func hand() -> Vector2:
	if _sheet == null or _shown.is_empty() or int(_shown[3]) != 1:
		return Vector2(-5.0 * _larger(), anchor_y("hand"))
	return _in_picture(_sheet.hand(_shown[0], _shown[1]))


## Where their hands meet on a grip held out in front of them (is_holding).
func grip() -> Vector2:
	return _in_picture((_sheet.hand(_shown[0], _shown[1]) + _sheet.hand(_shown[0], _shown[1], true)) * 0.5)


func _in_picture(p: Vector2) -> Vector2:
	if _shown[2]:
		p.x = -p.x
	if _shown[4] == "sit":
		p.y += SpriteActor.SIT_DROP
	return p * _larger() - Vector2(0, _seat_lift())


## Whether they face straight away from us: only then is what's in their hand behind them.
func faces_away() -> bool:
	return faces().normalized().y < -0.92


## The way they face as seen on screen (a world seen in perspective turns under them).
func faces() -> Vector2:
	return _facing.rotated(-PerspectiveView.view_yaw)


func _seat_lift() -> float:
	if _seat < 0 or seats == null or _seat >= seats.size():
		return 0.0
	return float(seats.seat(_seat).get("pose_lift", 0.0))


## Whether what they carry is put by out of sight: sat or lying down, a rod on the back, an axe or a lantern has nowhere
## to go. (Something they're using comes out again: HeldItemView.keep_out, a line in the water.)
func hands_free() -> bool:
	return _seat >= 0


func is_sitting() -> bool:
	return _sitting


## The seat this avatar is drawn sitting on, or -1.
func seat_index() -> int:
	return _seat


## Look again for a seat under us now (we were just set down somewhere while already still).
func refresh_seat() -> void:
	_was_moving = true
	_redraw_if_pose_changed()


## Turn to face `dir` while standing (casting a line toward the water). Walking turns you as usual.
func look_toward(dir: Vector2) -> void:
	if dir.length() < 0.01:
		return
	_facing = dir.normalized()
	_redraw_if_pose_changed()


## False while a menu is up over the live world (the Gateway's picker, the wardrobe): the world keeps
## running — it's shared, so it can't pause — but your own steering stands down, so keys typed into a
## search box or a held stick don't walk you off. The avatar eases to a stop rather than freezing.
var input_enabled := true


func _input_direction() -> Vector2:
	var v := Vector2.ZERO
	if not input_enabled:
		return v
	v.x = Input.get_axis("ui_left", "ui_right")
	v.y = Input.get_axis("ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		v.y += 1.0
	if _joystick != null:
		v += _joystick.direction
	# SPIKE (Horizon): in a turning perspective view, "up" is into the screen, whichever way that faces.
	return v.limit_length(1.0).rotated(PerspectiveView.view_yaw)


func _draw() -> void:
	# One draw: the look's sheet, in this pose. (Nothing at all for the moment the sheet is being built.)
	if _avatar_layers.is_empty() or _shown.is_empty():
		return
	var layer: Dictionary = _avatar_layers[0]
	SpriteActor.draw(self, layer["tex"], { "shown": _shown, "sit": _seat_spec() }, layer["cfg"])


## HOLDING something out in both hands (RodView, while the line is out): drawn in the sheet's holding pose
## (hands up on the grip, grip()) while standing still.
var _holding := false


func set_holding(on: bool) -> void:
	if on != _holding:
		_holding = on
		_redraw_if_pose_changed()


func is_holding() -> bool:
	return not _shown.is_empty() and _shown[4] == "hold"


## The look's sheet as the drawable layers ([{tex, cfg}], or empty while it's built), read-only: for things that
## draw this avatar again elsewhere (Lanternfold's shadow on the screen).
func avatar_layers() -> Array:
	return _avatar_layers


## Read-only, for a REFLECTION of this player (Stillglass's mirror lake): their sheet and the picture of it they're
## drawn with. { layers: Array, shown: Array, sit: Dictionary }; layers is empty until there's something to mirror.
func reflection_pose() -> Dictionary:
	return { "layers": _avatar_layers, "shown": _shown, "sit": _seat_spec() }


## Which size of sheet that picture is from ("": none yet).
func sheet_size() -> String:
	return _sheet.plan.size_name if _sheet != null else ""
