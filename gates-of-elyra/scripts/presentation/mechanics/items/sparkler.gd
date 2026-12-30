extends PlayItemDirector
## SPARKLERS (server: Server.Items.Sparkler). Use lights one: half a minute of light in your hand, and a trail that hangs
## in the air and fades, so you can write on the dark as you walk. A tap (or Use again) makes a flourish. One is used up
## each time. Friends see it all.

const FLOURISH := 0.8        # s

var _burning := 0.0
var _flourishes := 0
var _trails := {}            # owner id ("" for me) -> Trail


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true


func set_held(item: Dictionary) -> void:
	if item.is_empty() and _burning > 0.0:
		_put_out()


func ready_to(item: Dictionary) -> Dictionary:
	if _burning > 0.0:
		return { "ready": true, "verb": "Flourish" }
	return { "ready": int(item.get("quantity", 0)) > 0, "verb": "Light" if int(item.get("quantity", 0)) > 0 else "None left" }


func steps_aside(_item: Dictionary) -> bool:
	return not kit.player.is_sitting()


func use(item: Dictionary) -> void:
	if _burning > 0.0:
		flourish()
	elif int(item.get("quantity", 0)) > 0:
		Net.send_item("sparkler", "light")
	else:
		kit.hint("You've no sparklers left.")


func on_tap(_world: Vector2) -> bool:
	if _burning <= 0.0:
		return false
	flourish()
	return true


func flourish() -> void:
	if _burning <= 0.0:
		return
	_flourishes += 1
	var trail: Trail = _trails.get("")
	if trail != null:
		trail.flourish(FLOURISH)
	items.using("sparkler", "burn", Vector2.INF, _flourishes)
	var view := items.held_view()
	if view != null:
		view.play("shake")


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "sparkler":
		return
	if event == "lit":
		_burning = float(payload.get("seconds", 30))
		_flourishes += 1
		_start("", kit.player)
		items.using("sparkler", "burn", Vector2.INF, _flourishes)
		sound("play_fizz", kit.player, -14.0)
		kit.companion.glance_toward(kit.player.position)
		kit.hint("Fizz! Walk with it, or tap for a flourish.")
	elif event == "refused" and String(payload.get("reason", "")) == "none":
		kit.hint("You've no sparklers left.")


func _start(id: String, who: Node2D) -> void:
	var t: Trail = _trails.get(id)
	if not is_instance_valid(t):
		t = Trail.new()
		t.name = "Sparks"
		kit.scenery.add_child(t)
		_trails[id] = t
	t.who = who
	t.view = items.held_view() if who == kit.player else null
	t.burn = true


func _put_out() -> void:
	_burning = 0.0
	var t: Variant = _trails.get("")
	if is_instance_valid(t):
		(t as Trail).burn = false
	items.show_using({})


func update(delta: float) -> void:
	if _burning > 0.0:
		_burning -= delta
		var t: Trail = _trails.get("")
		if t != null:
			t.view = items.held_view()
		if _burning <= 0.0:
			_put_out()
			kit.hint("The sparkler has burnt out.")
	for id in _trails.keys():
		var tr: Variant = _trails[id]
		if not is_instance_valid(tr):
			_trails.erase(id)
		elif not (tr as Trail).burn and (tr as Trail).is_empty():
			(tr as Node).queue_free()
			_trails.erase(id)


func on_peer(peer_id: String, avatar: Node2D, using: Dictionary) -> void:
	var burning := String(using.get("k", "")) == "sparkler" and String(using.get("ph", "")) == "burn"
	var t: Variant = _trails.get(peer_id)
	if not burning:
		if is_instance_valid(t):
			(t as Trail).burn = false
		return
	var n := int(using.get("n", 0))
	var fresh := not is_instance_valid(t) or not (t as Trail).burn
	_start(peer_id, avatar)
	var tr: Trail = _trails[peer_id]
	if fresh:
		sound("play_fizz", avatar, -16.0)
	elif n != tr.last_n:
		tr.flourish(FLOURISH)
	tr.last_n = n


## The light: where the tip of the sparkler has been, fading, and the sparks spitting off it now. One node per burner,
## drawn only while there is something to draw.
class Trail extends Node2D:
	const FADE := 2.2
	const STEP := 1.5       # px between trail points
	var who: Variant = null
	var view: HeldItemView = null
	var burn := false
	var last_n := 0
	var _pts: Array = []    # [{ p, age }] in world space
	var _flourish := 0.0
	var _length := 0.8
	var _t := 0.0

	func _ready() -> void:
		z_index = 30
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
		set_meta("understory", false)

	func flourish(seconds: float) -> void:
		_flourish = seconds
		_length = seconds

	func is_empty() -> bool:
		return _pts.is_empty()

	func tip() -> Vector2:
		if view == null or not is_instance_valid(view):
			view = null
			for c in who.get_children():
				if c is HeldItemView:
					view = c
		var base: Vector2 = view.tip() if view != null else (who as Node2D).call("anchor", "hand") + Vector2(0, -12)
		return (who as Node2D).position + base

	func _process(delta: float) -> void:
		_t += delta
		if burn and is_instance_valid(view):
			view.keep_out(0.3)      # (lit, it's in the hand though they're sat down)
		if burn and not is_instance_valid(who):
			burn = false   # whoever held it has gone
		for q in _pts:
			q["age"] += delta
		while not _pts.is_empty() and float(_pts[0]["age"]) > FADE:
			_pts.pop_front()
		if burn:
			var p := tip()
			if _flourish > 0.0:
				_flourish = maxf(0.0, _flourish - delta)
				var a := (1.0 - _flourish / _length) * TAU * 2.0
				var r := 13.0 * sin(PI * (1.0 - _flourish / _length))
				p += Vector2(cos(a) * r, sin(a) * r * 0.7 - r * 0.4)
			position = (who as Node2D).position + Vector2(0, 0.5)
			if _pts.is_empty() or (_pts.back()["p"] as Vector2).distance_to(p) > STEP:
				_pts.append({ "p": p, "age": 0.0 })
		if burn or not _pts.is_empty():
			queue_redraw()

	func _draw() -> void:
		var here := position
		for i in range(1, _pts.size()):
			var k := 1.0 - float(_pts[i]["age"]) / FADE
			var a: Vector2 = _pts[i - 1]["p"] - here
			var b: Vector2 = _pts[i]["p"] - here
			if a.distance_squared_to(b) > 900.0:
				continue
			draw_line(a, b, Color(1.0, 0.55, 0.2, 0.35 * k), 4.0 * k)
			draw_line(a, b, Color(1.0, 0.92, 0.6, 0.85 * k * k), 1.4)
		if burn and not _pts.is_empty():
			var c: Vector2 = _pts.back()["p"] - here
			draw_circle(c, 6.0 + sin(_t * 23.0), Color(1.0, 0.7, 0.25, 0.25))
			draw_circle(c, 2.4, Color(1.0, 0.95, 0.75, 0.95))
			var rng := RandomNumberGenerator.new()
			rng.seed = int(_t * 20.0)
			for i in 9:
				var d := Vector2.RIGHT.rotated(rng.randf() * TAU)
				var r := rng.randf_range(3.0, 11.0)
				draw_line(c + d * (r * 0.55), c + d * r, Color(1.0, 0.85, 0.4, rng.randf_range(0.4, 0.95)), 0.8)
