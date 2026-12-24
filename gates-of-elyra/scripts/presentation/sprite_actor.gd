class_name SpriteActor
extends RefCounted
## Draws one frame of a directional, animated character sheet — the sprite counterpart
## to VectorActor. Pure presentation: handed the actor's facing/speed/time each frame, it
## picks the right row (facing) and column (walk phase) and blits it, anchored bottom-centre
## so feet sit on the ground exactly like SpriteSlot/VectorActor.
##
## Sheet convention (see tools/gen_player_sprite.py):
##   rows = facings: "down", "side", "up"   (left = the "side" row drawn flipped)
##   cols = a walk cycle (the first walk_frames columns); idle_frame picks the resting pose —
##   one of the walk frames, or a column after them (the wardrobe's standing pose, col 8).
##
## All metadata lives in art.json so the look stays data-driven. A malformed/short sheet
## degrades gracefully (clamped frames), keeping the silent-fallback discipline.
##
## A PLAYER'S SHEET is another matter (PlayerSheets: made from the 3D model; its cfg has a "plan"): five directions, a walk
## and a run whose legs turn over by the ground covered (StrideClock), and its own pictures for sitting, lying, holding and
## breathing. `pick` says which of its pictures shows someone, and `draw` draws it.

const MOVE_GATE := 8.0   # matches PlayerView's walk gate (player_controller.gd)
const SIT_DROP := 3.0 + PlayerSheetPlan.SOLE    # a seated figure is drawn this much lower than its sheet has it: what every seat's height was tuned to


## A player's drawable layers (PlayerView.avatar_layers(): the look's sheet, or nothing while it's built),
## drawn in a pose: for the things that draw a player again elsewhere (shadows, reflections, figures).
static func draw_layers(ci: CanvasItem, layers: Array, params: Dictionary) -> void:
	if not layers.is_empty():
		draw(ci, layers[0]["tex"], params, layers[0]["cfg"])


## cfg keys (from art.json's character entry):
##   frame:[w,h], fps:float, walk_frames:int, idle_frame:int, dirs:{down,side,up -> row}
##   scale (game pixels a texel; 0.5 for a sheet drawn at twice the size, the rig's smooth styles; default 1),
##   below (game pixels of the cell under the feet; default 8), still (show the standing pose even when moving:
##   a rig sheet whose walk isn't built yet). Seats' lift and clip are in game pixels.
## `raw` draws `tex` as given, skipping the brick rebuild (portraits in panels).
static func draw(ci: CanvasItem, tex: Texture2D, params: Dictionary, cfg: Dictionary, raw := false) -> void:
	if not raw and ci.has_meta("lit_body"):
		return   # a room painted by light draws them itself (LitFigure)
	if cfg.has("plan"):
		_draw_player(ci, tex, params, cfg, raw)
		return
	if not raw and ci.has_meta("brick_cell"):
		# A brick world draws everyone rebuilt out of bricks, at game size (a 2x sheet is brought down first).
		var shrink := roundi(1.0 / float(cfg.get("scale", 1.0)))
		tex = BrickLook.for_actor(ci, tex, cfg.get("frame", [32, 32]), shrink)
		if shrink > 1:
			cfg = cfg.duplicate()
			var f: Array = cfg.get("frame", [32, 32])
			cfg["frame"] = [int(f[0]) / shrink, int(f[1]) / shrink]
			cfg["scale"] = 1.0
	elif not raw:
		var redrawn := ScratchLook.redrawn(ci, tex, cfg)   # a scratchboard world redraws everyone
		if not redrawn.is_empty():
			tex = redrawn[0]
			cfg = redrawn[1]
	var facing: Vector2 = params.get("facing", Vector2.DOWN)
	var speed: float = params.get("speed", 0.0)
	var t: float = params.get("time", 0.0)
	# SITTING or LYING on a seat (SeatLogic): the seat's facing and pose. A sheet with real pose frames
	# (`sit_frame`, `lie_frame`: the wardrobe's) uses them; one without falls back to the standing frame
	# lifted onto the seat with the legs' lowest rows left out (`lift`, `clip`).
	var sit: Dictionary = params.get("sit", {})
	var pose_col := -1          # the sheet's pose column, or -1 for the fallback
	var lie_flat := false       # lying across the screen: the lie frame, in the first row
	if not sit.is_empty():
		facing = sit.get("face", facing)
		speed = 0.0
		if String(sit.get("pose", "sit")) == "lie":
			# Head the way the seat faces. Across the screen it's the lie frame's first row (lying in profile,
			# face up, head LEFT in the sheet, so mirrored for a head to the right); along it (a lounger running
			# up the screen) its last row, the figure upright with its eyes shut.
			var f: Vector2 = facing if facing.length() > 0.01 else Vector2.RIGHT
			if cfg.has("lie_frame"):
				pose_col = int(cfg["lie_frame"])
				lie_flat = absf(f.x) >= absf(f.y)
				if not lie_flat:
					facing = Vector2.UP   # (picks the sheet's "up" row: the upright lying figure)
		elif cfg.has("sit_frame"):
			pose_col = int(cfg["sit_frame"])
	elif params.get("hold", false) and cfg.has("hold_frame") and float(params.get("speed", 0.0)) <= MOVE_GATE:
		# HOLDING something out in both hands (a fishing rod while the line is out), standing still
		pose_col = int(cfg["hold_frame"])

	var frame: Array = cfg.get("frame", [32, 32])
	var fw := int(frame[0])
	var fh := int(frame[1])
	var sheet := tex.get_size()
	var cols_total := maxi(1, int(sheet.x) / fw)
	var rows_total := maxi(1, int(sheet.y) / fh)

	# Which way are we facing? Same few facts VectorActor derives, so the two looks agree.
	var fdir := facing
	if fdir.length() < 0.01:
		fdir = Vector2.DOWN
	fdir = fdir.normalized().rotated(-PerspectiveView.view_yaw)  # SPIKE (Horizon): face relative to the view
	var dirs: Dictionary = cfg.get("dirs", {"down": 0, "side": 1, "up": 2})
	var row := int(dirs.get("down", 0))
	var flip := false
	if fdir.y < -0.5:
		row = int(dirs.get("up", 2))
	elif absf(fdir.x) > 0.35:
		row = int(dirs.get("side", 1))
		flip = fdir.x < 0.0   # the sheet faces right; mirror it for left
	else:
		row = int(dirs.get("down", 0))
	row = clampi(row, 0, rows_total - 1)

	# Walk cycle: advance with time when moving, hold the idle pose when still.
	var walk_frames := clampi(int(cfg.get("walk_frames", cols_total)), 1, cols_total)
	var idle_frame := clampi(int(cfg.get("idle_frame", 0)), 0, cols_total - 1)
	var fps: float = cfg.get("fps", 8.0)
	var col := idle_frame
	if speed > MOVE_GATE and not cfg.get("still", false):
		col = int(t * fps) % walk_frames
	if pose_col >= 0:
		col = clampi(pose_col, 0, cols_total - 1)
		if lie_flat:
			flip = facing.x > 0.0
			row = clampi(int(dirs.get("down", 0)), 0, rows_total - 1)

	var region := Rect2(col * fw, row * fh, fw, fh)
	# Anchor bottom-centre at the node origin (feet on the ground), like SpriteSlot.draw.
	var k: float = cfg.get("scale", 1.0)
	var dw := fw * k
	var dh := fh * k
	var dest := Rect2(-dw * 0.5, float(cfg.get("below", 8.0)) - dh, dw, dh)
	if not sit.is_empty():
		var real := pose_col >= 0
		var clip := clampf(float(sit.get("pose_clip" if real else "clip", 0)), 0.0, dh - 1.0)
		region.size.y -= clip / k
		dest.size.y -= clip
		dest.position.y -= float(sit.get("pose_lift" if real else "lift", 0.0))
	if flip:
		# Mirror around the origin via a scale transform (reliable, unlike a negative Rect2).
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
		ci.draw_texture_rect_region(tex, dest, region)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_texture_rect_region(tex, dest, region)


# ------------------------------------------------------------------ a player's sheet

## Which picture of a player's sheet shows them: [column, row, mirrored, columns wide, the action]. `params`, beside those
## above: `stride`, whoever draws them's own StrideClock (their legs follow the ground they cover; without one they stand);
## `steady`, an evened-out speed to choose between walking and running by; `glide`, strides a second for someone skating.
static func pick(params: Dictionary, cfg: Dictionary) -> Array:
	var plan: PlayerSheetPlan = cfg["plan"]
	var has: Dictionary = cfg["has"]
	var facing: Vector2 = params.get("facing", Vector2.DOWN)
	var speed: float = params.get("speed", 0.0)
	var time: float = params.get("time", 0.0)
	var sit: Dictionary = params.get("sit", {})
	if not sit.is_empty():
		facing = sit.get("face", facing)
		speed = 0.0
		if String(sit.get("pose", "sit")) == "lie" and has.has("lie_up"):
			# Head the way the seat faces. Lying across the screen their head is to the left in the sheet; for a seat that
			# runs up the screen (a lounger) there's one picture, seen from above.
			var f := facing if facing.length() > 0.01 else Vector2.RIGHT
			if absf(f.x) >= absf(f.y):
				return [plan.column("lie"), 0, f.x > 0.0, 2, "lie"]
			return [plan.column("lie_up"), 1, false, 1, "lie_up"]
	if facing.length() < 0.01:
		facing = Vector2.DOWN
	var turn := posmod(roundi((facing.angle() - PerspectiveView.view_yaw) / (PI / 4.0)), 8)      # 0 right, 2 down, 4 left, 6 up
	var row := plan.row_of(FACINGS[turn])
	var flip := turn >= 3 and turn <= 5
	if not sit.is_empty():
		return [plan.column("sit"), row, flip, 1, "sit"] if has.has("sit") else [0, row, flip, 1, "idle"]
	var gaits: Array = cfg["gaits"]
	if speed > MOVE_GATE and not gaits.is_empty():
		if params.has("glide"):
			var g: Dictionary = gaits[0]
			return [int(g["col"]) + posmod(int(time * float(params["glide"]) * int(g["frames"])), int(g["frames"])), row, flip, 1, "walk"]
		var clock: StrideClock = params.get("stride")
		if clock != null:
			return [clock.column(cfg, speed, time, float(params.get("steady", -1.0))), row, flip, 1, "walk"]
	elif params.get("hold", false) and speed <= MOVE_GATE and has.has("hold"):
		return [plan.column("hold"), row, flip, 1, "hold"]
	var breaths: int = cfg["idle_cols"]
	return [int(fposmod(time / float(cfg["breath"]), 1.0) * breaths) if breaths > 1 else 0, row, flip, 1, "idle"]


## For each eighth of a turn from facing right, the way the clock goes: which of PlayerSheetPlan.ROWS. The left ones are the
## right ones mirrored.
const FACINGS: Array[int] = [2, 1, 0, 1, 2, 3, 4, 3]


## `params` may carry `shown`, a picture picked already.
static func _draw_player(ci: CanvasItem, tex: Texture2D, params: Dictionary, cfg: Dictionary, raw: bool) -> void:
	var shown: Array = params["shown"] if params.has("shown") else pick(params, cfg)
	if shown.is_empty():
		return
	var col: int = shown[0]
	var wide: int = shown[3]
	var action: String = shown[4]
	if not raw:
		var redrawn := ScratchLook.redrawn(ci, tex, cfg, col)   # a world with its own medium redraws everyone in it
		if not redrawn.is_empty():
			tex = redrawn[0]
			cfg = redrawn[1]
			if not redrawn[2]:      # not this picture yet: they stand
				col = 0
				wide = 1
				action = "idle"
	var cell := Vector2(cfg["frame"][0], cfg["frame"][1])
	var k: float = cfg["scale"]
	var at := PalSprite.cell_at(cfg, col, shown[1])
	var region := Rect2(Vector2(at) * cell, Vector2(cell.x * wide, cell.y))
	var size := region.size * k
	var dest := Rect2(-size.x * 0.5, float(cfg["below"]) - size.y, size.x, size.y)
	var sit: Dictionary = params.get("sit", {})
	if not sit.is_empty():
		var clip := float(sit.get("pose_clip", 0))
		var drop := PlayerSheetPlan.SOLE
		if action == "sit":
			drop = SIT_DROP
			clip += 3.0 if clip > 0.0 else 0.0      # it's counted up from where the picture's edge would be, undropped
		clip = minf(clip, size.y - 1.0)
		region.size.y -= clip / k
		dest.size.y -= clip
		dest.position.y += drop - float(sit.get("pose_lift", 0.0))
	if shown[2]:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
		ci.draw_texture_rect_region(tex, dest, region)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_texture_rect_region(tex, dest, region)
