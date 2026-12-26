extends WaterItemDirector
## THE MAGNET ON A STRING (docs/shops-kit.md; server: Server.Items.Magnet). Press Use by any water to lower it. It
## swings slowly along the bottom; the string pulls harder, and the Use button swells, as it passes over something
## iron (MagnetSense). Press while it's there to clamp on: an old key, a cog, a small bell, now and then a coin.
## A miss loses nothing, it just swings on.

const SINKING := 1.3          # s before anything can catch

var _sense: MagnetSense = null
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _n := 0
var _swing_s := 3.2
var _reach := 0.22
var _size := 64.0
var _was_on := false
var _hauling := 0.0           # s waiting for what came up


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func set_held(item: Dictionary) -> void:
	if item.is_empty():
		_stop()
		return
	var attrs: Dictionary = item.get("attrs", {})
	_swing_s = float(attrs.get("swing_s", 3.2))
	_reach = float(attrs.get("reach", 0.22))
	_size = float(attrs.get("cell", 64.0))


func busy() -> bool:
	return _sense != null


func ready_to(_item: Dictionary) -> Dictionary:
	if not _allowed():
		return { "ready": false, "verb": "Not in this water" }
	if _sense != null:
		return { "ready": true, "verb": "Grab!" if _sense.time > SINKING and _sense.on_it() else "Feel for it" }
	if _bank_point() == null:
		return { "ready": false, "verb": "Find water" }
	if items.is_down(WaterTools.cell("magnet", kit.player.position, _size)):
		return { "ready": false, "verb": "Worked over" }
	return { "ready": true, "verb": "Lower it" }


func use(_item: Dictionary) -> void:
	if _sense != null:
		_clamp()
		return
	if not _allowed():
		kit.hint("Not in this water.")
		return
	var p: Variant = _bank_point()
	if p == null:
		kit.hint("Find some water to lower it into.")
		return
	if items.is_down(WaterTools.cell("magnet", kit.player.position, _size)):
		_refusal("worked_over")
		return
	_from = kit.player.position
	_at = _from + ((p as Vector2) - _from) * 1.5
	if not _water().is_water(_at):
		_at = p
	_sense = MagnetSense.new(randf_range(-0.75, 0.75), _swing_s, _reach)
	_was_on = false
	_n += 1
	kit.player.look_toward(_at - _from)
	var view := items.held_view()
	if view != null:
		view.call("lower", _at)
	Net.send_item("magnet", "start")
	items.using("magnet", "down", _at, _n)
	kit.companion.glance_toward(_at)
	_sound("plop", 1.2, -12.0)
	kit.hint("Feel for the tug, then press to grab.")


func update(delta: float) -> void:
	if _sense == null:
		return
	if kit.player.position.distance_to(_from) > WALK_OFF:
		_stop()
		kit.hint("You wind the string back up.")
		return
	_sense.update(delta)
	var sunk := _sense.time > SINKING
	var tug := _sense.tug() if sunk else 0.0
	var view := items.held_view()
	if view != null:
		view.call("feel", _sense.at(), tug)
	_button().set_tug(tug)
	var on := sunk and _sense.on_it()
	if on and not _was_on:
		_sound("tug", 1.0, -6.0)
		kit.companion.glance_toward(_at)
	_was_on = on
	kit.companion.listen_toward(_at, 0.3 + 0.7 * tug)


func _clamp() -> void:
	if _sense.time <= SINKING:
		return
	if not _sense.on_it():
		kit.hint("Not quite. It swings on.")
		return
	_sound("clank", randf_range(0.9, 1.1), -10.0)
	Net.send_item("magnet", "clamp")
	var view := items.held_view()
	_stop()
	if view != null:
		view.play("lift")


func _stop() -> void:
	if _sense == null:
		return
	_sense = null
	_button().set_tug(0.0)
	var view := items.held_view()
	if view != null and view.has_method("rest"):
		view.call("rest")
	items.show_using({})


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "magnet":
		return
	match event:
		"found":
			var what := String(payload.get("name", "something")).to_lower()
			kit.hint("Up it comes, dripping: %s %s." % ["an" if what.begins_with("o") else "a", what])
			kit.companion.delight_at(kit.player.position)
			kit.companion.note_moment("catch", kit.player.position)
		"refused":
			_stop()
			_refusal(String(payload.get("reason", "")))


func on_peer(_peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	var view := items.view_of(avatar)
	if view == null or view.key != "magnet" or not view.has_method("lower"):
		return
	var at: Variant = u.get("at")
	if String(u.get("k", "")) == "magnet" and at is Array and (at as Array).size() == 2:
		view.call("lower", Vector2(float(at[0]), float(at[1])))
		_sound("plop", 1.2, -18.0, avatar)
	else:
		view.call("rest")
