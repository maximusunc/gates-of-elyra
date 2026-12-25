extends PlayItemDirector
## SKY LANTERNS (server: Server.Items.SkyLantern). Use lights one: it catches, you hold it a moment, and let it go. It
## climbs slowly and drifts off, glowing, and everyone here sees it for a minute. Several at once are a lovely thing. One
## is used up each time. Not in caves.

const HELD_KEY := "sky_lantern"

var _holding := 0.0          # s until it's let go (0: not holding)
var _sky: Array = []         # [Lamp]
var _attrs: Dictionary = {}
var _watch := 0.0


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_attrs = item.get("attrs", {}) if item.get("attrs", {}) is Dictionary else {}
	else:
		_holding = 0.0


func _cave() -> bool:
	return world_id() in _attrs.get("not_in", [])


func ready_to(item: Dictionary) -> Dictionary:
	_attrs = item.get("attrs", _attrs)
	if _cave():
		return { "ready": false, "verb": "Not down here" }
	if _holding > 0.0:
		return { "ready": false, "verb": "Lifting..." }
	var n := int(item.get("quantity", 0))
	return { "ready": n > 0, "verb": "Let go" if n > 0 else "None left" }


func steps_aside(_item: Dictionary) -> bool:
	return not kit.player.is_sitting()


func use(item: Dictionary) -> void:
	_attrs = item.get("attrs", _attrs)
	if _cave():
		kit.hint("No sky down here. It would only bump the roof.")
		return
	if _holding > 0.0 or int(item.get("quantity", 0)) <= 0:
		return
	_holding = float(_attrs.get("hold_ms", 1400)) / 1000.0
	var view := items.held_view()
	if view != null:
		view.play("lift")
	sound("play_lantern", kit.player, -12.0)
	kit.companion.glance_toward(kit.player.position)


func update(delta: float) -> void:
	if _holding > 0.0:
		_holding -= delta
		if _holding <= 0.0:
			_holding = 0.0
			Net.send_item("sky_lantern", "release")
	if _sky.is_empty():
		return
	_watch -= delta
	if _watch <= 0.0:
		_watch = 6.0
		# your companion looks up after the newest one near you
		var last: Variant = _sky.back()
		if is_instance_valid(last) and (last as Lamp).age < 25.0 and companion_free() and kit.companion.position.distance_to((last as Lamp).position) < 220.0:
			kit.companion.glance_toward((last as Lamp).position + Vector2(0, -40))
	for l in _sky.duplicate():
		if not is_instance_valid(l):
			_sky.erase(l)


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "sky_lantern":
		return
	match event:
		"up":
			launch(payload)
			if String(payload.get("by", "")) == Net.local_id():
				kit.hint("Up it goes.")
				kit.companion.delight_at(kit.player.position)
		"sky":
			for d in payload.get("lanterns", []):
				launch(d)
		"refused":
			var why := String(payload.get("reason", ""))
			kit.hint({ "cave": "No sky down here.", "none": "You've no lanterns left.", "not_here": "Not in here." }.get(why, "It won't go just yet."))


func launch(d: Dictionary) -> void:
	var l := Lamp.new()
	l.name = "SkyLantern"
	l.origin = Vector2(float(d.get("x", 0)), float(d.get("y", 0)))
	l.seed_v = int(d.get("seed", 0))
	l.age = float(d.get("age_ms", 0)) / 1000.0
	l.seen = float(_attrs.get("seen_s", 60))
	kit.scenery.add_child(l)
	l.tick()
	_sky.append(l)


## One lantern: two sprites (a warm glow that adds its light, and the paper), moved each frame and never redrawn, so a
## sky full of them costs next to nothing.
class Lamp extends Node2D:
	const TEX := "res://assets/sprites/items/held/sky_lantern.png"
	static var _glow: GradientTexture2D = null
	var origin := Vector2.ZERO
	var seed_v := 0
	var age := 0.0
	var seen := 60.0
	var _halo: Sprite2D
	var _paper: Sprite2D

	func _ready() -> void:
		z_index = 40
		if _glow == null:
			var g := Gradient.new()
			g.set_color(0, Color(1.0, 0.72, 0.32, 0.55))
			g.set_color(1, Color(1.0, 0.45, 0.15, 0.0))
			_glow = GradientTexture2D.new()
			_glow.gradient = g
			_glow.fill = GradientTexture2D.FILL_RADIAL
			_glow.fill_from = Vector2(0.5, 0.5)
			_glow.fill_to = Vector2(1.0, 0.5)
			_glow.width = 48
			_glow.height = 48
		_halo = Sprite2D.new()
		_halo.texture = _glow
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_halo.material = m
		add_child(_halo)
		_paper = Sprite2D.new()
		_paper.texture = load(TEX)
		_paper.scale = Vector2(0.5, 0.5)
		add_child(_paper)

	func _process(delta: float) -> void:
		age += delta
		if age >= seen:
			queue_free()
			return
		tick()

	func tick() -> void:
		var at := PlayRules.lantern(age, seen, seed_v)
		position = origin + (at["drift"] as Vector2)
		var lift := Vector2(0, -18.0 - float(at["height"]))
		var s: float = at["size"]
		var flicker := 1.0 + sin(age * 9.0 + float(seed_v)) * 0.05
		if _paper != null:
			_paper.position = lift
			_paper.scale = Vector2(0.5, 0.5) * s
			_halo.position = lift
			_halo.scale = Vector2.ONE * s * flicker
			modulate.a = float(at["alpha"])
