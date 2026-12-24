class_name SpriteActor
extends RefCounted
## Draws a person (a player, or one of the game's own) from their sheet (PlayerSheets: made from the 3D model): five
## directions, a walk and a run whose legs turn over by the ground covered (StrideClock), and pictures of their own for
## sitting, lying, holding and breathing. `pick` says which of them shows someone; `draw` draws it, standing on the origin.
## Pure presentation: handed the actor's facing, speed and time each frame. (Animals: PalSprite.)

const MOVE_GATE := 8.0   # matches PlayerView's walk gate (player_controller.gd)
const SIT_DROP := 3.0 + PlayerSheetPlan.SOLE    # a seated figure is drawn this much lower than its sheet has it: what every seat's height was tuned to


## A player's drawable layers (PlayerView.avatar_layers(): the look's sheet, or nothing while it's built),
## drawn in a pose: for the things that draw a player again elsewhere (shadows, reflections, figures).
static func draw_layers(ci: CanvasItem, layers: Array, params: Dictionary) -> void:
	if not layers.is_empty():
		draw(ci, layers[0]["tex"], params, layers[0]["cfg"])


## Which picture of a player's sheet shows them: [column, row, mirrored, columns wide, the action]. `params`: `facing`,
## `speed` (px a second), `time`; `sit`, the seat they're on (SeatLogic), or `hold`, something held out in both hands;
## `stride`, whoever draws them's own StrideClock (their legs follow the ground they cover; without one they stand);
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


## `cfg`: the sheet's own (PlayerSheets.Sheet.cfg). `params`: as for pick, or `shown`, a picture picked already. `raw` draws the
## sheet as it is, even in a world that redraws everyone (portraits in panels).
static func draw(ci: CanvasItem, tex: Texture2D, params: Dictionary, cfg: Dictionary, raw := false) -> void:
	if not raw and (ci.has_meta("lit_body") or ci.has_meta("solid_body")):
		return   # a room painted by light draws them itself (LitFigure), and so does a garden in real 3D (AntGarden)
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
