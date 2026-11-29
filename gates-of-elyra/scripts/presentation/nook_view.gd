class_name NookView
extends RefCounted
## DOZEWOOD's NOOKS, drawn (issue #186): what stands in each nook. The dip itself (the moss hollow) is an ordinary flat
## prop (WorldArt, `dz_nook`); this is everything in it, each piece a Sprite2D standing in the y-sorted Scenery on its
## own ground point (so you walk in front of a shelf or behind it), cut from the nook atlas (`dz_nook.png`, one frame a
## piece, each standing on the frame's `foot`):
##   * the CROOK, every nook's marker: an empty hook on a free nook; claimed, its owner's little tag tied on;
##   * the LAMP (paper or a jar) hung from the crook's hook, with a soft glow;
##   * a CUSHION; somewhere to REST (the wood's own hammock art, its front lip over whoever lies in it, or a log bench);
##   * a SHELF with a bell-jar, the curio inside tinted with the colour of the owner's find; and a POT;
##   * ON SHOW (Nook activities): up to three things its owner made sitting in it (a knitted scarf...), each on a small
##     flat stone along its front, from the made-things atlas (a knitted piece tinted with its yarn).
## NookDirector says what each nook shows (`show_nook`). Nothing here runs per frame: a nook's sprites are rebuilt only
## when its claim changes, and Godot skips drawing whatever is off screen.

## How far each piece's sort point sits from its ground point: flat things sort behind whoever sits or lies on them
## (a cushion, a bench, a hammock's cloth), the hammock's front lip in front of them.
const SORT := { "cushion": -12.0, "bench": -6.0, "hammock": -1.0, "hammock_front": 2.0 }

var _scenery: Node2D
var _atlas: Texture2D
var _frame := Vector2i(44, 40)
var _foot := Vector2(22, 37)
var _frames: Dictionary = {}
var _layout: Dictionary = {}
var _glow_colors: Dictionary = {}
var _hammock: Texture2D
var _hammock_front: Texture2D
var _centres: Array = []          # Vector2 per nook
var _nodes: Array = []            # per nook: [Node2D] standing in it
var _fronts: Array = []           # per nook: its hammock's front lip (Sprite2D), or null
var _shown: Array = []            # per nook: a short key of what it shows (tests, and to skip a rebuild)
var _acts: NookActivities = null  # what can be made (labels, tints) and where things on show stand
var _made_atlas: Texture2D
var _made_frame := Vector2i(22, 22)
var _made_foot := Vector2(11, 20)
var _made_frames: Dictionary = {}


## Lay the nooks out (`centres`, Vector2 each) in `scenery`, from the spec's `hangout.nooks` block (`cfg`).
func setup(scenery: Node2D, cfg: Dictionary, centres: Array) -> void:
	free_all()
	_scenery = scenery
	var path := String(cfg.get("atlas", ""))
	_atlas = load(path) if path != "" and ResourceLoader.exists(path) else null
	var fr: Array = cfg.get("frame", [44, 40])
	var ft: Array = cfg.get("foot", [22, 37])
	_frame = Vector2i(int(fr[0]), int(fr[1]))
	_foot = Vector2(float(ft[0]), float(ft[1]))
	_frames = cfg.get("frames", {})
	_layout = cfg.get("layout", {})
	_glow_colors = {}
	var gl: Dictionary = cfg.get("lamp_glow", {})
	for k in gl:
		_glow_colors[k] = WorldData.to_color(gl[k])
	var hm: Array = cfg.get("hammock", [])
	_hammock = load(hm[0]) if hm.size() > 0 and ResourceLoader.exists(String(hm[0])) else null
	_hammock_front = load(hm[1]) if hm.size() > 1 and ResourceLoader.exists(String(hm[1])) else null
	_acts = NookActivities.from_spec(cfg.get("activities", {}) if cfg.get("activities") is Dictionary else {})
	var sc := _acts.show_cfg()
	var mp := String(sc.get("atlas", ""))
	_made_atlas = load(mp) if mp != "" and ResourceLoader.exists(mp) else null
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
		show_nook(i, {})


## Show nook `i` as `claim` says ({} for a free nook: just the crook, its hook empty). `pop`: it has just changed, so
## what's new springs up. Its hammock's front lip, if it has one (or null), for SeatDirector to show over a sleeper.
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
	var c: Vector2 = _centres[i]
	var arr: Dictionary = claim.get("arrangement", {})
	var crook := _piece(i, "crook_tag" if not claim.is_empty() else "crook_free", c + _at("crook"), 0.0)
	var lamp := String(arr.get("lamp", "none"))
	if lamp != "none" and _frames.has("lamp_" + lamp):
		var l := _child(crook, "lamp_" + lamp)
		var glow := GardenView.GlowDot.new()
		glow.position = Vector2(-8, -16)
		glow.set_color(_glow_colors.get(lamp, Color(1.0, 0.86, 0.6)))
		glow.show_behind_parent = true
		l.add_child(glow)
	var cushion := String(arr.get("cushion", "none"))
	if cushion != "none":
		_piece(i, "cushion_" + cushion, c + _at("cushion"), SORT["cushion"])
	match String(arr.get("rest", "none")):
		"bench":
			_piece(i, "bench", c + _at("rest"), SORT["bench"])
		"hammock":
			_hammock_at(i, c + _at("rest"))
	if String(arr.get("shelf", "none")) != "none":
		var shelf := _piece(i, "shelf", c + _at("shelf"), 0.0)
		var curio := _child(shelf, "curio")
		var found: Dictionary = claim.get("shelf", {})
		if found.has("color"):
			curio.modulate = WorldData.to_color(found["color"]).lightened(0.15)
		curio.show_behind_parent = true   # inside the bell-jar's glass
	var pot := String(arr.get("pot", "none"))
	if pot != "none":
		_piece(i, "pot_" + pot, c + _at("pot"), 0.0)
	var show: Array = claim.get("show", [])
	for k in range(mini(show.size(), _acts.spots() if _acts != null else 0)):
		_made(i, String(show[k]), c + _acts.spot(k))
	if pop:
		var was := before.split("|")
		for n in _nodes[i]:
			var tag := String((n as Node).get_meta("piece", ""))
			if tag != "" and not was.has(tag):
				_spring(n as Node2D)
	return _fronts[i]


## What nook `i` shows, as a short key ("crook_tag|cushion_moss|..."). Tests.
func shown(i: int) -> String:
	return _shown[i] if i >= 0 and i < _shown.size() else ""


## The pieces standing in nook `i` (tests).
func nodes(i: int) -> Array:
	return _nodes[i] if i >= 0 and i < _nodes.size() else []


func front(i: int) -> Sprite2D:
	return _fronts[i] if i >= 0 and i < _fronts.size() else null


func free_all() -> void:
	for list in _nodes:
		for n in list:
			if is_instance_valid(n):
				(n as Node).queue_free()
	_nodes = []
	_fronts = []
	_shown = []
	_centres = []


# ── helpers ──

static func _key(claim: Dictionary) -> String:
	if claim.is_empty():
		return "crook_free"
	var arr: Dictionary = claim.get("arrangement", {})
	var parts := ["crook_tag"]
	for slot in ["lamp", "cushion", "rest", "shelf", "pot"]:
		var v := String(arr.get(slot, "none"))
		if v == "none":
			continue
		parts.append(v if slot == "rest" or slot == "shelf" else "%s_%s" % [slot, v])
	var found: Dictionary = claim.get("shelf", {})
	if String(arr.get("shelf", "none")) != "none" and found.has("color"):
		parts.append("curio_%s" % [found["color"]])
	for k in claim.get("show", []):
		parts.append("show_" + String(k))
	return "|".join(parts)


func _at(slot: String) -> Vector2:
	var v: Variant = _layout.get(slot, [0, 0])
	return Vector2(float(v[0]), float(v[1])) if v is Array and (v as Array).size() >= 2 else Vector2.ZERO


## A piece standing on `ground`, sorted `sort` px from it.
func _piece(i: int, name: String, ground: Vector2, sort: float) -> Sprite2D:
	var sp := _sprite(name)
	sp.position = ground + Vector2(0, sort)
	sp.offset = -_foot - Vector2(0, sort)
	sp.name = "Nook%d_%s" % [i, name]
	sp.set_meta("piece", name)
	sp.set_meta("understory", true)   # a small static thing (the perspective view culls it like a bush)
	_scenery.add_child(sp)
	_nodes[i].append(sp)
	return sp


## A thing its owner made, on show: a small flat stone on `ground`, the piece standing on it (tinted with its yarn).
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


## A piece drawn in its parent's frame (a lamp on the crook's hook, the curio in the shelf's bell-jar).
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


## The wood's own hammock (prop_dz_hammock_base/front), as a world hammock prop at `p` would stand: its picture's
## top-left at p + (-w/2, 8 - h) (WorldArt's prop rule), its cloth sorted just behind a sleeper (who lies at p + 1) and
## its front lip just in front, shown only while someone lies there (SeatDirector.bind_front).
func _hammock_at(i: int, p: Vector2) -> void:
	if _hammock == null:
		return
	for part in ["hammock", "hammock_front"]:
		var tex: Texture2D = _hammock if part == "hammock" else _hammock_front
		if tex == null:
			continue
		var sort: float = SORT[part]
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		var sz := tex.get_size()
		sp.offset = Vector2(-sz.x * 0.5, 8.0 - sz.y - sort)
		sp.position = p + Vector2(0, sort)
		sp.name = "Nook%d_%s" % [i, part]
		sp.set_meta("piece", "hammock" if part == "hammock" else "")
		sp.set_meta("understory", true)
		_scenery.add_child(sp)
		_nodes[i].append(sp)
		if part == "hammock_front":
			sp.visible = false
			_fronts[i] = sp


static func _spring(n: Node2D) -> void:
	n.scale = Vector2(0.5, 0.5)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
