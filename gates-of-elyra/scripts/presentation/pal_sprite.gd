class_name PalSprite
extends RefCounted
## Draws a real-animal sprite from a pal sheet (data/pals.json + tools/gen_pals.py, art in
## tools/pixelart) — the shared drawing core behind both the ambient PalView and the bonded
## companion's daemon form. Given the sheet, a look direction and a speed, it picks the right
## facing row + motion column and blits it, anchored feet-on-ground. An optional idle bounce and
## a squash/stretch let the same rig carry the companion's little reaction beats (a perk pop, a
## hop dip) on top of the flat sheet; ambient pals pass neither and render exactly as before.
##
## Sheet convention:
##   cols = motion frames (col 0 = the rest pose without an idle loop); rows = the RIGHT-handed facing family
##   (down, down_right, right, up_right, up) — the left family is that row mirrored. A sheet that
##   carries an IDLE loop (tools/pixelart/gait.py: a tail swish, a blink, a breath) keeps it in the
##   'idle_cols' columns right after the motion frames, played at 'idle_fps' while standing still.
##
## Pure presentation; nothing here reads game state. Pixel-crisp: integer-ish translations plus a
## gentle vertical scale about the ground line (which can shimmer a touch, but stays subtle).

const MOVE_GATE := 4.0   # px/sec of eased motion that counts as "moving"
const HOVER_Y := 8.0     # with no gaps known, the cell's bottom sits this far below the origin (the old rule)


## params: look (Vector2 facing/attention), speed (px/s), time (s), bounce (px, +down), squash
##         (+pop up / -dip down), offset (Vector2 px nudge, e.g. a shy creature shrinking back), tilt (radians,
##         a slow head-cock while the companion listens; default 0), modulate (a Color the frame is drawn with;
##         default white: Lingerlong tints a companion standing in a painted evening), stride (the drawer's own
##         StrideClock: with a sheet that has "gaits", the legs follow the ground covered, not the time), pose (sitting,
##         lying down...: a name in the sheet's "poses", or "" for up on its feet) and pose_frame (which of its
##         pictures). cfg:
##         frame:[w,h], fps, cols, rows:{down,down_right,right,up_right,up},
##         animate_idle (keep cycling while still — floaters), idle_cols (resting-loop frames after
##         the motion columns, 0 = none: rest on col 0), idle_fps, feet (the empty cell under the feet per row,
##         PalView.foot_gaps: the drawn feet land exactly on the origin), hover (px a floater's underside is drawn
##         above it), size (the species' size, for hover), density (sheet pixels per game pixel, default 1),
##         faces_itself (one cell, already facing the right way: a companion drawn live, LiveRig).
##
## The origin is the ground point: a standing animal's feet are drawn on it, whatever its size or sheet, so
## anything attached to it (a glow, a shadow, a wading line) puts the ground at y = 0 (CharacterAnchors).
static func draw(ci: CanvasItem, tex: Texture2D, params: Dictionary, cfg: Dictionary) -> void:
	if tex == null or ci.has_meta("solid_body"):   # (in a garden in real 3D it is the model itself: AntGarden)
		return
	var lit: Variant = ci.get_meta("lit_body") if ci.has_meta("lit_body") else null   # a room painted by light draws its own (LitFigure)
	# Not on its feet: its other sheet (PalView.posed). In a world that redraws everyone it stays standing for the few
	# frames that sheet takes, rather than show for a moment as it was.
	var pose := {} if lit != null or params.get("pose", "") == "" else PalView.posed(cfg, params["pose"])
	var redrawn := []
	if not pose.is_empty() and ci.has_meta("redrawn_in"):
		redrawn = ScratchLook.redrawn(ci, pose["tex"], pose["sheet"])
		if redrawn.is_empty():
			pose = {}
	elif pose.is_empty() and ci.has_meta("redrawn_pose"):
		ci.remove_meta("redrawn_pose")
	if not pose.is_empty():
		tex = pose["tex"]
		cfg = pose["sheet"]
	# A brick world draws everyone rebuilt out of bricks, at game size: a denser sheet is brought down first, so
	# its cells are `dense` times smaller in the texture we get back.
	var dense := 1
	if ci.has_meta("brick_cell"):
		dense = maxi(1, int(cfg.get("density", 1)))
		if pose.is_empty():
			tex = BrickLook.for_actor(ci, tex, cfg.get("frame", [32, 32]), dense)
	if redrawn.is_empty():
		redrawn = ScratchLook.redrawn(ci, tex, cfg)   # ...and a world with its own medium redraws them in that
	if not redrawn.is_empty():
		tex = redrawn[0]
		cfg = redrawn[1]
	var look: Vector2 = params.get("look", Vector2.DOWN)
	look = look.rotated(-PerspectiveView.view_yaw)  # SPIKE (Horizon): face relative to the view
	var speed: float = params.get("speed", 0.0)
	var t: float = params.get("time", 0.0)
	var bounce: float = params.get("bounce", 0.0)
	var squash: float = params.get("squash", 0.0)
	var offset: Vector2 = params.get("offset", Vector2.ZERO)
	var tilt: float = params.get("tilt", 0.0)   # radians, about the feet-line origin (a head-cock while listening)

	var frame: Array = cfg.get("frame", [32, 32])
	var fw := int(frame[0])
	var fh := int(frame[1])
	var fps: float = cfg.get("fps", 10.0)
	var cols := maxi(1, int(cfg.get("cols", 8)))
	var rows: Dictionary = cfg.get("rows", {})

	var moving := speed > MOVE_GATE
	var rf := _facing_row(look, rows)
	var row := int(rf[0])
	var flip := bool(rf[1])
	if bool(cfg.get("faces_itself", false)):
		row = 0
		flip = false
	# A hovering creature (a world's native floater) keeps its motion cycle running at rest, so it
	# drifts and ripples rather than freezing on the idle frame.
	var col := 0
	var idle_cols := int(cfg.get("idle_cols", 0))
	var clock: StrideClock = params.get("stride")
	if not pose.is_empty():
		col = int(cfg["pose_col"]) + int(params.get("pose_frame", 0))
	elif moving and clock != null and StrideClock.has_gaits(cfg):
		col = clock.column(cfg, -speed if bool(params.get("reverse", false)) else speed, t)   # by the ground covered (or its wingbeat)
	elif moving or bool(cfg.get("animate_idle", false)):
		col = int(t * fps) % cols
		if bool(params.get("reverse", false)):
			col = cols - 1 - col   # stepping backwards: the same stride, played the other way
	elif idle_cols > 0:
		# Offset each drawer's loop by its node id so a flock standing together never blinks in unison.
		var phase := float(ci.get_instance_id() % 997) * 0.37
		col = cols + int((t + phase) * float(cfg.get("idle_fps", 5.0))) % idle_cols
	if pose.is_empty() and clock != null and not StrideClock.flight(cfg).is_empty():
		offset.y += clock.height(cfg, moving and clock.in_air(cfg), t)   # a bird taking off, or landing
	if ci.has_meta("redrawn_in"):   # (made of clay: a new pose 12 times a second)
		var held := StopMotion.hold(ci, [tex, cfg, col, row, flip, bounce, squash, tilt])
		tex = held[0]
		cfg = held[1]
		col = held[2]
		row = held[3]
		flip = held[4]
		bounce = held[5]
		squash = held[6]
		tilt = held[7]
		frame = cfg.get("frame", [32, 32])
		fw = int(frame[0])
		fh = int(frame[1])
	if lit != null:
		(lit as LitFigure).pose_animal(col, row, flip, offset + Vector2(0.0, bounce), squash)
		return
	var at := cell_at(cfg, col, row)
	if not pose.is_empty() and ci.has_meta("brick_cell"):   # (just this pose's pictures, seen from here)
		var first := cell_at(cfg, int(cfg["pose_col"]), row)
		tex = BrickLook.some_cells(ci, tex, Rect2i(first, Vector2i(int(cfg["pose_frames"]), 1)), frame, dense)
		at -= first
	var region := Rect2(float(at.x * fw) / dense, float(at.y * fh) / dense, float(fw) / dense, float(fh) / dense)
	# A sheet with 2 pixels to a game pixel ("density": Bobbledown's smooth creatures, the animals baked from 3D
	# rigs) has cells twice the world size, drawn at `scale` 0.5.
	var sc: float = cfg.get("scale", 1.0)
	var dest := Rect2(-fw * 0.5 * sc, cell_bottom(cfg, row) - fh * sc, fw * sc, fh * sc)

	# Fold the left-facing mirror, the reaction squash (scaled about the ground line so it pops from
	# its feet, not its centre) and the idle bounce into one transform. With squash=0, bounce=0 and
	# no flip this is the identity — so an ambient pal renders pixel-for-pixel as it did untransformed.
	var sy := 1.0 + squash
	var sx := -1.0 if flip else 1.0
	ci.draw_set_transform(offset + Vector2(0.0, bounce), tilt, Vector2(sx, sy))
	ci.draw_texture_rect_region(tex, dest, region, params.get("modulate", Color.WHITE))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## How far below the origin the cell's bottom edge is drawn for facing `row`: the art's gap under the feet,
## scaled, so the feet stand on the origin; a hovering creature ("hover" px, PalView.hover_of) is raised that
## much, its underside in the air. A sheet with no gaps known keeps the old HOVER_Y.
static func cell_bottom(cfg: Dictionary, row: int) -> float:
	var feet: Array = cfg.get("feet", [])
	if feet.is_empty():
		return HOVER_Y
	var size := float(cfg.get("size", 1.0))
	return float(feet[clampi(row, 0, feet.size() - 1)]) * float(cfg.get("scale", 1.0)) - float(cfg.get("hover", 0.0)) * size


## The right-handed facing row for a look vector, plus whether to mirror (the left family).
static func _facing_row(dir: Vector2, rows: Dictionary) -> Array:
	if dir.length() < 0.01:
		dir = Vector2.DOWN
	var octant := roundi(dir.angle() / (PI / 4.0))  # 0=right, positive = screen-down
	match octant:
		0: return [int(rows.get("right", 2)), false]
		1: return [int(rows.get("down_right", 1)), false]
		2: return [int(rows.get("down", 0)), false]
		3: return [int(rows.get("down_right", 1)), true]
		-1: return [int(rows.get("up_right", 3)), false]
		-2: return [int(rows.get("up", 4)), false]
		-3: return [int(rows.get("up_right", 3)), true]
		_: return [int(rows.get("right", 2)), true]  # 4/-4 = left


## Where a cell of the sheet is in the texture. A very wide sheet is folded, into bands `wrap` columns wide: the one with
## an animal's poses, and any redrawn in a world's own medium that would be too wide (ScratchLook.layout).
static func cell_at(cfg: Dictionary, col: int, row: int) -> Vector2i:
	var wrap := int(cfg.get("wrap", 0))
	if wrap <= 0:
		return Vector2i(col, row)
	return Vector2i(col % wrap, row + (col / wrap) * int(cfg.get("wrap_rows", 1)))
