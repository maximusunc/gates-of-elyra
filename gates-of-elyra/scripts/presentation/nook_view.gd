class_name NookView
extends RefCounted
## DOZEWOOD's NOOKS, drawn (issue #186; "Nook cottages, as built"): each nook is a TREE-HOLLOW COTTAGE, a great old tree
## with a round doorway, two little windows and one cosy room inside. Its floor is an ordinary flat prop (WorldArt,
## `dz_cottage_floor`); everything else is Sprite2Ds standing in the y-sorted Scenery, cut from two atlases:
##   * the COTTAGE (`cottage.atlas`, dz_cottage.png, every frame on the room's middle): the TRUNK (sorted at its front
##     edge, so you walk behind it and it hides the room), its CROWN, and over it while someone has made it theirs the
##     LIT windows and doorway and their little TAG on the peg by the door (a free one has a dark doorway and an empty
##     peg). For the CUTAWAY (you inside): the trunk and its crown fade and the crown lifts away, and the BACK (the inside
##     of the trunk's back half, sorted at the back wall) and the STRIP (its front half cut low, the doorway a gap) show.
##   * the FURNISHINGS (`atlas`, dz_nook.png, each frame standing on its `foot`): an armchair or a log bench, a lamp and
##     a shelf on the back wall (the curio in its bell-jar tinted with the owner's find), a plant pot; outside, the
##     hammock slung to the next tree (its front lip over whoever lies in it); and the SPOTS, soft outlines on the floor
##     with a small glyph, one per job (`show_spots`).
##   * ON SHOW (Nook activities): up to three things its owner made, each on a small flat stone by the door.
##   * the FIRE PIT in front (second pass): the pit is a prop (cold ash in a ring of stones); a NookFireView over it burns
##     while the cottage is someone's, catching when a claim lands and dying down when it's let go (`layout.pit`).
## NookDirector says what each cottage shows (`show_nook`), whether you're in it (`set_inside`) or behind its crown
## (`set_behind`) and which spots to show. Nothing here runs per frame except `step` while a cottage is opening or
## closing (a fade over a third of a second); a cottage's sprites are rebuilt only when its claim changes, and the room's
## furnishings are hidden while its trunk is shut over them.

## How far each piece's sort point sits from its ground point: a seat sorts just behind whoever sits on it, the
## hammock's cloth behind whoever lies in it and its front lip just in front.
const SORT := { "seat": -4.0, "hammock": -1.0, "hammock_front": 2.0 }
const CUT_SPEED := 3.2          # the cutaway opens / closes over about a third of a second
const CROWN_LIFT := 16.0        # how far the crown rises as it lifts away
const BEHIND_ALPHA := 0.45      # the crown while you're behind it
const SPOT_FAINT := 0.38
const SPOT_LIT := 0.95
const SPOT_SORT := -7.0         # a spot sorts just above its outline, so whoever stands on it is drawn over it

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
var _spots: Array = []            # per nook: { key: String, nodes: [Sprite2D] }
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
		_spots.append({ "key": "", "nodes": [] })
		_cut.append(0.0)
		_cut_to.append(0.0)
		_behind.append(1.0)
		_behind_to.append(1.0)
		_shells.append(_build_shell(i, centres[i]))
		_fires.append(_build_fire(i, centres[i]))
		show_nook(i, {})


static func _tex(path: String) -> Texture2D:
	return load(path) if path != "" and ResourceLoader.exists(path) else null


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
	for part in ["lit", "tag"]:
		var sp := _cot_sprite(part, _front)
		sp.name = part.capitalize()
		sp.visible = false
		trunk.add_child(sp)
		out[part] = sp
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
func _cot_sprite(name: String, sort: float) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = _cot_atlas
	sp.centered = false
	sp.region_enabled = true
	sp.region_rect = Rect2(int(_cot_frames.get(name, 0)) * _cot_frame.x, 0, _cot_frame.x, _cot_frame.y)
	sp.offset = -_cot_foot - Vector2(0, sort)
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
		glow.position = Vector2(2, -25) if lamp == "paper" else Vector2(0, -24)   # (the lamp's light, from its foot)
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
	crown.position.y = -CROWN_LIFT * e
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


# ── the spots ──

## Show cottage `i`'s spots: [{ kind: "sit" | "lie" | "mat" | "claim", at: Vector2 (world), lit: bool }] (a lit one is
## the one you stand on); [] hides them. Rebuilt only when which spots changes; lit or not is a modulate.
func show_spots(i: int, spots: Array) -> void:
	if i < 0 or i >= _spots.size() or _atlas == null:
		return
	var rec: Dictionary = _spots[i]
	var key := "|".join(spots.map(func(s: Dictionary) -> String: return "%s@%s" % [s["kind"], s["at"]]))
	if key != String(rec["key"]):
		for n in rec["nodes"]:
			if is_instance_valid(n):
				(n as Node).queue_free()
		var made: Array = []
		for s in spots:
			var at: Vector2 = s["at"]
			var sp := _sprite("spot_" + String(s["kind"]))
			sp.position = at + Vector2(0, SPOT_SORT)
			sp.offset = -_foot - Vector2(0, SPOT_SORT)
			sp.name = "Nook%d_spot_%s" % [i, s["kind"]]
			sp.set_meta("understory", true)
			_scenery.add_child(sp)
			made.append(sp)
		rec["key"] = key
		rec["nodes"] = made
	for k in (rec["nodes"] as Array).size():
		var sp: Sprite2D = rec["nodes"][k]
		if is_instance_valid(sp):
			sp.modulate.a = SPOT_LIT if bool(spots[k].get("lit", false)) else SPOT_FAINT


## The spots shown at cottage `i`, as [kind, lit] pairs (tests).
func spots_shown(i: int) -> Array:
	if i < 0 or i >= _spots.size():
		return []
	var out: Array = []
	for sp in _spots[i]["nodes"]:
		if is_instance_valid(sp):
			out.append([String((sp as Node).name).get_slice("_spot_", 1), (sp as CanvasItem).modulate.a > 0.5])
	return out


func free_all() -> void:
	for list in _nodes:
		for n in list:
			if is_instance_valid(n):
				(n as Node).queue_free()
	for sh in _shells:
		for part in ["trunk", "back", "strip"]:
			if (sh as Dictionary).has(part) and is_instance_valid(sh[part]):
				(sh[part] as Node).queue_free()
	for rec in _spots:
		for n in rec["nodes"]:
			if is_instance_valid(n):
				(n as Node).queue_free()
	for f in _fires:
		if f != null and is_instance_valid(f):
			(f as Node).queue_free()
	_fires = []
	_nodes = []
	_fronts = []
	_shown = []
	_centres = []
	_shells = []
	_spots = []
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
	var parts := ["tag"]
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
	var sp := _sprite(name)
	sp.position = ground + Vector2(0, sort)
	sp.offset = -_foot - Vector2(0, sort)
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
	stand.offset = -_made_foot
	stand.name = "Nook%d_show_%s" % [i, key.replace(":", "_")]
	stand.set_meta("piece", "show_" + key)
	stand.set_meta("understory", true)
	_scenery.add_child(stand)
	_nodes[i].append(stand)
	var piece := _made_sprite(frame)
	piece.offset = stand.offset
	piece.modulate = _acts.tint(key)
	stand.add_child(piece)


func _made_sprite(name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = _made_atlas
	sp.centered = false
	sp.region_enabled = true
	sp.region_rect = Rect2(int(_made_frames.get(name, 0)) * _made_frame.x, 0, _made_frame.x, _made_frame.y)
	return sp


## A piece drawn in its parent's frame (the curio in the shelf's bell-jar).
func _child(parent: Sprite2D, name: String) -> Sprite2D:
	var sp := _sprite(name)
	sp.offset = parent.offset
	sp.set_meta("piece", name)
	parent.add_child(sp)
	return sp


func _sprite(name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = _atlas
	sp.centered = false
	sp.region_enabled = true
	var f := int(_frames.get(name, 0))
	sp.region_rect = Rect2(f * _frame.x, 0, _frame.x, _frame.y)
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
	n.scale = Vector2(0.5, 0.5)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
