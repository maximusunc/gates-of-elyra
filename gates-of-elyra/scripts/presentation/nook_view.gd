class_name NookView
extends RefCounted
## DOZEWOOD's NOOKS, drawn (issue #186; "Nook cottages, as built"): each nook is a TREE-HOLLOW COTTAGE, a great old tree
## with a round doorway, two little windows and one cosy room inside. Its floor is an ordinary flat prop (WorldArt,
## `dz_cottage_floor`); everything else is Sprite2Ds standing in the y-sorted Scenery, cut from two atlases:
##   * the COTTAGE (`cottage.atlas`, cottage@3x.png, every frame on the room's middle): the TRUNK (sorted at its front
##     edge, so you walk behind it and it hides the room), its CROWN, and over it while someone has made it theirs the
##     LIT windows and doorway and their little TAG on the peg by the door (a free one has a dark doorway and an empty
##     peg). For the CUTAWAY (you inside): the trunk and its crown fade and the crown lifts away, and the BACK (the inside
##     of the trunk's back half, sorted at the back wall) and the STRIP (its front half cut low, the doorway a gap) show.
##   * the FURNISHINGS (`atlas`, nook@3x.png, each frame standing on its `foot`): an armchair or a log bench, a lamp and
##     a shelf on the back wall (the curio in its bell-jar tinted with the owner's find), a plant pot; outside, the
##     hammock slung to the next tree (its front lip over whoever lies in it); and the little PLAN of the room pinned to
##     the back wall (third pass: its owner taps it to arrange the place; NookDirector).
##   * ON SHOW (Nook activities): up to three things its owner made, each on a small flat stone by the door.
##   * the FIRE PIT in front (second pass): the pit is a prop (cold ash in a ring of stones); a NookFireView over it burns
##     while the cottage is someone's, catching when a claim lands and dying down when it's let go (`layout.pit`).
## NookDirector says what each cottage shows (`show_nook`), whether you're in it (`set_inside`) or behind its crown
## (`set_behind`). Nothing here runs per frame except `step` while a cottage is opening or
## closing (a fade over a third of a second); a cottage's sprites are rebuilt only when its claim changes, and the room's
## furnishings are hidden while its trunk is shut over them.

## How far each piece's sort point sits from its ground point: a seat sorts just behind whoever sits on it, the
## hammock's cloth behind whoever lies in it and its front lip just in front.
const SORT := { "seat": -4.0, "hammock": -1.0, "hammock_front": 2.0 }
const CUT_SPEED := 3.2          # the cutaway opens / closes over about a third of a second
const CROWN_LIFT := 16.0        # how far the crown rises as it lifts away
const BEHIND_ALPHA := 0.45      # the crown while you're behind it

var _scenery: Node2D
var _atlas: Texture2D
var _frame := Vector2i(64, 52)
var _foot := Vector2(32, 48)
var _frames: Dictionary = {}
var _layout: Dictionary = {}
var _glow_colors: Dictionary = {}
var _cot_atlas: Texture2D
var _cot_frame := Vector2i(176, 204)
var _cot_foot := Vector2(88, 150)
var _cot_frames: Dictionary = {}
var _front := 40.0
var _back_y := -30.0
var _centres: Array = []          # Vector2 per nook
var _shells: Array = []           # per nook: { trunk, crown, lit, tag, back, strip } (Sprite2D each)
var _fires: Array = []            # per nook: its fire pit's NookFireView, or null
var _nodes: Array = []            # per nook: [Node2D] its furnishings and things on show
var _fronts: Array = []           # per nook: its hammock's front lip (Sprite2D), or null
var _shown: Array = []            # per nook: a short key of what it shows (tests, and to skip a rebuild)
var _cut: Array = []              # per nook: 0 shut .. 1 opened up (the cutaway)
var _cut_to: Array = []           # per nook: where its cut is heading
var _behind: Array = []           # per nook: 1 normally .. BEHIND_ALPHA while you're behind it
var _behind_to: Array = []
var _moving: Dictionary = {}      # nook -> true while its cut or fade is easing
var _acts: NookActivities = null  # what can be made (labels, tints) and where things on show stand
var _made_atlas: Texture2D
var _made_frame := Vector2i(22, 22)
var _made_foot := Vector2(11, 20)
var _made_frames: Dictionary = {}


## Lay the cottages out (`centres`, Vector2 each, the rooms' middles) in `scenery`, from the spec's `hangout.nooks` block.
func setup(scenery: Node2D, cfg: Dictionary, centres: Array) -> void:
	free_all()
	_scenery = scenery
	_atlas = _tex(String(cfg.get("atlas", "")))
	var fr: Array = cfg.get("frame", [64, 52])
	var ft: Array = cfg.get("foot", [32, 48])
	_frame = Vector2i(int(fr[0]), int(fr[1]))
	_foot = Vector2(float(ft[0]), float(ft[1]))
	_frames = cfg.get("frames", {})
	_layout = cfg.get("layout", {})
	var cot: Dictionary = cfg.get("cottage", {}) if cfg.get("cottage") is Dictionary else {}
	_cot_atlas = _tex(String(cot.get("atlas", "")))
	var cfr: Array = cot.get("frame", [176, 204])
	var cft: Array = cot.get("foot", [88, 150])
	_cot_frame = Vector2i(int(cfr[0]), int(cfr[1]))
	_cot_foot = Vector2(float(cft[0]), float(cft[1]))
	_cot_frames = cot.get("frames", {})
	_front = float(cot.get("front", 40.0))
	_back_y = float(cot.get("back", -30.0))
	_glow_colors = {}
	var gl: Dictionary = cfg.get("lamp_glow", {})
	for k in gl:
		_glow_colors[k] = WorldData.to_color(gl[k])
	_acts = NookActivities.from_spec(cfg.get("activities", {}) if cfg.get("activities") is Dictionary else {})
	var sc := _acts.show_cfg()
	_made_atlas = _tex(String(sc.get("atlas", "")))
	var mfr: Array = sc.get("frame", [22, 22])
	var mft: Array = sc.get("foot", [11, 20])
	_made_frame = Vector2i(int(mfr[0]), int(mfr[1]))
	_made_foot = Vector2(float(mft[0]), float(mft[1]))
	_made_frames = sc.get("frames", {})
	_centres = centres
	for i in centres.size():
		_nodes.append([])
		_fronts.append(null)
		_shown.append("")
		_cut.append(0.0)
		_cut_to.append(0.0)
		_behind.append(1.0)
		_behind_to.append(1.0)
		_shells.append(_build_shell(i, centres[i]))
		_fires.append(_build_fire(i, centres[i]))
		show_nook(i, {})


static func _tex(path: String) -> Texture2D:
	return Sewn.picture(path)


## Sprite `sp` shows frame `f` of `atlas` with its foot `foot` (game px in the frame) `sort` px behind the sprite's own place. In a pillow wood
## it's lit like everything else there (sort "own": it's a light itself).
static func _dress(sp: Sprite2D, atlas: Texture2D, f: int, frame: Vector2i, foot: Vector2, sort: float, light := "stands") -> void:
	var k := Sewn.scale_of(atlas)
	sp.texture = atlas
	sp.centered = false
	Sewn.cut(sp, f, Vector2(frame))
	sp.scale = Vector2(k, k)
	sp.offset = (-foot - Vector2(0, sort)) / k
	Sewn.light(sp, light)


## `child` is drawn in its parent's frame, which has shrunk it already.
static func _within(child: Node2D) -> void:
	child.scale = Vector2.ONE


## The cottage itself: its trunk (sorted at its front edge) with the crown, lit windows and tag over it, and the
## cutaway's back wall and low front strip, hidden until you walk in.
func _build_shell(i: int, c: Vector2) -> Dictionary:
	var out := {}
	if _cot_atlas == null:
		return out
	var trunk := _cot_sprite("trunk", _front)
	trunk.position = c + Vector2(0, _front)
	trunk.name = "Cottage%d" % i
	_scenery.add_child(trunk)
	out["trunk"] = trunk
	var crown := _cot_sprite(["canopy_a", "canopy_b", "canopy_c"][i % 3], _front)
	crown.name = "Crown"
	_within(crown)
	for part in ["lit", "tag"]:
		var sp := _cot_sprite(part, _front, "own" if part == "lit" else "stands")
		_within(sp)
		sp.name = part.capitalize()
		sp.visible = false
		trunk.add_child(sp)
		out[part] = sp
	if Sewn.on():   # (the light out of its door, on the duvet)
		out["light"] = Sewn.ground.add_light(c + Vector2(0, _front + 26.0), 0.0, 90.0)
	trunk.add_child(crown)
	out["crown"] = crown
	var back := _cot_sprite("back", _back_y)
	back.position = c + Vector2(0, _back_y)
	back.name = "Cottage%d_back" % i
	back.visible = false
	back.set_meta("understory", true)
	_scenery.add_child(back)
	out["back"] = back
	var strip := _cot_sprite("strip", _front)
	strip.position = c + Vector2(0, _front + 0.5)
	strip.name = "Cottage%d_strip" % i
	strip.visible = false
	_scenery.add_child(strip)
	out["strip"] = strip
	return out


## The fire over cottage `i`'s pit (cold to start), or null where the layout has no pit.
func _build_fire(i: int, c: Vector2) -> NookFireView:
	if not _layout.has("pit"):
		return null
	var f := NookFireView.new()
	f.name = "Cottage%d_fire" % i
	f.position = c + _at("pit")
	_scenery.add_child(f)
	f.set_lit(false, true)
	return f


## Cottage `i`'s fire (tests), or null.
func fire(i: int) -> NookFireView:
	return _fires[i] if i >= 0 and i < _fires.size() else null


## A cottage frame drawn on the room's middle, for a sprite whose position is the middle + (0, `sort`).
func _cot_sprite(name: String, sort: float, light := "stands") -> Sprite2D:
	var sp := Sprite2D.new()
	_dress(sp, _cot_atlas, int(_cot_frames.get(name, 0)), _cot_frame, _cot_foot, sort, light)
	return sp


## Show cottage `i` as `claim` says ({} for a free one: dark doorway, empty peg, empty room). `pop`: it has just
## changed, so what's new springs up. Its hammock's front lip, if it has one (or null), for SeatDirector to show over a
## sleeper.
func show_nook(i: int, claim: Dictionary, pop := false) -> Sprite2D:
	if i < 0 or i >= _centres.size() or _atlas == null:
		return null
	var key := _key(claim)
	if key == _shown[i]:
		return _fronts[i]
	var before: String = _shown[i]
	_shown[i] = key
	for n in _nodes[i]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_nodes[i] = []
	_fronts[i] = null
	var shell: Dictionary = _shells[i]
	for part in ["lit", "tag"]:
		if shell.has(part):
			(shell[part] as Sprite2D).visible = not claim.is_empty()
	if shell.has("light") and Sewn.on():
		Sewn.ground.set_light(int(shell["light"]), 0.0 if claim.is_empty() else 0.6)
	# its fire catches the moment it's someone's, and dies down when it's let go (straight there on a fresh join)
	var f: NookFireView = _fires[i] if i < _fires.size() else null
	if f != null and (before == "free") != claim.is_empty():
		f.set_lit(not claim.is_empty(), not pop)
	if claim.is_empty():
		return null
	var c: Vector2 = _centres[i]
	var arr: Dictionary = claim.get("arrangement", {})
	var seat := String(arr.get("cushion", "none"))
	if seat == "bench":
		_piece(i, "bench", c + _at("seat"), SORT["seat"], true)
	elif seat != "none" and _frames.has("armchair_" + seat):
		_piece(i, "armchair_" + seat, c + _at("seat"), SORT["seat"], true)
	var lamp := String(arr.get("lamp", "none"))
	if lamp != "none" and _frames.has("lamp_" + lamp):
		var l := _piece(i, "lamp_" + lamp, c + _at("lamp"), 0.0, true)
		var glow := GardenView.GlowDot.new()
		var k := 1.0 / l.scale.x
		glow.position = (Vector2(2, -25) if lamp == "paper" else Vector2(0, -24)) * k   # (the lamp's light, from its foot)
		glow.scale = Vector2(k, k)
		glow.set_color(_glow_colors.get(lamp, Color(1.0, 0.86, 0.6)))
		glow.show_behind_parent = true
		l.add_child(glow)
	if String(arr.get("shelf", "none")) != "none":
		var shelf := _piece(i, "shelf", c + _at("shelf"), 0.0, true)
		var curio := _child(shelf, "curio")
		var found: Dictionary = claim.get("shelf", {})
		if found.has("color"):
			curio.modulate = WorldData.to_color(found["color"]).lightened(0.15)
		curio.show_behind_parent = true   # inside the bell-jar's glass
	var pot := String(arr.get("pot", "none"))
	if pot != "none":
		_piece(i, "pot_" + pot, c + _at("pot"), 0.0, true)
	if _frames.has("plan") and _layout.has("plan"):
		_piece(i, "plan", c + _at("plan"), 0.0, true)   # (every claimed cottage has its plan on the wall)
	if String(arr.get("rest", "none")) == "hammock":
		_hammock_at(i, c + _at("rest"))
	var show: Array = claim.get("show", [])
	for k in range(mini(show.size(), _acts.spots() if _acts != null else 0)):
		_made(i, String(show[k]), c + _acts.spot(k))
	_sync_inside(i)
	if pop:
		var was := before.split("|")
		for n in _nodes[i]:
			var tag := String((n as Node).get_meta("piece", ""))
			if tag != "" and not was.has(tag):
				_spring(n as Node2D)
	return _fronts[i]


## What cottage `i` shows, as a short key ("free", or "tag|armchair_moss|lamp_jar|..."). Tests.
func shown(i: int) -> String:
	return _shown[i] if i >= 0 and i < _shown.size() else ""


## The pieces standing in (and by) cottage `i` (tests).
func nodes(i: int) -> Array:
	return _nodes[i] if i >= 0 and i < _nodes.size() else []


## Cottage `i`'s shell sprites ({ trunk, crown, lit, tag, back, strip }; tests).
func shell(i: int) -> Dictionary:
	return _shells[i] if i >= 0 and i < _shells.size() else {}


func front(i: int) -> Sprite2D:
	return _fronts[i] if i >= 0 and i < _fronts.size() else null


## How far cottage `i` is opened up (0 shut .. 1 the cutaway; tests).
func cut(i: int) -> float:
	return _cut[i] if i >= 0 and i < _cut.size() else 0.0


# ── the cutaway, and walking behind ──

## You're in cottage `i` (true) or not: its trunk and crown lift away and its room shows (or close up again).
func set_inside(i: int, inside: bool) -> void:
	if i < 0 or i >= _cut.size() or float(_cut_to[i]) == (1.0 if inside else 0.0):
		return
	_cut_to[i] = 1.0 if inside else 0.0
	_moving[i] = true
	if inside:
		_sync_inside(i, true)


## You're behind cottage `i`'s trunk, under its crown (true): the crown fades a little so you can see yourself.
func set_behind(i: int, behind: bool) -> void:
	var to := BEHIND_ALPHA if behind else 1.0
	if i < 0 or i >= _behind.size() or float(_behind_to[i]) == to:
		return
	_behind_to[i] = to
	_moving[i] = true


## Ease whatever is opening, closing or fading (nothing to do when nothing is).
func step(delta: float) -> void:
	if _moving.is_empty():
		return
	for i in _moving.keys():
		var k := int(i)
		_cut[k] = move_toward(float(_cut[k]), float(_cut_to[k]), delta * CUT_SPEED)
		_behind[k] = move_toward(float(_behind[k]), float(_behind_to[k]), delta * CUT_SPEED)
		_apply(k)
		if float(_cut[k]) == float(_cut_to[k]) and float(_behind[k]) == float(_behind_to[k]):
			_moving.erase(i)
			_sync_inside(k)


## Jump straight to where it's heading (a test, or a world built with you already inside).
func settle(i: int) -> void:
	if i < 0 or i >= _cut.size():
		return
	_cut[i] = _cut_to[i]
	_behind[i] = _behind_to[i]
	_moving.erase(i)
	_apply(i)
	_sync_inside(i)


func _apply(i: int) -> void:
	var sh: Dictionary = _shells[i]
	if sh.is_empty():
		return
	var t := float(_cut[i])
	var e := t * t * (3.0 - 2.0 * t)
	var trunk: Sprite2D = sh["trunk"]
	trunk.modulate.a = 1.0 - e
	trunk.visible = e < 0.999
	var crown: Sprite2D = sh["crown"]
	crown.position.y = -CROWN_LIFT * e / trunk.scale.x
	crown.modulate.a = float(_behind[i])   # (behind it, only the crown is over you)
	for part in ["back", "strip"]:
		var sp: Sprite2D = sh[part]
		sp.visible = e > 0.001
		sp.modulate.a = e


## The room's furnishings are drawn only while it's open (or opening): shut, the trunk hides them anyway.
func _sync_inside(i: int, force_on := false) -> void:
	var on := force_on or float(_cut[i]) > 0.0 or float(_cut_to[i]) > 0.0
	for n in _nodes[i]:
		if is_instance_valid(n) and bool((n as Node).get_meta("inside", false)):
			(n as CanvasItem).visible = on


func free_all() -> void:
	for list in _nodes:
		for n in list:
			if is_instance_valid(n):
				(n as Node).queue_free()
	for sh in _shells:
		for part in ["trunk", "back", "strip"]:
			if (sh as Dictionary).has(part) and is_instance_valid(sh[part]):
				(sh[part] as Node).queue_free()
	for f in _fires:
		if f != null and is_instance_valid(f):
			(f as Node).queue_free()
	_fires = []
	_nodes = []
	_fronts = []
	_shown = []
	_centres = []
	_shells = []
	_cut = []
	_cut_to = []
	_behind = []
	_behind_to = []
	_moving = {}


# ── helpers ──

static func _key(claim: Dictionary) -> String:
	if claim.is_empty():
		return "free"
	var arr: Dictionary = claim.get("arrangement", {})
	var parts := ["tag", "plan"]
	var seat := String(arr.get("cushion", "none"))
	if seat == "bench":
		parts.append("bench")
	elif seat != "none":
		parts.append("armchair_" + seat)
	for slot in ["lamp", "pot"]:
		var v := String(arr.get(slot, "none"))
		if v != "none":
			parts.append("%s_%s" % [slot, v])
	if String(arr.get("shelf", "none")) != "none":
		parts.append("shelf")
		var found: Dictionary = claim.get("shelf", {})
		if found.has("color"):
			parts.append("curio_%s" % [found["color"]])
	if String(arr.get("rest", "none")) == "hammock":
		parts.append("hammock")
	for k in claim.get("show", []):
		parts.append("show_" + String(k))
	return "|".join(parts)


func _at(slot: String) -> Vector2:
	var v: Variant = _layout.get(slot, [0, 0])
	return Vector2(float(v[0]), float(v[1])) if v is Array and (v as Array).size() >= 2 else Vector2.ZERO


## A furnishing standing on `ground`, sorted `sort` px from it; `inside`: in the room (hidden while it's shut).
func _piece(i: int, name: String, ground: Vector2, sort: float, inside := false) -> Sprite2D:
	var sp := _sprite(name, sort)
	sp.position = ground + Vector2(0, sort)
	sp.name = "Nook%d_%s" % [i, name]
	sp.set_meta("piece", name)
	sp.set_meta("inside", inside)
	sp.set_meta("understory", true)   # a small static thing (the perspective view culls it like a bush)
	_scenery.add_child(sp)
	_nodes[i].append(sp)
	return sp


## A thing its owner made, on show: a small flat stone on `ground` by the door, the piece standing on it (tinted with its
## yarn).
func _made(i: int, key: String, ground: Vector2) -> void:
	var frame := NookActivities.frame_of(key)
	if _made_atlas == null or frame == "" or not _made_frames.has(frame):
		return
	var stand := _made_sprite("stand")
	stand.position = ground
	stand.name = "Nook%d_show_%s" % [i, key.replace(":", "_")]
	stand.set_meta("piece", "show_" + key)
	stand.set_meta("understory", true)
	_scenery.add_child(stand)
	_nodes[i].append(stand)
	var piece := _made_sprite(frame)
	_within(piece)
	piece.modulate = _acts.tint(key)
	stand.add_child(piece)


func _made_sprite(name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	_dress(sp, _made_atlas, int(_made_frames.get(name, 0)), _made_frame, _made_foot, 0.0)
	return sp


## A piece drawn in its parent's frame (the curio in the shelf's bell-jar).
func _child(parent: Sprite2D, name: String) -> Sprite2D:
	var sp := _sprite(name)
	_within(sp)
	sp.offset = parent.offset
	sp.set_meta("piece", name)
	parent.add_child(sp)
	return sp


func _sprite(name: String, sort := 0.0) -> Sprite2D:
	var sp := Sprite2D.new()
	_dress(sp, _atlas, int(_frames.get(name, 0)), _frame, _foot, sort)
	return sp


## The hammock outside, its seat at `p`: the cloth sorted just behind a sleeper and its front lip just in front, shown
## only while someone lies there (SeatDirector.bind_front).
func _hammock_at(i: int, p: Vector2) -> void:
	_piece(i, "hammock", p, SORT["hammock"])
	if _frames.has("hammock_front"):
		var lip := _piece(i, "hammock_front", p, SORT["hammock_front"])
		lip.set_meta("piece", "")
		lip.visible = false
		_fronts[i] = lip


static func _spring(n: Node2D) -> void:
	var full := n.scale
	n.scale = full * 0.5
	var tw := n.create_tween()
	tw.tween_property(n, "scale", full, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
