class_name PalView
extends Node2D
## An AMBIENT PAL puppet with a real animal species — the sprite-sheet sibling of the
## brainless CompanionView puppet AmbientPalDirector spawns. Same contract, different
## body: the server's ambient sim owns the motion; this node only eases toward the
## latest authoritative spot (set_remote_state) and draws the right frame. Purely
## presentation — no brain, no collision, no interaction, exactly like the puppet path.
##
## Sheet convention (data/pals.json + tools/gen_pals.py; art in tools/pixelart):
##   cols = 8 motion frames, col 0 = idle; rows = the RIGHT-handed facing family
##   (down, down_right, right, up_right, up) — the left family is this row mirrored,
##   the same derivation directions.py uses. A bird flies between spots (one of its "gaits", StrideClock).

const REMOTE_LERP_RATE := 14.0  # match CompanionView's remote easing so pals move alike
const LOOK_LERP_RATE := 6.0
const PACE_RATE := 5.0
# A world's native creatures notice someone walking up (see react_to): within NOTICE_RANGE a "shy" one
# shrinks back (up to SHY_BACKOFF px, purely a drawn nudge — the server still owns where it really is)
# and a "friendly" one turns to face you and bobs. REACT_RATE is how fast either eases in and out.
const NOTICE_RANGE := 80.0
const SHY_BACKOFF := 16.0
const REACT_RATE := 5.0

static var _registry: Dictionary = {}
static var _head_tops: Dictionary = {}   # species -> top row of the animal in its standing cell (see head_top)
static var _foot_gaps: Dictionary = {}   # species -> per facing row, the empty cell under its feet (see foot_gaps)
static var _settled: Dictionary = {}    # data/pal_poses.json

var _tex: Texture2D
var _fw := 32
var _fh := 32
var _fps := 10.0
var _cols := 8
var _gaits: Array = []   # how far each stride carries it (StrideClock), for an animal baked from a rig
var _stride := StrideClock.new()
var _idle_cols := 0
var _idle_fps := 5.0
var _feet: Array = []   # the empty cell under its feet per facing row (foot_gaps)
var _hover := 0.0
var _anchor_sheet: Dictionary = {}   # what CharacterAnchors.of_animal needs (built once per species)
var _rows: Dictionary = {}
var _scale := 1.0  # draw scale: the species' size, halved for a smooth @2x sheet (see _frame_of)
var _density_px := 1  # sheet pixels per game pixel
var _smooth := false  # a smooth @2x sheet: linearly filtered (pixel art stays crisp at any size)

var _target_pos := Vector2.ZERO
var _look := Vector2.DOWN
var _target_look := Vector2.DOWN
var _speed := 0.0
var _time := 0.0
# Native-creature extras from the registry (all off for the meadow animals): a soft halo of light,
# a motion cycle that keeps running while it hovers, and how it reacts to people.
var _glow := Color(0, 0, 0, 0)
var _animate_idle := false
var _temperament := ""
var _lore := ""
var _species := ""
var _coat := 0
# Eased reaction state: 0..1 how strongly it's reacting, the nudge it has backed off by, and where the
# person it noticed stands (local space-free: a world position).
var _react := 0.0
var _shy_off := Vector2.ZERO
var _notice_pos := Vector2.ZERO
var _pulse := 0.0  # a brief brightening when examined
var bare := false  # its world draws its body itself (GlowWood): this node only says where it is


static func registry() -> Dictionary:
	if _registry.is_empty():
		_registry = WorldData.load_json("res://data/pals.json")
	return _registry


## Whether a seed's species can be drawn: the registry knows it AND its sheet imported.
## Anything else falls back to the companion puppet, keeping old seeds valid.
static func supported(species: String, variant: int) -> bool:
	var reg := registry()
	if not (reg.get("species", {}) as Dictionary).has(species):
		return false
	return ResourceLoader.exists(_sheet_path(reg, species, variant))


static func _sheet_path(reg: Dictionary, species: String, variant: int) -> String:
	var entry: Dictionary = (reg.get("species", {}) as Dictionary).get(species, {})
	var n := int(entry.get("variants", 1))
	# "hd": true — a smooth, anti-aliased sheet baked at twice the world size (Bobbledown's round
	# creatures, tools/gen_bobbledown.py): <species>_<v>@2x.png, cells 2 x "frame", drawn at half size.
	var suffix := "@2x" if bool(entry.get("hd", false)) else ""
	return "res://assets/pals/%s_%d%s.png" % [species, clampi(variant, 0, n - 1), suffix]


## The cell size and draw scale of a species' sheet: [frame: Array, scale: float]. The scale is the
## species' real-world "size" (data/pals.json: a wolf over a fox over a cat, down to a little bird),
## divided by the sheet's density (a smooth @2x sheet's cells are twice the world size, and so are a rig-baked
## animal's). A species may have its own "cell" size in game px, e.g. wider than it's tall for a long tail.
static func _frame_of(reg: Dictionary, species: String) -> Array:
	var entry: Dictionary = (reg.get("species", {}) as Dictionary).get(species, {})
	var cell: Array = entry.get("cell", reg.get("frame", [32, 32]))
	var d := _density(reg, species)
	return [[int(cell[0]) * d, int(cell[1]) * d], _size_in(reg, species) / float(d)]


## Sheet pixels per game pixel: 1 for the hand-drawn animals, 2 for a smooth @2x sheet ("hd") or one baked from a
## 3D rig ("density": 2).
static func _density(reg: Dictionary, species: String) -> int:
	if _is_hd(reg, species):
		return 2
	return maxi(1, int((reg.get("species", {}) as Dictionary).get(species, {}).get("density", 1)))


## The column that shows it standing still: 0 for most sheets; the first idle column for one whose motion
## frames are all mid-stride ("stand_col": the animals baked from 3D rigs).
static func _stand_col(reg: Dictionary, species: String) -> int:
	return maxi(0, int((reg.get("species", {}) as Dictionary).get(species, {}).get("stand_col", 0)))


## The square of a sheet that shows the animal standing, facing `facing` ("right", "down", ...): for a portrait.
## A cell wider than it is tall is trimmed at both sides, so every animal's portrait comes out the same size.
static func portrait_rect(sheet: Dictionary, facing: String) -> Rect2:
	var frame: Array = sheet.get("frame", [32, 32])
	var w := float(frame[0])
	var h := float(frame[1])
	var side := minf(w, h)
	var row := int((sheet.get("rows", {}) as Dictionary).get(facing, 0))
	return Rect2(float(sheet.get("stand_col", 0)) * w + (w - side) * 0.5, float(row) * h + (h - side), side, side)


static func _is_hd(reg: Dictionary, species: String) -> bool:
	return bool((reg.get("species", {}) as Dictionary).get(species, {}).get("hd", false))


## Whether it's drawn from smooth, anti-aliased art, so it's filtered: "hd", or an animal in the players' Soft look.
static func _is_smooth(reg: Dictionary, species: String) -> bool:
	return _is_hd(reg, species) or bool((reg.get("species", {}) as Dictionary).get(species, {}).get("smooth", false))


static func _size_in(reg: Dictionary, species: String) -> float:
	return clampf(float((reg.get("species", {}) as Dictionary).get(species, {}).get("size", 1.0)), 0.1, 4.0)


## The top of the animal in its sheet's standing cell (the front one, row 0), in world px from the cell's top at
## draw size 1: about 3 for a wolf, 17 for a little bird, since each animal is drawn at its own size in the art.
## Read off the sheet once per species, so whatever sits over its head (an emote) sits just over it. A species whose
## tail stands over its head from the front (the cat) names another facing to read it from ("head_row").
static func head_top(species: String, variant: int = 0) -> float:
	if _head_tops.has(species):
		return float(_head_tops[species])
	var reg := registry()
	var top := 3.0
	if supported(species, variant):
		var tex: Texture2D = load(_sheet_path(reg, species, variant))
		var img: Image = tex.get_image() if tex != null else null
		if img != null:
			if img.is_compressed():
				img.decompress()
			var fr := _frame_of(reg, species)
			var frame: Array = fr[0]
			var entry: Dictionary = (reg.get("species", {}) as Dictionary).get(species, {})
			var row := int((reg.get("rows", {}) as Dictionary).get(String(entry.get("head_row", "down")), 0))
			var used := img.get_region(Rect2i(_stand_col(reg, species) * int(frame[0]), row * int(frame[1]), int(frame[0]), int(frame[1]))).get_used_rect()
			if used.size.y > 0:
				top = float(used.position.y)
				if row > 0:   # each facing's feet are at their own height in the cell; anchors count from row 0's
					var gaps := foot_gaps(species, variant)
					top += float(gaps[row]) - float(gaps[0])
				top /= float(_density(reg, species))
	_head_tops[species] = top
	return top


## The empty cell under the animal's feet in each facing row of its sheet (the standing pose), in the sheet's
## own texels: 5 for a cat, 4 for a bird (an @2x sheet's are twice its world px). PalSprite sets the cell that
## much (scaled) below the origin, so whatever the art leaves under the paws, the feet stand exactly on it. Read
## off the sheet once per species, like head_top, counting only solid pixels.
static func foot_gaps(species: String, variant: int = 0) -> Array:
	if _foot_gaps.has(species):
		return _foot_gaps[species]
	var reg := registry()
	var gaps: Array = []
	if supported(species, variant):
		var tex: Texture2D = load(_sheet_path(reg, species, variant))
		var img: Image = tex.get_image() if tex != null else null
		if img != null:
			if img.is_compressed():
				img.decompress()
			var frame: Array = _frame_of(reg, species)[0]
			var fw := int(frame[0])
			var fh := int(frame[1])
			var rows := mini(img.get_height() / fh, 8)
			var stand_x := _stand_col(reg, species) * fw
			for r in rows:
				var low := lowest_solid(img, Rect2i(stand_x, r * fh, fw, fh))
				gaps.append(float(fh - low) if low > 0 else -1.0)
			var stand := float(gaps[0]) if not gaps.is_empty() else 0.0
			for r in gaps.size():
				if float(gaps[r]) < 0.0:
					gaps[r] = stand
	_foot_gaps[species] = gaps
	return gaps


## The row just under the lowest SOLID pixel (alpha over a half) in `rect` of `img`, from the rect's top, or 0 if
## it's empty. Faint glow or shading under a creature doesn't count as its feet.
static func lowest_solid(img: Image, rect: Rect2i) -> int:
	for y in range(rect.size.y - 1, -1, -1):
		for x in rect.size.x:
			if img.get_pixel(rect.position.x + x, rect.position.y + y).a > 0.5:
				return y + 1
	return 0


## How high a species' underside floats over the ground, in world px at size 1, or 0 for one that stands on it
## ("hover" in data/pals.json: a world's floaters, a lumejelly a pixel up, a puffkin six).
static func hover_of(species: String) -> float:
	return maxf(0.0, float((registry().get("species", {}) as Dictionary).get(species, {}).get("hover", 0.0)))


static func hovers(species: String) -> bool:
	return hover_of(species) > 0.0


## How big a species is drawn relative to its sheet (its "size" in data/pals.json, 1.0 if unset).
static func size_of(species: String) -> float:
	return _size_in(registry(), species)


## Everything needed to DRAW a species as pal art: its sheet texture, the (registry-clamped) coat
## variant actually worn, and the PalSprite layout dict. {} when the species/variant can't be drawn.
## The one home of the sheet convention for every non-PalView renderer of pal art — the companion's
## daemon form and the first-meeting flock both draw through this.
static func sheet_info(species: String, variant: int) -> Dictionary:
	var reg := registry()
	if not supported(species, variant):
		return {}
	var declared := int((reg.get("species", {}) as Dictionary).get(species, {}).get("variants", 1))
	return {
		"tex": load(_sheet_path(reg, species, variant)),
		"variant": clampi(variant, 0, maxi(1, declared) - 1),
		"sheet": {
			"frame": _frame_of(reg, species)[0],
			"scale": _frame_of(reg, species)[1],
			"density": _density(reg, species),
			"smooth": _is_smooth(reg, species),   # CrispPixels.dress
			"crisp": _density(reg, species) > 1 and not _is_smooth(reg, species),
			"stand_col": _stand_col(reg, species),
			"size": _size_in(reg, species),
			"head_top": head_top(species, variant),
			"feet": foot_gaps(species, variant),
			"hover": hover_of(species),
			"fps": float(reg.get("fps", 10.0)),
			"cols": int(reg.get("move_frames", 8)),
			"gaits": (reg.get("species", {}) as Dictionary).get(species, {}).get("gaits", []),   # StrideClock
			"rows": reg.get("rows", {}),
			"idle_cols": int((reg.get("species", {}) as Dictionary).get(species, {}).get("idle_frames", 0)),
			"idle_fps": float(reg.get("idle_fps", 5.0)),
			"poses": _poses_of(reg, species, variant),   # posed
		},
	}


## A species' poses for sheet_info's "poses" key (sitting, lying down, asleep...): { path, wrap, list: pose -> { col,
## frames, fps, times }, settled: pose -> { feet, high } }, or {} for one with none. The sheet itself isn't loaded until
## a pose is first drawn (posed), since most animals you pass never sit down.
static func _poses_of(reg: Dictionary, species: String, variant: int) -> Dictionary:
	if not bool((reg.get("species", {}) as Dictionary).get(species, {}).get("poses", false)):
		return {}
	var path := _sheet_path(reg, species, variant).trim_suffix(".png") + "_poses.png"
	if not ResourceLoader.exists(path):
		return {}
	if _settled.is_empty():
		_settled = WorldData.load_json("res://data/pal_poses.json")
	var p: Dictionary = reg.get("poses", {})
	return { "path": path, "wrap": int(p.get("wrap", 0)), "list": p.get("list", {}), "settled": _settled.get(species, {}), "made": {} }


## What to draw for `pose` of the animal whose sheet_info "sheet" this is: { tex, sheet }, or {} if it has no such pose.
## Made once and kept in the sheet. "head_top" and "feet" are the pose's own, so anchors and emotes follow its head down.
static func posed(sheet: Dictionary, pose: String) -> Dictionary:
	var poses: Dictionary = sheet.get("poses", {})
	if poses.is_empty() or not (poses["list"] as Dictionary).has(pose):
		return {}
	var made: Dictionary = poses["made"]
	if made.has(pose):
		return made[pose]
	if not poses.has("tex"):
		poses["tex"] = load(poses["path"])
	var own := sheet.duplicate()
	own.erase("poses")
	own["pose"] = pose
	own["pose_col"] = int(poses["list"][pose]["col"])
	own["pose_frames"] = int(poses["list"][pose]["frames"])
	own["wrap"] = poses["wrap"]
	own["wrap_rows"] = (sheet["rows"] as Dictionary).size()
	var at: Dictionary = poses["settled"].get(pose, {})
	if not at.is_empty():
		own["feet"] = at["feet"]
		var d := float(sheet.get("density", 1))
		own["head_top"] = (float(sheet["frame"][1]) - float(at["feet"][0])) / d - float(at["high"])
	made[pose] = { "tex": poses["tex"], "sheet": own }
	return made[pose]


## The drawable animal forms — each registry species whose sheet(s) actually imported, with how
## many coat variants are available: [{ species: String, variants: int }]. The shared pool both the
## companion's daemon form and the first-meeting flock shift between. Empty with no pal art present.
## A world's NATIVE creatures ("form": false — Nocthollow's) are pals only, never forms: the companion
## stays the familiar animal it is, a visitor on another planet like you.
static func available_forms() -> Array:
	if not _forms.is_empty():
		return _forms.duplicate(true)
	var out: Array = []
	var species: Dictionary = registry().get("species", {})
	for sp in species:
		if not bool(species[sp].get("form", true)):
			continue
		var declared := int(species[sp].get("variants", 1))
		var n := 0
		while n < declared and supported(sp, n):
			n += 1
		if n > 0:
			out.append({ "species": String(sp), "variants": n })
	_forms = out
	return out.duplicate(true)


# Found once: looking for every sheet is slow, and the HUD asks each frame.
static var _forms: Array = []


var _seeded := false


func _ready() -> void:
	if _tex == null:
		texture_filter = TEXTURE_FILTER_NEAREST   # (setup_species, usually called before we enter the tree, chose already)
	_target_pos = position


## Pick the species + coat. Returns false (draws nothing) if the sheet is missing —
## the director checks supported() first, so this is belt-and-braces.
func setup_species(species: String, variant: int) -> bool:
	var reg := registry()
	if not supported(species, variant):
		return false
	_tex = load(_sheet_path(reg, species, variant))
	var fr := _frame_of(reg, species)
	var frame: Array = fr[0]
	_fw = int(frame[0])
	_fh = int(frame[1])
	_scale = float(fr[1])
	_smooth = _is_smooth(reg, species)
	_density_px = _density(reg, species)
	# smooth art stays linearly filtered (it's drawn at half size); pixel art stays crisp
	CrispPixels.dress(self, { "smooth": _smooth, "crisp": _density_px > 1 and not _smooth })
	_fps = float(reg.get("fps", 10.0))
	_cols = int(reg.get("move_frames", 8))
	_rows = reg.get("rows", {})
	var entry: Dictionary = (reg.get("species", {}) as Dictionary).get(species, {})
	_gaits = entry.get("gaits", [])
	_idle_cols = int(entry.get("idle_frames", 0))
	_idle_fps = float(reg.get("idle_fps", 5.0))
	_species = species
	_coat = variant
	_animate_idle = bool(entry.get("animate_idle", false))
	_feet = foot_gaps(species, variant)
	_hover = hover_of(species)
	_anchor_sheet = { "frame": frame, "scale": _scale, "size": _size_in(reg, species), "head_top": head_top(species, variant),
		"feet": _feet, "hover": _hover }
	_temperament = String(entry.get("temperament", ""))
	_lore = String(entry.get("lore", ""))
	var glows: Array = entry.get("glows", [])
	if not glows.is_empty():
		_glow = WorldData.to_color(glows[clampi(variant, 0, glows.size() - 1)])
	queue_redraw()
	return true


## What Examining this creature reads ("" for the meadow animals, which aren't examinable).
## Where one of its parts is drawn (CharacterAnchors): its feet stand on the origin unless it hovers.
func anchor(name: String) -> Vector2:
	if _anchor_sheet.is_empty():
		return CharacterAnchors.DEFAULTS.get(name, Vector2.ZERO) * 0.6
	return CharacterAnchors.of_animal(_anchor_sheet, name) + _shy_off


func lore() -> String:
	return _lore


## Which of its species' coats it has.
func coat() -> int:
	return _coat


## How much of a touch's brightness is left, 1..0.
func pulsing() -> float:
	return _pulse


func species_name() -> String:
	return _species


## Where it's DRAWN right now (its eased spot plus any shy back-off) — what the examine prompt points at.
func shown_position() -> Vector2:
	return position + _shy_off


## Tell it where the nearest person stands (or pass far away / call with no one near). Drives the
## presentation-only reaction: a shy creature eases back from them, a friendly one turns and bobs.
## Ignored for creatures without a temperament (the meadow animals).
func react_to(person: Vector2, distance: float) -> void:
	if _temperament == "":
		return
	_notice_pos = person
	var want := clampf(1.0 - distance / NOTICE_RANGE, 0.0, 1.0)
	_react = want if want > _react else _react  # rises at once; _process eases it back down


## Examined: a little flare of its light and (friendly or not) a happy hop toward the attention.
func pulse() -> void:
	_pulse = 1.0


## The server's latest authoritative spot for this pal (same contract as the puppet).
func set_remote_state(pos: Vector2, look: Vector2) -> void:
	_target_pos = pos
	if look.length() > 0.01:
		_target_look = look.normalized()


func _process(delta: float) -> void:
	if not _seeded:
		# Desync motion phase between pals (by home spot, which is set after _ready)
		# so a cluster doesn't hop in lockstep.
		_time = absf(position.x) * 0.017 + absf(position.y) * 0.031
		_seeded = true
	var before := position
	position = position.lerp(_target_pos, 1.0 - exp(-REMOTE_LERP_RATE * delta))
	# The server moves it 10 times a second and we glide it there, so its speed from one frame to the next swings between
	# half and nearly twice its real one. Its legs go by the average, or a cat would change gait ten times a second.
	_speed = lerpf(_speed, (position - before).length() / maxf(delta, 0.0001), 1.0 - exp(-PACE_RATE * delta))
	_look = _look.lerp(_target_look, 1.0 - exp(-LOOK_LERP_RATE * delta)).normalized()
	_time += delta
	_pulse = maxf(0.0, _pulse - delta * 0.9)
	# Reactions ease out on their own; react_to() pushes them back up each frame someone stays near.
	_react = maxf(0.0, _react - delta * REACT_RATE * 0.25)
	var away := Vector2.ZERO
	if _temperament == "shy" and _react > 0.0 and not bare:
		away = (position - _notice_pos).normalized() * SHY_BACKOFF * _react
	_shy_off = _shy_off.lerp(away, 1.0 - exp(-REACT_RATE * delta))
	if not bare and _in_view():
		queue_redraw()


# What the camera sees, worked out once a frame for all of them.
static var _view := Rect2()
static var _view_frame := -1


## Whether it could be seen: off screen it's moved along but not drawn. (With no camera to go by, it always is.)
func _in_view() -> bool:
	var f := Engine.get_process_frames()
	if f != _view_frame:
		_view_frame = f
		_view = ViewCull.visible_world_rect(self, 96.0)
	return not _view.has_area() or _view.has_point(position)


func _draw() -> void:
	if bare:
		return
	# A native creature's own light: a soft breathing halo behind its body (higher for a floater, which hovers),
	# flaring when examined. The meadow animals carry no glow and skip this entirely.
	if _glow.a > 0.0:
		var breathe := 0.85 + 0.15 * sin(_time * 1.7 + position.x * 0.01)
		var g := Color(_glow.r, _glow.g, _glow.b, 0.30 + 0.35 * _pulse)
		SoftGlow.draw(self, anchor("middle"), (22.0 + 16.0 * _pulse) * breathe, g)   # round its body, in the air or not
	# A friendly creature that's noticed someone turns to them and bobs; a shy one crouches as it backs
	# off. Both are drawn-only — the server's sim still owns where it actually is.
	var look := _look
	var bounce := 0.0
	var squash := 0.0
	if _react > 0.01:
		if _temperament == "friendly":
			var to_them := _notice_pos - position
			if to_them.length() > 0.5:
				look = _look.lerp(to_them.normalized(), _react).normalized()
			bounce = -absf(sin(_time * 7.0)) * 2.5 * _react
		elif _temperament == "shy":
			squash = -0.14 * _react
	if _pulse > 0.0:
		bounce -= absf(sin(_pulse * PI * 2.0)) * 4.0 * _pulse
	# The shared animal-sheet rig (PalSprite) picks the facing row + motion frame and blits it. A meadow
	# ambient pal passes no bounce/squash/offset, so it renders exactly as the hand-rolled draw did before.
	PalSprite.draw(self, _tex, { "look": look, "speed": _speed, "time": _time, "bounce": bounce, "squash": squash, "offset": _shy_off, "stride": _stride }, {
		"frame": [_fw, _fh],
		"scale": _scale,
		"density": _density_px,
		"fps": _fps,
		"cols": _cols,
		"gaits": _gaits,
		"rows": _rows,
		"animate_idle": _animate_idle,
		"feet": _feet,
		"hover": _hover,
		"size": float(_anchor_sheet.get("size", 1.0)),
		"idle_cols": _idle_cols,
		"idle_fps": _idle_fps,
	})
