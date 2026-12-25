extends WaterItemDirector
## THE PANNING DISH (docs/shops-kit.md; server: Server.Items.Pan). At the water's edge, press Use and you crouch to
## it with the dish: hold to swirl faster, let go to ease, and keep it in the soft band for a few seconds (PanSwirl).
## Then look: sand, a glass bead, a gold fleck, now and then a gem chip. A find works that bit of bank over for a
## while for everyone, so people wander along.

var _round: PanSwirl = null
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _n := 0
var _swish := 0.0
var _seconds := 5.0
var _size := 64.0
var _told_held := false


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func set_held(item: Dictionary) -> void:
	if item.is_empty():
		_stop()
		return
	var attrs: Dictionary = item.get("attrs", {})
	_seconds = float(attrs.get("round_s", 5.0))
	_size = float(attrs.get("cell", 64.0))


func busy() -> bool:
	return _round != null


func ready_to(_item: Dictionary) -> Dictionary:
	if not _allowed():
		return { "ready": false, "verb": "Not in this water" }
	if _round != null:
		return { "ready": true, "verb": "Hold to swirl" }
	if _bank_point() == null:
		return { "ready": false, "verb": "Find shallow water" }
	if items.is_down(WaterTools.cell("pan", kit.player.position, _size)):
		return { "ready": false, "verb": "Panned out here" }
	return { "ready": true, "verb": "Pan" }


func use(_item: Dictionary) -> void:
	if _round != null:
		return   # (the press that's swirling)
	if not _allowed():
		kit.hint("Not in this water.")
		return
	var p: Variant = _bank_point()
	if p == null:
		kit.hint("Find some shallow water to pan in.")
		return
	if items.is_down(WaterTools.cell("pan", kit.player.position, _size)):
		_refusal("panned_out")
		return
	_at = p
	_from = kit.player.position
	_round = PanSwirl.new(_seconds)
	_n += 1
	_swish = 0.0
	kit.player.look_toward(_at - _from)
	var view := items.held_view()
	if view != null:
		view.call("begin")
	Net.send_item("pan", "start")
	items.using("pan", "swirl", _at, _n)
	kit.companion.glance_toward(_at)
	if not _told_held:
		_told_held = true
		kit.hint("Swirl gently: hold to go faster, let go to ease. Too fast and it slops out.")


func update(delta: float) -> void:
	if _round == null:
		return
	if kit.player.position.distance_to(_from) > WALK_OFF:
		_stop()
		kit.hint("You tip the water back.")
		return
	_round.update(delta, _held_down())
	var view := items.held_view()
	if view != null:
		view.call("show_swirl", _round)
	_swish -= delta * (0.4 + _round.speed)
	if _swish <= 0.0 and _round.speed > 0.1:
		_swish = 0.55
		_sound("swish", 0.8 + _round.speed * 0.4, -14.0 + _round.speed * 4.0)
	kit.companion.listen_toward(_at, 0.6)
	if _round.done():
		Net.send_item("pan", "done", { "score": snappedf(_round.score(), 0.01) })
		_stop()


func _stop() -> void:
	if _round == null:
		return
	_round = null
	var view := items.held_view()
	if view != null and view.has_method("rest"):
		view.call("rest")
	items.show_using({})


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "pan":
		return
	match event:
		"found":
			var key := String(payload.get("key", ""))
			var what := String(payload.get("name", "something")).to_lower()
			_sound("glint", 1.3 if key == "gem_chip" else 1.0, -10.0)
			kit.hint("Something in the bottom of the dish: a %s." % what)
			kit.companion.delight_at(_at)
			kit.companion.note_moment("catch", kit.player.position)
		"sand":
			_sound("swish", 0.7, -12.0)
			kit.hint("Only sand, and one pretty pebble. Try again.")
		"refused":
			_stop()
			_refusal(String(payload.get("reason", "")))


func on_peer(_peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	var view := items.view_of(avatar)
	if view == null or not view.has_method("begin") or view.key != "pan":
		return
	if String(u.get("k", "")) == "pan" and String(u.get("ph", "")) == "swirl":
		view.call("begin", true)
		_sound("swish", 1.0, -16.0, avatar)
	else:
		view.call("rest")
