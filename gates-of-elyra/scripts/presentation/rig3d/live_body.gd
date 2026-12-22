class_name LiveBody
extends Node
## The player's OWN companion, drawn live (docs/3d-character-rigs-plan.md, "Drawn live"): works out how it holds itself
## (LivePose, a dozen times a second) and has that drawn from its 3D model (LiveRig), for CompanionView to draw where
## its sheet would go. Everyone else's companion keeps its sheet. In a shape nobody has modelled yet there's nothing to
## show here, and the sheet is drawn as ever.

## This machine turned out not to be able to draw it after all (_look_once): draw its sheet instead.
signal gave_up

## Tests only: run without a screen, where nothing can be drawn (the poses are still worked out).
static var in_tests := false
static var _looked := false     # the first picture of the session has been looked at...
static var _failed := false     # ...and wasn't one

var _pose: LivePose
var _rigs: Dictionary = {}      # species -> LiveRig, kept, since it comes back to its shapes
var _rig: LiveRig               # of the shape it's wearing, or null
var _species := ""
var _coat := 0
var _drawn := false             # there's a picture of this shape
var _since := 0.0               # seconds since the pose was last worked out
var _sheet: Dictionary = {}     # the picture's layout, for PalSprite and CharacterAnchors


## Whether this machine can draw it: a headless test or server draws nothing, and see _look_once.
static func can_draw() -> bool:
	return not _failed and (in_tests or DisplayServer.get_name() != "headless")


static func failed() -> bool:
	return _failed


## `cfg` is companion.json's "live_body". `shapes`: every species it may turn into; the ones with a model are readied now,
## so that the first shift doesn't hitch (a browser takes a moment over a shader it hasn't met).
func setup(cfg: Dictionary, shapes: Array, rng_seed: int = 0) -> void:
	_pose = LivePose.new(cfg, rng_seed)
	for species in shapes:
		var rig := LiveRig.make(String(species))
		if rig == null:
			continue
		_rigs[String(species)] = rig
		add_child(rig)
		rig.show_pose(_pose.dials, _pose.facing, 0.0, 0)
	if not _looked and not _rigs.is_empty() and DisplayServer.get_name() != "headless":
		_look_in_a_second()


## Nobody's phone may leave them with an invisible companion. So once a session, a second in (when the graphics chip is
## no longer busy with a new world), one picture is read back and looked at. If it isn't one, it's sheets from here on.
func _look_in_a_second() -> void:
	get_tree().create_timer(1.0).timeout.connect(_look_once.bind(Engine.get_frames_drawn()))


func _look_once(drawn_before: int) -> void:
	if _looked:
		return
	if Engine.get_frames_drawn() < drawn_before + 3:   # nothing's being drawn at all (a minimised window): look later
		_look_in_a_second()
		return
	_looked = true
	if (_rigs.values()[0] as LiveRig).drew_itself():
		return
	_failed = true
	push_warning("LiveBody: this graphics chip can't draw the companion's 3D model, so it's drawn from its sheet")
	gave_up.emit()


## It's this animal now, in this coat. How it's holding itself carries straight over.
func wear(species: String, variant: int) -> void:
	if species == _species and variant == _coat:
		return
	_species = species
	_coat = variant
	_rig = _rigs.get(species)
	_drawn = false
	if _rig != null:
		_rig.set_coat(variant)
		_sheet = _rig.sheet()


## Is there a picture to draw?
func showing() -> bool:
	return _rig != null and _drawn


func texture() -> Texture2D:
	return _rig.texture()


## The picture's layout: its feet on the origin whichever way it's turned, its head where this pose has it.
func sheet() -> Dictionary:
	return _sheet


## A beat its mind just had (LivePose.cue).
func cue(kind: String) -> void:
	if _pose != null:
		_pose.cue(kind)


## It has just appeared, facing this way.
func face(dir: Vector2) -> void:
	_pose.face(dir)


## Once a frame: is it time to work the pose out again? (Then `hold` it, with the facts of the moment.)
func due(delta: float) -> bool:
	_since += delta
	return _rig != null and (not _drawn or _since >= 1.0 / _pose.rate())


## Work out how it holds itself now (the facts: LivePose.update) and have it drawn, if it has moved at all. The picture is
## ready in this same frame.
func hold(facts: Dictionary) -> void:
	var moved := _pose.update(minf(_since, 0.25), facts)
	_since = 0.0
	if _drawn and not moved:
		return
	_rig.show_pose(_pose.dials, _pose.facing, _pose.stride, _pose.frame)
	_drawn = true
	var foot := float(_rig.kind.foot)
	_sheet["feet"] = [foot - _rig.foot_gap(_pose.facing)]
	_sheet["head_top"] = float(_rig.kind.cell) - foot - _rig.head_top()


## How far into the spring of its step it is, 0 (a foot down) to 1.
func spring() -> float:
	return _pose.spring()


## For the debug readout.
func debug_state() -> Dictionary:
	return { "posture": _pose.posture(), "facing": _pose.facing, "head": _pose.dials[LivePose.HEAD_YAW], "shape": _species, "drawn": showing() }
