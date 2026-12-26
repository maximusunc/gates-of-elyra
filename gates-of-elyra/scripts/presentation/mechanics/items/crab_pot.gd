extends WaterItemDirector
## THE CRAB POT (docs/shops-kit.md; server: Server.Items.CrabPot). With it in hand, face some water and tap Use: it
## splashes in and floats as a little buoy everyone here can see, and it stays when you leave. Come back after a
## while and haul it up: a crab, a snail, an odd bottle, now and then two. Longer is no worse.

const NEAR := 90.0            # px from your pot at which Use offers it
const LOOK_EVERY := 0.2       # s between looking for the nearest buoy

var _pots := {}               # owner id -> { view, mine, name, ripe_at (msec ticks) }
var _near := ""               # the owner of the pot you're by
var _look := 0.0
var _early := 0               # msec until which a second press hauls an unready pot


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)
	var fd := _fishing()
	if fd != null:
		fd.places.append(self)     # walking up to a pot offers it on the Use button


func always() -> bool:
	return true


func ready_to(_item: Dictionary) -> Dictionary:
	if not _allowed():
		return { "ready": false, "verb": "Not in this water" }
	if _spot() == null:
		return { "ready": false, "verb": "Find water" }
	return { "ready": true, "verb": "Drop it in" }


func use(_item: Dictionary) -> void:
	if not _allowed():
		kit.hint("Not in this water.")
		return
	var p: Variant = _spot()
	if p == null:
		kit.hint("Face some water to drop it into.")
		return
	kit.player.look_toward((p as Vector2) - kit.player.position)
	Net.send_item("crab_pot", "drop", { "at": [snappedf((p as Vector2).x, 0.5), snappedf((p as Vector2).y, 0.5)] })


## Where it would land: the water you face, as a cast finds it.
func _spot() -> Variant:
	var w := _water()
	return w.cast_point(kit.player.position, kit.player.facing()) if w != null else null


# ── the pots floating here ──

func update(delta: float) -> void:
	if _pots.is_empty():
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK_EVERY
	var pos := kit.player.position
	var best := NEAR * NEAR
	var found := ""
	for id in _pots:
		var view: Buoy = _pots[id]["view"]
		var d := pos.distance_squared_to(view.position)
		view.tick(d < 420.0 * 420.0, Time.get_ticks_msec() >= int(_pots[id]["ripe_at"]))
		# (yours comes first where two bob side by side)
		if bool(_pots[id]["mine"]):
			d *= 0.25
		if d < best:
			best = d
			found = id
	_near = found


func place_action() -> Dictionary:
	if _near == "" or not _pots.has(_near):
		return {}
	if bool(_pots[_near]["mine"]):
		# (one with something in it comes before the tool in your hand; a quiet one waits for a free hand)
		return { "verb": "Haul up", "icon": "crab_pot", "rank": 3,
			"first": Time.get_ticks_msec() >= int(_pots[_near]["ripe_at"]) }
	return { "verb": "Look", "icon": "crab_pot", "rank": 1 }


func place_look() -> void:
	if _pots.has(_near) and kit.player.position.distance_to((_pots[_near]["view"] as Buoy).position) > NEAR * (2.0 if bool(_pots[_near]["mine"]) else 1.0):
		_near = ""


func place_use() -> void:
	if _near == "" or not _pots.has(_near):
		return
	var pot: Dictionary = _pots[_near]
	var view: Buoy = pot["view"]
	kit.player.look_toward(view.position - kit.player.position)
	if not bool(pot["mine"]):
		kit.hint("%s's pot. It bobs." % String(pot["name"]))
		return
	var now := Time.get_ticks_msec()
	if now < int(pot["ripe_at"]) and now > _early:
		_early = now + 6000
		kit.hint("Still quiet down there. Leave it a little longer, or tap again to bring it up.")
		return
	_early = 0
	Net.send_item("crab_pot", "haul")


func _set_pot(d: Dictionary) -> void:
	var id := String(d.get("by", ""))
	var at: Variant = d.get("at")
	if id == "" or not (at is Array) or (at as Array).size() < 2:
		return
	_drop_pot(id)
	var view := Buoy.new()
	view.name = "CrabPot"
	view.position = Vector2(float(at[0]), float(at[1]))
	view.set_meta("understory", true)
	kit.scenery.add_child(view)
	_pots[id] = { "view": view, "mine": id == Net.local_id(), "name": String(d.get("name", "Someone")),
		"ripe_at": Time.get_ticks_msec() + int(d.get("ripe_in_ms", 0)) }
	_look = 0.0


func _drop_pot(id: String) -> void:
	if not _pots.has(id):
		return
	var view: Variant = _pots[id]["view"]
	if is_instance_valid(view):
		(view as Node).queue_free()
	_pots.erase(id)
	if _near == id:
		_near = ""


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "crab_pot":
		return
	match event:
		"pots":
			for d in payload.get("pots", []):
				if d is Dictionary:
					_set_pot(d)
		"dropped":
			_set_pot(payload)
			var id := String(payload.get("by", ""))
			if _pots.has(id):
				var view: Buoy = _pots[id]["view"]
				view.splash()
				_sound("plop", 0.85, -8.0, view)
				if bool(_pots[id]["mine"]):
					kit.companion.glance_toward(view.position)
					kit.companion.note_player_event(PlayerHabits.fish_key(kit.player.position), kit.player.position)
					kit.hint("In it goes. Come back in a while.")
		"gone":
			_drop_pot(String(payload.get("by", "")))
		"swapped":
			kit.hint("Your other pot came home empty. Only one can be out at a time.")
		"hauled":
			_on_hauled(payload)
		"refused":
			var why := String(payload.get("reason", ""))
			if why == "away":
				kit.hint("Step a little closer to your pot.")
			else:
				_refusal(why)


func _on_hauled(payload: Dictionary) -> void:
	_sound("haul", 1.0, -8.0)
	var names: Array = []
	for g in payload.get("got", []):
		var what := String((g as Dictionary).get("name", "something")).to_lower()
		names.append(("an %s" if what.begins_with("o") else "a %s") % what)
	if not names.is_empty():
		kit.companion.delight_at(kit.player.position)
		kit.companion.note_moment("catch", kit.player.position)
		kit.hint("Up comes the pot, streaming: %s." % " and ".join(names))
	elif bool(payload.get("enough", false)):
		_refusal("enough")
	else:
		kit.hint("Up comes the pot, empty. No harm done.")


## A pot's float: a little buoy riding on the water, bubbling when there's something below. Stands in Scenery.
class Buoy extends Node2D:
	const TEX := "res://assets/sprites/crab_buoy.png"
	var _float: Sprite2D
	var _t := 0.0
	var _ripe := false
	var _ring := -1.0

	func _ready() -> void:
		_float = Sprite2D.new()
		_float.texture = load(TEX)
		_float.centered = false
		_float.scale = Vector2(0.5, 0.5)
		_float.offset = Vector2(-_float.texture.get_width() * 0.5, -_float.texture.get_height() + 4)
		add_child(_float)
		set_process(false)

	## A splash as it goes in.
	func splash() -> void:
		_ring = 0.0
		set_process(true)

	## Looked at now and then: bob while anyone is near enough to see it.
	func tick(near: bool, ripe: bool) -> void:
		var run := near or _ring >= 0.0
		if run != is_processing():
			set_process(run)
		if ripe != _ripe:
			_ripe = ripe
			queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if _float != null:
			var y := roundf(sin(_t * 2.1 + position.x * 0.1) * 2.0) * 0.5
			if y != _float.position.y:
				_float.position.y = y
		if _ring >= 0.0:
			_ring += delta
			if _ring > 1.0:
				_ring = -1.0
			queue_redraw()
		elif _ripe and Engine.get_process_frames() % 6 == 0:
			queue_redraw()

	func _draw() -> void:
		draw_arc(Vector2(0, 0.5), 6.0, 0.0, TAU, 20, Color(0.9, 0.96, 1.0, 0.4), 0.8, true)
		if _ring >= 0.0:
			for k in 2:
				var u := clampf(_ring - float(k) * 0.2, 0.0, 1.0)
				draw_arc(Vector2(0, 0.5), 4.0 + u * 16.0, 0.0, TAU, 24, Color(0.92, 0.97, 1.0, 0.7 * (1.0 - u)), 1.2, true)
		if _ripe:
			for k in 3:
				var u := fposmod(_t * 0.7 + float(k) * 0.33, 1.0)
				var p := Vector2(-6.0 + 6.0 * k, 3.0 - u * 6.0)
				draw_arc(p, 0.8 + u * 1.2, 0.0, TAU, 8, Color(1, 1, 1, 0.8 * (1.0 - u)), 0.6, true)
