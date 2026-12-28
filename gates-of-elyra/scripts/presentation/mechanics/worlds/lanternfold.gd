extends WorldKitDirector
## LANTERNFOLD's own director (docs/worlds/lanternfold.md, "Living by the lantern"): what makes the shadow-puppet world
## somewhere to come back to once the mural's bird is home. Every piece is the world's one mechanic, the great lantern
## throwing whatever stands in its light onto the cliff (ShadowCast), turned a different way:
##
##   * TONIGHT'S BILL: once the flock is whole the theatre opens, and every night there is a play with one part for a
##     companion: a pale gap at the foot of the mural the shape of a fox, a hare, a wolf or a cat. Choose the form, tap
##     the lit ground, and its shadow has to be the right size in the right place (a second MuralGuide over the same
##     projection, standing on the ground). Filling it inks the figure into tonight's play and pays the kit's daily find
##     (`lf_bill`, a playbill and 3 coins), once a UTC day; the part is a pure function of the day (LfStage.play_of).
##   * KEPT SHADOWS: "everything throws a shadow here, and the cliff keeps them". In the light, Use says "Hold still";
##     hold still a moment and the cliff keeps your shadow (and your companion's, if it's in the light beside you) as
##     sepia ink, for everyone in the world, sinking slowly back into the paper over fifteen minutes. Friends pose
##     together and leave a picture of themselves on the cliff for whoever comes next. (Server: `keep` -> `kept`.)
##   * CUT-OUTS AND LANTERN SLIDES: paper offcuts blow about the lanes (kit pickups); three at the puppeteer's cart cut
##     a paper moth, whale, ship, heron or stag (`cut`). Hold one up to the great lantern and its shadow, far bigger
##     than the screen, sails across the whole cliff for everyone (`hold_up` -> `slide`), one at a time.
##   * SHADOWS THAT MEET: two casters far apart on the ground whose shadows stand touching on the cliff, a trick of the
##     light: a little paper heart flutters up between them. Nothing is sent; every screen sees every shadow.
##
## The companion is in all of it: it is tonight's actor (and points at its part), it is kept beside you, it watches a
## slide cross, and it turns to see when your shadows meet. Presentation only: the decisions are LfStage's and
## MuralGuide's (pure, tested) and the server's. Every node is a child of the ShadowScreenView, in its face's space,
## clipped to the face by the silhouette shader where it is a shadow.

const SILHOUETTE := preload("res://assets/silhouette.gdshader")
const INK := Color(0.19, 0.085, 0.07)
const SEPIA := Color(0.36, 0.17, 0.09)
const GHOST := Color(0.98, 0.56, 0.20)
const STEP := 0.25
const MEET_STEP := 0.15

## How things are sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)
var send_find: Callable = func(key: String, spot: int) -> void: Net.send_daily_find(key, spot)

var _world := "lanternfold"
var _bill: Dictionary = {}
var _keep: Dictionary = {}
var _slides: Dictionary = {}
var _meet: Dictionary = {}
var _face: Dictionary = {}
var _lantern := Vector2.ZERO
var _outlines: Dictionary = {}

var _screen: ShadowScreenView = null
var _theatre: PaperTheatre = null   # the light and the shadows, where the world is cut from paper
var _shadow: Node = null            # the secret's ShadowDirector (the mural, the stage taps)
var _layer: Node2D = null           # everything of ours on the screen, in its face's space
var _ink_mat: ShaderMaterial
var _sepia_mat: ShaderMaterial
var _ghost_mat: ShaderMaterial
var _slide_mat: ShaderMaterial

var _acc := 0.0
var _day := -2147483648
var _said := {}

# tonight's bill
var _open := false
var _play := -1
var _role: MuralGuide = null
var _role_spot := Vector2.ZERO
var _filled := false
var _claim_pending := false
var _ghost: Figure = null
var _role_ink: Figure = null
var _ghost_fit := 0.0
var _ghost_glow: HoldGlow = null
var _point_t := 0.0
var _applause: Applause = null

# kept shadows
var _in_light := false
var _holding := false
var _hold_t := 0.0
var _hold_glow: HoldGlow = null
var _kept: Dictionary = {}          # id -> { by, left_ms, life_ms, t0, nodes: [Figure] }
var _kept_acc := 0.0
var _default_sheet: PlayerSheets.Sheet = null   # the starting look, for a keeper who has gone

# cut-outs and slides
var _offcuts := 0
var _cutouts: Array = []            # keys of the cut-outs we carry
var _next_cut := 0
var _near_cart := false
var _cart_entry: Dictionary = {}
var _near_lantern := false
var _slide: Dictionary = {}         # { item, dir, t0, life_ms, node }
var _gaze_t := 0.0
var _gaze_pos := Vector2.ZERO

# shadows that meet
var _meet_acc := 0.0
var _met: Dictionary = {}           # pair key -> msec of the last meeting
var _hearts: Hearts = null


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	Net.inventory_received.connect(_on_inventory)
	Net.daily_find_ok.connect(_on_find_ok)
	Net.daily_find_refused.connect(_on_find_refused)
	if Net.has_inventory():
		_on_inventory(Net.inventory())


func configure(data: Dictionary) -> void:
	_world = String(data.get("world_id", "lanternfold"))
	var lf: Dictionary = data.get("lanternfold", {})
	_bill = lf.get("bill", {})
	_keep = lf.get("keep", {})
	_slides = lf.get("slides", {})
	_meet = lf.get("meet", {})
	var reveal: Dictionary = (data.get("secret", {}) as Dictionary).get("reveal", {})
	_face = reveal.get("face", {})
	_lantern = WorldData.to_vec2(reveal.get("lantern", [0, 0]))
	_outlines = _load_outlines(String(_slides.get("outlines", "")))
	var cart := _entry_by_id(String(_slides.get("cart", "puppeteer_cart")))
	_cart_entry = cart
	if not cart.is_empty() and _slides.has("lines"):
		cart["lore"] = String(cart.get("lore", "")) + " " + String((_slides["lines"] as Dictionary).get("need", ""))
	_bind()
	var paper := kit.world_art.paper_ground()
	if paper != null:
		_theatre = PaperTheatre.new()
		kit.world_art.add_child(_theatre)
		_theatre.setup(kit, paper, float(_face.get("base_y", -INF)))
		if _screen != null:
			_screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_screen.material = paper.material_for("stands")


func _load_outlines(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _entry_by_id(id: String) -> Dictionary:
	for e in kit.interactables:
		if e is Dictionary and String((e as Dictionary).get("id", "")) == id:
			return e
	return {}


## Find the screen and the mural's director (both made by shared code before or just after us), and lay our layer
## on the screen. Cheap to call again: it does nothing once bound.
func _bind() -> void:
	if _screen == null and kit != null and kit.scenery != null:
		for c in kit.scenery.get_children():
			if c is ShadowScreenView:
				_screen = c
				break
	if _shadow == null and kit != null and kit.host != null:
		_shadow = kit.host.find_child("ShadowDirector", true, false)
		if _shadow != null and "settle_hook" in _shadow:
			_shadow.settle_hook = _settle
	if _screen != null and _layer == null:
		var clip := Vector4(float(_face.get("x0", -200)), float(_face.get("base_y", 0)) - float(_face.get("height", 100)),
			float(_face.get("x1", 200)), float(_face.get("base_y", 0)) + 2.0)
		_ink_mat = _mat(INK, clip)
		_sepia_mat = _mat(SEPIA, clip)
		_ghost_mat = _mat(GHOST, clip)
		_slide_mat = _mat(Color(INK.r, INK.g, INK.b, float(_slides.get("ink", 0.42))), clip)
		_layer = Node2D.new()
		_layer.name = "LfStageLayer"
		_screen.add_child(_layer)
		_screen.move_child(_layer, 0)      # under the flock, the door and the live shadows
		_hold_glow = HoldGlow.new()
		_hold_glow.visible = false
		_layer.add_child(_hold_glow)
		# the hearts and the confetti are not shadows: over everything on the face
		_hearts = Hearts.new()
		_hearts.name = "LfHearts"
		_screen.add_child(_hearts)
		_applause = Applause.new()
		_applause.face = _face
		_applause.origin = _screen.position
		_screen.add_child(_applause)


func _mat(col: Color, clip: Vector4) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SILHOUETTE
	m.set_shader_parameter("shadow_color", col)
	m.set_shader_parameter("clip", clip)
	return m


func screen_layer() -> Node2D:
	return _layer


# ═══════════════════════════════════════════════════════════════════════════════════════════════ the frame
func update(delta: float) -> void:
	if kit == null or kit.player == null or delta <= 0.0:
		return
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_bind()
		_look_round()
	if _theatre != null:
		_theatre.update(delta)
	_update_bill(delta)
	_update_hold(delta)
	_update_slide(delta)
	_update_gaze(delta)
	_kept_acc += delta
	if _kept_acc >= 1.0:
		_kept_acc = 0.0
		_refresh_kept()
	_meet_acc += delta
	if _meet_acc >= MEET_STEP:
		_meet_acc = 0.0
		_look_for_meetings()


## The slow look: where we are (in the light, by the cart, by the lantern), whether the theatre has opened, the day.
func _look_round() -> void:
	place_look()
	var day := kit.today()
	var open: bool = _shadow != null and _shadow.has_method("mural_complete") and bool(_shadow.mural_complete())
	if day != _day or open != _open:
		_day = day
		_open = open
		_set_bill()
	if _open and _in_light and _play >= 0 and not _filled:
		var pl: Dictionary = _plays()[_play]
		_say_once("open", _line(_bill, "open") % [String(pl.get("title", "")), _word(String(pl.get("species", "")))])


# ═══════════════════════════════════════════════════════════════════════════════════════════ tonight's bill
func _plays() -> Array:
	return _bill.get("plays", [])


func _word(species: String) -> String:
	return String((_bill.get("species_words", {}) as Dictionary).get(species, "a " + species))


## Today's play (or none while the flock is still missing its bird): its guide, its ghost, the painted notice.
func _set_bill() -> void:
	_play = LfStage.play_of(_day, _plays().size()) if _open else -1
	_role = null
	_claim_pending = false
	for n in [_ghost, _role_ink, _ghost_glow]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_ghost = null
	_role_ink = null
	_ghost_glow = null
	_set_board()
	if _play < 0 or _layer == null:
		return
	var pl: Dictionary = _plays()[_play]
	var species := String(pl.get("species", "fox"))
	_role_spot = LfStage.role_spot(_face, _lantern, float(pl["x"]), float(pl["s"]))
	var cfg := _bill.duplicate()
	cfg.merge({ "face": _face, "lantern": [_lantern.x, _lantern.y], "spot": [_role_spot.x, _role_spot.y],
		"species": species, "hover": 0.0 }, true)
	_role = MuralGuide.new(cfg)
	_filled = DailyFindDirector.had_today(_world, String(_bill.get("find", "lf_bill")), _day)
	var info := PalView.sheet_info(species, 0)
	if info.is_empty():
		return
	var look := Vector2(float(pl.get("f", 1.0)), 0.0)
	_ghost = Figure.pal(info, look)
	_ghost.material = _ghost_mat
	_role_ink = Figure.pal(info, look)
	_role_ink.material = _ink_mat
	for f in [_ghost, _role_ink]:
		_place(f, float(pl["x"]), 0.0, float(pl["s"]))
		_layer.add_child(f)
		_layer.move_child(f, 0)
	# lamplight through the gap: a warm glow behind the part, brighter as an actor nears it
	_ghost_glow = HoldGlow.new()
	_ghost_glow.position = Vector2(float(pl["x"]) - _screen.position.x, -11.0 * float(pl["s"]))
	_ghost_glow.size = 13.0 * float(pl["s"])
	_layer.add_child(_ghost_glow)
	_layer.move_child(_ghost_glow, 0)
	_show_role()


func _show_role() -> void:
	if _ghost != null:
		_ghost.visible = not _filled
	if _ghost_glow != null:
		_ghost_glow.visible = not _filled
	if _role_ink != null:
		_role_ink.visible = _filled


func _set_board() -> void:
	var board := _entry_by_id(String(_bill.get("notice", "stage_board")))
	if board.is_empty():
		return
	if not board.has("_lf_lore"):
		board["_lf_lore"] = String(board.get("lore", ""))
	if _play < 0:
		board["lore"] = String(_bill.get("board_before", board["_lf_lore"]))
		return
	var pl: Dictionary = _plays()[_play]
	board["lore"] = String(_bill.get("board", "%s %s %s")) % [String(pl.get("title", "")).to_upper(), String(pl.get("blurb", "")),
		_word(String(pl.get("species", "")))]


## The ShadowDirector's settle hook: tonight's actor, told to stand near its part, shuffles onto it.
func _settle(species: String, want: Vector2, at: Vector2) -> Vector2:
	if _role != null and not _filled and species == _role.fill_species() \
			and want.distance_to(_role_spot) <= float(_bill.get("settle_radius", 30.0)):
		return _role_spot
	return at


func _update_bill(delta: float) -> void:
	if _role == null or _filled or kit.companion == null:
		return
	var c := kit.companion
	var r := _role.update(delta, c.current_form_species(), c.position, c.velocity.length(), kit.player.position, c.bond_value())
	_ghost_fit = move_toward(_ghost_fit, float(r["fit"]), delta * 3.0)
	if _ghost != null:
		_ghost.modulate.a = 0.5 + 0.4 * _ghost_fit + 0.1 * sin(Time.get_ticks_msec() * 0.003)
	if _ghost_glow != null and absf(_ghost_glow.amount - _ghost_fit) > 0.02:
		_ghost_glow.amount = _ghost_fit
		_ghost_glow.queue_redraw()
	for e in r["events"]:
		match String(e):
			"notice":
				_say_once("gap", _line(_bill, "gap") % _word(_role.fill_species()))
			"close":
				_say_once("close", _line(_bill, "close"))
			"wrong":
				_say_once("wrong", _line(_bill, "wrong") % _word(_role.fill_species()))
			"complete":
				_claim_pending = true
	if bool(r["point"]):
		c.point_at(r["target"], 1.0)
		_point_t = 0.3
	elif _point_t > 0.0:
		_point_t -= delta
		if _point_t <= 0.0:
			c.point_at(Vector2.ZERO, 0.0)
	if _claim_pending and kit.player.position.distance_to(_role_spot) <= 190.0:
		_claim_pending = false
		send_find.call(String(_bill.get("find", "lf_bill")), _play)
	elif _claim_pending:
		_say_once("bow_away", String((_bill.get("lines", {}) as Dictionary).get("bow_away", "")))


## The part is played (today's had, or just filled): ink the figure in, a little applause, the companion pleased.
func _fill(fresh: bool) -> void:
	if _filled and not fresh:
		return
	_filled = true
	_show_role()
	if fresh and _applause != null:
		_applause.start()
	if fresh and kit.companion != null:
		kit.companion.point_at(Vector2.ZERO, 0.0)
		kit.companion.notify_interaction(_role_spot, "lf_bill", ["warm", "music"])


func _on_find_ok(key: String, _spot: int, _coins: int, _item: String, _count: int, _balance: int) -> void:
	if key == String(_bill.get("find", "lf_bill")):
		_fill(true)


func _on_find_refused(key: String, _spot: int, reason: String) -> void:
	if key != String(_bill.get("find", "lf_bill")):
		return
	if reason == "given":
		_fill(true)
	elif reason == "away":
		_claim_pending = true


func bill_info() -> Dictionary:
	return { "open": _open, "play": _play, "spot": _role_spot, "filled": _filled,
		"species": _role.fill_species() if _role != null else "", "ghost": _ghost != null and _ghost.visible,
		"ink": _role_ink != null and _role_ink.visible }


# ════════════════════════════════════════════════════════════════════════════════════════════ kept shadows
func start_hold() -> void:
	if _holding:
		return
	_holding = true
	_hold_t = 0.0
	kit.hint(_line(_keep, "start"))


func _update_hold(delta: float) -> void:
	if not _holding:
		if _hold_glow != null and _hold_glow.visible:
			_hold_glow.visible = false
		return
	var need := float(_keep.get("need", 2.5))
	var r := LfStage.hold_step(_hold_t, kit.player.velocity.length(), delta, need)
	_hold_t = float(r["t"])
	if bool(r["broken"]) or not ShadowCast.in_cone(_face, _lantern, kit.player.position):
		_holding = false
		kit.hint(_line(_keep, "broken"))
		return
	if _hold_glow != null and _screen != null:
		var pc := ShadowCast.project(_face, _lantern, kit.player.position)
		_hold_glow.visible = bool(pc["ok"])
		_hold_glow.position = Vector2(float(pc["x"]) - _screen.position.x, -14.0 * float(pc["s"]))
		_hold_glow.size = 12.0 * float(pc["s"])
		_hold_glow.amount = _hold_t / need
		_hold_glow.queue_redraw()
	if bool(r["done"]):
		_holding = false
		send_world.call("keep", _keep_payload())


## What the cliff should keep: which way you face, and your companion's shadow if it's in the light beside you.
func _keep_payload() -> Dictionary:
	var out := { "pf": -1 if kit.player.facing().x < 0.0 else 1 }
	var c := kit.companion
	if c != null and c.is_met() and c.position.distance_to(kit.player.position) <= float(_keep.get("companion_within", 140.0)):
		var pc := ShadowCast.project(_face, _lantern, c.position)
		if bool(pc["ok"]) and bool(pc["on_face"]):
			out.merge({ "sp": c.current_form_species(), "cx": snappedf(float(pc["x"]), 0.1), "cs": snappedf(float(pc["s"]), 0.001),
				"cf": -1 if c.look_dir().x < 0.0 else 1 })
	return out


func holding() -> bool:
	return _holding


## A kept record from the server: { id, by, x, s, f, sp, cx, cs, cf, left_ms, life_ms }.
func add_kept(rec: Dictionary) -> void:
	if _layer == null:
		return
	var id := String(rec.get("id", ""))
	if id == "" or _kept.has(id):
		return
	var nodes: Array = []
	var by := String(rec.get("by", ""))
	var person := Figure.avatar(_sheet_of(by), Vector2(float(rec.get("f", 1)), 0.0))
	_place(person, float(rec["x"]), 0.0, float(rec["s"]))
	nodes.append(person)
	var sp := String(rec.get("sp", ""))
	if sp != "":
		var info := PalView.sheet_info(sp, 0)
		if not info.is_empty():
			var pal := Figure.pal(info, Vector2(float(rec.get("cf", 1)), 0.0))
			_place(pal, float(rec["cx"]), 0.0, float(rec["cs"]))
			nodes.append(pal)
	for n in nodes:
		n.material = _sepia_mat
		_layer.add_child(n)
		_layer.move_child(n, 0)
	_kept[id] = { "by": by, "left_ms": int(rec.get("left_ms", 0)), "life_ms": int(rec.get("life_ms", 900000)),
		"t0": Time.get_ticks_msec(), "nodes": nodes }
	_trim_kept()
	_refresh_kept()


## The newest `max` are drawn; older ones let go.
func _trim_kept() -> void:
	var cap := int(_keep.get("max", 12))
	if _kept.size() <= cap:
		return
	var ids := _kept.keys()
	ids.sort_custom(func(a, b): return int(_kept[a]["t0"]) - int(_kept[a]["life_ms"]) + int(_kept[a]["left_ms"]) \
		< int(_kept[b]["t0"]) - int(_kept[b]["life_ms"]) + int(_kept[b]["left_ms"]))
	for i in ids.size() - cap:
		_drop_kept(ids[i])


func _drop_kept(id: String) -> void:
	for n in (_kept[id]["nodes"] as Array):
		if is_instance_valid(n):
			n.queue_free()
	_kept.erase(id)


## Once a second: each kept shadow's ink, sinking back into the paper.
func _refresh_kept() -> void:
	var now := Time.get_ticks_msec()
	for id in _kept.keys():
		var k: Dictionary = _kept[id]
		var left := int(k["left_ms"]) - (now - int(k["t0"]))
		var a := LfStage.kept_alpha(left, int(k["life_ms"]), float(_keep.get("ink", 0.5)))
		if a <= 0.0:
			_drop_kept(id)
			continue
		for n in (k["nodes"] as Array):
			(n as CanvasItem).modulate.a = a


func kept_count() -> int:
	return _kept.size()


## A keeper's own sheet: yours, a friend's who is here, or a plain figure's for someone who has gone.
func _sheet_of(by: String) -> PlayerSheets.Sheet:
	var av: Node2D = kit.player if by == Net.local_id() else (kit.presence.peer_avatar(by) if kit.presence != null else null)
	if av != null and av.has_method("avatar_layers"):
		var worn: Array = av.avatar_layers()
		if not worn.is_empty():
			return worn[0]["cfg"]["sheet"]
	if _default_sheet == null:
		_default_sheet = PlayerSheets.acquire(PlayerLook.starter())
	return _default_sheet


# ═══════════════════════════════════════════════════════════════════════════════════════ cut-outs and slides
func _on_inventory(items: Array) -> void:
	var n := 0
	var cuts: Array = []
	var known: Dictionary = _slides.get("cutouts", {})
	for it in items:
		var key := String((it as Dictionary).get("key", ""))
		var q := int((it as Dictionary).get("quantity", 0))
		if key == "lf_offcut":
			if n == 0 and q > 0 and _offcuts == 0:
				_say_once("first_offcut", _line(_slides, "first_offcut"))
			n += q
		elif (known.has(key) or key.begins_with("lf_cut_")) and q > 0 and not cuts.has(key):
			cuts.append(key)
	_offcuts = n
	cuts.sort()
	_cutouts = cuts


func offcuts() -> int:
	return _offcuts


func cutouts() -> Array:
	return _cutouts


func cut() -> void:
	send_world.call("cut", {})


func hold_up() -> void:
	if _cutouts.is_empty():
		return
	var item := String(_cutouts[_next_cut % _cutouts.size()])
	_next_cut += 1
	send_world.call("hold_up", { "item": item })


func _cut_name(item: String) -> String:
	return String((_slides.get("cutouts", {}) as Dictionary).get(item, "a cut-out"))


## A slide starts (or is already crossing, from the join): its giant shadow, sailing over the cliff.
func start_slide(item: String, dir: int, left_ms: int, life_ms: int) -> void:
	if _layer == null:
		return
	if not _slide.is_empty() and is_instance_valid(_slide["node"]):
		(_slide["node"] as Node).queue_free()
	var node := Cutout.new()
	node.polys = _outlines.get(item, [])
	node.material = _slide_mat
	node.flip = dir < 0
	_layer.add_child(node)
	_slide = { "item": item, "dir": dir, "t0": Time.get_ticks_msec() - (life_ms - left_ms), "life_ms": maxi(1, life_ms), "node": node }
	_update_slide(0.0)
	if kit.player.position.distance_to(_lantern) < 700.0:
		_gaze_pos = ShadowCast.face_point(_face, 0.0, float(_face.get("height", 100.0)) * 0.5)
		_gaze_t = 3.0


func _update_slide(_delta: float) -> void:
	if _slide.is_empty():
		return
	var node: Cutout = _slide["node"]
	var k := float(Time.get_ticks_msec() - int(_slide["t0"])) / float(_slide["life_ms"])
	if k >= 1.0 or not is_instance_valid(node):
		if is_instance_valid(node):
			node.queue_free()
		_slide = {}
		return
	var pose := LfStage.slide_pose(k, _face, float(_slide["dir"]), float(_slides.get("size", 44.0)))
	node.position = Vector2(float(pose["x"]) - _screen.position.x, -float(pose["v"]))
	node.scale = Vector2(float(pose["scale"]), float(pose["scale"]))
	node.rotation = float(pose["angle"])
	node.modulate.a = float(pose["alpha"])
	if _gaze_t > 0.0:
		_gaze_pos = ShadowCast.face_point(_face, float(pose["x"]), float(pose["v"]))


func slide_info() -> Dictionary:
	return {} if _slide.is_empty() else { "item": _slide["item"], "dir": _slide["dir"] }


func _update_gaze(delta: float) -> void:
	if _gaze_t <= 0.0 or kit.companion == null:
		return
	_gaze_t -= delta
	if _gaze_t > 0.0:
		kit.companion.point_at(_gaze_pos, 0.7)
	else:
		kit.companion.point_at(Vector2.ZERO, 0.0)


# ═══════════════════════════════════════════════════════════════════════════════════════ shadows that meet
func _casters() -> Array:
	var out: Array = []
	if _screen == null:
		return out
	var nodes: Array = [kit.player, kit.companion]
	if kit.presence != null:
		nodes.append_array(kit.presence.remote_actors())
	for n in nodes:
		if n == null or not is_instance_valid(n) or out.size() >= 16:
			continue
		var p: ShadowPuppet = _screen.puppet_of(n)
		if p == null or not p.visible:
			continue
		var s := p.scale.x
		out.append({ "x": p.position.x + _screen.position.x, "v": -p.position.y, "s": s,
			"w": 9.0 if p.kind == "companion" else 6.0, "ground": (n as Node2D).position, "node": n,
			"mine": n == kit.player or n == kit.companion })
	return out


func _look_for_meetings() -> void:
	if _hearts == null:
		return
	var cs := _casters()
	var now := Time.get_ticks_msec()
	var gap := int(float(_meet.get("gap_s", 12.0)) * 1000.0)
	for i in cs.size():
		for j in range(i + 1, cs.size()):
			var a: Dictionary = cs[i]
			var b: Dictionary = cs[j]
			if not LfStage.meeting(a, b, float(_meet.get("apart", 80.0)), float(_meet.get("touch", 6.0))):
				continue
			var ia := (a["node"] as Object).get_instance_id()
			var ib := (b["node"] as Object).get_instance_id()
			var key := "%d:%d" % [mini(ia, ib), maxi(ia, ib)]
			if _met.has(key) and now - int(_met[key]) < gap:
				continue
			_met[key] = now
			_on_meet(a, b)


func _on_meet(a: Dictionary, b: Dictionary) -> void:
	var at := LfStage.meet_point(a, b)
	_screen.move_child(_hearts, -1)        # over every shadow, even one that came after it
	_hearts.add(Vector2(at.x - _screen.position.x, -at.y))
	if bool(a["mine"]) or bool(b["mine"]):
		var own: bool = bool(a["mine"]) and bool(b["mine"])
		_say_once("meet_own" if own else "meet", _line(_meet, "own" if own else "first"))
		_gaze_pos = ShadowCast.face_point(_face, at.x, at.y)
		_gaze_t = maxf(_gaze_t, 1.6)


func hearts() -> int:
	return _hearts.count() if _hearts != null else 0


## A meeting, for the checks (as if two shadows had just touched).
func debug_meet(a: Dictionary, b: Dictionary) -> void:
	_on_meet(a, b)


# ═════════════════════════════════════════════════════════════════════════════════════ taps, Use, the server
func on_entry(entry: Dictionary) -> bool:
	if String(entry.get("id", "")) == String(_slides.get("cart", "puppeteer_cart")) and _offcuts >= int(_slides.get("offcuts", 3)):
		if kit.player.position.distance_to(entry["pos"]) > float(_slides.get("cart_reach", 56.0)) + 8.0:
			return false
		cut()
		return true
	return false


func place_action() -> Dictionary:
	if kit.player.is_sitting():
		return {}
	if _near_lantern and not _cutouts.is_empty():
		return { "verb": "Hold up", "icon": String(_cutouts[_next_cut % _cutouts.size()]), "rank": 2 }
	if _near_cart and _offcuts >= int(_slides.get("offcuts", 3)):
		return { "verb": "Cut", "icon": "lf_offcut", "rank": 2 }
	if _in_light and not _holding:
		return { "verb": String(_keep.get("verb", "Hold still")), "icon": "lantern", "rank": 1 }
	return {}


func place_look() -> void:
	var p := kit.player.position
	_in_light = not _face.is_empty() and ShadowCast.in_cone(_face, _lantern, p)
	_near_cart = not _cart_entry.is_empty() and p.distance_to(_cart_entry["pos"]) <= float(_slides.get("cart_reach", 56.0))
	_near_lantern = p.distance_to(_lantern) <= float(_slides.get("lantern_reach", 64.0))


func place_use() -> void:
	if _near_lantern and not _cutouts.is_empty():
		hold_up()
	elif _near_cart and _offcuts >= int(_slides.get("offcuts", 3)):
		cut()
	elif _in_light:
		start_hold()


func _on_world_event(event: String, payload: Dictionary) -> void:
	var mine := String(payload.get("by", "")) == Net.local_id()
	match event:
		"stage":
			for rec in (payload.get("kept", []) as Array):
				if rec is Dictionary:
					add_kept(rec)
			var sl: Variant = payload.get("slide")
			if sl is Dictionary:
				start_slide(String(sl.get("item", "")), int(sl.get("dir", 1)), int(sl.get("left_ms", 0)), int(sl.get("life_ms", 45000)))
		"kept":
			add_kept(payload)
			if mine:
				kit.hint(_line(_keep, "kept_pair" if String(payload.get("sp", "")) != "" else "kept"))
				if kit.companion != null:
					kit.companion.notify_interaction(kit.player.position, "lf_kept", ["warm"])
			else:
				_say_once("first_other", _line(_keep, "first_other"))
		"keep_refused":
			var why := String(payload.get("reason", ""))
			if why == "too_soon" or why == "away":
				kit.hint(_line(_keep, why))
		"cut_ok":
			kit.hint(_line(_slides, "cut") % _cut_name(String(payload.get("item", ""))))
			if kit.companion != null:
				kit.companion.notify_interaction(kit.player.position, "lf_cut", ["small", "warm"])
		"cut_refused":
			var why := String(payload.get("reason", ""))
			if why == "need":
				kit.hint(_line(_slides, "need"))
		"slide":
			var item := String(payload.get("item", ""))
			start_slide(item, int(payload.get("dir", 1)), int(payload.get("left_ms", 0)), int(payload.get("life_ms", 45000)))
			if mine:
				kit.hint(_line(_slides, "hold") % _cut_name(item))
			else:
				_say_once("other_slide", _line(_slides, "other"))
		"hold_refused":
			var why := String(payload.get("reason", ""))
			if why == "busy" or why == "away":
				kit.hint(_line(_slides, why))


# ═══════════════════════════════════════════════════════════════════════════════════════════════ helpers
## Put a figure's FEET at face point (x, v), at scale s (its feet are drawn on its origin, as ShadowPuppet's).
func _place(n: Node2D, x: float, v: float, s: float) -> void:
	n.position = Vector2(x - _screen.position.x, -v)
	n.scale = Vector2(s, s)


func _line(block: Dictionary, key: String) -> String:
	return String((block.get("lines", {}) as Dictionary).get(key, ""))


func _say_once(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	kit.hint(line)


func _exit_tree() -> void:
	if _shadow != null and is_instance_valid(_shadow) and "settle_hook" in _shadow:
		_shadow.settle_hook = Callable()


# ═══════════════════════════════════════════════════════════════════════════════════════════ the drawings
## A still figure on the cliff: an animal off its sheet (its profile at rest) or a person in their worn layers. Drawn
## once; a material makes it a shadow, a ghost or kept ink; its modulate fades it with no redraw.
class Figure extends Node2D:
	var tex: Texture2D = null
	var sheet: Dictionary = {}
	var worn: PlayerSheets.Sheet = null      # held for as long as the shadow stays: its keeper may go before it does
	var look := Vector2.RIGHT

	static func pal(info: Dictionary, dir: Vector2) -> Figure:
		var f := Figure.new()
		f.tex = info.get("tex")
		f.sheet = info.get("sheet", {})
		f.look = dir
		f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if bool(f.sheet.get("smooth", false)) else CanvasItem.TEXTURE_FILTER_NEAREST
		return f

	static func avatar(sheet: PlayerSheets.Sheet, dir: Vector2) -> Figure:
		var f := Figure.new()
		f.worn = sheet
		sheet.users += 1
		sheet.changed.connect(f.queue_redraw)      # it may not be drawn yet
		f.look = dir
		f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return f

	func _exit_tree() -> void:
		PlayerSheets.release(worn)
		worn = null

	func _draw() -> void:
		if tex != null:
			PalSprite.draw(self, tex, { "look": look, "speed": 0.0, "time": 0.0 }, sheet)
		elif worn != null and worn.done > 0:
			SpriteActor.draw(self, worn.texture, { "facing": look, "speed": 0.0, "time": 0.0 }, worn.cfg())


## A cut-out's giant shadow: its outline polygons in shape units, drawn once; the director moves, turns and scales it.
class Cutout extends Node2D:
	var polys: Array = []
	var flip := false

	func _draw() -> void:
		for poly in polys:
			var pts := PackedVector2Array()
			for p in poly:
				pts.append(Vector2(-float(p[0]) if flip else float(p[0]), float(p[1])))
			if pts.size() >= 3:
				draw_colored_polygon(pts, Color.WHITE)


## The warm patch of paper under your shadow while you hold still for the cliff.
class HoldGlow extends Node2D:
	var size := 12.0
	var amount := 0.0

	func _draw() -> void:
		SoftGlow.draw(self, Vector2.ZERO, size * (1.2 + 0.8 * amount), Color(1.0, 0.82, 0.45, 0.18 + 0.4 * amount), 1.3)


## Little cut-paper hearts that flutter up where two shadows meet.
class Hearts extends Node2D:
	var _items: Array = []

	func add(at: Vector2) -> void:
		_items.append({ "at": at, "t": 0.0, "sway": randf_range(0.0, TAU) })
		set_process(true)
		queue_redraw()

	func count() -> int:
		return _items.size()

	func _ready() -> void:
		set_process(false)

	func _process(delta: float) -> void:
		var keep: Array = []
		for h in _items:
			h["t"] = float(h["t"]) + delta
			if float(h["t"]) < 3.0:
				keep.append(h)
		_items = keep
		if _items.is_empty():
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		for h in _items:
			var t := float(h["t"])
			var a := clampf(t / 0.2, 0.0, 1.0) * (1.0 - smoothstep(2.0, 3.0, t))
			var p: Vector2 = h["at"] + Vector2(sin(t * 3.0 + float(h["sway"])) * 3.0, -t * 10.0)
			var s := 6.0 + minf(t, 0.4) * 3.0
			var pts := PackedVector2Array()
			for i in 16:
				var u := float(i) / 16.0 * TAU
				pts.append(p + Vector2(16.0 * pow(sin(u), 3.0), -(13.0 * cos(u) - 5.0 * cos(2.0 * u) - 2.0 * cos(3.0 * u) - cos(4.0 * u))) * s / 16.0)
			draw_colored_polygon(pts, Color(0.86, 0.30, 0.22, a))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.30, 0.10, 0.07, a), 1.0)


## When tonight's part is played: paper confetti falling over the face, as if from a full house. A few seconds.
class Applause extends Node2D:
	var face: Dictionary = {}
	var origin := Vector2.ZERO
	var _bits: Array = []
	var _t := 0.0

	func _ready() -> void:
		set_process(false)

	func start() -> void:
		_bits = []
		var x0 := float(face.get("x0", -190)) - origin.x
		var x1 := float(face.get("x1", 190)) - origin.x
		var h := float(face.get("height", 112))
		for i in 40:
			_bits.append({ "x": randf_range(x0, x1), "y": -h - randf_range(0.0, 30.0), "vy": randf_range(16.0, 30.0),
				"ph": randf_range(0.0, TAU), "c": [Color(1.0, 0.92, 0.72), Color(0.88, 0.36, 0.22), Color(0.98, 0.72, 0.30)][i % 3] })
		_t = 0.0
		set_process(true)

	func _process(delta: float) -> void:
		_t += delta
		for b in _bits:
			b["y"] = float(b["y"]) + float(b["vy"]) * delta
		if _t > 5.0:
			_bits = []
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var a := 1.0 - smoothstep(3.5, 5.0, _t)
		for b in _bits:
			if float(b["y"]) > 0.0:
				continue
			var w := 2.0 * absf(sin(_t * 4.0 + float(b["ph"])))
			var c: Color = b["c"]
			draw_rect(Rect2(float(b["x"]) + sin(_t * 2.0 + float(b["ph"])) * 4.0, float(b["y"]), maxf(0.6, w), 2.0), Color(c.r, c.g, c.b, a))
