extends WorldKitDirector
## CLICKTON's own director: LIVING IN CLICKTON (docs/worlds/clickton.md). A city made entirely of bricks is a city
## where things get built up and taken apart, a brick at a time, by whoever's there. Nothing here is the world kit's
## furniture; the shared parts go through the world's own server hook (Server.Worlds.Clickton, `w:` events) and the
## rules are the pure CkAlmanac (scripts/world, tested). From the spec's `clickton` block:
##
##   * THE LOT (`yard`): two shops on the Quay Lane were never built. On their plot one model at a time (a windmill, a
##     rocket, a sailing boat, a castle tower, a hot-air balloon, a little steam engine) is built from the plan, a
##     numbered step at a time, by anyone there: Use says "Build" and the next step's bricks click on, for everyone.
##     The last step finishes it; everyone who clicked a step on is thanked with a few coins once a UTC day. Once it's
##     been looked at a while, anyone can take it apart a step at a time ("Take apart"), and the plan turns to the next
##     page; left alone, it comes apart by itself, the top step first, back into the bin. Your companion fetches from the
##     bin while you build and is delighted when one is finished.
##   * THE HARBOUR WALL (`harbour`): a low wall of pale single bricks along the water. Pick a brick of your colour at the
##     Pick-a-Brick counter, then set it in the wall: one brick each, kept a week, in a slot the server picks. Examine the
##     wall for whose brick is whose. Your companion finds your brick when you come by and sits beside it.
##   * REBUILT OVERNIGHT (`rebuild`): every UTC day a few buildings have been rebuilt in another colour (CkAlmanac,
##     the same for everyone, never announced). If you've been before, your companion notices one it's sure was
##     different, and stares up at it.
##   * THE COMPANION REBUILDS ITSELF (`rebuild_burst`): here everyone is made of bricks, so when a companion (yours, or a
##     friend's) shifts into another animal, it comes apart into bricks and clicks back together as the new one.
##   * THE CLICK (`click`): every step and every brick set clicks, positionally, at the Sound slider's level.
##
## Cost: a 0.25 s tick (the Lot's steps against the clock, Use, the wall's nearest point, the companion's noticing, a
## friend's companion changing shape); views redraw only when something changes or animates.

const Views := preload("res://scripts/presentation/mechanics/worlds/clickton_views.gd")
const TICK := 0.25
const SETTINGS_PATH := "user://settings.json"

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

var _cfg: Dictionary = {}
var _yard: Dictionary = {}
var _harbour: Dictionary = {}
var _rebuild: Dictionary = {}

# the Lot
var _model_view: Views.ModelView
var _models: Array = []
var _yard_at := Vector2.ZERO
var _model := 0
var _after := 0
var _untils: Array = []           # per step on: when it comes off (our clock, ms)
var _finished := false
var _fresh_until := 0
var _builders: Array = []
var _i_built: Dictionary = {}     # model -> true: we clicked a step on this one
var _shown := 0
var _yard_entry: Dictionary = {}
var _plan_entry: Dictionary = {}
var _bin_entry: Dictionary = {}
var _apart_said := false
var _shift_ms := 0

# the Harbour Wall
var _wall_view: Views.WallView
var _bricks: Dictionary = {}      # slot -> { color, by, name, set_ms }
var _wall_entry: Dictionary = {}
var _bin_entries: Array = []
var _holding := -1                # the colour index we carry from the counter, or -1
var _carried: Sprite2D
var _greeted := false

# rebuilt overnight
var _changed: Array = []          # [{ pos, top, now_name, was_name, said }]
var _notices := 0

# the companion's bursts
var _friend_forms: Dictionary = {}

var _click_players: Array = []
var _click_i := 0
var _rng := RandomNumberGenerator.new()
var _acc := 0.0
var _said: Dictionary = {}
var _action: Dictionary = {}


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	if k.companion != null:
		k.companion.form_changed.connect(_on_form_changed)


func configure(data: Dictionary) -> void:
	_cfg = data.get("clickton", {}) if data.get("clickton", {}) is Dictionary else {}
	if _cfg.is_empty():
		return
	_rng.seed = 0xC11C
	_yard = _cfg.get("yard", {})
	_harbour = _cfg.get("harbour", {})
	_rebuild = _cfg.get("rebuild", {})
	_build_clicks()
	_build_yard()
	_build_harbour()
	_apply_rebuild(data)
	_acc = TICK


## The shared clock (the server's unix ms) plus a test shift.
func now_ms() -> int:
	return kit.now_ms() + _shift_ms


func debug_shift_ms(ms: int) -> void:
	_shift_ms += ms
	_acc = TICK


func _line(cfg: Dictionary, key: String) -> String:
	return String((cfg.get("lines", {}) as Dictionary).get(key, ""))


func _say(key: String, text: String) -> void:
	if text == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(text)


func _entry(id: String, pos: Vector2, label: String, prompt: String, key: String, reach: float) -> Dictionary:
	var e := { "pos": pos, "label": label, "id": id, "tags": ["bricks", "together"], "kind": "prop", "render_index": -1,
		"lore": "", "affordances": {}, "form_effects": {}, "flare": false, "reach": reach, "prompt": prompt }
	e[key] = true
	kit.interactables.append(e)
	return e


func _sprite(path: String, pos: Vector2, name: String) -> Sprite2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var sp := Sprite2D.new()
	sp.name = name
	sp.texture = tex
	sp.centered = false
	sp.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height() + 8.0)   # the city's props: bottom 8 px under the foot
	sp.position = pos
	kit.scenery.add_child(sp)
	return sp


func update(delta: float) -> void:
	if delta <= 0.0 or _cfg.is_empty():
		return
	_acc += delta
	if _acc < TICK:
		return
	_acc = 0.0
	_tick_yard()
	_tick_wall()
	_tick_rebuild()
	_tick_friend_forms()
	_refresh_action()


# --------------------------------------------------------------------------------------------------- the click
func _build_clicks() -> void:
	var click: Dictionary = _cfg.get("click", {})
	for i in 3:
		var p := AudioStreamPlayer2D.new()
		p.name = "CkClick%d" % i
		p.max_distance = 600.0
		kit.scenery.add_child(p)
		_click_players.append(p)


## A click (or a softer pop) at `pos`: a free player from a little pool, at the Sound slider's level.
func click_at(pos: Vector2, pop := false) -> void:
	var click: Dictionary = _cfg.get("click", {})
	var list: Array = click.get("pops" if pop else "sounds", [])
	if list.is_empty() or _click_players.is_empty():
		return
	var path := String(list[_rng.randi() % list.size()])
	if not ResourceLoader.exists(path):
		return
	var p: AudioStreamPlayer2D = _click_players[_click_i % _click_players.size()]
	_click_i += 1
	p.stream = load(path)
	p.position = pos
	var db := float(click.get("volume_db", -12.0))
	var music := kit.host.get_node_or_null("/root/Music") if kit.host != null and kit.host.is_inside_tree() else null
	if music != null and music.has_method("sound_offset_db"):
		db += float(music.sound_offset_db())
	if db <= -60.0:
		return
	p.volume_db = db
	p.pitch_scale = _rng.randf_range(0.94, 1.08)
	p.play()


# ----------------------------------------------------------------------------------------------------- the Lot
func _build_yard() -> void:
	if _yard.is_empty():
		return
	_yard_at = WorldData.to_vec2(_yard.get("at", [0, 0]))
	_models = _yard.get("models", [])
	_model_view = Views.ModelView.new()
	_model_view.name = "CkModel"
	_model_view.position = _yard_at
	for m in _models:
		var path := String(m.get("atlas", ""))
		_model_view.atlases.append(load(path) if ResourceLoader.exists(path) else null)
		var fr: Array = m.get("frame", [84, 100])
		_model_view.frames.append(Vector2i(int(fr[0]), int(fr[1])))
		_model_view.feet.append(WorldData.to_vec2(m.get("foot", [42, 92])))
	kit.scenery.add_child(_model_view)
	var plan := WorldData.to_vec2(_yard.get("plan", [0, 0]))
	var bin := WorldData.to_vec2(_yard.get("bin", [0, 0]))
	_sprite("res://assets/sprites/ck_plan.png", plan, "CkPlan")
	_sprite("res://assets/sprites/ck_brick_bin.png", bin, "CkBrickBin")
	var reach := float(_yard.get("reach", 62))
	_yard_entry = _entry("ck_lot_model", _yard_at + Vector2(0, 6), "the Lot", "Build", "ck_yard", reach)
	_plan_entry = _entry("ck_lot_plan", plan, "the plan", "Read", "ck_plan", 40.0)
	_bin_entry = _entry("ck_lot_bin", bin, "the brick bin", "", "ck_bin", 40.0)
	_model = 0
	_after = 0
	_model_view.set_state(0, 0, false)


## The Lot as the server says it is (a step on or off, or what stands as we arrive).
func apply_yard(p: Dictionary) -> void:
	var now := now_ms()
	_model = clampi(int(p.get("model", 0)), 0, maxi(0, _models.size() - 1))
	_after = clampi(int(p.get("after", _model)), 0, maxi(0, _models.size() - 1))
	_untils = []
	for l in p.get("lefts", []):
		_untils.append(now + int(l))
	_finished = bool(p.get("finished", false))
	_fresh_until = now + int(p.get("fresh_ms", 0))
	_builders = p.get("builders", [])
	var kind := String(p.get("kind", "state"))
	var by := String(p.get("by", ""))
	var mine := by != "" and by == Net.local_id()
	var k := _untils.size()
	var near := kit.player != null and kit.player.position.distance_to(_yard_at) < 520.0
	var lines: Dictionary = _yard.get("lines", {})
	if kind == "add":
		if mine:
			_i_built[_model] = true
		if near:
			_click_run(k)
		if _finished and k > 0:
			_on_finished(mine, near)
		elif mine:
			if _said.has("yard_first"):
				kit.hint(String(lines.get("added", "")) % [k, _label(_model, k - 1)])
			_say("yard_first", String(lines.get("first", "")))
			_fetch_from_bin()
		elif near and String(p.get("name", "")) != "":
			kit.hint(String(lines.get("friend", "")) % [String(p.get("name", "")), _label(_model, k - 1)])
	elif kind == "take":
		if near:
			click_at(_yard_at + Vector2(0, -30), true)
		if mine:
			kit.hint(String(lines.get("taken", "")) % _cap(_label(_model, k)))
	_show(kind != "state")


func _on_finished(mine: bool, near: bool) -> void:
	var lines: Dictionary = _yard.get("lines", {})
	var name := _model_name(_model)
	if near:
		kit.hint(String(lines.get("finished", "")) % name)
		if kit.companion.is_met():
			kit.companion.delight_at(_yard_at + Vector2(0, -30))
	elif _i_built.has(_model):
		kit.hint(String(lines.get("finished_far", "")) % name)
	if _i_built.has(_model):
		send_world.call("yard_claim", {})


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t


func _label(m: int, step: int) -> String:
	if m < 0 or m >= _models.size():
		return ""
	var labels: Array = (_models[m] as Dictionary).get("labels", [])
	return String(labels[step]) if step >= 0 and step < labels.size() else ""


func _model_name(m: int) -> String:
	return String((_models[m] as Dictionary).get("name", "")) if m >= 0 and m < _models.size() else ""


func _model_steps(m: int) -> int:
	return int((_models[m] as Dictionary).get("steps", 1)) if m >= 0 and m < _models.size() else 1


## The step's bricks click on one after another (a little run of clicks, like snapping them down).
func _click_run(k: int) -> void:
	var n := 3
	for i in n:
		var t := get_tree().create_timer(0.07 * i) if is_inside_tree() else null
		if t == null:
			click_at(_yard_at + Vector2(0, -20))
			return
		t.timeout.connect(click_at.bind(_yard_at + Vector2(_rng.randf_range(-16, 16), -10.0 - 3.0 * k)))


func _fetch_from_bin() -> void:
	if not kit.companion.is_met():
		return
	var bin := WorldData.to_vec2(_yard.get("bin", [0, 0]))
	if kit.companion.position.distance_to(bin) < 260.0 and not _said.has("fetch_line"):
		_said["fetch_line"] = true
		kit.hint(_line(_yard, "companion"))
	if kit.companion.position.distance_to(bin) < 260.0:
		kit.companion.issue_command("visit", bin + Vector2(0, 10))


## Steps on right now (what's drawn), and what's on the plan.
func steps_on() -> int:
	return CkAlmanac.steps_on(_untils, now_ms())


func yard_model() -> int:
	return _model


func yard_finished() -> bool:
	return _finished and steps_on() > 0


func model_view() -> Node2D:
	return _model_view


func _show(animate: bool) -> void:
	var k := steps_on()
	if k == 0 and not _untils.is_empty():
		# it has all come off: bare, and the plan is on its next page
		_untils = []
		_finished = false
		_model = _after
	if _model_view != null:
		var on_screen := kit.player != null and kit.player.position.distance_to(_yard_at) < 700.0
		_model_view.set_state(_model, k, animate and on_screen)
	_shown = k
	_yard_prompts()


func _tick_yard() -> void:
	if _model_view == null:
		return
	var k := steps_on()
	if k != _shown:
		# a step came off by itself (nobody's touched it a while, or a finished model is going back in the bin)
		var near := kit.player.position.distance_to(_yard_at) < 520.0
		if near:
			click_at(_yard_at + Vector2(0, -24), true)
			if not _finished and not _apart_said:
				_apart_said = true
				kit.hint(_line(_yard, "apart"))
		_show(true)
	elif _finished and now_ms() >= _fresh_until:
		_yard_prompts()


func _yard_prompts() -> void:
	if _yard_entry.is_empty():
		return
	var k := steps_on()
	_yard_entry["label"] = _model_name(_model) if k > 0 else "the Lot"
	if _finished and k > 0:
		_yard_entry["prompt"] = "Take apart" if now_ms() >= _fresh_until else "Examine"
	else:
		_yard_entry["prompt"] = "Build"


func _plan_line() -> String:
	var lines: Dictionary = _yard.get("lines", {})
	var k := steps_on()
	if _finished and k > 0:
		return String(lines.get("plan_done", "")) % [_cap(_model_name(_model)), _model_name(_after)]
	if k == 0:
		return String(lines.get("plan_bare", "")) % [_cap(_model_name(_model)), _model_steps(_model)]
	return String(lines.get("plan", "")) % [_model_name(_model), k + 1, _model_steps(_model), _label(_model, k)]


func _model_line() -> String:
	var lines: Dictionary = _yard.get("lines", {})
	var k := steps_on()
	if _finished and k > 0:
		var names := ", ".join(_builders.slice(0, maxi(0, _builders.size() - 1)))
		var who := String(_builders[-1]) if _builders.size() > 0 else "somebody"
		if _builders.size() > 1:
			who = names + " and " + who
		return String(lines.get("built_by", "")) % [_cap(_model_name(_model)), who]
	if k > 0:
		return String(lines.get("standing", "")) % [_cap(_model_name(_model)), k, _model_steps(_model)]
	return _plan_line()


func _try_build() -> void:
	if kit.player.position.distance_to(_yard_at) > float(_yard.get("reach", 62)) + 10.0:
		kit.hint(_line(_yard, "away"))
		return
	if _finished and steps_on() > 0:
		if now_ms() < _fresh_until:
			kit.hint(_line(_yard, "breather"))
		else:
			send_world.call("yard_take", {})
		return
	send_world.call("yard_add", {})


# -------------------------------------------------------------------------------------------- the Harbour Wall
func _build_harbour() -> void:
	if _harbour.is_empty():
		return
	var x0 := float(_harbour.get("x0", 0))
	var foot := float(_harbour.get("foot", 0))
	var wall := _sprite("res://assets/sprites/ck_harbour_wall.png", Vector2(x0, foot), "CkHarbourWall")
	if wall != null:
		wall.offset = Vector2(-2, -wall.texture.get_height() + 8.0)
	_wall_view = Views.WallView.new()
	_wall_view.name = "CkHarbourBricks"
	_wall_view.position = Vector2(x0, foot + 0.5)   # just in front of the wall's own sprite in the depth sort
	_wall_view.cols = int(_harbour.get("cols", 57))
	_wall_view.rows = int(_harbour.get("rows", 3))
	_wall_view.stud = float(_harbour.get("stud", 8))
	_wall_view.course = float(_harbour.get("course", 6))
	for c in _harbour.get("colors", []):
		_wall_view.colors.append(WorldData.to_color((c as Dictionary).get("color", [1, 1, 1])))
	kit.scenery.add_child(_wall_view)
	var counter: Dictionary = _harbour.get("counter", {})
	_sprite("res://assets/sprites/ck_pick_counter.png", WorldData.to_vec2(counter.get("at", [0, 0])), "CkPickCounter")
	var colors: Array = _harbour.get("colors", [])
	var bins: Array = counter.get("bins", [])
	for i in mini(bins.size(), colors.size()):
		var name := String((colors[i] as Dictionary).get("name", ""))
		var e := _entry("ck_bin_%d" % i, WorldData.to_vec2(bins[i]), "a bin of %s bricks" % name, "Pick %s" % name, "ck_pick", 22.0)
		e["ck_color"] = i
		_bin_entries.append(e)
	_wall_entry = _entry("ck_harbour_wall", Vector2(x0 + 20, foot - 12), "the Harbour Wall", "Examine", "ck_wall",
		float(_harbour.get("reach", 40)))


func _wall_colors() -> Array:
	return _harbour.get("colors", [])


func _color_name(i: int) -> String:
	var c := _wall_colors()
	return String((c[i] as Dictionary).get("name", "")) if i >= 0 and i < c.size() else ""


func holding() -> int:
	return _holding


func wall_bricks() -> Dictionary:
	return _bricks


func wall_view() -> Node2D:
	return _wall_view


## Pick a brick of colour `i` at the counter: it's in your hand until you set it (or pick another).
func pick(i: int) -> void:
	if i < 0 or i >= _wall_colors().size():
		return
	var first := _holding < 0 and not _said.has("picked")
	_holding = i
	_said["picked"] = true
	kit.hint(_line(_harbour, "picked_first" if first else "picked") % _color_name(i))
	click_at(kit.player.position, true)
	if _carried == null and ResourceLoader.exists("res://assets/sprites/ck_carried_brick.png"):
		_carried = Sprite2D.new()
		_carried.name = "CkCarried"
		_carried.texture = load("res://assets/sprites/ck_carried_brick.png")
		_carried.position = Vector2(7, -16)
		kit.player.add_child(_carried)
	if _carried != null:
		_carried.modulate = WorldData.to_color((_wall_colors()[i] as Dictionary).get("color", [1, 1, 1]))
		_carried.visible = true


func _set_brick() -> void:
	if _holding < 0:
		kit.hint(_line(_harbour, "need"))
		return
	send_world.call("wall_set", { "color": _holding })


func apply_wall(bricks: Array) -> void:
	_bricks = {}
	var now := now_ms()
	for b in bricks:
		_bricks[int(b.get("slot", -1))] = { "color": int(b.get("color", 0)), "by": String(b.get("by", "")),
			"name": String(b.get("name", "")), "set_ms": now - int(b.get("age_ms", 0)) }
		if String(b.get("by", "")) == Net.local_id():
			_wall_view_mine(int(b.get("slot", -1)))
	_sync_wall()


func apply_wall_brick(p: Dictionary) -> void:
	var slot := int(p.get("slot", -1))
	var was := int(p.get("was", -1))
	var by := String(p.get("by", ""))
	if was >= 0 and _bricks.has(was) and String(_bricks[was]["by"]) == by:
		_bricks.erase(was)
	_bricks[slot] = { "color": int(p.get("color", 0)), "by": by, "name": String(p.get("name", "")), "set_ms": now_ms() }
	var pos := _slot_world(slot)
	if kit.player.position.distance_to(pos) < 500.0:
		click_at(pos)
	if by == Net.local_id():
		_wall_view_mine(slot)
		kit.hint(_line(_harbour, "changed" if was >= 0 else "set") % _color_name(int(p.get("color", 0))))
		_holding = -1
		if _carried != null:
			_carried.visible = false
		if _wall_view != null:
			_wall_view.gleam()
		if kit.companion.is_met():
			kit.companion.delight_at(pos)
	_sync_wall()


func _wall_view_mine(slot: int) -> void:
	if _wall_view != null:
		_wall_view.mine = slot


func _sync_wall() -> void:
	if _wall_view != null:
		_wall_view.bricks = _bricks
		_wall_view.changed()


func _slot_world(slot: int) -> Vector2:
	return CkAlmanac.slot_center(slot, float(_harbour.get("x0", 0)), float(_harbour.get("foot", 0)),
		int(_harbour.get("cols", 57)), int(_harbour.get("rows", 3)), float(_harbour.get("stud", 8)), float(_harbour.get("course", 6)))


func _my_slot() -> int:
	for s in _bricks:
		if String(_bricks[s]["by"]) == Net.local_id():
			return int(s)
	return -1


func _tick_wall() -> void:
	if _wall_entry.is_empty():
		return
	var x0 := float(_harbour.get("x0", 0))
	var cols := int(_harbour.get("cols", 57))
	var stud := float(_harbour.get("stud", 8))
	var pp := kit.player.position
	# the wall's one entry follows you along it, so its bubble is always the bit of wall beside you
	var x := clampf(pp.x, x0 + 4.0, x0 + cols * stud - 4.0)
	var pos := Vector2(x, float(_harbour.get("foot", 0)) - 12.0)
	if pos.distance_squared_to(_wall_entry["pos"]) > 4.0:
		_wall_entry["pos"] = pos
	_wall_entry["prompt"] = "Set brick" if _holding >= 0 else "Examine"
	if pp.distance_to(pos) < 160.0:
		_say("wall_first", _line(_harbour, "first"))
	# your companion finds your brick when you come by, once a visit
	var mine := _my_slot()
	if mine >= 0 and not _greeted and kit.companion.is_met():
		var at := _slot_world(mine)
		if pp.distance_to(at) < 140.0:
			_greeted = true
			kit.companion.issue_command("visit", at + Vector2(0, -12))
			kit.hint(_line(_harbour, "companion"))


func _wall_line() -> String:
	var lines: Dictionary = _harbour.get("lines", {})
	if _bricks.is_empty():
		return String(lines.get("wall_empty", ""))
	var col := CkAlmanac.nearest_col(kit.player.position.x, float(_harbour.get("x0", 0)), int(_harbour.get("cols", 57)),
		float(_harbour.get("stud", 8)))
	var s := CkAlmanac.nearest_slot(_bricks.keys(), col, int(_harbour.get("cols", 57)))
	var b: Dictionary = _bricks[s]
	var where := absi(posmod(s, int(_harbour.get("cols", 57))) - col)
	if where <= 3:
		if String(b["by"]) == Net.local_id():
			return String(lines.get("yours", "")) % [_color_name(int(b["color"])),
				CkAlmanac.about_days((now_ms() - int(b["set_ms"])) / 86400000.0)]
		return String(lines.get("theirs", "")) % [String(b["name"]), _color_name(int(b["color"]))]
	return String(lines.get("wall", "")) % _bricks.size()


# ------------------------------------------------------------------------------------------- rebuilt overnight
func _apply_rebuild(_data: Dictionary) -> void:
	if _rebuild.is_empty():
		return
	var today := kit.today()
	var settings := SaveStore.load_json(SETTINGS_PATH)
	var last := int(settings.get("ck_last_day", -1))
	var palettes: Dictionary = _rebuild.get("palettes", {})
	var assign: Dictionary = _rebuild.get("buildings", {})
	var rate := float(_rebuild.get("rate", 0.06))
	var back := int(_rebuild.get("look_back", 40))
	for v in kit.scenery.get_children():
		if not v is BuildingView:
			continue
		var bv := v as BuildingView
		var id := String(bv.spec.get("id", ""))
		if not assign.has(id):
			continue
		var pal: Array = palettes.get(String(assign[id]), [])
		var own: Variant = bv.spec.get("wall", [1, 1, 1])
		var c := CkAlmanac.rebuilt_color(id, today, pal.size(), rate, back)
		if c >= 0:
			bv.spec["wall"] = (pal[c] as Dictionary).get("color", own)
			bv.queue_redraw()
		if last >= 0 and CkAlmanac.changed_between(id, last, today, pal.size(), rate, back):
			var was := CkAlmanac.rebuilt_color(id, last, pal.size(), rate, back)
			var r: Array = bv.spec.get("rect", [0, 0, 0, 0])
			_changed.append({ "pos": Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3])),
				"top": Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) - float(bv.spec.get("h", 60)) * 0.6),
				"now_name": _pal_name(pal, c, own), "was_name": _pal_name(pal, was, own), "said": false })
	if Net.in_world() and last != today:
		settings["ck_last_day"] = today
		SaveStore.save_json(SETTINGS_PATH, settings)


## A colour's name: the palette's, or (for a building's own colour) the nearest named one.
static func _pal_name(pal: Array, i: int, own: Variant) -> String:
	if i >= 0 and i < pal.size():
		return String((pal[i] as Dictionary).get("name", ""))
	var target := WorldData.to_color(own)
	var best := ""
	var bd := INF
	for p in pal:
		var c := WorldData.to_color((p as Dictionary).get("color", [1, 1, 1]))
		var d := Vector3(c.r - target.r, c.g - target.g, c.b - target.b).length_squared()
		if d < bd:
			bd = d
			best = String((p as Dictionary).get("name", ""))
	return best


## Buildings rebuilt since our last visit, and whether each has been noticed (tests).
func changed_buildings() -> Array:
	return _changed


func _tick_rebuild() -> void:
	if _changed.is_empty() or _notices >= int(_rebuild.get("max_notices", 3)) or not kit.companion.is_met():
		return
	var reach := float(_rebuild.get("notice", 120))
	for c in _changed:
		if bool(c["said"]):
			continue
		var p: Vector2 = c["pos"]
		if kit.player.position.distance_to(p) < reach and kit.companion.position.distance_to(p) < reach + 40.0:
			c["said"] = true
			if String(c["now_name"]) == String(c["was_name"]):
				continue
			_notices += 1
			kit.companion.glance_toward(c["top"])
			kit.companion.point_at(c["top"], 0.8, 2.6)
			var key := "notice_first" if _notices == 1 else "notice"
			kit.hint(_line(_rebuild, key) % [String(c["now_name"]), String(c["was_name"])])
			return


# ------------------------------------------------------------------------------------ the companion rebuilds itself
func _on_form_changed() -> void:
	if kit.companion != null:
		burst_at(kit.companion)


## The little burst of bricks over `who` (a companion), and the click of it going back together.
func burst_at(who: Node2D) -> void:
	var cfg: Dictionary = _cfg.get("rebuild_burst", {})
	if cfg.is_empty() or who == null or not is_instance_valid(who):
		return
	if kit.player != null and kit.player.position.distance_to(who.position) > 700.0:
		return
	var b := Views.Burst.new()
	b.name = "CkBurst"
	for c in cfg.get("colors", []):
		b.colors.append(WorldData.to_color(c))
	b.n = int(cfg.get("bricks", 14))
	b.seconds = float(cfg.get("seconds", 0.7))
	b.position = Vector2(0, -8)
	who.add_child(b)
	click_at(who.position)


func _tick_friend_forms() -> void:
	if kit.presence == null:
		return
	for a in kit.presence.remote_actors():
		if not a is CompanionView or not is_instance_valid(a):
			continue
		var cv := a as CompanionView
		var id := cv.get_instance_id()
		var sp := cv.current_form_species()
		if _friend_forms.has(id) and String(_friend_forms[id]) != sp and sp != "":
			burst_at(cv)
		_friend_forms[id] = sp


# ----------------------------------------------------------------------------------------------- Use and taps
func _refresh_action() -> void:
	_action = {}
	if kit.player == null or kit.player.is_sitting():
		return
	var pp := kit.player.position
	if not _yard.is_empty() and pp.distance_to(_yard_at) <= float(_yard.get("reach", 62)):
		if not (_finished and steps_on() > 0):
			_action = { "verb": "Build", "icon": "stone", "rank": 1, "kind": "build" }
		elif now_ms() >= _fresh_until:
			_action = { "verb": "Take apart", "icon": "stone", "rank": 1, "kind": "build" }
		return
	if _holding >= 0 and not _wall_entry.is_empty() and pp.distance_to(_wall_entry["pos"]) <= float(_harbour.get("reach", 40)):
		_action = { "verb": "Set brick", "icon": "stone", "rank": 1, "kind": "wall" }


func place_action() -> Dictionary:
	if _action.is_empty():
		return {}
	return { "verb": _action["verb"], "icon": _action["icon"], "rank": _action["rank"] }


func place_look() -> void:
	_refresh_action()


func place_use() -> void:
	match String(_action.get("kind", "")):
		"build":
			_try_build()
		"wall":
			_set_brick()


func on_entry(entry: Dictionary) -> bool:
	if entry.has("ck_yard"):
		if String(entry.get("prompt", "")) == "Examine":
			kit.hint(_model_line())
		else:
			_try_build()
		return true
	if entry.has("ck_plan"):
		kit.hint(_plan_line())
		return true
	if entry.has("ck_bin"):
		kit.hint(_line(_yard, "bin"))
		return true
	if entry.has("ck_pick"):
		pick(int(entry.get("ck_color", 0)))
		return true
	if entry.has("ck_wall"):
		if _holding >= 0:
			_set_brick()
		else:
			kit.hint(_wall_line())
		return true
	return false


func _on_world_event(event: String, payload: Dictionary) -> void:
	var yl: Dictionary = _yard.get("lines", {})
	match event:
		"yard":
			apply_yard(payload)
		"yard_refused":
			match String(payload.get("reason", "")):
				"away":
					kit.hint(String(yl.get("away", "")))
				"breather":
					kit.hint(String(yl.get("breather", "")))
		"yard_paid":
			kit.wallet(int(payload.get("balance", 0)))
			kit.hint(String(yl.get("paid", "")) % int(payload.get("coins", 0)))
		"yard_claim_refused":
			if String(payload.get("reason", "")) == "given":
				kit.hint(String(yl.get("given", "")))
		"wall":
			apply_wall(payload.get("bricks", []))
		"wall_brick":
			apply_wall_brick(payload)
		"wall_refused":
			if String(payload.get("reason", "")) == "away":
				kit.hint(_line(_harbour, "away"))
