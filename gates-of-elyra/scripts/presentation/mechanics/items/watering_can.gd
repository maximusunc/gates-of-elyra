extends ItemDirector
## THE WATERING CAN: FLOWERS COME UP WHERE YOU POUR. Hold Use and walk: water arcs from the rose and a moment later small
## flowers come up along the wet patch, for everyone, and fade in a few minutes (Server.Items.WateringCan). Each world
## answers in its own way (ice stars, shining wet, glows, characters, bricks, points of light). The can fills itself.

const EVERY := 0.18          # s between looking whether you've moved on
const STEP := 9.0            # px walked between flowers

var _layer: BloomLayer = null
var _on := true              # this world has flowers
var _garden := Vector2.INF   # Dozewood's Night Garden
var _pouring := false
var _since := 0.0
var _last := Vector2.INF
var _view: Node = null
var _slow := 0.0
var _glance := 0.0
var _said := false
var _most := 250


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true


func configure(data: Dictionary) -> void:
	var cfg: Dictionary = PlantRules.config()["flowers"]
	var world := PlantRules.world_of(data)
	_on = not world in (cfg["worlds_off"] as Array)
	var garden: Array = ((data.get("hangout", {}) as Dictionary).get("garden", {}) as Dictionary).get("center", [])
	_garden = WorldData.to_vec2(garden) if garden.size() == 2 else Vector2.INF
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = BloomLayer.new()
	_layer.name = "Blooms"
	_layer.row = maxi(0, BloomLayer.ROWS.find(String(cfg["styles"].get(world, "meadow"))))
	if data.has("view"):
		kit.world_art.add_child(_layer)       # (a world seen from inside lays its flat drawing on the ground)
	else:
		var beside: Node = kit.scenery.get_parent()
		beside.add_child(_layer)              # over the ground (and a redrawn one's), under everybody
		beside.move_child(_layer, kit.scenery.get_index())
	Net.send_item("watering_can", "look")


func _on_event(use_name: String, event: String, d: Dictionary) -> void:
	if use_name != "watering_can" or _layer == null:
		return
	var ttl := int(d.get("ttl_ms", 300000))
	_settle()
	if event == "blooms":
		_layer.flowers.clear()
		for f: Array in d.get("list", []):
			_layer.add(int(f[0]), Vector2(f[1], f[2]), int(f[3]), int(f[4]), ttl)
	elif event == "bloom":
		for id in d.get("drop", []):
			_layer.flowers.erase(int(id))
		for f: Array in d.get("add", []):
			_layer.add(int(f[0]), Vector2(f[1], f[2]), int(f[3]), 0, ttl)
	while _layer.flowers.size() > _most:
		_layer.flowers.erase(_layer.flowers.keys()[0])
	_changed()


# Right under the scenery: a world's own page or floor may have been laid after us.
func _settle() -> void:
	var beside: Node = kit.scenery.get_parent()
	if _layer.get_parent() == beside and _layer.get_index() != kit.scenery.get_index() - 1:
		beside.move_child(_layer, kit.scenery.get_index() - (1 if _layer.get_index() < kit.scenery.get_index() else 0))


func _changed() -> void:
	if _layer.tick() and is_inside_tree():
		var at: Array = []
		for f: Dictionary in _layer.flowers.values():
			at.append(f["pos"])
		get_tree().call_group("ant_garden", "set_blooms", at)


func set_held(item: Dictionary) -> void:
	if item.is_empty():
		_stop()


func ready_to(_item: Dictionary) -> Dictionary:
	return { "ready": true, "verb": "Pouring" if _pouring else "Hold to pour" } if _on else { "ready": false, "verb": "Not here" }


func steps_aside(_item: Dictionary) -> bool:
	return not _pouring


func busy() -> bool:
	return _pouring


func use(_item: Dictionary) -> void:
	if _pouring:
		return
	if not _on:
		kit.hint("The water soaks straight into the stones here.")
		return
	_pouring = true
	_since = EVERY
	_last = Vector2.INF
	_said = false
	_view = items.held_view()
	if _view != null and "pouring" in _view:
		_view.set("pouring", true)
	items.using("watering_can", "pour")


func _stop() -> void:
	if not _pouring:
		return
	_pouring = false
	if _view != null and is_instance_valid(_view):
		_view.set("pouring", false)
	items.show_using({})


func _holding() -> bool:
	return PlantKit.holding(get_tree())


func update(delta: float) -> void:
	_slow -= delta
	if _slow <= 0.0 and _layer != null:
		_slow = 0.25
		_changed()
	if not _pouring:
		return
	if not _holding():
		_stop()
		return
	_since += delta
	_glance -= delta
	if _since < EVERY:
		return
	_since = 0.0
	var at := kit.player.position + kit.player.facing() * 15.0 + Vector2(randf_range(-4, 4), randf_range(-3, 3))
	if _last != Vector2.INF and kit.player.position.distance_to(_last) < STEP:
		return
	_last = kit.player.position
	Net.send_item("watering_can", "pour", { "at": [snappedf(at.x, 1.0), snappedf(at.y, 1.0)] })
	if _glance <= 0.0:
		_glance = 3.0
		kit.companion.glance_toward(at)
	if not _said and _garden != Vector2.INF and at.distance_to(_garden) < 75.0:
		_said = true
		kit.hint("The little sprouts drink it up, and seem glad you thought of them.")


func on_peer(_peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	var v: Node = items.view_of(avatar)
	if v != null and "pouring" in v:
		v.set("pouring", String(u.get("k", "")) == "watering_can" and String(u.get("ph", "")) == "pour")
