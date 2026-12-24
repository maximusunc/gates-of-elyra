extends Node2D
## The try-it page for players drawn live from the 3D model (docs/player-3d-look-plan.md, steps 3 to 5): a field with you in it and
## as many others as you like, everyone's sheets being made as you watch, and a measurement to run on a real phone. Not part
## of the game: tools/rig3d/try_player.py packs this, and what it needs, into a small web page of its own.
##
## The page's buttons are HTML (tools/rig3d/try_player.html) and call `command`; run by itself, the keys 1 to 5 choose a style,
## N a new look, C a crowd, M measures.

const STYLES := ["soft", "pixel", "button", "storybook", "inked"]
const RUN := 119.0                 # game pixels a second: 2.2 strides of 54
const WALK := 34.0
const STRIDE := {"run": 54.0, "walk": 30.0}
const IDLE_SECONDS := 4.0
const SKINS := ["#eec3a1", "#7a4a2e", "#d8a07a", "#f3d3b8", "#5a3524", "#b97f56"]
const HAIRS := ["#7a4a2e", "#2a2228", "#c8c4d4", "#d9a04a", "#a8442e", "#4a6a8a"]
const CLOTHES := ["#c9603d", "#e0b04c", "#5f8a5a", "#4f6a8a", "#5a4a72", "#d08aa0", "#e8dcc8", "#3f7a78", "#6e4e36"]

const GLASSES := ["#3a2a2a", "#a8442e", "#4f6a8a", "#d9a04a"]
const FURS := ["#d8783a", "#a0703f", "#8a8a94", "#e8dcc8", "#4a3a34"]
const SCALES := ["#7fb069", "#5f9ab0", "#c98a5a", "#a87fb8"]
const ALIENS := ["#b8a2e0", "#8fc48f", "#e0a0b8", "#8fb8d8"]
const METALS := ["#9fb4c4", "#c4b49f", "#b88a7a", "#d8dce0"]
const EXTRAS := ["#f4e6cc", "#f2c14e", "#e4574e", "#7ff0e0", "#5a4a72"]

var _people: Array[Person] = []
var _field: Node2D
var _style := "soft"
var _crowd := 0
var _rng := RandomNumberGenerator.new()
var _page: JavaScriptObject
var _on_command: JavaScriptObject
var _measuring := false
var _floor := 1.0                  # how far down the screen the buttons begin
var _asked := 0                    # when your newest look was asked for
var _began := 0


class Person extends Node2D:
	var sheet: PlayerSheets.Sheet
	var goal := Vector2.ZERO
	var speed := 0.0
	var wait := 0.0
	var facing := 0
	var mirrored := false
	var phase := 0.0
	var action := "idle"
	var mine := false
	var _shown := []

	func wear(s: PlayerSheets.Sheet, smooth: bool) -> void:
		PlayerSheets.release(sheet)
		sheet = s
		texture_filter = TEXTURE_FILTER_LINEAR if smooth else TEXTURE_FILTER_NEAREST
		_shown = []

	func go(delta: float) -> void:
		var way := goal - position
		if way.length() < 2.0 or speed <= 0.0:
			action = "idle"
			phase += delta / IDLE_SECONDS
		else:
			var step := way.limit_length(speed * delta)
			position += step
			action = "run" if speed > 60.0 else "walk"
			phase += step.length() / float(STRIDE[action])
			var turn := posmod(roundi(way.angle() / (PI / 4.0)), 8)      # 0 right, 2 down, 4 left, 6 up
			facing = [2, 1, 0, 1, 2, 3, 4, 3][turn]
			mirrored = turn in [3, 4, 5]
		var shown := action
		if sheet == null or not sheet.has("idle"):
			return
		if not sheet.has(action) or sheet.plan.count(action) == 0:
			shown = "run" if action == "walk" and sheet.has("run") else "idle"
		var t := fposmod(phase, 1.0)
		if shown == "idle" and not sheet.whole():
			t = 0.0
		var now := [sheet.plan.rect(shown, t, facing), mirrored]
		if now != _shown:
			_shown = now
			queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 8.0, Color(0.1, 0.16, 0.1, 0.22))
		if _shown.is_empty():
			return
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if _shown[1] else 1.0, 1.0))
		var cell := Vector2(sheet.plan.cell)
		draw_texture_rect_region(sheet.texture, Rect2(-cell.x / 2.0, sheet.plan.foot - cell.y, cell.x, cell.y), _shown[0])


func _ready() -> void:
	_rng.seed = 7
	_field = Node2D.new()
	_field.y_sort_enabled = true
	add_child(_field)
	get_viewport().size_changed.connect(_fit)
	_fit()
	if OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface("tryPage")
		_on_command = JavaScriptBridge.create_callback(func(args: Array) -> void: command(String(args[0]), args[1]))
		_page.command = _on_command
	var before := Time.get_ticks_usec()
	PlayerSheets._instance()
	_began = Time.get_ticks_usec() - before
	_add(true)
	await get_tree().process_frame
	await get_tree().process_frame
	if _page != null:
		_page.ready()
	if "--measure" in OS.get_cmdline_user_args():
		_measure()


func _fit() -> void:
	var size := Vector2(DisplayServer.window_get_size())
	# as big as in the game: 360 of its pixels down the short side
	get_window().content_scale_factor = maxf(1.0, minf(size.x, size.y) / 270.0)
	queue_redraw()


func _room() -> Vector2:
	return get_viewport_rect().size * Vector2(1.0, _floor)


func _draw() -> void:
	var r := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, r), Color("#8fb57c"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 90:
		draw_circle(Vector2(rng.randf() * r.x, rng.randf() * r.y), rng.randf_range(8, 30), Color(0.62, 0.77, 0.5, 0.22))
	for i in 160:
		var p := Vector2(rng.randf() * r.x, rng.randf() * r.y)
		draw_line(p, p + Vector2(rng.randf_range(-1.5, 1.5), -4), Color("#6f9a62"), 1.0)


# ------------------------------------------------------------------ people

func _look(style: String) -> Dictionary:
	var pick := func(a: Array) -> String: return a[_rng.randi() % a.size()]
	var choices: Dictionary = PlayerLook.rules()["choices"]
	var look := {
		"style": style, "skin": pick.call(SKINS), "hair_color": pick.call(HAIRS), "top_color": pick.call(CLOTHES), "bottom_color": pick.call(CLOTHES),
		"height": _rng.randf_range(0.82, 1.2), "build": _rng.randf_range(0.82, 1.25), "legs_len": _rng.randf_range(0.85, 1.15),
		"head": _rng.randf_range(0.9, 1.12), "belly": maxf(0.0, _rng.randf_range(-0.8, 1.0)),
		"hair": pick.call(choices["hair"]), "eyes_style": pick.call(choices["eyes_style"]), "mouth_style": pick.call(choices["mouth_style"]),
		"head_shape": pick.call(choices["head_shape"]), "ear": pick.call(choices["ear"]) if _rng.randf() < 0.4 else "round",
		"blush": _rng.randf() < 0.7, "freckles": _rng.randf() < 0.25, "nose": _rng.randf() < 0.3,
		"accent": pick.call(CLOTHES), "top": pick.call(choices["top"]), "bottom": pick.call(choices["bottom"]),
		"scarf": pick.call(CLOTHES) if _rng.randf() < 0.3 else "", "beard": pick.call(HAIRS) if _rng.randf() < 0.25 else "",
		"glasses": pick.call(GLASSES) if _rng.randf() < 0.3 else "",
		"horns": pick.call(EXTRAS) if _rng.randf() < 0.12 else "", "antennae": pick.call(EXTRAS) if _rng.randf() < 0.1 else "",
		"tail": pick.call(choices["tail"]) if _rng.randf() < 0.2 else "", "belly_color": pick.call(EXTRAS) if _rng.randf() < 0.12 else "",
	}
	if _rng.randf() < 0.5:      # half of them people, half one of the other kinds
		look["kind"] = choices["kind"][1 + _rng.randi() % 4]
		look["skin"] = pick.call({"critter": FURS, "dino": SCALES, "alien": ALIENS, "robot": METALS}[look["kind"]])
		if _rng.randf() < 0.8:
			look["hair"] = "none"
		match look["kind"]:
			"critter":
				look["ear"] = ["cat", "bear", "floppy"][_rng.randi() % 3]
				look["tail"] = ["fluffy", "stub"][_rng.randi() % 2]
			"dino":
				look["ear"] = "none"
				look["tail"] = "dino"
			"alien":
				look["antennae"] = pick.call(EXTRAS)
	return look


func _add(mine: bool) -> Person:
	var p := Person.new()
	p.mine = mine
	p.position = _room() * (Vector2(0.5, 0.55) if mine else Vector2(_rng.randf_range(0.08, 0.92), _rng.randf_range(0.18, 0.95)))
	p.goal = p.position
	p.wait = _rng.randf_range(0.0, 1.5)
	_dress(p, {"style": _style} if mine else _look(STYLES[_people.size() % STYLES.size()]))
	_people.append(p)
	_field.add_child(p)
	return p


func _dress(p: Person, look: Dictionary) -> void:
	p.set_meta("look", look)
	var size := "full" if p.mine else ("crowd" if _crowd > 20 else "others")
	if p.mine:
		_asked = Time.get_ticks_msec()
	p.wear(PlayerSheets.acquire(look, look["style"], size, p.mine), look["style"] != "pixel")


func _set_crowd(n: int) -> void:
	_crowd = n
	while _people.size() > 1:
		var p: Person = _people.pop_back()
		PlayerSheets.release(p.sheet)
		p.queue_free()
	PlayerSheets.forget_spares()
	for i in n:
		_add(false)


func command(what: String, value: Variant = null) -> void:
	if _measuring:
		return
	match what:
		"style":
			_style = String(value)
			var look: Dictionary = (_people[0].get_meta("look") as Dictionary).duplicate()
			look["style"] = _style
			_dress(_people[0], look)
		"floor":
			if float(value) > 0.3:
				_floor = float(value)
			_people[0].goal = _room() * Vector2(0.5, 0.55)
			_people[0].position = _people[0].goal
		"look":
			_dress(_people[0], _look(_style))
		"crowd":
			_set_crowd(int(value))
		"measure":
			_measure()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed or event is InputEventMouseMotion and event.button_mask & 1 or event is InputEventScreenDrag:
		_people[0].goal = event.position
		_people[0].speed = RUN
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				command("style", STYLES[event.keycode - KEY_1])
			KEY_N:
				command("look")
			KEY_C:
				command("crowd", {0: 10, 10: 30, 30: 60}.get(_crowd, 0))
			KEY_M:
				command("measure")


func _process(delta: float) -> void:
	var r := _room()
	for p in _people:
		if not p.mine and p.position.distance_to(p.goal) < 2.0:
			p.wait -= delta
			if p.wait <= 0.0:
				p.wait = _rng.randf_range(0.5, 3.0)
				p.speed = RUN if _rng.randf() < 0.65 else WALK
				p.goal = Vector2(_rng.randf_range(0.06, 0.94) * r.x, _rng.randf_range(0.16, 0.96) * r.y)
		p.go(minf(delta, 0.1))
	if _asked > 0 and _people[0].sheet.whole():
		if _page != null and not _measuring:
			_page.made(Time.get_ticks_msec() - _asked)
		_asked = 0


# ------------------------------------------------------------------ measuring

func _middle(a: Array) -> float:
	a.sort()
	return a[a.size() / 2] if not a.is_empty() else 0.0


func _high(a: Array) -> float:
	a.sort()
	return a[int(a.size() * 0.95)] if not a.is_empty() else 0.0


func _tell(words: String) -> void:
	if _page != null:
		_page.progress(words)
	else:
		print(words)


## About 25 seconds. The graphics chip's own time can't be asked for in a browser, so one-by-one: draw a shot, then ask for
## four pixels back, which can't come until everything before them is done; and the same with no shot, to take away.
func _measure() -> void:
	_measuring = true
	var out := {"screen": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y], "loading the model": _began / 1000.0}
	_tell("Clearing the field")
	_set_crowd(0)
	while PlayerSheets.busy():
		await get_tree().process_frame
	await _seconds(0.6)
	var node := PlayerSheets._instance()

	_field.visible = false
	var tiny := PlayerStudio._flat(Vector2i(2, 2))
	tiny.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(tiny)
	node.set_process(false)
	for style: String in STYLES:
		_tell("Drawing one pose at a time: %s" % style.capitalize())
		var s := PlayerSheets.acquire(_look(style), style, "others")
		await get_tree().process_frame
		var nothing := []
		var shot := []
		var cpu := []
		var first := 0.0
		for i in s.plan.shots.size():
			nothing.append(_draw_now(tiny))
			var t := Time.get_ticks_usec()
			node.next()
			cpu.append((Time.get_ticks_usec() - t) / 1000.0)
			shot.append(cpu[-1] + _draw_now(tiny))
			if i == 0:
				first = shot[0]
			if i % 4 == 3:
				await get_tree().process_frame
		out["%s: a pose" % style] = _middle(shot) - _middle(nothing)
		out["%s: of that, script" % style] = _middle(cpu)
		out["%s: the very first" % style] = first
		PlayerSheets.release(s)
	node.set_process(true)
	tiny.queue_free()
	_field.visible = true

	_tell("You, all new")
	var t0 := Time.get_ticks_msec()
	var me := PlayerSheets.acquire(_look("soft"), "soft", "full", true)
	while not me.has("idle"):
		await get_tree().process_frame
	out["you, standing after"] = Time.get_ticks_msec() - t0
	while not me.whole():
		await get_tree().process_frame
	out["you, all of it after"] = Time.get_ticks_msec() - t0
	PlayerSheets.release(me)

	_tell("Thirty new people at once")
	t0 = Time.get_ticks_msec()
	_set_crowd(30)
	out["30 people: asking took"] = Time.get_ticks_msec() - t0
	var standing := 0
	var frames := []
	while PlayerSheets.busy():
		await get_tree().process_frame
		frames.append(get_process_delta_time() * 1000.0)
		if standing == 0 and _people.all(func(p: Person) -> bool: return p.sheet.has("idle")):
			standing = Time.get_ticks_msec() - t0
	out["30 people: standing after"] = standing
	out["30 people: all of it after"] = Time.get_ticks_msec() - t0
	out["a frame, while making them"] = _middle(frames.slice(3))
	out["a slow frame, while making them"] = _high(frames.slice(3))
	_tell("Watching them run")
	frames = []
	var until := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		frames.append(get_process_delta_time() * 1000.0)
	out["a frame, once made"] = _middle(frames)
	out["a slow frame, once made"] = _high(frames)
	for k in out:
		if out[k] is float:
			out[k] = snappedf(out[k], 0.01)
	_measuring = false
	print("BENCH ", JSON.stringify(out))
	if _page != null:
		_page.measured(JSON.stringify(out))


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Draws what's been asked for now, and waits for the graphics chip to finish it. Milliseconds.
func _draw_now(tiny: SubViewport) -> float:
	tiny.render_target_update_mode = SubViewport.UPDATE_ONCE
	var t := Time.get_ticks_usec()
	RenderingServer.force_draw(false)
	tiny.get_texture().get_image()
	return (Time.get_ticks_usec() - t) / 1000.0
