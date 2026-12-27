class_name ReflectionPuppet
extends Node2D
## One mirrored actor on Stillglass's lake: a node that draws a player (their look's sheet) or an
## animal (a pal sheet: your companion's, a friend's, or the odd one the lake shows instead) the way that
## actor draws itself, but UPSIDE DOWN: the node is flipped (scale.y = -1) about the waterline, so the same
## drawing code (SpriteActor / PalSprite) that draws the real actor draws its image, no copy of the
## art and no render target. Its ShaderMaterial (assets/reflect.gdshader) clips it to the water, silvers it
## and ripples it. Presentation only; ReflectionLayer places and feeds it every frame.

var _kind := ""            # "player" | "pal" | ""
var _pose: Dictionary = {}
var _mat: ShaderMaterial


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	scale = Vector2(1.0, -1.0)


func set_shader_material(m: ShaderMaterial) -> void:
	_mat = m
	material = m


func material_ref() -> ShaderMaterial:
	return _mat


## Be drawn in the same medium as the one it mirrors (ScratchLook).
func draw_like(actor: Node) -> void:
	if actor.has_meta("redrawn_in") and not has_meta("redrawn_in"):
		set_meta("redrawn_in", actor.get_meta("redrawn_in"))
		texture_filter = TEXTURE_FILTER_LINEAR


## Feed the pose to draw (the actor's `reflection_pose()`), and which kind of drawing it is.
func set_pose(kind: String, pose: Dictionary) -> void:
	_kind = kind
	_pose = pose
	if kind == "pal" and bool((pose.get("sheet", {}) as Dictionary).get("smooth", false)):
		texture_filter = TEXTURE_FILTER_LINEAR
	queue_redraw()


## Put the image's feet at `foot_y` (where the mirrored feet land, world y) under x. The node is flipped about
## its origin, where every character's feet are drawn (CharacterAnchors), so they stay on it.
func place(x: float, foot_y: float) -> void:
	position = Vector2(x, foot_y)


func _draw() -> void:
	if _pose.is_empty():
		return
	if _kind == "player":
		var layers: Array = _pose.get("layers", [])
		if not layers.is_empty():
			texture_filter = TEXTURE_FILTER_LINEAR      # (drawn at twice the size, shown at half)
			SpriteActor.draw_layers(self, layers, { "shown": _pose["shown"], "sit": _pose["sit"] })
	elif _kind == "pal" and _pose.get("tex") != null:
		PalSprite.draw(self, _pose["tex"], { "look": _pose.get("look", Vector2.DOWN), "speed": _pose.get("speed", 0.0), "time": _pose.get("time", 0.0), "stride": _pose.get("stride"),
			"pose": _pose.get("pose", ""), "pose_frame": _pose.get("pose_frame", 0) },
			_pose.get("sheet", {}))
